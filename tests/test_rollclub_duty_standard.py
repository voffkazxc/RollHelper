"""Tests for Ctrl+F4 "Стандарт" priority filtering and non-standard warnings."""

import importlib.util
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest

REPO_ROOT = Path(__file__).resolve().parents[1]
STD_PATH = REPO_ROOT / "brands" / "rollclub" / "server" / "rollclub_kc_duty_standard.py"
KML_PATH = REPO_ROOT / "brands" / "rollclub" / "zones.kml"
MAP_PATH = REPO_ROOT / "brands" / "rollclub" / "zones_map.ini"

SPEC = importlib.util.spec_from_file_location("rollclub_kc_duty_standard", STD_PATH)
STD = importlib.util.module_from_spec(SPEC)
sys.modules["rollclub_kc_duty_standard"] = STD
SPEC.loader.exec_module(STD)

from test_rollclub_duty_cache import Bridge, Control, MODULE as KC_MODULE


SAMPLE_KITCHENS = [
    {
        "Name": "РЕСТОРАН",
        "City": "Харків",
        "Address": "пл. Конституції 18",
        "KmlKey": "Конституції",
        "Center": "Стандарт",
        "Pickup": "Стандарт",
        "FarZone": "Стандарт",
    },
    {
        "Name": "НД",
        "City": "Харків",
        "Address": "Садовий проїзд 9",
        "KmlKey": "Нові",
        "Center": "1.5–2",
        "Pickup": "60",
        "FarZone": "2–2.5",
    },
    {
        "Name": "Приморська",
        "City": "Одеса",
        "Address": "вул.Незалежності 8г",
        "KmlKey": "Приморська",
        "Center": "2–2.5",
        "Pickup": "Стандарт",
        "FarZone": "По узгодженню",
    },
    {
        "Name": "Мудрого",
        "City": "Дніпро",
        "Address": "Князя Ярослава Мудрого, 29",
        "KmlKey": "Мудрого",
        "Center": "1.5–2",
        "Pickup": "Стандарт",
        "FarZone": "2–2.5",
    },
    {
        "Name": "Антонова",
        "City": "Київ",
        "Address": "вул. Авіаконструктора Антонова, 43",
        "KmlKey": "Антонова",
        "Center": "2–2,5 год",
        "Pickup": "90",
        "FarZone": "Дальня 1: По узгодженню",
    },
    {
        "Name": "Драгоманова",
        "City": "Київ",
        "Address": "Драгоманова 38",
        "KmlKey": "Драгоманова",
        "Center": "2–2.5",
        "Pickup": "90",
        "FarZone": "—",
    },
    {
        "Name": "Крива Липа",
        "City": "Львів",
        "Address": "проїзд Крива Липа 8",
        "KmlKey": "Липа",
        "Center": "Работаем по предзаказам",
        "Pickup": "90",
        "FarZone": "Работаем по предзаказам",
    },
    {
        "Name": "Фудотека",
        "City": "Івано-Франківськ",
        "Address": "вул.Української перемоги, 23",
        "KmlKey": "Фудотека",
        "Center": "Стандарт",
        "Pickup": "Стандарт",
        "FarZone": "Стандарт",
    },
    {
        "Name": "ТРЦ Екватор",
        "City": "Рівне",
        "Address": "Кулика і Гудачека 23",
        "KmlKey": "Екватор",
        "Center": "Стандарт",
        "Pickup": "Стандарт",
        "FarZone": "—",
    },
    {
        "Name": "Мегамолл",
        "City": "Вінниця",
        "Address": "вул 600-річчя, 17е",
        "KmlKey": "Мегамолл",
        "Center": "—",
        "Pickup": "Стандарт",
        "FarZone": "—",
    },
]


def _make_row(idx, no, comment="Пост-1", operator="", status="Не подтверждена",
              point="Ролл Клаб КЦ: Ролл Клаб КЦ", order_type="Поточний",
              service_mode="Доставка курьером", address=""):
    return Control(
        f"Строка {idx}",
        children=[
            Control(f"№ row {idx}", value=str(no)),
            Control(f"Точка row {idx}", value=point),
            Control(f"Статус row {idx}", value=status),
            Control(f"Тип заказа row {idx}", value=order_type),
            Control(f"Режим обслуживания row {idx}", value=service_mode),
            Control(f"Адрес row {idx}", value=address),
            Control(f"Комментарий row {idx}", value=comment),
            Control(f"Оператор row {idx}", value=operator),
        ],
    )


def _find_polygon_center(zones, kitchen_name, zone_type="STANDARD"):
    for z in zones:
        if z.get("kitchen") == kitchen_name and z.get("type") == zone_type:
            ring = z["ring"]
            # Use a point well inside: average of vertices, verified with point-in-ring
            lons = [p[0] for p in ring]
            lats = [p[1] for p in ring]
            cx = sum(lons) / len(lons)
            cy = sum(lats) / len(lats)
            found = STD.find_zone_for_point(cx, cy, zones, kitchens=SAMPLE_KITCHENS)
            if found and found["kitchen"] == kitchen_name and found["type"] == zone_type:
                return (cx, cy)
    raise AssertionError(f"Could not find interior point for {kitchen_name}/{zone_type}")


class StandardDutyTests(unittest.TestCase):
    def setUp(self):
        STD.clear_geocode_cache()
        self.zones = STD.load_zones(kml_path=KML_PATH, zones_map_path=MAP_PATH, kitchens=SAMPLE_KITCHENS)
        self.assertGreaterEqual(len(self.zones), 30)

    def test_is_standard_value_edge_cases(self):
        self.assertTrue(STD.is_standard_value("Стандарт"))
        self.assertTrue(STD.is_standard_value("стандарт"))
        self.assertTrue(STD.is_standard_value("Standard"))
        for bad in (
            "1.5–2",
            "2–2,5 год",
            "90",
            "Работаем по предзаказам",
            "По узгодженню",
            "Стоп",
            "Не стандарт",
            "Стандарт (по узгодженню)",
            "—",
            "-",
            "",
        ):
            self.assertFalse(STD.is_standard_value(bad), f"Expected non-standard for {bad!r}")

    def test_preorder_is_always_standard(self):
        calls = []
        res = STD.evaluate_delivery_standard(
            {
                "order_type": "Передзамовлення",
                "service_mode": "Доставка курьером",
                "point": "РК Київ Драгоманова: РК Київ Драгоманова",
                "address": "Київ, вул. Тростянецька, 8",
            },
            kitchens=SAMPLE_KITCHENS,
            zones=self.zones,
            geocoder=lambda a, c: calls.append((a, c)),
        )
        self.assertEqual(res["status"], "standard")
        self.assertEqual(res["mode"], "Передзамовлення")
        self.assertEqual(calls, [])

    def test_single_kitchen_cities_fast_path_no_geocode(self):
        calls = []
        def fail_geo(a, c):
            calls.append((a, c))
            self.fail("Geocoder should not be called for fast-path cities")

        cases = [
            ({"address": "Івано-Франківськ, вул. Галицька, 10"}, "standard", "Фудотека"),
            ({"address": "Рівне, вул. Соборна, 5"}, "standard", "ТРЦ Екватор"),
            ({"address": "Одеса, вул. Дерибасівська, 1"}, "non_standard", "Приморська"),
            ({"address": "Дніпро, просп. Дмитра Яворницького, 50"}, "non_standard", "Мудрого"),
            ({"address": "Львів, вул. Городоцька, 20"}, "non_standard", "Крива Липа"),
            ({"service_mode": "Доставка самовывоз", "address": "Одеса"}, "standard", "Приморська"),
            ({"service_mode": "Доставка самовывоз", "address": "Дніпро"}, "standard", "Мудрого"),
            ({"service_mode": "Доставка самовывоз", "address": "Вінниця"}, "standard", "Мегамолл"),
        ]
        for delivery, exp_status, exp_kitchen in cases:
            row = {"point": "Ролл Клаб КЦ: Ролл Клаб КЦ", "order_type": "Поточний", "service_mode": "Доставка курьером"}
            row.update(delivery)
            res = STD.evaluate_delivery_standard(row, kitchens=SAMPLE_KITCHENS, zones=self.zones, geocoder=fail_geo)
            self.assertEqual(res["status"], exp_status, f"Failed for {delivery}: {res}")
            self.assertEqual(res["kitchen"], exp_kitchen, f"Failed for {delivery}: {res}")
        self.assertEqual(calls, [])

    def test_multi_kitchen_city_agreeing_fast_path_no_geocode(self):
        calls = []
        res = STD.evaluate_delivery_standard(
            {
                "point": "Ролл Клаб КЦ: Ролл Клаб КЦ",
                "order_type": "Поточний",
                "service_mode": "Доставка курьером",
                "address": "Київ, вулиця Декабристів, 9Е",
            },
            kitchens=SAMPLE_KITCHENS,
            zones=self.zones,
            geocoder=lambda a, c: calls.append((a, c)),
        )
        self.assertEqual(res["status"], "non_standard")
        self.assertEqual(res["kitchen"], "Київ")
        self.assertEqual(calls, [])

    def test_mixed_city_kharkiv_geocodes_and_caches_with_budget(self):
        rest_pt = _find_polygon_center(self.zones, "РЕСТОРАН", "STANDARD")
        nd_pt = _find_polygon_center(self.zones, "НД", "STANDARD")

        calls = []
        def fake_geo(cleaned, city):
            calls.append((cleaned, city))
            if "Сумська" in cleaned:
                return rest_pt
            if "Садовий" in cleaned:
                return nd_pt
            return None

        budget = {"remaining": 2}
        r1 = STD.evaluate_delivery_standard(
            {"point": "Ролл Клаб КЦ", "order_type": "Поточний", "service_mode": "Доставка курьером",
             "address": "Харьков, Сумська вулиця, 10, кв. 5"},
            kitchens=SAMPLE_KITCHENS, zones=self.zones, geocoder=fake_geo, geocode_budget=budget,
        )
        self.assertEqual(r1["status"], "standard")
        self.assertEqual(r1["kitchen"], "РЕСТОРАН")

        # Repeat same address -> served from cache without decrementing budget
        r1_cached = STD.evaluate_delivery_standard(
            {"point": "Ролл Клаб КЦ", "order_type": "Поточний", "service_mode": "Доставка курьером",
             "address": "Харьков, Сумська вулиця, 10, кв. 5"},
            kitchens=SAMPLE_KITCHENS, zones=self.zones, geocoder=fake_geo, geocode_budget=budget,
        )
        self.assertEqual(r1_cached["status"], "standard")
        self.assertEqual(len(calls), 1)
        self.assertEqual(budget["remaining"], 1)

        r2 = STD.evaluate_delivery_standard(
            {"point": "Ролл Клаб КЦ", "order_type": "Поточний", "service_mode": "Доставка курьером",
             "address": "Харків, Садовий проїзд, 9"},
            kitchens=SAMPLE_KITCHENS, zones=self.zones, geocoder=fake_geo, geocode_budget=budget,
        )
        self.assertEqual(r2["status"], "non_standard")
        self.assertEqual(r2["kitchen"], "НД")
        self.assertEqual(budget["remaining"], 0)

        # Third distinct address hits budget limit -> uncertain, no extra call
        r3 = STD.evaluate_delivery_standard(
            {"point": "Ролл Клаб КЦ", "order_type": "Поточний", "service_mode": "Доставка курьером",
             "address": "Харків, Пушкінська, 50"},
            kitchens=SAMPLE_KITCHENS, zones=self.zones, geocoder=fake_geo, geocode_budget=budget,
        )
        self.assertEqual(r3["status"], "uncertain")
        self.assertEqual(len(calls), 2)

    def test_mixed_center_vs_far_zone_resolves_via_kml(self):
        std_kitchens = [dict(k) for k in SAMPLE_KITCHENS]
        for k in std_kitchens:
            if k["Name"] == "Мудрого":
                k["Center"] = "Стандарт"
                k["FarZone"] = "2–2.5"
        dnipro_std = _find_polygon_center(self.zones, "Мудрого", "STANDARD")
        dnipro_far = _find_polygon_center(self.zones, "Мудрого", "FAR")

        def geo(cleaned, city):
            return dnipro_far if "Північний" in cleaned else dnipro_std

        r_std = STD.evaluate_delivery_standard(
            {"point": "Ролл Клаб КЦ", "order_type": "Поточний", "service_mode": "Доставка курьером",
             "address": "Дніпро, просп. Слобожанський, 1"},
            kitchens=std_kitchens, zones=self.zones, geocoder=geo,
        )
        self.assertEqual(r_std["status"], "standard")
        self.assertEqual(r_std["mode"], "Доставка")

        r_far = STD.evaluate_delivery_standard(
            {"point": "Ролл Клаб КЦ", "order_type": "Поточний", "service_mode": "Доставка курьером",
             "address": "Дніпро, Північний район, 5"},
            kitchens=std_kitchens, zones=self.zones, geocoder=geo,
        )
        self.assertEqual(r_far["status"], "non_standard")
        self.assertEqual(r_far["mode"], "Дальня")

    def test_assigned_point_fast_path(self):
        res = STD.evaluate_delivery_standard(
            {
                "point": "РК Київ Драгоманова: РК Київ Драгоманова",
                "order_type": "Поточний",
                "service_mode": "Доставка курьером",
                "address": "",
            },
            kitchens=SAMPLE_KITCHENS,
            zones=self.zones,
            geocoder=lambda a, c: self.fail("Should not geocode when point is assigned and agrees"),
        )
        self.assertEqual(res["status"], "non_standard")
        self.assertEqual(res["kitchen"], "Драгоманова")

    def test_read_kc_list_prioritizes_standard_then_warns_then_skips_and_allows(self):
        bridge = Bridge()
        row1 = _make_row(1, 1001, comment="Пост-1", address="Київ, вул. Декабристів, 9Е")
        row2 = _make_row(2, 1002, comment="Пост-2", address="Івано-Франківськ, вул. Галицька, 10")
        bridge.panel = Control("Панель данных", children=[row1, row2])
        bridge.grid = Control("gridDeliveries", children=[bridge.panel])

        def eval_fn(delivery, geocode_budget=None):
            return STD.evaluate_delivery_standard(
                delivery, kitchens=SAMPLE_KITCHENS, zones=self.zones, geocoder=lambda a, c: None, geocode_budget=geocode_budget
            )

        # Standard row 1002 beats non-standard row 1001
        res = KC_MODULE.read_kc_list(bridge, check_standard=True, standard_evaluator=eval_fn)
        self.assertEqual(res["take_no"], 1002)
        self.assertEqual(res["warn_no"], 0)

        # When 1002 is gone, only non-standard 1001 remains -> warn, take_no=0
        bridge._kc_panel_cache = None
        bridge.panel = Control("Панель данных", children=[row1])
        bridge.grid = Control("gridDeliveries", children=[bridge.panel])
        res_warn = KC_MODULE.read_kc_list(bridge, check_standard=True, standard_evaluator=eval_fn)
        self.assertEqual(res_warn["take_no"], 0)
        self.assertEqual(res_warn["warn_no"], 1001)
        self.assertEqual(res_warn["warn_status"], "non_standard")
        self.assertEqual(res_warn["warn_kitchen"], "Київ")

        # Skip 1001 -> neither take nor warn
        res_skip = KC_MODULE.read_kc_list(bridge, check_standard=True, skip_orders=[1001], standard_evaluator=eval_fn)
        self.assertEqual(res_skip["take_no"], 0)
        self.assertEqual(res_skip["warn_no"], 0)

        # Confirm allow_order=1001 -> takes 1001
        res_allow = KC_MODULE.read_kc_list(bridge, check_standard=True, allow_order=1001, standard_evaluator=eval_fn)
        self.assertEqual(res_allow["take_no"], 1001)

        # If 1001 was already taken by another operator -> allow_order still rejects!
        busy_row1 = _make_row(1, 1001, comment="Пост-1", operator="OtherOp", address="Київ, вул. Декабристів, 9Е")
        bridge._kc_panel_cache = None
        bridge.panel = Control("Панель данных", children=[busy_row1])
        bridge.grid = Control("gridDeliveries", children=[bridge.panel])
        res_busy = KC_MODULE.read_kc_list(bridge, check_standard=True, allow_order=1001, standard_evaluator=eval_fn)
        self.assertEqual(res_busy["take_no"], 0)

    def test_ahk_json_string_unescape_cyrillic(self):
        exe = Path(os.environ.get("ProgramFiles", "C:/Program Files")) / "AutoHotkey/v1.1.37.02/AutoHotkeyU64.exe"
        if not exe.exists():
            self.skipTest("AHK v1 runtime required")
        lib_text = (REPO_ROOT / "lib" / "RollClubDutyBackground.ahk").read_text(encoding="utf-8-sig")
        start = lib_text.index("RcDutyBgString(response, key) {")
        end = lib_text.index("RcDutyBgSkipQuery() {", start)
        func_code = lib_text[start:end]
        harness = (
            '#NoEnv\n#SingleInstance Off\n'
            'json := "{""warn_kitchen"":""Драгоманова"",""warn_table"":""2–2.5"",""warn_address"":""Київ, вул. \\""Тростянецька\\"", 8"",""u"":""\\u041A\\u0438\\u0457\\u0432""}"\n'
            'if (RcDutyBgString(json, "warn_kitchen") != "Драгоманова")\n    ExitApp, 1\n'
            'if (RcDutyBgString(json, "warn_table") != "2–2.5")\n    ExitApp, 2\n'
            'if (RcDutyBgString(json, "warn_address") != "Київ, вул. ""Тростянецька"", 8")\n    ExitApp, 3\n'
            'if (RcDutyBgString(json, "u") != "Київ")\n    ExitApp, 4\n'
            'FileAppend, PASS, *\nExitApp, 0\n'
            + func_code
        )
        with tempfile.TemporaryDirectory() as tmp:
            ahk = Path(tmp) / "str_test.ahk"
            ahk.write_text(harness, encoding="utf-8-sig")
            res = subprocess.run([str(exe), "/ErrorStdOut", str(ahk)], capture_output=True, timeout=15)
        self.assertEqual(res.returncode, 0, res.stdout.decode("utf-8", "replace"))
        self.assertIn(b"PASS", res.stdout)

    def test_clean_address_strips_post_street_suffixes(self):
        self.assertEqual(
            STD.clean_address_for_geocode("Харьков, Гвардейцев-Широнинцев улица, 79А, под. 2", "Харків"),
            "Гвардейцев-Широнинцев, 79А",
        )
        self.assertEqual(
            STD.clean_address_for_geocode("Одеса, Валентини Терешкової вул., 8 А", "Одеса"),
            "Валентини Терешкової, 8 А",
        )
        self.assertEqual(
            STD.clean_address_for_geocode("Київ, Чоколівський бул., 40, кв. 12", "Київ"),
            "Чоколівський, 40",
        )

    def test_duty_badge_replaces_cursor_tooltip(self):
        engine_text = (REPO_ROOT / "engine_rollclub.ahk").read_text(encoding="utf-8-sig")
        self.assertNotIn("ToolTip, Ctrl+F4: фонове дежурство — очікую вільне замовлення", engine_text)
        self.assertIn("RcDutyBadgeShow:", engine_text)
        self.assertIn("RcDutyBadgeHide:", engine_text)
        self.assertIn("+E0x20", engine_text)
        self.assertIn("DutyStatusBadgeWin", engine_text)

    def test_background_duty_waits_modifiers_and_verifies_before_clear(self):
        lib_text = (REPO_ROOT / "lib" / "RollClubDutyBackground.ahk").read_text(encoding="utf-8-sig")
        self.assertIn("RcDutyBgWaitModifiersFree(hwnd, timeoutMs := 700)", lib_text)
        self.assertEqual(lib_text.count("RcDutyBgWaitModifiersFree(hwnd)"), 2)
        self.assertIn("RcDutyBgClearFilterSafe(hwnd, context)", lib_text)
        book = lib_text[lib_text.index("RcDutyBgBookOrder("):lib_text.index("RcDutyBgBookConfirmed(")]
        self.assertGreaterEqual(book.count("RcDutyBgClearFilterSafe(hwnd, context)"), 4)
        self.assertLess(book.index("booked_verified"), book.index("return 1"))
        # Operator check must appear before clearing filter inside the post-close loop
        close_section = book[book.index("closedAt := 0"):]
        self.assertLess(close_section.index("оператор|operator"), close_section.index("RcDutyBgClearFilterSafe(hwnd, context)"))

    def test_ctrl_tab_timeout_increased_and_transient_lag_recovers(self):
        lib_text = (REPO_ROOT / "lib" / "RollClubDutyBackground.ahk").read_text(encoding="utf-8-sig")
        self.assertEqual(lib_text.count('"UInt", 4500,'), 2)
        self.assertIn("deadline := A_TickCount + 4000", lib_text)
        self.assertIn("RcDutyBgRecoverDeliveryTab(hwnd, context)", lib_text)
        self.assertIn("refresh_transient_lag", lib_text)


if __name__ == "__main__":
    unittest.main()
