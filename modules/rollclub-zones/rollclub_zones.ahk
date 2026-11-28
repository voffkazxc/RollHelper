#Requires AutoHotkey v1.1
#NoEnv
#SingleInstance Force
SendMode Input
SetWorkingDir %A_ScriptDir%
FileEncoding, UTF-8

global ZonesUserDir := RcZonesUserDataDir()
RcZonesEnsureDefaults()
RcZonesShow()
return

RcZonesShow() {
    global ZonesUserDir

    Gui, Zones:Destroy
    Gui, Zones:+AlwaysOnTop +ToolWindow +OwnDialogs
    Gui, Zones:Color, F5F6F8
    Gui, Zones:Font, s10 bold c1F2937, Segoe UI
    Gui, Zones:Add, Text, x16 y14 w420 h24, Зони доставки RollClub
    Gui, Zones:Font, s8 norm c667085, Segoe UI
    Gui, Zones:Add, Text, x16 y40 w488 h34, Дані зберігаються окремо від версії RollClub і не затираються при оновленні.

    status := RcZonesStatusText()
    Gui, Zones:Font, s9 norm c1F2937, Consolas
    Gui, Zones:Add, Edit, x16 y82 w488 h148 ReadOnly -Wrap vZonesStatus, %status%

    Gui, Zones:Font, s9 bold c1F2937, Segoe UI
    Gui, Zones:Add, Button, x16 y242 w156 h34 gRcZonesSyncMap, Оновити карту з Google
    Gui, Zones:Add, Button, x182 y242 w156 h34 gRcZonesLoadKml, Завантажити KML
    Gui, Zones:Add, Button, x348 y242 w156 h34 gRcZonesSyncGoogle, Оновити кухні
    Gui, Zones:Add, Button, x16 y286 w156 h34 gRcZonesOpenFolder, Відкрити папку зон
    Gui, Zones:Add, Button, x182 y286 w156 h34 gRcZonesOpenKitchens, Відкрити кухні
    Gui, Zones:Add, Button, x348 y286 w156 h34 gRcZonesRefresh, Оновити статус
    Gui, Zones:Add, Button, x348 y330 w156 h32 gRcZonesClose, Закрити

    Gui, Zones:Show, w520 h378, Зони доставки RollClub
}

RcZonesRefresh:
    GuiControl, Zones:, ZonesStatus, % RcZonesStatusText()
return

RcZonesSyncMap:
    global ZonesUserDir
    serverDir := RcZonesFindRollclubServerDir()
    if (serverDir = "") {
        MsgBox, 262192, Зони доставки, Не знайшов встановлений RollClub або серверну папку.
        return
    }
    syncScript := serverDir . "\sync_rollclub_zones.py"
    if !FileExist(syncScript) {
        MsgBox, 262192, Зони доставки, Оновіть RollClub у лаунчері до версії 0.1.76 або вище, щоб увімкнути оновлення карти з Google.
        return
    }
    GuiControl, Zones:, ZonesStatus, Оновлюю карту зон з Google My Maps... Зачекайте.
    EnvSet, ROLLHELPER_ROLLCLUB_USERDATA, %ZonesUserDir%
    pythonExe := StrReplace(serverDir, "\server", "\runtime\python\python.exe")
    if !FileExist(pythonExe)
        pythonExe := "python"
    syncCmd := """" . pythonExe . """ """ . syncScript . """ --force --user-data """ . ZonesUserDir . """"
    RunWait, %syncCmd%, %serverDir%, Hide UseErrorLevel
    syncExit := ErrorLevel
    GuiControl, Zones:, ZonesStatus, % RcZonesStatusText()
    summary := RcZonesReadSyncSummary()
    if (syncExit = 0 && summary.status != "error") {
        polyCount := (summary.count != "" && summary.count + 0 > 0) ? summary.count : RcZonesCountKml(ZonesUserDir . "\zones.kml")
        if (summary.status = "unchanged")
            msg := "Карта вже актуальна (змін у Google My Maps немає).`nПолігонів: " . polyCount
        else
            msg := "Карту оновлено з Google My Maps.`nПолігонів: " . polyCount . "`nRollClub підхопить карту автоматично на наступному замовленні."
        MsgBox, 262208, Зони доставки, %msg%, 3
    } else {
        errText := (summary.error != "") ? summary.error : "перевірте інтернет або доступ до Google My Maps."
        MsgBox, 262160, Зони доставки, % "Не вдалося оновити карту з Google.`nПричина: " . errText . "`n`nПопередню робочу карту збережено."
    }
return

RcZonesLoadKml:
    global ZonesUserDir
    FileSelectFile, src, 3, , Оберіть KML-файл зон доставки, KML-файл (*.kml)
    if (src = "")
        return
    dst := ZonesUserDir . "\zones.kml"
    FileCopy, %src%, %dst%, 1
    if (ErrorLevel) {
        MsgBox, 16, Зони доставки, Не вдалося скопіювати KML.
        return
    }
    RcZonesTouchChangedFlag()
    GuiControl, Zones:, ZonesStatus, % RcZonesStatusText()
    MsgBox, 64, Зони доставки, KML завантажено.`nRollClub перечитає карту автоматично при наступному відкритті пульта., 2
return

RcZonesSyncGoogle:
    global ZonesUserDir
    serverDir := RcZonesFindRollclubServerDir()
    if (serverDir = "") {
        MsgBox, 48, Зони доставки, Не знайшов встановлений RollClub або серверний скрипт синхронізації.
        return
    }
    EnvSet, ROLLHELPER_ROLLCLUB_USERDATA, %ZonesUserDir%
    pythonExe := StrReplace(serverDir, "\server", "\runtime\python\python.exe")
    if !FileExist(pythonExe)
        pythonExe := "python"
    syncCmd := """" . pythonExe . """ sync_rollclub_kitchens.py --quiet"
    RunWait, %ComSpec% /c %syncCmd%, %serverDir%, Hide UseErrorLevel
    if (ErrorLevel) {
        MsgBox, 16, Зони доставки, Синхронізація Google не виконалась.
        return
    }
    RcZonesTouchChangedFlag()
    GuiControl, Zones:, ZonesStatus, % RcZonesStatusText()
    MsgBox, 64, Зони доставки, Кухні оновлено.`nRollClub перечитає дані автоматично при наступному відкритті пульта., 2
return

RcZonesOpenFolder:
    global ZonesUserDir
    Run, explorer.exe "%ZonesUserDir%"
return

RcZonesOpenKitchens:
    global ZonesUserDir
    path := ZonesUserDir . "\RkKitchens.ini"
    if !FileExist(path) {
        MsgBox, 48, Зони доставки, Файл RkKitchens.ini ще не створено.
        return
    }
    Run, notepad.exe "%path%"
return

RcZonesClose:
ZonesGuiClose:
ZonesGuiEscape:
    ExitApp
return

RcZonesProgramRoot() {
    EnvGet, programRoot, ROLLHELPER_PROGRAM_ROOT
    if (programRoot != "")
        return programRoot
    EnvGet, localAppData, LOCALAPPDATA
    if (localAppData = "")
        localAppData := A_AppData
    return localAppData . "\Programs\RollHelper"
}

RcZonesUserDataDir() {
    dir := RcZonesProgramRoot() . "\UserData\rollclub"
    FileCreateDir, %dir%
    return dir
}

RcZonesEnsureDefaults() {
    global ZonesUserDir
    FileCreateDir, %ZonesUserDir%
    copied := 0
    for _, name in ["RkKitchens.ini", "RkPresets.txt", "zones.kml", "zones_map.ini"] {
        src := A_ScriptDir . "\data\" . name
        dst := ZonesUserDir . "\" . name
        if (!FileExist(dst) && FileExist(src)) {
            FileCopy, %src%, %dst%, 0
            if (!ErrorLevel)
                copied := 1
        }
    }
    if (copied)
        RcZonesTouchChangedFlag()
}

RcZonesTouchChangedFlag() {
    global ZonesUserDir
    FileDelete, %ZonesUserDir%\zones_changed.flag
    FileAppend, %A_Now%, %ZonesUserDir%\zones_changed.flag
}

RcZonesStatusText() {
    global ZonesUserDir
    out := "Папка: " . ZonesUserDir . "`r`n`r`n"
    out .= RcZonesFileLine("zones.kml", "KML")
    out .= RcZonesFileLine("zones_map.ini", "Карта зон")
    out .= RcZonesFileLine("RkKitchens.ini", "Кухні")
    out .= RcZonesFileLine("RkPresets.txt", "Пресети")
    out .= RcZonesGoogleStatusLine()
    return out
}

RcZonesReadSyncSummary() {
    global ZonesUserDir
    syncPath := ZonesUserDir . "\zones_sync.json"
    st := "", upd := "", chk := "", cnt := "", err := ""
    if FileExist(syncPath) {
        FileRead, raw, *P65001 %syncPath%
        if RegExMatch(raw, """status""\s*:\s*""([^""]*)""", mSt)
            st := mSt1
        if RegExMatch(raw, """last_updated_local""\s*:\s*""([^""]*)""", mUpd)
            upd := mUpd1
        if RegExMatch(raw, """last_checked_local""\s*:\s*""([^""]*)""", mChk)
            chk := mChk1
        if RegExMatch(raw, """polygon_count""\s*:\s*(\d+)", mCnt)
            cnt := mCnt1
        if RegExMatch(raw, """error""\s*:\s*""((?:[^""\\]|\\.)*)""", mErr) {
            err := StrReplace(mErr1, "\""", """")
            err := StrReplace(err, "\\", "\")
        }
    }
    return {status: st, updated: upd, checked: chk, count: cnt, error: err}
}

RcZonesGoogleStatusLine() {
    s := RcZonesReadSyncSummary()
    if (s.status = "error" && s.error != "")
        return "Google Карта: помилка оновлення (" . s.error . ")`r`n"
    whenText := (s.updated != "") ? s.updated : s.checked
    if (s.count != "" && s.count + 0 > 0) {
        if (whenText != "")
            return "Google Карта: " . s.count . " зон, оновлено " . whenText . " (авто раз на 24 год)`r`n"
        return "Google Карта: " . s.count . " зон (автооновлення раз на 24 год)`r`n"
    }
    if (whenText != "")
        return "Google Карта: перевірено " . whenText . " (авто раз на 24 год)`r`n"
    return "Google Карта: автооновлення раз на 24 год`r`n"
}

RcZonesFileLine(fileName, label) {
    global ZonesUserDir
    path := ZonesUserDir . "\" . fileName
    if !FileExist(path)
        return label . ": немає файлу`r`n"
    FileGetSize, size, %path%
    FileGetTime, mod, %path%, M
    FormatTime, modText, %mod%, yyyy-MM-dd HH:mm
    extra := ""
    if (fileName = "zones.kml")
        extra := " · зон: " . RcZonesCountKml(path)
    return label . ": OK · " . size . " байт · " . modText . extra . "`r`n"
}

RcZonesCountKml(path) {
    FileRead, text, *P65001 %path%
    if (ErrorLevel || text = "")
        return 0
    pos := 1
    count := 0
    while (pos := InStr(text, "<Polygon", false, pos)) {
        count += 1
        pos += 8
    }
    return count
}

RcZonesFindRollclubServerDir() {
    root := RcZonesProgramRoot()
    statePath := root . "\State\packages.json"
    if !FileExist(statePath)
        return ""
    FileRead, json, %statePath%
    quote := Chr(34)
    if !RegExMatch(json, "is)" . quote . "rollclub" . quote . "\s*:\s*\{(.*?)\}", pkg)
        return ""
    if !RegExMatch(pkg1, "i)" . quote . "Version" . quote . "\s*:\s*" . quote . "([^" . quote . "]+)" . quote, ver)
        return ""
    serverDir := root . "\Packages\rollclub\" . ver1 . "\server"
    if FileExist(serverDir . "\sync_rollclub_kitchens.py")
        return serverDir
    return ""
}
