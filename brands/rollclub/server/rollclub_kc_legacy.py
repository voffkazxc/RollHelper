"""RollClub duty reader preserved from the pre-launcher implementation."""


def _read_cell(control):
    """Read a delivery-grid cell without depending on the mutable bridge module."""
    name = ""
    try:
        name = (control.Name or "").strip()
    except Exception:
        pass

    column = name
    for sep in (" row ", " рядок ", " строка "):
        if sep in column.lower():
            idx = column.lower().find(sep)
            column = column[:idx].strip()
            break

    def read_value(candidate):
        for getter in (
            lambda item: item.GetValuePattern().Value,
            lambda item: item.GetLegacyIAccessiblePattern().Value,
            lambda item: item.GetLegacyIAccessiblePattern().Name,
            lambda item: item.Name,
        ):
            try:
                value = getter(candidate)
                if value and str(value).strip():
                    val_str = str(value).strip()
                    if any(sep in val_str.lower() for sep in (" row ", " рядок ", " строка ")):
                        continue
                    if val_str.lower() == column.lower():
                        continue
                    return val_str
            except Exception:
                pass
        return ""

    value = read_value(control)
    if not value:
        try:
            for child in control.GetChildren():
                value = read_value(child)
                if value:
                    break
        except Exception:
            pass
    return column, value


def _native_control(bridge, hwnd, automation_id):
    """Cold minimized attach: visible native handles still expose their IDs."""
    try:
        import ctypes
        from ctypes import wintypes
        user32 = ctypes.WinDLL("user32")
        user32.GetWindow.argtypes = [wintypes.HWND, wintypes.UINT]
        user32.GetWindow.restype = wintypes.HWND
        user32.GetWindowLongW.argtypes = [wintypes.HWND, ctypes.c_int]
        user32.GetWindowLongW.restype = wintypes.LONG
        pending = [(hwnd, 0)]
        budget = 512
        while pending and budget > 0:
            parent, depth = pending.pop()
            if depth >= 12:
                continue
            child = user32.GetWindow(parent, 5)
            while child and budget > 0:
                budget -= 1
                if user32.GetWindowLongW(child, -16) & 0x10000000:
                    try:
                        candidate = bridge.auto.ControlFromHandle(child)
                        if candidate.AutomationId == automation_id:
                            return candidate
                    except Exception:
                        pass
                    pending.append((child, depth + 1))
                child = user32.GetWindow(child, 2)
    except Exception:
        pass
    return None


def _native_tab_window(bridge, hwnd):
    return _native_control(bridge, hwnd, "tabControlMain")


class _BackgroundBridge:
    """Keep minimized-window caches separate from the legacy foreground reader."""

    def __init__(self, bridge, window, hwnd):
        self._bridge = bridge
        self.window = window
        self.hwnd = hwnd
        self._kc_panel_cache = None
        self._kc_grid_cache = None

    def __getattr__(self, name):
        return getattr(self._bridge, name)

    def _find_by_id(self, control, automation_id, max_depth=12):
        if automation_id == "gridDeliveries":
            grid = _native_control(self._bridge, self.hwnd, automation_id)
            if grid is not None:
                self._bridge._log("KC-BACKGROUND native grid binding hwnd=%s" % self.hwnd)
                return grid
            tab = _native_tab_window(self._bridge, self.hwnd)
            if tab is not None:
                control = tab
                self._bridge._log("KC-BACKGROUND native tab binding hwnd=%s" % self.hwnd)
        return self._bridge._find_by_id(control, automation_id, max_depth=max_depth)


def _parse_int_order_no(value):
    import re
    m = re.search(r"\d+", str(value or ""))
    return int(m.group()) if m else 0


def _resolve_duty_options(check_standard, skip_orders, allow_order):
    req_args = None
    if check_standard is None or skip_orders is None or allow_order is None:
        try:
            from flask import has_request_context, request
            if has_request_context():
                req_args = request.args
        except Exception:
            req_args = None

    if check_standard is None:
        raw_check = (req_args.get("check_standard", "") if req_args is not None else "")
        check_standard = str(raw_check).strip().lower() in ("1", "true", "yes")
    else:
        check_standard = bool(check_standard)

    if skip_orders is None:
        raw_skip = (req_args.get("skip", "") if req_args is not None else "")
        parsed_skip = set()
        for part in str(raw_skip).split(","):
            num = _parse_int_order_no(part.strip())
            if num > 0:
                parsed_skip.add(num)
        skip_orders = parsed_skip
    else:
        skip_orders = {_parse_int_order_no(x) for x in skip_orders if _parse_int_order_no(x) > 0}

    if allow_order is None:
        raw_allow = (req_args.get("allow_order", "") if req_args is not None else "")
        allow_order = _parse_int_order_no(raw_allow)
    else:
        allow_order = _parse_int_order_no(allow_order)

    return check_standard, skip_orders, allow_order


def _get_default_standard_evaluator():
    try:
        import rollclub_kc_duty_standard as std_mod
        return std_mod.evaluate_delivery_standard
    except ImportError:
        import importlib.util
        from pathlib import Path
        mod_path = Path(__file__).with_name("rollclub_kc_duty_standard.py")
        spec = importlib.util.spec_from_file_location("rollclub_kc_duty_standard", mod_path)
        if spec is None or spec.loader is None:
            return None
        std_mod = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(std_mod)
        return std_mod.evaluate_delivery_standard


def read_kc_list_background(
    bridge,
    hwnd,
    check_standard=None,
    skip_orders=None,
    allow_order=None,
    standard_evaluator=None,
):
    """Read the specific Office HWND; never attach to the foreground program."""
    bridge._com_init()
    hwnd = int(hwnd)
    if hwnd <= 0 or bridge.auto is None:
        return {"ok": False, "background_hwnd": hwnd, "error": "Invalid Office HWND or UIA unavailable"}
    try:
        window = bridge.auto.ControlFromHandle(hwnd)
        # A stale/recycled HWND must not inherit another application's cache.
        title = (window.Name or "").lower()
        if "windowsforms" not in (window.ClassName or "").lower() or not (
            "office" in title and ("syrve" in title or "iiko" in title)
        ):
            raise ValueError("HWND is not Syrve/iiko Office")
        pid = window.ProcessId
        cache = getattr(bridge, "_kc_background_reader", None)
        if cache is None or cache[0:2] != (hwnd, pid):
            cache = (hwnd, pid, _BackgroundBridge(bridge, window, hwnd))
            bridge._kc_background_reader = cache
        else:
            cache[2].window = window
        result = read_kc_list(
            cache[2],
            background=True,
            check_standard=check_standard,
            skip_orders=skip_orders,
            allow_order=allow_order,
            standard_evaluator=standard_evaluator,
        )
        return dict(result, background_hwnd=hwnd)
    except Exception as error:
        bridge._kc_background_reader = None
        bridge._log("KC-BACKGROUND read failed: %s" % error)
        return {"ok": False, "background_hwnd": hwnd, "error": str(error)}


def read_kc_list(
    bridge,
    brand="rollclub",
    background=False,
    check_standard=None,
    skip_orders=None,
    allow_order=None,
    standard_evaluator=None,
):
    """Read visible RollClub delivery rows using the original cached UIA flow."""
    import time

    check_standard, skip_orders, allow_order = _resolve_duty_options(
        check_standard, skip_orders, allow_order
    )
    started_at = time.perf_counter()
    grid_ready_at = started_at
    bridge._com_init()
    auto = bridge.auto
    if auto is None:
        return {"ok": False, "error": "uiautomation not installed"}

    data_panel = None
    cached = 0
    try:
        # Background card transitions are checked by the AHK owner. In particular
        # do not recursively scan the entire Office tree on every background poll.
        foreground = None if background else bridge._get_foreground_win()
        if foreground and bridge._find_by_id(foreground, "DeliveryOrderEditControl", max_depth=16) is not None:
            bridge._kc_panel_cache = None
            return {
                "ok": False,
                "error_code": "ACTIVE_ORDER_CARD",
                "error": "Активна карточка заказа, а не список Доставки",
            }
    except Exception:
        pass

    if bridge._kc_panel_cache is not None:
        try:
            cached_children = bridge._kc_panel_cache.GetChildren()
            if cached_children and len(cached_children) > 0:
                data_panel = bridge._kc_panel_cache
                children = cached_children
                cached = 1
            else:
                bridge._kc_panel_cache = None
        except Exception:
            bridge._kc_panel_cache = None

    if data_panel is None:
        grid = getattr(bridge, "_kc_grid_cache", None)
        if grid is not None:
            try:
                _ = grid.AutomationId
                if not background and getattr(grid, "IsOffscreen", False):
                    grid = None
                    bridge._kc_grid_cache = None
                    bridge._kc_panel_cache = None
                else:
                    grect = None if background else getattr(grid, "BoundingRectangle", None)
                    if not background and grect and (grect.width() <= 20 or grect.height() <= 20):
                        grid = None
                        bridge._kc_grid_cache = None
                        bridge._kc_panel_cache = None
            except Exception:
                grid = None
                bridge._kc_grid_cache = None
                bridge._kc_panel_cache = None

        if grid is None:
            window = bridge.window if background else None
            try:
                root = auto.GetRootControl() if not background else None
                for candidate in root.GetChildren() if root is not None else ():
                    class_name = candidate.ClassName or ""
                    if any(
                        blocked in class_name
                        for blocked in (
                            "Chrome_WidgetWin",
                            "MozillaWindowClass",
                            "ApplicationFrameWindow",
                            "EdgeHTML",
                        )
                    ):
                        continue
                    title = (candidate.Name or "").lower()
                    if (
                        "iiko" in title
                        or "syrve" in title
                        or "office" in title
                        or "back" in title
                    ):
                        window = candidate
                        break
            except Exception:
                pass
            if window is None:
                return {"ok": False, "error": "Вікно iiko не знайдено"}

            grid = bridge._find_by_id(window, "gridDeliveries", max_depth=12)
            if grid is None:
                return {
                    "ok": False,
                    "error": "Список Доставки не відкрито (немає gridDeliveries)",
                }
            if not background and getattr(grid, "IsOffscreen", False):
                return {
                    "ok": False,
                    "error": "Вкладка «Доставки» не активна (прихована)",
                }
            bridge._kc_grid_cache = grid

        try:
            grid_children = grid.GetChildren()
            # 1. Primary search: explicitly look for data panel by name, excluding headers/scrollbars
            for child in grid_children:
                cname = (child.Name or "").strip().lower()
                if any(k in cname for k in ("столб", "колонк", "header", "column", "скролл", "scroll")):
                    continue
                if "дан" in cname or "data" in cname:
                    data_panel = child
                    break

            # 2. Structural search: panel whose children are rows with cells
            if data_panel is None:
                for child in grid_children:
                    cname = (child.Name or "").strip().lower()
                    if any(k in cname for k in ("столб", "колонк", "header", "column", "скролл", "scroll")):
                        continue
                    sub = child.GetChildren()
                    if sub and len(sub) > 0:
                        first_sub = sub[0]
                        first_sub_children = first_sub.GetChildren()
                        if first_sub_children and len(first_sub_children) > 1:
                            data_panel = child
                            break
                        first_name = (first_sub.Name or "").lower()
                        if any(k in first_name for k in ("строк", "рядок", "row", "запис", "фильтр", "фільтр", "filter")):
                            data_panel = child
                            break
                        if data_panel is None:
                            data_panel = child
        except Exception:
            pass
        if data_panel is None:
            bridge._kc_grid_cache = None
            return {"ok": False, "error": "Панель данных не знайдено"}
        bridge._kc_panel_cache = data_panel
        try:
            children = data_panel.GetChildren()
        except Exception as error:
            bridge._kc_panel_cache = None
            bridge._kc_grid_cache = None
            return {"ok": False, "error": "get data_panel children: %s" % error}

    grid_ready_at = time.perf_counter()
    needed_columns = ("№", "Номер", "Комментарий", "Коментар", "Оператор", "Статус")
    rows = []
    take = None
    candidates = []
    skipped_count = 0
    busy_count = 0
    callback_count = 0
    new_client_count = 0
    aggregator_count = 0
    cancelled_count = 0
    cell_error_count = 0
    filter_x = 0
    filter_y = 0
    first_row_x = 0
    first_row_y = 0

    for row in children:
        try:
            row_name = (row.Name or "").strip()
            row_name_lower = row_name.lower()
            if "фильтр" in row_name_lower or "фільтр" in row_name_lower or "filter" in row_name_lower:
                try:
                    for cell in row.GetChildren():
                        cname = (cell.Name or "").lower()
                        if cname.startswith("№") or " №" in cname or "№ " in cname or "номер" in cname:
                            crect = None if background else getattr(cell, "BoundingRectangle", None)
                            if crect and crect.width() > 10 and crect.height() > 5:
                                filter_x = int(crect.xcenter())
                                filter_y = int(crect.ycenter())
                                break
                except Exception:
                    pass
                continue

            if any(skip in row_name_lower for skip in ("заголовок", "header", "колонк", "скролл", "scroll", "прокрут")):
                continue

            values = {}
            cell_no_rect = None
            try:
                cells = row.GetChildren()
            except Exception:
                cells = []

            all_cell_texts = []
            for cell in cells:
                name = (cell.Name or "").strip()
                name_lower = name.lower()
                for sep in (" row ", " рядок ", " строка "):
                    if sep in name_lower:
                        idx = name_lower.find(sep)
                        name_lower = name_lower[:idx].strip()
                        break

                col_key = None
                if name_lower.startswith("№") or "номер" in name_lower or "№" in name_lower:
                    col_key = "№"
                    crect = None if background else getattr(cell, "BoundingRectangle", None)
                    if crect and crect.width() > 10 and crect.height() > 5:
                        cell_no_rect = crect
                elif any(k in name_lower for k in ("комент", "коммент", "comment", "примеч", "приміт", "інфо", "инфо", "опис")):
                    col_key = "comment"
                elif "оператор" in name_lower or "operator" in name_lower:
                    col_key = "operator"
                elif "статус" in name_lower or "стан" in name_lower or "status" in name_lower:
                    col_key = "status"
                elif any(k in name_lower for k in ("точк", "подраздел", "підрозділ", "ресторан", "кухн", "point", "branch", "store", "terminal")):
                    col_key = "point"
                elif any(k in name_lower for k in ("тип заказ", "тип замов", "order type")):
                    col_key = "order_type"
                elif any(k in name_lower for k in ("режим обслуж", "способ достав", "спосіб достав", "service mode", "delivery type")):
                    col_key = "service_mode"
                elif "адрес" in name_lower or "address" in name_lower:
                    col_key = "address"

                _, value = _read_cell(cell)
                if value:
                    all_cell_texts.append(value)
                if col_key:
                    values[col_key] = value

            if not values and not any(k in row_name_lower for k in ("строк", "рядок", "row", "запис")):
                continue

            order_no = values.get("№", "")
            if not order_no:
                for cell in cells:
                    _, val = _read_cell(cell)
                    if val and val.strip().isdigit() and 4 <= len(val.strip()) <= 8:
                        order_no = val.strip()
                        if not cell_no_rect:
                            crect = None if background else getattr(cell, "BoundingRectangle", None)
                            if crect and crect.width() > 10 and crect.height() > 5:
                                cell_no_rect = crect
            if first_row_x == 0:
                if cell_no_rect:
                    first_row_x = int(cell_no_rect.xcenter())
                    first_row_y = int(cell_no_rect.ycenter())
                else:
                    try:
                        rrect = None if background else getattr(row, "BoundingRectangle", None)
                        if rrect and rrect.width() > 20 and rrect.height() > 8:
                            first_row_x = int(rrect.left + min(60, rrect.width() // 4))
                            first_row_y = int(rrect.ycenter())
                    except Exception:
                        pass

            delivery = {
                "no": order_no,
                "comment": values.get("comment", ""),
                "operator": values.get("operator", ""),
                "status": values.get("status", ""),
                "point": values.get("point", ""),
                "order_type": values.get("order_type", ""),
                "service_mode": values.get("service_mode", ""),
                "address": values.get("address", ""),
            }
            rows.append(delivery)

            combined_text = (values.get("comment", "") + " " + " ".join(all_cell_texts)).lower()
            is_callback = any(
                w in combined_text
                for w in (
                    "перезвон",
                    "передзвон",
                    "перетелефону",
                    "позвон",
                    "подзвон",
                    "зателефону",
                    "наберіть",
                    "наберите",
                    "дзвонит",
                    "дзвоніть",
                    "звонит",
                    "звоните",
                )
            )

            is_aggregator = any(
                w in combined_text
                for w in (
                    "bolt",
                    "болт",
                    "glovo",
                    "глово",
                    "ракета",
                )
            )

            import re
            is_regular = any(
                w in combined_text
                for w in (
                    "пост-",
                    "пост ",
                    "пост1",
                    "пост2",
                    "пост3",
                    "пост4",
                    "пост5",
                    "пост6",
                    "пост7",
                    "пост8",
                    "пост9",
                    "постійн",
                    "постоян",
                    "post-",
                    "post ",
                )
            ) or bool(re.search(r"\bпост\b", combined_text))

            status = (delivery["status"] or "").lower()
            is_cancelled = any(w in status for w in ("тмен", "касов", "ancel"))
            is_eligible_status = any(w in status for w in ("подтвер", "підтвер", "необраб", "необроб", "не обраб", "не оброб", "нов", "new", "unconfirm"))
            is_closed = any(w in status for w in ("доставл", "закр", "выдан", "видан", "готов", "в пути", "в дороз"))

            if is_cancelled:
                cancelled_count += 1
            elif (delivery["operator"] or "").strip():
                busy_count += 1
            elif is_aggregator:
                aggregator_count += 1
            elif is_closed or (status and not is_eligible_status):
                # Order is already being cooked, delivered, or completed
                pass
            elif is_callback:
                callback_count += 1
            elif not is_regular:
                new_client_count += 1
            elif not delivery["no"]:
                pass
            elif allow_order > 0:
                if _parse_int_order_no(delivery["no"]) == allow_order and take is None:
                    take = delivery
                    if cell_no_rect:
                        take["click_x"] = int(cell_no_rect.xcenter())
                        take["click_y"] = int(cell_no_rect.ycenter())
                    elif first_row_x > 0:
                        take["click_x"] = first_row_x
                        take["click_y"] = first_row_y
                    if not background:
                        break
            elif check_standard:
                num = _parse_int_order_no(delivery["no"])
                if num in skip_orders:
                    skipped_count += 1
                else:
                    if cell_no_rect:
                        delivery["click_x"] = int(cell_no_rect.xcenter())
                        delivery["click_y"] = int(cell_no_rect.ycenter())
                    elif first_row_x > 0:
                        delivery["click_x"] = first_row_x
                        delivery["click_y"] = first_row_y
                    candidates.append(delivery)
            elif take is None:
                take = delivery
                if cell_no_rect:
                    take["click_x"] = int(cell_no_rect.xcenter())
                    take["click_y"] = int(cell_no_rect.ycenter())
                elif first_row_x > 0:
                    take["click_x"] = first_row_x
                    take["click_y"] = first_row_y
                if not background:
                    break
        except Exception:
            continue

    warn = None
    if check_standard and allow_order == 0 and take is None and candidates:
        evaluator = standard_evaluator if standard_evaluator is not None else _get_default_standard_evaluator()
        budget = {"remaining": 2}
        first_warn = None
        for cand in candidates:
            try:
                if evaluator is None:
                    verdict = {
                        "status": "uncertain",
                        "kitchen": "",
                        "mode": "Доставка",
                        "table": "Немає модуля перевірки",
                        "reason": "Модуль rollclub_kc_duty_standard не завантажено",
                    }
                else:
                    verdict = evaluator(cand, geocode_budget=budget)
            except Exception as eval_err:
                verdict = {
                    "status": "uncertain",
                    "kitchen": "",
                    "mode": "Доставка",
                    "table": "Помилка перевірки",
                    "reason": str(eval_err),
                }
            if verdict.get("status") == "standard":
                take = cand
                take["standard_verdict"] = verdict
                break
            if first_warn is None:
                first_warn = (cand, verdict)
        if take is None and first_warn is not None:
            warn_cand, warn_verdict = first_warn
            warn_no_val = _parse_int_order_no(warn_cand.get("no"))
            warn_kitchen = str(warn_verdict.get("kitchen") or "")
            warn_mode = str(warn_verdict.get("mode") or "")
            warn_status = str(warn_verdict.get("status") or "uncertain")
            warn_table = str(warn_verdict.get("table") or "")
            warn_address = str(warn_cand.get("address") or "")
            warn_reason = str(warn_verdict.get("reason") or "")
            detail_parts = [p for p in (warn_kitchen, warn_mode, warn_table) if p]
            warn = {
                "no": warn_no_val,
                "kitchen": warn_kitchen,
                "mode": warn_mode,
                "status": warn_status,
                "table": warn_table,
                "address": warn_address,
                "detail": " · ".join(detail_parts),
                "reason": warn_reason,
            }

    reason = ""
    if take is None:
        if warn is not None:
            reason = "очікує підтвердження (не стандарт): №%d (%s)" % (warn["no"], warn["detail"])
        elif rows and not any(row["no"] for row in rows):
            reason = "рядки знайдені, але значення клітинок не прочитані"
        else:
            reason = (
                "всього %d: зайнято %d, передзвонити %d, нові (без Пост) %d, агрегатори %d, відмінені %d"
                % (
                    len(rows),
                    busy_count,
                    callback_count,
                    new_client_count,
                    aggregator_count,
                    cancelled_count,
                )
            )
            if skipped_count:
                reason += ", пропущено %d" % skipped_count

    info_str = ""
    if take:
        info_str = "TAKE: №%s (op='%s', st='%s', comm='%s')" % (take.get("no"), take.get("operator"), take.get("status"), take.get("comment"))
    elif warn:
        info_str = "WARN: №%s (status='%s', kitchen='%s', mode='%s', table='%s')" % (
            warn["no"],
            warn["status"],
            warn["kitchen"],
            warn["mode"],
            warn["table"],
        )
    elif rows:
        info_str = "NO_TAKE: first=%s" % (", ".join("№%s[%s]" % (r.get("no"), r.get("operator") or "free") for r in rows[:3]))
    else:
        info_str = "ZERO_ROWS (data_panel children: %d)" % len(children)
        if children:
            child_names = [repr(getattr(c, "Name", None)) for c in children[:5]]
            info_str += " names=[%s]" % (", ".join(child_names))

    bridge._log(
        "KC-LIST LEGACY timing s: cached=%d find=%.2f read_rows=%.2f TOTAL=%.2f rows=%d cell_errors=%d | %s"
        % (
            cached,
            grid_ready_at - started_at,
            time.perf_counter() - grid_ready_at,
            time.perf_counter() - started_at,
            len(rows),
            cell_error_count,
            info_str,
        )
    )
    clean_take_no = _parse_int_order_no(take.get("no")) if (take and take.get("no")) else 0

    return {
        "ok": True,
        "count": len(rows),
        "rows": rows,
        "take": take,
        "reason": reason,
        "take_no": clean_take_no,
        "warn_no": warn["no"] if warn else 0,
        "warn_kitchen": warn["kitchen"] if warn else "",
        "warn_mode": warn["mode"] if warn else "",
        "warn_status": warn["status"] if warn else "",
        "warn_table": warn["table"] if warn else "",
        "warn_address": warn["address"] if warn else "",
        "warn_detail": warn["detail"] if warn else "",
        "warn_reason": warn["reason"] if warn else "",
        "filter_x": filter_x,
        "filter_y": filter_y,
        "first_row_x": first_row_x,
        "first_row_y": first_row_y,
    }
