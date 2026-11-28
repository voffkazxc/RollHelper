"""Synchronize RollClub delivery zones (KML + zones_map.ini) from Google My Maps."""

from __future__ import annotations

import argparse
import datetime as dt
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import sys
import tempfile
import time
from urllib.parse import urlencode, urlsplit
from urllib.request import HTTPRedirectHandler, Request, build_opener
import xml.etree.ElementTree as ET


DEFAULT_MAP_ID = "15WdEIVaEGag5TQjRbTvrUDEghukpjSQ"
DEFAULT_REFRESH_SECONDS = 86400
RETRY_BACKOFF_SECONDS = 900
MAX_BYTES = 5 * 1024 * 1024
MIN_POLYGONS = 10

LON_MIN, LON_MAX = 20.0, 42.0
LAT_MIN, LAT_MAX = 43.0, 54.0

KITCHEN_RULES: tuple[tuple[tuple[str, ...], str], ...] = (
    (("нова англія", "максимович"), "Нова Англія"),
    (("антонов", "солом"), "Антонова"),
    (("драгоманов", "позняк"), "Драгоманова"),
    (("стрільців", "лук'янів", "лукянів"), "Лук'янівка"),
    (("лаврухін", "троєщин"), "Троєщина"),
    (("конституц", "ресторан"), "РЕСТОРАН"),
    (("нові будинки", "нові дома", "садовий"), "НД"),
    (("крива липа", "липа"), "Крива Липа"),
    (
        (
            "мудрог",
            "лівий берег",
            "правий берег",
            "дніпро",
            "діївка",
            "придніпровськ",
            "північний",
            "золоті ключі",
            "самарівка",
            "краснопілля",
            "дослідне",
        ),
        "Мудрого",
    ),
    (("приморськ", "незалежності", "пересипськ", "котовськ"), "Приморська"),
    (("фудотека", "промприлад", "угринів", "вовчинець", "угорники", "микитинці"), "Фудотека"),
    (("біла церква", "вернадськ"), "БЦ"),
    (("екватор", "кулика"), "ТРЦ Екватор"),
    (("мегамолл", "винница", "вінниця", "600-річчя"), "Мегамолл"),
)

FAR_NAME_MARKERS: tuple[str, ...] = (
    "підвищ",
    "повыш",
    "збільш",
    "дальн",
    "пересипськ",
    "котовськ",
    "пісочин",
    "солоницівка",
    "бабаї",
    "жихор",
    "безлюдівка",
    "лелюки",
    "угринів",
    "вовчинець",
    "угорники",
    "микитинці",
    "краснопілля",
    "дослідне",
    "мирне",
    "дороге",
    "діївка",
    "придніпровськ",
    "північний",
    "золоті ключі",
    "самарівка",
)

FAR_DESC_MARKERS: tuple[str, ...] = (
    "1.5-2",
    "1,5-2",
    "1.5–2",
    "2-2.5",
    "2–2.5",
    "підвищ",
    "збільш",
)


def repo_or_package_root() -> Path:
    return Path(__file__).resolve().parents[1]


def normalize_space(text: str | None) -> str:
    return re.sub(r"[\s\u00a0]+", " ", (text or "").replace("\ufeff", "")).strip()


def resolve_user_data_dir(cli_dir: str | None = None) -> Path:
    if cli_dir:
        return Path(cli_dir)
    env_dir = os.environ.get("ROLLHELPER_ROLLCLUB_USERDATA")
    if env_dir:
        return Path(env_dir)
    local_app_data = os.environ.get("LOCALAPPDATA")
    if local_app_data:
        return Path(local_app_data) / "Programs" / "RollHelper" / "UserData" / "rollclub"
    brand_dir = repo_or_package_root() / "RollHelper" / "brands" / "rollclub"
    if brand_dir.exists():
        return brand_dir
    return repo_or_package_root() / "brands" / "rollclub"


def _read_text_auto_ini(path: Path) -> tuple[str, bool]:
    raw = path.read_bytes()
    if raw.startswith(b"\xff\xfe"):
        return raw.decode("utf-16", errors="replace"), True
    if raw.startswith(b"\xfe\xff"):
        return raw.decode("utf-16", errors="replace"), True
    return raw.decode("utf-8-sig", errors="replace"), False


def resolve_map_id(user_data_dir: Path, cli_map_id: str | None = None) -> str:
    if cli_map_id:
        return cli_map_id.strip()
    env_map_id = os.environ.get("ROLLHELPER_ROLLCLUB_MAP_ID")
    if env_map_id and env_map_id.strip():
        return env_map_id.strip()
    source_ini = user_data_dir / "zones_source.ini"
    if source_ini.is_file():
        text, _ = _read_text_auto_ini(source_ini)
        in_google_map = False
        for raw_line in text.splitlines():
            line = raw_line.strip()
            if not line or line.startswith(";"):
                continue
            if line.startswith("[") and line.endswith("]"):
                in_google_map = line[1:-1].strip().casefold() == "googlemap"
                continue
            if in_google_map and "=" in line:
                key, value = line.split("=", 1)
                if key.strip().casefold() == "mapid" and value.strip():
                    return value.strip()
    return DEFAULT_MAP_ID


class GoogleOnlyRedirect(HTTPRedirectHandler):
    def redirect_request(self, req, fp, code, msg, headers, newurl):
        url = urlsplit(newurl)
        host = (url.hostname or "").lower()
        allowed_host = host in ("www.google.com", "maps.google.com") or host.endswith(".googleusercontent.com")
        if (
            url.scheme != "https"
            or not allowed_host
            or url.port not in (None, 443)
            or url.username
            or url.password
        ):
            raise ValueError(f"Unapproved source redirect: {url.scheme}://{host}")
        return super().redirect_request(req, fp, code, msg, headers, newurl)


def download_kml(map_id: str, timeout: int = 20) -> bytes:
    if not re.fullmatch(r"[A-Za-z0-9_-]{10,128}", map_id):
        raise ValueError("Invalid Google My Maps ID")
    url = "https://www.google.com/maps/d/kml?" + urlencode({"mid": map_id, "forcekml": "1"})
    request = Request(url, headers={"User-Agent": "RollHelper-ZoneSync/1.0"})
    with build_opener(GoogleOnlyRedirect()).open(request, timeout=timeout) as response:
        if getattr(response, "status", 200) != 200:
            raise ValueError(f"Unexpected HTTP status: {getattr(response, 'status', None)}")
        raw = response.read(MAX_BYTES + 1)
    if len(raw) > MAX_BYTES:
        raise ValueError("KML response exceeds size limit")
    return raw


def _local_name(tag: str) -> str:
    return tag.rsplit("}", 1)[-1]


def _find_child_text(element: ET.Element, target: str) -> str:
    for child in element:
        if _local_name(child.tag) == target:
            return normalize_space(child.text)
    return ""


def _parse_coord_pairs(coord_text: str) -> list[tuple[float, float]]:
    pairs: list[tuple[float, float]] = []
    for token in re.split(r"[\r\n\t\s]+", (coord_text or "").strip()):
        if not token:
            continue
        parts = token.split(",")
        if len(parts) < 2:
            continue
        try:
            lon = float(parts[0])
            lat = float(parts[1])
        except ValueError:
            continue
        if LON_MIN <= lon <= LON_MAX and LAT_MIN <= lat <= LAT_MAX:
            pairs.append((lon, lat))
    return pairs


def parse_and_validate_kml(raw: bytes, min_polygons: int = MIN_POLYGONS) -> list[dict]:
    if not raw or not raw.lstrip().startswith(b"<"):
        raise ValueError("Downloaded data is not XML/KML")
    try:
        root = ET.fromstring(raw)
    except ET.ParseError as exc:
        raise ValueError(f"Invalid KML XML: {exc}") from exc

    polygons: list[dict] = []
    for elem in root.iter():
        if _local_name(elem.tag) != "Placemark":
            continue
        poly_elems = [sub for sub in elem.iter() if _local_name(sub.tag) == "Polygon"]
        if not poly_elems:
            continue
        name = _find_child_text(elem, "name")
        description = _find_child_text(elem, "description")
        valid_coords: list[tuple[float, float]] = []
        for poly in poly_elems:
            outer_coords = []
            for sub in poly.iter():
                if _local_name(sub.tag) == "outerBoundaryIs":
                    for coord_el in sub.iter():
                        if _local_name(coord_el.tag) == "coordinates":
                            outer_coords.extend(_parse_coord_pairs(coord_el.text or ""))
            if not outer_coords:
                for coord_el in poly.iter():
                    if _local_name(coord_el.tag) == "coordinates":
                        outer_coords.extend(_parse_coord_pairs(coord_el.text or ""))
                        if outer_coords:
                            break
            if len(outer_coords) >= 3:
                valid_coords = outer_coords
                break
        if name and len(valid_coords) >= 3:
            polygons.append({
                "name": name,
                "description": description,
                "points_count": len(valid_coords),
            })

    if len(polygons) < min_polygons:
        raise ValueError(f"Too few valid delivery polygons in KML: {len(polygons)} < {min_polygons}")
    return polygons


def load_kitchen_kml_keys(kitchens_ini_path: Path | None) -> dict[str, str]:
    keys: dict[str, str] = {}
    if not kitchens_ini_path or not kitchens_ini_path.is_file():
        return keys
    text, _ = _read_text_auto_ini(kitchens_ini_path)
    current = ""
    for raw_line in text.splitlines():
        line = raw_line.strip()
        if not line or line.startswith(";"):
            continue
        if line.startswith("[") and line.endswith("]"):
            current = line[1:-1].strip()
            continue
        if current and "=" in line:
            k, v = line.split("=", 1)
            if k.strip() == "KmlKey" and v.strip():
                keys[current] = v.strip()
    return keys


def infer_zone_mapping(
    name: str,
    description: str = "",
    kitchen_kml_keys: dict[str, str] | None = None,
) -> tuple[str, str]:
    name_norm = normalize_space(name)
    name_low = name_norm.casefold()
    desc_low = normalize_space(description).casefold()

    kitchen = ""
    for needles, canonical_kitchen in KITCHEN_RULES:
        if any(needle in name_low for needle in needles):
            kitchen = canonical_kitchen
            break

    if not kitchen and re.search(r"(?<![а-яіїєґa-z0-9])бц(?![а-яіїєґa-z0-9])", name_low):
        kitchen = "БЦ"

    if not kitchen and kitchen_kml_keys:
        for k_name, kml_key in sorted(kitchen_kml_keys.items(), key=lambda kv: len(kv[1]), reverse=True):
            if kml_key and kml_key.casefold() in name_low:
                kitchen = k_name
                break
        if not kitchen:
            for k_name in sorted(kitchen_kml_keys.keys(), key=len, reverse=True):
                if k_name and k_name.casefold() in name_low:
                    kitchen = k_name
                    break

    is_far = any(marker in name_low for marker in FAR_NAME_MARKERS) or any(
        marker in desc_low for marker in FAR_DESC_MARKERS
    )
    zone_type = "FAR" if is_far else "STANDARD"
    return kitchen, zone_type


def _parse_zones_map_sections(text: str) -> list[dict[str, str]]:
    sections: list[dict[str, str]] = []
    current: dict[str, str] | None = None
    for raw_line in text.splitlines():
        line = raw_line.strip()
        if not line or line.startswith(";"):
            continue
        if line.startswith("[") and line.endswith("]"):
            if current is not None:
                sections.append(current)
            current = {"_section": line[1:-1].strip()}
            continue
        if current is not None and "=" in line:
            key, val = line.split("=", 1)
            current[key.strip()] = val.strip()
    if current is not None:
        sections.append(current)
    return sections


def _atomic_write_bytes(path: Path, data: bytes) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    fd, tmp_name = tempfile.mkstemp(prefix=path.name + ".", dir=path.parent)
    try:
        with os.fdopen(fd, "wb") as stream:
            stream.write(data)
            stream.flush()
            os.fsync(stream.fileno())
        os.replace(tmp_name, path)
    finally:
        if os.path.exists(tmp_name):
            os.unlink(tmp_name)


def update_zones_map(
    map_path: Path,
    polygons: list[dict],
    kitchens_ini_path: Path | None = None,
) -> tuple[int, int]:
    sections: list[dict[str, str]] = []
    was_utf16 = False
    if map_path.is_file():
        existing_text, was_utf16 = _read_text_auto_ini(map_path)
        sections = _parse_zones_map_sections(existing_text)

    used_sections = {sec["_section"].casefold() for sec in sections}
    max_num = 0
    existing_names: set[str] = set()
    for sec in sections:
        m = re.fullmatch(r"Zone(\d+)", sec["_section"], re.I)
        if m:
            max_num = max(max_num, int(m.group(1)))
        if sec.get("Name"):
            existing_names.add(normalize_space(sec["Name"]))

    kitchen_kml_keys = load_kitchen_kml_keys(kitchens_ini_path)
    added_count = 0
    unmapped_count = 0

    for poly in polygons:
        poly_name = normalize_space(poly["name"])
        if not poly_name or poly_name in existing_names:
            continue
        kitchen, ztype = infer_zone_mapping(poly_name, poly.get("description", ""), kitchen_kml_keys)
        if not kitchen:
            unmapped_count += 1
            continue
        max_num += 1
        while f"zone{max_num:03d}" in used_sections:
            max_num += 1
        sec_id = f"Zone{max_num:03d}"
        used_sections.add(sec_id.casefold())
        sections.append({
            "_section": sec_id,
            "Name": poly_name,
            "Kitchen": kitchen,
            "Type": ztype,
        })
        existing_names.add(poly_name)
        added_count += 1

    if added_count > 0 or not map_path.is_file() or not was_utf16:
        if map_path.is_file():
            shutil.copy2(map_path, map_path.with_name("zones_map.previous.ini"))
        lines: list[str] = []
        for sec in sections:
            lines.append(f"[{sec['_section']}]")
            for key, value in sec.items():
                if key == "_section":
                    continue
                lines.append(f"{key}={value}")
            lines.append("")
        content = "\r\n".join(lines)
        encoded = b"\xff\xfe" + content.encode("utf-16-le")
        _atomic_write_bytes(map_path, encoded)

    return added_count, unmapped_count


def _load_state(state_path: Path) -> dict:
    if not state_path.is_file():
        return {}
    try:
        data = json.loads(state_path.read_text(encoding="utf-8-sig"))
        return data if isinstance(data, dict) else {}
    except Exception:
        return {}


def _save_state(state_path: Path, state: dict) -> None:
    payload = (json.dumps(state, ensure_ascii=False, indent=2) + "\n").encode("utf-8")
    _atomic_write_bytes(state_path, payload)


def _append_log(user_data_dir: Path, line: str) -> None:
    log_path = user_data_dir / "zones_sync.log"
    ts = dt.datetime.now().strftime("%Y-%m-%d %H:%M:%S")
    try:
        with log_path.open("a", encoding="utf-8") as fh:
            fh.write(f"[{ts}] {line}\n")
    except OSError:
        pass


def _touch_changed_flag(user_data_dir: Path, local_dt: dt.datetime) -> None:
    flag_path = user_data_dir / "zones_changed.flag"
    _atomic_write_bytes(flag_path, local_dt.strftime("%Y%m%d%H%M%S").encode("ascii"))


def sync_zones(
    user_data_dir: Path,
    map_id: str | None = None,
    force: bool = False,
    max_age_seconds: int = DEFAULT_REFRESH_SECONDS,
    downloader=download_kml,
    now_utc: float | None = None,
    local_now: dt.datetime | None = None,
) -> tuple[int, dict]:
    user_data_dir = Path(user_data_dir)
    user_data_dir.mkdir(parents=True, exist_ok=True)
    effective_map_id = resolve_map_id(user_data_dir, map_id)
    now = time.time() if now_utc is None else float(now_utc)
    local_dt = dt.datetime.now() if local_now is None else local_now
    local_str = local_dt.strftime("%Y-%m-%d %H:%M")

    kml_path = user_data_dir / "zones.kml"
    map_path = user_data_dir / "zones_map.ini"
    kitchens_path = user_data_dir / "RkKitchens.ini"
    state_path = user_data_dir / "zones_sync.json"

    prev_state = _load_state(state_path)

    if not force:
        retry_after = float(prev_state.get("retry_after_utc") or 0)
        if retry_after > now:
            result = dict(prev_state)
            result["status"] = "backoff"
            return 0, result
        last_checked = float(prev_state.get("last_checked_utc") or 0)
        if kml_path.is_file() and map_path.is_file() and last_checked > 0 and (now - last_checked) < max_age_seconds:
            result = dict(prev_state)
            result["status"] = "fresh"
            return 0, result

    try:
        raw_kml = downloader(effective_map_id)
        polygons = parse_and_validate_kml(raw_kml)
    except Exception as exc:
        err_state = {
            "schema": 1,
            "map_id": effective_map_id,
            "last_checked_utc": prev_state.get("last_checked_utc", 0),
            "last_updated_utc": prev_state.get("last_updated_utc", 0),
            "last_checked_local": prev_state.get("last_checked_local", ""),
            "last_updated_local": prev_state.get("last_updated_local", ""),
            "sha256": prev_state.get("sha256", ""),
            "polygon_count": prev_state.get("polygon_count", 0),
            "added_mappings": 0,
            "unmapped_count": prev_state.get("unmapped_count", 0),
            "status": "error",
            "retry_after_utc": now + RETRY_BACKOFF_SECONDS,
            "error": str(exc),
        }
        _save_state(state_path, err_state)
        _append_log(user_data_dir, f"ERROR map_id={effective_map_id}: {exc}")
        return 1, err_state

    new_sha = hashlib.sha256(raw_kml).hexdigest()
    old_sha = ""
    if kml_path.is_file():
        old_sha = hashlib.sha256(kml_path.read_bytes()).hexdigest()

    kml_changed = new_sha != old_sha
    if kml_changed:
        if kml_path.is_file():
            shutil.copy2(kml_path, user_data_dir / "zones.previous.kml")
        _atomic_write_bytes(kml_path, raw_kml)

    added_mappings, unmapped_count = update_zones_map(map_path, polygons, kitchens_path)
    anything_changed = kml_changed or (added_mappings > 0)
    if anything_changed:
        _touch_changed_flag(user_data_dir, local_dt)

    status = "updated" if anything_changed else "unchanged"
    last_updated_utc = now if anything_changed else (prev_state.get("last_updated_utc") or now)
    last_updated_local = local_str if anything_changed else (prev_state.get("last_updated_local") or local_str)

    new_state = {
        "schema": 1,
        "map_id": effective_map_id,
        "last_checked_utc": now,
        "last_updated_utc": last_updated_utc,
        "last_checked_local": local_str,
        "last_updated_local": last_updated_local,
        "sha256": new_sha,
        "polygon_count": len(polygons),
        "added_mappings": added_mappings,
        "unmapped_count": unmapped_count,
        "status": status,
        "retry_after_utc": 0,
        "error": "",
    }
    _save_state(state_path, new_state)
    _append_log(
        user_data_dir,
        f"OK status={status} polygons={len(polygons)} added_mappings={added_mappings} unmapped={unmapped_count} sha256={new_sha[:12]}",
    )
    return 0, new_state


def main() -> int:
    parser = argparse.ArgumentParser(description="Sync RollClub zones.kml and zones_map.ini from Google My Maps")
    parser.add_argument("--user-data", default=None, help="Target UserData\\rollclub directory")
    parser.add_argument("--map-id", default=None, help="Google My Maps mid")
    parser.add_argument("--force", action="store_true", help="Ignore cache TTL and force download")
    parser.add_argument("--quiet", action="store_true", help="Suppress stdout output")
    parser.add_argument("--max-age-seconds", type=int, default=DEFAULT_REFRESH_SECONDS)
    args = parser.parse_args()

    user_data_dir = resolve_user_data_dir(args.user_data)
    exit_code, result = sync_zones(
        user_data_dir=user_data_dir,
        map_id=args.map_id,
        force=args.force,
        max_age_seconds=args.max_age_seconds,
    )
    if not args.quiet:
        print(json.dumps(result, ensure_ascii=False))
    elif exit_code != 0:
        print(f"ERROR: {result.get('error', 'sync failed')}", file=sys.stderr)
    return exit_code


if __name__ == "__main__":
    raise SystemExit(main())
