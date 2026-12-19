; Ctrl+F4 for a minimized Syrve. Never use screen input in this file.
; UIA objects belong to the main AHK process; the module marker starts no worker.

RcDutyBgHwnd() {
    ; Deliberately do not use the generic driver's foreground-window fallback.
    WinGet, windows, List, ahk_exe BackOffice.exe
    found := 0
    Loop, %windows% {
        hwnd := windows%A_Index%
        WinGetTitle, title, ahk_id %hwnd%
        if (!RegExMatch(title, "i)(syrve|iiko).*office"))
            continue
        if (found)
            return -1  ; ambiguous: never guess between two offices
        found := hwnd
    }
    return RcDutyBgHandleNumber(found)
}

RcDutyBgHandleNumber(hwnd) {
    ; WinGet returns hexadecimal strings; the HTTP/JSON contract is decimal.
    return Format("{:d}", hwnd + 0)
}

RcDutyBgLog(event, detail := "") {
    FileAppend, % "[" . A_Now . "] " . event . " " . detail . "`n", %A_ScriptDir%\rollclub_duty_background.log, UTF-8
}

RcDutyBgCheck(hwnd) {
    global kcStop, dutyOn, rhPunchBusy, _inDutyTake
    global RcDutyBgGeneration, RcDutyBgRunGeneration, RcDutyBgWasMinimized
    Sleep, -1  ; dispatch a pending stop/manual hotkey before the next UIA action
    if (kcStop || !dutyOn || rhPunchBusy || _inDutyTake || RcDutyBgGeneration != RcDutyBgRunGeneration)
        throw Exception("STOP")
    if (!DllCall("IsWindow", "Ptr", hwnd))
        throw Exception("Вікно Syrve закрито. Запустіть його знову.")
    WinGet, state, MinMax, ahk_id %hwnd%
    if (state = -1)
        RcDutyBgWasMinimized := true
    else if (RcDutyBgWasMinimized)
        throw Exception("Syrve було розгорнуто. Фонове дежурство зупинено.")
}

RcDutyBgWait(hwnd, milliseconds) {
    end := A_TickCount + milliseconds
    while (A_TickCount < end) {
        RcDutyBgCheck(hwnd)
        Sleep, 30
    }
    RcDutyBgCheck(hwnd)
}

RcDutyBgFindId(root, id, maxDepth := 12, ByRef budget := "") {
    if (budget = "")
        budget := 800
    if (!IsObject(root) || maxDepth < 0 || budget-- <= 0)
        return ""
    aid := root.CurrentAutomationId
    if (aid = id)
        return root
    ; Never walk delivery rows while searching the surrounding application UI.
    if (aid = "gridDeliveries")
        return ""
    for _, child in root.FindAllBy("TrueCondition", 2) {
        if IsObject(found := RcDutyBgFindId(child, id, maxDepth - 1, budget))
            return found
    }
    return ""
}

RcDutyBgValue(element) {
    for _, patternName in ["Value", "LegacyIAccessible"] {
        try {
            value := Trim(element.GetCurrentPatternAs(patternName).CurrentValue)
            if (value != "")
                return value
        }
    }
    return ""
}

RcDutyBgRow(panel, orderNo) {
    ; Reacquire rows each time: filtering/refresh changes row identities.
    for _, row in panel.FindAllBy("TrueCondition", 2) {
        name := row.CurrentName
        if RegExMatch(name, "i)(фильтр|фільтр|filter|заголов|header|scroll|скролл)")
            continue
        for _, cell in row.FindAllBy("TrueCondition", 2) {
            column := RegExReplace(cell.CurrentName, "i) (row|рядок|строка) .*", "")
            if (!RegExMatch(column, "i)^(№|номер|number)"))
                continue
            ; Exact equality, not substring matching against JSON or row names.
            if (RcDutyBgValue(cell) == orderNo)
                return {row: row, cell: cell}
        }
    }
    return ""
}

RcDutyBgInvoke(element) {
    ; Selection alone does not open an order. Do not use generic Click(), which
    ; may select rather than open a grid row. Never fall back to screen clicks.
    if (!element.CurrentIsEnabled)
        return false
    try {
        pattern := element.GetCurrentPatternAs("Invoke")
        if IsObject(pattern) {
            if (pattern.Invoke())
                return true
        }
    }
    try {
        pattern := element.GetCurrentPatternAs("LegacyIAccessible")
        action := pattern.CurrentDefaultAction
        if (RegExMatch(action, "i)(open|edit|press|click|откр|редакт|наж|відкр|натис)")) {
            return pattern.DoDefaultAction() ? true : false
        }
    }
    RcDutyBgLog("unsupported_action", "id=" . element.CurrentAutomationId . " name=" . element.CurrentName . " default=" . action)
    return false
}

RcDutyBgAttach(hwnd) {
    global IikoDriver_UiaInstance
    static cached := ""
    WinGet, pid, PID, ahk_id %hwnd%
    if (IsObject(cached) && cached.hwnd = hwnd && cached.pid = pid) {
        try {
            if (cached.grid.CurrentProcessId = pid && cached.panel.FindAllBy("TrueCondition", 2).MaxIndex())
                return cached
        }
    }
    cached := ""
    if (!IikoDriver_InitEngine())
        throw Exception("UI Automation недоступна.")
    window := IikoDriver_UiaInstance.ElementFromHandle(hwnd)
    ; One native cold lookup; a generic bounded walk may exhaust its budget on
    ; unrelated controls before reaching the actual delivery workspace.
    workspace := window.FindFirstBy("AutomationId=tabControlMain")
    if (!IsObject(workspace))
        workspace := RcDutyBgNativeFind(IikoDriver_UiaInstance, hwnd, "tabControlMain")
    if (!IsObject(workspace))
        throw Exception("Не знайдено робочу область Syrve tabControlMain.")
    grid := workspace.FindFirstBy("AutomationId=gridDeliveries")
    if (!IsObject(grid))
        grid := RcDutyBgNativeFind(IikoDriver_UiaInstance, workspace.CurrentNativeWindowHandle, "gridDeliveries")
    if (!IsObject(grid))
        throw Exception("Відкрийте вкладку Доставки перед згортанням Syrve.")
    panel := ""
    for _, child in grid.FindAllBy("TrueCondition", 2) {
        if RegExMatch(child.CurrentName, "i)(данных|даних|data)") {
            panel := child
            break
        }
    }
    if (!IsObject(panel))
        throw Exception("Syrve не надає таблицю згорнутого вікна через UIA.")
    cached := {hwnd: hwnd, pid: pid, window: window, grid: grid, panel: panel, workspace: workspace}
    RcDutyBgLog("attached", "hwnd=" . hwnd . " pid=" . pid . " mode=native_scenario")
    return cached
}

RcDutyBgNativeFind(uia, hwnd, automationId, depth := 12, ByRef budget := "") {
    if (budget = "")
        budget := 512
    if (!hwnd || depth <= 0 || budget <= 0)
        return ""
    child := DllCall("GetWindow", "Ptr", hwnd, "UInt", 5, "Ptr")
    while (child && budget > 0) {
        budget--
        if (DllCall("GetWindowLong", "Ptr", child, "Int", -16, "UInt") & 0x10000000) {
            skipChildren := false
            try {
                element := uia.ElementFromHandle(child)
                childId := element.CurrentAutomationId
                if (childId = automationId)
                    return element
                skipChildren := (childId = "gridDeliveries")
            }
            if (!skipChildren) {
                found := RcDutyBgNativeFind(uia, child, automationId, depth - 1, budget)
                if IsObject(found)
                    return found
            }
        }
        child := DllCall("GetWindow", "Ptr", child, "UInt", 2, "Ptr")
    }
    return ""
}

RcDutyBgWorkspaceElement(context, automationId) {
    global IikoDriver_UiaInstance
    element := context.workspace.FindFirstBy("AutomationId=" . automationId)
    if IsObject(element)
        return element
    budget := 128
    return RcDutyBgNativeFind(IikoDriver_UiaInstance, context.workspace.CurrentNativeWindowHandle, automationId, 8, budget)
}

RcDutyBgTabSnapshot(workspace) {
    snapshot := ""
    tabHwnd := workspace.CurrentNativeWindowHandle
    ; Read active native page windows directly. RestoTabControl deliberately
    ; suppresses accessible tab headers, and a cached UIA page can lag behind.
    child := DllCall("GetWindow", "Ptr", tabHwnd, "UInt", 5, "Ptr")
    Loop, 64 {
        if (!child)
            break
        if (DllCall("GetWindowLong", "Ptr", child, "Int", -16, "UInt") & 0x10000000) {
            VarSetCapacity(title, 1024, 0)
            DllCall("GetWindowTextW", "Ptr", child, "Ptr", &title, "Int", 512)
            name := Trim(StrGet(&title, "UTF-16"))
            if (name != "")
                snapshot .= name . "|"
        }
        child := DllCall("GetWindow", "Ptr", child, "UInt", 2, "Ptr")
    }
    if (snapshot != "")
        return snapshot
    for _, pane in workspace.FindAllBy("TrueCondition", 2) {
        name := Trim(pane.CurrentName)
        if (name != "")
            snapshot .= name . "|"
    }
    if (snapshot = "")
        throw Exception("Syrve не надав стан активної вкладки.")
    return snapshot
}

RcDutyBgCtrlTab(tabHwnd) {
    VarSetCapacity(className, 512, 0)
    DllCall("GetClassNameW", "Ptr", tabHwnd, "Ptr", &className, "Int", 256)
    if (!RegExMatch(StrGet(&className, "UTF-16"), "^WindowsForms10\."))
        throw Exception("Команда Ctrl+Tab дозволена лише для WinForms Syrve.")
    ; WinForms-specific adapter, not a general virtual-key message:
    ; Control.ProcessKeyEventArgs constructs KeyEventArgs from WParam.
    ; Keys.Control|Keys.Tab (0x20009) invokes the existing KeyDown handler
    ; synchronously without posting modifier messages or changing keyboard state.
    result := 0
    if (!DllCall("SendMessageTimeoutW", "Ptr", tabHwnd, "UInt", 0x100, "Ptr", 0x20009, "Ptr", 0x000F0001, "UInt", 3, "UInt", 4500, "PtrP", result, "Ptr"))
        throw Exception("Syrve не підтвердив обробку Ctrl+Tab. Дежурство зупинено.")
    if (!DllCall("SendMessageTimeoutW", "Ptr", tabHwnd, "UInt", 0x101, "Ptr", 0x20009, "Ptr", 0xC00F0001, "UInt", 3, "UInt", 4500, "PtrP", result, "Ptr"))
        throw Exception("Syrve не підтвердив завершення Ctrl+Tab.")
    RcDutyBgLog("ctrl_tab_ack", "tab=" . tabHwnd . " mode=winforms_sync")
}

RcDutyBgAwaitTab(workspace, before, wantOriginal) {
    deadline := A_TickCount + 4000
    while (A_TickCount < deadline) {
        current := RcDutyBgTabSnapshot(workspace)
        if ((wantOriginal && current = before) || (!wantOriginal && current != before))
            return current
        Sleep, 30
    }
    RcDutyBgLog("refresh_wait_timeout", "original=" . before . " current=" . current . " returning=" . wantOriginal)
    throw Exception("Syrve не підтвердив перехід вкладки. Перевірте журнал refresh_result.")
}

RcDutyBgGridIsActive(context) {
    child := context.grid.CurrentNativeWindowHandle
    workspaceHwnd := context.workspace.CurrentNativeWindowHandle
    Loop, 20 {
        if (!child)
            return false
        if (child = workspaceHwnd)
            return true
        if (!(DllCall("GetWindowLong", "Ptr", child, "Int", -16, "UInt") & 0x10000000))
            return false
        child := DllCall("GetParent", "Ptr", child, "Ptr")
    }
    return false
}

RcDutyBgRefresh(hwnd, workspace) {
    RcDutyBgCheck(hwnd)
    tabHwnd := workspace.CurrentNativeWindowHandle
    if (!tabHwnd || !DllCall("IsChild", "Ptr", hwnd, "Ptr", tabHwnd))
        throw Exception("Не знайдено нативний tabControlMain для оновлення.")
    beforeTab := RcDutyBgTabSnapshot(workspace)
    RcDutyBgLog("refresh_begin", "hwnd=" . hwnd . " tab=" . tabHwnd . " page=" . beforeTab)
    RcDutyBgCtrlTab(tabHwnd)
    ; Do not issue the return until the outward transition is actually visible.
    ; Finish the UI-only round trip before honoring a stop (never leave a tab
    ; switch queued to execute later during the operator's next action).
    middleTab := RcDutyBgAwaitTab(workspace, beforeTab, false)
    RcDutyBgCtrlTab(tabHwnd)
    afterTab := RcDutyBgAwaitTab(workspace, beforeTab, true)
    RcDutyBgLog("refresh_result", "before=" . beforeTab . " middle=" . middleTab . " after=" . afterTab)
    if (middleTab = "" || middleTab = beforeTab || afterTab != beforeTab)
        throw Exception("Фоновий Ctrl+Tab не підтверджено. Перевірте журнал refresh_result.")
    RcDutyBgCheck(hwnd)
    RcDutyBgLog("refresh_complete", "hwnd=" . hwnd)
}

RcDutyBgClientPoint(element, controlHwnd) {
    previousDpi := DllCall("SetThreadDpiAwarenessContext", "Ptr", -4, "Ptr")
    try {
        rect := element.CurrentBoundingRectangle
        if (rect.r <= rect.l || rect.b <= rect.t)
            throw Exception("Syrve не надав геометрію елемента згорнутого вікна.")
        VarSetCapacity(point, 8, 0)
        NumPut(Floor((rect.l + rect.r) / 2), point, 0, "Int")
        NumPut(Floor((rect.t + rect.b) / 2), point, 4, "Int")
        if (!DllCall("ScreenToClient", "Ptr", controlHwnd, "Ptr", &point))
            throw Exception("Не вдалося визначити координати всередині таблиці.")
        VarSetCapacity(client, 16, 0)
        if (!DllCall("GetClientRect", "Ptr", controlHwnd, "Ptr", &client))
            throw Exception("Таблиця Syrve недоступна.")
        x := NumGet(point, 0, "Int"), y := NumGet(point, 4, "Int")
        if (x < 0 || y < 0 || x >= NumGet(client, 8, "Int") || y >= NumGet(client, 12, "Int"))
            throw Exception("Координати поза таблицею. Фоновий клік скасовано.")
        return {x: x, y: y, packed: (x & 0xFFFF) | ((y & 0xFFFF) << 16)}
    } finally {
        if (previousDpi)
            DllCall("SetThreadDpiAwarenessContext", "Ptr", previousDpi, "Ptr")
    }
}

RcDutyBgMouseMessage(controlHwnd, point, doubleClick := false) {
    ; Exact native click/double-click sequence; no desktop cursor movement.
    messages := doubleClick ? [0x201, 0x202, 0x203, 0x202] : [0x201, 0x202]
    for _, message in messages {
        buttons := (message = 0x201 || message = 0x203) ? 1 : 0
        if (!DllCall("PostMessage", "Ptr", controlHwnd, "UInt", message, "Ptr", buttons, "Ptr", point.packed))
            throw Exception("Syrve відхилив фонову команду миші.")
    }
}

RcDutyBgWaitModifiersFree(hwnd, timeoutMs := 700) {
    deadline := A_TickCount + timeoutMs
    while (A_TickCount < deadline) {
        if (!GetKeyState("Alt", "P") && !GetKeyState("Ctrl", "P") && !GetKeyState("Shift", "P"))
            return true
        RcDutyBgWait(hwnd, 30)
    }
    return false
}

RcDutyBgClearFilterSafe(hwnd, context) {
    try {
        RcDutyBgFilter(hwnd, context, "")
        return true
    } catch clearErr {
        RcDutyBgLog("filter_clear_failed", clearErr.Message)
        return false
    }
}

RcDutyBgOpenRow(hwnd, grid, cell, expectedNumber) {
    RcDutyBgCheck(hwnd)
    gridHwnd := grid.CurrentNativeWindowHandle
    if (!gridHwnd || !DllCall("IsChild", "Ptr", hwnd, "Ptr", gridHwnd))
        throw Exception("Таблиця замовлень недоступна.")
    if (RcDutyBgValue(cell) != expectedNumber)
        throw Exception("Номер рядка змінився. Відкриття скасовано.")
    point := RcDutyBgClientPoint(cell, gridHwnd)
    ; RestoGrid's double-click handler hit-tests Cursor.Position, ignoring the
    ; message's client point. A single click selects the row, then its existing
    ; Enter/ContextAction EDIT handler opens it without moving the cursor.
    RcDutyBgLog("row_select", "order=" . expectedNumber . " grid=" . gridHwnd . " x=" . point.x . " y=" . point.y)
    RcDutyBgMouseMessage(gridHwnd, point)
    RcDutyBgWait(hwnd, 150)
    if (RcDutyBgValue(cell) != expectedNumber)
        throw Exception("Рядок замовлення змінився після вибору.")
    RcDutyBgWaitModifiersFree(hwnd)
    previousDelay := A_KeyDelay, previousDuration := A_KeyDuration
    try {
        RcDutyBgCheck(hwnd)
        SetKeyDelay, 30, 30
        ControlSend, ahk_parent, {Enter}, ahk_id %gridHwnd%
        if (ErrorLevel)
            throw Exception("Syrve не прийняв команду відкриття рядка.")
        RcDutyBgLog("row_enter_sent", "order=" . expectedNumber . " grid=" . gridHwnd)
    } finally {
        SetKeyDelay, %previousDelay%, %previousDuration%
    }
}

RcDutyBgEditorContains(editorHwnd, gridHwnd, point) {
    previousDpi := DllCall("SetThreadDpiAwarenessContext", "Ptr", -4, "Ptr")
    try {
        VarSetCapacity(rect, 16)
        if (!DllCall("GetWindowRect", "Ptr", editorHwnd, "Ptr", &rect))
            return false
        DllCall("MapWindowPoints", "Ptr", 0, "Ptr", gridHwnd, "Ptr", &rect, "UInt", 2)
        return point.x >= NumGet(rect, 0, "Int") && point.x < NumGet(rect, 8, "Int")
            && point.y >= NumGet(rect, 4, "Int") && point.y < NumGet(rect, 12, "Int")
    } finally {
        if (previousDpi)
            DllCall("SetThreadDpiAwarenessContext", "Ptr", previousDpi, "Ptr")
    }
}

RcDutyBgFilter(hwnd, context, value) {
    gridHwnd := context.grid.CurrentNativeWindowHandle
    if (!gridHwnd || !DllCall("IsChild", "Ptr", hwnd, "Ptr", gridHwnd))
        throw Exception("Не знайдено нативну таблицю Syrve.")
    filter := ""
    for _, row in context.panel.FindAllBy("TrueCondition", 2) {
        if (!RegExMatch(row.CurrentName, "i)(фильтр|фільтр|filter)"))
            continue
        for _, cell in row.FindAllBy("TrueCondition", 2) {
            if RegExMatch(cell.CurrentName, "i)^(№|номер|number)") {
                filter := cell
                break
            }
        }
        break
    }
    if (!IsObject(filter))
        throw Exception("Не знайдено фільтр номера замовлення.")
    point := RcDutyBgClientPoint(filter, gridHwnd)
    RcDutyBgCheck(hwnd)
    RcDutyBgMouseMessage(gridHwnd, point)
    RcDutyBgWait(hwnd, 150)
    editorHwnd := 0
    for _, editor in context.grid.FindAllBy("ControlType=Edit") {
        candidate := editor.CurrentNativeWindowHandle
        if (!candidate || !editor.CurrentIsEnabled || !DllCall("IsChild", "Ptr", gridHwnd, "Ptr", candidate))
            continue
        ; Test the editor's own visible style, not IsOffscreen or parent state.
        if (!(DllCall("GetWindowLong", "Ptr", candidate, "Int", -16, "UInt") & 0x10000000))
            continue
        if (!RcDutyBgEditorContains(candidate, gridHwnd, point))
            continue
        if (editorHwnd) {
            ; DevExpress can expose both a wrapper and its native inner Edit.
            if (DllCall("IsChild", "Ptr", candidate, "Ptr", editorHwnd))
                continue
            if (!DllCall("IsChild", "Ptr", editorHwnd, "Ptr", candidate))
                throw Exception("Неоднозначний редактор фільтра. Введення скасовано.")
        }
        editorHwnd := candidate
    }
    if (!editorHwnd)
        throw Exception("Syrve не відкрив нативний редактор фільтра.")
    RcDutyBgCheck(hwnd)
    ControlSetText,, %value%, ahk_id %editorHwnd%
    if (ErrorLevel)
        throw Exception("Не вдалося змінити фільтр номера.")
    RcDutyBgWaitModifiersFree(hwnd)
    ControlSend, ahk_parent, {Enter}, ahk_id %editorHwnd%
    if (ErrorLevel)
        throw Exception("Не вдалося застосувати фільтр номера.")
    RcDutyBgWait(hwnd, 200)
    RcDutyBgLog("filter_applied", "number=" . value . " editor=" . editorHwnd)
}

RcDutyBgRead(hwnd, extraQuery := "") {
    global RH_SERVER
    hwnd := RcDutyBgHandleNumber(hwnd)
    RcDutyBgCheck(hwnd)
    ; Async HTTP keeps Ctrl+F4/manual hotkeys responsive during a cold UIA read.
    request := ComObjCreate("WinHttp.WinHttpRequest.5.1")
    request.Open("GET", RH_SERVER . "/api/iiko/kc-list?background_hwnd=" . hwnd . extraQuery, true)
    request.SetProxy(1)
    request.SetTimeouts(1500, 1500, 12000, 12000)
    request.Send()
    deadline := A_TickCount + 12500
    try {
        while (!request.WaitForResponse(0)) {
            RcDutyBgCheck(hwnd)
            if (A_TickCount >= deadline)
                throw Exception("Сервер не відповів. Перезапустіть RollClub через лаунчер.")
            Sleep, 30
        }
        response := request.ResponseText
    } catch error {
        request.Abort()
        throw error
    }
    RcDutyBgCheck(hwnd)
    if (!RegExMatch(response, """background_hwnd""\s*:\s*" . hwnd . "\s*[,}]"))
        throw Exception("Сервер не підтвердив фонове читання Syrve. Оновіть пакет RollClub.")
    if (!RegExMatch(response, """ok""\s*:\s*true"))
        throw Exception("Не вдалося прочитати згорнутий Syrve. Відкрийте вкладку Доставки і повторіть.")
    return response
}

RcDutyBgNumber(response, key) {
    RegExMatch(response, """" . key . """\s*:\s*(\d+)", match)
    return match1 + 0
}

RcDutyBgString(response, key) {
    if (!RegExMatch(response, """" . key . """\s*:\s*""((?:[^""\\]|\\.)*)""", match))
        return ""
    raw := match1
    out := ""
    pos := 1
    len := StrLen(raw)
    while (pos <= len) {
        ch := SubStr(raw, pos, 1)
        if (ch = "\" && pos < len) {
            nxt := SubStr(raw, pos + 1, 1)
            if (nxt = """" || nxt = "\" || nxt = "/") {
                out .= nxt
                pos += 2
                continue
            } else if (nxt = "n") {
                out .= "`n"
                pos += 2
                continue
            } else if (nxt = "r") {
                out .= "`r"
                pos += 2
                continue
            } else if (nxt = "t") {
                out .= "`t"
                pos += 2
                continue
            } else if (nxt = "u" && pos + 5 <= len) {
                hex := SubStr(raw, pos + 2, 4)
                if RegExMatch(hex, "^[0-9A-Fa-f]{4}$") {
                    out .= Chr("0x" . hex)
                    pos += 6
                    continue
                }
            }
        }
        out .= ch
        pos += 1
    }
    return out
}

RcDutyBgSkipQuery() {
    global RcDutySkippedOrders
    if (!IsObject(RcDutySkippedOrders))
        return ""
    csv := ""
    for orderNo, flag in RcDutySkippedOrders {
        if (flag && orderNo + 0 > 0)
            csv .= (csv != "" ? "," : "") . (orderNo + 0)
    }
    return (csv != "") ? ("&skip=" . csv) : ""
}

RcDutyBgConflict(hwnd) {
    WinGet, targetPid, PID, ahk_id %hwnd%
    WinGet, dialogs, List, ahk_class #32770 ahk_pid %targetPid%
    Loop, %dialogs% {
        dialog := dialogs%A_Index%
        WinGetTitle, title, ahk_id %dialog%
        WinGetText, text, ahk_id %dialog%
        if (RegExMatch(title, "i)^(Подтверждение|Підтвердження)$") || RegExMatch(text, "is)(доставка|замовлення|заказ).{0,240}(обрабатыва|обробля|оператор)"))
            return dialog
    }
    return 0
}

RcDutyBgRejectConflict(dialog) {
    global IikoDriver_UiaInstance
    root := IikoDriver_UiaInstance.ElementFromHandle(dialog)
    for _, button in root.FindAllBy("ControlType=Button") {
        if (RegExMatch(button.CurrentName, "i)^(&?Нет|&?Ні|&?No)$") && RcDutyBgInvoke(button))
            return true
    }
    return false
}

RcDutyBgBookOrder(hwnd, context, orderNo, ByRef bookedNo, verifyQuery := "") {
    global IikoDriver_UiaInstance
    RcDutyBgFilter(hwnd, context, orderNo)
    ; Preserve the original filter-and-verify barrier before opening anything.
    deadline := A_TickCount + 2500
    while (A_TickCount < deadline) {
        response := RcDutyBgRead(hwnd, verifyQuery)
        if (RcDutyBgNumber(response, "count") = 1 && RcDutyBgNumber(response, "take_no") = orderNo)
            break
        RcDutyBgWait(hwnd, 150)
    }
    response := RcDutyBgRead(hwnd, verifyQuery)
    if (RcDutyBgNumber(response, "count") != 1 || RcDutyBgNumber(response, "take_no") != orderNo)
    {
        RcDutyBgClearFilterSafe(hwnd, context)
        if (RcDutyBgNumber(response, "count") = 1 && RcDutyBgNumber(response, "take_no") = 0)
            throw Exception("Замовлення №" . orderNo . " вже зайняв інший оператор або воно недоступне.")
        throw Exception("Список не звузився до потрібного номера. Замовлення не відкриваю.")
    }
    target := RcDutyBgRow(context.panel, orderNo)
    if (!IsObject(target))
        throw Exception("Рядок замовлення змінився. Перезапустіть дежурство.")
    RcDutyBgCheck(hwnd)
    RcDutyBgLog("opening", "order=" . orderNo . " hwnd=" . hwnd)
    RcDutyBgOpenRow(hwnd, context.grid, target.cell, orderNo)
    RcDutyBgLog("open_requested", "order=" . orderNo)
    deadline := A_TickCount + 4000
    card := ""
    while (A_TickCount < deadline) {
        RcDutyBgCheck(hwnd)
        dialog := RcDutyBgConflict(hwnd)
        if (dialog) {
            rejected := RcDutyBgRejectConflict(dialog)
            RcDutyBgLog("operator_conflict", "order=" . orderNo . " rejected=" . rejected)
            try RcDutyBgWait(hwnd, 150)
            RcDutyBgClearFilterSafe(hwnd, context)
            throw Exception("Замовлення зайняв інший оператор. Дежурство зупинено.")
        }
        card := RcDutyBgWorkspaceElement(context, "DeliveryOrderEditControl")
        if IsObject(card)
            break
        RcDutyBgWait(hwnd, 100)
    }
    if (!IsObject(card)) {
        RcDutyBgLog("card_timeout", "order=" . orderNo)
        RcDutyBgClearFilterSafe(hwnd, context)
        throw Exception("Відкриття картки не підтверджено. Перевірте Syrve.")
    }
    ; Give the operator-conflict dialog the same grace period as the legacy path.
    deadline := A_TickCount + 2000
    while (A_TickCount < deadline) {
        RcDutyBgWait(hwnd, 80)
        if (dialog := RcDutyBgConflict(hwnd)) {
            rejected := RcDutyBgRejectConflict(dialog)
            RcDutyBgLog("operator_conflict", "order=" . orderNo . " rejected=" . rejected)
            try RcDutyBgWait(hwnd, 150)
            RcDutyBgClearFilterSafe(hwnd, context)
            throw Exception("Замовлення зайняв інший оператор. Дежурство зупинено.")
        }
    }
    close := card.FindFirstBy("AutomationId=buttonClose")
    if (!IsObject(close))
        close := RcDutyBgNativeFind(IikoDriver_UiaInstance, card.CurrentNativeWindowHandle, "buttonClose", 8)
    RcDutyBgCheck(hwnd)
    RcDutyBgLog("closing", "order=" . orderNo . " hwnd=" . hwnd)
    if (!IsObject(close) || !RcDutyBgInvoke(close))
        throw Exception("Не вдалося закрити картку через UIA. Перевірте Syrve.")
    deadline := A_TickCount + 4000
    closedAt := 0
    refreshedOnce := false
    while (A_TickCount < deadline) {
        RcDutyBgWait(hwnd, 100)
        if (!IsObject(RcDutyBgWorkspaceElement(context, "DeliveryOrderEditControl"))) {
            if (!closedAt)
                closedAt := A_TickCount
            ; Verify the Operator column while the grid is still filtered to this 1 order
            ; so it cannot disappear off-screen before verification.
            target := RcDutyBgRow(context.panel, orderNo)
            if (IsObject(target)) {
                for _, cell in target.row.FindAllBy("TrueCondition", 2) {
                    if (RegExMatch(cell.CurrentName, "i)^(оператор|operator)") && RcDutyBgValue(cell) != "") {
                        RcDutyBgClearFilterSafe(hwnd, context)
                        RcDutyBgLog("filter_cleared", "order=" . orderNo)
                        bookedNo := orderNo
                        RcDutyBgLog("booked_verified", "order=" . orderNo)
                        return 1
                    }
                }
            }
            if (!refreshedOnce && (A_TickCount - closedAt) >= 1500) {
                refreshedOnce := true
                try {
                    RcDutyBgRefresh(hwnd, context.workspace)
                    context := RcDutyBgAttach(hwnd)
                }
            }
        }
    }
    RcDutyBgClearFilterSafe(hwnd, context)
    throw Exception("Бронювання №" . orderNo . " не підтверджено в таблиці. Перевірте Syrve.")
}

RcDutyBgBookConfirmed(hwnd, orderNo, ByRef bookedNo) {
    RcDutyBgCheck(hwnd)
    context := RcDutyBgAttach(hwnd)
    if IsObject(RcDutyBgWorkspaceElement(context, "DeliveryOrderEditControl"))
        throw Exception("У Syrve відкрита картка. Закрийте її перед бронюванням.")
    if (RcDutyBgConflict(hwnd))
        throw Exception("У Syrve відкрито підтвердження. Закрийте його перед бронюванням.")
    if (!RcDutyBgGridIsActive(context))
        throw Exception("Відкрийте вкладку Доставки перед бронюванням.")
    RcDutyBgRefresh(hwnd, context.workspace)
    context := RcDutyBgAttach(hwnd)
    return RcDutyBgBookOrder(hwnd, context, orderNo, bookedNo, "&allow_order=" . orderNo)
}

RcDutyBgRecoverDeliveryTab(hwnd, context) {
    if (RcDutyBgGridIsActive(context))
        return true
    try {
        RcDutyBgWait(hwnd, 200)
        if (RcDutyBgGridIsActive(context))
            return true
        recoveryTab := context.workspace.CurrentNativeWindowHandle
        if (!recoveryTab || !DllCall("IsChild", "Ptr", hwnd, "Ptr", recoveryTab))
            return false
        RcDutyBgCtrlTab(recoveryTab)
        deadline := A_TickCount + 1500
        while (A_TickCount < deadline) {
            if (RcDutyBgGridIsActive(context))
                return true
            RcDutyBgWait(hwnd, 50)
        }
    } catch {
        return false
    }
    return RcDutyBgGridIsActive(context)
}

RcDutyBgCycle(hwnd, ByRef bookedNo) {
    global DUTY_STANDARD_ONLY, RcDutyBgWarn
    static transientRefreshLag := 0
    RcDutyBgWarn := ""
    RcDutyBgCheck(hwnd)
    context := RcDutyBgAttach(hwnd)
    if IsObject(RcDutyBgWorkspaceElement(context, "DeliveryOrderEditControl"))
        throw Exception("У Syrve відкрита картка. Закрийте її перед дежурством.")
    if (RcDutyBgConflict(hwnd))
        throw Exception("У Syrve відкрито підтвердження. Закрийте його перед дежурством.")
    if (!RcDutyBgGridIsActive(context))
        throw Exception("Відкрийте Доставки перед запуском дежурства. Інша вкладка не змінюється.")
    try {
        RcDutyBgRefresh(hwnd, context.workspace)
        transientRefreshLag := 0
    } catch refreshErr {
        if (refreshErr.Message = "STOP")
            throw refreshErr
        if (InStr(refreshErr.Message, "Ctrl+Tab") || InStr(refreshErr.Message, "перехід вкладки")) {
            transientRefreshLag++
            RcDutyBgLog("refresh_transient_lag", "count=" . transientRefreshLag . " err=" . refreshErr.Message)
            if (transientRefreshLag <= 2 && RcDutyBgRecoverDeliveryTab(hwnd, context))
                return 0
            transientRefreshLag := 0
            throw refreshErr
        }
        transientRefreshLag := 0
        throw refreshErr
    }
    context := RcDutyBgAttach(hwnd)
    stdOnly := (DUTY_STANDARD_ONLY = "" ? 1 : DUTY_STANDARD_ONLY + 0)
    scanQuery := stdOnly ? ("&check_standard=1" . RcDutyBgSkipQuery()) : ""
    response := RcDutyBgRead(hwnd, scanQuery)
    orderNo := RcDutyBgNumber(response, "take_no")
    warnNo := stdOnly ? RcDutyBgNumber(response, "warn_no") : 0
    RcDutyBgLog("scan", "hwnd=" . hwnd . " take_no=" . orderNo . " warn_no=" . warnNo . " std_only=" . stdOnly)
    if (orderNo > 0)
        return RcDutyBgBookOrder(hwnd, context, orderNo, bookedNo, "&allow_order=" . orderNo)
    if (warnNo > 0) {
        RcDutyBgWarn := {no: warnNo
            , kitchen: RcDutyBgString(response, "warn_kitchen")
            , mode: RcDutyBgString(response, "warn_mode")
            , status: RcDutyBgString(response, "warn_status")
            , table: RcDutyBgString(response, "warn_table")
            , address: RcDutyBgString(response, "warn_address")
            , detail: RcDutyBgString(response, "warn_detail")
            , reason: RcDutyBgString(response, "warn_reason")
            , hwnd: hwnd}
        RcDutyBgLog("warn_candidate", "order=" . warnNo . " status=" . RcDutyBgWarn.status . " detail=" . RcDutyBgWarn.detail)
        return 2
    }
    return 0
}
