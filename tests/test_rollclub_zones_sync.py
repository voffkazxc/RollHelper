import configparser
import datetime as dt
import hashlib
import importlib.util
import json
from pathlib import Path
import tempfile
import unittest


ROOT = Path(__file__).resolve().parents[1]
SPEC = importlib.util.spec_from_file_location(
    "sync_rollclub_zones",
    ROOT / "brands" / "rollclub" / "server" / "sync_rollclub_zones.py",
)
MOD = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(MOD)


def _sample_kml_bytes(extra_polygons: list[tuple[str, str]] | None = None, count: int = 12) -> bytes:
    placemarks = []
    for idx in range(count):
        name = f"[Тест] Зона {idx + 1}"
        desc = "Доставляємо за 60-90 хвилин"
        placemarks.append(
            f"""
    <Placemark>
      <name>{name}</name>
      <description>{desc}</description>
      <Polygon>
        <outerBoundaryIs>
          <LinearRing>
            <coordinates>30.50,50.40,0 30.55,50.40,0 30.55,50.45,0 30.50,50.40,0</coordinates>
          </LinearRing>
        </outerBoundaryIs>
      </Polygon>
    </Placemark>"""
        )
    if extra_polygons:
        for name, desc in extra_polygons:
            placemarks.append(
                f"""
    <Placemark>
      <name>{name}</name>
      <description>{desc}</description>
      <Polygon>
        <outerBoundaryIs>
          <LinearRing>
            <coordinates>30.40,50.41,0 30.45,50.41,0 30.45,50.44,0 30.40,50.41,0</coordinates>
          </LinearRing>
        </outerBoundaryIs>
      </Polygon>
    </Placemark>"""
            )
    placemarks.append(
        """
    <Placemark>
      <name>Точка без полигона</name>
      <Point><coordinates>30.52,50.45,0</coordinates></Point>
    </Placemark>"""
    )
    xml = (
        '<?xml version="1.0" encoding="UTF-8"?>\n'
        '<kml xmlns="http://www.opengis.net/kml/2.2">\n'
        "  <Document>\n"
        + "\n".join(placemarks)
        + "\n  </Document>\n</kml>\n"
    )
    return xml.encode("utf-8")


class RollClubZonesSyncTests(unittest.TestCase):
    def test_parse_and_validate_kml_filters_points_and_rejects_bad_payloads(self):
        raw = _sample_kml_bytes(count=10)
        polys = MOD.parse_and_validate_kml(raw)
        self.assertEqual(len(polys), 10)

        with self.assertRaises(ValueError):
            MOD.parse_and_validate_kml(b"<html><body>Captcha</body></html>")

        with self.assertRaises(ValueError):
            MOD.parse_and_validate_kml(_sample_kml_bytes(count=3))

        out_of_bounds = (
            '<?xml version="1.0" encoding="UTF-8"?>'
            '<kml xmlns="http://www.opengis.net/kml/2.2"><Document>'
            + "".join(
                f"<Placemark><name>Bad {i}</name><Polygon><outerBoundaryIs><LinearRing>"
                "<coordinates>1.0,1.0,0 2.0,1.0,0 2.0,2.0,0</coordinates>"
                "</LinearRing></outerBoundaryIs></Polygon></Placemark>"
                for i in range(12)
            )
            + "</Document></kml>"
        ).encode("utf-8")
        with self.assertRaises(ValueError):
            MOD.parse_and_validate_kml(out_of_bounds)

    def test_infer_zone_mapping_for_2026_11_kyiv_zones(self):
        cases = [
            ("[Драгоманова] Зона стандарт (лівий берег)", "Доставляємо за 60-90 хвилин", ("Драгоманова", "STANDARD")),
            ("[Антонова] Зона стандарт (правий берег)", "Доставляємо за 60-90 хвилин", ("Антонова", "STANDARD")),
            ("[Антонова] Зона 1 підвищеного часу (правий берег)", "Доставляємо за 1.5-2 години", ("Антонова", "FAR")),
            ("[Антонова] Зона 2 підвищеного часу (правий берег)", "Доставляємо за 1.5-2 години", ("Антонова", "FAR")),
        ]
        for name, desc, expected in cases:
            with self.subTest(name=name):
                self.assertEqual(MOD.infer_zone_mapping(name, desc), expected)

    def test_real_bundled_kml_maps_every_polygon_with_zero_unmapped(self):
        kml_bytes = (ROOT / "brands" / "rollclub" / "zones.kml").read_bytes()
        polys = MOD.parse_and_validate_kml(kml_bytes)
        self.assertGreaterEqual(len(polys), 33)

        with tempfile.TemporaryDirectory() as tmp:
            tdir = Path(tmp)
            map_path = tdir / "zones_map.ini"
            map_path.write_bytes((ROOT / "brands" / "rollclub" / "zones_map.ini").read_bytes())
            added, unmapped = MOD.update_zones_map(
                map_path, polys, ROOT / "brands" / "rollclub" / "RkKitchens.ini"
            )
            self.assertEqual(unmapped, 0)
            self.assertEqual(added, 0)

    def test_update_zones_map_preserves_existing_creates_backup_and_utf16(self):
        with tempfile.TemporaryDirectory() as tmp:
            tdir = Path(tmp)
            map_path = tdir / "zones_map.ini"
            existing = "[Zone001]\r\nName=Стара зона\r\nKitchen=Мудрого\r\nType=STANDARD\r\n"
            map_path.write_bytes(b"\xff\xfe" + existing.encode("utf-16-le"))

            polys = [
                {"name": "Стара зона", "description": ""},
                {"name": "[Антонова] Зона стандарт (правий берег)", "description": ""},
                {"name": "[Антонова] Зона 2 підвищеного часу (правий берег)", "description": "1.5-2 години"},
            ]
            added, unmapped = MOD.update_zones_map(map_path, polys)
            self.assertEqual((added, unmapped), (2, 0))
            self.assertTrue((tdir / "zones_map.previous.ini").is_file())
            raw = map_path.read_bytes()
            self.assertTrue(raw.startswith(b"\xff\xfe"))

            cp = configparser.ConfigParser(interpolation=None)
            cp.read_string(raw.decode("utf-16"))
            self.assertEqual(cp["Zone001"]["Name"], "Стара зона")
            self.assertEqual(cp["Zone002"]["Name"], "[Антонова] Зона стандарт (правий берег)")
            self.assertEqual(cp["Zone002"]["Kitchen"], "Антонова")
            self.assertEqual(cp["Zone002"]["Type"], "STANDARD")
            self.assertEqual(cp["Zone003"]["Kitchen"], "Антонова")
            self.assertEqual(cp["Zone003"]["Type"], "FAR")

    def test_sync_zones_lifecycle_ttl_force_and_error_protection(self):
        kml_v1 = _sample_kml_bytes(
            [
                ("[Драгоманова] Зона стандарт (лівий берег)", "60-90 хв"),
                ("[Антонова] Зона 1 підвищеного часу (правий берег)", "1.5-2 год"),
            ],
            count=10,
        )
        # Filter test polygons out via rules? Only the 2 Kyiv names match KITCHEN_RULES, others stay unmapped cleanly.
        with tempfile.TemporaryDirectory() as tmp:
            tdir = Path(tmp)
            initial_kml = b"<old/>"
            (tdir / "zones.kml").write_bytes(initial_kml)
            (tdir / "zones_map.ini").write_bytes(
                b"\xff\xfe" + "[Zone001]\r\nName=Existing\r\nKitchen=Мудрого\r\nType=STANDARD\r\n".encode("utf-16-le")
            )

            calls = []

            def fake_dl_v1(map_id):
                calls.append(map_id)
                return kml_v1

            t0 = 1_700_000_000.0
            code, res1 = MOD.sync_zones(
                tdir,
                downloader=fake_dl_v1,
                now_utc=t0,
                local_now=dt.datetime(2026, 11, 28, 12, 0),
            )
            self.assertEqual(code, 0)
            self.assertEqual(res1["status"], "updated")
            self.assertEqual(res1["added_mappings"], 2)
            self.assertEqual((tdir / "zones.previous.kml").read_bytes(), initial_kml)
            self.assertEqual((tdir / "zones.kml").read_bytes(), kml_v1)
            self.assertTrue((tdir / "zones_changed.flag").is_file())

            # Within 24h without --force -> fresh without network call
            code2, res2 = MOD.sync_zones(
                tdir,
                downloader=lambda _: self.fail("downloader should not run when fresh"),
                now_utc=t0 + 3600,
                local_now=dt.datetime(2026, 11, 28, 13, 0),
            )
            self.assertEqual(code2, 0)
            self.assertEqual(res2["status"], "fresh")

            # With --force and same content -> unchanged
            code3, res3 = MOD.sync_zones(
                tdir,
                force=True,
                downloader=fake_dl_v1,
                now_utc=t0 + 3600,
                local_now=dt.datetime(2026, 11, 28, 13, 0),
            )
            self.assertEqual(code3, 0)
            self.assertEqual(res3["status"], "unchanged")
            self.assertEqual(len(calls), 2)

            # On download failure -> old zones.kml & zones_map.ini untouched, backoff set
            prev_map = (tdir / "zones_map.ini").read_bytes()

            def failing_dl(_map_id):
                raise OSError("network down")

            code4, res4 = MOD.sync_zones(
                tdir,
                force=True,
                downloader=failing_dl,
                now_utc=t0 + 4000,
                local_now=dt.datetime(2026, 11, 28, 13, 6),
            )
            self.assertEqual(code4, 1)
            self.assertEqual(res4["status"], "error")
            self.assertEqual((tdir / "zones.kml").read_bytes(), kml_v1)
            self.assertEqual((tdir / "zones_map.ini").read_bytes(), prev_map)

            # Backoff suppresses retry without --force for 15 min
            code5, res5 = MOD.sync_zones(
                tdir,
                force=False,
                downloader=lambda _: self.fail("downloader should be in backoff"),
                now_utc=t0 + 4100,
                local_now=dt.datetime(2026, 11, 28, 13, 8),
            )
            self.assertEqual(code5, 0)
            self.assertEqual(res5["status"], "backoff")

    def test_engine_and_zones_module_wire_google_map_sync(self):
        engine_raw = (ROOT / "engine_rollclub.ahk").read_bytes()
        self.assertTrue(engine_raw.startswith(b"\xef\xbb\xbf"), "engine_rollclub.ahk must keep UTF-8 BOM")
        engine_text = engine_raw.decode("utf-8-sig")
        for token in (
            "RcZonesAutoSyncStart",
            "RcZonesBackgroundSync",
            "RcLaunchZonesSyncAsync()",
            "RcSyncZonesGoogleNow",
            "sync_rollclub_zones.py",
        ):
            self.assertIn(token, engine_text)

        async_start = engine_text.index("RcLaunchZonesSyncAsync()")
        async_end = engine_text.index("RcReadZonesSyncSummary()", async_start)
        async_fn = engine_text[async_start:async_end]
        self.assertIn("Run, %_cmd%", async_fn)
        self.assertNotIn("RunWait", async_fn)

        module_raw = (ROOT / "modules" / "rollclub-zones" / "rollclub_zones.ahk").read_bytes()
        module_text = module_raw.decode("utf-8-sig")
        for token in ("RcZonesSyncMap", "Оновити карту з Google", "sync_rollclub_zones.py", "<Polygon"):
            self.assertIn(token, module_text)


if __name__ == "__main__":
    unittest.main()
