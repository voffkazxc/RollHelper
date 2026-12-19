"""Evaluate whether a RollClub delivery row is "Стандарт" per RkKitchens.ini.

Stdlib-only helper used by rollclub_kc_legacy.py for Ctrl+F4 priority filtering.
Does not touch Syrve UI or modify RkKitchens.ini synchronously on the read path.
"""

from __future__ import annotations

import json
import os
import re
import threading
import time
import urllib.parse
import urllib.request
import xml.etree.ElementTree as ET
from pathlib import Path
from typing import Any, Callable


STALE_REFRESH_SECONDS = 180.0
GEOCODE_HIT_TTL_SECONDS = 1800.0
GEOCODE_MISS_TTL_SECONDS = 300.0
GEOCODE_CACHE_MAX = 500
DEFAULT_GEOCODE_BUDGET = 2
GEOCODE_TIMEOUT_SECONDS = 2.5

_PREORDER_RE = re.compile(r"(передзамов|предзаказ|preorder)", re.I)
_PICKUP_RE = re.compile(r"(самовив|самовыв|pickup)", re.I)
_STANDARD_RE = re.compile(r"(стандарт|standard)", re.I)
_NON_STANDARD_RE = re.compile(
    r"(не\s*стандарт|стоп|stop|предзаказ|передзамов|по\s*предам|узгодж|согласов)",
    re.I,
)
_FAR_ZONE_RE = re.compile(
    r"(даль|дал|збільш|підвищ|повыш|збільшеного|збільшена|пос\.|с\.|селище|село|"
    r"краснопілля|дослідне|мирне|дороге|діївка|північний|придніпровськ|"
    r"золоті\s*ключі|самарівка|пісочин|солоницівка|подвірки|надточії|"
    r"покотилівка|бабаї|жихор|лелюки|хроли|угринів|вовчинець|угорники|микитинці)",
    re.I,
)
_NON_SPECIFIC_POINT_RE = re.compile(r"^\s*(ролл\s*клаб\s*кц|рол\s*клаб\s*кц|кц)\s*$", re.I)

CITY_ALIASES: dict[str, tuple[str, ...]] = {
    "Харків": ("харків", "харьков", "kharkiv", "kharkov"),
    "Київ": ("київ", "киев", "kyiv", "kiev"),
    "Одеса": ("одеса", "одесса", "odesa", "odessa"),
    "Дніпро": ("дніпро", "днепр", "dnipro", "dnepr", "днепропетровск", "дніпропетровськ"),
    "Львів": ("львів", "львов", "lviv", "lvov"),
    "Вінниця": ("вінниця", "винница", "vinnytsia", "vinnitsa"),
    "Рівне": ("рівне", "ровно", "rivne", "rovno"),
    "Івано-Франківськ": (
        "івано-франківськ",
        "ивано-франковск",
        "івано франківськ",
        "ивано франковск",
        "франківськ",
        "франковск",
        "ivano-frankivsk",
    ),
    "Біла Церква": ("біла церква", "белая церковь", "bila tserkva"),
}

# Mirrors PickupConcept + RcFindKitchenByConcept in engine_rollclub.ahk
KITCHEN_ALIASES: tuple[tuple[str, tuple[str, ...]], ...] = (
    ("Драгоманова", ("драгоманов", "позняк", "осокорк")),
    (
        "Антонова",
        (
            "антонов",
            "солом'ян",
            "соломян",
            "соломен",
            "авіаконструктор",
            "авиаконструктор",
            "чоколів",
            "чоколов",
            "севастопольськ",
        ),
    ),
    (
        "Нова Англія",
        ("нова англія", "новая англия", "максимович", "васильківськ", "васильковск", "голосіїв", "голосеев"),
    ),
    (
        "Лук'янівка",
        ("стрільців", "стрильц", "стрельцов", "січових", "сечевых", "лук'янів", "лукьянов", "лукянів"),
    ),
    ("Троєщина", ("лаврухін", "лаврухин", "троєщин", "троещин", "деснянськ")),
    ("НД", ("садови", "нові дом", "нови дом", "новые дом", "нового дом", "нові будинки", "посад")),
    ("РЕСТОРАН", ("конституц", "ресторан", "нікольськ", "никольск", "короленк")),
    ("Крива Липа", ("крива липа", "кривая липа", "липа")),
    ("Мудрого", ("мудрог", "ярослав мудр", "авіаторськ", "авиаторск")),
    ("БЦ", ("вернадськ", "біла церква", "белая церковь")),
    ("Приморська", ("незалежност", "независимост", "приморськ", "котовськ", "пересипськ", "поскот")),
    ("Фудотека", ("фудотека", "промприлад", "промприбор")),
    ("ТРЦ Екватор", ("кулик", "гудачек", "макаров", "екватор", "экватор")),
    ("Мегамолл", ("600-річ", "600 річ", "мегамол")),
)

_LOCK = threading.Lock()
_KITCHENS_CACHE: dict[str, Any] = {"key": None, "data": []}
_ZONES_CACHE: dict[str, Any] = {"key": None, "data": []}
_GEOCODE_CACHE: dict[str, tuple[float, tuple[float, float] | None]] = {}
_REFRESH_STATE: dict[str, Any] = {"running": False, "last_attempt": 0.0}


def _repo_root() -> Path:
    return Path(__file__).resolve().parents[1]


def _candidate_data_dirs() -> list[Path]:
    dirs: list[Path] = []
    env_dir = os.environ.get("ROLLHELPER_ROLLCLUB_USERDATA")
    if env_dir:
        dirs.append(Path(env_dir))
    local_app_data = os.environ.get("LOCALAPPDATA")
    if local_app_data:
        dirs.append(Path(local_app_data) / "Programs" / "RollHelper" / "UserData" / "rollclub")
    root = _repo_root()
    dirs.append(root / "RollHelper" / "brands" / "rollclub")
    dirs.append(root / "brands" / "rollclub")
    # In repo layout: brands/rollclub/server/rollclub_kc_duty_standard.py -> parent is brands/rollclub
    dirs.append(root)
    result: list[Path] = []
    for d in dirs:
        if d not in result:
            result.append(d)
    return result


def find_existing_data_file(filename: str) -> Path | None:
    for d in _candidate_data_dirs():
        candidate = d / filename
        if candidate.is_file():
            return candidate
    return None


def _file_sig(path: Path | None) -> tuple[str, float, int] | None:
    if path is None or not path.is_file():
        return None
    try:
        st = path.stat()
        return (str(path), st.st_mtime, st.st_size)
    except OSError:
        return None


def _read_text_auto(path: Path) -> str:
    raw = path.read_bytes()
    if raw.startswith((b"\xff\xfe", b"\xfe\xff")):
        return raw.decode("utf-16", errors="replace")
    return raw.decode("utf-8-sig", errors="replace")


def _normalize_space(text: str) -> str:
    return re.sub(r"[\s\u00a0]+", " ", (text or "").replace("\ufeff", "")).strip()


def normalize_zone_name(name: str) -> str:
    return _normalize_space(name)


def canonical_city(text: str) -> str:
    hay = _normalize_space(text).lower()
    if not hay:
        return ""
    # Strip regional qualifiers so "Київська область" does not match "Київ"
    cleaned = re.sub(
        r"[а-яіїєґёa-z0-9\-]+(?:ська|цька|зька|ская|цкая|зкая)\s+(?:область|обл\.?|район|р\-н|громада)\b",
        " ",
        hay,
    )
    cleaned = re.sub(r"[а-яіїєґёa-z0-9\-]+\s+(?:область|обл\.?|район|р\-н|громада)\b", " ", cleaned)
    for canonical, aliases in CITY_ALIASES.items():
        for alias in aliases:
            pattern = r"(?<![а-яіїєґёa-z0-9\-])" + re.escape(alias) + r"(?![а-яіїєґёa-z0-9\-])"
            if re.search(pattern, cleaned):
                return canonical
    return ""


def is_standard_value(raw: str) -> bool:
    val = _normalize_space(raw)
    if not val or val in ("-", "—", "–"):
        return False
    if _NON_STANDARD_RE.search(val):
        return False
    return bool(_STANDARD_RE.search(val))


def has_far_zone(kitchen: dict[str, str]) -> bool:
    far = _normalize_space(kitchen.get("FarZone", ""))
    return bool(far) and far not in ("-", "—", "–")


def kitchen_delivery_states(kitchen: dict[str, str]) -> tuple[bool, bool]:
    center_std = is_standard_value(kitchen.get("Center", ""))
    far_std = is_standard_value(kitchen.get("FarZone", "")) if has_far_zone(kitchen) else center_std
    return center_std, far_std


def parse_kitchens_ini(text: str) -> list[dict[str, str]]:
    kitchens: list[dict[str, str]] = []
    current: dict[str, str] | None = None
    for raw_line in text.splitlines():
        line = raw_line.strip()
        if not line or line.startswith(";") or line.startswith("#"):
            continue
        if line.startswith("[") and line.endswith("]"):
            name = line[1:-1].strip()
            if name:
                current = {
                    "Name": name,
                    "City": "",
                    "Address": "",
                    "KmlKey": "",
                    "Center": "",
                    "Pickup": "",
                    "FarZone": "",
                }
                kitchens.append(current)
            continue
        if current is not None and "=" in line:
            key, val = line.split("=", 1)
            k = key.strip()
            if k in ("City", "Address", "KmlKey", "Center", "Pickup", "FarZone", "UpdatedUTC"):
                current[k] = val.strip()
    return kitchens


def _refresh_kitchens_worker() -> None:
    try:
        import sync_rollclub_kitchens as sk

        target_paths = sk.kitchens_paths()
        existing_kml = dict(sk.DEFAULT_KML_KEYS)
        for p in target_paths:
            backup_path = p.with_suffix(p.suffix + ".bak_sheet")
            existing_kml.update(sk.parse_existing_kml_keys(backup_path))
            existing_kml.update(sk.parse_existing_kml_keys(p))
        with urllib.request.urlopen(sk.CSV_URL, timeout=15) as response:
            text = response.read().decode("utf-8-sig")
        kitchens = sk.parse_sheet_rows(text, existing_kml)
        if kitchens:
            for p in target_paths:
                sk.write_ini_file(p, kitchens)
    except Exception:
        pass
    finally:
        with _LOCK:
            _REFRESH_STATE["running"] = False


def maybe_refresh_kitchens_async(kitchens_path: Path | None = None) -> bool:
    if kitchens_path is None:
        return False
    try:
        age = time.time() - kitchens_path.stat().st_mtime
    except OSError:
        age = STALE_REFRESH_SECONDS + 1
    if age <= STALE_REFRESH_SECONDS:
        return False
    now = time.monotonic()
    with _LOCK:
        if _REFRESH_STATE["running"]:
            return False
        if _REFRESH_STATE["last_attempt"] and (now - _REFRESH_STATE["last_attempt"]) < STALE_REFRESH_SECONDS:
            return False
        _REFRESH_STATE["running"] = True
        _REFRESH_STATE["last_attempt"] = now
    thread = threading.Thread(target=_refresh_kitchens_worker, name="rc-kitchens-refresh", daemon=True)
    thread.start()
    return True


def load_kitchens(kitchens_path: Path | str | None = None) -> list[dict[str, str]]:
    explicit = kitchens_path is not None
    path = Path(kitchens_path) if explicit else find_existing_data_file("RkKitchens.ini")
    if not explicit:
        maybe_refresh_kitchens_async(path)
    sig = _file_sig(path)
    if sig is None:
        return []
    with _LOCK:
        if _KITCHENS_CACHE["key"] == sig:
            return _KITCHENS_CACHE["data"]
    data = parse_kitchens_ini(_read_text_auto(path))
    with _LOCK:
        _KITCHENS_CACHE["key"] = sig
        _KITCHENS_CACHE["data"] = data
    return data


def _local_tag(tag: str) -> str:
    return tag.split("}", 1)[-1] if "}" in tag else tag


def parse_zones_map_ini(text: str) -> dict[str, dict[str, str]]:
    zones_map: dict[str, dict[str, str]] = {}
    current: dict[str, str] = {}

    def flush(entry: dict[str, str]) -> None:
        name = normalize_zone_name(entry.get("Name", ""))
        kitchen = entry.get("Kitchen", "").strip()
        ztype = entry.get("Type", "").strip().upper()
        if name and kitchen:
            zones_map[name] = {
                "Kitchen": kitchen,
                "Type": ztype if ztype in ("STANDARD", "FAR") else infer_zone_type(name),
            }

    for raw_line in text.splitlines():
        line = raw_line.strip()
        if not line or line.startswith(";") or line.startswith("#"):
            continue
        if line.startswith("[") and line.endswith("]"):
            flush(current)
            current = {}
            continue
        if "=" in line:
            key, val = line.split("=", 1)
            current[key.strip()] = val.strip()
    flush(current)
    return zones_map


def infer_zone_type(zone_name: str) -> str:
    return "FAR" if _FAR_ZONE_RE.search(zone_name or "") else "STANDARD"


def _parse_coords_ring(text: str) -> list[tuple[float, float]]:
    pts: list[tuple[float, float]] = []
    for token in (text or "").replace("\n", " ").replace("\r", " ").replace("\t", " ").split():
        parts = token.split(",")
        if len(parts) < 2:
            continue
        try:
            lon = float(parts[0])
            lat = float(parts[1])
            pts.append((lon, lat))
        except ValueError:
            continue
    return pts


def _ring_area(ring: list[tuple[float, float]]) -> float:
    if len(ring) < 3:
        return 0.0
    total = 0.0
    for i in range(len(ring)):
        x1, y1 = ring[i]
        x2, y2 = ring[(i + 1) % len(ring)]
        total += (x1 * y2) - (x2 * y1)
    return abs(total) / 2.0


def _point_in_ring(lon: float, lat: float, ring: list[tuple[float, float]]) -> bool:
    inside = False
    n = len(ring)
    j = n - 1
    for i in range(n):
        xi, yi = ring[i]
        xj, yj = ring[j]
        if (yi > lat) != (yj > lat):
            denom = yj - yi
            if denom != 0:
                x_cross = (xj - xi) * (lat - yi) / denom + xi
                if lon < x_cross:
                    inside = not inside
        j = i
    return inside


def parse_kml_zones(
    kml_text: str,
    zones_map: dict[str, dict[str, str]],
    kitchens: list[dict[str, str]] | None = None,
) -> list[dict[str, Any]]:
    try:
        root = ET.fromstring(kml_text.encode("utf-8"))
    except ET.ParseError:
        return []
    zones: list[dict[str, Any]] = []
    for elem in root.iter():
        if _local_tag(elem.tag) != "Placemark":
            continue
        name = ""
        for sub in elem:
            if _local_tag(sub.tag) == "name" and sub.text:
                name = normalize_zone_name(sub.text)
                break
        if not name:
            continue
        mapped = zones_map.get(name)
        kitchen_name = mapped["Kitchen"] if mapped else ""
        zone_type = mapped["Type"] if mapped else infer_zone_type(name)
        if not kitchen_name and kitchens:
            name_low = name.lower()
            for k in kitchens:
                term = (k.get("KmlKey") or k.get("Name") or "").lower()
                if term and term in name_low:
                    kitchen_name = k["Name"]
                    break
        if not kitchen_name:
            # Try known aliases
            found = match_kitchen_by_text(name, kitchens or [])
            if found:
                kitchen_name = found["Name"]
        for sub in elem.iter():
            if _local_tag(sub.tag) != "Polygon":
                continue
            outer_coords_text = ""
            for node in sub.iter():
                if _local_tag(node.tag) == "outerBoundaryIs":
                    for inner in node.iter():
                        if _local_tag(inner.tag) == "coordinates" and inner.text:
                            outer_coords_text = inner.text
                            break
                    break
            if not outer_coords_text:
                continue
            ring = _parse_coords_ring(outer_coords_text)
            if len(ring) < 3:
                continue
            lons = [p[0] for p in ring]
            lats = [p[1] for p in ring]
            zones.append(
                {
                    "name": name,
                    "kitchen": kitchen_name,
                    "type": zone_type,
                    "ring": ring,
                    "bbox": (min(lons), min(lats), max(lons), max(lats)),
                    "area": _ring_area(ring),
                }
            )
    return zones


def load_zones(
    kml_path: Path | str | None = None,
    zones_map_path: Path | str | None = None,
    kitchens: list[dict[str, str]] | None = None,
) -> list[dict[str, Any]]:
    k_path = Path(kml_path) if kml_path is not None else find_existing_data_file("zones.kml")
    m_path = Path(zones_map_path) if zones_map_path is not None else find_existing_data_file("zones_map.ini")
    if k_path is None or not k_path.is_file():
        return []
    sig = (_file_sig(k_path), _file_sig(m_path))
    with _LOCK:
        if _ZONES_CACHE["key"] == sig:
            return _ZONES_CACHE["data"]
    zones_map = parse_zones_map_ini(_read_text_auto(m_path)) if (m_path and m_path.is_file()) else {}
    data = parse_kml_zones(_read_text_auto(k_path), zones_map, kitchens=kitchens)
    with _LOCK:
        _ZONES_CACHE["key"] = sig
        _ZONES_CACHE["data"] = data
    return data


def find_zone_for_point(
    lon: float,
    lat: float,
    zones: list[dict[str, Any]],
    expected_city: str = "",
    kitchens: list[dict[str, str]] | None = None,
) -> dict[str, Any] | None:
    city_kitchens: set[str] | None = None
    if expected_city and kitchens:
        city_low = expected_city.lower()
        names = {k["Name"] for k in kitchens if canonical_city(k.get("City", "")) == expected_city or city_low in k.get("City", "").lower()}
        if names:
            city_kitchens = names

    matches: list[dict[str, Any]] = []
    for z in zones:
        min_lon, min_lat, max_lon, max_lat = z["bbox"]
        if not (min_lon <= lon <= max_lon and min_lat <= lat <= max_lat):
            continue
        if city_kitchens is not None and z.get("kitchen") and z["kitchen"] not in city_kitchens:
            continue
        if _point_in_ring(lon, lat, z["ring"]):
            matches.append(z)
    if not matches:
        return None
    matches.sort(key=lambda item: item["area"])
    return matches[0]


def clean_address_for_geocode(raw_address: str, city: str = "") -> str:
    addr = _normalize_space(raw_address)
    if not addr:
        return ""
    addr = re.sub(
        r"(?i)[,\s]+(эт|поверх|кв|квартира|под|під|п|к|парадна|корп|офис|офіс)(?:\.?\s*/\s*(?:офис|офіс))?\.?\s*\d+.*$",
        "",
        addr,
    )
    addr = re.sub(r"(?i)^\s*(?:м|г)\.?\s+", "", addr)
    if city:
        city_terms = [re.escape(a) for a in CITY_ALIASES.get(city, (city.lower(),))]
        addr = re.sub(r"(?i)^(?:" + "|".join(city_terms) + r")[,\s]+", "", addr)
    replacements = (
        (r"(?i)(^|[,\s])(?:вул(?:иця)?|ул(?:ица)?)\.?(?=\s|,|$)", r"\1"),
        (r"(?i)(^|[,\s])(?:буд(?:инок)?|дом|дім)\.?\s*", r"\1"),
        (r"(?i)(^|[,\s])(?:просп(?:ект)?|пр(?:оспект)?)\.?(?=\s|,|$)", r"\1"),
        (r"(?i)(^|[,\s])(?:пров(?:улок)?|пер(?:еулок)?)\.?(?=\s|,|$)", r"\1"),
        (r"(?i)(^|[,\s])(?:бул(?:ьвар)?)\.?(?=\s|,|$)", r"\1"),
        (r"(?i)(^|[,\s])(?:наб(?:ережна|ережная)?)\.?(?=\s|,|$)", r"\1"),
        (r"(?i)(^|[,\s])(?:пл(?:оща|ощадь)?)\.?(?=\s|,|$)", r"\1"),
        (r"(?i)(^|[,\s])(?:шосе|шоссе)\.?(?=\s|,|$)", r"\1"),
        (r"\s*\(.*?\)\s*", " "),
        (r"\s+,", ","),
        (r"(?i)Тополь[\-\s]*(\d)", r"Тополя-\1"),
        (r"(?i)Победа[\-\s]*(\d)", r"Перемога-\1"),
        (r"(?i)Сокол[\-\s]*(\d)", r"Сокіл-\1"),
        (r"(?i)Красный Камень", "Червоний Камінь"),
        (r"(?i)Коммунар", "Покровський"),
        (r"(?i)Левобережный[\-\s]*(\d)", r"Лівобережний-\1"),
        (r"(?i)Солнечный", "Сонячний"),
        (r"(?i)Северный", "Північний"),
    )
    for pat, repl in replacements:
        addr = re.sub(pat, repl, addr)
    # Trim dangling trailing comma/house fragment
    addr = addr.strip(" ,;")
    return _normalize_space(addr)


def _nominatim_response_matches_city(items: list[dict[str, Any]], expected_city: str) -> tuple[float, float] | None:
    if not items:
        return None
    item = items[0]
    try:
        lat = float(item["lat"])
        lon = float(item["lon"])
    except (KeyError, TypeError, ValueError):
        return None
    if not expected_city:
        return (lon, lat)
    aliases = CITY_ALIASES.get(expected_city, (expected_city.lower(),))
    addr = item.get("address") if isinstance(item.get("address"), dict) else {}
    for key in ("city", "town", "village", "municipality"):
        actual = str(addr.get(key) or "").strip().lower()
        if actual:
            if any(a == actual or a in actual for a in aliases):
                return (lon, lat)
            return None
    display = str(item.get("display_name") or "").lower()
    if display:
        return (lon, lat) if canonical_city(display) == expected_city else None
    return None


def _http_nominatim_geocode(cleaned_address: str, expected_city: str) -> tuple[float, float] | None:
    queries: list[str] = []
    if expected_city:
        params_struct = urllib.parse.urlencode(
            {
                "format": "json",
                "limit": 1,
                "addressdetails": 1,
                "countrycodes": "ua",
                "city": expected_city,
                "street": cleaned_address,
            }
        )
        queries.append(f"https://nominatim.openstreetmap.org/search?{params_struct}")
        params_free = urllib.parse.urlencode(
            {
                "format": "json",
                "limit": 1,
                "addressdetails": 1,
                "countrycodes": "ua",
                "q": f"{expected_city}, {cleaned_address}",
            }
        )
        queries.append(f"https://nominatim.openstreetmap.org/search?{params_free}")
    else:
        params_free = urllib.parse.urlencode(
            {
                "format": "json",
                "limit": 1,
                "addressdetails": 1,
                "countrycodes": "ua",
                "q": cleaned_address,
            }
        )
        queries.append(f"https://nominatim.openstreetmap.org/search?{params_free}")

    for url in queries:
        req = urllib.request.Request(
            url,
            headers={"User-Agent": "RollHelperDutyStandard/1.0 (+https://github.com/voffkazxc/RollHelper)"},
        )
        try:
            with urllib.request.urlopen(req, timeout=GEOCODE_TIMEOUT_SECONDS) as resp:
                raw = resp.read().decode("utf-8", errors="replace")
            data = json.loads(raw)
        except Exception:
            continue
        if isinstance(data, list):
            coords = _nominatim_response_matches_city(data, expected_city)
            if coords is not None:
                return coords
    return None


def clear_geocode_cache() -> None:
    with _LOCK:
        _GEOCODE_CACHE.clear()


def geocode_address(
    raw_address: str,
    expected_city: str = "",
    *,
    geocoder: Callable[[str, str], tuple[float, float] | None] | None = None,
    geocode_budget: dict[str, int] | None = None,
) -> tuple[float, float] | None:
    cleaned = clean_address_for_geocode(raw_address, expected_city)
    if not cleaned:
        return None
    cache_key = f"{expected_city.lower()}|{cleaned.lower()}"
    now = time.monotonic()
    with _LOCK:
        cached = _GEOCODE_CACHE.get(cache_key)
        if cached is not None:
            expires_at, coords = cached
            if now < expires_at:
                return coords
            _GEOCODE_CACHE.pop(cache_key, None)

    if geocode_budget is not None:
        if geocode_budget.get("remaining", 0) <= 0:
            return None
        geocode_budget["remaining"] = geocode_budget.get("remaining", 0) - 1

    fn = geocoder if geocoder is not None else _http_nominatim_geocode
    coords = fn(cleaned, expected_city)
    ttl = GEOCODE_HIT_TTL_SECONDS if coords is not None else GEOCODE_MISS_TTL_SECONDS
    with _LOCK:
        if len(_GEOCODE_CACHE) >= GEOCODE_CACHE_MAX:
            # Drop expired entries first, then oldest insertion
            expired = [k for k, (exp, _) in _GEOCODE_CACHE.items() if now >= exp]
            for k in expired:
                _GEOCODE_CACHE.pop(k, None)
            if len(_GEOCODE_CACHE) >= GEOCODE_CACHE_MAX:
                oldest = next(iter(_GEOCODE_CACHE))
                _GEOCODE_CACHE.pop(oldest, None)
        _GEOCODE_CACHE[cache_key] = (now + ttl, coords)
    return coords


def match_kitchen_by_text(text: str, kitchens: list[dict[str, str]]) -> dict[str, str] | None:
    hay = _normalize_space(text).lower()
    if not hay or _NON_SPECIFIC_POINT_RE.match(hay):
        return None
    by_name = {k["Name"]: k for k in kitchens}
    # 1. Exact/alias match (mirrors PickupConcept -> RcFindKitchenByConcept)
    for k_name, aliases in KITCHEN_ALIASES:
        if k_name in by_name and any(alias in hay for alias in aliases):
            return by_name[k_name]
    # 2. Direct match on Name, KmlKey, or street from Address
    for k in kitchens:
        name = (k.get("Name") or "").strip().lower()
        key = (k.get("KmlKey") or "").strip().lower()
        if name and name in hay:
            return k
        if key and len(key) >= 3 and key in hay:
            return k
    for k in kitchens:
        addr = (k.get("Address") or "").strip().lower()
        if not addr:
            continue
        street = re.sub(r"\s*\d+.*$", "", addr).strip()
        street = re.sub(r"^(?:вул\.?|ул\.?|пл\.?|проїзд|пр-т|просп\.?)\s*", "", street).strip()
        if len(street) >= 5 and street in hay:
            return k
    return None


def _summarize_city_values(kitchens: list[dict[str, str]], fields: tuple[str, ...]) -> str:
    parts: list[str] = []
    for k in kitchens:
        vals = []
        for f in fields:
            v = _normalize_space(k.get(f, ""))
            if f == "FarZone" and not has_far_zone(k):
                continue
            if v:
                vals.append(v)
        label = "/".join(dict.fromkeys(vals)) if vals else "немає"
        parts.append(f"{k['Name']}: {label}")
    return "; ".join(parts)


def _format_delivery_value(kitchen: dict[str, str], zone_type: str = "") -> str:
    if zone_type == "FAR" and has_far_zone(kitchen):
        return _normalize_space(kitchen.get("FarZone", "")) or "—"
    if zone_type == "STANDARD":
        return _normalize_space(kitchen.get("Center", "")) or "—"
    c = _normalize_space(kitchen.get("Center", "")) or "—"
    if has_far_zone(kitchen):
        f = _normalize_space(kitchen.get("FarZone", ""))
        if f != c:
            return f"Центр: {c} / Дальня: {f}"
    return c


def evaluate_delivery_standard(
    delivery: dict[str, Any],
    *,
    kitchens: list[dict[str, str]] | None = None,
    zones: list[dict[str, Any]] | None = None,
    geocoder: Callable[[str, str], tuple[float, float] | None] | None = None,
    geocode_budget: dict[str, int] | None = None,
    kitchens_path: Path | str | None = None,
    kml_path: Path | str | None = None,
    zones_map_path: Path | str | None = None,
) -> dict[str, str]:
    order_type = _normalize_space(str(delivery.get("order_type", "")))
    service_mode = _normalize_space(str(delivery.get("service_mode", "")))
    point = _normalize_space(str(delivery.get("point", "")))
    address = _normalize_space(str(delivery.get("address", "")))
    comment = _normalize_space(str(delivery.get("comment", "")))

    # 1. Preorders are always eligible regardless of current kitchen load
    if _PREORDER_RE.search(order_type):
        return {
            "status": "standard",
            "kitchen": "",
            "mode": "Передзамовлення",
            "table": "Передзамовлення",
            "reason": "Передзамовлення (авто)",
        }

    k_list = kitchens if kitchens is not None else load_kitchens(kitchens_path)
    if not k_list:
        return {
            "status": "uncertain",
            "kitchen": "",
            "mode": "Самовивіз" if _PICKUP_RE.search(service_mode + " " + order_type) else "Доставка",
            "table": "Немає таблиці",
            "reason": "Таблиця кухонь RkKitchens.ini не знайдена або порожня",
        }

    is_pickup = bool(_PICKUP_RE.search(service_mode + " " + order_type))
    point_kitchen = None if _NON_SPECIFIC_POINT_RE.match(point) else match_kitchen_by_text(point, k_list)

    # 2. Pickup flow
    if is_pickup:
        k = point_kitchen or match_kitchen_by_text(comment, k_list) or match_kitchen_by_text(address, k_list)
        if k is not None:
            pickup_val = _normalize_space(k.get("Pickup", "")) or "—"
            std = is_standard_value(pickup_val)
            return {
                "status": "standard" if std else "non_standard",
                "kitchen": k["Name"],
                "mode": "Самовивіз",
                "table": pickup_val,
                "reason": "" if std else f"Самовивіз {k['Name']}: {pickup_val}",
            }
        city = canonical_city(point) or canonical_city(address) or canonical_city(comment)
        if city:
            city_kitchens = [item for item in k_list if canonical_city(item.get("City", "")) == city]
            if city_kitchens:
                states = [is_standard_value(item.get("Pickup", "")) for item in city_kitchens]
                summary = _summarize_city_values(city_kitchens, ("Pickup",))
                label = city_kitchens[0]["Name"] if len(city_kitchens) == 1 else city
                if all(states):
                    return {
                        "status": "standard",
                        "kitchen": label,
                        "mode": "Самовивіз",
                        "table": summary,
                        "reason": "",
                    }
                if not any(states):
                    return {
                        "status": "non_standard",
                        "kitchen": label,
                        "mode": "Самовивіз",
                        "table": summary,
                        "reason": f"Самовивіз {label}: не стандарт",
                    }
                return {
                    "status": "uncertain",
                    "kitchen": label,
                    "mode": "Самовивіз",
                    "table": summary,
                    "reason": f"У місті {city} різні кухні мають різний статус СВ",
                }
        return {
            "status": "uncertain",
            "kitchen": "",
            "mode": "Самовивіз",
            "table": "Не визначено",
            "reason": "Кухню самовивозу не визначено зі списку",
        }

    # 3. Delivery flow with explicitly assigned kitchen point
    if point_kitchen is not None:
        center_std, far_std = kitchen_delivery_states(point_kitchen)
        if center_std and far_std:
            return {
                "status": "standard",
                "kitchen": point_kitchen["Name"],
                "mode": "Доставка",
                "table": _format_delivery_value(point_kitchen),
                "reason": "",
            }
        if not center_std and not far_std:
            return {
                "status": "non_standard",
                "kitchen": point_kitchen["Name"],
                "mode": "Доставка",
                "table": _format_delivery_value(point_kitchen),
                "reason": f"{point_kitchen['Name']}: не стандарт",
            }
        # Mixed Center vs FarZone — need address -> KML polygon
        city = canonical_city(point_kitchen.get("City", "")) or canonical_city(address)
        return _resolve_via_address(
            address,
            city,
            k_list,
            zones=zones,
            geocoder=geocoder,
            geocode_budget=geocode_budget,
            kml_path=kml_path,
            zones_map_path=zones_map_path,
            fallback_kitchen=point_kitchen,
        )

    # 4. Delivery flow with generic point (e.g. "Ролл Клаб КЦ")
    city = canonical_city(address) or canonical_city(comment) or canonical_city(point)
    if not city:
        return {
            "status": "uncertain",
            "kitchen": "",
            "mode": "Доставка",
            "table": "Не визначено",
            "reason": "Не вдалося визначити місто зі списку доставок",
        }

    city_kitchens = [item for item in k_list if canonical_city(item.get("City", "")) == city]
    if not city_kitchens:
        return {
            "status": "uncertain",
            "kitchen": city,
            "mode": "Доставка",
            "table": "Немає в таблиці",
            "reason": f"Місто {city} не знайдено в таблиці кухонь",
        }

    all_std = True
    all_non_std = True
    for item in city_kitchens:
        c_std, f_std = kitchen_delivery_states(item)
        if not (c_std and f_std):
            all_std = False
        if c_std or f_std:
            all_non_std = False

    if all_std:
        return {
            "status": "standard",
            "kitchen": city_kitchens[0]["Name"] if len(city_kitchens) == 1 else city,
            "mode": "Доставка",
            "table": "Стандарт",
            "reason": "",
        }
    if all_non_std:
        summary = _summarize_city_values(city_kitchens, ("Center", "FarZone"))
        return {
            "status": "non_standard",
            "kitchen": city_kitchens[0]["Name"] if len(city_kitchens) == 1 else city,
            "mode": "Доставка",
            "table": summary,
            "reason": f"{city}: не стандарт",
        }

    # Mixed city or mixed Center/FarZone -> geocode address and match KML polygon
    return _resolve_via_address(
        address,
        city,
        k_list,
        zones=zones,
        geocoder=geocoder,
        geocode_budget=geocode_budget,
        kml_path=kml_path,
        zones_map_path=zones_map_path,
        fallback_kitchen=None,
    )


def _resolve_via_address(
    address: str,
    city: str,
    kitchens: list[dict[str, str]],
    *,
    zones: list[dict[str, Any]] | None = None,
    geocoder: Callable[[str, str], tuple[float, float] | None] | None = None,
    geocode_budget: dict[str, int] | None = None,
    kml_path: Path | str | None = None,
    zones_map_path: Path | str | None = None,
    fallback_kitchen: dict[str, str] | None = None,
) -> dict[str, str]:
    label = fallback_kitchen["Name"] if fallback_kitchen else (city or "")
    if not address:
        return {
            "status": "uncertain",
            "kitchen": label,
            "mode": "Доставка",
            "table": _format_delivery_value(fallback_kitchen) if fallback_kitchen else "Немає адреси",
            "reason": "Немає адреси для визначення зони",
        }
    z_list = zones if zones is not None else load_zones(kml_path=kml_path, zones_map_path=zones_map_path, kitchens=kitchens)
    if not z_list:
        return {
            "status": "uncertain",
            "kitchen": label,
            "mode": "Доставка",
            "table": "Немає карти зон",
            "reason": "Карта зон zones.kml не знайдена",
        }
    coords = geocode_address(address, city, geocoder=geocoder, geocode_budget=geocode_budget)
    if coords is None:
        return {
            "status": "uncertain",
            "kitchen": label,
            "mode": "Доставка",
            "table": _format_delivery_value(fallback_kitchen) if fallback_kitchen else "Зону не визначено",
            "reason": "Не вдалося геокодувати адресу для перевірки зони",
        }
    lon, lat = coords
    zone = find_zone_for_point(lon, lat, z_list, expected_city=city, kitchens=kitchens)
    if zone is None:
        return {
            "status": "uncertain",
            "kitchen": label,
            "mode": "Доставка",
            "table": "Поза зонами KML",
            "reason": "Координати адреси не потрапили в жодну зону карти",
        }
    k_name = zone.get("kitchen", "")
    by_name = {k["Name"]: k for k in kitchens}
    kitchen = by_name.get(k_name) or fallback_kitchen
    if kitchen is None:
        return {
            "status": "uncertain",
            "kitchen": k_name or label,
            "mode": "Доставка",
            "table": "Немає в таблиці",
            "reason": f"Кухня зони «{k_name}» відсутня в таблиці кухонь",
        }
    ztype = zone.get("type", "STANDARD")
    mode_label = "Дальня" if ztype == "FAR" else "Доставка"
    c_std, f_std = kitchen_delivery_states(kitchen)
    is_std = f_std if ztype == "FAR" else c_std
    val_text = _format_delivery_value(kitchen, zone_type=ztype)
    return {
        "status": "standard" if is_std else "non_standard",
        "kitchen": kitchen["Name"],
        "mode": mode_label,
        "table": val_text,
        "reason": "" if is_std else f"{kitchen['Name']} ({mode_label}): {val_text}",
    }
