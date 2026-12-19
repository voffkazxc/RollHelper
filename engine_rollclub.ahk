#Requires AutoHotkey v1.1
#NoEnv
#SingleInstance Force
#Persistent
SetWorkingDir %A_ScriptDir%\brands\rollclub   ; дані Roll Club (конфіг, промо, кухні, img)
FileEncoding, UTF-8
#Include %A_ScriptDir%\lib\IikoUI.ahk
#Include %A_ScriptDir%\lib\RollClubDutyBackground.ahk
#Include %A_ScriptDir%\lib\RollClubKitchenStatus.ahk
#Include %A_ScriptDir%\core\orchestration\OperationCoordinator.ahk
#Include %A_ScriptDir%\core\modules\ModuleRegistry.ahk

OpCoord_Init("rollclub", A_ScriptDir)
ModuleRegistry_Init(A_ScriptDir, "rollclub", "mvp")
ModuleRegistry_RegisterExternal("duty", "rollclub-duty")
ModuleRegistry_RegisterExternal("zones", "rollclub-zones")
ModuleRegistry_RegisterExternal("refund", "rollclub-refund")
ModuleRegistry_RegisterExternal("first_order_gunkan", "rollclub-first-order-gunkan")

RcStopLegacyDutyProcess()
if (Module_IsEnabled("zones"))
    Menu, Tray, Add, 🌍 Зони доставки RollClub, OpenZonesModule
RhKillDuplicateInstances()

; Налаштування координат
CoordMode, Mouse, Screen
CoordMode, Pixel, Screen

; Максимальна швидкість виконання
SetBatchLines, -1
ListLines, Off

; ── Автозакриття діалогу "Сумма заказа" (інший прайс-лист) ──
SetTimer, CloseSummaAlert, 500

; Налаштування вводу (миттєве виконання)
SendMode Input
SetKeyDelay, -1, -1
SetMouseDelay, -1
SetDefaultMouseSpeed, 0
SetWinDelay, -1
SetControlDelay, -1

Menu, Tray, Add
Menu, Tray, Add, ⚙ Налаштування RollClub, OpenSettings

; ── RollHelper: сервер iiko-моста (читання полів ПО ІМЕНАХ) ──
global RH_SERVER := "http://127.0.0.1:5000"
global RH_SERVER_OK := 0
RhPing()
if (!RH_SERVER_OK) {
    RcLaunchServerProcess(0)
    Loop, 16 {
        Sleep, 500
        if (RhPing())
            break
    }
}
; Зелене сповіщення внизу справа (як у Roll House) — показуємо ЗАВЖДИ при старті
if (RH_SERVER_OK)
    TrayTip, RollClub PRO, 🟢 Сервер запущено — читання через сервер, 2, 1
else
    TrayTip, RollClub PRO, ⚠️ Сервер не відповідає — читання буде кліком, 3, 2

; ========================================================
; АВТОСТВОРЕННЯ КОНФІГУ якщо немає
; ========================================================
PackageConfigPath := A_ScriptDir "\brands\rollclub\RkConfig.ini"
ConfigPath := RcPrepareMainConfig(PackageConfigPath)
global UIA_MAP_CONFIG := RcPrepareUiaMapConfig(PackageConfigPath)
RcSeedKnownUiaMap(UIA_MAP_CONFIG)
rcLogPath  := A_ScriptDir "\siv_debug.log"

if !FileExist(ConfigPath) {
    IniWrite, 0,     %ConfigPath%, Targets, CommX
    IniWrite, 0,     %ConfigPath%, Targets, CommY
    IniWrite, 0,     %ConfigPath%, Targets, CardX
    IniWrite, 0,     %ConfigPath%, Targets, CardY
    IniWrite, 0,     %ConfigPath%, Targets, InfoX
    IniWrite, 0,     %ConfigPath%, Targets, InfoY
    IniWrite, 0,     %ConfigPath%, Targets, AddrX
    IniWrite, 0,     %ConfigPath%, Targets, AddrY
    IniWrite, 0,     %ConfigPath%, Targets, TimeX
    IniWrite, 0,     %ConfigPath%, Targets, TimeY
    IniWrite, 0,     %ConfigPath%, Targets, CashX
    IniWrite, 0,     %ConfigPath%, Targets, CashY
    IniWrite, 0,     %ConfigPath%, Targets, CrossX
    IniWrite, 0,     %ConfigPath%, Targets, CrossY
    IniWrite, 0,     %ConfigPath%, Targets, ItemX
    IniWrite, 0,     %ConfigPath%, Targets, ItemY
    IniWrite, 0,     %ConfigPath%, Targets, SumX
    IniWrite, 0,     %ConfigPath%, Targets, SumY
    IniWrite, 02929, %ConfigPath%, PLU, Gunkan
    IniWrite, 02216, %ConfigPath%, PLU, Pepsi
    IniWrite, 02217, %ConfigPath%, PLU, Burger
    IniWrite, 02926, %ConfigPath%, PLU, Sandwich
    IniWrite, 00143, %ConfigPath%, PLU, SticksNorm
    IniWrite, 00144, %ConfigPath%, PLU, SticksEdu
    IniWrite, 02439, %ConfigPath%, PLU, Utensils
    IniWrite, 00140, %ConfigPath%, PLU, Fork
    IniWrite, 00142, %ConfigPath%, PLU, Knife
    IniWrite, 00424, %ConfigPath%, PLU_SIV, Soy
    IniWrite, 00428, %ConfigPath%, PLU_SIV, Ginger
    IniWrite, 00426, %ConfigPath%, PLU_SIV, Wasabi
    IniWrite, 0,     %ConfigPath%, Targets, WaitX
    IniWrite, 0,     %ConfigPath%, Targets, WaitY
    IniWrite, 0,     %ConfigPath%, Targets, CallX
    IniWrite, 0,     %ConfigPath%, Targets, CallY
    IniWrite, 0,     %ConfigPath%, Targets, AdrReadX
    IniWrite, 0,     %ConfigPath%, Targets, AdrReadY
    IniWrite, 0,     %ConfigPath%, Targets, KontsX
    IniWrite, 0,     %ConfigPath%, Targets, KontsY
    IniWrite, vkC0,  %ConfigPath%, Hotkeys, Main
    IniWrite, F1,    %ConfigPath%, Hotkeys, Siv
    MsgBox, 64, Rollclub PRO, Створено новий RkConfig.ini`nЗараз відкриється вікно налаштувань!, 3
    GoSub, OpenSettings
}

; ========================================================
; ЧИТАННЯ КОНФІГУ
; ========================================================
IniRead, commX,  %ConfigPath%, Targets, CommX,  0
IniRead, commY,  %ConfigPath%, Targets, CommY,  0
IniRead, cardX,  %ConfigPath%, Targets, CardX,  0
IniRead, cardY,  %ConfigPath%, Targets, CardY,  0
IniRead, infoX,  %ConfigPath%, Targets, InfoX,  0
IniRead, infoY,  %ConfigPath%, Targets, InfoY,  0
IniRead, addrX,  %ConfigPath%, Targets, AddrX,  0
IniRead, addrY,  %ConfigPath%, Targets, AddrY,  0
IniRead, timeX,  %ConfigPath%, Targets, TimeX,  0
IniRead, timeY,  %ConfigPath%, Targets, TimeY,  0
IniRead, cashX,  %ConfigPath%, Targets, CashX,  0
IniRead, cashY,  %ConfigPath%, Targets, CashY,  0
IniRead, crossX, %ConfigPath%, Targets, CrossX, 0
IniRead, crossY, %ConfigPath%, Targets, CrossY, 0
IniRead, itemX,  %ConfigPath%, Targets, ItemX,  0
IniRead, itemY,  %ConfigPath%, Targets, ItemY,  0
IniRead, sumX,   %ConfigPath%, Targets, SumX,   0
IniRead, sumY,   %ConfigPath%, Targets, SumY,   0
IniRead, waitX,  %ConfigPath%, Targets, WaitX,  0
IniRead, waitY,  %ConfigPath%, Targets, WaitY,  0
IniRead, callX,    %ConfigPath%, Targets, CallX,    0
IniRead, callY,    %ConfigPath%, Targets, CallY,    0
IniRead, adrReadX, %ConfigPath%, Targets, AdrReadX, 0
IniRead, adrReadY, %ConfigPath%, Targets, AdrReadY, 0
IniRead, kontsX,   %ConfigPath%, Targets, KontsX,   0
IniRead, kontsY,   %ConfigPath%, Targets, KontsY,   0
IniRead, confirmX, %ConfigPath%, Targets, ConfirmX, 0
IniRead, confirmY, %ConfigPath%, Targets, ConfirmY, 0
IniRead, saveX,    %ConfigPath%, Targets, SaveX,    0
IniRead, saveY,    %ConfigPath%, Targets, SaveY,    0
IniRead, naitiX,   %ConfigPath%, Targets, NaitiX,   0
IniRead, naitiY,   %ConfigPath%, Targets, NaitiY,   0
IniRead, tochkaX,  %ConfigPath%, Targets, TochkaX,  0
IniRead, tochkaY,  %ConfigPath%, Targets, TochkaY,  0
IniRead, poiskX,   %ConfigPath%, Targets, PoiskX,   0
IniRead, poiskY,   %ConfigPath%, Targets, PoiskY,   0
IniRead, rowX,     %ConfigPath%, Targets, RowX,     0
IniRead, rowY,     %ConfigPath%, Targets, RowY,     0

; Рубильники
IniRead, CHECK_POINT_ENABLED, %ConfigPath%, Main, CheckPoint, 1
IniRead, DUTY_STANDARD_ONLY,  %ConfigPath%, Main, DutyStandardOnly, 1
; У старих конфігураціях подарунки залишаються доступними. У пакеті RollClub
; цей перемикач вимкнено, бо акція завершилась.
IniRead, RC_GIFTS_ENABLED, %ConfigPath%, Features, Gifts, 1

IniRead, pluGunkan,   %ConfigPath%, PLU, Gunkan,   02929
IniRead, pluPepsi,    %ConfigPath%, PLU, Pepsi,    02216
IniRead, pluBurger,   %ConfigPath%, PLU, Burger,   02217
IniRead, pluSandwich, %ConfigPath%, PLU, Sandwich, 02926
IniRead, pluSticksNorm, %ConfigPath%, PLU, SticksNorm, 00143
IniRead, pluSticksEdu,  %ConfigPath%, PLU, SticksEdu,  00144
IniRead, pluUtensils,   %ConfigPath%, PLU, Utensils,   02439
IniRead, pluFork,       %ConfigPath%, PLU, Fork,       00140
IniRead, pluKnife,      %ConfigPath%, PLU, Knife,      00142
IniRead, pluSoy,        %ConfigPath%, PLU_SIV, Soy,        00424
IniRead, pluGinger,     %ConfigPath%, PLU_SIV, Ginger,     00428
IniRead, pluWasabi,     %ConfigPath%, PLU_SIV, Wasabi,     00426

RcNormalizeHotkey(hk, defaultHk := "") {
    clean := Trim(hk)
    if (clean = "" || clean = "None")
        return defaultHk
    if InStr(clean, "Тильда") || InStr(clean, "~")
        return "vkC0"
    if InStr(clean, "Ctrl+Shift+Enter")
        return "^+Enter"
    if InStr(clean, "Ctrl+Enter")
        return "^Enter"
    if InStr(clean, "Ctrl+Space") || InStr(clean, "Ctrl+Пробіл")
        return "^Space"
    clean := RegExReplace(clean, "\s*\(.*?\)\s*", "")
    clean := RegExReplace(clean, "[^a-zA-Z0-9!#^+~]")
    return (clean != "") ? clean : defaultHk
}

IniRead, hkMain,   %ConfigPath%, Hotkeys, Main,      vkC0
IniRead, hkSiv,   %ConfigPath%, Hotkeys, Siv,       F1
IniRead, hkFinish,%ConfigPath%, Hotkeys, Finish,    ^+Enter
IniRead, uiTheme, %ConfigPath%, UI, Theme, light
global uiTheme

hkMain   := RcNormalizeHotkey(hkMain, "vkC0")
hkSiv    := RcNormalizeHotkey(hkSiv, "F1")
hkFinish := RcNormalizeHotkey(hkFinish, "^+Enter")

; ========================================================
; ГЛОБАЛЬНІ ЗМІННІ
; ========================================================
global rawComment   := ""
global cleanComment := ""
global infoText     := ""
global addrNote     := ""
global extractedTime:= ""
global extractedTimeAuto := 0
global clientChange := ""
global cardText     := ""
global orderSum     := 0
global calcChange   := 0
global autoCash     := 0
global isPaidOrder   := 0
global paymentMethod := ""
global paymentNum    := ""
global autoGunkan   := 0
global autoPepsi    := 0
global autoBurger   := 0
global autoSandwich := 0
global autoSticksNorm := 0
global autoSticksEdu  := 0
global isPost       := 0
global postNum      := ""
global needCall     := 0
global isFutureDate := 0
global warnReason   := ""
global parsedSticksNorm := ""
global parsedSticksEdu  := ""
global isWaiting    := 0
global isWaitingCall:= 0
; callX / callY читаються з INI (рядки 87-88), не перезаписувати

; --- Нові флаги розширеного парсингу (PRO 33.0) ---
global hasFilaClub      := 0
global hasBirthday      := 0     ; день народження
global hasAllergy       := 0     ; алергія — окремий бокс
global hasPickup        := 0     ; Самовивіз
global hasUtensils      := 0     ; Виделка/Ніж/Ложка детектовано
global utensilsText     := ""
global parsedUtensils   := ""    ; кількість приборів з тексту
global autoUtensils     := 0     ; авто-пробити прибори (PLU)
global hasCustomerReq   := 0     ; прохання клієнта
global customerReqText  := ""
global promoFound       := ""    ; знайдений код промо
global promoKnown       := 0     ; 1 = в базі, 0 = новий
global pickupPoint      := ""    ; точка самовивозу з тексту
global addrMismatch    := 0    ; 1 = вулиця в коменті ≠ адресна строка
global commentStreet   := ""   ; вулиця витягнута з коментаря
global blockedHit      := 0    ; 1 = адреса на перекритій вулиці (brands/rollclub/BlockedStreets.txt)
global blockedInfo     := ""   ; текст плашки: "Вулиця — ділянка"
global timeConflictPlaque := ""
global timeCallAlert     := ""
global timeWarnInlineText := ""
global RcTimeConflictWarning := ""
global timeReqText       := ""
global hTimeAlert        := 0
global hTimeWarnInline   := 0

OnMessage(0x0138, "WM_CTLCOLORSTATIC")
global RhStaticColors := {}
global RhStaticBrush := {}

; --- База промокодів ---
global PromoPath := A_ScriptDir "\brands\rollclub\RkPromo.ini"
global KnownPromos := {}
GoSub, LoadPromoBase

; --- База кухонь / зон ---
global RcZonesModuleEnabled := 0
RcRefreshZonesModuleState()
global RcFirstOrderGunkanEnabled := Module_IsEnabled("first_order_gunkan")
global KitchensPath  := RcReadableRollclubDataPath("RkKitchens.ini")
global PresetsPath   := RcReadableRollclubDataPath("RkPresets.txt")
global Kitchens := []          ; масив об'єктів {Name, City, Address, ...}
global rawAddress      := ""   ; скопійований адрес з iiko
global detectedCity    := ""   ; визначене місто
global kitchenLine     := ""   ; готова рядок-плашка для пульта
global hasKitchenAlert := 0    ; 1 якщо хоч одна точка міста ≠ ok
global RcCurrentKitchen := ""   ; поточна кухня з RkKitchens.ini для часу/алертів
global RcLastDeliveryMin := 0   ; останній розрахований час доставки (хв)
global RcLastDeliveryKind := "" ; останній тип зони (STANDARD / FAR)
global RcKitchenLastSyncTick := 0
global RcKitchenSyncCooldownMs := 180000
if (RcZonesModuleEnabled) {
    GoSub, SyncKitchensFromSheet
    GoSub, LoadKitchens
}

; Зона пошуку вікна модифікаторів (по скринах)
global SIVSearchX1 := 490
global SIVSearchY1 := 140
global SIVSearchX2 := 965
global SIVSearchY2 := 655

; Зміщення до поля кількості (виміряно по скріншоту)
global SIVOffsetX := 227
global SIVOffsetY := 5

global RollHwnd    := 0   ; hwnd головного вікна Roll
global RcRawShown  := 0   ; 1 = вихідний текст розгорнуто
global RcRawEditH  := 0   ; висота Edit-контролу (px)
global RcZones     := []  ; [{name, coords:[...]}] — кеш зон з KML
global AUTO_KC_ENABLED := 0  ; ГОЛОВНИЙ РУБИЛЬНИК авто-КЦ. 0 = вимкнено (швидкий ручний пульт, БЕЗ фонового монітора). 1 = увімкнути авто (експеримент).
global CHECK_POINT_ENABLED       ; РУБИЛЬНИК звірки точки (значення береться з RkConfig.ini).
global RcLastZone := ""   ; остання визначена нами KML-зона (для звірки з iiko)
global tochkaX, tochkaY             ; приціл поля "Точка" — значення з IniRead рядок 130-131
global autoMode    := 0   ; 🤖 авто-режим (концепція/подарунок/пакет) — тумблер у пульті
global kcBusy      := 0   ; монітор КЦ зайнятий (анти-реентрі)
global rhPunchBusy := 0   ; 1 = зараз іде пробиття/PLU; F4/KC не має права робити кліки
global kcStop      := 0   ; F4-стоп: сигнал негайно перервати поточний захід
global kcLastNo    := ""  ; останній помічений № (щоб не дублювати звук)
global kcPaused    := 0   ; пауза монітора: чекаємо Ctrl+Enter оператора
global RcDutySkippedOrders := {}
global RcDutyBgWarn := ""
global RcZonesOk   := 0   ; 1 = KML завантажено
global RcZonesDataStamp := ""
global RcZoneBoundaryWarnMeters := 100
global RcLastZoneBoundaryMeters := -1
global RcLastZoneUncertain := 0
global RcLastGeocodeApprox := 0
global RcLastZoneOverlap := ""

; ========================================================
; ГАРЯЧІ КЛАВІШІ
; ========================================================
FileAppend, % "[" A_Now "] HOTKEYS main=" hkMain " siv=" hkSiv " finish=" hkFinish "`n", %rcLogPath%
try Hotkey, %hkMain%, TriggerMain, On
try Hotkey, %hkSiv%,  TriggerSiv,  On
if (hkFinish != "") {
    try Hotkey, %hkFinish%, FinishOrder, On
}

SetTimer, RollFocusWatcher, 300
if (RcZonesModuleEnabled) {
    SetTimer, RcKitchensBackgroundSync, 180000
    SetTimer, RcZonesAutoSyncStart, -5000
    SetTimer, RcZonesBackgroundSync, 21600000
}

FileAppend, % "[" A_Now "] AUTO_EXECUTE_DONE`n", %rcLogPath%
return

^F4::
    if (!Module_IsEnabled("duty"))
        return
    GoSub, KcDutyToggle
return

^F5::
    ModuleRegistry_RefreshExternal("refund", "rollclub-refund")
    if (!ModuleRegistry_RunExternal("refund"))
        MsgBox, 48, Повернення коштів, Доповнення «Повернення коштів» не встановлено або вимкнено в лаунчері.
return

RollFocusWatcher:
    if !WinExist("Rollclub PRO 33.0")
        return
    if WinActive("Rollclub PRO 33.0")
        return
    if (IsObject(RcKC) && WinActive("ahk_id " . RcKC.hwnd))
        return
    if WinActive("Налаштування RollClub")
        return
    if WinActive("Кухні — статуси")
        return
    if WinActive("СИВ (Модуль)")
        return
    Gui, Roll:Hide
return

; ========================================================
; ГОЛОВНИЙ ТРИГЕР
; ========================================================
TriggerMain:
    OpCoord_Event("ReadingOrder", "trigger", "TriggerMain", "inDutyTake=" . _inDutyTake . ";dutyOn=" . dutyOn)
    GoSub, KcStopDuty          ; ручна робота → дежурство стоп
    ; При дежурстві (_inDutyTake=1) НЕ тоглимо видимість, а ЗАВЖДИ робимо повний перечит нового заказу.
    ; Ручна тільда — як раніше: тогл показати/сховати.
    if (!_inDutyTake) {
        ; Якщо активний сам пульт Rollclub — ховаємо по тільді (тогл)
        ; Якщо користувач у Syrve — ЗАВЖДИ свіжо скануємо поточний відкритий заказ
        if WinActive("Rollclub PRO 33.0") {
            Gui, Roll:Hide
            return
        }
        DetectHiddenWindows, On
        if WinExist("Rollclub PRO 33.0")
            Gui, Roll:Destroy
        DetectHiddenWindows, Off
    }
    ; Пульту немає взагалі → повний скан
    _hasIikoWin := IikoDriver_GetIikoHwnd()
    if ((commX = 0 || commX = "" || commX = "ERROR") && !RH_SERVER_OK && !RhPing() && !_hasIikoWin) {
        MsgBox, 48, Налаштування, Координати не встановлені!`nЗараз відкриється вікно налаштувань.
        GoSub, OpenSettings
        return
    }

    if (!Kitchens.MaxIndex())
        GoSub, LoadKitchens
    GoSub, RcKitchensSyncIfStale

    ; --- Читання замовлення: 1. СЕРВЕР → 2. Нативний UIA → 3. КЛІКИ ---
    rawComment := ""
    orderSum := 0
    rawAddress := ""
    _srvOk := 0
    _readMethod := ""

    ; 1. Спроба через сервер (швидко та надійно, без миші)
    if (RH_SERVER_OK || RhPing()) {
        _d := RhGet("/api/iiko/read", 8000)
        if (_d != "" && !InStr(_d, """ok"":false") && !InStr(_d, """ok"": false")) {
            ; Коментар замовлення
            RegExMatch(_d, """comment""\s*:\s*""((?:[^""\\]|\\.)*)""", _mc)
            _srvComment := StrReplace(StrReplace(_mc1, "\n", "`n"), "\r", "")
            if (_srvComment = "") {
                RegExMatch(_d, """customer_comment""\s*:\s*""((?:[^""\\]|\\.)*)""", _mcc)
                _srvComment := StrReplace(StrReplace(_mcc1, "\n", "`n"), "\r", "")
            }
            rawComment := _srvComment

            ; Сума
            RegExMatch(_d, """sum""\s*:\s*(\d+)", _ms)
            if (_ms1 != "")
                orderSum := _ms1 + 0

            ; Вулиця та будинок
            RegExMatch(_d, """street""\s*:\s*""((?:[^""\\]|\\.)*)""", _mst)
            _srvStreet := Trim(StrReplace(StrReplace(_mst1, "\n", "`n"), "\r", ""))
            RegExMatch(_d, """house""\s*:\s*""((?:[^""\\]|\\.)*)""", _mh)
            _srvHouse := Trim(StrReplace(StrReplace(_mh1, "\n", "`n"), "\r", ""))
            if (_srvStreet != "")
                rawAddress := _srvStreet . (_srvHouse != "" ? (" " . _srvHouse) : "")

            ; Картка
            RegExMatch(_d, """card""\s*:\s*""((?:[^""\\]|\\.)*)""", _mcard)
            _srvCard := Trim(StrReplace(StrReplace(_mcard1, "\n", "`n"), "\r", ""))
            if (_srvCard != "")
                cardText := _srvCard

            _srvOk := 1
            _readMethod := "СЕРВЕР"
        }
    }

    ; 2. Спроба через нативний UIA в AHK (якщо сервер не відповів)
    if (!_srvOk) {
        _uiaOk := 0
        try {
            cVal := RcUiaGetText("Коментар", "memoEditDeliveryComment")
            if (cVal != "") {
                rawComment := cVal
                _uiaOk := 1
            }
            sVal := RcUiaGetText("Вулиця", "gridLookUpEditStreetAddress")
            hVal := RcUiaGetText("Будинок", "textEditDeliveryHouse")
            if (sVal != "") {
                rawAddress := Trim(sVal . (hVal != "" ? (" " . hVal) : ""))
                _uiaOk := 1
            }
            sumVal := RcUiaGetText("Сума Замовлення", "labelOrderSum")
            if (sumVal != "") {
                pSum := RcParseSumValue(sumVal)
                if (pSum > 0) {
                    orderSum := pSum
                    _uiaOk := 1
                }
            }
            cardVal := RcUiaGetText("Картка", "textEditCustomerCardNumber")
            if (cardVal != "") {
                cardText := cardVal
                _uiaOk := 1
            }
            custVal := RcUiaGetText("Інформація про клієнта", "memoEditCustomerComment")
            if (custVal != "") {
                if (infoText == "")
                    infoText := custVal
                else if (!InStr(infoText, custVal))
                    infoText := custVal . " | " . infoText
                _uiaOk := 1
            }
        } catch eUiaRead {
        }
        if (_uiaOk)
            _readMethod := "UIA"
    }

    ; 3. Повний фолбек — читання кліками (якщо сервер і UIA недоступні)
    if (!_srvOk && !_readMethod) {
        _readMethod := "КЛІКИ"
        if (commX != 0 && commX != "ERROR") {
            Clipboard := ""
            IikoUI_FocusComment()
            Sleep, 100
            Send, ^a
            Sleep, 50
            Send, ^c
            ClipWait, 1.5
            rawComment := Clipboard
        }

        if (sumX != 0 && sumX != "ERROR") {
            Clipboard := ""
            Click, %sumX%, %sumY%
            Sleep, 150
            Send, ^c
            ClipWait, 1
            tempSum := RegExReplace(Clipboard, "[^\d,.]", "")
            tempSum := StrReplace(tempSum, ",", ".")
            tempSum := RegExReplace(tempSum, "\..*", "")
            if (tempSum != "")
                orderSum := tempSum + 0
        }
    }

    ; Додатковий фолбек для адреси, якщо UIA/сервер не дали її
    if (rawAddress = "" && adrReadX != 0 && adrReadX != "ERROR") {
        Clipboard := ""
        Click, %adrReadX%, %adrReadY%
        Sleep, 100
        Send, ^a
        Sleep, 50
        Send, ^c
        ClipWait, 1
        rawAddress := Clipboard
    }

    ; Видима підказка: через що прочитали замовлення
    if (_readMethod == "СЕРВЕР")
        ToolTip, % "📡 Прочитано через СЕРВЕР", 30, 30
    else if (_readMethod == "UIA")
        ToolTip, % "⚡ Прочитано через UIA", 30, 30
    else
        ToolTip, % "🖱 Прочитано КЛІКОМ (UIA/Сервер недоступні)", 30, 30
    SetTimer, RcRemoveTip, -2500

    ; Читання поточної точки/концепції для раннього визначення кухні
    _curPoint := ""
    _curConcept := ""
    if (RH_SERVER_OK || RhPing()) {
        _idResp := RhGet("/api/iiko/read_identity_fast", 800)
        if (RegExMatch(_idResp, """point""\s*:\s*""([^""]*)""", _mPt))
            _curPoint := StrReplace(Trim(_mPt1), "\u0022", """")
        if (RegExMatch(_idResp, """concept""\s*:\s*""([^""]*)""", _mCp))
            _curConcept := StrReplace(Trim(_mCp1), "\u0022", """")
    }
    if (_curPoint == "") {
        try _curPoint := RcUiaGetText("Точка", "lookUpEditDeliveryTerminal")
    }
    if (_curConcept == "") {
        try _curConcept := RcUiaGetText("Концепція", "restoCompletionConception")
    }
    if (_curPoint != "" || _curConcept != "") {
        RcCurrentKitchen := RcFindKitchenFromPointOrConcept(_curPoint, _curConcept)
    }

    GoSub, SilentMagicClean
    GoSub, DetectKitchenStatus
    GoSub, DrawRollclub
return

RcRemoveTip:
    ToolTip
return

TriggerSiv:
    OpCoord_Event("PunchingSiv", "trigger", "TriggerSiv", "dutyOn=" . dutyOn)
    GoSub, KcStopDuty
    GoSub, AddSivVisual
return

TriggerWait:
    GoSub, KcStopDuty
    if (isWaiting) {
        isWaiting := 0
        SetTimer, LoopWaitOrder, Off
        ToolTip
        return
    }

    ; Читаємо зону пошуку з INI
    IniRead, zoneX1, %ConfigPath%, WaitZone, X1, 0
    IniRead, zoneY1, %ConfigPath%, WaitZone, Y1, 0
    IniRead, zoneX2, %ConfigPath%, WaitZone, X2, 0
    IniRead, zoneY2, %ConfigPath%, WaitZone, Y2, 0

    if (zoneX1 = 0 && zoneY1 = 0 && zoneX2 = 0 && zoneY2 = 0) {
        MsgBox, 48, Авто-Прийом CRM, Зона пошуку не задана!`nЗараз вкажи два кути: верхній лівий та нижній правий.
        GoSub, CalibrateWaitZone
        return
    }

    ; Показати рамку зони на 2 сек (превью), потім прибрати щоб не заважала ImageSearch
    GoSub, ShowZoneFrame
    Sleep, 2000
    Gui, ZoneFrame:Destroy

    isWaiting := 1
    waitScanCount := 0
    SetTimer, LoopWaitOrder, 500
    GoSub, LoopWaitOrder
return

CalibrateWaitZone:
    MsgBox, 4160, Калібрування зони, Клікни у ВЕРХНІЙ ЛІВИЙ кут зони пошуку.
    KeyWait, LButton, Down
    MouseGetPos, zoneX1, zoneY1
    KeyWait, LButton, Up
    Sleep, 200

    MsgBox, 4160, Калібрування зони, Тепер клікни у НИЖНІЙ ПРАВИЙ кут зони пошуку.
    KeyWait, LButton, Down
    MouseGetPos, zoneX2, zoneY2
    KeyWait, LButton, Up

    ; Гарантуємо правильний порядок координат
    if (zoneX1 > zoneX2) {
        tmp := zoneX1
        zoneX1 := zoneX2
        zoneX2 := tmp
    }
    if (zoneY1 > zoneY2) {
        tmp := zoneY1
        zoneY1 := zoneY2
        zoneY2 := tmp
    }

    IniWrite, %zoneX1%, %ConfigPath%, WaitZone, X1
    IniWrite, %zoneY1%, %ConfigPath%, WaitZone, Y1
    IniWrite, %zoneX2%, %ConfigPath%, WaitZone, X2
    IniWrite, %zoneY2%, %ConfigPath%, WaitZone, Y2

    zW := zoneX2 - zoneX1
    zH := zoneY2 - zoneY1
    MsgBox, 64, Збережено, Зона пошуку: %zoneX1%,%zoneY1% → %zoneX2%,%zoneY2%`nРозмір: %zW% x %zH% px`n`nТепер натисни %hkWait% для запуску., 3
return

ShowZoneFrame:
    Gui, ZoneFrame:Destroy
    zW := zoneX2 - zoneX1
    zH := zoneY2 - zoneY1
    Gui, ZoneFrame:+AlwaysOnTop -Caption +ToolWindow +E0x20
    Gui, ZoneFrame:Color, FF0000
    WinSet, TransColor, FF0000 180,
    ; Створюємо 4 лінії рамки (2px товщина)
    borderT := 2
    innerW := zW - (borderT * 2)
    innerH := zH - (borderT * 2)
    Gui, ZoneFrame:Add, Progress, x0 y0 w%zW% h%borderT% BackgroundRed
    Gui, ZoneFrame:Add, Progress, x0 y0 w%borderT% h%zH% BackgroundRed
    rX := zW - borderT
    Gui, ZoneFrame:Add, Progress, x%rX% y0 w%borderT% h%zH% BackgroundRed
    bY := zH - borderT
    Gui, ZoneFrame:Add, Progress, x0 y%bY% w%zW% h%borderT% BackgroundRed
    Gui, ZoneFrame:Show, x%zoneX1% y%zoneY1% w%zW% h%zH% NoActivate, ZoneFrameWin
    WinSet, ExStyle, +0x80020, ZoneFrameWin  ; WS_EX_TRANSPARENT + WS_EX_TOOLWINDOW
    WinSet, TransColor, 000000, ZoneFrameWin
return

LoopWaitOrder:
    if (!isWaiting) {
        SetTimer, LoopWaitOrder, Off
        ToolTip
        return
    }

    waitScanCount++

    ; Розрахунок розміру зони
    zW := zoneX2 - zoneX1
    zH := zoneY2 - zoneY1

    ; ImageSearch в межах заданої зони (допуск *50 для субпіксельного згладжування тексту)
    ImageSearch, foundX, foundY, %zoneX1%, %zoneY1%, %zoneX2%, %zoneY2%, *50 img\zxc.png
    lastErr := ErrorLevel

    ; Дебаг-тултіп з повною інформацією
    if (lastErr = 2)
        errTxt := "⛔ ПОМИЛКА (файл/зона)"
    else if (lastErr = 1)
        errTxt := "🔍 Шукаю..."
    else
        errTxt := "✅ ЗНАЙДЕНО"
    ToolTip, ⌛ Авто-прийом CRM замовлень...`nЗона: [%zoneX1%`,%zoneY1%] → [%zoneX2%`,%zoneY2%] (%zW%x%zH% px)`nСкан #%waitScanCount% | %errTxt%`nНатисни %hkWait% для зупинки., %zoneX1%, % zoneY1 - 70

    if (lastErr == 0) {
        isWaiting := 0
        SetTimer, LoopWaitOrder, Off
        ToolTip, 🟢 ЗАМОВЛЕННЯ ЗНАЙДЕНО! [%foundX%x%foundY%], %foundX%, % foundY - 30

        logFile := A_ScriptDir "\siv_debug.log"
        FileAppend, `n[DEBUG] %A_Now% - Event: Order Found at %foundX%x%foundY% (zone %zoneX1%,%zoneY1%-%zoneX2%,%zoneY2%) scan#%waitScanCount%`n, %logFile%

        ; Клікаємо туди, де знайшли
        Click, %foundX%, %foundY%, 2
        Sleep, 100
        Click, %foundX%, %foundY%, 2

        ; Звуковий сигнал про знайдений заказ
        RcPlaySound("ok")

        SetTimer, RemoveWaitToolTip, -3000
    }
return

RemoveWaitToolTip:
    ToolTip
return

TriggerCall:
    GoSub, KcStopDuty
    if (isWaitingCall) {
        isWaitingCall := 0
        SetTimer, LoopWaitCall, Off
        ToolTip, , , , 2
        return
    }

    if (callX = 0 || callX = "" || callX = "ERROR") {
        MsgBox, 48, Налаштування, Приціл Авто-Прийому Дзвінка не встановлено!`nВідкриється вікно налаштувань.
        GoSub, OpenSettings
        return
    }

    isWaitingCall := 1
    SetTimer, LoopWaitCall, 500
    GoSub, LoopWaitCall
return

LoopWaitCall:
    if (!isWaitingCall) {
        SetTimer, LoopWaitCall, Off
        ToolTip, , , , 2
        return
    }

    cYOffset := callY + 50
    ToolTip, 📞 Автоприйом дзвінка...`nНатисни %hkCall% для зупинки., %callX%, %cYOffset%, 2

    ; Шукаємо тільки в зоні прицілу (±150 пікселів)
    cX1 := callX - 150
    cY1 := callY - 150
    cX2 := callX + 150
    cY2 := callY + 150
    if (cX1 < 0)
        cX1 := 0
    if (cY1 < 0)
        cY1 := 0
    if (cX2 > A_ScreenWidth)
        cX2 := A_ScreenWidth
    if (cY2 > A_ScreenHeight)
        cY2 := A_ScreenHeight

    ImageSearch, foundCallX, foundCallY, %cX1%, %cY1%, %cX2%, %cY2%, *30 img\zxc1.png
    if (ErrorLevel == 0) {
        clkX := foundCallX + 10
        clkY := foundCallY + 10
        Click, %clkX%, %clkY%, 2
        Sleep, 100
        Click, %clkX%, %clkY%, 2

        isWaitingCall := 0
        SetTimer, LoopWaitCall, Off
        ToolTip, 🟢 ДЗВІНОК ПРИЙНЯТО!, %foundCallX%, % foundCallY - 30, 2

        logFile := A_ScriptDir "\siv_debug.log"
        FileAppend, `n[DEBUG] %A_Now% - Event: Call Found and Answered at %foundCallX%x%foundCallY%`n, %logFile%

        SetTimer, RemoveCallToolTip, -3000
    }
return

RemoveCallToolTip:
    ToolTip, , , , 2
return

RemoveFilaClubToolTip:
    ToolTip, , , , 4
return


; ========================================================
; БАЗА ПРОМОКОДІВ
; ========================================================
LoadPromoBase:
    KnownPromos := {}
    if !FileExist(PromoPath)
        return
    FileRead, raw, *P65001 %PromoPath%
    inKnown := 0
    Loop, Parse, raw, `n, `r
    {
        line := Trim(A_LoopField)
        if (line = "" || SubStr(line, 1, 1) = ";")
            continue
        if (SubStr(line, 1, 1) = "[" && SubStr(line, 0) = "]") {
            sec := SubStr(line, 2, StrLen(line) - 2)
            inKnown := (sec = "Known") ? 1 : 0
            continue
        }
        if (!inKnown)
            continue
        eqPos := InStr(line, "=")
        kLow := (eqPos ? Trim(SubStr(line, 1, eqPos - 1)) : Trim(line))
        StringLower, kLow, kLow
        if (kLow != "")
            KnownPromos[kLow] := 1
    }
return

RcProgramRoot() {
    EnvGet, programRoot, ROLLHELPER_PROGRAM_ROOT
    if (programRoot != "")
        return programRoot
    EnvGet, localAppData, LOCALAPPDATA
    if (localAppData = "")
        localAppData := A_AppData
    return localAppData . "\Programs\RollHelper"
}

RcUserDataDir() {
    dir := RcProgramRoot() . "\UserData\rollclub"
    FileCreateDir, %dir%
    return dir
}

RcPrepareMainConfig(packageConfig) {
    userConfig := RcUserDataDir() . "\RkConfig.ini"
    if (!FileExist(userConfig) || RcMainConfigScore(userConfig) = 0) {
        if FileExist(userConfig) {
            brokenBackup := userConfig . ".broken-" . A_Now . ".bak"
            FileCopy, %userConfig%, %brokenBackup%, 1
        }
        bestConfig := RcFindBestMainConfig(packageConfig)
        if (bestConfig != "")
            FileCopy, %bestConfig%, %userConfig%, 1
        else
            FileAppend,, %userConfig%, UTF-16
    }
    RcMergeMainConfigDefaults(packageConfig, userConfig)
    return userConfig
}

RcFindBestMainConfig(packageConfig) {
    bestConfig := ""
    bestScore := -1
    bestTime := 0
    versionsRoot := A_ScriptDir . "\..\.."
    pattern := versionsRoot . "\*\RollHelper\brands\rollclub\RkConfig.ini"
    Loop, Files, %pattern%, F
    {
        score := RcMainConfigScore(A_LoopFileFullPath)
        FileGetTime, modified, %A_LoopFileFullPath%, M
        if (score > bestScore || (score = bestScore && modified > bestTime)) {
            bestScore := score
            bestTime := modified
            bestConfig := A_LoopFileFullPath
        }
    }
    packageScore := RcMainConfigScore(packageConfig)
    if (packageScore > bestScore)
        bestConfig := packageConfig
    return bestScore > 0 || packageScore > 0 ? bestConfig : ""
}

RcMainConfigScore(configPath) {
    if !FileExist(configPath)
        return 0
    checks := [["Targets", "CommX"], ["Targets", "CommY"], ["Targets", "InfoX"], ["Targets", "AddrX"], ["Targets", "ItemX"], ["PLU", "SticksNorm"], ["PLU", "SticksEdu"], ["PLU_SIV", "Soy"], ["Hotkeys", "Main"]]
    score := 0
    for _, pair in checks {
        sectionName := pair[1]
        keyName := pair[2]
        IniRead, value, %configPath%, %sectionName%, %keyName%, __MISSING__
        if (value != "__MISSING__" && value != "ERROR" && value != "")
            score++
    }
    return score
}

RcMergeMainConfigDefaults(packageConfig, userConfig) {
    if !FileExist(packageConfig)
        return
    sections := ["Targets", "Sticks", "SIV", "PLU", "PLU_SIV", "Hotkeys", "WaitZone", "Window", "TargetsRel", "Calib", "Payment", "UI", "Main", "Features"]
    for _, sectionName in sections {
        IniRead, sectionText, %packageConfig%, %sectionName%
        if (sectionText = "" || sectionText = "ERROR")
            continue
        Loop, Parse, sectionText, `n, `r
        {
            line := A_LoopField
            separator := InStr(line, "=")
            if (!separator)
                continue
            keyName := Trim(SubStr(line, 1, separator - 1))
            defaultValue := SubStr(line, separator + 1)
            if (keyName = "")
                continue
            IniRead, currentValue, %userConfig%, %sectionName%, %keyName%, __MISSING__
            if (currentValue = "__MISSING__" || currentValue = "ERROR")
                IniWrite, %defaultValue%, %userConfig%, %sectionName%, %keyName%
        }
    }
}

RcPrepareUiaMapConfig(packageConfig) {
    userConfig := RcUserDataDir() . "\RkUiaMap.ini"
    IniRead, legacyImported, %userConfig%, Migration, LegacyImported, 0
    if (FileExist(userConfig) && (RcIniSectionEntryCount(userConfig, "UiaMap") > 0 || legacyImported = 1)) {
        RcCleanupUiaMap(userConfig)
        return userConfig
    }

    FileAppend,, %userConfig%, UTF-16
    bestConfig := ""
    bestCount := 0
    versionsRoot := A_ScriptDir . "\..\.."
    pattern := versionsRoot . "\*\RollHelper\brands\rollclub\RkConfig.ini"
    Loop, Files, %pattern%, F
    {
        entryCount := RcIniSectionEntryCount(A_LoopFileFullPath, "UiaMap")
        if (entryCount > bestCount) {
            bestCount := entryCount
            bestConfig := A_LoopFileFullPath
        }
    }
    if (bestConfig = "" && RcIniSectionEntryCount(packageConfig, "UiaMap") > 0)
        bestConfig := packageConfig
    if (bestConfig != "") {
        RcCopyIniSection(bestConfig, userConfig, "UiaMap")
        RcCopyIniSection(bestConfig, userConfig, "UiaHidden")
    }
    IniWrite, 1, %userConfig%, Migration, LegacyImported
    RcCleanupUiaMap(userConfig)
    return userConfig
}

RcCleanupUiaMap(configPath) {
    obsoleteRoles := ["Зона CRM (zxc)", "Авто-Прийом Дзв. (zxc1)", "цццц"]
    for _, role in obsoleteRoles {
        IniDelete, %configPath%, UiaMap, %role%
        IniDelete, %configPath%, UiaHidden, %role%
    }
}

RcIniSectionEntryCount(configPath, sectionName) {
    IniRead, sectionText, %configPath%, %sectionName%
    if (sectionText = "" || sectionText = "ERROR")
        return 0
    count := 0
    Loop, Parse, sectionText, `n, `r
    {
        if (InStr(A_LoopField, "="))
            count++
    }
    return count
}

RcCopyIniSection(sourceConfig, targetConfig, sectionName) {
    IniRead, sectionText, %sourceConfig%, %sectionName%
    if (sectionText = "" || sectionText = "ERROR")
        return
    Loop, Parse, sectionText, `n, `r
    {
        pair := StrSplit(A_LoopField, "=", "", 2)
        if (pair.Length() < 2)
            continue
        key := Trim(pair[1])
        value := Trim(pair[2])
        if (key != "")
            IniWrite, %value%, %targetConfig%, %sectionName%, %key%
    }
}

RcRollclubPackageDataPath(fileName) {
    return A_ScriptDir . "\brands\rollclub\" . fileName
}

RcRollclubModuleDataPath(fileName) {
    global ModuleRegistry_ExternalPackages

    if (!IsObject(ModuleRegistry_ExternalPackages) || !ModuleRegistry_ExternalPackages.HasKey("zones"))
        return ""
    moduleDir := ModuleRegistry_ExternalPackages["zones"].workingDir
    if (moduleDir = "")
        return ""
    return moduleDir . "\data\" . fileName
}

RcReadableRollclubDataPath(fileName) {
    userPath := RcUserDataDir() . "\" . fileName
    if FileExist(userPath)
        return userPath
    modulePath := RcRollclubModuleDataPath(fileName)
    if (modulePath != "" && FileExist(modulePath))
        return modulePath
    return RcRollclubPackageDataPath(fileName)
}

RcWritableRollclubDataPath(fileName) {
    userPath := RcUserDataDir() . "\" . fileName
    modulePath := RcRollclubModuleDataPath(fileName)
    packagePath := RcRollclubPackageDataPath(fileName)
    if (!FileExist(userPath) && modulePath != "" && FileExist(modulePath))
        FileCopy, %modulePath%, %userPath%, 0
    if (!FileExist(userPath) && FileExist(packagePath))
        FileCopy, %packagePath%, %userPath%, 0
    return userPath
}

RcRefreshZonesModuleState() {
    global RcZonesModuleEnabled, RcZonesOk, KitchensPath, PresetsPath

    wasEnabled := RcZonesModuleEnabled ? 1 : 0
    ModuleRegistry_RefreshExternal("zones", "rollclub-zones")
    kmlPath := RcReadableRollclubDataPath("zones.kml")
    RcZonesModuleEnabled := Module_IsEnabled("zones") || FileExist(kmlPath)
    KitchensPath := RcReadableRollclubDataPath("RkKitchens.ini")
    PresetsPath := RcReadableRollclubDataPath("RkPresets.txt")
    if (RcZonesModuleEnabled && !wasEnabled)
        RcZonesOk := 0
    if (RcZonesModuleEnabled)
        RcRefreshZonesDataIfChanged()
    return RcZonesModuleEnabled
}

RcRefreshZonesDataIfChanged() {
    global RcZonesDataStamp, RcZonesOk, Kitchens

    stamp := ""
    for _, fileName in ["zones.kml", "zones_map.ini", "RkKitchens.ini", "RkPresets.txt"] {
        path := RcReadableRollclubDataPath(fileName)
        if FileExist(path) {
            FileGetTime, modTime, %path%, M
            stamp .= fileName . ":" . modTime . ";"
        }
    }
    flagPath := RcUserDataDir() . "\zones_changed.flag"
    if FileExist(flagPath) {
        FileGetTime, flagTime, %flagPath%, M
        stamp .= "flag:" . flagTime
    }
    if (stamp != "" && stamp != RcZonesDataStamp) {
        RcZonesDataStamp := stamp
        RcZonesOk := 0
        Kitchens := []
        RcLoadZoneMap()
    }
}

OpenZonesModule:
    RcRefreshZonesModuleState()
    if (!ModuleRegistry_RunExternal("zones")) {
        MsgBox, 36, Зони доставки, Доповнення «Зони доставки RollClub» не знайдено або вимкнено в лаунчері.`n`nБажаєте завантажити KML-файл напряму?
        IfMsgBox, Yes
            GoSub, RcLoadKmlFile
    }
return

LoadKitchens:
    global RcZonesModuleEnabled
    RcRefreshZonesModuleState()
    if (!RcZonesModuleEnabled)
        return
    RcLoadZoneMap()
    global Kitchens, RcKitchensOk:= []
    Kitchens := []
    KitchensPath := RcReadableRollclubDataPath("RkKitchens.ini")
    if !FileExist(KitchensPath)
        return
    ; читаємо файл напряму як UTF-8 (IniRead через WinAPI ламає кирилицю)
    FileRead, raw, *P65001 %KitchensPath%
    curSec := ""
    curObj := ""
    Loop, Parse, raw, `n, `r
    {
        line := Trim(A_LoopField)
        if (line == "" || SubStr(line, 1, 1) == ";")
            continue
        ; секція
        if (SubStr(line, 1, 1) == "[" && SubStr(line, 0) == "]") {
            if (curObj)
                Kitchens.Push(curObj)
            curSec := SubStr(line, 2, StrLen(line) - 2)
            curObj := {Name: curSec, City: "", Address: "", KmlKey: "", Remark: "", Center: "Стандарт", Pickup: "Стандарт", FarZone: "Стандарт", StopList: "", StopWorkshop: "", Terminal: "", PreorderAvailable: "", PreorderLimited: "", SlotsLoaded: "0", DataVersion: "", UpdatedUTC: ""}
            continue
        }
        ; key=value
        eqPos := InStr(line, "=")
        if (eqPos == 0 || !curObj)
            continue
        k := Trim(SubStr(line, 1, eqPos - 1))
        v := Trim(SubStr(line, eqPos + 1))
        if (k == "City")
            curObj.City := v
        else if (k == "Address")
            curObj.Address := v
        else if (k == "KmlKey")
            curObj.KmlKey := v
        else if (k == "Remark")
            curObj.Remark := v
        else if (k == "Center")
            curObj.Center := v
        else if (k == "Pickup")
            curObj.Pickup := v
        else if (k == "FarZone")
            curObj.FarZone := v
        else if (k == "StopList")
            curObj.StopList := v
        else if (k == "StopWorkshop" || k == "Terminal" || k == "PreorderAvailable" || k == "PreorderLimited" || k == "SlotsLoaded" || k == "DataVersion" || k == "UpdatedUTC")
            curObj[k] := v
    }
    if (curObj)
        Kitchens.Push(curObj)
    logFile := A_ScriptDir "\siv_debug.log"
    if (IsObject(RcKC) && IsObject(RcKC.k)) {
        for _, refreshedKitchen in Kitchens {
            if (refreshedKitchen.Name == RcKC.k.Name) {
                RcCurrentKitchen := refreshedKitchen
                RcKitchenPresent(refreshedKitchen, RcKC.extra)
                break
            }
        }
    }
    kCnt := Kitchens.MaxIndex() ? Kitchens.MaxIndex() : 0
    FileAppend, `n[DEBUG] %A_Now% - Event: Kitchens loaded = %kCnt%`n, %logFile%
return

SyncKitchensFromSheet:
    global RcZonesModuleEnabled
    if (!RcZonesModuleEnabled)
        return
    global RcKitchenLastSyncTick
    syncScript := A_ScriptDir "\..\server\sync_rollclub_kitchens.py"
    if !FileExist(syncScript) {
        RcKitchenSyncFailed := true
        return
    }
    _userDataDir := RcUserDataDir()
    EnvSet, ROLLHELPER_ROLLCLUB_USERDATA, %_userDataDir%
    _pythonExe := A_ScriptDir "\..\runtime\python\python.exe"
    if !FileExist(_pythonExe)
        _pythonExe := "python"
    _syncCmd := """" . _pythonExe . """ sync_rollclub_kitchens.py --quiet"
    RunWait, %ComSpec% /c %_syncCmd%, %A_ScriptDir%\..\server, Hide UseErrorLevel
    RcKitchenSyncFailed := ErrorLevel ? true : false
    if (ErrorLevel) {
        logFile := A_ScriptDir "\siv_debug.log"
        FileAppend, `n[DEBUG] %A_Now% - Event: Kitchens sheet sync failed, ErrorLevel=%ErrorLevel%`n, %logFile%
    } else {
        RcKitchenLastSyncTick := A_TickCount
        logFile := A_ScriptDir "\siv_debug.log"
        FileAppend, `n[DEBUG] %A_Now% - Event: Kitchens sheet sync OK`n, %logFile%
    }
return

RcKitchensSyncIfStale:
    global RcZonesModuleEnabled
    if (!RcZonesModuleEnabled)
        return
    global RcKitchenLastSyncTick, RcKitchenSyncCooldownMs
    if (RcKitchensSyncBlocked())
        return
    if (RcKitchenLastSyncTick && (A_TickCount - RcKitchenLastSyncTick < RcKitchenSyncCooldownMs))
        return
    GoSub, SyncKitchensFromSheet
    GoSub, LoadKitchens
return

RcKitchensBackgroundSync:
    global RcZonesModuleEnabled
    if (!RcZonesModuleEnabled)
        return
    GoSub, RcKitchensSyncIfStale
return

RcKitchensSyncBlocked() {
    global rhPunchBusy, kcBusy, _inDutyTake, dutyOn, kcForce
    if (rhPunchBusy || kcBusy || _inDutyTake || dutyOn || kcForce)
        return 1
    return 0
}

RcZonesSyncScriptPath() {
    return A_ScriptDir . "\..\server\sync_rollclub_zones.py"
}

RcZonesPythonExe() {
    _py := A_ScriptDir . "\..\runtime\python\python.exe"
    if FileExist(_py)
        return _py
    return "python"
}

RcLaunchZonesSyncAsync() {
    global RcZonesModuleEnabled, rcLogPath
    if (!RcZonesModuleEnabled)
        return 0
    _syncScript := RcZonesSyncScriptPath()
    if !FileExist(_syncScript)
        return 0
    _pythonExe := RcZonesPythonExe()
    _userDataDir := RcUserDataDir()
    _serverDir := A_ScriptDir . "\..\server"
    _cmd := """" . _pythonExe . """ """ . _syncScript . """ --quiet --user-data """ . _userDataDir . """"
    Run, %_cmd%, %_serverDir%, Hide UseErrorLevel
    if (rcLogPath != "")
        FileAppend, % "[" A_Now "] ZONES_SYNC_ASYNC err=" ErrorLevel "`n", %rcLogPath%
    return (ErrorLevel = 0)
}

RcReadZonesSyncSummary() {
    _syncJson := RcUserDataDir() . "\zones_sync.json"
    _st := "", _upd := "", _chk := "", _cnt := "", _add := "", _err := ""
    if FileExist(_syncJson) {
        FileRead, _raw, *P65001 %_syncJson%
        if RegExMatch(_raw, """status""\s*:\s*""([^""]*)""", _mSt)
            _st := _mSt1
        if RegExMatch(_raw, """last_updated_local""\s*:\s*""([^""]*)""", _mUpd)
            _upd := _mUpd1
        if RegExMatch(_raw, """last_checked_local""\s*:\s*""([^""]*)""", _mChk)
            _chk := _mChk1
        if RegExMatch(_raw, """polygon_count""\s*:\s*(\d+)", _mCnt)
            _cnt := _mCnt1
        if RegExMatch(_raw, """added_mappings""\s*:\s*(\d+)", _mAdd)
            _add := _mAdd1
        if RegExMatch(_raw, """error""\s*:\s*""((?:[^""\\]|\\.)*)""", _mErr) {
            _err := StrReplace(_mErr1, "\""", """")
            _err := StrReplace(_err, "\\", "\")
        }
    }
    return {status: _st, updated: _upd, checked: _chk, count: _cnt, added: _add, error: _err}
}

RcFormatZonesSyncHint() {
    _s := RcReadZonesSyncSummary()
    if (_s.status = "error" && _s.error != "")
        return "Google Карта: помилка оновлення (діє попередня версія)"
    if (_s.count != "" && _s.count + 0 > 0) {
        _when := (_s.updated != "") ? _s.updated : _s.checked
        if (_when != "")
            return "Google Карта: " . _s.count . " зон, оновлено " . _when . " (авто раз на 24 год)"
        return "Google Карта: " . _s.count . " зон (автооновлення раз на 24 год)"
    }
    return "Google Карта: автооновлення раз на 24 год"
}

RcZonesAutoSyncStart:
    SetTimer, RcZonesAutoSyncStart, Off
    if (!RcZonesModuleEnabled || RcKitchensSyncBlocked())
        return
    RcLaunchZonesSyncAsync()
return

RcZonesBackgroundSync:
    if (!RcZonesModuleEnabled || RcKitchensSyncBlocked())
        return
    RcLaunchZonesSyncAsync()
return

RcSyncZonesGoogleNow:
    if (RcKitchensSyncBlocked()) {
        MsgBox, 262192, Зони доставки, Зараз іде активний сценарій.`nСпробуйте оновити карту після завершення пробиття.
        return
    }
    _syncScript := RcZonesSyncScriptPath()
    if !FileExist(_syncScript) {
        MsgBox, 262192, Зони доставки, Не знайдено скрипт синхронізації карти (sync_rollclub_zones.py).
        return
    }
    _pythonExe := RcZonesPythonExe()
    _userDataDir := RcUserDataDir()
    _serverDir := A_ScriptDir . "\..\server"
    ToolTip, Оновлюю карту зон з Google My Maps...
    _cmd := """" . _pythonExe . """ """ . _syncScript . """ --force --user-data """ . _userDataDir . """"
    RunWait, %_cmd%, %_serverDir%, Hide UseErrorLevel
    _syncExit := ErrorLevel
    ToolTip
    RcRefreshZonesModuleState()
    _kmlPath := RcReadableRollclubDataPath("zones.kml")
    if FileExist(_kmlPath) {
        RcLoadKml(_kmlPath)
        RcLoadZoneMap()
    }
    if WinExist("Налаштування RollClub") {
        try GuiControl, Settings:, RcZonesSyncHintText, % RcFormatZonesSyncHint()
    }
    _sum := RcReadZonesSyncSummary()
    if (_syncExit = 0 && _sum.status != "error") {
        _cntTxt := (_sum.count != "" && _sum.count + 0 > 0) ? _sum.count : RcZones.MaxIndex()
        if (_sum.status = "unchanged")
            _msg := "Карта вже актуальна (змін у Google My Maps немає).`nПолігонів: " . _cntTxt
        else
            _msg := "Карту оновлено з Google My Maps.`nПолігонів: " . _cntTxt . "`nНова карта вже активна."
        MsgBox, 262208, Зони доставки, %_msg%
    } else {
        _errTxt := (_sum.error != "") ? _sum.error : "перевірте доступ до інтернету або Google My Maps."
        MsgBox, 262160, Зони доставки, % "Не вдалося оновити карту з Google.`nПричина: " . _errTxt . "`n`nПопередню робочу карту збережено."
    }
return

RcFindKitchenFromText(text) {
    global Kitchens
    if (!IsObject(Kitchens) || !Kitchens.MaxIndex())
        GoSub, LoadKitchens
    hay := text
    StringLower, hay, hay
    if (hay == "")
        return ""

    ; 1. Перевірка через концепцію самовивозу
    c := PickupConcept(text)
    if (c != "") {
        kName := RcFindKitchenByConcept(c)
        if (kName != "") {
            for _, k in Kitchens {
                if (k.Name == kName)
                    return k
            }
        }
    }

    ; 2. Прямий пошук по Kitchens: назва, KmlKey, або вулиця з адреси
    for _, k in Kitchens {
        n := k.Name, a := k.Address, key := k.KmlKey
        StringLower, n, n
        StringLower, a, a
        StringLower, key, key
        if (n != "" && InStr(hay, n))
            return k
        if (key != "" && InStr(hay, key))
            return k
        streetOnly := RegExReplace(a, "\s*\d+.*$", "")
        streetOnly := Trim(streetOnly)
        if (streetOnly != "" && StrLen(streetOnly) >= 4 && InStr(hay, streetOnly))
            return k
        if (a != "" && InStr(hay, a))
            return k
    }
    return ""
}

RcNormalizeZoneName(name) {
    n := RegExReplace(name, "[\s\x{00A0}]+", " ")
    return RegExReplace(n, "^[\s\x{00A0}]+|[\s\x{00A0}]+$", "")
}

RcKitchenFromKmlZone(zoneName) {
    global RcZoneMap
    if (!IsObject(RcZoneMap))
        RcLoadZoneMap()
    zoneExact := RcNormalizeZoneName(zoneName)
    if (RcZoneMap.HasKey(zoneExact)) {
        return RcZoneMap[zoneExact]
    }
    rawTrim := Trim(zoneName)
    if (RcZoneMap.HasKey(rawTrim)) {
        return RcZoneMap[rawTrim]
    }
    ; fallback
    zoneClean := Trim(RegExReplace(zoneExact, "[\[\]]", ""))
    type := RcDeliveryKindFromZone(zoneClean)
    dbgkterms := ""
    global Kitchens
    for _, k in Kitchens {
        kTerm := (k.KmlKey != "") ? k.KmlKey : k.Name
        if (kTerm != "" && InStr(zoneClean, kTerm)) {
            return {Kitchen: k.Name, Type: type}
        }
    }
    return ""
}

RcDeliveryKindFromZone(zone) {
    z := zone
    StringLower, z, z
    if (RegExMatch(z, "i)(даль|дал|збільш|підвищ|повыш|збільшеного|збільшена|пос\.|с\.|селище|село|краснопілля|дослідне|мирне|дороге|діївка|північний|придніпровськ|золоті\s*ключі|самарівка|пісочин|солоницівка|подвірки|надточії|покотилівка|бабаї|жихор|лелюки|хроли|угринів|вовчинець|угорники|микитинці)"))
        return "FAR"
    return "STANDARD"
}

RcKitchenMinutes(kind, defaultMin) {
    global RcCurrentKitchen
    if (!IsObject(RcCurrentKitchen))
        return defaultMin
    if (kind = "pickup")
        return RcParseKitchenMinutes(RcCurrentKitchen.Pickup, 40)
    isFar := (kind = "far")
    cRaw := "", fRaw := "", minFar := 0
    return RcGetEffectiveTime(RcCurrentKitchen.Name, (isFar ? "FAR" : "STANDARD"), false, cRaw, fRaw, minFar)
}

RcParseKitchenMinutes(text, defaultMin) {
    t := Trim(text)
    if (t == "")
        return defaultMin
    StringLower, t, t
    if InStr(t, "стандарт")
        return defaultMin

    ; Якщо це чистий повний стоп кухні (наприклад "стоп", "св стоп", "повний стоп")
    if (t == "стоп" || t == "св стоп" || InStr(t, "повний стоп") || InStr(t, "кухня стоп"))
        return "стоп"

    t := StrReplace(t, "–", "-")
    t := StrReplace(t, "—", "-")
    t := StrReplace(t, ",", ".")

    ; Якщо є числа (наприклад "1.5-2", "60", "60, Запечене СТОП")
    if RegExMatch(t, "(\d+(?:\.\d+)?)\s*-\s*(\d+(?:\.\d+)?)", m)
        return RcValueToMinutes(m2)
    if RegExMatch(t, "(\d+(?:\.\d+)?)", m)
        return RcValueToMinutes(m1)

    ; Якщо чисел немає, але написано "стоп"
    if InStr(t, "стоп") {
        if RegExMatch(t, "i)(?:запечен|рол|сет|піц|бургер)")
            return defaultMin
        return "стоп"
    }

    return defaultMin
}

RcValueToMinutes(value) {
    n := value + 0
    if (n <= 0)
        return 0
    if (n <= 8)
        return Round(n * 60)
    return Round(n)
}

RcGetEffectiveTime(kitchenKey, zoneType, isPickup, ByRef outCenterRaw, ByRef outFarRaw, ByRef outMinFar) {
    global Kitchens
    k := ""
    for _, obj in Kitchens {
        if (obj.Name == kitchenKey) {
            k := obj
            break
        }
    }
    if (!k)
        return isPickup ? 40 : 90
        
    outCenterRaw := k.Center
    outFarRaw := k.FarZone
    outMinFar := 0
    eff := 0
    
    if (isPickup) {
        eff := RcParseKitchenMinutes(k.Pickup, 40)
        return eff
    }
        
    centerMins := RcParseKitchenMinutes(k.Center, 90)
    if (centerMins == "стоп") {
        eff := "стоп"
    } else if (zoneType == "STANDARD" || zoneType == "center") {
        eff := centerMins
    } else {
        farMins := RcParseKitchenMinutes(k.FarZone, 90)
        if (farMins == "стоп") {
            eff := "стоп"
        } else {
            outMinFar := centerMins + 30
            if (farMins > centerMins)
                eff := farMins
            else
                eff := outMinFar
        }
    }
    logTime := "DELIVERY_TIME:`nkitchen=[" kitchenKey "]`nzoneType=[" zoneType "]`ncenterRaw=[" k.Center "]`nfarRaw=[" k.FarZone "]`ncenterMinutes=[" centerMins "]`nfarMinutes=[" (farMins?farMins:"") "]`nminimumFar=[" outMinFar "]`neffectiveMinutes=[" eff "]`n`n"
    FileAppend, % logTime, %A_ScriptDir%\parse_debug.log
    return eff
}

RcSetReadyByMinutes(minutes) {
    if (minutes == "стоп")
        return
    total := A_Hour*60 + A_Min + minutes
    HH := Mod(Floor(total / 60), 24)
    MM := Mod(total, 60)
    GuiControl, Roll:, ReadyTimeH, % Format("{:02}", HH)
    GuiControl, Roll:, ReadyTimeM, % Format("{:02}", MM)
}

RcApplyTimeEvaluation(minNeeded, zType := "STANDARD") {
    global timeReqText, extractedTimeAuto, hasPickup, isFutureDate
    global timeConflictPlaque, timeCallAlert, timeWarnInlineText, RcTimeConflictWarning, needCall
    global hTimeAlert, hNeedCall, hTimeWarnInline, RhB_Red, RhB_White

    if (isFutureDate || minNeeded == "стоп" || minNeeded <= 0)
        return

    standardThreshold := hasPickup ? 40 : 90
    curMins := A_Hour * 60 + A_Min

    if (timeReqText != "") {
        timeParts := StrSplit(timeReqText, ":")
        reqH := timeParts[1] + 0
        reqM := timeParts[2] + 0
        reqMins := reqH * 60 + reqM
        diffMins := reqMins - curMins
        if (diffMins < -720)
            diffMins += 1440
        else if (diffMins > 720)
            diffMins -= 1440

        if (diffMins < 0 || diffMins < minNeeded) {
            RcSetReadyByMinutes(minNeeded)
            tHH := A_Hour + 0
            tMM := A_Min + minNeeded
            tHH += Floor(tMM / 60)
            tMM := Mod(tMM, 60)
            tHH := Mod(tHH, 24)
            targetTime := Format("{:02}:{:02}", tHH, tMM)

            if (diffMins < 0) {
                timeConflictPlaque := "⚠ ЧАС КЛІЄНТА (" . timeReqText . ") МЕНШИЙ ЗА ПОТОЧНИЙ!`nВИСТАВЛЕНО " . targetTime . " (+" . minNeeded . " хв) — УЗГОДИТИ!"
                timeCallAlert := "⚠ УЗГОДИТИ ЧАС (" . timeReqText . " ➔ " . targetTime . ") — ЗАТЕЛЕФОНУВАТИ!"
                timeWarnInlineText := "⚠ Час минув (" . timeReqText . ")!"
                RcTimeConflictWarning := "Увага! Клієнт вказав час менший за поточний (" . timeReqText . "). Виставлено мінімальний час кухні: " . targetTime . " (+" . minNeeded . " хв). Обов'язково узгодьте з клієнтом!"
            } else {
                timeConflictPlaque := "⚠ ЧАС КЛІЄНТА (" . timeReqText . ") < КУХНІ (" . minNeeded . " хв)!`nВИСТАВЛЕНО " . targetTime . " — УЗГОДИТИ!"
                timeCallAlert := "⚠ УЗГОДИТИ ЧАС (" . timeReqText . " ➔ " . targetTime . ") — ЗАТЕЛЕФОНУВАТИ!"
                timeWarnInlineText := "⚠ Менше кухні (" . timeReqText . ")!"
                RcTimeConflictWarning := "Увага! Клієнт просив на " . timeReqText . ", але кухні потрібно " . minNeeded . " хв. Виставлено: " . targetTime . ". Обов'язково узгодьте з клієнтом!"
            }
            needCall := 1
            RcPlaySound("warn")
        } else if (minNeeded > standardThreshold || zType == "FAR") {
            timeConflictPlaque := "⚠ ЗБІЛЬШЕНИЙ ЧАС КУХНІ (" . minNeeded . " хв)!`nПОПЕРЕДИТИ КЛІЄНТА!"
            timeCallAlert := "⚠ ЗБІЛЬШЕНИЙ ЧАС (" . minNeeded . " хв) — ЗАТЕЛЕФОНУВАТИ!"
            timeWarnInlineText := "⚠ Збільшений (" . minNeeded . " хв)"
            RcTimeConflictWarning := "Увага! На кухні збільшений час: " . minNeeded . " хв (клієнт вказав " . timeReqText . "). Обов'язково узгодьте з клієнтом!"
            needCall := 1
            RcPlaySound("warn")
        }
    } else {
        if (extractedTimeAuto && !hasPickup)
            RcSetReadyByMinutes(minNeeded)
        tHH := A_Hour + 0
        tMM := A_Min + minNeeded
        tHH += Floor(tMM / 60)
        tMM := Mod(tMM, 60)
        tHH := Mod(tHH, 24)
        targetTime := Format("{:02}:{:02}", tHH, tMM)

        if (minNeeded > standardThreshold || zType == "FAR") {
            timeConflictPlaque := "⚠ ЗБІЛЬШЕНИЙ ЧАС КУХНІ (" . minNeeded . " хв)!`nВИСТАВЛЕНО " . targetTime . " — УЗГОДИТИ!"
            timeCallAlert := "⚠ ЗБІЛЬШЕНИЙ ЧАС (" . minNeeded . " хв) — ЗАТЕЛЕФОНУВАТИ!"
            timeWarnInlineText := "⚠ Збільшений (" . minNeeded . " хв)"
            RcTimeConflictWarning := "Увага! На кухні збільшений час: " . minNeeded . " хв. Виставлено: " . targetTime . ". Обов'язково зателефонуйте клієнту!"
            needCall := 1
            RcPlaySound("warn")
        }
    }

    if (hTimeAlert) {
        GuiControl, Roll:, RhTimeAlert, %timeConflictPlaque%
        DllCall("InvalidateRect", "Ptr", hTimeAlert, "Ptr", 0, "Int", 1)
    }
    if (hNeedCall && timeCallAlert != "") {
        GuiControl, Roll:, RhCallAlert, %timeCallAlert%
        RhRegColor(hNeedCall, RhB_Red, RhB_White)
        DllCall("InvalidateRect", "Ptr", hNeedCall, "Ptr", 0, "Int", 1)
    }
    if (hTimeWarnInline) {
        GuiControl, Roll:, TimeWarnInline, %timeWarnInlineText%
        DllCall("InvalidateRect", "Ptr", hTimeWarnInline, "Ptr", 0, "Int", 1)
    }
}

DetectKitchenStatus:
    detectedCity    := ""
    kitchenLine     := ""
    hasKitchenAlert := 0
    citySource      := ""
    ; джерело — або адреса (доставка), або пункт самовивозу, або сам коментар
    searchText := rawAddress
    if (hasPickup && pickupPoint != "")
        searchText := searchText . " " . pickupPoint
    if (searchText == "" && hasPickup && rawComment != "")
        searchText := rawComment
    logFile := A_ScriptDir "\siv_debug.log"
    rawAddrShort := SubStr(rawAddress, 1, 200)
    pickShort    := SubStr(pickupPoint, 1, 200)
    FileAppend, `n[DEBUG] %A_Now% - Event: rawAddress = "%rawAddrShort%" pickup = "%pickShort%"`n, %logFile%
    if (searchText == "")
        return
    ; визначаємо місто (порядок важливий: довші назви спершу)
    ; \b у PCRE не працює для кирилиці — використовуємо власні межі через look-around
    cityList := ["Белая Церковь","Біла Церква","Ивано-Франковск","Івано-Франківськ","Франківськ","Дніпро","Днепр","Харьков","Харків","Одесса","Одеса","Львов","Львів","Киев","Київ","Рівне","Ровно","Винница","Вінниця","ІФ"]
    for _, c in cityList {
        pat := "i)(?<![а-яА-ЯіїєґІЇЄҐёЁ])" . c . "(?![а-яА-ЯіїєґІЇЄҐёЁ])"
        if RegExMatch(searchText, pat) {
            detectedCity := c
            break
        }
    }
    ; нормалізація аліасів
    if (detectedCity == "Франківськ" || detectedCity == "ІФ" || detectedCity == "Ивано-Франковск")
        detectedCity := "Івано-Франківськ"
    if (detectedCity == "Ровно")
        detectedCity := "Рівне"
    if (detectedCity == "Днепр")
        detectedCity := "Дніпро"
    if (detectedCity == "Харьков")
        detectedCity := "Харків"
    if (detectedCity == "Одесса")
        detectedCity := "Одеса"
    if (detectedCity == "Львов")
        detectedCity := "Львів"
    if (detectedCity == "Киев")
        detectedCity := "Київ"
    if (detectedCity == "Винница")
        detectedCity := "Вінниця"
    if (detectedCity == "Белая Церковь")
        detectedCity := "Біла Церква"

    if (hasPickup)
        citySource := " (самовивіз)"
    FileAppend, [DEBUG] %A_Now% - Event: detectedCity = "%detectedCity%"%citySource%`n, %logFile%
    if (detectedCity == "")
        return
    ; Більше не показуємо всі кухні міста списком, бо маємо точну зону KML
    kitchenLine := ""
    hasKitchenAlert := 0
return

AppendPromoToBase:
    if (promoFound == "")
        return
    kLow := promoFound
    StringLower, kLow, kLow
    if (KnownPromos[kLow])
        return
    ; дописати в файл як UTF-8
    if !FileExist(PromoPath) {
        fNew := FileOpen(PromoPath, "w", "UTF-8")
        if (fNew) {
            fNew.Write("[Known]`n")
            fNew.Close()
        }
    }
    fApp := FileOpen(PromoPath, "a", "UTF-8")
    if (fApp) {
        fApp.Write("`n" . promoFound . "=1")
        fApp.Close()
    }
    KnownPromos[kLow] := 1
    promoKnown := 1
    logFile := A_ScriptDir "\siv_debug.log"
    FileAppend, `n[DEBUG] %A_Now% - Event: Promo added to base: %promoFound%`n, %logFile%
    MsgBox, 64, База промокодів, Промокод "%promoFound%" додано в базу!, 2
    GoSub, DrawRollclub
return

; ========================================================
; МАГІЧНЕ ОЧИЩЕННЯ
; ========================================================
SilentMagicClean:
    infoText     := ""
    addrNote     := ""
    extractedTime:= ""
    timeConflictPlaque := ""
    timeCallAlert := ""
    timeWarnInlineText := ""
    RcTimeConflictWarning := ""
    timeReqText  := ""
    hTimeAlert   := 0
    hTimeWarnInline := 0
    clientChange := ""
    cardText     := ""
    cleanComment := ""
    autoGunkan   := 0
    autoPepsi    := 0
    autoBurger   := 0
    autoSandwich := 0
    autoSticksNorm := 0
    autoSticksEdu  := 0
    autoCash     := 0
    isPaidOrder  := 0
    paymentMethod:= ""
    paymentNum   := ""
    calcChange   := 0
    isPost       := 0
    postNum      := ""
    needCall     := 0
    isFutureDate := 0
    warnReason   := ""
    parsedSticksNorm := ""
    parsedSticksEdu  := ""
    extractedTimeAuto := 0
    RcCurrentKitchen := ""
    ; Нові флаги
    hasFilaClub     := 0
    hasBirthday     := 0
    hasAllergy      := 0
    hasPickup       := 0
    hasUtensils     := 0
    utensilsText    := ""
    parsedUtensils  := ""
    autoUtensils    := 0
    hasCustomerReq  := 0
    customerReqText := ""
    promoFound      := ""
    promoKnown      := 0
    pickupPoint     := ""
    addrMismatch   := 0
    commentStreet  := ""
    blockedHit     := 0
    blockedInfo    := ""

    ; --- Викидаємо хвіст "Доставка перенесена на точку ..." для подальшого парсингу ---
    workComment := RegExReplace(rawComment, "i)Доставка перенесена на точку.*$", "")

    if RegExMatch(workComment, "i)Пост-(\d+)", mPost) {
        isPost  := 1
        postNum := mPost1
    }

    if RegExMatch(workComment, "i)(Передзвонити|Перетелефонувати)")
        needCall := 1

    FormatTime, todayDt, %A_Now%, yyyy-MM-dd
    FormatTime, todayD,  %A_Now%, dd
    FormatTime, todayM,  %A_Now%, MM
    FormatTime, todayY,  %A_Now%, yyyy
    FormatTime, todayDow,%A_Now%, dddd
    futureTime := ""    ; час біля майбутньої дати (перекриває "Найближчим часом")

    ; 1) ISO YYYY-MM-DD
    if RegExMatch(workComment, "(\d{4})-(\d{2})-(\d{2})(?:[T\s]+(\d{1,2}):(\d{2}))?", sysD) {
        if (sysD1 . "-" . sysD2 . "-" . sysD3 != todayDt) {
            isFutureDate := 1
            warnReason   := sysD3 . "." . sysD2 . "." . sysD1
            if (sysD4 != "")
                futureTime := Format("{:02}:{:02}", sysD4, sysD5)
        }
    }

    ; 2) DD.MM(.YY|YYYY)?  /  DD/MM(.YY|YYYY)?
    ; шукаємо першу дату; також ловимо опціональний час поруч (на 17:00 / к 17:00 / о 17:00 / 17:00)
    if (!isFutureDate && RegExMatch(workComment, "(?<![\d\/\.\-])(\d{1,2})[\.\/\-](\d{1,2})(?:[\.\/\-](\d{2,4}))?(?:[^\d\r\n]{1,30}?(?:на|о|к|до)?\s*(\d{1,2}):(\d{2}))?", dM)) {
        dD := dM1 + 0
        dMo := dM2 + 0
        dYr := (dM3 != "") ? dM3 + 0 : todayY + 0
        if (dYr < 100)
            dYr += 2000
        ; ігноруємо нереалістичні (день>31, місяць>12)
        if (dD >= 1 && dD <= 31 && dMo >= 1 && dMo <= 12) {
            ; конструюємо рядок дати для порівняння
            cmpDt := Format("{:04}-{:02}-{:02}", dYr, dMo, dD)
            if (cmpDt > todayDt) {
                isFutureDate := 1
                warnReason   := Format("{:02}.{:02}.{:04}", dD, dMo, dYr)
                if (dM4 != "")
                    futureTime := Format("{:02}:{:02}", dM4, dM5)
            }
        }
    }

    ; 3) словесні: завтра / післязавтра / післяпіслязавтра / послезавтра / на вихідні / через тиждень
    if (!isFutureDate && RegExMatch(workComment, "i)(?<![а-яА-ЯіїєґІЇЄҐёЁa-zA-Z])(післяпіслязавтра|післязавтра|послезавтра|завтра|на\s+вихідні|на\s+вих[іы]дных|через\s+тиждень|наступного\s+тижня|на\s+наступн)(?![а-яА-ЯіїєґІЇЄҐёЁa-zA-Z])", kw)) {
        isFutureDate := 1
        warnReason   := kw1
    }

    ; 4) "на 30 травня" / "на 5 червня" / "на 30 мая"
    if (!isFutureDate && RegExMatch(workComment, "i)(\d{1,2})\s+(січн|лют|берез|квіт|травн|червн|липн|серпн|верес|жовтн|листопад|грудн|январ|феврал|март|апрел|ма[яй]|июн|июл|август|сентябр|октябр|ноябр|декабр)", mNm)) {
        monthMap := {січн:1,январ:1,лют:2,феврал:2,берез:3,март:3,квіт:4,апрел:4,травн:5,"ма[яй]":5,червн:6,июн:6,липн:7,июл:7,серпн:8,август:8,верес:9,сентябр:9,жовтн:10,октябр:10,листопад:11,ноябр:11,грудн:12,декабр:12}
        dD := mNm1 + 0
        monKey := mNm2
        StringLower, monKey, monKey
        dMo := 0
        ; пошук місяця за префіксом
        for k, v in monthMap {
            if RegExMatch(monKey, "i)^" . k)
                dMo := v
        }
        if (dMo > 0 && dD >= 1 && dD <= 31) {
            dYr := todayY + 0
            cmpDt := Format("{:04}-{:02}-{:02}", dYr, dMo, dD)
            ; якщо вже минула цього року — то наступного
            if (cmpDt < todayDt)
                dYr += 1
            cmpDt := Format("{:04}-{:02}-{:02}", dYr, dMo, dD)
            if (cmpDt > todayDt) {
                isFutureDate := 1
                warnReason   := Format("{:02}.{:02}.{:04}", dD, dMo, dYr)
            }
        }
    }

    ; 5) день тижня — якщо вказано НЕ сегоднішній
    if (!isFutureDate && RegExMatch(workComment, "i)(?<![а-яА-ЯіїєґІЇЄҐёЁa-zA-Z])(понеділок|вівторок|середу?|четвер|п[''’]ятницю?|суботу?|неділю?|понедельник|вторник|сред[уы]|четверг|пятниц[уы]|суббот[уы]|воскресень[ея])(?![а-яА-ЯіїєґІЇЄҐёЁa-zA-Z])", mDow)) {
        dowMap := {понеділок:"Monday",понедельник:"Monday",вівторок:"Tuesday",вторник:"Tuesday",серед:"Wednesday",сред:"Wednesday",четвер:"Thursday",четверг:"Thursday","п''ятниц":"Friday","п’ятниц":"Friday",пятниц:"Friday",субот:"Saturday",суббот:"Saturday",неділ:"Sunday",воскресень:"Sunday"}
        gotDow := mDow1
        StringLower, gotDow, gotDow
        matchedEng := ""
        for k, v in dowMap {
            if RegExMatch(gotDow, "i)^" . k)
                matchedEng := v
        }
        if (matchedEng != "" && matchedEng != todayDow) {
            isFutureDate := 1
            warnReason   := mDow1
        }
    }

    if (isFutureDate) {
        ; шукаємо час "к HH:MM" / "на HH:MM" / "о HH годині"
        if (futureTime = "" && RegExMatch(workComment, "i)(?:на|до|к|о)\s+(\d{1,2}):(\d{2})", mHt))
            futureTime := Format("{:02}:{:02}", mHt1, mHt2)
        if (futureTime = "" && RegExMatch(workComment, "(?<!\d)(\d{1,2}):(\d{2})(?!\d)", mHt2x))
            futureTime := Format("{:02}:{:02}", mHt2x1, mHt2x2)
        RcPlaySound("future")
        logFile := A_ScriptDir "\siv_debug.log"
        FileAppend, `n[DEBUG] %A_Now% - Event: FUTURE-DATE detected (%warnReason%) time=%futureTime%`n, %logFile%
    }

    ; --- FilaClub (старий детект, залишаємо для гучного попередження) ---
    if RegExMatch(workComment, "i)(?:Промокод\s*:\s*)?(?<![а-яА-ЯіїєґІЇЄҐёЁa-zA-Z0-9])(FilaClub|Филоклаб)(?![а-яА-ЯіїєґІЇЄҐёЁa-zA-Z0-9])", mFila) {
        hasFilaClub := 1
        RcPlaySound("notice")
        ToolTip, ⚠ ПРОМОКОД FILACLUB`nНе забудь пробити!, 20, 20, 4
        SetTimer, RemoveFilaClubToolTip, -7000
        logFile := A_ScriptDir "\siv_debug.log"
        FileAppend, `n[DEBUG] %A_Now% - Event: FilaClub promo detected (%mFila1%)`n, %logFile%
    }

    ; --- Самовивіз (детект до парсингу адресних нотаток) ---
    if RegExMatch(workComment, "i)(*UCP)(?<![\wа-яА-ЯіїєґІЇЄҐёЁ])(Самовивіз|Самовывоз|Самовынос)(?![\wа-яА-ЯіїєґІЇЄҐёЁ])") {
        hasPickup := 1
        pickupPoint := ""
        stopPat := "(?=\s*(?:Знижка|Скидка|Доставка|Прибори|Приборы|Купон|Подарунок|Подарок|Найближчим|Ближайш|\d{4}-\d{2}|\b(?:Фоп|ФОП|FOP)\b|\||$))"
        
        ; 1. Шукаємо всі входження "Самовивіз: [адреса/точка]" (з двокрапкою або тире, ігноруючи "Знижка самовивіз")
        pos := 1
        candList := []
        while (pos := RegExMatch(workComment, "i)(*UCP)(?<!Знижка\s)(?<!Скидка\s)(?:Самовивіз|Самовывоз|Самовынос)\s*[:\-—]\s*([^\r\n|]+?)" . stopPat, mPick, pos)) {
            cand := Trim(mPick1, " `t,.-–—")
            if (cand != "" && !RegExMatch(cand, "i)^(?:\d{1,2}:\d{2}|Найближчим|Ближайш|Прибори|Приборы|Купон|Подарунок|Подарок)"))
                candList.Push(cand)
            pos += StrLen(mPick)
        }
        if (candList.MaxIndex() > 0)
            pickupPoint := candList[candList.MaxIndex()]

        ; 2. Якщо не знайдено з двокрапкою — шукаємо без двокрапки: "Самовивіз [адреса/точка]"
        if (pickupPoint = "") {
            pos := 1
            candList2 := []
            while (pos := RegExMatch(workComment, "i)(*UCP)(?<!Знижка\s)(?<!Скидка\s)(?:Самовивіз|Самовывоз|Самовынос)\s+([^\r\n|]+?)" . stopPat, mPick2, pos)) {
                cand := Trim(mPick21, " `t,.-–—")
                if (cand != "" && !RegExMatch(cand, "i)^(?:\d{1,2}:\d{2}|Найближчим|Ближайш|Прибори|Приборы|Купон|Подарунок|Подарок)"))
                    candList2.Push(cand)
                pos += StrLen(mPick2)
            }
            if (candList2.MaxIndex() > 0)
                pickupPoint := candList2[candList2.MaxIndex()]
        }
    }

    ; --- Виделка/Ніж/Ложка → авто-пробитие через окремий PLU ---
    ; Підтримує тільки явні прибори: "Виделка/Ніж/Ложка x4", "Виделка x2", "Ніж x1".
    ; Слово "Прибори:" саме по собі не означає вилку/ніж: сайт так само пише "Прибори: Звичайні x2" для паличок.
    if RegExMatch(workComment, "i)(?<![а-яА-ЯіїєґІЇЄҐёЁa-zA-Z0-9])(Виделк[аи]\/Ніж\/Ложк[аи]|Виделк[аи]|Ніж|Ложк[аи])(?![а-яА-ЯіїєґІЇЄҐёЁa-zA-Z0-9])\s*(?:x|х|×)?\s*(\d+)?", mUten) {
        hasUtensils := 1
        utensilsText := Trim(mUten1)
        if (mUten2 != "") {
            parsedUtensils := mUten2
            autoUtensils := 1
        } else {
            parsedUtensils := "1"
            autoUtensils := 1
        }
        logFile := A_ScriptDir "\siv_debug.log"
        FileAppend, `n[DEBUG] %A_Now% - Event: Utensils detected (%utensilsText% x%parsedUtensils%) — fork=%pluFork% knife=%pluKnife%`n, %logFile%
    }

    ; --- День народження ---
    if RegExMatch(workComment, "i)(день\s*народ|день\s*рождени|-10%\s*до\s*дня|знижка\s+до\s+дня\s+народ|знижка\s+на\s+день\s+народ|(?<![а-яА-ЯіїєґІЇЄҐёЁa-zA-Z])ДН(?![а-яА-ЯіїєґІЇЄҐёЁa-zA-Z])\s*знижка)") {
        hasBirthday := 1
        if (cardText == "")
            cardText := "ДН " . A_DD . "." . A_MM . "." . A_YYYY
        else
            cardText .= " | ДН " . A_DD . "." . A_MM . "." . A_YYYY
        RcPlaySound("notice")
        logFile := A_ScriptDir "\siv_debug.log"
        FileAppend, `n[DEBUG] %A_Now% - Event: Birthday detected (card+=DN)`n, %logFile%
    }

    ; --- Алергія (окремий флаг + червона плашка) ---
    if RegExMatch(workComment, "i)(алерг|аллерг)") {
        hasAllergy := 1
        RcPlaySound("warn")
        logFile := A_ScriptDir "\siv_debug.log"
        FileAppend, `n[DEBUG] %A_Now% - Event: ALLERGY detected`n, %logFile%
    }

    ; --- Час ---
    if (!IsObject(RcCurrentKitchen)) {
        if (hasPickup) {
            if (pickupPoint != "")
                RcCurrentKitchen := RcFindKitchenFromText(pickupPoint)
            if (!IsObject(RcCurrentKitchen))
                RcCurrentKitchen := RcFindKitchenFromText(workComment)
        } else {
            RcCurrentKitchen := RcFindKitchenFromText(rawAddress)
            if (!IsObject(RcCurrentKitchen))
                RcCurrentKitchen := RcFindKitchenFromText(workComment)
        }
    }

    minNeeded := hasPickup ? RcKitchenMinutes("pickup", 40) : RcKitchenMinutes("center", 90)
    if (minNeeded == "стоп" || minNeeded <= 0)
        minNeeded := hasPickup ? 40 : 90
    standardThreshold := hasPickup ? 40 : 90

    if (isFutureDate) {
        extractedTime := ""   ; передзамовлення — час вже виставлений в CRM, не чіпаємо
        extractedTimeAuto := 0
    } else {
        ; Конкретний час у коментарі — перевіряємо на конфлікт із поточним часом та кухнею
        RegExMatch(workComment, "(\d{2}:\d{2})", timeMatch)
        if (timeMatch1 != "") {
            timeReqText := timeMatch1
            timeParts := StrSplit(timeMatch1, ":")
            reqH := timeParts[1] + 0
            reqM := timeParts[2] + 0
            curMins := A_Hour * 60 + A_Min
            reqMins := reqH * 60 + reqM
            diffMins := reqMins - curMins
            if (diffMins < -720)
                diffMins += 1440
            else if (diffMins > 720)
                diffMins -= 1440

            if (diffMins < 0 || diffMins < minNeeded) {
                readyOffset := minNeeded
                tHH := A_Hour + 0
                tMM := A_Min + readyOffset
                tHH += Floor(tMM / 60)
                tMM := Mod(tMM, 60)
                tHH := Mod(tHH, 24)
                extractedTime := Format("{:02}:{:02}", tHH, tMM)
                extractedTimeAuto := 0

                if (diffMins < 0) {
                    timeConflictPlaque := "⚠ ЧАС КЛІЄНТА (" . timeMatch1 . ") МЕНШИЙ ЗА ПОТОЧНИЙ!`nВИСТАВЛЕНО " . extractedTime . " (+" . minNeeded . " хв) — УЗГОДИТИ!"
                    timeCallAlert := "⚠ УЗГОДИТИ ЧАС (" . timeMatch1 . " ➔ " . extractedTime . ") — ЗАТЕЛЕФОНУВАТИ!"
                    timeWarnInlineText := "⚠ Час минув (" . timeMatch1 . ")!"
                    RcTimeConflictWarning := "Увага! Клієнт вказав час менший за поточний (" . timeMatch1 . "). Виставлено мінімальний час кухні: " . extractedTime . " (+" . minNeeded . " хв). Обов'язково узгодьте з клієнтом!"
                } else {
                    timeConflictPlaque := "⚠ ЧАС КЛІЄНТА (" . timeMatch1 . ") < КУХНІ (" . minNeeded . " хв)!`nВИСТАВЛЕНО " . extractedTime . " — УЗГОДИТИ!"
                    timeCallAlert := "⚠ УЗГОДИТИ ЧАС (" . timeMatch1 . " ➔ " . extractedTime . ") — ЗАТЕЛЕФОНУВАТИ!"
                    timeWarnInlineText := "⚠ Менше кухні (" . timeMatch1 . ")!"
                    RcTimeConflictWarning := "Увага! Клієнт просив на " . timeMatch1 . ", але кухні потрібно " . minNeeded . " хв. Виставлено: " . extractedTime . ". Обов'язково узгодьте з клієнтом!"
                }
                needCall := 1
                RcPlaySound("warn")
            } else {
                extractedTime := timeMatch1
                extractedTimeAuto := 0
                if (minNeeded > standardThreshold) {
                    timeConflictPlaque := "⚠ ЗБІЛЬШЕНИЙ ЧАС КУХНІ (" . minNeeded . " хв)!`nПОПЕРЕДИТИ КЛІЄНТА!"
                    timeCallAlert := "⚠ ЗБІЛЬШЕНИЙ ЧАС (" . minNeeded . " хв) — ЗАТЕЛЕФОНУВАТИ!"
                    timeWarnInlineText := "⚠ Збільшений (" . minNeeded . " хв)"
                    RcTimeConflictWarning := "Увага! На кухні збільшений час: " . minNeeded . " хв (клієнт вказав " . timeMatch1 . "). Обов'язково узгодьте з клієнтом!"
                    needCall := 1
                    RcPlaySound("warn")
                }
            }
        } else {
            ; Самовивіз/доставка — найближчий час з Google Sheet/RkKitchens.ini
            readyOffset := minNeeded
            tHH := A_Hour + 0
            tMM := A_Min + readyOffset
            tHH += Floor(tMM / 60)
            tMM := Mod(tMM, 60)
            tHH := Mod(tHH, 24)
            extractedTime := Format("{:02}:{:02}", tHH, tMM)
            extractedTimeAuto := 1

            if (minNeeded > standardThreshold) {
                timeConflictPlaque := "⚠ ЗБІЛЬШЕНИЙ ЧАС КУХНІ (" . minNeeded . " хв)!`nВИСТАВЛЕНО " . extractedTime . " — УЗГОДИТИ!"
                timeCallAlert := "⚠ ЗБІЛЬШЕНИЙ ЧАС (" . minNeeded . " хв) — ЗАТЕЛЕФОНУВАТИ!"
                timeWarnInlineText := "⚠ Збільшений (" . minNeeded . " хв)"
                RcTimeConflictWarning := "Увага! На кухні збільшений час: " . minNeeded . " хв. Виставлено: " . extractedTime . ". Обов'язково зателефонуйте клієнту!"
                needCall := 1
                RcPlaySound("warn")
            }
        }
    }

    isPaidOrder   := 0
    paymentMethod := ""
    paymentNum    := ""

    ; 1. ПЕРЕВІРКА НА ОПЛАЧЕНО / ОНЛАЙН-ОПЛАТУ / КАРТКУ НА САЙТІ / QR
    if RegExMatch(workComment, "i)(?:---ОПЛАЧЕНО---|(?<![а-яА-ЯіїєґІЇЄҐёЁa-zA-Z])(?:ОПЛАЧЕНО|Оплачено|Оплачен|Картою\s+на\s+сайті|Картой\s+на\s+сайте|Картою\s+онлайн|Картой\s+онлайн|Оплата\s+карткою|Оплата\s+картой|LiqPay|WayForPay|Portmone|Apple\s*Pay|Google\s*Pay|MonoPay)(?![а-яА-ЯіїєґІЇЄҐёЁa-zA-Z]))") {
        isPaidOrder   := 1
        paymentMethod := "Оплачено"
        if RegExMatch(workComment, "i)(?:---ОПЛАЧЕНО---\s*)?(?:Картою[^№\r\n]*|ОПЛАЧЕНО\s*|Оплачен[оа]?\s*(?:онлайн|на сайті|карткою)?\s*)№?\s*(\d+)", mCard)
            paymentNum := mCard1
        else if RegExMatch(workComment, "i)№\s*(\d{5,})", mNum)
            paymentNum := mNum1
    } else if RegExMatch(workComment, "i)QR\s*code[^\d]*(\d+)", mQR) {
        isPaidOrder   := 1
        paymentMethod := "QR"
        paymentNum    := mQR1
    } else if RegExMatch(workComment, "i)(?<![а-яА-ЯіїєґІЇЄҐёЁa-zA-Z])QR(?![а-яА-ЯіїєґІЇЄҐёЁa-zA-Z])") {
        isPaidOrder   := 1
        paymentMethod := "QR"
    }

    ; 2. ГОТІВКА (ТІЛЬКИ ЯКЩО НЕ ОПЛАЧЕНО!)
    if (!isPaidOrder) {
        if RegExMatch(workComment, "i)(?:Готівкою|Наличными|Готівка|Наличные)\s*№?\s*(\d*)", mCash) {
            paymentMethod := "Готівкою"
            paymentNum    := mCash1
            autoCash      := 1
        }
    }

    ; 3. РЕШТА З: (ТІЛЬКИ ДЛЯ ГОТІВКИ, КАТЕГОРИЧНО ЗАБОРОНЕНО ДЛЯ ОПЛАЧЕНИХ ЗАМОВЛЕНЬ)
    if (isPaidOrder) {
        autoCash     := 0
        clientChange := ""
        calcChange   := 0
    } else {
        if RegExMatch(workComment, "i)(?:[Рр]ешт[уа]|[Сс]дач[ау])\s+з[:\s]+(\d+)", mReshta) {
            clientChange := mReshta1
            autoCash     := 1
            if (paymentMethod == "")
                paymentMethod := "Готівкою"
        } else if RegExMatch(workComment, "i)(?:[Рр]ешт[уа]|[Сс]дач[ау])\s+з[:\s]+(ні|нет|без(?:\s+решти|\s+сдачи)?|no|0)") {
            clientChange := "0"
            autoCash     := 1
            if (paymentMethod == "")
                paymentMethod := "Готівкою"
        }
    }

    if RegExMatch(workComment, "i)(?:Звичайні|Звичайних)[^\d]*(\d+)", mNorm) {
        parsedSticksNorm := mNorm1
        autoSticksNorm := 1
    }
    if RegExMatch(workComment, "i)(?:Учбові|Навчальні)[^\d]*(\d+)", mEdu) {
        parsedSticksEdu := mEdu1
        autoSticksEdu := 1
    }

    hasPershemob := 0
    if (RcFirstOrderGunkanEnabled && RegExMatch(workComment, "i)!!!ПЕРШЕМОБ")) {
        autoGunkan   := 1
        hasPershemob := 1
    }

    if (RC_GIFTS_ENABLED && orderSum > 0) {
        if (orderSum >= 1599)
            autoBurger := 1
        else if (orderSum >= 999)
            autoSandwich := 1
        else if (orderSum >= 699)
            autoPepsi := 1
    }

    ; --- Кухня (розширений regex + позначка алергії) ---
    kitchenNote    := ""
    textForKitchen := workComment
    textForKitchen := RegExReplace(textForKitchen, "i)Пост-\d+", " ")
    textForKitchen := RegExReplace(textForKitchen, "i)---ОПЛАЧЕНО---", " ")
    textForKitchen := RegExReplace(textForKitchen, "i)Картою[^№\r\n]*№\s*\d+", " ")
    textForKitchen := RegExReplace(textForKitchen, "i)Готівкою\s*№?\s*\d*", " ")
    textForKitchen := RegExReplace(textForKitchen, "i)QR\s*code\s*№?\s*\d*", " ")
    textForKitchen := RegExReplace(textForKitchen, "i)(*UCP)\b(?:Фоп|ФОП|FOP)\b[\s\S]*?(?=(?:\||$|\d{4}-\d{2}-\d{2}))", " ")
    textForKitchen := RegExReplace(textForKitchen, "\d{4}-\d{2}-\d{2}(?:\s+\d{1,2}:\d{2})?", " ")
    textForKitchen := RegExReplace(textForKitchen, "i)(*UCP)\b(?:Сайт|Mob|Моб)\b", " ")
    textForKitchen := RegExReplace(textForKitchen, "i)Найближчим\s+часом", " ")
    textForKitchen := RegExReplace(textForKitchen, "i)(?:[Рр]ешт[уа]|[Сс]дач[ау])\s+з[:\s]+[^\s.,;!?]+", " ")
    textForKitchen := RegExReplace(textForKitchen, "i)(*UCP)\b(?:вул|пров|просп|бул|наб|майдан|площ|шосе|тупик|проїзд|заїзд)\.?\s+[^\s.,;!?]+", " ")
    Loop {
        if (!RegExMatch(textForKitchen, "i)(*UCP)((?:(?:дуже|сильно|трохи|трішки|будь\s*ласка)\s+)?(?:без\s+(?!решт|здач|дзвін|звонк|прибор|палич|контакт|вул|буд|кв|під|домофон|поверх|код)[а-яіїєґa-z]+|не\s+(?:додавати|додавайте|кладіть|класти|клас[ьт]и|ложите|кладите|клад[іиь]|положить|положите)|алерг|аллерг|(?:менше|меньше)\s+[а-яіїєґ]+|добре\s+просмаж|хрумткими|хрусткими|хрустящ|покласти|більше\s+[а-яіїєґ]+|(?<![а-яА-ЯіїєґІЇЄҐёЁa-zA-Z])(?:не\s+)?(?:по|на|роз|раз)?(?:різат|ріж|резат|резан|реж)[а-яіїєґa-z]*(?![а-яА-ЯіїєґІЇЄҐёЁa-zA-Z])|соус[ауи]?\s+(?:окремо|отдельно)|підпиш[іи]|підписати\s+бокс|подпиш[ит]|гостр[оаиіе]|острый)[^.,;!?\r\n]*)", kMatch))
            break
        candidate := Trim(kMatch1)
        if (kitchenNote != "")
            kitchenNote .= " | "
        kitchenNote .= candidate
        textForKitchen := StrReplace(textForKitchen, kMatch1, "", , 1)
    }
    if (kitchenNote != "") {
        if (hasAllergy)
            infoText := "🚨 АЛЕРГІЯ! " . kitchenNote
        else
            infoText := "🍳 " . kitchenNote
    } else if (hasAllergy) {
        infoText := "🚨 АЛЕРГІЯ — окремий бокс, підписати!"
    }

    if (hasPershemob) {
        if (infoText == "")
            infoText := "ПЕРШЕМОБ"
        else if (!InStr(infoText, "ПЕРШЕМОБ"))
            infoText := "ПЕРШЕМОБ | " . infoText
    }

    ; --- Адресні нотатки: явні маркери ---
    if RegExMatch(workComment, "i)(*UCP)(?:Коментар|Комментарий)\s+(?:до?|к)\s*адрес[иу]?:\s*(.*?)(?=\s*(?:(?:Підготувати\s+)?(?:решт[ау]|сдач[ау])|без\s+решт|без\s+здач|\b(?:Готівкою|Картою|ОПЛАЧЕНО|QR\s*code)\b|Купон:|Подарунок:|Промокод:|Прибори:|Звичайні:|Учбові:|Найближчим|Самовивіз|\b(?:Фоп|ФОП|FOP)\b|\d{4}-\d{2}-\d{2}|$))", mAddr)
        addrNote := Trim(mAddr1)
    if RegExMatch(workComment, "i)(*UCP)(?<![а-яА-ЯіїєґІЇЄҐёЁa-zA-Z])доставка:\s*(.*?)(?=\s*(?:Купон:|Подарунок:|Прибори:|Найближчим|Самовивіз|\b(?:Фоп|ФОП|FOP)\b|\d{4}-\d{2}-\d{2}|$))", mDel) {
        cand := Trim(mDel1)
        if (cand != "" && !InStr(addrNote, cand))
            addrNote := (addrNote != "") ? (addrNote . " | " . cand) : cand
    }

    ; --- Пред-чистка тексту для адресного парсингу (зрізаємо шум) ---
    textForAddr := workComment
    ; Зрізаємо Фоп і ВСЕ що йде після нього (адреса/самовивіз, які система передає в кінці)
    textForAddr := RegExReplace(textForAddr, "i)(*UCP)\b(?:Фоп|ФОП|FOP)\b[\s\S]*$", " ")
    textForAddr := RegExReplace(textForAddr, "i)Пост-\d+", " ")
    textForAddr := RegExReplace(textForAddr, "i)(?<![а-яА-ЯіїєґІЇЄҐёЁa-zA-Z])(Mob|Сайт)(?![а-яА-ЯіїєґІЇЄҐёЁa-zA-Z])", " ")
    textForAddr := RegExReplace(textForAddr, "i)!!!ПЕРШЕМОБ", " ")
    textForAddr := RegExReplace(textForAddr, "i)(Передзвонити|Перетелефонувати)", " ")
    textForAddr := RegExReplace(textForAddr, "-{2,}[^-]+-{2,}|-{2,}", " ")
    textForAddr := RegExReplace(textForAddr, "i)Картою[^№\r\n]*№\s*\d+", " ")
    textForAddr := RegExReplace(textForAddr, "i)(?:на\s+сайті|на\s+сайте)\s*№?\s*\d*", " ")
    textForAddr := RegExReplace(textForAddr, "i)Готівкою\s*№\s*\d+", " ")
    textForAddr := RegExReplace(textForAddr, "i)ОПЛАЧЕНО\s*№?\s*\d*", " ")
    textForAddr := RegExReplace(textForAddr, "i)QR\s*code\s*№?\s*\d+", " ")
    textForAddr := RegExReplace(textForAddr, "№\s*\d+", " ")
    textForAddr := RegExReplace(textForAddr, "\d{4}-\d{2}-\d{2}(?:\s+\d{1,2}:\d{2})?", " ")
    textForAddr := RegExReplace(textForAddr, "i)Прибори:[^|]*?(?=(?:Купон|Подарунок|Найближчим|Самовивіз|Знижка|$))", " ")
    textForAddr := RegExReplace(textForAddr, "i)Купон:[^|]*?(?=(?:Прибори|Подарунок|Найближчим|Самовивіз|Знижка|$))", " ")
    textForAddr := RegExReplace(textForAddr, "i)Подарунок:[^|]*?(?=(?:Прибори|Купон|Найближчим|Самовивіз|Знижка|$))", " ")
    textForAddr := RegExReplace(textForAddr, "i)Звичайні:\s*\d+", " ")
    textForAddr := RegExReplace(textForAddr, "i)Учбові:\s*\d+", " ")
    textForAddr := RegExReplace(textForAddr, "i)(?:Підготувати\s+)?решт[ау]\s*(?:з|с)?[:\s]+\S+", " ")
    textForAddr := RegExReplace(textForAddr, "i)сдач[ау]\s*(?:з|с)?[:\s]+\S+", " ")
    textForAddr := RegExReplace(textForAddr, "i)без\s+(?:решт[аи]?|здач[іе]?)", " ")
    textForAddr := RegExReplace(textForAddr, "i)Знижка(?:\s+\S+){1,3}\s*-?\d*", " ")
    textForAddr := RegExReplace(textForAddr, "i)Найближчим\s+часом", " ")
    textForAddr := RegExReplace(textForAddr, "i)Самовивіз:\s*[^\.\r\n]+?(?=(?:Знижка|Доставка|Прибори|Купон|Подарунок|$))", " ")
    ; Прибираємо "Коментар до адреси:" — вже оброблений явним маркером, не дублюємо
    textForAddr := RegExReplace(textForAddr, "i)(?:Коментар|Комментарий)\s+(?:до?|к)\s*адрес[иу]?:.*?(?=(?:\||Купон:|Подарунок:|Прибори:|Знижка|Найближчим|Самовивіз|\d{4}-\d{2}|$))", " ")
    ; Прибираємо назву вулиці з кінця — вона вже пішла в перевірку адреси, тут шум
    _stTypesRegex := "вул\.?|вулиця|просп\.?|проспект|пров\.?|провулок|шосе|бульв\.?|бульвар|набережна|узвіз|площа|майдан|тупик|проїзд|алея"
    textForAddr := RegExReplace(textForAddr, "i)(*UCP)(?:\b(?:" . _stTypesRegex . ")\s+)?(?:[А-ЯІЇЄҐа-яіїєґ0-9\'\-]+\s*){1,4}(?:\b(?:" . _stTypesRegex . ")\b)?\s*(?:\([^)]*\))?\s*$", " ")

    ; --- Адресні нотатки за ключовиками (розширений набір) ---
    Loop {
        if (!RegExMatch(textForAddr, "i)([^.,;!?\r\n]*(?:домофон|під'їзд|подъезд|поверх\b|этаж|квартир[аи]|кв\s*\d|парадн|будинок(?!\s+\d)|дом\b|зателефону|набрати|наберіть|наберите|подзвон|позвон|(?<!пере)(?<!Пере)дзвонит|(?<!пере)(?<!Пере)дзвоніть|звонить|код\s|шлагбаум|зустрін|встрет|вийду|выйду|консьєрж|ресепшн|рецепц|охорон|заїзд|заїжджати|вхід|вход|корпус|фасад|ворот[аи]?|брам[аи]|хвіртк|паркан|забор|ЖК(?![а-яА-ЯіїєґІЇЄҐёЁa-zA-Z])|БЦ(?![а-яА-ЯіїєґІЇЄҐёЁa-zA-Z])|ТРЦ(?![а-яА-ЯіїєґІЇЄҐёЁa-zA-Z])|ТЦ(?![а-яА-ЯіїєґІЇЄҐёЁa-zA-Z])|торгов(?:ий|ого|ому)\s+центр|бизнес\s+центр|бізнес\s+центр|до\s+оф[іи]су|в\s+оф[іи]с|оф[іи]с(?![а-яА-ЯіїєґІЇЄҐёЁa-zA-Z])|двір(?![а-яА-ЯіїєґІЇЄҐёЁa-zA-Z])|двор(?![а-яА-ЯіїєґІЇЄҐёЁa-zA-Z])|у\s+двор[іе]|во\s+двор[еі]|задн[ийі]й\s+двір|задний\s+двор|за\s+домом|орієнтир|ориентир|навпроти|напроти|напротив|між\s+|между\s+|поряд\s+з|поруч\s+з|возле|біля\s+(?!буд|під'ї|дом[ау])|рядом|зі\s+сторони|со\s+стороны|метро(?![а-яА-ЯіїєґІЇЄҐёЁa-zA-Z])|м\.\s*[А-ЯІЇЄҐ]|АТБ|Сільпо|Епіцентр|Ашан|школ[аиу]|садок|садочок|інститут|институт|університет|університету|університеті|лікарн|больниц|поліклін|поликлин|госпітал|КПП|блок-пост|військов|военн|приватний\s+сектор|частный\s+сектор|приватн|частн|парк\s+|сквер|зупинк|остановк|пам'?ятник|памятник|по\s+червоній\s+лінії|по\s+красной\s+линии)[^.,;!?\r\n]*)", aMatch))
            break
        candidate := Trim(aMatch1)
        candidate := RegExReplace(candidate, "\s+", " ")
        if (candidate != "" && StrLen(candidate) < 200) {
            alreadyCovered := 0
            Loop, Parse, addrNote, |
            {
                existingPart := Trim(A_LoopField)
                if (existingPart != "" && (InStr(candidate, existingPart) || InStr(existingPart, candidate)))
                    alreadyCovered := 1
            }
            if (!alreadyCovered)
                addrNote := (addrNote != "") ? (addrNote . " | " . candidate) : candidate
        }
        textForAddr := StrReplace(textForAddr, aMatch1, "", , 1)
    }

    ; --- Третя особа отримувач → в адресну нотатку ---
    Loop {
        if (!RegExMatch(textForAddr, "i)([^.,;!?\r\n]*(?:отримувач|получатель|забере(?:\s+його|\s+замовлення)?|заберет|получит|віддати|віддасть|передати|передасть|занес[іи]ть|віднес[іи])[^.,;!?\r\n]*)", rMatch))
            break
        candidate := Trim(rMatch1)
        if (candidate != "" && !InStr(addrNote, candidate)) {
            addrNote := (addrNote != "") ? (addrNote . " | 👤 " . candidate) : ("👤 " . candidate)
        }
        textForAddr := StrReplace(textForAddr, rMatch1, "", , 1)
    }

    ; --- Телефон у вільному тексті (виключаючи №XXX оплати) ---
    textNoPay := RegExReplace(workComment, "i)№\s*\d+", "")
    if RegExMatch(textNoPay, "((?:\+?38\s*)?0\d{2}[\s\-]?\d{3}[\s\-]?\d{2}[\s\-]?\d{2})", mPhone) {
        phoneClean := RegExReplace(mPhone1, "[\s\-]", "")
        if (StrLen(phoneClean) >= 10) {
            phoneTag := "📞 Доп. контакт: " . phoneClean
            if (!InStr(addrNote, phoneClean))
                addrNote := (addrNote != "") ? (addrNote . " | " . phoneTag) : phoneTag
        }
    }

    ; --- Промокод: пошук токена і звірка з базою ---
    promoFound := ""
    promoKnown := 0
    if RegExMatch(workComment, "i)[Пп]ромокод[:\s]+([A-Za-zА-Яа-яІіЇїЄєҐґ0-9_\-]{3,40})", mPromo) {
        promoFound := Trim(mPromo1)
    } else {
        ; шукати у вільному тексті відоме слово з бази
        for kLow, _ in KnownPromos {
            if RegExMatch(workComment, "i)(?<![а-яА-ЯіїєґІЇЄҐёЁa-zA-Z0-9])" . kLow . "(?![а-яА-ЯіїєґІЇЄҐёЁa-zA-Z0-9])") {
                promoFound := kLow
                break
            }
        }
    }
    if (promoFound != "") {
        promoLow := promoFound
        StringLower, promoLow, promoLow
        if (KnownPromos[promoLow])
            promoKnown := 1
        logFile := A_ScriptDir "\siv_debug.log"
        FileAppend, `n[DEBUG] %A_Now% - Event: Promo "%promoFound%" (known=%promoKnown%)`n, %logFile%
    }

    ; --- Прохання клієнта (питання/прохання) ---
    ; Regex дозволяє перетинати коми (але не крапку/знак питання/оклику/новий рядок)
    Loop {
        if (!RegExMatch(textForAddr, "i)([^.!?\r\n]{0,200}(?:будь\s+ласка|могли\s+б|якщо\s+можна|якщо\s+можливо|чи\s+можна|чи\s+можливо|можна\?|можно\s+ли|если\s+можно|просьба|прохання|прошу,?|пишіть\s+на\s+вайбер|пишите\s+на\s+вайбер|перетелефонуй|перезвонит)[^.!?\r\n]{0,150})", qMatch))
            break
        candidate := Trim(qMatch1)
        ; Занадто короткий фрагмент (лише "будь ласка" без контексту) — шум, прибираємо
        if (StrLen(candidate) < 15) {
            textForAddr := StrReplace(textForAddr, qMatch1, "", , 1)
            continue
        }
        ; Не дублюємо те, що вже є в адресній нотатці
        alreadyInAddr := 0
        Loop, Parse, addrNote, |
        {
            ap := Trim(A_LoopField)
            if (ap != "" && (InStr(candidate, ap) || InStr(ap, candidate)))
                alreadyInAddr := 1
        }
        if (!alreadyInAddr) {
            hasCustomerReq := 1
            if (customerReqText != "")
                customerReqText .= " | "
            customerReqText .= candidate
        }
        textForAddr := StrReplace(textForAddr, qMatch1, "", , 1)
    }

    ; --- Залишок тексту ---
    textForAddr := Trim(RegExReplace(textForAddr, "\s+", " "))
    if (textForAddr != "" && textForAddr != " " && StrLen(textForAddr) > 3) {
        if (!hasCustomerReq && !hasDeliveryTime && !RcIsStreetOrAddress(textForAddr, rawAddress))
            addrNote := (addrNote != "") ? (addrNote . " | " . textForAddr) : textForAddr
    }

    ; --- Python AI Parse (Enhancement) ---
    pyResp := RhGet("/api/iiko/parse_ahk?text=" . RcUriEncode(workComment))
    if (pyResp != "") {
        Loop, Parse, pyResp, `n, `r
        {
            eqPos := InStr(A_LoopField, "=")
            if (eqPos > 0) {
                pKey := SubStr(A_LoopField, 1, eqPos - 1)
                pVal := SubStr(A_LoopField, eqPos + 1)

                if (pKey == "isPickup" && pVal == "1")
                    hasPickup := 1
                if (pKey == "isFastDelivery" && pVal == "1")
                    isFastDelivery := 1
                if (pKey == "FilaClub" && pVal == "1")
                    hasFilaClub := 1
                if (pKey == "Allergy" && pVal == "1")
                    hasAllergy := 1
                if (pKey == "Birthday" && pVal == "1")
                    hasBirthday := 1
                if (pKey == "SticksNorm" && pVal != "0") {
                    parsedSticksNorm := pVal
                    autoSticksNorm := 1
                }
                if (pKey == "SticksEdu" && pVal != "0") {
                    parsedSticksEdu := pVal
                    autoSticksEdu := 1
                }
                if (pKey == "Utensils" && pVal != "0" && hasUtensils) {
                    parsedUtensils := pVal
                    autoUtensils := 1
                }
                if (pKey == "RestChange" && pVal != "") {
                    clientChange := pVal
                    autoCash := 1
                }
                if (pKey == "addrNote" && pVal != "") {
                    pVal := RcCleanAddressNote(pVal, rawAddress, commentStreet)
                    if (pVal != "" && !RcIsStreetOrAddress(pVal, rawAddress)) {
                        if (addrNote == "")
                            addrNote := pVal
                        else {
                            pValLow := pVal
                            StringLower, pValLow, pValLow
                            addrLow := addrNote
                            StringLower, addrLow, addrLow
                            if (addrLow == pValLow || InStr(addrLow, pValLow)) {
                                ; вже є в addrNote
                            } else if (InStr(pValLow, addrLow)) {
                                ; addrNote чистіший та коротший — зберігаємо addrNote
                            } else {
                                addrNote := addrNote . " | " . pVal
                            }
                        }
                    }
                }
                if (pKey == "kitchenNote" && pVal != "") {
                    if (!InStr(kitchenNote, pVal))
                        kitchenNote := (kitchenNote != "") ? (kitchenNote . " | " . pVal) : pVal
                }
                if (pKey == "infoText" && pVal != "")
                    infoText := pVal
                if (pKey == "isPost" && pVal == "1")
                    isPost := 1
                if (pKey == "postNum" && pVal != "")
                    postNum := pVal
                if (pKey == "needCall" && pVal == "1")
                    needCall := 1
            }
        }
    }

    if (hasPershemob && !InStr(infoText, "ПЕРШЕМОБ")) {
        infoText := (infoText != "") ? ("ПЕРШЕМОБ | " . infoText) : "ПЕРШЕМОБ"
    }

    ; --- Клієнт замовив прибори (Виделка/Ніж/Ложка) → палички НЕ пробиваємо ---
    if (hasUtensils)
    {
        parsedSticksNorm := "0"
        parsedSticksEdu  := "0"
        autoSticksNorm := 0
        autoSticksEdu  := 0
    }

    ; ==== DEBUG: дамп розбору ====
    FormatTime, _dbgT,, yyyy-MM-dd HH:mm:ss
    _dbg := "==== " . _dbgT . " | No=" . kcLastNo . " ===="
    _dbg .= "`nRAW    : " . workComment
    _dbg .= "`nKITCHEN: " . infoText
    _dbg .= "`nKITraw : " . kitchenNote
    _dbg .= "`nADDR   : " . addrNote
    _dbg .= "`nCUSTREQ: " . customerReqText
    _dbg .= "`nPICKUP : " . hasPickup . " / " . pickupPoint . " -> " . PickupConcept(pickupPoint)
    _dbg .= "`nPAY    : " . paymentMethod . " #" . paymentNum . " | change=" . clientChange . " | isPaid=" . isPaidOrder
    _dbg .= "`nSTICKS : norm=" . parsedSticksNorm . " edu=" . parsedSticksEdu
    _dbg .= "`nUTENS  : text=[" . utensilsText . "] qty=" . parsedUtensils
    _dbg .= "`n"
    FileAppend, %_dbg%`n, %A_ScriptDir%\parse_debug.log, UTF-8

    cleanParts := []

    if RegExMatch(workComment, "i)(Знижка\s+на\s+таксі:\s*-\d+)", mTaxi)
        cleanParts.Push(Trim(mTaxi1))

    if RegExMatch(workComment, "i)(Знижка\s+самовивіз:\s*-\d+)", mPickDisc)
        cleanParts.Push(Trim(mPickDisc1))

    if (hasPickup)
        cleanParts.Push("САМОВИВІЗ")

    if (needCall)
        cleanParts.Push("Передзвонити")

    if (paymentMethod != "") {
        if (paymentNum != "")
            cleanParts.Push(paymentMethod . " №" . paymentNum)
        else
            cleanParts.Push(paymentMethod)
    }

    if (hasBirthday)
        cleanParts.Push("🎂 ДН — знижка")

    if (promoFound != "") {
        if (promoKnown)
            cleanParts.Push("Промо: " . promoFound)
        else
            cleanParts.Push("❓Промо НОВИЙ: " . promoFound)
    }

    cleanComment := ""
    for i, part in cleanParts
        cleanComment .= (cleanComment != "" ? " " : "") . part

    if (isPaidOrder || clientChange == "0")
        calcChange := 0
    else if (clientChange != "" && clientChange >= orderSum)
        calcChange := clientChange
    else if (orderSum > 0)
        calcChange := Ceil(orderSum / 200) * 200
    else
        calcChange := 1000

    ; --- Виявляємо "Вулиця не обрана" в адресі ---
    addrNotSelected := (rawAddress != "" && InStr(rawAddress, "Вулиця не обрана") > 0)

    ; --- Порівняння вулиці з коментаря vs адресна строка ---
    addrMismatch      := 0
    commentStreet     := ""
    commentStreetType := ""
    rcDebugLog        := ""
    if (!hasPickup && rawAddress != "" && rawComment != "") {
        ; Зачищаємо відомий шум — залишається тільки вулиця
        sw := rawComment
        rcDebugLog .= "[1] rawComment=`"" . SubStr(sw, 1, 120) . "`"`n"
        sw := RegExReplace(sw, "i)!*ПЕРШЕМОБ", " ")
        sw := RegExReplace(sw, "i)Сайт|Mob|Моб", " ")
        sw := RegExReplace(sw, "i)Пост-\d+", " ")
        sw := RegExReplace(sw, "i)Передзвонити|Перетелефонувати", " ")
        sw := RegExReplace(sw, "i)---ОПЛАЧЕНО---", " ")
        sw := RegExReplace(sw, "i)Готівкою\s*№?\s*\d*", " ")
        sw := RegExReplace(sw, "i)Картою[^№\r\n]*№\s*\d+", " ")
        sw := RegExReplace(sw, "i)ОПЛАЧЕНО\s*№?\s*\d+", " ")
        sw := RegExReplace(sw, "i)QR\s*code\s*№?\s*\d+", " ")
        sw := RegExReplace(sw, "i)№\s*\d+", " ")
        sw := RegExReplace(sw, "i)Найближчим\s+часом", " ")
        sw := RegExReplace(sw, "i)Якнайшвидше|Як\s+найшвидше", " ")
        sw := RegExReplace(sw, "i)Знижка\s+\S+\s*-?\d*", " ")
        sw := RegExReplace(sw, "i)Купон:.*?(?=\||Київ|Харків|Одеса|Дніпро|Вінниця|вул|просп|пров|бульв|площа|$)", " ")
        sw := RegExReplace(sw, "i)Подарунок:.*?(?=\||Київ|Харків|Одеса|Дніпро|Вінниця|вул|просп|пров|бульв|площа|$)", " ")
        sw := RegExReplace(sw, "i)Прибори:.*?(?=\||Київ|Харків|Одеса|Дніпро|Вінниця|вул|просп|пров|бульв|площа|$)", " ")
        sw := RegExReplace(sw, "i)Решт[ау]\s+з[:\s]+\S+", " ")
        sw := RegExReplace(sw, "i)Промокод[:\s]+\S+", " ")
        sw := RegExReplace(sw, "i)FilaClub|Филоклаб", " ")
        sw := RegExReplace(sw, "i)Коментар\s+до\s+адреси[:\s]*", " ")
        sw := RegExReplace(sw, "i)Коментарій\s+до\s+адреси[:\s]*", " ")
        sw := RegExReplace(sw, "i)Фоп\s+[А-ЯІЇЄҐа-яіїєґ\.\s]+", " ")
        sw := RegExReplace(sw, "i)Самовивіз[^\r\n]*", " ")
        sw := RegExReplace(sw, "\d{4}-\d{2}-\d{2}(?:\s+\d{1,2}:\d{2})?", " ")
        sw := RegExReplace(sw, "(?<!\d)\d{1,2}:\d{2}(?!\d)", " ")
        sw := RegExReplace(sw, "\d+", " ")
        sw := RegExReplace(sw, "[^Ѐ-ӿ\s\-]", " ")   ; залишаємо тільки кириличні слова

        sw := RegExReplace(sw, "i)(?:домофон|під'їзд|подъезд|поверх|этаж|квартир[аи]?|кв\s*\d|парадн|будинок|дом\b|код\s)[^.,;!?\r\n]*", " ")

        sw := Trim(RegExReplace(sw, "\s+", " "))
        rcDebugLog .= "[2] after cleanup=`"" . sw . "`"`n"

        ; Типи вулиць (порядок важливий: довші варіанти першими)
        streetTypesList := "проспект|провулок|вулиця|бульвар|площадь|переулок|набережна|шосе|узвіз|тупік|тупик|проїзд|алея|площа|просп|пров|вул"

        ; АДРЕСА ЗАВЖДИ В КІНЦІ — беремо лише останні 6 слів щоб не плутати з текстом посередині
        swTail := sw
        wordArr := StrSplit(sw, " ")
        if (wordArr.MaxIndex() > 6) {
            swTail := ""
            startIdx := wordArr.MaxIndex() - 5
            Loop, % wordArr.MaxIndex() - startIdx + 1
            {
                swTail .= (A_Index > 1 ? " " : "") . wordArr[startIdx + A_Index - 1]
            }
        }
        rcDebugLog .= "[3] swTail=`"" . swTail . "`"`n"

        ; Витягуємо ТИП вулиці тільки з хвостової частини
        commentStreetType := ""
        sw2 := " " . swTail . " "
        Loop, Parse, streetTypesList, |
        {
            tw := A_LoopField
            if RegExMatch(sw2, "i)(?<=\s)" . tw . "(?=\s)") {
                commentStreetType := tw
                break
            }
        }
        rcDebugLog .= "[4] commentStreetType=`"" . commentStreetType . "`"`n"

        ; Витягуємо НАЗВУ вулиці: прибираємо тип, беремо останнє слово що лишилось
        swName := swTail
        if (commentStreetType != "")
            swName := RegExReplace(swName, "i)(?:^|\s)" . commentStreetType . "(?:\s|$)", " ")
        swName := Trim(RegExReplace(swName, "\s+", " "))
        if RegExMatch(swName, "([А-ЯІЇЄҐа-яіїєґёЁ][А-ЯІЇЄҐа-яіїєґёЁ\-]{2,})\s*$", mLast)
            commentStreet := mLast1
        rcDebugLog .= "[5] commentStreet=`"" . commentStreet . "`"`n"
        rcDebugLog .= "[6] rawAddress=`"" . rawAddress . "`"`n"

        ; Порівнювати з адресою тільки якщо знайдено ТИП вулиці в коментарі
        ; (без типу — "Парковка", "Коментар" і подібне не є назвою вулиці)
        if (commentStreet != "" && commentStreetType != "" && StrLen(commentStreet) > 3) {
            StringLower, cLow, commentStreet
            addrCopy := rawAddress
            StringLower, addrCopy, addrCopy

            nameInAddr := InStr(addrCopy, cLow)

            ; Перевіряємо тип вулиці (якщо клієнт вказав тип і в адресі теж є тип)
            typeOk := 1
            if (commentStreetType != "") {
                StringLower, ctLow, commentStreetType
                ; Шукаємо тип в адресному рядку
                addrTypeLow := ""
                addrCopy2 := " " . addrCopy . " "
                Loop, Parse, streetTypesList, |
                {
                    tw2 := A_LoopField
                    if RegExMatch(addrCopy2, "i)(?<=[\s,])" . tw2 . "(?=[\s,])") {
                        addrTypeLow := tw2
                        break
                    }
                }
                if (addrTypeLow != "") {
                    ; Скорочення сумісні: "вул" ⊂ "вулиця", "пров" ⊂ "провулок" тощо
                    typeOk := InStr(addrTypeLow, ctLow) || InStr(ctLow, addrTypeLow)
                }
                ; Якщо в адресі нема типу взагалі — не штрафуємо
            }

            rcDebugLog .= "[7] nameInAddr=" . nameInAddr . " typeOk=" . typeOk . "`n"
            if (!nameInAddr || !typeOk) {
                addrMismatch := 1
                RcPlaySound("err")
            }
        }
        rcDebugLog .= "[8] addrMismatch=" . addrMismatch . "`n"

        ; Записуємо лог завжди
        logFile := A_ScriptDir "\siv_debug.log"
        FileAppend, `n[ADDR-PARSE] %A_Now%`n%rcDebugLog%, %logFile%
    }

    ; --- Перевірка перекритих вулиць (brands/rollclub/BlockedStreets.txt) ---
    if (!hasPickup && rawAddress != "") {
        blockedInfo := RcBlockedStreetHit(rawAddress)
        if (blockedInfo != "") {
            blockedHit := 1
            RcPlaySound("err")
        }
    }
    ; --- Фінальна санітизація addrNote: видаляємо дублювання самої вулиці / адреси ---
    addrNote := RcCleanAddressNote(addrNote, rawAddress, commentStreet)

return

; ========================================================
; ПУЛЬТ КЕРУВАННЯ
; ========================================================
DrawRollclub:
    RcKitchenCardHide()
    RcKC := {dismissed:false}
    RhStaticColors := {}
    Gui, Roll:Destroy
    Gui, Roll:+AlwaysOnTop -MaximizeBox -MinimizeBox +ToolWindow

    RhApplyTheme()
    RhB_Gift := RhB_Accent

    _brandName := (BRAND == "rollclub") ? "Roll Club" : "Roll House"
    _orderType := isPickup ? "Самовивіз" : "Доставка"
    _serverPill := RH_SERVER_OK ? "ONLINE" : "OFFLINE"
    FormatTime, _rhNow,, dd.MM.yyyy HH:mm

    Gui, Roll:Color, %RhC_BG%, %RhC_Panel%
    Gui, Roll:Margin, 16, 16

    x0 := 16
    w0 := 328
    gap := 8
    curY := 14

    ; Header
    Gui, Roll:Font, s8 norm c%RhC_Muted%, %RhFontName%
    Gui, Roll:Add, Text, x%x0% y%curY% w72 h18 +0x200, Бренд
    Gui, Roll:Font, s14 bold c%RhC_Text%, %RhFontName%
    Gui, Roll:Add, Text, x%x0% y32 w142 h26 +0x200, Roll Club

    Gui, Roll:Font, s8 norm c%RhC_Muted%, %RhFontName%
    Gui, Roll:Add, Text, x174 y14 w136 h22 Right +0x200, %_rhNow%
    Gui, Roll:Font, s13 bold c%RhC_Text%, Segoe UI Symbol
    Gui, Roll:Add, Text, x316 y14 w32 h26 Center +Border +0x200 HwndhSettingsGear gOpenSettings, ⚙
    RhRegColor(hSettingsGear, RhB_CardFill, RhB_Text)

    Gui, Roll:Font, s8 bold cFFFFFF, %RhFontName%
    Gui, Roll:Add, Text, x16 y54 w66 h20 Center +0x200 HwndhOnlinePill vRhServerPill, %_serverPill%
    RhRegColor(hOnlinePill, (RH_SERVER_OK ? RhB_Green : RhB_Red), RhB_White)
    Gui, Roll:Font, s8 bold c%RhC_Text%, %RhFontName%
    Gui, Roll:Font, s8 norm c%RhC_Muted%, %RhFontName%
    Gui, Roll:Add, Text, x90 y54 w254 h22 Center +0x200, %_rhNow% · F1 СІВ
    curY := 84

    ; ZONE BLOCK — саме важливе, має бути одразу помітним!
    _initialZoneTxt := "Визначення зони..."
    if (hasPickup) {
        _initialZoneTxt := "САМОВИВІЗ" . (pickupPoint != "" ? (": " . pickupPoint) : "")
    } else if (rawAddress = "") {
        _initialZoneTxt := "Адресу не знайдено"
    }
    Gui, Roll:Font, s9 bold c555555, %RhFontName%
    Gui, Roll:Add, Text, x%x0% y%curY% w%w0% h28 Center +0x200 HwndhZoneBox vMapSearch gRcRecheckZoneOrPoint, %_initialZoneTxt%
    if (hasPickup)
        RhRegColor(hZoneBox, RhB_Green, RhB_White)
    else if (rawAddress = "")
        RhRegColor(hZoneBox, 0xE8E8E8, 0x777777)
    else
        RhRegColor(hZoneBox, 0xE8E8E8, 0x555555)
    curY += 30
    _kitchInitTxt := (hasPickup && IsObject(RcCurrentKitchen)) ? RcCurrentKitchen.Name : ""
    Gui, Roll:Font, s8 norm c%RhC_Muted%, %RhFontName%
    Gui, Roll:Add, Text, x%x0% y%curY% w%w0% h16 +0x200 +0x4000 gRcShowKitchenCard vKitchenStatusText, %_kitchInitTxt%
    curY += 20

    ; Alerts
    Gui, Roll:Font, s8 bold c%RhC_Muted%, %RhFontName%
    Gui, Roll:Add, Text, x%x0% y%curY% w%w0% h16 +0x200, ВАЖЛИВО
    curY += 20
    if (isFutureDate) {
        ; Сигнал — передзамовлення
        RcPlaySound("future")
        Gui, Roll:Font, s9 bold cFFFFFF, %RhFontName%
        _fdLabel := "ПЕРЕДЗАМОВЛЕННЯ"
        if (futureTime != "")
            _fdLabel .= " — " . futureTime
        if (warnReason != "")
            _fdLabel .= " (" . warnReason . ")"
        Gui, Roll:Add, Text, x%x0% y%curY% w%w0% h24 Center +0x200 HwndhFutureDate, %_fdLabel%
        RhRegColor(hFutureDate, RhB_Red, RhB_White)
        curY += 28
    }
    if (hasAllergy) {
        Gui, Roll:Font, s9 bold cFFFFFF, %RhFontName%
        Gui, Roll:Add, Text, x%x0% y%curY% w%w0% h24 Center +0x200 HwndhAllergy, АЛЕРГІЯ
        RhRegColor(hAllergy, RhB_Red, RhB_White)
        curY += 28
    }
    if (timeConflictPlaque != "") {
        Gui, Roll:Font, s8 bold cFFFFFF, %RhFontName%
        Gui, Roll:Add, Text, x%x0% y%curY% w%w0% h30 Center HwndhTimeAlert vRhTimeAlert, %timeConflictPlaque%
        RhRegColor(hTimeAlert, RhB_Red, RhB_White)
        curY += 34
    }
    if (hasFilaClub) {
        Gui, Roll:Font, s8 bold c%RhC_Text%, %RhFontName%
        Gui, Roll:Add, Text, x%x0% y%curY% w%w0% h22 Center +0x200 HwndhFila, FILA CLUB
        RhRegColor(hFila, RhB_StatusSoft, RhB_Text)
        curY += 26
    }
    if (hasBirthday) {
        Gui, Roll:Font, s8 bold c%RhC_Text%, %RhFontName%
        Gui, Roll:Add, Text, x%x0% y%curY% w%w0% h22 Center +0x200 HwndhBDay, ДЕНЬ НАРОДЖЕННЯ
        RhRegColor(hBDay, RhB_StatusSoft, RhB_Text)
        curY += 26
    }
    if (promoFound != "") {
        if (promoKnown) {
            Gui, Roll:Font, s8 bold c%RhC_Text%, %RhFontName%
            Gui, Roll:Add, Text, x%x0% y%curY% w%w0% h22 Center +0x200 HwndhPromoBase, ПРОМО В БАЗІ: %promoFound%
            RhRegColor(hPromoBase, RhB_StatusSoft, RhB_Text)
        } else {
            Gui, Roll:Font, s8 bold cFFFFFF, %RhFontName%
            Gui, Roll:Add, Text, x%x0% y%curY% w212 h22 Center +0x200 HwndhPromoNew, НОВЕ ПРОМО: %promoFound%
            RhRegColor(hPromoNew, RhB_Red, RhB_White)
            Gui, Roll:Font, s8 bold c%RhC_Text%, %RhFontName%
            Gui, Roll:Add, Text, x236 y%curY% w108 h22 Center +Border +0x200 HwndhAppendPromo gAppendPromoToBase, В базу
            RhRegColor(hAppendPromo, RhB_CardFill, RhB_Text)
        }
        curY += 26
    }
    if (hasCustomerReq) {
        Gui, Roll:Font, s8 bold c%RhC_Muted%, %RhFontName%
        Gui, Roll:Add, Text, x%x0% y%curY% w%w0% h16 +0x200, ПРОХАННЯ КЛІЄНТА
        curY += 18
        Gui, Roll:Font, s9 norm c%RhC_Text%, %RhFontName%
        Gui, Roll:Add, Edit, x%x0% y%curY% w%w0% r2 ReadOnly -E0x200, %customerReqText%
        curY += 44
    }
    if (needCall) {
        Gui, Roll:Font, s9 bold cFFFFFF, %RhFontName%
        _callTxt := (timeCallAlert != "") ? timeCallAlert : "ПЕРЕДЗВОНИТИ КЛІЄНТУ"
        Gui, Roll:Add, Text, x%x0% y%curY% w%w0% h22 Center +0x200 HwndhNeedCall vRhCallAlert, %_callTxt%
        RhRegColor(hNeedCall, RhB_Red, RhB_White)
        curY += 28
    } else if (!isPost) {
        Gui, Roll:Font, s9 bold c%RhC_Text%, %RhFontName%
        _callTxt := (timeCallAlert != "") ? timeCallAlert : "НОВИЙ КЛІЄНТ — зателефонуй"
        _callColor := (timeCallAlert != "") ? RhB_Red : RhB_StatusSoft
        _callFg := (timeCallAlert != "") ? RhB_White : RhB_Text
        Gui, Roll:Add, Text, x%x0% y%curY% w%w0% h22 Center +0x200 HwndhNeedCall vRhCallAlert, %_callTxt%
        RhRegColor(hNeedCall, _callColor, _callFg)
        curY += 28
    } else {
        Gui, Roll:Font, s9 bold cFFFFFF, %RhFontName%
        Gui, Roll:Add, Text, x%x0% y%curY% w%w0% h22 Center +0x200 HwndhNeedCall vRhCallAlert,
        RhRegColor(hNeedCall, RhB_CardFill, RhB_Text)
        curY += 28
    }
    if (curY > 88)
        curY += 8

    ; Client block
    Gui, Roll:Font, s8 bold c%RhC_Muted%, %RhFontName%
    Gui, Roll:Add, Text, x%x0% y%curY% w%w0% h16 +0x200, КЛІЄНТ
    curY += 20

    Gui, Roll:Font, s8 norm c%RhC_Muted%, %RhFontName%
    Gui, Roll:Add, Text, x%x0% y%curY% w156 h16 +0x200, Інфо клієнта / Кухня
    Gui, Roll:Add, Text, x188 y%curY% w156 h16 +0x200, Карта
    curY += 18
    Gui, Roll:Font, s9 norm c%RhC_Text%, %RhFontName%
    Gui, Roll:Add, Edit, x%x0% y%curY% w156 h24 r1 vClientInfo -E0x200, %infoText%
    Gui, Roll:Add, Edit, x188 y%curY% w156 h24 r1 vClientCard -E0x200, %cardText%
    curY += 34

    ; Address block
    Gui, Roll:Font, s8 bold c%RhC_Muted%, %RhFontName%
    Gui, Roll:Add, Text, x%x0% y%curY% w%w0% h16 +0x200, АДРЕСА
    curY += 20
    Gui, Roll:Font, s9 norm c%RhC_Text%, %RhFontName%
    Gui, Roll:Add, Edit, x%x0% y%curY% w%w0% h24 r1 vAddressNote -E0x200, %addrNote%
    curY += 28

    ; --- Плашка перекритої вулиці ---
    if (blockedHit) {
        Gui, Roll:Font, s9 bold cD32F2F, %RhFontName%
        Gui, Roll:Add, Text, x%x0% y%curY% w%w0% h34 +0x0, % "ПЕРЕКРИТО - уточни ділянку у гостя:`n" . blockedInfo
        curY += 40
    }


    ; Order block
    Gui, Roll:Font, s8 bold c%RhC_Muted%, %RhFontName%
    Gui, Roll:Add, Text, x%x0% y%curY% w180 h16 +0x200, ЗАМОВЛЕННЯ
    Gui, Roll:Font, s8 bold c%RhC_Text%, %RhFontName%
    Gui, Roll:Add, Text, x232 y%curY% w112 h16 Right +0x200, %orderSum% грн
    curY += 20

    Gui, Roll:Font, s8 norm c%RhC_Muted%, %RhFontName%
    Gui, Roll:Add, Text, x%x0% y%curY% w250 h16 +0x200, Коментар
    _btnTxt := RcRawShown ? "Сховати" : "Вихідний"
    Gui, Roll:Font, s8 bold c%RhC_Text%, %RhFontName%
    Gui, Roll:Add, Text, x276 y%curY% w68 h20 Center +0x200 gRcToggleRawText HwndhRcRawBtn, %_btnTxt%
    RhRegColor(hRcRawBtn, RhB_CardFill, RhB_Text)
    curY += 22

    Gui, Roll:Font, s9 norm c%RhC_Text%, %RhFontName%
    Gui, Roll:Add, Edit, x%x0% y%curY% w%w0% r2 vOrderComment -E0x200, %cleanComment%
    _rawEditY := curY + 44
    curY += 44

    ; Raw comment hidden initially
    Gui, Roll:Font, s8 norm c%RhC_Muted%, %RhFontName%
    Gui, Roll:Add, Text, x%x0% y%_rawEditY% w%w0% h16 +0x200 vRawTxtLbl Hidden, Вихідний текст
    Gui, Roll:Add, Edit, x%x0% y%_rawEditY%+18 w%w0% r4 ReadOnly -E0x200 vRawTxtBox Hidden, %rawComment%

    ControlsToMove := []

    if (RC_GIFTS_ENABLED || RcFirstOrderGunkanEnabled) {
        ; Extras block
        Gui, Roll:Font, s8 bold c%RhC_Muted%, %RhFontName%
        _extrasTitle := RC_GIFTS_ENABLED ? "ДОПИ" : "АКЦІЯ"
        Gui, Roll:Add, Text, x%x0% y%curY% w%w0% h16 +0x200 vLblGifts HwndhC1, %_extrasTitle%
        ControlsToMove.Push(hC1)
        curY += 20

        Gui, Roll:Font, s8 bold c%RhC_Text%, %RhFontName%
        if (RC_GIFTS_ENABLED) {
            Gui, Roll:Add, Text, x16  y%curY% w76 h24 Center +0x200 HwndhGiftG gToggleGiftG, Гункан
            Gui, Roll:Add, Text, x100 y%curY% w76 h24 Center +0x200 HwndhGiftP gToggleGiftP, Пепсі
            Gui, Roll:Add, Text, x184 y%curY% w76 h24 Center +0x200 HwndhGiftB gToggleGiftB, Бургер
            Gui, Roll:Add, Text, x268 y%curY% w76 h24 Center +0x200 HwndhGiftS gToggleGiftS, Сендвіч
            ControlsToMove.Push(hGiftG), ControlsToMove.Push(hGiftP), ControlsToMove.Push(hGiftB), ControlsToMove.Push(hGiftS)
        } else {
            Gui, Roll:Add, Text, x16 y%curY% w328 h24 Center +0x200 HwndhGiftG gToggleGiftG, Гункан · перше замовлення з додатку
            ControlsToMove.Push(hGiftG)
        }
        RhRegColor(hGiftG, (autoGunkan   ? RhB_GiftGunkan   : RhB_Chip), RhB_Text)
        if (RC_GIFTS_ENABLED) {
            RhRegColor(hGiftP, (autoPepsi    ? RhB_GiftPepsi    : RhB_Chip), RhB_Text)
            RhRegColor(hGiftB, (autoBurger   ? RhB_GiftBurger   : RhB_Chip), RhB_Text)
            RhRegColor(hGiftS, (autoSandwich ? RhB_GiftSandwich : RhB_Chip), RhB_Text)
        }
        curY += 34
    }

    Gui, Roll:Font, s8 norm c%RhC_Muted%, %RhFontName%
    Gui, Roll:Add, Text, x%x0% y%curY% w%w0% h16 +0x200 vLblPayment HwndhC2, Оплата
    ControlsToMove.Push(hC2)
    curY += 18
    Gui, Roll:Font, s9 bold c%RhC_Text%, %RhFontName%
    if (isPaidOrder) {
        _payText := "✓ " . paymentMethod . (paymentNum != "" ? " №" . paymentNum : "")
    } else if (autoCash) {
        if (clientChange == "0")
            _payText := "Готівка — без решти"
        else if (clientChange != "")
            _payText := "Готівка — решта з " . clientChange
        else
            _payText := "Готівка — решта з " . calcChange
    } else {
        _payText := (paymentMethod != "" ? paymentMethod : "Оплата не змінюється")
    }
    Gui, Roll:Add, Text, x%x0% y%curY% w%w0% h28 Center +0x200 HwndhPayCash gToggleAutoCash, %_payText%
    ControlsToMove.Push(hPayCash)
    RhRegColor(hPayCash, (autoCash ? RhB_TintGreen : RhB_Chip), RhB_Text)
    curY += 40

    ; Time block
    Gui, Roll:Font, s8 bold c%RhC_Muted%, %RhFontName%
    Gui, Roll:Add, Text, x%x0% y%curY% w130 h16 +0x200 vLblTime HwndhC3, ЧАС ГОТОВНОСТІ
    ControlsToMove.Push(hC3)
    Gui, Roll:Font, s8 bold cRed, %RhFontName%
    Gui, Roll:Add, Text, x150 y%curY% w194 h16 +0x200 Right vTimeWarnInline HwndhTimeWarnInline, %timeWarnInlineText%
    ControlsToMove.Push(hTimeWarnInline)
    curY += 20
    timeParts := StrSplit(extractedTime, ":")
    timeH := timeParts[1]
    timeM := timeParts[2]
    Gui, Roll:Font, s10 norm c%RhC_Text%, %RhFontName%
    Gui, Roll:Add, Edit, x16 y%curY% w36 h24 vReadyTimeH Center Number Limit2 -E0x200 HwndhC4, %timeH%
    ControlsToMove.Push(hC4)
    Gui, Roll:Font, s10 bold c%RhC_Muted%, %RhFontName%
    Gui, Roll:Add, Text, x56 y%curY% w10 h24 Center +0x200 +BackgroundTrans HwndhC5, :
    ControlsToMove.Push(hC5)
    Gui, Roll:Font, s10 norm c%RhC_Text%, %RhFontName%
    Gui, Roll:Add, Edit, x68 y%curY% w36 h24 vReadyTimeM Center Number Limit2 -E0x200 HwndhC6, %timeM%
    ControlsToMove.Push(hC6)
    _pickupMin := RcKitchenMinutes("pickup", 40)
    _deliveryMin := RcKitchenMinutes(RcDeliveryKindFromZone(RcLastZone), 90)
    Gui, Roll:Font, s8 bold c%RhC_Text%, %RhFontName%
    Gui, Roll:Add, Text, x116 y%curY% w108 h24 Center +0x200 HwndhCalcPickup vRhCalcPickupBtn gCalcPickup, % "СВ +" . _pickupMin
    Gui, Roll:Add, Text, x236 y%curY% w108 h24 Center +0x200 HwndhCalcDelivery vRhCalcDeliveryBtn gCalcDelivery, % "ДОСТ +" . _deliveryMin
    ControlsToMove.Push(hCalcPickup), ControlsToMove.Push(hCalcDelivery)
    RhRegColor(hCalcPickup, RhB_TintGreen, RhB_Text)
    RhRegColor(hCalcDelivery, RhB_TintAmber, RhB_Text)
    curY += 40

    ; SIV block
    Gui, Roll:Font, s8 bold c%RhC_Muted%, %RhFontName%
    Gui, Roll:Add, Text, x%x0% y%curY% w%w0% h16 +0x200 vLblSIV HwndhC7, СІВ
    ControlsToMove.Push(hC7)
    curY += 20
    Gui, Roll:Font, s8 norm c%RhC_Muted%, %RhFontName%
    Gui, Roll:Add, Text, x16 y%curY% w36 h16 +0x200 HwndhC8, Роли
    Gui, Roll:Add, Text, x68 y%curY% w36 h16 +0x200 HwndhC9, Зв
    Gui, Roll:Add, Text, x120 y%curY% w36 h16 +0x200 HwndhC10, Уч
    Gui, Roll:Add, Text, x172 y%curY% w36 h16 +0x200 HwndhC14, Пр
    ControlsToMove.Push(hC8), ControlsToMove.Push(hC9), ControlsToMove.Push(hC10), ControlsToMove.Push(hC14)
    curY += 18
    Gui, Roll:Font, s10 norm c%RhC_Text%, %RhFontName%
    Gui, Roll:Add, Edit, x16 y%curY% w40 h24 Center vVisRolls gRhSivInlineUpdate Number -E0x200 HwndhC11, %VisRolls%
    Gui, Roll:Add, Edit, x68 y%curY% w40 h24 Center vVisNorm gRhSivInlineUpdate Number -E0x200 HwndhC12, %parsedSticksNorm%
    Gui, Roll:Add, Edit, x120 y%curY% w40 h24 Center vVisEdu gRhSivInlineUpdate Number -E0x200 HwndhC13, %parsedSticksEdu%
    Gui, Roll:Add, Edit, x172 y%curY% w40 h24 Center vVisUtensils gRhSivInlineUpdate Number -E0x200 HwndhC15, %parsedUtensils%
    ControlsToMove.Push(hC11), ControlsToMove.Push(hC12), ControlsToMove.Push(hC13), ControlsToMove.Push(hC15)
    curY += 28
    Gui, Roll:Font, s8 bold c%RhC_Text%, %RhFontName%
    Gui, Roll:Add, Text, x16 y%curY% w328 h20 +0x200 vRhSivPreview HwndhRhSivPreview, Соус 0 · Імбир 0 · Васабі 0
    ControlsToMove.Push(hRhSivPreview)
    curY += 32

    GuiBaseHeight := curY
    Gui, Roll:Show, x350 y20 w360 h%GuiBaseHeight%, Rollclub PRO 33.0
    Gui, Roll:+LastFound
    RollHwnd := WinExist()
    RcKitchenPresent(RcCurrentKitchen)
    GoSub, RhRepaintRollPult
    GoSub, RhSivInlineUpdate

    if (RcRawShown) {
        RcRawShown := 0
        GoSub, RcToggleRawText
    }

    if (!hasPickup)
        SetTimer, RcCheckZone, -450
    ; Звірка точки відбувається при натисканні Внести (GoSub RcVerifyPoint на початку ApplyRollclub)
return

RcRecheckZoneOrPoint:
    GoSub, RcCheckZone
return
; ========================================================
; TOGGLE ГІФТИ ТА КЕШ
; ========================================================
ToggleGiftG:
    autoGunkan := !autoGunkan
    autoPepsi := 0, autoBurger := 0, autoSandwich := 0
    GoSub, RefreshGifts
return
ToggleGiftP:
    autoPepsi := !autoPepsi
    autoGunkan := 0, autoBurger := 0, autoSandwich := 0
    GoSub, RefreshGifts
return
ToggleGiftB:
    autoBurger := !autoBurger
    autoGunkan := 0, autoPepsi := 0, autoSandwich := 0
    GoSub, RefreshGifts
return
ToggleGiftS:
    autoSandwich := !autoSandwich
    autoGunkan := 0, autoPepsi := 0, autoBurger := 0
    GoSub, RefreshGifts
return
RefreshGifts:
    if (!RC_GIFTS_ENABLED && !RcFirstOrderGunkanEnabled)
        return
    RhRegColor(hGiftG, (autoGunkan   ? RhB_GiftGunkan   : RhB_Chip), RhB_Text)
    DllCall("InvalidateRect", "Ptr", hGiftG, "Ptr", 0, "Int", 1)
    if (RC_GIFTS_ENABLED) {
        RhRegColor(hGiftP, (autoPepsi    ? RhB_GiftPepsi    : RhB_Chip), RhB_Text)
        RhRegColor(hGiftB, (autoBurger   ? RhB_GiftBurger   : RhB_Chip), RhB_Text)
        RhRegColor(hGiftS, (autoSandwich ? RhB_GiftSandwich : RhB_Chip), RhB_Text)
        DllCall("InvalidateRect", "Ptr", hGiftP, "Ptr", 0, "Int", 1)
        DllCall("InvalidateRect", "Ptr", hGiftB, "Ptr", 0, "Int", 1)
        DllCall("InvalidateRect", "Ptr", hGiftS, "Ptr", 0, "Int", 1)
    }
return

ToggleAutoCash:
    autoCash := !autoCash
    if (autoCash) {
        if (clientChange == "0")
            _payText := "Готівка — без решти"
        else if (clientChange != "")
            _payText := "Готівка — решта з " . clientChange
        else
            _payText := "Готівка — решта з " . calcChange
    } else if (isPaidOrder) {
        _payText := "✓ " . paymentMethod . (paymentNum != "" ? " №" . paymentNum : "")
    } else {
        _payText := (paymentMethod != "" ? paymentMethod : "Оплата не змінюється")
    }
    try GuiControl, Roll:, %hPayCash%, %_payText%
    RhRegColor(hPayCash, (autoCash ? RhB_TintGreen : RhB_Chip), RhB_Text)
    DllCall("InvalidateRect", "Ptr", hPayCash, "Ptr", 0, "Int", 1)
return

RcToggleRawText:
    RcRawShown := !RcRawShown
    offset := 86
    if (RcRawShown) {
        GuiControl, Roll:Show, RawTxtLbl
        GuiControl, Roll:Show, RawTxtBox
        GuiControl, Roll:, hRcRawBtn, Сховати
        for index, ctrl in ControlsToMove {
            GuiControlGet, pos, Roll:Pos, %ctrl%
            newY := posY + offset
            GuiControl, Roll:Move, %ctrl%, y%newY%
        }
        newH := GuiBaseHeight + offset
        WinMove, ahk_id %RollHwnd%, , , , , %newH%
    } else {
        GuiControl, Roll:Hide, RawTxtLbl
        GuiControl, Roll:Hide, RawTxtBox
        GuiControl, Roll:, hRcRawBtn, Вихідний
        for index, ctrl in ControlsToMove {
            GuiControlGet, pos, Roll:Pos, %ctrl%
            newY := posY - offset
            GuiControl, Roll:Move, %ctrl%, y%newY%
        }
        newH := GuiBaseHeight
        WinMove, ahk_id %RollHwnd%, , , , , %newH%
    }
return

RhSivInlineUpdate:
    Gui, Roll:Submit, NoHide
    _r := (VisRolls != "" ? VisRolls + 0 : 0)
    _u := (VisUtensils != "" ? VisUtensils + 0 : 0)
    _soyC := Ceil(_r / 2.0)
    _soyM := (_r < 2) ? _r : 2
    _soy  := (_soyC > _soyM) ? _soyC : _soyM
    _gw   := Ceil(_r / 4.0)
    if (_r == 0) {
        _soy := 0
        _gw  := 0
    }
    _sivText := "Соєвий " . _soy . " · Імбир " . _gw . " · Васабі " . _gw
    if (_u > 0)
        _sivText .= " · Прибори " . _u
    GuiControl, Roll:, RhSivPreview, %_sivText%
return

RhAutoToggle:
    ; ГОЛОВНИЙ РУБИЛЬНИК: якщо авто-КЦ вимкнено — F4 нічого не робить (швидкий ручний пульт).
    if (rhPunchBusy || _inDutyTake)
    {
        SetTimer, KcMonitor, Off
        autoMode := 0
        return
    }
    if (!AUTO_KC_ENABLED) {
        SetTimer, KcMonitor, Off
        autoMode := 0
        return
    }
    autoMode := !autoMode
    FormatTime, _atT,, yyyy-MM-dd HH:mm:ss
    FileAppend, % "==== F4/TOGGLE " . _atT . " -> autoMode=" . autoMode . " (kcBusy=" . kcBusy . " kcPaused=" . kcPaused . ")`n", %A_ScriptDir%\parse_debug.log
    if (autoMode)
        GuiControl, Roll:, RhAutoLbl, AUTO: ON
    else
        GuiControl, Roll:, RhAutoLbl, AUTO: OFF
    if (autoMode)
    {
        kcLastNo := ""
        SetTimer, KcMonitor, 1800
        ToolTip, Full-auto ON
    }
    else
    {
        SetTimer, KcMonitor, Off
        ToolTip, Full-auto OFF
    }
    SetTimer, RemoveFinishTip, -2000
return

KcStopDuty:
    RcDutyBgGeneration++
    Gui, DutyBanner:Destroy
    Gui, DutyWarnBanner:Destroy
    GoSub, RcDutyBadgeHide
    ; будь-яка РУЧНА дія оператора (тільда/F1/F2/F3/Enter/Ctrl+Enter) → вимкнути дежурство + вікно "оператор працює".
    ; _inDutyTake=1 → викликано самим дежурством під час взяття, НЕ гасимо і вікно НЕ ставимо.
    if (!_inDutyTake) {
        _punchUntil := A_TickCount + 12000     ; 12с оператор працює руками → дежурство/пошук не лізуть
        RcDutySkippedOrders := {}
        RcDutyBgWarn := ""
    }
    if (dutyOn && !_inDutyTake)
    {
        dutyOn := 0
        kcStop := 1
        SetTimer, KcDutyTick, Off
        ToolTip, Дежурство ВИМКНЕНО (ручний режим)
        SetTimer, RemoveToolTip, -1500
    }
return

KcDutyToggle:
    RcDutyBgGeneration++
    OpCoord_Event("DutyScanning", "toggle", "KcDutyToggle", "was_dutyOn=" . dutyOn . ";punchBusy=" . rhPunchBusy . ";inDutyTake=" . _inDutyTake)
    if WinExist("DutyWarnBannerWin")
    {
        GoSub, DutyWarnStop
        return
    }
    if WinExist("DutyContinueBannerWin")
    {
        GoSub, DutyContinueSearch
        return
    }
    ; Ctrl+F4 з доповнення «Дежурство заказов»: бере перше вільне замовлення і зупиняється.
    FileAppend, % "[" . A_Now . "] F4-TOGGLE (was dutyOn=" . dutyOn . ")`n", %A_ScriptDir%\parse_debug.log
    if (rhPunchBusy || _inDutyTake)
    {
        dutyOn := 0
        kcStop := 1
        SetTimer, KcDutyTick, Off
        SetTimer, KcMonitor, Off
        FileAppend, % "[" . A_Now . "] F4 BLOCKED — punchBusy=" . rhPunchBusy . " inTake=" . _inDutyTake . "`n", %A_ScriptDir%\parse_debug.log
        ToolTip, Ctrl+F4 заблоковано: йде пробиття
        SetTimer, RemoveToolTip, -1500
        return
    }
    if (A_TickCount < _punchUntil)
    {
        FileAppend, % "[" . A_Now . "] F4 IGNORED — під час пробиття`n", %A_ScriptDir%\parse_debug.log
        return
    }
    dutyOn := !dutyOn
    if (dutyOn)
    {
        kcStop := 0
        kcTook := 0
        RcDutySkippedOrders := {}
        RcDutyBgWarn := ""
        ToolTip
        GoSub, RcDutyBadgeShow
        SetTimer, KcDutyTick, 1500
    }
    else
    {
        Gui, DutyBanner:Destroy
        Gui, DutyWarnBanner:Destroy
        GoSub, RcDutyBadgeHide
        RcDutySkippedOrders := {}
        RcDutyBgWarn := ""
        kcStop := 1                 ; перервати захід, що вже виконується
        SetTimer, KcDutyTick, Off
        ToolTip, Дежурство ВИМКНЕНО
        SetTimer, RemoveToolTip, -2000
    }
return

KcDutyTick:
    FileAppend, % "[" . A_Now . "] DUTY-TICK dutyOn=" . dutyOn . " kcBusy=" . kcBusy . "`n", %A_ScriptDir%\parse_debug.log
    if (rhPunchBusy || _inDutyTake)
    {
        dutyOn := 0
        kcStop := 1
        SetTimer, KcDutyTick, Off
        SetTimer, KcMonitor, Off
        FileAppend, % "[" . A_Now . "] DUTY-TICK BLOCKED — punchBusy=" . rhPunchBusy . " inTake=" . _inDutyTake . "`n", %A_ScriptDir%\parse_debug.log
        return
    }
    if (!dutyOn)
    {
        SetTimer, KcDutyTick, Off
        return
    }
    if (kcBusy)
        return
    kcForce := 1
    kcPaused := 0
    kcTook := 0
    _rcDutyTickBackground := 1
    GoSub, KcMonitor
    _rcDutyTickBackground := 0
    if (kcTook)
    {
        dutyOn := 0
        SetTimer, KcDutyTick, Off
    }
return

LoudAlarm:
    ; Резервна звукова індикація
    RcPlaySound("ok")
return

KcTakeOnce:
    ; один примусовий захід напівавтомата (минаючи авто-таймер і паузу)
    if (rhPunchBusy || _inDutyTake)
        return
    if (A_TickCount < _punchUntil)
        return
    if (kcBusy)
        return
    kcForce := 1
    kcPaused := 0
    GoSub, KcMonitor
return

RcFindOperatorConflictDialog() {
    WinGet, dialogList, List, ahk_class #32770
    Loop, %dialogList%
    {
        dialogHwnd := dialogList%A_Index%
        WinGetTitle, dialogTitle, ahk_id %dialogHwnd%
        WinGetText, dialogText, ahk_id %dialogHwnd%
        WinGet, dialogProcess, ProcessName, ahk_id %dialogHwnd%
        dialogHaystack := dialogTitle . "`n" . dialogText
        if RegExMatch(dialogHaystack, "is)(доставка|замовлення|заказ).{0,240}(обрабатыва|обробля|оператор)")
            return dialogHwnd
        if (dialogProcess = "BackOffice.exe" && RegExMatch(dialogTitle, "i)^(Подтверждение|Підтвердження)$"))
            return dialogHwnd
    }
    return 0
}

KcMonitor:
    FileAppend, % "[" . A_Now . "] KcMON enter dutyOn=" . dutyOn . " kcForce=" . kcForce . " autoMode=" . autoMode . " AUTO=" . AUTO_KC_ENABLED . " kcBusy=" . kcBusy . " inTake=" . _inDutyTake . "`n", %A_ScriptDir%\parse_debug.log
    if (rhPunchBusy || _inDutyTake)
    {
        dutyOn := 0
        kcForce := 0
        kcStop := 1
        SetTimer, KcDutyTick, Off
        SetTimer, KcMonitor, Off
        FileAppend, % "[" . A_Now . "] KcMON BLOCKED — punchBusy=" . rhPunchBusy . " inTake=" . _inDutyTake . "`n", %A_ScriptDir%\parse_debug.log
        return
    }
    if (!kcForce && (!AUTO_KC_ENABLED || !autoMode))
    {
        SetTimer, KcMonitor, Off
        autoMode := 0
        return
    }
    if (kcBusy)
        return
    if (kcPaused && !kcForce)
        return
    if (A_TickCount < _punchUntil)          ; недавня ручна дія оператора → дежурство пропускає круг
    {
        kcForce := 0
        return
    }
    kcForce := 0
    kcBusy := 1
    kcStop := 0                     ; свіжий захід — скинути прапор стопу
    ; Ctrl+F4 always uses UIA. Window state must never select WinActivate/Send.
    _bgRequested := (dutyOn || _rcDutyTickBackground)
    _bgHwnd := RcDutyBgHwnd()
    if (_bgRequested && _bgHwnd <= 0) {
        RcDutyBgLog("route_failed", "hwnd=" . _bgHwnd)
        dutyOn := 0
        kcStop := 1
        kcBusy := 0
        SetTimer, KcDutyTick, Off
        SetTimer, KcMonitor, Off
        ToolTip, Ctrl+F4: не вдалося однозначно знайти Syrve Office. Деталі у фоновому журналі.
        SetTimer, RemoveToolTip, -8000
        return
    }
    if (_bgRequested) {
        WinGet, _bgState, MinMax, ahk_id %_bgHwnd%
        RcDutyBgLog("route", "background_only hwnd=" . _bgHwnd . " state=" . _bgState)
        RcDutyBgWasMinimized := (_bgState = -1)
        {
            RcDutyBgRunGeneration := RcDutyBgGeneration
            _bgBookedNo := 0
            try {
                _bgResult := RcDutyBgCycle(_bgHwnd, _bgBookedNo)
                if (_bgResult = 1) {
                    dutyOn := 0
                    kcPaused := 1
                    kcTook := 1
                    SetTimer, KcDutyTick, Off
                    SetTimer, KcMonitor, Off
                    SetTimer, RcDutyBadgeHide, -10
                    lastBookedNo := _bgBookedNo
                    RcPlaySound("ok")
                    _rcDutyBgBanner := 1
                    GoSub, ShowDutyContinueBanner
                    _rcDutyBgBanner := 0
                } else if (_bgResult = 2) {
                    dutyOn := 0
                    kcPaused := 1
                    kcTook := 0
                    SetTimer, KcDutyTick, Off
                    SetTimer, KcMonitor, Off
                    SetTimer, RcDutyBadgeHide, -10
                    RcPlaySound("future")
                    SetTimer, ShowDutyWarnBanner, -10
                } else {
                    ; Fixed corner badge stays visible without chasing the mouse cursor.
                }
            } catch _bgError {
                ; A stop/start or manual action invalidates this old HTTP read.
                ; Do not turn off a newer operator request when it returns.
                if (RcDutyBgRunGeneration = RcDutyBgGeneration) {
                    dutyOn := 0
                    kcStop := 1
                    SetTimer, KcDutyTick, Off
                    SetTimer, KcMonitor, Off
                    SetTimer, RcDutyBadgeHide, -10
                }
                RcDutyBgLog("stopped", _bgError.Message)
                if (_bgError.Message != "STOP") {
                    ToolTip, % "Ctrl+F4: " . _bgError.Message
                    SetTimer, RemoveToolTip, -8000
                }
            }
            kcBusy := 0
            return
        }
    }
    ; === ПРАВИЛЬНИЙ ПОРЯДОК: вікно → стерти старий № → оновити КЦ (Ctrl+Tab×2) → аж тоді питати сервер ===
    SetTitleMatchMode, 2
    if !WinExist("Syrve Office")
    {
        ToolTip, Ctrl+F4: вікно РК (Syrve Office) не знайдено — відкрий Доставки
        SetTimer, RemoveToolTip, -6000
        kcBusy := 0
        return
    }
    WinActivate, Syrve Office
    WinWaitActive, Syrve Office,, 2
    SetTitleMatchMode, 1
    Sleep, 200
    Send, {Esc}                    ; закрити випадкові випадашки/фокус у карточці
    Sleep, 120
    ; 1) оновити КЦ без кулдауна: на сусідню вкладку і назад.
    ; ВАЖЛИВО: до цього моменту НЕ клікаємо PoiskX/PoiskY — на карточці це поле "Оператор".
    Send, ^{Tab}
    Sleep, 220
    Send, ^{Tab}
    Sleep, 330
    if (kcStop)
    {
        kcBusy := 0
        ToolTip, Стоп (Ctrl+F4)
        SetTimer, RemoveToolTip, -1500
        return
    }
    ; 2) список свіжий — тепер питаємо сервер (+ серверний таймінг у bridge.log)
    ToolTip, Ctrl+F4: питаю сервер про годний заказ...
    listResp := RhGet("/api/iiko/kc-list", 12000)
    if InStr(listResp, "ACTIVE_ORDER_CARD")
    {
        ToolTip, Ctrl+F4: активна карточка — переходжу на Доставки...
        Send, {Esc}
        Sleep, 180
        Send, ^{Tab}
        Sleep, 700
        listResp := RhGet("/api/iiko/kc-list", 12000)
    }
    if InStr(listResp, "ACTIVE_ORDER_CARD")
    {
        kcBusy := 0
        ToolTip, Ctrl+F4: досі карточка заказа — відкрий вкладку Доставки
        SetTimer, RemoveToolTip, -6000
        return
    }
    Sleep, 30                       ; дати шанс F4-стопу під час блокуючого запиту
    if (kcStop)
    {
        kcBusy := 0
        ToolTip, Стоп (Ctrl+F4) — заказ не чіпаю
        SetTimer, RemoveToolTip, -1500
        return
    }
    takeNo := ""
    RegExMatch(listResp, "take_no\D+(\d+)", tM)
    takeNo := tM1
    FileAppend, % "[" . A_Now . "] KC takeNo=" . takeNo . " paused=" . kcPaused . " poiskX=" . poiskX . " rowX=" . rowX . " resp=" . SubStr(listResp,1,160) . "`n", %A_ScriptDir%\ahk_debug.log
    if (takeNo == "" || takeNo == "0")
    {
        _reason := ""
        RegExMatch(listResp, "reason""\s*:\s*""([^""]*)", _rM)
        _reason := _rM1
        FileAppend, % "[" . A_Now . "] KC NO_ORDER: " . _reason . " resp=" . SubStr(listResp,1,160) . "`n", %A_ScriptDir%\ahk_debug.log
        ToolTip, % "Ctrl+F4: нема вільних для взяття`n" . _reason
        SetTimer, RemoveToolTip, -8000
        kcBusy := 0
        return
    }
    ToolTip, Ctrl+F4: беру заказ №%takeNo%...
    ; 1) Визначаємо координати поля фільтра (Поиск) та першого рядка
    filterX := 0
    filterY := 0
    firstRowX := 0
    firstRowY := 0
    RegExMatch(listResp, """filter_x""\s*:\s*(\d+)", _fxM)
    filterX := _fxM1 + 0
    RegExMatch(listResp, """filter_y""\s*:\s*(\d+)", _fyM)
    filterY := _fyM1 + 0
    RegExMatch(listResp, """first_row_x""\s*:\s*(\d+)", _rxM)
    firstRowX := _rxM1 + 0
    RegExMatch(listResp, """first_row_y""\s*:\s*(\d+)", _ryM)
    firstRowY := _ryM1 + 0
    FileAppend, % "[" . A_Now . "] KC TAKING: №" . takeNo . " filter=(" . filterX . "," . filterY . ") firstRow=(" . firstRowX . "," . firstRowY . ") poisk=(" . poiskX . "," . poiskY . ") row=(" . rowX . "," . rowY . ")`n", %A_ScriptDir%\ahk_debug.log

    ; 2) Клік у поле автофільтра (Поиск) та введення номера замовлення
    targetPoiskX := (poiskX != 0) ? poiskX : filterX
    targetPoiskY := (poiskX != 0) ? poiskY : filterY
    if (targetPoiskX > 0 && targetPoiskY > 0)
    {
        _oldCoord := A_CoordModeMouse
        CoordMode, Mouse, Screen
        Click, %targetPoiskX%, %targetPoiskY%
        CoordMode, Mouse, %_oldCoord%
        Sleep, 150
        ; Безпечне очищення рядка вводу без Ctrl+A (щоб не виділяти всю таблицю, якщо клік потрапив у сітку)
        Send, {Home}+{End}{Delete}
        Sleep, 50
        Send, {BackSpace 10}
        Sleep, 50
        SendInput, %takeNo%
        Sleep, 800
    }

    ; 3) ПЕРЕВІРКА перед пробиттям: список має звузитись РІВНО до нашого №
    ; якщо ні (ми не на Доставках / фільтр не спрацював) — НЕ пробиваємо, пропускаємо цей круг.
    _chkDeadline := A_TickCount + 2500
    _chk := ""
    _cnt := ""
    while (A_TickCount < _chkDeadline)
    {
        _chk := RhGet("/api/iiko/kc-list", 3000)
        RegExMatch(_chk, "count""\s*:\s*(\d+)", _cM)
        _cnt := _cM1
        if (_cnt == "1" && InStr(_chk, takeNo))
            break
        Sleep, 250
    }
    if (_cnt != "1" || !InStr(_chk, takeNo))
    {
        FileAppend, % "[" . A_Now . "] KC NOT_NARROWED: expected №" . takeNo . " got cnt=" . _cnt . " chk=" . SubStr(_chk,1,160) . "`n", %A_ScriptDir%\ahk_debug.log
        ToolTip, % "Ctrl+F4: список не звузився до №" . takeNo . " — перевір 'Ctrl+F4: Пошук' в налаштуваннях"
        SetTimer, RemoveToolTip, -5000
        if (targetPoiskX > 0 && targetPoiskY > 0)
        {
            _oldCoord := A_CoordModeMouse
            CoordMode, Mouse, Screen
            Click, %targetPoiskX%, %targetPoiskY%
            CoordMode, Mouse, %_oldCoord%
            Sleep, 80
            Send, {Home}+{End}{Delete}
            Sleep, 40
            Send, {BackSpace 10}
        }
        kcBusy := 0
        Sleep, 2000
        return
    }

    ; Якщо після звуження отримано актуальні координати першого рядка — оновлюємо
    RegExMatch(_chk, """first_row_x""\s*:\s*(\d+)", _rxM2)
    if (_rxM21 + 0 > 0)
        firstRowX := _rxM21 + 0
    RegExMatch(_chk, """first_row_y""\s*:\s*(\d+)", _ryM2)
    if (_ryM21 + 0 > 0)
        firstRowY := _ryM21 + 0

    ToolTip                     ; прибрати підказку — вона перекривала рядок, клік потрапляв у неї
    Sleep, 60
    if (kcStop)
    {
        kcBusy := 0
        ToolTip, Стоп (Ctrl+F4) — заказ не відкриваю
        SetTimer, RemoveToolTip, -1500
        return
    }

    ; 4) Подвійний клік по першому рядку (відкриття картки замовлення)
    FileAppend, % "[" . A_Now . "] KC OPENING: №" . takeNo . " poisk=(" . poiskX . "," . poiskY . ") row=(" . rowX . "," . rowY . ") uiaRow=(" . firstRowX . "," . firstRowY . ")`n", %A_ScriptDir%\ahk_debug.log
    targetRowX := (rowX != 0) ? rowX : firstRowX
    targetRowY := (rowX != 0) ? rowY : firstRowY
    if (targetRowX > 0 && targetRowY > 0)
    {
        _oldCoord := A_CoordModeMouse
        CoordMode, Mouse, Screen
        Click, %targetRowX%, %targetRowY%
        Sleep, 120
        Click, %targetRowX%, %targetRowY%
        CoordMode, Mouse, %_oldCoord%
        Sleep, 500
    }

    ; --- КРИТИЧНИЙ ЗАХИСТ: перевірка, чи РЕАЛЬНО відкрилася картка замовлення ---
    ; Чекаємо до 3 секунд появи активної картки замовлення.
    ; Якщо замовлення НЕ відкрилося — КАТЕГОРИЧНО ЗАБОРОНЕНО натискати тільду або вносити палички!
    _cardOpened := 0
    _cardDeadline := A_TickCount + 3500
    while (A_TickCount < _cardDeadline)
    {
        _chkCard := RhGet("/api/iiko/kc-list", 1200)
        if InStr(_chkCard, "ACTIVE_ORDER_CARD")
        {
            _cardOpened := 1
            break
        }
        ; Якщо перший клік за rowX не спрацював, але маємо firstRowX від UIA — робимо спробу за UIA
        if (A_TickCount > _cardDeadline - 1300 && !_cardOpened && firstRowX > 0 && firstRowY > 0 && (targetRowX != firstRowX || targetRowY != firstRowY))
        {
            _oldCoord := A_CoordModeMouse
            CoordMode, Mouse, Screen
            Click, %firstRowX%, %firstRowY%
            Sleep, 120
            Click, %firstRowX%, %firstRowY%
            CoordMode, Mouse, %_oldCoord%
            Sleep, 500
        }
        Sleep, 150
    }
    if (!_cardOpened)
    {
        FileAppend, % "[" . A_Now . "] KC OPEN_FAILED: order card №" . takeNo . " did not open, aborting punch`n", %A_ScriptDir%\ahk_debug.log
        ToolTip, % "Ctrl+F4: замовлення №" . takeNo . " НЕ відкрилося! Перевір 'Ctrl+F4: Рядок' в налаштуваннях"
        SetTimer, RemoveToolTip, -5000
        if (targetPoiskX > 0 && targetPoiskY > 0)
        {
            _oldCoord := A_CoordModeMouse
            CoordMode, Mouse, Screen
            Click, %targetPoiskX%, %targetPoiskY%
            CoordMode, Mouse, %_oldCoord%
            Sleep, 80
            Send, {Home}+{End}{Delete}
            Sleep, 40
            Send, {BackSpace 10}
        }
        kcBusy := 0
        Sleep, 2000
        return
    }

    ; --- ЗАХИСТ: діалог "Подтверждение: Доставка обрабатывается оператором ... продолжить?" ---
    ;    З'являється НЕ миттєво після кліку — ЧЕКАЄМО його до 2с. Є → Нет (Esc) і ПРОПУСКАЄМО.
    _busyHwnd := 0
    _busyDeadline := A_TickCount + 2000
    while (A_TickCount < _busyDeadline)
    {
        _busyHwnd := RcFindOperatorConflictDialog()
        if (_busyHwnd)
            break
        Sleep, 80
    }
    if (_busyHwnd)
    {
        WinGetTitle, _busyTitle, ahk_id %_busyHwnd%
        WinGetText, _busyText, ahk_id %_busyHwnd%
        FileAppend, % "[" . A_Now . "] DUTY_OPERATOR_CONFLICT hwnd=" . _busyHwnd . " title=[" . _busyTitle . "] text=[" . RegExReplace(_busyText, "[\r\n]+", " ") . "]`n", %A_ScriptDir%\parse_debug.log
        FileAppend, % "[" . A_Now . "] KC CONFLICT: №" . takeNo . " dialog detected, skipping`n", %A_ScriptDir%\ahk_debug.log
        WinActivate, ahk_id %_busyHwnd%
        Send, {Esc}
        Sleep, 250
        Send, {Esc}
        Sleep, 150
        ToolTip, % "Заказ №" . takeNo . " вже взяв інший оператор — пропускаю"
        SetTimer, RemoveToolTip, -4000
        kcBusy := 0
        return
    }
    ; opened -> read (tilde) + punch + sound + pause
    if (kcStop)
    {
        kcBusy := 0
        ToolTip, Стоп (Ctrl+F4) — не пробиваю
        SetTimer, RemoveToolTip, -1500
        return
    }
    Sleep, 300
    ; Заказ уже открыт: с этого момента F4/КЦ-дежурство больше не имеет права
    ; искать следующий заказ, пока текущий читается и пробивается.
    dutyOn := 0
    kcPaused := 1
    SetTimer, KcDutyTick, Off
    SetTimer, KcMonitor, Off
    
    ; 1. Звуковий сигнал про замовлення
    RcPlaySound("ok")
    
    ; 2. Закриваємо картку замовлення (замовлення заброньовано за оператором)
    ToolTip, 🔄 Замовлення №%takeNo% заброньовано. Закриваю картку...
    try IikoUI_CloseForm()
    Sleep, 300
    _chkClose := RhGet("/api/iiko/kc-list", 800)
    if (InStr(_chkClose, "ACTIVE_ORDER_CARD"))
    {
        Send, {Esc}
        Sleep, 350
        _chkClose := RhGet("/api/iiko/kc-list", 800)
        if (InStr(_chkClose, "ACTIVE_ORDER_CARD"))
        {
            Send, ^{F4}
            Sleep, 350
        }
    }

    ; 3. Повертаємося до вікна Syrve Office (список замовлень/колл-центр)
    if WinExist("Syrve Office")
    {
        WinActivate, Syrve Office
        WinWaitActive, Syrve Office,, 1
    }
    Sleep, 200

    ; 4. Очищаємо поле автофільтра (Поиск), щоб бачити всі замовлення
    if (targetPoiskX > 0 && targetPoiskY > 0)
    {
        _oldCoord := A_CoordModeMouse
        CoordMode, Mouse, Screen
        Click, %targetPoiskX%, %targetPoiskY%
        CoordMode, Mouse, %_oldCoord%
        Sleep, 80
        Send, {Home}+{End}{Delete}
        Sleep, 40
        Send, {BackSpace 12}
        Sleep, 60
        Send, {Enter}
        Sleep, 150
    }

    ToolTip
    kcTook := 1
    kcPaused := 1
    kcBusy := 0

    ; 5. Показуємо плашку «Продовжити пошук»
    lastBookedNo := takeNo
    GoSub, ShowDutyContinueBanner
return

ShowDutyContinueBanner:
    GoSub, RcDutyBadgeHide
    Gui, DutyBanner:Destroy
    Gui, DutyBanner:+AlwaysOnTop -Caption +ToolWindow +Border
    Gui, DutyBanner:Color, 1E293B, FFFFFF
    Gui, DutyBanner:Font, s12 bold c10B981, Segoe UI
    Gui, DutyBanner:Add, Text, x15 y12 w410 Center, % "🟢 ЗАМОВЛЕННЯ №" . lastBookedNo . " ЗАБРОНЬОВАНО!"
    Gui, DutyBanner:Font, s9 norm cCBD5E1, Segoe UI
    Gui, DutyBanner:Add, Text, x15 y38 w410 Center, Замовлення закріплено за вами. Фільтр очищено.
    Gui, DutyBanner:Font, s11 bold, Segoe UI
    Gui, DutyBanner:Add, Button, x25 y68 w240 h36 Default gDutyContinueSearch, ▶ Продовжити пошук
    Gui, DutyBanner:Font, s10 norm, Segoe UI
    Gui, DutyBanner:Add, Button, x280 y68 w135 h36 gDutyStopSearch, ✖ Зупинити
    _bX := (A_ScreenWidth - 440) // 2
    if (_rcDutyBgBanner)
        Gui, DutyBanner:Show, x%_bX% y70 w440 h116 NA, DutyContinueBannerWin
    else
        Gui, DutyBanner:Show, x%_bX% y70 w440 h116, DutyContinueBannerWin
return

DutyContinueSearch:
    RcDutyBgGeneration++
    Gui, DutyBanner:Destroy
    dutyOn := 1
    kcStop := 0
    kcPaused := 0
    kcTook := 0
    ToolTip
    GoSub, RcDutyBadgeShow
    SetTimer, KcDutyTick, 1500
    SetTimer, KcDutyTickOnce, -200
return

KcDutyTickOnce:
    GoSub, KcDutyTick
return

DutyStopSearch:
    RcDutyBgGeneration++
    Gui, DutyBanner:Destroy
    Gui, DutyWarnBanner:Destroy
    GoSub, RcDutyBadgeHide
    RcDutySkippedOrders := {}
    RcDutyBgWarn := ""
    dutyOn := 0
    kcStop := 1
    kcPaused := 1
    SetTimer, KcDutyTick, Off
    ToolTip, Дежурство зупинено
    SetTimer, RemoveToolTip, -2000
return

RcDutyBadgeShow:
    Gui, DutyBadge:Destroy
    _dbTxt := DUTY_STANDARD_ONLY ? "⏳ Ctrl+F4 · Стандарт" : "⏳ Ctrl+F4"
    _dbW := DUTY_STANDARD_ONLY ? 148 : 92
    Gui, DutyBadge:+AlwaysOnTop -Caption +ToolWindow +Border +E0x20
    Gui, DutyBadge:Color, 1E293B, FFFFFF
    Gui, DutyBadge:Margin, 0, 0
    Gui, DutyBadge:Font, s9 bold c10B981, Segoe UI
    Gui, DutyBadge:Add, Text, x0 y0 w%_dbW% h26 Center +0x200, %_dbTxt%
    SysGet, _dbWa, MonitorWorkArea
    _dbX := _dbWaRight - _dbW - 14
    _dbY := _dbWaTop + 10
    Gui, DutyBadge:Show, x%_dbX% y%_dbY% w%_dbW% h26 NA, DutyStatusBadgeWin
return

RcDutyBadgeHide:
    Gui, DutyBadge:Destroy
return

ShowDutyWarnBanner:
    if (!IsObject(RcDutyBgWarn) || !RcDutyBgWarn.no)
        return
    GoSub, RcDutyBadgeHide
    Gui, DutyBanner:Destroy
    Gui, DutyWarnBanner:Destroy
    Gui, DutyWarnBanner:+AlwaysOnTop -Caption +ToolWindow +Border
    Gui, DutyWarnBanner:Color, 1E293B, FFFFFF
    _wTitle := (RcDutyBgWarn.status = "non_standard")
        ? ("⚠️ НЕ СТАНДАРТ — ЗАМОВЛЕННЯ №" . RcDutyBgWarn.no)
        : ("⚠️ НЕ ВИЗНАЧЕНО — ЗАМОВЛЕННЯ №" . RcDutyBgWarn.no)
    _wInfo := RcDutyBgWarn.detail
    if (_wInfo = "")
        _wInfo := (RcDutyBgWarn.kitchen != "" ? RcDutyBgWarn.kitchen . " · " : "") . RcDutyBgWarn.mode . (RcDutyBgWarn.table != "" ? " · " . RcDutyBgWarn.table : "")
    _wSub := (RcDutyBgWarn.address != "") ? RcDutyBgWarn.address : RcDutyBgWarn.reason
    if (StrLen(_wSub) > 78)
        _wSub := SubStr(_wSub, 1, 75) . "..."
    Gui, DutyWarnBanner:Font, s11 bold cF59E0B, Segoe UI
    Gui, DutyWarnBanner:Add, Text, x15 y12 w490 Center, %_wTitle%
    Gui, DutyWarnBanner:Font, s9 bold cF8FAFC, Segoe UI
    Gui, DutyWarnBanner:Add, Text, x15 y38 w490 Center, %_wInfo%
    Gui, DutyWarnBanner:Font, s8 norm cCBD5E1, Segoe UI
    Gui, DutyWarnBanner:Add, Text, x15 y58 w490 Center, %_wSub%
    Gui, DutyWarnBanner:Font, s10 bold, Segoe UI
    Gui, DutyWarnBanner:Add, Button, x18 y86 w155 h36 gDutyWarnTake, ✔ Взяти цей
    Gui, DutyWarnBanner:Add, Button, x182 y86 w175 h36 Default gDutyWarnSkip, ⏭ Пропустити
    Gui, DutyWarnBanner:Font, s9 norm, Segoe UI
    Gui, DutyWarnBanner:Add, Button, x366 y86 w136 h36 gDutyWarnStop, ✖ Зупинити
    _wX := (A_ScreenWidth - 520) // 2
    Gui, DutyWarnBanner:Show, x%_wX% y70 w520 h136 NA, DutyWarnBannerWin
return

DutyWarnTake:
    if (!IsObject(RcDutyBgWarn) || !RcDutyBgWarn.no) {
        Gui, DutyWarnBanner:Destroy
        return
    }
    if (rhPunchBusy || _inDutyTake || kcBusy) {
        ToolTip, Ctrl+F4: зачекайте завершення поточної дії
        SetTimer, RemoveToolTip, -2000
        return
    }
    _wOrderNo := RcDutyBgWarn.no + 0
    _wHwnd := RcDutyBgWarn.hwnd
    if (!_wHwnd || !DllCall("IsWindow", "Ptr", _wHwnd))
        _wHwnd := RcDutyBgHwnd()
    Gui, DutyWarnBanner:Destroy
    if (_wHwnd <= 0) {
        ToolTip, Ctrl+F4: вікно Syrve Office не знайдено
        SetTimer, RemoveToolTip, -4000
        return
    }
    WinGet, _wState, MinMax, ahk_id %_wHwnd%
    RcDutyBgWasMinimized := (_wState = -1)
    RcDutyBgGeneration++
    RcDutyBgRunGeneration := RcDutyBgGeneration
    dutyOn := 1
    kcStop := 0
    kcPaused := 0
    kcBusy := 1
    _wBookedNo := 0
    ToolTip, % "Ctrl+F4: бронюю замовлення №" . _wOrderNo . "..."
    try {
        _wRes := RcDutyBgBookConfirmed(_wHwnd, _wOrderNo, _wBookedNo)
        if (_wRes = 1) {
            RcDutyBgWarn := ""
            dutyOn := 0
            kcPaused := 1
            kcTook := 1
            SetTimer, KcDutyTick, Off
            SetTimer, KcMonitor, Off
            lastBookedNo := _wBookedNo
            RcPlaySound("ok")
            _rcDutyBgBanner := 1
            GoSub, ShowDutyContinueBanner
            _rcDutyBgBanner := 0
        }
    } catch _wError {
        RcDutyBgWarn := ""
        if (RcDutyBgRunGeneration = RcDutyBgGeneration) {
            dutyOn := 0
            kcStop := 1
            kcPaused := 1
            SetTimer, KcDutyTick, Off
            SetTimer, KcMonitor, Off
        }
        GoSub, RcDutyBadgeHide
        RcDutyBgLog("warn_take_failed", "order=" . _wOrderNo . " err=" . _wError.Message)
        if (_wError.Message != "STOP") {
            ToolTip, % "Ctrl+F4: " . _wError.Message
            SetTimer, RemoveToolTip, -8000
        }
    }
    kcBusy := 0
return

DutyWarnSkip:
    if (IsObject(RcDutyBgWarn) && RcDutyBgWarn.no + 0 > 0) {
        if (!IsObject(RcDutySkippedOrders))
            RcDutySkippedOrders := {}
        RcDutySkippedOrders[RcDutyBgWarn.no + 0] := 1
        RcDutyBgLog("warn_skipped", "order=" . (RcDutyBgWarn.no + 0))
    }
    RcDutyBgWarn := ""
    Gui, DutyWarnBanner:Destroy
    GoSub, DutyContinueSearch
return

DutyWarnStop:
    RcDutyBgGeneration++
    Gui, DutyWarnBanner:Destroy
    GoSub, RcDutyBadgeHide
    RcDutySkippedOrders := {}
    RcDutyBgWarn := ""
    dutyOn := 0
    kcStop := 1
    kcPaused := 1
    SetTimer, KcDutyTick, Off
    ToolTip, Дежурство зупинено
    SetTimer, RemoveToolTip, -2000
return

#IfWinActive DutyWarnBannerWin
Space::GoSub, DutyWarnSkip
Enter::GoSub, DutyWarnSkip
NumpadEnter::GoSub, DutyWarnSkip
Esc::GoSub, DutyWarnStop
#IfWinActive

#IfWinActive DutyContinueBannerWin
Space::GoSub, DutyContinueSearch
Enter::GoSub, DutyContinueSearch
NumpadEnter::GoSub, DutyContinueSearch
Esc::GoSub, DutyStopSearch
#IfWinActive

#IfWinActive Rollclub PRO 33.0
Enter::GoSub, ApplyRollclub
NumpadEnter::GoSub, ApplyRollclub
+Enter::Send, {Enter}
+NumpadEnter::Send, {Enter}
^Enter::GoSub, FinishOrder
^+Enter::GoSub, FinishOrder
^NumpadEnter::GoSub, FinishOrder
^+NumpadEnter::GoSub, FinishOrder
#IfWinActive

#IfWinActive ahk_exe BackOffice.exe
^Enter::GoSub, FinishOrder
^+Enter::GoSub, FinishOrder
^NumpadEnter::GoSub, FinishOrder
^+NumpadEnter::GoSub, FinishOrder
#IfWinActive

#IfWinActive СИВ (Модуль)
Enter::GoSub, SivVisApply
NumpadEnter::GoSub, SivVisApply
#IfWinActive

^!r::Reload                ; Ctrl+Alt+R — перезавантажити скрипт (підхопити свіжий код з диску)

; ========================================================
; НАЛАШТУВАННЯ
; ========================================================
RcFormatCoordBtn(title, x, y) {
    if (x > 0 && x != "ERROR" && y > 0 && y != "ERROR")
        return title . " [" . x . ", " . y . "]"
    return title . " [не задано ⚠]"
}

OpenSettings:
    RcRefreshZonesModuleState()
    Gui, Settings:Destroy
    RcSelectedUiaRow := 0
    Gui, Settings:+AlwaysOnTop +ToolWindow +OwnDialogs +HwndSettingsHwnd

    RhApplyTheme()
    Gui, Settings:Color, %RhC_BG%, %RhC_Panel%

    Gui, Settings:Font, s9 norm c%RhC_Text%, %RhFontName%
    Gui, Settings:Add, Tab3, x10 y10 w460 h595 vSettingsTab, Клавіші та Опції|Координати|PLU коди|Діагностика

    ; ── Вкладка 1: Клавіші та Опції ─────────────────────────
    Gui, Settings:Tab, 1
    Gui, Settings:Font, s10 bold c%RhC_Text%, %RhFontName%
    Gui, Settings:Add, Text, x24 y42 w430, ⌨ ГАРЯЧІ КЛАВІШІ
    Gui, Settings:Font, s9 norm c%RhC_Text%, %RhFontName%
    Gui, Settings:Add, Text, x24 y68 w200 h22 +0x200, Головне меню (сканування):
    _mainOpts := "~ (Тильда)|F1|F2|F3|F4|F5|F6|F7|F8|F9|F10|F11|F12|^Space|!z"
    Gui, Settings:Add, ComboBox, x230 y68 w220 vNewHkMain, %_mainOpts%
    GuiControl, Settings:Text, NewHkMain, % (hkMain = "vkC0" ? "~ (Тильда)" : hkMain)

    Gui, Settings:Add, Text, x24 y98 w200 h22 +0x200, Швидкий СІВ (палички/соуси):
    _sivOpts := "F1|F2|F3|F4|F5|F6|F7|F8|F9|F10|F11|F12|^F1|^!s"
    Gui, Settings:Add, ComboBox, x230 y98 w220 vNewHkSiv, %_sivOpts%
    GuiControl, Settings:Text, NewHkSiv, %hkSiv%

    Gui, Settings:Add, Text, x24 y128 w200 h22 +0x200, Фініш у Syrve (Підтвердити):
    _finOpts := "Ctrl+Enter|Ctrl+Shift+Enter|F4|F12|^+Enter|^Enter"
    Gui, Settings:Add, ComboBox, x230 y128 w220 vNewHkFinish, %_finOpts%
    GuiControl, Settings:Text, NewHkFinish, % (hkFinish = "^+Enter" || hkFinish = "+^Enter" ? "Ctrl+Shift+Enter" : (hkFinish = "^Enter" ? "Ctrl+Enter" : hkFinish))

    Gui, Settings:Font, s8 norm c%RhC_Muted%, %RhFontName%
    Gui, Settings:Add, Text, x24 y156 w430 h32, 💡 Основна клавіша пробиття замовлення — Enter у вікні пульта.`nГоловне меню: ~ (тильда), СІВ: F1, Фініш у Syrve: Ctrl+Enter.

    Gui, Settings:Font, s10 bold c%RhC_Text%, %RhFontName%
    Gui, Settings:Add, Text, x24 y196 w430, ⚙ ФУНКЦІЇ ТА СТИЛЬ
    Gui, Settings:Font, s9 norm c%RhC_Text%, %RhFontName%
    Gui, Settings:Add, Checkbox, x24 y222 w430 h24 vNewCheckPoint Checked%CHECK_POINT_ENABLED%, 📍 Авто-Звірка Точки (клік у Syrve та перевірка зони)

    Gui, Settings:Add, Text, x24 y254 w120 h22 +0x200, Тема оформлення:
    _themeIdx := (uiTheme == "dark") ? 2 : 1
    Gui, Settings:Add, DropDownList, x150 y254 w300 vNewUiTheme Choose%_themeIdx%, Light Premium|Neon Dark

    Gui, Settings:Font, s10 bold c%RhC_Text%, %RhFontName%
    Gui, Settings:Add, Text, x24 y292 w430, 🗺 ЗОНИ ДОСТАВКИ
    Gui, Settings:Font, s9 norm c%RhC_Text%, %RhFontName%
    if (Module_IsEnabled("zones"))
        Gui, Settings:Add, Button, x24 y318 w426 h30 gOpenZonesModule, 🗺 Відкрити доповнення зон доставки
    else
        Gui, Settings:Add, Button, x24 y318 w426 h30 gRcLoadKmlFile, 📁 Завантажити KML-файл зон
    Gui, Settings:Add, Button, x24 y354 w426 h30 gOpenKitchensEditor, 🏪 Редактор статусів кухонь (час, зони, стопи)
    Gui, Settings:Add, Button, x24 y390 w426 h30 gRcSyncZonesGoogleNow, Оновити карту зон з Google (My Maps)
    Gui, Settings:Font, s8 norm c%RhC_Muted%, %RhFontName%
    Gui, Settings:Add, Text, x24 y426 w426 h24 vRcZonesSyncHintText, % RcFormatZonesSyncHint()

    ; ── Вкладка 2: Резервні координати (Приціли) ────────────
    Gui, Settings:Tab, 2
    Gui, Settings:Font, s10 bold c%RhC_Text%, %RhFontName%
    Gui, Settings:Add, Text, x24 y40 w430, 🎯 КООРДИНАТНІ ПРИЦІЛИ ДЛЯ SYRVE
    Gui, Settings:Font, s8 norm c%RhC_Muted%, %RhFontName%
    Gui, Settings:Add, Text, x24 y60 w430 h26, Клікніть будь-яку кнопку для калібрування. Значення в дужках — [X, Y].`nЯкщо [не задано ⚠], система знаходить елемент через WinAPI.

    Gui, Settings:Font, s8 norm c%RhC_Text%, %RhFontName%
    ; Колонка 1
    _cTxt := RcFormatCoordBtn("1. Коментар", commX, commY)
    Gui, Settings:Add, Button, x24 y92 w208 h28 gSetCommTarget vBtnComm, %_cTxt%

    _cTxt := RcFormatCoordBtn("2. Картка", cardX, cardY)
    Gui, Settings:Add, Button, x24 y124 w208 h28 gSetCardTarget vBtnCard, %_cTxt%

    _cTxt := RcFormatCoordBtn("3. Кухня", infoX, infoY)
    Gui, Settings:Add, Button, x24 y156 w208 h28 gSetInfoTarget vBtnInfo, %_cTxt%

    _cTxt := RcFormatCoordBtn("4. Адреса", addrX, addrY)
    Gui, Settings:Add, Button, x24 y188 w208 h28 gSetAddrTarget vBtnAddr, %_cTxt%

    _cTxt := RcFormatCoordBtn("Час", timeX, timeY)
    Gui, Settings:Add, Button, x24 y220 w208 h28 gSetTimeTarget vBtnTime, %_cTxt%

    _cTxt := RcFormatCoordBtn("Табл. Страв", itemX, itemY)
    Gui, Settings:Add, Button, x24 y252 w208 h28 gSetItemTarget vBtnItem, %_cTxt%

    _cTxt := RcFormatCoordBtn("Хрестик Опл.", crossX, crossY)
    Gui, Settings:Add, Button, x24 y284 w208 h28 gSetCrossTarget vBtnCross, %_cTxt%

    _cTxt := RcFormatCoordBtn("Адреса (читання)", adrReadX, adrReadY)
    Gui, Settings:Add, Button, x24 y316 w208 h28 gSetAdrReadTarget vBtnAdrRead, %_cTxt%

    ; Колонка 2
    _cTxt := RcFormatCoordBtn("Поле Оплати", cashX, cashY)
    Gui, Settings:Add, Button, x242 y92 w208 h28 gSetCashTarget vBtnCash, %_cTxt%

    _cTxt := RcFormatCoordBtn("Сума Замовл.", sumX, sumY)
    Gui, Settings:Add, Button, x242 y124 w208 h28 gSetSumTarget vBtnSum, %_cTxt%

    _cTxt := RcFormatCoordBtn("Концепція", kontsX, kontsY)
    Gui, Settings:Add, Button, x242 y156 w208 h28 gSetKontsTarget vBtnKonts, %_cTxt%

    _cTxt := RcFormatCoordBtn("Підтвердити", confirmX, confirmY)
    Gui, Settings:Add, Button, x242 y188 w208 h28 gSetConfirmTarget vBtnConfirm, %_cTxt%

    _cTxt := RcFormatCoordBtn("Зберегти точку", saveX, saveY)
    Gui, Settings:Add, Button, x242 y220 w208 h28 gSetSaveTarget vBtnSave, %_cTxt%

    _cTxt := RcFormatCoordBtn("Знайти точку", naitiX, naitiY)
    Gui, Settings:Add, Button, x242 y252 w208 h28 gSetNaitiTarget vBtnNaiti, %_cTxt%

    _cTxt := RcFormatCoordBtn("Поле «Точка»", tochkaX, tochkaY)
    Gui, Settings:Add, Button, x242 y284 w208 h28 gSetTochkaTarget vBtnTochka, %_cTxt%

    if (Module_IsEnabled("duty")) {
        _cTxt := RcFormatCoordBtn("Ctrl+F4: Пошук", poiskX, poiskY)
        Gui, Settings:Add, Button, x24 y348 w208 h28 gSetPoiskTarget vBtnPoisk, %_cTxt%
        _cTxt := RcFormatCoordBtn("Ctrl+F4: Рядок", rowX, rowY)
        Gui, Settings:Add, Button, x242 y348 w208 h28 gSetRowTarget vBtnRow, %_cTxt%
        _stdChk := DUTY_STANDARD_ONLY ? "Checked" : ""
        Gui, Settings:Font, s8 norm c%RhC_Text%, %RhFontName%
        Gui, Settings:Add, Checkbox, x24 y386 w426 h24 vNewDutyStandardOnly %_stdChk%, Ctrl+F4: пріоритет «Стандарт» по таблиці (попереджати про нестандарт)
    }

    ; ── Вкладка 3: PLU-коди оператора ─────────────────────────
    Gui, Settings:Tab, 3
    Gui, Settings:Font, s10 bold c%RhC_Text%, %RhFontName%
    Gui, Settings:Add, Text, w430 Center x24 y40, 🥢 PLU КОДИ СІВ ТА ПРИБОРІВ
    Gui, Settings:Font, s9 norm c%RhC_Text%, %RhFontName%
    Gui, Settings:Add, Text, x40 y70 w180 h22 +0x200, Бамбукові палички
    Gui, Settings:Add, Edit, x230 y70 w100 h22 vNewSticksNorm Center Limit10, %pluSticksNorm%
    Gui, Settings:Add, Text, x40 y98 w180 h22 +0x200, Навчальні палички
    Gui, Settings:Add, Edit, x230 y98 w100 h22 vNewSticksEdu Center Limit10, %pluSticksEdu%
    Gui, Settings:Add, Text, x40 y126 w180 h22 +0x200, Соєвий соус
    Gui, Settings:Add, Edit, x230 y126 w100 h22 vNewPluSoy Center Limit10, %pluSoy%
    Gui, Settings:Add, Text, x40 y154 w180 h22 +0x200, Імбир
    Gui, Settings:Add, Edit, x230 y154 w100 h22 vNewPluGinger Center Limit10, %pluGinger%
    Gui, Settings:Add, Text, x40 y182 w180 h22 +0x200, Васабі
    Gui, Settings:Add, Edit, x230 y182 w100 h22 vNewPluWasabi Center Limit10, %pluWasabi%
    Gui, Settings:Add, Text, x40 y210 w180 h22 +0x200, Прибори разом
    Gui, Settings:Add, Edit, x230 y210 w100 h22 vNewUtensils Center Limit10, %pluUtensils%
    Gui, Settings:Add, Text, x40 y238 w180 h22 +0x200, Вилка
    Gui, Settings:Add, Edit, x230 y238 w100 h22 vNewPluFork Center Limit10, %pluFork%
    Gui, Settings:Add, Text, x40 y266 w180 h22 +0x200, Ніж
    Gui, Settings:Add, Edit, x230 y266 w100 h22 vNewPluKnife Center Limit10, %pluKnife%
    if (RcFirstOrderGunkanEnabled) {
        Gui, Settings:Font, s9 bold c%RhC_Text%, %RhFontName%
        Gui, Settings:Add, Text, x40 y298 w180 h22 +0x200, Акційний гункан
        Gui, Settings:Font, s9 norm c%RhC_Text%, %RhFontName%
        Gui, Settings:Add, Edit, x230 y298 w100 h22 vNewGunkan Center Limit10, %pluGunkan%
    }
    Gui, Settings:Font, s8 norm c%RhC_Muted%, %RhFontName%
    Gui, Settings:Add, Text, x40 y335 w380, PLU вводиться повністю, разом із нулями на початку.

    ; ── Вкладка 4: Діагностика та WinAPI ─────────────────────
    Gui, Settings:Tab, 4
    Gui, Settings:Font, s10 bold c%RhC_Text%, %RhFontName%
    Gui, Settings:Add, Text, x24 y40 w430, 🩺 ДІАГНОСТИКА ЗВ'ЯЗКУ ТА WINAPI

    _iikoHwnd := IikoDriver_GetIikoHwnd()
    _iikoStatusTxt := _iikoHwnd ? ("🟢 Syrve знайдено (HWND: " . Format("0x{:X}", _iikoHwnd) . ")") : "🔴 Syrve не знайдено (відкрийте вікно замовлення Syrve)"
    _serverOk := RhPing()
    _serverStatusTxt := _serverOk ? "🟢 Сервер RollHelper: Онлайн (127.0.0.1:5000)" : "🔴 Сервер RollHelper: Офлайн"

    Gui, Settings:Font, s9 norm c%RhC_Text%, %RhFontName%
    Gui, Settings:Add, Text, x24 y65 w430, %_iikoStatusTxt%
    Gui, Settings:Add, Text, x24 y88 w430, %_serverStatusTxt%

    Gui, Settings:Font, s8 norm c%RhC_Muted%, %RhFontName%
    Gui, Settings:Add, Text, x24 y115 w430, Елементи WinAPI / UIA (керування полями без мишки):
    Gui, Settings:Font, s9 norm c%RhC_Text%, %RhFontName%
    Gui, Settings:Add, ListView, x24 y135 w426 h215 vUiaListView gUiaListClick Grid, Елемент Syrve|AutomationId / Name|Коорд.|Ключ
    Gui, Settings:Default
    Gui, ListView, UiaListView
    LV_ModifyCol(1, 150)
    LV_ModifyCol(2, 210)
    LV_ModifyCol(3, 58)
    LV_ModifyCol(4, 0)
    GoSub, LoadUiaMapToListView

    Gui, Settings:Font, s9 bold c%RhC_Text%, %RhFontName%
    Gui, Settings:Add, Button, x24 y358 w210 h30 gLaunchScanner, Замінити вибране
    Gui, Settings:Add, Button, x240 y358 w210 h30 gDeleteSelectedUiaBinding, Видалити зі списку
    Gui, Settings:Font, s8 norm c%RhC_Text%, %RhFontName%
    Gui, Settings:Add, Button, x24 y394 w426 h28 gAutoDiscoverUiaTargets, Автоматично знайти елементи Syrve
    Gui, Settings:Add, Button, x24 y426 w426 h26 gRestoreHiddenUiaTargets, Повернути приховані елементи

    Gui, Settings:Tab
    Gui, Settings:Font, s10 bold c%RhC_Text%, %RhFontName%
    Gui, Settings:Add, Button, w440 h36 x20 y615 gSaveSettings, 💾 Зберегти та Перезапустити
    Gui, Settings:Show, w480 h665, Налаштування RollClub
return

SaveSettings:
    Gui, Settings:Submit
    uiThemeSave := InStr(NewUiTheme, "Dark") ? "dark" : "light"
    IniWrite, %uiThemeSave%, %ConfigPath%, UI, Theme

    CHECK_POINT_ENABLED := NewCheckPoint
    IniWrite, %NewCheckPoint%, %ConfigPath%, Main, CheckPoint
    if (Module_IsEnabled("duty")) {
        DUTY_STANDARD_ONLY := NewDutyStandardOnly ? 1 : 0
        IniWrite, %DUTY_STANDARD_ONLY%, %ConfigPath%, Main, DutyStandardOnly
    }
    IniWrite, %NewSticksNorm%, %ConfigPath%, PLU, SticksNorm
    IniWrite, %NewSticksEdu%,  %ConfigPath%, PLU, SticksEdu
    IniWrite, %NewUtensils%,   %ConfigPath%, PLU, Utensils
    IniWrite, %NewPluFork%,    %ConfigPath%, PLU, Fork
    IniWrite, %NewPluKnife%,   %ConfigPath%, PLU, Knife
    IniWrite, %NewPluSoy%,     %ConfigPath%, PLU_SIV, Soy
    IniWrite, %NewPluGinger%,  %ConfigPath%, PLU_SIV, Ginger
    IniWrite, %NewPluWasabi%,  %ConfigPath%, PLU_SIV, Wasabi
    if (RcFirstOrderGunkanEnabled)
        IniWrite, %NewGunkan%, %ConfigPath%, PLU, Gunkan
    normMain   := RcNormalizeHotkey(NewHkMain, "vkC0")
    normSiv    := RcNormalizeHotkey(NewHkSiv, "F1")
    normFinish := RcNormalizeHotkey(NewHkFinish, "^+Enter")

    IniWrite, %normMain%,   %ConfigPath%, Hotkeys, Main
    IniWrite, %normSiv%,    %ConfigPath%, Hotkeys, Siv
    IniWrite, %normFinish%, %ConfigPath%, Hotkeys, Finish

    ; Звільняємо м'ютекс перед перезавантаженням, щоб наступний процес не закрився
    if (RhSingleInstanceMutex) {
        DllCall("CloseHandle", "Ptr", RhSingleInstanceMutex)
        RhSingleInstanceMutex := 0
    }

    MsgBox, 64, Збережено, Налаштування збережено! Перезапуск..., 2
    Reload
return

SettingsGuiClose:
SettingsGuiEscape:
    Gui, Settings:Destroy
return

; ========================================================
; КАЛІБРУВАННЯ ПРИЦІЛІВ
; ========================================================
SetCommTarget:
    Gui, Settings:Hide
    Sleep, 300
    CoordMode, Mouse, Screen
    MsgBox, 4160, Налаштування, Клікни в поле КОМЕНТАР.
    KeyWait, LButton, Down
    MouseGetPos, commX, commY
    IniWrite, %commX%, %ConfigPath%, Targets, CommX
    IniWrite, %commY%, %ConfigPath%, Targets, CommY
    try GuiControl, Settings:, BtnComm, % RcFormatCoordBtn("1. Коментар", commX, commY)
    Gui, Settings:Show
return
SetCardTarget:
    Gui, Settings:Hide
    Sleep, 300
    CoordMode, Mouse, Screen
    MsgBox, 4160, Налаштування, Клікни в поле КАРТА КЛІЄНТА.
    KeyWait, LButton, Down
    MouseGetPos, cardX, cardY
    IniWrite, %cardX%, %ConfigPath%, Targets, CardX
    IniWrite, %cardY%, %ConfigPath%, Targets, CardY
    try GuiControl, Settings:, BtnCard, % RcFormatCoordBtn("2. Картка", cardX, cardY)
    Gui, Settings:Show
return
SetInfoTarget:
    Gui, Settings:Hide
    Sleep, 300
    CoordMode, Mouse, Screen
    MsgBox, 4160, Налаштування - КУХНЯ, КУХНЯ = комірка "Комментарий" у РЯДКУ СТРАВИ (стовпець Комментарий навпроти блюда).`n`nНЕ став на "Улица" і НЕ на "Информация о клиенте" - туди не можна (вулиця зітреться, кухня буде порожня).`n`nКлікни в ту комірку коментаря страви.
    KeyWait, LButton, Down
    MouseGetPos, infoX, infoY
    IniWrite, %infoX%, %ConfigPath%, Targets, InfoX
    IniWrite, %infoY%, %ConfigPath%, Targets, InfoY
    try GuiControl, Settings:, BtnInfo, % RcFormatCoordBtn("3. Кухня", infoX, infoY)
    Gui, Settings:Show
return
SetAddrTarget:
    Gui, Settings:Hide
    Sleep, 300
    CoordMode, Mouse, Screen
    MsgBox, 4160, Налаштування - АДРЕСА, АДРЕСА = поле "Примечание к адресу" (блок Доставка праворуч, під Районом).`n`nКлікни туди.
    KeyWait, LButton, Down
    MouseGetPos, addrX, addrY
    IniWrite, %addrX%, %ConfigPath%, Targets, AddrX
    IniWrite, %addrY%, %ConfigPath%, Targets, AddrY
    try GuiControl, Settings:, BtnAddr, % RcFormatCoordBtn("4. Адреса", addrX, addrY)
    Gui, Settings:Show
return
SetTimeTarget:
    Gui, Settings:Hide
    Sleep, 300
    CoordMode, Mouse, Screen
    MsgBox, 4160, Налаштування, Клікни в ПОЛЕ ЧАСУ.
    KeyWait, LButton, Down
    MouseGetPos, timeX, timeY
    IniWrite, %timeX%, %ConfigPath%, Targets, TimeX
    IniWrite, %timeY%, %ConfigPath%, Targets, TimeY
    try GuiControl, Settings:, BtnTime, % RcFormatCoordBtn("Час", timeX, timeY)
    Gui, Settings:Show
return
SetItemTarget:
    Gui, Settings:Hide
    Sleep, 300
    CoordMode, Mouse, Screen
    MsgBox, 4160, Налаштування, Клікни в ТАБЛИЦЮ СТРАВ.
    KeyWait, LButton, Down
    MouseGetPos, itemX, itemY
    IniWrite, %itemX%, %ConfigPath%, Targets, ItemX
    IniWrite, %itemY%, %ConfigPath%, Targets, ItemY
    try GuiControl, Settings:, BtnItem, % RcFormatCoordBtn("Табл. Страв", itemX, itemY)
    Gui, Settings:Show
return
SetCrossTarget:
    Gui, Settings:Hide
    Sleep, 300
    CoordMode, Mouse, Screen
    MsgBox, 4160, Налаштування, Клікни на ХРЕСТИК оплати.
    KeyWait, LButton, Down
    MouseGetPos, crossX, crossY
    IniWrite, %crossX%, %ConfigPath%, Targets, CrossX
    IniWrite, %crossY%, %ConfigPath%, Targets, CrossY
    try GuiControl, Settings:, BtnCross, % RcFormatCoordBtn("Хрестик Опл.", crossX, crossY)
    Gui, Settings:Show
return

SetCashTarget:
    Gui, Settings:Hide
    Sleep, 300
    CoordMode, Mouse, Screen
    MsgBox, 4160, Налаштування, Клікни в ПОЛЕ ОПЛАТИ.
    KeyWait, LButton, Down
    MouseGetPos, cashX, cashY
    IniWrite, %cashX%, %ConfigPath%, Targets, CashX
    IniWrite, %cashY%, %ConfigPath%, Targets, CashY
    try GuiControl, Settings:, BtnCash, % RcFormatCoordBtn("Поле Оплати", cashX, cashY)
    Gui, Settings:Show
return
SetSumTarget:
    Gui, Settings:Hide
    Sleep, 300
    CoordMode, Mouse, Screen
    MsgBox, 4160, Налаштування, Клікни в поле СУМИ.
    KeyWait, LButton, Down
    MouseGetPos, sumX, sumY
    IniWrite, %sumX%, %ConfigPath%, Targets, SumX
    IniWrite, %sumY%, %ConfigPath%, Targets, SumY
    try GuiControl, Settings:, BtnSum, % RcFormatCoordBtn("Сума Замовл.", sumX, sumY)
    Gui, Settings:Show
return
CalibrateWaitZoneFromSettings:
    Gui, Settings:Hide
    Sleep, 300
    GoSub, CalibrateWaitZone
    Gui, Settings:Show
return
SetCallTarget:
    Gui, Settings:Hide
    Sleep, 300
    CoordMode, Mouse, Screen
    MsgBox, 4160, Налаштування, Клікни в ОБЛАСТЬ ДЗВІНКА (Приціл для zxc1.png).
    KeyWait, LButton, Down
    MouseGetPos, callX, callY
    IniWrite, %callX%, %ConfigPath%, Targets, CallX
    IniWrite, %callY%, %ConfigPath%, Targets, CallY
    Gui, Settings:Show
return
SetAdrReadTarget:
    Gui, Settings:Hide
    Sleep, 300
    CoordMode, Mouse, Screen
    MsgBox, 4160, Налаштування, Клікни в поле, де відображається АДРЕСА заказу (звідки скрипт буде ЧИТАТИ адресу для детекту міста).
    KeyWait, LButton, Down
    MouseGetPos, adrReadX, adrReadY
    IniWrite, %adrReadX%, %ConfigPath%, Targets, AdrReadX
    IniWrite, %adrReadY%, %ConfigPath%, Targets, AdrReadY
    try GuiControl, Settings:, BtnAdrRead, % RcFormatCoordBtn("Адреса (читання)", adrReadX, adrReadY)
    Gui, Settings:Show
return
SetKontsTarget:
    Gui, Settings:Hide
    Sleep, 300
    CoordMode, Mouse, Screen
    MsgBox, 4160, Налаштування, Клікни в поле КОНЦЕПЦІЯ в iiko (для самовивозів Садовий проїзд).
    KeyWait, LButton, Down
    MouseGetPos, kontsX, kontsY
    IniWrite, %kontsX%, %ConfigPath%, Targets, KontsX
    IniWrite, %kontsY%, %ConfigPath%, Targets, KontsY
    try GuiControl, Settings:, BtnKonts, % RcFormatCoordBtn("Концепція", kontsX, kontsY)
    Gui, Settings:Show
return

SetConfirmTarget:
    Gui, Settings:Hide
    Sleep, 300
    CoordMode, Mouse, Screen
    MsgBox, 4160, Налаштування, Клікни в кнопку "Подтвердить" (унизу зліва вікна заказу iiko).
    KeyWait, LButton, Down
    MouseGetPos, confirmX, confirmY
    IniWrite, %confirmX%, %ConfigPath%, Targets, ConfirmX
    IniWrite, %confirmY%, %ConfigPath%, Targets, ConfirmY
    try GuiControl, Settings:, BtnConfirm, % RcFormatCoordBtn("Підтвердити", confirmX, confirmY)
    Gui, Settings:Show
return

SetSaveTarget:
    Gui, Settings:Hide
    Sleep, 300
    CoordMode, Mouse, Screen
    MsgBox, 4160, Налаштування, Клікни в кнопку "Сохранить на точку" (унизу справа вікна заказу iiko).
    KeyWait, LButton, Down
    MouseGetPos, saveX, saveY
    IniWrite, %saveX%, %ConfigPath%, Targets, SaveX
    IniWrite, %saveY%, %ConfigPath%, Targets, SaveY
    try GuiControl, Settings:, BtnSave, % RcFormatCoordBtn("Зберегти точку", saveX, saveY)
    Gui, Settings:Show
return

SetNaitiTarget:
    Gui, Settings:Hide
    Sleep, 300
    CoordMode, Mouse, Screen
    MsgBox, 4160, Налаштування, Клікни в кнопку "Найти точку" (справа у блоці Доставка iiko).
    KeyWait, LButton, Down
    MouseGetPos, naitiX, naitiY
    IniWrite, %naitiX%, %ConfigPath%, Targets, NaitiX
    IniWrite, %naitiY%, %ConfigPath%, Targets, NaitiY
    try GuiControl, Settings:, BtnNaiti, % RcFormatCoordBtn("Знайти точку", naitiX, naitiY)
    Gui, Settings:Show
return

SetTochkaTarget:
    Gui, Settings:Hide
    Sleep, 300
    CoordMode, Mouse, Screen
    MsgBox, 4160, Налаштування - ТОЧКА, ТОЧКА = поле "Точка*" (зверху форми, під Концепцією; те, що iiko заповнює після "Найти точку").`n`nКлікни в це поле.
    KeyWait, LButton, Down
    MouseGetPos, tochkaX, tochkaY
    IniWrite, %tochkaX%, %ConfigPath%, Targets, TochkaX
    IniWrite, %tochkaY%, %ConfigPath%, Targets, TochkaY
    try GuiControl, Settings:, BtnTochka, % RcFormatCoordBtn("Поле «Точка»", tochkaX, tochkaY)
    Gui, Settings:Show
return

SetPoiskTarget:
    Gui, Settings:Hide
    Sleep, 300
    CoordMode, Mouse, Screen
    MsgBox, 4160, Nalashtuvannya, Click in the "Poisk" field (top of Dostavki list in iiko).
    KeyWait, LButton, Down
    MouseGetPos, poiskX, poiskY
    IniWrite, %poiskX%, %ConfigPath%, Targets, PoiskX
    IniWrite, %poiskY%, %ConfigPath%, Targets, PoiskY
    try GuiControl, Settings:, BtnPoisk, % RcFormatCoordBtn("Ctrl+F4: Пошук", poiskX, poiskY)
    Gui, Settings:Show
return

SetRowTarget:
    Gui, Settings:Hide
    Sleep, 300
    CoordMode, Mouse, Screen
    MsgBox, 4160, Nalashtuvannya, Click on the FIRST row of the Dostavki list in iiko.
    KeyWait, LButton, Down
    MouseGetPos, rowX, rowY
    IniWrite, %rowX%, %ConfigPath%, Targets, RowX
    IniWrite, %rowY%, %ConfigPath%, Targets, RowY
    try GuiControl, Settings:, BtnRow, % RcFormatCoordBtn("Ctrl+F4: Рядок", rowX, rowY)
    Gui, Settings:Show
return

; ── Звуки для авто-режиму (чути в навушниках) ──
RcPlaySound(type := "ok") {
    static s_lastPlayTime := 0
    static s_lastType := ""

    ; Захист від занадто частого спаму однакового звуку (мін. 200мс)
    now := A_TickCount
    if (type == s_lastType && (now - s_lastPlayTime < 200))
        return
    s_lastPlayTime := now
    s_lastType := type

    fileName := "beep_ok.wav"
    if (type = "err" || type = "error" || type = "fail")
        fileName := "beep_err.wav"
    else if (type = "future" || type = "warn" || type = "alert")
        fileName := "beep_future.wav"
    else if (type = "notice" || type = "info")
        fileName := "beep_ok.wav"

    EnvGet, localAppData, LOCALAPPDATA
    if (!localAppData)
        localAppData := RegExReplace(A_AppData, "i)Roaming$", "Local")

    soundPath := ""
    candidates := [ localAppData . "\Programs\RollHelper\UserData\sounds\" . fileName
                  , localAppData . "\Programs\RollHelper\UserData\rollclub\" . fileName
                  , A_ScriptDir . "\..\..\..\UserData\sounds\" . fileName
                  , A_ScriptDir . "\UserData\sounds\" . fileName
                  , A_ScriptDir . "\" . fileName ]

    for idx, cand in candidates {
        if (FileExist(cand)) {
            soundPath := cand
            break
        }
    }

    if (soundPath != "") {
        SoundPlay, %soundPath%
    } else {
        if (type = "err" || type = "error" || type = "fail")
            SoundBeep, 440, 100
        else
            SoundBeep, 880, 80
    }
}

SoundOk:        ; усе зійшлось → підійди й тисни Ctrl+Enter
    RcPlaySound("ok")
return
SoundErr:       ; щось не зійшлось / увага
    RcPlaySound("err")
return

; ========================================================
; РЕДАКТОР СТАТУСІВ КУХОНЬ
; ========================================================
OpenKitchensEditor:
    if (!RcRefreshZonesModuleState()) {
        MsgBox, 48, Зони доставки, Не вдалося завантажити базу кухонь або зони доставки.
        return
    }
    GoSub, LoadKitchens          ; перечитати з диска
    Gui, Kitch:Destroy
    Gui, Kitch:+AlwaysOnTop +ToolWindow
    Gui, Kitch:Font, s10 bold, Segoe UI
    Gui, Kitch:Add, Text, x10 y10 w820 Center, 🏪 СТАТУСИ КУХОНЬ (ТАБЛИЦЯ)
    Gui, Kitch:Font, s9 norm cGray, Segoe UI
    Gui, Kitch:Add, Text, x10 y+5 w820 Center, Доставка, Самовивіз, Дальня зона та Стоп-листи

    ; Заголовки колонок
    Gui, Kitch:Font, s9 bold cBlack, Segoe UI
    Gui, Kitch:Add, Text, x10  y60 w130, Кухня / Місто
    Gui, Kitch:Add, Text, x150 y60 w150, Примітка
    Gui, Kitch:Add, Text, x310 y60 w110, Центр
    Gui, Kitch:Add, Text, x430 y60 w110, Самовивіз
    Gui, Kitch:Add, Text, x550 y60 w110, Дальня зона
    Gui, Kitch:Add, Text, x670 y60 w150, Стоп
    Gui, Kitch:Font, s9 norm cBlack, Segoe UI

    ; Завантажуємо пресети з файлу (редагується через кнопку ⚙)
    presetNotes := ""
    if FileExist(PresetsPath) {
        loop, read, %PresetsPath%
        {
            line := Trim(A_LoopReadLine)
            if (line != "")
                presetNotes .= (presetNotes != "" ? "|" : "") . line
        }
    }
    if (presetNotes == "")
        presetNotes := "Стандарт|Стоп|по узгодженню"

    rowY := 80
    guiRow := 0
    for idx, k in Kitchens {
        guiRow += 1
        Kitchens[idx].GuiRow := guiRow
        label := k.Name . " (" . k.City . ")"
        Gui, Kitch:Add, Text, x10 y%rowY% w130 h22 +0x200, %label%

        vRemark := "KRem_" . guiRow
        valRem := k.Remark
        Gui, Kitch:Add, Edit, x150 y%rowY% w150 h22 v%vRemark%, %valRem%

        vCenter := "KCen_" . guiRow
        optCenter := RcBuildKitchOpts(k.Center, presetNotes)
        Gui, Kitch:Add, ComboBox, x310 y%rowY% w110 v%vCenter%, %optCenter%

        vPickup := "KPic_" . guiRow
        optPickup := RcBuildKitchOpts(k.Pickup, presetNotes)
        Gui, Kitch:Add, ComboBox, x430 y%rowY% w110 v%vPickup%, %optPickup%

        vFar := "KFar_" . guiRow
        optFar := RcBuildKitchOpts(k.FarZone, presetNotes)
        Gui, Kitch:Add, ComboBox, x550 y%rowY% w110 v%vFar%, %optFar%

        vStop := "KSto_" . guiRow
        valStop := k.StopList
        Gui, Kitch:Add, Edit, x670 y%rowY% w150 h22 v%vStop%, %valStop%

        rowY += 26
    }

    rowY += 10
    Gui, Kitch:Font, s10 bold, Segoe UI
    Gui, Kitch:Add, Button, x10  y%rowY% w120 h32 gSyncKitchensGoogle, Google
    Gui, Kitch:Add, Button, x140 y%rowY% w120 h32 gOpenPresetsEditor, Пресети
    Gui, Kitch:Add, Button, x270 y%rowY% w150 h32 gSaveKitchens,     Зберегти
    Gui, Kitch:Add, Button, x430 y%rowY% w180 h32 gResetKitchensOk,  Скинути в Стандарт
    Gui, Kitch:Add, Button, x620 y%rowY% w135 h32 gKitchClose,       Закрити
    Gui, Roll:Hide
    Gui, Kitch:Show, , Кухні — статуси
    WinActivate, Кухні — статуси
return

SaveKitchens:
    Gui, Kitch:Submit, NoHide
    for idx, k in Kitchens {
        guiRow := Kitchens[idx].GuiRow ? Kitchens[idx].GuiRow : idx
        vRem := "KRem_" . guiRow
        vCen := "KCen_" . guiRow
        vPic := "KPic_" . guiRow
        vFar := "KFar_" . guiRow
        vSto := "KSto_" . guiRow

        Kitchens[idx].Remark   := %vRem%
        Kitchens[idx].Center   := (%vCen% != "") ? %vCen% : "Стандарт"
        Kitchens[idx].Pickup   := (%vPic% != "") ? %vPic% : "Стандарт"
        Kitchens[idx].FarZone  := (%vFar% != "") ? %vFar% : "Стандарт"
        Kitchens[idx].StopList := %vSto%
    }
    GoSub, WriteKitchensFile
    MsgBox, % 64 + 262144, Кухні, Збережено!, 1
    Gui, Kitch:Destroy
    GoSub, DetectKitchenStatus
    Gui, Roll:Show
    GoSub, RhRepaintRollPult
return

SyncKitchensGoogle:
    if (RcKitchensSyncBlocked()) {
        MsgBox, % 48 + 262144, Кухні, Зараз іде активний сценарій.`nСпробуй оновити Google після завершення пробиття.
        return
    }
    Gui, Kitch:Submit, NoHide
    GoSub, SyncKitchensFromSheet
    GoSub, LoadKitchens
    MsgBox, % 64 + 262144, Кухні, Дані з Google Sheet оновлено., 1
    Gui, Kitch:Destroy
    GoSub, OpenKitchensEditor
return

ResetKitchensOk:
    MsgBox, % 4 + 262144, Кухні, Скинути ВСІ кухні в Стандарт і очистити Стоп-листи?
    IfMsgBox, Yes
    {
        for idx, k in Kitchens {
            Kitchens[idx].Remark   := ""
            Kitchens[idx].Center   := "Стандарт"
            Kitchens[idx].Pickup   := "Стандарт"
            Kitchens[idx].FarZone  := "Стандарт"
            Kitchens[idx].StopList := ""
        }
        GoSub, WriteKitchensFile
        Gui, Kitch:Destroy
        GoSub, OpenKitchensEditor
    }
return

; ========================================================
; РЕДАКТОР ПРЕСЕТІВ
; ========================================================
OpenPresetsEditor:
    Gui, Preset:Destroy
    Gui, Preset:+AlwaysOnTop +ToolWindow
    Gui, Preset:Font, s10 bold, Segoe UI
    Gui, Preset:Add, Text, x10 y10 w400 Center, ⚙ РЕДАКТОР ПРЕСЕТІВ
    Gui, Preset:Font, s8 norm cGray, Segoe UI
    Gui, Preset:Add, Text, x10 y+5 w400 Center, Кожен пресет — з нового рядка. Порядок рядків = порядок у списку.
    Gui, Preset:Font, s9 norm cBlack, Segoe UI

    ; Завантажуємо поточний файл
    presetFileText := ""
    if FileExist(PresetsPath) {
        loop, read, %PresetsPath%
        {
            presetFileText .= A_LoopReadLine . "`n"
        }
    }
    presetFileText := RTrim(presetFileText, "`n")

    Gui, Preset:Add, Edit, x10 y50 w400 h350 vPresetEditBox, %presetFileText%
    Gui, Preset:Font, s10 bold, Segoe UI
    Gui, Preset:Add, Button, x10 y+10 w190 h32 gSavePresets,        💾 Зберегти
    Gui, Preset:Add, Button, x210 y+0 w200 h32 gPresetClose,        ✖ Закрити
    Gui, Preset:Show, w420, Пресети — редагування
    WinActivate, Пресети — редагування
return

SavePresets:
    Gui, Preset:Submit, NoHide
    ; Очищаємо і записуємо рядки
    PresetsPath := RcWritableRollclubDataPath("RkPresets.txt")
    f := FileOpen(PresetsPath, "w", "UTF-8")
    if (!f) {
        MsgBox, 16, Помилка, Не вдалося зберегти файл пресетів!
        return
    }
    Loop, Parse, PresetEditBox, `n, `r
    {
        line := Trim(A_LoopField)
        if (line != "")
            f.WriteLine(line)
    }
    f.Close()
    MsgBox, % 64 + 262144, Пресети, Збережено!`nЗміни застосуються при наступному відкритті меню кухонь., 2
    Gui, Preset:Destroy
return

PresetClose:
    Gui, Preset:Destroy
return

RcBuildKitchOpts(val, presets) {
    ; Перевіряємо чи є значення в списку пресетів
    hasMatch := 0
    Loop, Parse, presets, |
    {
        if (A_LoopField == val)
            hasMatch := 1
    }

    ; Будуємо рядок для ComboBox
    ; Правило: після вибраного елемента НЕ додаємо роздільник |,
    ; бо || вже містить "кінець елемента + маркер вибору"
    ; Результат: "A|B||C|D" де B — вибраний
    out := ""
    justSelected := 0

    ; Якщо значення не в пресетах — додаємо його на початок як вибране
    if (val != "" && !hasMatch) {
        out := val . "||"
        justSelected := 1
    }

    Loop, Parse, presets, |
    {
        if (justSelected) {
            ; не додаємо "|" перед наступним елементом після ||
            out .= A_LoopField
            justSelected := 0
        } else {
            if (out != "")
                out .= "|"
            out .= A_LoopField
        }
        if (A_LoopField == val) {
            out .= "||"
            justSelected := 1
        }
    }
    return out
}

WriteKitchensFile:
    KitchensPath := RcWritableRollclubDataPath("RkKitchens.ini")
    out := "; ===========================================================`n"
    out .= "; База кухонь Rollclub`n"
    out .= "; Status: ok | slow | nonstandard | stopped`n"
    out .= "; Редагування — кнопка 🏪 у пульті або вручну тут`n"
    out .= "; ===========================================================`n`n"
    for idx, k in Kitchens {
        out .= "[" . k.Name . "]`n"
        out .= "City=" . k.City . "`n"
        out .= "Address=" . k.Address . "`n"
        if (k.KmlKey != "")
            out .= "KmlKey=" . k.KmlKey . "`n"
        out .= "Remark=" . k.Remark . "`n"
        out .= "Center=" . k.Center . "`n"
        out .= "Pickup=" . k.Pickup . "`n"
        out .= "FarZone=" . k.FarZone . "`n"
        out .= "StopList=" . k.StopList . "`n"
        for _, field in ["StopWorkshop", "Terminal", "PreorderAvailable", "PreorderLimited", "SlotsLoaded", "DataVersion", "UpdatedUTC"]
            out .= field . "=" . k[field] . "`n"
        out .= "`n"
    }
    ; записуємо через FileObject у UTF-8 з BOM
    FileDelete, %KitchensPath%
    f := FileOpen(KitchensPath, "w", "UTF-8")
    if (f) {
        f.Write(out)
        f.Close()
    }
return

KitchClose:
KitchGuiClose:
KitchGuiEscape:
    Gui, Kitch:Destroy
    Gui, Roll:Show
    GoSub, RhRepaintRollPult
return

; ========================================================
; РОЗРАХУНОК ЧАСУ
; ========================================================
CalcPickup:
    CalcType := RcGetEffectiveTime(RcCurrentKitchen.Name, "", true, cRaw, fRaw, minFar)
    GoSub, ProcessTimeCalc
return
CalcDelivery:
    mappedZone := RcKitchenFromKmlZone(RcLastZone)
    zType := "STANDARD"
    if (IsObject(mappedZone))
        zType := mappedZone.Type
    CalcType := RcGetEffectiveTime(RcCurrentKitchen.Name, zType, false, cRaw, fRaw, minFar)
    GoSub, ProcessTimeCalc
return
ProcessTimeCalc:
    if (CalcType == "стоп")
        return
    RcSetReadyByMinutes(CalcType)
return

HFinishOrder:
    GoSub, KcStopDuty          ; ручний фініш (Ctrl+Enter) → дежурство стоп
    FileAppend, % "[" . A_Now . "] FINISH UIA/Coord attempt`n", %A_ScriptDir%\ahk_debug.log
    
    ; 1. Нативный UIA-клик Подтвердить (или fallback по координатам)
    if (!RcUiaClick("Подтвердить (фініш)", "buttonDeliveryConfirmation")) {
        if (confirmX != 0)
            Click, %confirmX%, %confirmY%
    }
    Sleep, 400
    
    ; 2. Нативный UIA-клик Сохранить на точку (или fallback по координатам)
    if (!RcUiaClick("Зберегти на точку", "buttonSaveAndClose")) {
        if (saveX != 0)
            Click, %saveX%, %saveY%
    }
    Sleep, 400
    kcPaused := 0
    if (RcTimeConflictWarning != "" || RcLastDeliveryMin > 90 || RcLastDeliveryKind == "FAR" || (hasPickup && RcLastDeliveryMin > 40)) {
        _warnTip := (RcTimeConflictWarning != "") ? RcTimeConflictWarning : ("⚠ УВАГА: ЗБІЛЬШЕНИЙ ЧАС (" . RcLastDeliveryMin . " хв)!`nЗАМОВЛЕННЯ ЗБЕРЕЖЕНО — ОБОВ'ЯЗКОВО ЗАТЕЛЕФОНУЙ КЛІЄНТУ!")
        ToolTip, %_warnTip%, , , 2
        SetTimer, RemoveFinishTip, -8000
        RcPlaySound("warn")
    } else {
        ToolTip, Confirmed + saved (UIA).
        SetTimer, RemoveFinishTip, -2000
    }
return

; ========================================================
; ПРОБИТТЯ ТІЛЬКИ ПАЛОЧОК (как гункан, но с количеством)
; ========================================================
AddSticksOnly:
    Gui, Roll:Hide
    Sleep, 200

    ; Используем ту же логику, что и для купонов/гунканов
    if (parsedSticksNorm != "" && parsedSticksNorm > 0) {
        Click, %itemX%, %itemY%
        Sleep, 400
        Send, {PgDn}
        Sleep, 300
        Send, {Enter}
        Sleep, 400
        SendInput, %pluSticksNorm%
        Sleep, 300
        Send, {Down}
        Sleep, 200

        Loop, 3 {
            Send, {Enter}
            Sleep, 300
            Send, ^a{BackSpace}
            Sleep, 50
            SendInput, %parsedSticksNorm%
            Sleep, 150

            Clipboard := ""
            Send, ^a
            Sleep, 50
            Send, ^c
            ClipWait, 0.5
            if (Clipboard != "" && InStr(Clipboard, parsedSticksNorm)) {
                Send, {Enter}
                Sleep, 400
                break
            }
        }
    }

    if (parsedSticksEdu != "" && parsedSticksEdu > 0) {
        Click, %itemX%, %itemY%
        Sleep, 400
        Send, {PgDn}
        Sleep, 300
        Send, {Enter}
        Sleep, 400
        SendInput, %pluSticksEdu%
        Sleep, 300
        Send, {Down}
        Sleep, 200

        Loop, 3 {
            Send, {Enter}
            Sleep, 300
            Send, ^a{BackSpace}
            Sleep, 50
            SendInput, %parsedSticksEdu%
            Sleep, 150

            Clipboard := ""
            Send, ^a
            Sleep, 50
            Send, ^c
            ClipWait, 0.5
            if (Clipboard != "" && InStr(Clipboard, parsedSticksEdu)) {
                Send, {Enter}
                Sleep, 400
                break
            }
        }
    }

    Gui, Roll:Show
    GoSub, RhRepaintRollPult
return

; ========================================================
; СИВ — ВІКНО
; ========================================================
AddSivVisual:
    Gui, Roll:Hide
    Sleep, 200

    Gui, SivVis:Destroy
    Gui, SivVis:+AlwaysOnTop -MinimizeBox -MaximizeBox +ToolWindow
    Gui, SivVis:Font, s10 bold c0055AA, Segoe UI
    Gui, SivVis:Add, Text, x10 y10 w260, 📌 ПАЛОЧКИ (соуси автоматично)
    Gui, SivVis:Font, s10 norm cBlack, Segoe UI
    Gui, SivVis:Add, Text,  x10  y42  w250 h20 Center, ІНФО: соуси пробиваються автоматично
    Gui, SivVis:Add, Text,  x10  y75  w180, 🥢 БАМБУКОВІ палички:
    Gui, SivVis:Add, Edit,  x190 y73  w70  vVisNorm Number Center, %parsedSticksNorm%
    Gui, SivVis:Add, Text,  x10  y105 w180, 🥢 НАВЧАЛЬНІ палички:
    Gui, SivVis:Add, Edit,  x190 y103 w70  vVisEdu Number Center, %parsedSticksEdu%
    Gui, SivVis:Font, s10 bold, Segoe UI
    Gui, SivVis:Add, Button, x10  y145 w120 h30 Default gSivVisApply, ✔️ Пробити (Enter)
    Gui, SivVis:Font, s10 norm, Segoe UI
    Gui, SivVis:Add, Button, x140 y145 w120 h30 gSivVisCancel, ❌ Відміна
    Gui, SivVis:Show, x400 y200, СИВ (Модуль)
    MouseMove, 550, 240, 0
return

SivVisCancel:
SivVisGuiClose:
SivVisGuiEscape:
    Gui, SivVis:Destroy
    Gui, Roll:Show
    GoSub, RhRepaintRollPult
return

    ; ========================================================
    ; СИВ — ПРОБИТТЯ
; ========================================================
SivVisApply:
    _opSivToken := OpCoord_Begin("PunchingSiv", "SivVisApply", "source=F1")
    rhPunchBusy := 1
    dutyOn := 0
    kcForce := 0
    kcStop := 1
    SetTimer, KcDutyTick, Off
    SetTimer, KcMonitor, Off
    Gui, SivVis:Submit
    Gui, SivVis:Destroy

    logFile := A_ScriptDir "\siv_debug.log"
    FileAppend, `n[СИРІ ДАНІ З GUI] VisRolls='%VisRolls%' | VisNorm='%VisNorm%' | VisEdu='%VisEdu%'`n, %logFile%

    MouseGetPos, originalMouseX, originalMouseY
    Sleep, 200

    ; Гарантовано активуємо вікно Syrve перед вводом страв СІВ
    iikoHwnd := IikoDriver_GetIikoHwnd()
    if (iikoHwnd) {
        WinActivate, ahk_id %iikoHwnd%
        WinWaitActive, ahk_id %iikoHwnd%,, 2
        Sleep, 150
    }

    ; Очищення від сміття та примусове перетворення в числа
    VisRolls := RegExReplace(VisRolls, "[^\d]", "")
    VisNorm := RegExReplace(VisNorm, "[^\d]", "")
    VisEdu := RegExReplace(VisEdu, "[^\d]", "")

    VisRolls := (VisRolls == "") ? 0 : VisRolls + 0
    VisNorm := (VisNorm == "") ? 0 : VisNorm + 0
    VisEdu := (VisEdu == "") ? 0 : VisEdu + 0

    ; Соуси (СІВ): рахуємо від кількості ролів (поле «Роли»)
    _soyC := Ceil(VisRolls / 2.0)
    _soyM := (VisRolls < 2) ? VisRolls : 2
    soyQty := (VisRolls > 0) ? ((_soyC > _soyM) ? _soyC : _soyM) : 0
    gwQty  := (VisRolls > 0) ? Ceil(VisRolls / 4.0) : 0

    logFile := A_ScriptDir "\siv_debug.log"
    FileAppend, `n=== ПАЛОЧКИ СТАРТ === %A_Now%`n, %logFile%
    FileAppend, ДАНІ: Бамбукові=%VisNorm% | Навчальні=%VisEdu%`n, %logFile%
    FileAppend, ІНФО: Соуси (соєвий, імбир, васабі) пробиваються автоматично!`n, %logFile%

    ; ---- Пробивання: один RcStartPunch, потім серія RcPunchByPlu ----
    FileAppend, % "`n=== СИВ F1 === " . A_Now . " norm=" . VisNorm . " edu=" . VisEdu . " soy=" . soyQty . " gw=" . gwQty . "`n", %A_ScriptDir%\siv_debug.log

    _pluJobs := []
    RcAddPluJob(_pluJobs, pluSticksNorm, VisNorm)
    RcAddPluJob(_pluJobs, pluSticksEdu, VisEdu)
    RcAddPluJob(_pluJobs, pluSoy, soyQty)
    RcAddPluJob(_pluJobs, pluGinger, gwQty)
    RcAddPluJob(_pluJobs, pluWasabi, gwQty)
    RcPunchPluSeries(_pluJobs)

    MouseMove, %originalMouseX%, %originalMouseY%, 0
    Gui, Roll:Show
    GoSub, RhRepaintRollPult
    rhPunchBusy := 0
    OpCoord_End(_opSivToken, "ok", "rolls=" . VisRolls . ";norm=" . VisNorm . ";edu=" . VisEdu)
return

; --------------------------------------------------------
; Збереження модифікаторів
SivSave:
    Loop, 100 {
        ImageSearch, savX, savY, 0, 0, A_ScreenWidth, A_ScreenHeight, *70 img\btn_save.png
        if (ErrorLevel == 0) {
            sClkX := savX + 10
            sClkY := savY + 5
            Click, %sClkX%, %sClkY%
            Sleep, 300
            return
        }
        Sleep, 10
    }
    MsgBox, 48, СИВ, Не знайшов кнопку Зберегти!
return

; ========================================================
; ФІНАЛЬНЕ ВНЕСЕННЯ
; ========================================================
ApplyRollclub:
    _opEnterToken := OpCoord_Begin("EditingOrder", "ApplyRollclub", "inDutyTake=" . _inDutyTake)
    rhPunchBusy := 1
    dutyOn := 0
    kcForce := 0
    kcStop := 1
    SetTimer, KcDutyTick, Off
    SetTimer, KcMonitor, Off
    FileAppend, % "[" . A_Now . "] APPLY_LOCK on`n", %A_ScriptDir%\parse_debug.log
    GoSub, KcStopDuty          ; ручне пробиття (Enter) → дежурство стоп + вікно "оператор працює"
    SetTimer, RcVerifyPoint, Off   ; скасувати старий таймер (якщо був)
    Gui, Roll:Submit, NoHide
    Gui, Roll:Destroy
    ; Звірка точки — синхронно, ДО решти кліків (тільки доставка, тільки якщо увімкнено)
    if (!hasPickup && CHECK_POINT_ENABLED && RcLastZone != "" && naitiX != 0 && tochkaX != 0) {
        GoSub, RcVerifyPoint
        _ptSum := RcReadCurrentOrderSum()
        if (_ptSum > 0) {
            orderSum := _ptSum
            if (clientChange != "" && clientChange >= orderSum)
                calcChange := clientChange
            else
                calcChange := Ceil(orderSum / 200) * 200
        }
    }

    ; ==== DEBUG: лог запису ====
    FormatTime, _wT,, yyyy-MM-dd HH:mm:ss
    _w := "==== WRITE " . _wT . " | No=" . kcLastNo . " hasPickup=" . hasPickup . " ===="
    _w .= "`n comm : x=" . commX . " txt=[" . OrderComment . "]"
    _w .= "`n info : x=" . infoX . " txt=[" . ClientInfo . "]"
    _w .= "`n addr : x=" . addrX . " txt=[" . AddressNote . "]"
    _w .= "`n time : x=" . timeX . " h=" . ReadyTimeH . " m=" . ReadyTimeM
    _w .= "`n cash : do=" . autoCash . " crossX=" . crossX . " cashX=" . cashX
    _w .= "`n card : x=" . cardX . " txt=[" . ClientCard . "]"
    _w .= "`n"
    FileAppend, %_w%`n, %A_ScriptDir%\parse_debug.log, UTF-8

    MouseGetPos, originalMouseX, originalMouseY
    Sleep, 200

    ; Гарантовано активуємо вікно Syrve перед вводом тексту
    iikoHwnd := IikoDriver_GetIikoHwnd()
    if (iikoHwnd) {
        WinActivate, ahk_id %iikoHwnd%
        WinWaitActive, ahk_id %iikoHwnd%,, 1
        Sleep, 150
    }

    if (OrderComment != "") {
        Clipboard := OrderComment
        if (RcUiaFocusOrClick("Коментар", "memoEditDeliveryComment", commX, commY)) {
            Sleep, 150
            Send, ^a{BackSpace}
            Sleep, 60
            Send, ^v
            Sleep, 250
        }
    }

    if (ClientCard != "") {
        Clipboard := ClientCard
        if (RcUiaFocusOrClick("Картка", "textEditCustomerCardNumber", cardX, cardY)) {
            Sleep, 150
            Send, ^a{BackSpace}
            Sleep, 60
            Send, ^v{Enter}
            Sleep, 300
        }
    }

    if (ClientInfo != "") {
        _infoToSet := ClientInfo
        ; Спершу пробуємо записати в поле "Інформація про клієнта" (memoEditCustomerComment) через WinAPI/UIA
        if (RcUiaFocusOrClick("Інформація про клієнта", "memoEditCustomerComment")) {
            Sleep, 150
            try {
                _existingCust := Trim(RcUiaGetText("Інформація про клієнта", "memoEditCustomerComment"))
                if (_existingCust == "-" || _existingCust == "- |" || _existingCust == "-|")
                    _existingCust := ""
                if (_existingCust != "" && !InStr(_existingCust, _infoToSet))
                    _infoToSet := _existingCust . " | " . _infoToSet
            }
            Clipboard := _infoToSet
            Sleep, 60
            Send, ^a{BackSpace}
            Sleep, 60
            Send, ^v
            Sleep, 200
        } else if (infoX != 0 && infoX != "ERROR") {
            Clipboard := _infoToSet
            Sleep, 150
            IikoDriver_ClickScreen(infoX, infoY, 2)     ; подвійний клік -> режим редагування комірки коментаря страви
            Sleep, 200
            Send, ^a{BackSpace}
            Sleep, 60
            Send, ^v
            Sleep, 150
            Send, {Enter}                ; підтвердити комірку
            Sleep, 200
        }
    }

    ; При самовивозі поле "Примечание к адресу" в iiko заблоковане — НЕ пишемо туди.
    if (AddressNote != "" && !hasPickup) {
        AddressNote := RcCleanAddressNote(AddressNote, rawAddress, commentStreet)
        if (AddressNote != "") {
            Clipboard := AddressNote
            if (RcUiaFocusOrClick("Примітка до адреси", "memoEditDeliveryAddressComment", addrX, addrY)) {
                Sleep, 150
                Send, ^a{BackSpace}^v
                Sleep, 250
            }
        }
    }

    ; --- Самовивіз: авто Концепція + Точка за точкою з коментаря (1:1) ---
    ; ВАЖЛИВО: для самовивозу спочатку перемикаємо Концепцію та Точку в Syrve,
    ; і лише потім вбиваємо час, щоб Syrve не скидав наш розрахунковий час на дефолтний!
    if (hasPickup && (kontsX != 0 || RcHasUiaMap("Концепція (самовивіз)"))) {  ; завжди ставимо точку для самовивозу (незалежно від autoMode)
        pickKonts := PickupConcept(pickupPoint)
        if (pickKonts = "")
            pickKonts := PickupConcept(workComment)
        if (pickKonts = "" && IsObject(RcCurrentKitchen))
            pickKonts := RcConceptByKitchenName(RcCurrentKitchen.Name)

        if (pickKonts != "") {
            Sleep, 400
            kontsFocused := 0
            elKonts := RcUiaFind("Концепція (самовивіз)", "restoCompletionConception")
            if (IsObject(elKonts)) {
                try {
                    rect := elKonts.CurrentBoundingRectangle
                    if (rect.r > rect.l && rect.b > rect.t && rect.l >= 0 && rect.t >= 0) {
                        clickX := Round((rect.l + rect.r) / 2)
                        clickY := Round((rect.t + rect.b) / 2)
                        Click, %clickX%, %clickY%
                        kontsFocused := 1
                    }
                }
            }
            if (!kontsFocused && kontsX != 0) {
                Click, %kontsX%, %kontsY%        ; поле "Концепція"
            }
            Sleep, 300
            SetKeyDelay, 40
            Send, ^a{BackSpace}
            Sleep, 80
            Send, %pickKonts%                ; вписуємо назву концепції
            Sleep, 350
            Send, {Tab}                      ; підтвердити концепцію + перейти на "Точка"
            Sleep, 250
            Send, {Space}                    ; відкрити список точок
            Sleep, 250
            Send, {PgUp}                      ; вгору списку = потрібна точка під цю концепцію
            Sleep, 250
            Send, {Enter}                    ; підтвердити точку
            SetKeyDelay, -1
            SetTimer, RcPickupVerifyPoint, -100
            Sleep, 300
        }
    }

    rH := (ReadyTimeH != "") ? Format("{:02}", ReadyTimeH + 0) : ""
    rM := (ReadyTimeM != "") ? Format("{:02}", ReadyTimeM + 0) : ""
    if (rH != "" && rM != "" && (timeX != 0 || RcHasUiaMap("Час"))) {
        Sleep, 300
        timeFocused := 0
        el := RcUiaFind("Час", "timeEditDeliveryTime")
        if (IsObject(el)) {
            try {
                rect := el.CurrentBoundingRectangle
                if (rect.r > rect.l && rect.b > rect.t) {
                    ; Клік у ліву чверть поля — гарантовано фокусує поле на годинах
                    clickX := rect.l + Round((rect.r - rect.l) * 0.25)
                    clickY := Round((rect.t + rect.b) / 2)
                    Click, %clickX%, %clickY%
                    timeFocused := 1
                    Sleep, 150
                }
            }
            if (!timeFocused) {
                try {
                    el.Click()
                    timeFocused := 1
                    Sleep, 150
                }
            }
        }
        if (!timeFocused && timeX != 0) {
            Click, %timeX%, %timeY%
            Sleep, 150
        }

        ; Надійний ввід: Home гарантує перехід на години незалежно від точки кліку
        SetKeyDelay, 35
        Send, {Home}
        Sleep, 100
        Send, {Del 3}
        Sleep, 100
        Send, %rH%
        Sleep, 200
        Send, {Right}
        Sleep, 150
        Send, %rM%
        Sleep, 300
        Send, {Tab}
        SetKeyDelay, -1
        Sleep, 200
    }

    ; Захист: якщо замовлення оплачено — ніякої готівки
    if (isPaidOrder)
        autoCash := 0

    if (autoCash == 1 && (crossX != 0 || RcHasUiaMap("Хрестик Опл.")) && cashX != 0) {
        ; --- Актуалізація суми після "Найти точку" / зміни прайсу Syrve ---
        _cashSum := RcReadCurrentOrderSum()
        if (_cashSum > 0)
            orderSum := _cashSum

        _payInfo := RcDetectBonusPayment()
        FileAppend, % "PAY_DETECT: hasBonus=" . _payInfo.hasBonus . " bonusSum=" . _payInfo.bonusSum . " bonusRow=" . _payInfo.bonusRow . " cashRow=" . _payInfo.cashRow . " hasOnlinePay=" . _payInfo.hasOnlinePay . " orderSum=" . orderSum . "`n", %A_ScriptDir%\parse_debug.log, UTF-8

        ; Якщо в Syrve вже є онлайн-оплата, і замовлення не вимагає явно готівку — не чіпаємо!
        if (_payInfo.hasOnlinePay && !InStr(workComment, "Готівкою")) {
            FileAppend, % "[" . A_Now . "] SKIP_CASH: Syrve already has online payment '" . _payInfo.onlinePayName . "'`n", %A_ScriptDir%\parse_debug.log, UTF-8
            autoCash := 0
        }
    }

    if (autoCash == 1 && (crossX != 0 || RcHasUiaMap("Хрестик Опл.")) && cashX != 0) {

        if (_payInfo.hasBonus) {
            cashToPay := orderSum - _payInfo.bonusSum
            if (cashToPay < 0)
                cashToPay := 0
            if (clientChange != "" && clientChange >= cashToPay)
                calcChange := clientChange
            else if (cashToPay > 0)
                calcChange := Ceil(cashToPay / 200) * 200
            else
                calcChange := 0
            FileAppend, % "BONUS_CHANGE: cashToPay=" . cashToPay . " calcChange=" . calcChange . "`n", %A_ScriptDir%\parse_debug.log, UTF-8

            ; 1. Знайти та виділити саме рядок готівки, щоб не зачепити бонуси
            cashClickX := 0
            cashClickY := 0
            if (_payInfo.cashRow >= 0) {
                grid := RcUiaFind("Поле Оплати", "gridPaymentItems")
                if (IsObject(grid)) {
                    cashEl := ""
                    try cashEl := grid.FindFirstBy("Name=Тип оплаты row " . _payInfo.cashRow)
                    if (!IsObject(cashEl))
                        try cashEl := grid.FindFirstBy("Name=Тип оплати row " . _payInfo.cashRow)
                    if (IsObject(cashEl)) {
                        try {
                            cRect := cashEl.CurrentBoundingRectangle
                            cashClickX := cRect.l + 10
                            cashClickY := cRect.t + 10
                        }
                        try cashEl.Click()
                        Sleep, 250
                    }
                }
                ; 2. Видалити рядок готівки хрестиком
                if (!RcUiaClick("Хрестик Опл.", "buttonDeletePaymentItem"))
                    Click, %crossX%, %crossY%
                Sleep, 400
            }

            ; 3. Ввести нову готівку зі здачею (УВАГА: категорично НЕ викликати "Без сдачи"!)
            if (calcChange > 0) {
                grid := RcUiaFind("Поле Оплати", "gridPaymentItems")
                clickedTarget := 0
                if (IsObject(grid)) {
                    targetEl := ""
                    try targetEl := grid.FindFirstBy("Name=Тип оплаты row 1")
                    if (!IsObject(targetEl))
                        try targetEl := grid.FindFirstBy("Name=Тип оплати row 1")
                    if (!IsObject(targetEl)) {
                        try targetEl := grid.FindFirstBy("Name=Тип оплаты row 0")
                        if (!IsObject(targetEl))
                            try targetEl := grid.FindFirstBy("Name=Тип оплати row 0")
                    }
                    if (IsObject(targetEl)) {
                        try {
                            targetEl.Click()
                            clickedTarget := 1
                            Sleep, 300
                        }
                    }
                }
                if (!clickedTarget) {
                    if (cashClickX > 0)
                        Click, %cashClickX%, %cashClickY%
                    else if (!RcUiaClick("Поле Оплати", "gridPaymentItems") && cashX != 0)
                        Click, %cashX%, %cashY%
                    Sleep, 300
                }

                SetKeyDelay, 40
                Send, Готівка
                Sleep, 300
                Send, {PgDn}
                Sleep, 300
                Send, {Enter}
                Sleep, 600
                Send, {Tab 2}
                Sleep, 300
                Send, %calcChange%
                Sleep, 300
                Send, {Enter}
                SetKeyDelay, -1
                Sleep, 500
            }
        } else {
            ; --- Звичайне замовлення (без бонусів) ---
            if (clientChange != "" && clientChange >= orderSum)
                calcChange := clientChange
            else if (orderSum > 0)
                calcChange := Ceil(orderSum / 200) * 200
            else if (calcChange < orderSum && orderSum > 0)
                calcChange := Ceil(orderSum / 200) * 200
            FileAppend, % "CASH_RECHECK: orderSum=" . orderSum . " calcChange=" . calcChange . "`n", %A_ScriptDir%\parse_debug.log, UTF-8

            Sleep, 400
            if (!RcUiaClick("Хрестик Опл.", "buttonDeletePaymentItem"))
                Click, %crossX%, %crossY%
            Sleep, 400
            IikoUI_NoChange()
            Sleep, 400
            SetKeyDelay, 40
            Send, Готівка
            Sleep, 300
            Send, {PgDn}
            Sleep, 300
            Send, {Enter}
            Sleep, 600
            Send, {Tab 2}
            Sleep, 300
            Send, %calcChange%
            Sleep, 300
            Send, {Enter}
            SetKeyDelay, -1
            Sleep, 500
        }
    }

    if (RC_GIFTS_ENABLED && (autoPepsi || autoBurger || autoSandwich) && itemX != 0) {
        if (autoBurger) {
            GoSub, NewGiftMacro
            SendInput, %pluBurger%
            matched := 0
            iikoPointClean := Trim(iikoPoint)
            global RcCurrentZoneMapped, RcCurrentKitchen, RcCurrentDeliveryType, lastZoneName
            
            if (RcZonesOk && RcZones.MaxIndex() > 0) {
                if (RcCurrentZoneMapped && RcCurrentKitchen) {
                    matched := (RcKitchenFromIikoPoint(iikoPointClean) == RcCurrentKitchen.Name)
                    FileAppend, % "[" A_Now "] ZONE_MAP: zone=""" lastZoneName """ kitchen=""" RcCurrentKitchen.Name """ type=""" RcCurrentDeliveryType """ iikoPoint=""" iikoPointClean """ match=" (matched ? "true" : "false") "`n", %A_ScriptDir%\siv_debug.log
                } else {
                    for j, _ in RcZones {
                        if (InStr(iikoPointClean, RcZones[j].ZoneName))
                            matched := 1
                        if (InStr(RcZones[j].ZoneName, iikoPointClean))
                            matched := 1
                        if (matched)
                            break
                    }
                }
            }  
            GoSub, FinishGiftMacro
        } else if (autoSandwich) {
            GoSub, NewGiftMacro
            SendInput, %pluSandwich%
            GoSub, FinishGiftMacro
        } else if (autoPepsi) {
            GoSub, NewGiftMacro
            SendInput, %pluPepsi%
            GoSub, FinishGiftMacro
        }
    }

    ; --- Підготовка завдань на пробиття PLU (Гункани + СІВ) ---
    _pluJobs := []
    if (RcFirstOrderGunkanEnabled && autoGunkan && itemX != 0) {
        if (pluGunkan != "" && pluGunkan != "0000")
            RcAddPluJob(_pluJobs, pluGunkan, 1)
    }

    ; Пробиваємо СИВ (Палички та соуси)
    VisRolls := (VisRolls = "") ? 0 : RegExReplace(VisRolls, "[^\d]", "") + 0
    VisNorm := (VisNorm = "") ? 0 : RegExReplace(VisNorm, "[^\d]", "") + 0
    VisEdu := (VisEdu = "") ? 0 : RegExReplace(VisEdu, "[^\d]", "") + 0
    VisUtensils := (VisUtensils = "") ? 0 : RegExReplace(VisUtensils, "[^\d]", "") + 0

    if (VisNorm > 0 || VisEdu > 0 || VisUtensils > 0) {
        ; Розраховуємо соуси як у Roll House
        _soyQty := Floor((VisRolls + 1) / 2)
        _gwQty  := Floor((VisRolls + 3) / 4)
        if (VisRolls == 0) {
            _soyQty := 0
            _gwQty  := 0
        }
        ; Обмежуємо кількість соусів сумою паличок
        _totalSt := VisNorm + VisEdu
        if (_totalSt > 0) {
            _soyQty := (_soyQty > _totalSt) ? _totalSt : _soyQty
            _gwQty  := (_gwQty  > _totalSt) ? _totalSt : _gwQty
        }
        _rcLog := A_ScriptDir "\siv_debug.log"
        FileAppend, % "[" . A_Now . "] SIV_SERIES_START itemX=" . itemX . " norm=" . VisNorm . " edu=" . VisEdu . " utensils=" . VisUtensils . "`n", %_rcLog%
        RcAddPluJob(_pluJobs, pluSticksNorm, VisNorm)
        RcAddPluJob(_pluJobs, pluSticksEdu, VisEdu)
        RcAddPluJob(_pluJobs, pluSoy, _soyQty)
        RcAddPluJob(_pluJobs, pluGinger, _gwQty)
        RcAddPluJob(_pluJobs, pluWasabi, _gwQty)
        RcAddPluJob(_pluJobs, pluFork, VisUtensils)
        RcAddPluJob(_pluJobs, pluKnife, VisUtensils)
    }

    if (_pluJobs.MaxIndex() > 0) {
        _rcLog := A_ScriptDir "\siv_debug.log"
        FileAppend, % "[" . A_Now . "] PUNCH_PLU_SERIES_START total_jobs=" . _pluJobs.MaxIndex() . " gunkan=" . autoGunkan . "`n", %_rcLog%
        RcPunchPluSeries(_pluJobs)
    }


    if (RC_GIFTS_ENABLED && autoMode) {
    ; --- Подарунок: сервер обирає найдорожчий → пробиваємо по PLU (к-сть 1) ---
    Sleep, 500
    giftResp := RhGet("/api/iiko/gift", 15000)
    FileAppend, % "[" . A_Now . "] GIFT resp=" . SubStr(giftResp,1,250) . "`n", %A_ScriptDir%\ahk_debug.log
    giftPlu := ""
    if RegExMatch(giftResp, "gift_plu\x22\s*:\s*\x22(\d+)", gM)
        giftPlu := gM1
    if (giftPlu != "" && itemX != 0)
        PunchGiftPlu(giftPlu)

    ; --- Пакет: якщо в підказках "Потрібно додати ПАКЕТ" → пробити (02901) ---
    if (itemX != 0 && RegExMatch(giftResp, "package\x22\s*:\s*true"))
        PunchGiftPlu("02901")
    }

    MouseMove, %originalMouseX%, %originalMouseY%, 0
    rhPunchBusy := 0
    FileAppend, % "[" . A_Now . "] APPLY_LOCK off`n", %A_ScriptDir%\parse_debug.log
    OpCoord_End(_opEnterToken, "ok", "apply_complete")

    if (RcTimeConflictWarning != "" || RcLastDeliveryMin > 90 || (hasPickup && RcLastDeliveryMin > 40)) {
        _warnTip := (RcTimeConflictWarning != "") ? RcTimeConflictWarning : ("⚠ УВАГА: ЗБІЛЬШЕНИЙ ЧАС (" . RcLastDeliveryMin . " хв)! ОБОВ'ЯЗКОВО ЗАТЕЛЕФОНУЙ КЛІЄНТУ!")
        ToolTip, %_warnTip%, , , 2
        SetTimer, RemoveFinishTip, -8000
        RcPlaySound("warn")
    }
return

; ── ФІНІШ: Подтвердить → Зберегти на точку (Ctrl+Enter). Окремо, безпечно. ──
FinishOrder:
    _opFinishToken := OpCoord_Begin("FinishingOrder", "FinishOrder", "hotkey=Ctrl+Enter")
    GoSub, KcStopDuty          ; ручний фініш (Ctrl+Enter) → дежурство стоп
    FileAppend, % "[" . A_Now . "] FINISH via IikoUI Driver`n", %A_ScriptDir%\ahk_debug.log
    
    ; 1. Подтвердить (UIA + fallback)
    if (!RcUiaClick("Подтвердить (фініш)", "buttonDeliveryConfirmation") && confirmX != 0)
        Click, %confirmX%, %confirmY%
    Sleep, 400
    
    ; 2. Сохранить на точку (UIA + fallback)
    if (!RcUiaClick("Зберегти на точку", "buttonSaveAndClose") && saveX != 0)
        Click, %saveX%, %saveY%
    Sleep, 400
    
    kcPaused := 0
    if (RcTimeConflictWarning != "" || RcLastDeliveryMin > 90 || RcLastDeliveryKind == "FAR" || (hasPickup && RcLastDeliveryMin > 40)) {
        _warnTip := (RcTimeConflictWarning != "") ? RcTimeConflictWarning : ("⚠ УВАГА: ЗБІЛЬШЕНИЙ ЧАС (" . RcLastDeliveryMin . " хв)!`nЗАМОВЛЕННЯ ЗБЕРЕЖЕНО — ОБОВ'ЯЗКОВО ЗАТЕЛЕФОНУЙ КЛІЄНТУ!")
        ToolTip, %_warnTip%, , , 2
        SetTimer, RemoveFinishTip, -8000
        RcPlaySound("warn")
    } else {
        ToolTip, Confirmed + saved (IikoUI Driver).
        SetTimer, RemoveFinishTip, -2000
    }
    OpCoord_End(_opFinishToken, "ok", "finish_complete")
return

RemoveFinishTip:
    ToolTip
    ToolTip, , , , 2
return

; ── Пробити подарунок по PLU (кількість 1, ціна 0) ──
PunchGiftPlu(plu) {
    global itemX, itemY
    Click, %itemX%, %itemY%
    Sleep, 400
    Send, {PgDn}
    Sleep, 300
    Send, {Enter}
    Sleep, 400
    SendInput, %plu%
    Sleep, 400
    Send, {Down}
    Sleep, 250
    Send, {Enter}
    Sleep, 500
}

; ── Концепція самовивозу за точкою з коментаря (1:1). Точку обираємо тією ж назвою. ──
; Підправляти тут, якщо для якоїсь точки назва Точки в iiko ≠ назві Концепції.
PickupConcept(pt) {
    if (pt == "")
        return ""
    p := pt
    StringLower, p, p

    ; ── КИЇВ (5 кухонь) ──
    if (InStr(p, "драгоманов") || InStr(p, "позняк") || InStr(p, "осокорк"))
        return "Київ Драгоманова"
    if (InStr(p, "антонов") || InStr(p, "солом'ян") || InStr(p, "соломян") || InStr(p, "соломен") || InStr(p, "авіаконструктор") || InStr(p, "авиаконструктор") || InStr(p, "чоколів") || InStr(p, "чоколов") || InStr(p, "севастопольськ"))
        return "Київ Антонова"
    if (InStr(p, "нова англія") || InStr(p, "новая англия") || InStr(p, "максимович") || InStr(p, "васильківськ") || InStr(p, "васильковск") || InStr(p, "голосіїв") || InStr(p, "голосеев"))
        return "Київ Нова Англія"
    if (InStr(p, "стрільців") || InStr(p, "стрильц") || InStr(p, "стрельцов") || InStr(p, "січових") || InStr(p, "сечевых") || InStr(p, "лук'янів") || InStr(p, "лукьянов") || InStr(p, "лукянів"))
        return "Київ Стрільців"
    if (InStr(p, "лаврухін") || InStr(p, "лаврухин") || InStr(p, "троєщин") || InStr(p, "троещин") || InStr(p, "деснянськ"))
        return "Київ Лаврухіна"

    ; ── ХАРКІВ (2 кухні) ──
    if (InStr(p, "садови") || InStr(p, "нові дом") || InStr(p, "нови дом") || InStr(p, "новые дом") || InStr(p, "нового дом") || InStr(p, "посад") || RegExMatch(p, "i)\bнд\b"))
        return "Харків Нові Дома"
    if (InStr(p, "конституц") || InStr(p, "ресторан") || InStr(p, "нікольськ") || InStr(p, "никольск") || InStr(p, "короленк"))
        return "РК Харків Конституції Доставка"

    ; ── ЛЬВІВ (єдина кухня) ──
    if (InStr(p, "липа") || InStr(p, "крива липа") || InStr(p, "кривая липа") || InStr(p, "львів") || InStr(p, "львов"))
        return "Львов Липа"

    ; ── ДНІПРО (єдина кухня) ──
    if (InStr(p, "мудрог") || InStr(p, "ярослав") || InStr(p, "авіаторськ") || InStr(p, "авиаторск") || InStr(p, "дніпро") || InStr(p, "днепр"))
        return "Дніпро Мудрого"

    ; ── БІЛА ЦЕРКВА (єдина кухня) ──
    if (InStr(p, "вернадськ") || InStr(p, "біла церква") || InStr(p, "белая церковь") || RegExMatch(p, "i)\bбц\b"))
        return "Біла Церква"

    ; ── ОДЕСА (єдина кухня) ──
    if (InStr(p, "незалежност") || InStr(p, "независимост") || InStr(p, "приморськ") || InStr(p, "котовськ") || InStr(p, "пересипськ") || InStr(p, "одеса") || InStr(p, "одесса") || InStr(p, "поскот"))
        return "Приморська"

    ; ── ІВАНО-ФРАНКІВСЬК (єдина кухня) ──
    if (InStr(p, "фудотека") || InStr(p, "промприлад") || InStr(p, "промприбор") || InStr(p, "перемог") || InStr(p, "побед") || InStr(p, "франківськ") || InStr(p, "франковск") || RegExMatch(p, "i)\bіф\b"))
        return "Франківськ Фудотека"

    ; ── РІВНЕ (єдина кухня) ──
    if (InStr(p, "кулик") || InStr(p, "гудачек") || InStr(p, "макаров") || InStr(p, "екватор") || InStr(p, "экватор") || InStr(p, "рівне") || InStr(p, "ровно"))
        return "Рівне"

    ; ── ВІННИЦЯ (єдина кухня) ──
    if (InStr(p, "600") || InStr(p, "мегамол") || InStr(p, "вінниц") || InStr(p, "винниц"))
        return "Вінниця"

    return ""
}

RcConceptByKitchenName(kitchenName) {
    k := Trim(kitchenName)
    if (k = "Драгоманова")
        return "Київ Драгоманова"
    if (k = "Антонова")
        return "Київ Антонова"
    if (k = "Нова Англія")
        return "Київ Нова Англія"
    if (k = "Лук'янівка" || k = "Лукьяновка" || k = "Стрільців")
        return "Київ Стрільців"
    if (k = "Троєщина" || k = "Троещина" || k = "Лаврухіна")
        return "Київ Лаврухіна"
    if (k = "РЕСТОРАН" || k = "Конституції")
        return "РК Харків Конституції Доставка"
    if (k = "НД" || k = "Нові Дома")
        return "Харків Нові Дома"
    if (k = "Крива Липа" || k = "Липа")
        return "Львов Липа"
    if (k = "Мудрого")
        return "Дніпро Мудрого"
    if (k = "БЦ" || k = "Біла Церква")
        return "Біла Церква"
    if (k = "Приморська")
        return "Приморська"
    if (k = "Фудотека" || k = "Франківськ")
        return "Франківськ Фудотека"
    if (k = "ТРЦ Екватор" || k = "Екватор" || k = "Рівне")
        return "Рівне"
    if (k = "Мегамолл" || k = "Вінниця")
        return "Вінниця"
    return ""
}

NewGiftMacro:
    Click, %itemX%, %itemY%
    Sleep, 400
    Send, {PgDn}
    Sleep, 300
    Send, {Enter}
    Sleep, 400
return

FinishGiftMacro:
    Sleep, 400
    Send, {Down}
    Sleep, 300
    Send, {Enter}
    Sleep, 500
return

RcAddPluJob(ByRef jobs, pluCode, qty) {
    if (qty <= 0 || pluCode = "" || pluCode = "0000")
        return
    jobs.Push({plu: pluCode, qty: qty})
}

RcUiaFind(role, defaultAid := "") {
    global UIA_MAP_CONFIG
    IniRead, mappedAid, %UIA_MAP_CONFIG%, UiaMap, %role%, %A_Space%
    aid := (mappedAid != "" && mappedAid != "ERROR") ? mappedAid : (defaultAid != "" ? defaultAid : role)
    if (aid = "")
        return ""
    iikoWin := IikoDriver_GetWindow()
    if (!iikoWin)
        return ""
    if (SubStr(aid, 1, 5) = "Name=") {
        try return iikoWin.FindFirstBy("Name=" . SubStr(aid, 6))
        catch e0
            return ""
    }
    try el := iikoWin.FindFirstBy("AutomationId=" . aid)
    catch e1
        el := ""
    if (IsObject(el))
        return el
    return IikoDriver_FindElement(aid)
}

RcUiaClick(role, defaultAid := "") {
    element := RcUiaFind(role, defaultAid)
    if (!IsObject(element))
        return 0
    try {
        element.Click()
        return 1
    } catch e {
        return 0
    }
}

RcUiaGetText(role, defaultAid := "") {
    element := RcUiaFind(role, defaultAid)
    if (!IsObject(element))
        return ""
    val := ""
    try val := element.CurrentValue
    catch e1
        val := ""
    if (val = "") {
        try val := element.CurrentValuePattern.Value
        catch e2
            val := ""
    }
    if (val = "") {
        try val := element.CurrentLegacyIAccessible.Value
        catch e3
            val := ""
    }
    if (val = "") {
        try val := element.CurrentName
        catch e4
            val := ""
    }
    return Trim(val)
}

RcUiaFocusOrClick(role, defaultAid := "", fallbackX := 0, fallbackY := 0) {
    el := RcUiaFind(role, defaultAid)
    if (IsObject(el)) {
        try {
            rect := el.CurrentBoundingRectangle
            if (rect.r > rect.l && rect.b > rect.t && rect.l >= 0 && rect.t >= 0) {
                clickX := Round((rect.l + rect.r) / 2)
                clickY := Round((rect.t + rect.b) / 2)
                IikoDriver_ClickScreen(clickX, clickY)
                Sleep, 150
                return 1
            }
        } catch {
        }
        try {
            el.SetFocus()
            Sleep, 100
            return 1
        } catch {
        }
    }
    if (fallbackX > 0 && fallbackX != "ERROR" && fallbackY > 0 && fallbackY != "ERROR") {
        IikoDriver_ClickScreen(fallbackX, fallbackY)
        Sleep, 150
        return 1
    }
    return 0
}

RcHasUiaMap(role) {
    global UIA_MAP_CONFIG
    IniRead, mappedAid, %UIA_MAP_CONFIG%, UiaMap, %role%, %A_Space%
    return mappedAid != "" && mappedAid != "ERROR"
}

RcParseSumValue(str) {
    if (str = "")
        return 0
    clean := StrReplace(str, Chr(160), "")
    clean := StrReplace(clean, " ", "")
    if (RegExMatch(clean, "(\d+(?:[.,]\d+)?)", m)) {
        numStr := StrReplace(m1, ",", ".")
        return Ceil(numStr + 0)
    }
    return 0
}

RcReadCurrentOrderSum() {
    global sumX, sumY
    
    ; 1. Нативний UIA пошук поля labelOrderSum у вікні Syrve (~10-30 мс)
    try {
        el := RcUiaFind("Сума Замовлення", "labelOrderSum")
        if (IsObject(el)) {
            valText := ""
            try valText := el.CurrentName
            if (valText = "") {
                try valText := el.CurrentValue
            }
            if (valText != "") {
                parsed := RcParseSumValue(valText)
                if (parsed > 0)
                    return parsed
            }
        }
    } catch eUia {
    }

    ; 2. Швидкий координаційний фолбек через буфер обміну (якщо UIA не дав значення)
    if (sumX != 0 && sumX != "ERROR") {
        prevClip := ClipboardAll
        Clipboard := ""
        Click, %sumX%, %sumY%
        Sleep, 120
        Send, ^c
        ClipWait, 0.5
        clipVal := Clipboard
        Clipboard := prevClip
        parsed := RcParseSumValue(clipVal)
        if (parsed > 0)
            return parsed
    }

    return 0
}

RcIsStreetOrAddress(text, rawAddress := "") {
    clean := Trim(text)
    if (clean = "")
        return 1

    ; Якщо містить реальні інструкції для кур'єра — це НЕ просто назва вулиці
    if RegExMatch(clean, "i)(*UCP)(?:домофон|під'їзд|подъезд|поверх|этаж|квартир|кв\s*\d|парадн|двер|код\b|шлагбаум|зустрін|встрет|вийду|выйду|консьєрж|ресепшн|охорон|заїзд|вхід|вход|корпус|фасад|ворот|хвіртк|паркан|двір\b|двор\b|орієнтир|ориентир|навпроти|напротив|біля|рядом|зателефону|дзвон|звон|набрати|наберіть|наберите|стука|постуч|не\s+дзвон|не\s+звон|сплять|спят|під\s+двер|пам'?ятник|лікарн|госпітал)")
        return 0

    ; Префікси та суфікси вулиць
    streetPat := "i)(*UCP)(?:\b(?:вул\.?|вулиця|просп\.?|проспект|пров\.?|провулок|шосе|бульв\.?|бульвар|набережна|узвіз|площа|майдан|тупик|проїзд|алея)\b)"
    if RegExMatch(clean, streetPat)
        return 1

    ; Якщо чистий текст (1-4 слова) повністю або частково входить в rawAddress
    if (rawAddress != "") {
        words := StrSplit(clean, " ")
        if (words.MaxIndex() <= 4) {
            for _, w in words {
                wClean := RegExReplace(w, "[^\wа-яіїєґА-ЯІЇЄҐёЁ]", "")
                if (StrLen(wClean) >= 4 && InStr(rawAddress, wClean))
                    return 1
            }
        }
    }

    ; Якщо це маркер ФОП або Самовивіз
    if RegExMatch(clean, "i)(*UCP)^\s*(?:Фоп|ФОП|FOP|Самовивіз|Знижка)")
        return 1

    return 0
}

RcCleanAddressNote(note, rawAddress := "", commentStreet := "") {
    if (note = "")
        return ""

    parts := StrSplit(note, "|")
    cleanParts := []
    for _, part in parts {
        p := Trim(part)
        if (p = "")
            continue

        ; Зрізаємо блок ФОП (наприклад: "Фоп Пруднікова О.А. вул." або "ФОП Богатий П.О.")
        p := RegExReplace(p, "i)(*UCP)\b(?:Фоп|ФОП|FOP)\b[\s\S]*?(?=(?:\||$))", "")
        ; Зрізаємо службові маркери, скобки, тире, Mob/Сайт
        p := RegExReplace(p, "i)(*UCP)\bПост-\d+\b", " ")
        p := RegExReplace(p, "i)(*UCP)(?<![а-яА-ЯіїєґІЇЄҐёЁa-zA-Z])(?:Mob|Сайт)(?![а-яА-ЯіїєґІЇЄҐёЁa-zA-Z])", " ")
        p := RegExReplace(p, "i)(*UCP)!!!ПЕРШЕМОБ", " ")
        p := RegExReplace(p, "-{2,}[^-]+-{2,}|-{2,}", " ")
        ; Зрізаємо коментарі оплати та решти
        p := RegExReplace(p, "i)(*UCP)\b(?:підготувати\s+)?решт[ау]\s*(?:з|с)?\s*\d+\b", " ")
        p := RegExReplace(p, "i)(*UCP)\bсдач[ау]\s*(?:з|с)?\s*\d+\b", " ")
        p := RegExReplace(p, "i)(*UCP)\bбез\s+(?:решт[аи]?|здач[іе]?)\b", " ")
        p := RegExReplace(p, "i)(*UCP)\b(?:Готівкою|Картою|ОПЛАЧЕНО|QR\s*code)\b(?:\s*№\s*\d+)?", " ")
        p := RegExReplace(p, "i)(*UCP)(?:на\s+сайті|на\s+сайте)\s*№?\s*\d*", " ")
        p := RegExReplace(p, "№\s*\d+", " ")
        ; Зрізаємо службові префікси адресного коментаря
        p := RegExReplace(p, "i)(*UCP)(?:Коментар|Комментарий)\s+(?:до?|к)\s*адрес[иу]?:?\s*", " ")
        p := RegExReplace(p, "i)(*UCP)\bдоставка:?\s*", " ")
        p := RegExReplace(p, "i)(*UCP)\bНайближчим\s+часом\b", " ")
        ; Зрізаємо дати та час
        p := RegExReplace(p, "\b\d{4}-\d{2}-\d{2}(?:\s+\d{1,2}:\d{2})?\b", " ")
        p := RegExReplace(p, "(?<!\d)\d{1,2}:\d{2}(?!\d)", " ")
        ; Зрізаємо райони / мікрорайони
        p := RegExReplace(p, "i)(*UCP)\b(?:Тополь|Тополя|Перемога|Победа|Сокіл|Сокол|Парус|Покровський|Комунар|Червоний\s+Камінь|Красный\s+Камень|Лівобережний|Левобережный|Сонячний|Солнечный|Придніпровськ|Приднепровск|Ігрень|Игрень|Північний|Северный|Західний|Западный|12\s*квартал|Мирний|Мирный|Клочко|Калиновський|Калиновский|Діївка|Диевка|Таромське|Таромское|Правий\s+берег|Лівий\s+берег)(?:[\s\-]*\d+)?\b", " ")
        ; Прибираємо залишки маркерів вулиць на початку/кінці
        p := RegExReplace(p, "i)(*UCP)^\s*(?:вул\.?|вулиця|просп\.?|проспект|пров\.?|провулок|буд\.?)\s*", "")
        p := RegExReplace(p, "i)(*UCP)\s*(?:\bвул\.?|вулиця|\bпросп\.?|проспект|\bпров\.?|провулок|\bбуд\.?)\s*$", "")
        p := RegExReplace(p, "\s+", " ")
        p := Trim(p, " `t`r`n,.-–—|")

        if (p = "")
            continue

        ; Якщо частина є просто адресою/вулицею — пропускаємо
        if RcIsStreetOrAddress(p, rawAddress)
            continue

        if (commentStreet != "" && InStr(p, commentStreet)) {
            subClean := Trim(StrReplace(p, commentStreet, ""))
            if (subClean = "" || StrLen(subClean) < 3)
                continue
        }

        ; Дедуплікація частин: якщо нова частина дублює вже збережену або є її підрядком
        pLow := p
        StringLower, pLow, pLow
        isDup := 0
        for idx, existP in cleanParts {
            exLow := existP
            StringLower, exLow, exLow
            if (pLow == exLow) {
                isDup := 1
                break
            } else if (InStr(exLow, pLow)) {
                ; p коротший та чистіший — замінюємо existP на p
                cleanParts[idx] := p
                isDup := 1
                break
            } else if (InStr(pLow, exLow)) {
                ; existP коротший та чистіший — зберігаємо existP
                isDup := 1
                break
            }
        }
        if (!isDup)
            cleanParts.Push(p)
    }

    result := ""
    for _, cp in cleanParts {
        result .= (result != "" ? " | " : "") . cp
    }
    return result
}

RcDetectBonusPayment() {
    grid := RcUiaFind("Поле Оплати", "gridPaymentItems")
    if (!IsObject(grid))
        return {hasBonus: 0, bonusSum: 0, bonusRow: -1, cashRow: -1, hasOnlinePay: 0, onlinePayName: ""}

    res := {hasBonus: 0, bonusSum: 0, bonusRow: -1, cashRow: -1, hasOnlinePay: 0, onlinePayName: ""}

    Loop, 3 {
        rIdx := A_Index - 1
        typeEl := ""
        try typeEl := grid.FindFirstBy("Name=Тип оплаты row " . rIdx)
        if (!IsObject(typeEl))
            try typeEl := grid.FindFirstBy("Name=Тип оплати row " . rIdx)

        typeVal := ""
        if (IsObject(typeEl)) {
            try typeVal := typeEl.CurrentValue
            if (typeVal = "")
                try typeVal := typeEl.CurrentName
        }

        if (typeVal != "") {
            if (RegExMatch(typeVal, "i)бонус|bonus")) {
                res.hasBonus := 1
                res.bonusRow := rIdx
                sumEl := ""
                try sumEl := grid.FindFirstBy("Name=Сумма row " . rIdx)
                if (!IsObject(sumEl))
                    try sumEl := grid.FindFirstBy("Name=Сума row " . rIdx)
                if (IsObject(sumEl)) {
                    sVal := ""
                    try sVal := sumEl.CurrentValue
                    if (sVal = "")
                        try sVal := sumEl.CurrentName
                    res.bonusSum := RcParseSumValue(sVal)
                }
            } else if (RegExMatch(typeVal, "i)готівк|наличн")) {
                res.cashRow := rIdx
            } else if (RegExMatch(typeVal, "i)карт|card|онлайн|online|liqpay|wayforpay|portmone|безгот|безнал|предоплат")) {
                res.hasOnlinePay := 1
                res.onlinePayName := typeVal
            }
        }
    }

    return res
}

RcClickFirstOrderRowUIA() {
    mapped := RcUiaFind("Табл. Страв", "")
    if (IsObject(mapped)) {
        try mappedName := mapped.CurrentName
        catch e0
            mappedName := ""
        if (RegExMatch(mappedName, "^Блюдо row \d+$")) {
            try {
                rect := mapped.CurrentBoundingRectangle
                if (rect.r > rect.l && rect.b > rect.t && rect.l >= 0 && rect.t >= 0) {
                    IikoDriver_ClickScreen(Round((rect.l + rect.r) / 2), Round((rect.t + rect.b) / 2))
                    Sleep, 180
                    return 1
                }
                mapped.Click()
                Sleep, 180
                return 1
            } catch e1 {
            }
        }
    }

    root := IikoDriver_FindElement("treeListItems")
    if (!IsObject(root))
        return 0

    try best := root.FindFirstBy("Name=Блюдо row 1")
    catch e2
        best := ""
    if (!IsObject(best)) {
        try children := root.FindAllBy("TrueCondition")
        catch e3
            children := ""
        if (IsObject(children)) {
            bestRow := 999999
            Loop, % children.MaxIndex() {
                el := children[A_Index]
                try name := el.CurrentName
                catch e4
                    name := ""
                if (RegExMatch(name, "^Блюдо row (\d+)$", rowMatch) && rowMatch1 > 0 && rowMatch1 < bestRow) {
                    best := el
                    bestRow := rowMatch1
                }
            }
        }
    }

    try {
        targetEl := IsObject(best) ? best : root
        rect := targetEl.CurrentBoundingRectangle
        if (rect.r > rect.l && rect.b > rect.t && rect.l >= 0 && rect.t >= 0) {
            IikoDriver_ClickScreen(Round((rect.l + rect.r) / 2), Round((rect.t + rect.b) / 2))
        } else {
            targetEl.Click()
        }
        Sleep, 200
        return 1
    } catch e5 {
        return 0
    }
}

RcFocusOrderItems() {
    global itemX, itemY, rcLogPath
    MouseGetPos, _mx, _my
    if (RcClickFirstOrderRowUIA()) {
        MouseMove, %_mx%, %_my%, 0
        FileAppend, % "[" . A_Now . "] ITEMS_FOCUS uia=1`n", %rcLogPath%
        return 1
    }
    if (itemX = 0 || itemX = "ERROR") {
        FileAppend, % "[" . A_Now . "] ITEMS_FOCUS fail no_item_target`n", %rcLogPath%
        return 0
    }
    Click, %itemX%, %itemY%
    Sleep, 180
    MouseMove, %_mx%, %_my%, 0
    FileAppend, % "[" . A_Now . "] ITEMS_FOCUS fallback=coord itemX=" . itemX . "`n", %rcLogPath%
    return 1
}

RcPunchPluSeries(jobs) {
    global rcLogPath
    if (!IsObject(jobs) || jobs.MaxIndex() = "")
        return 1

    iikoHwnd := IikoDriver_GetIikoHwnd()
    if (iikoHwnd) {
        WinActivate, ahk_id %iikoHwnd%
        WinWaitActive, ahk_id %iikoHwnd%,, 2
        Sleep, 150
    }

    if (!RcFocusOrderItems()) {
        ToolTip, Не вдалося відкрити таблицю страв. СІВ зупинено.
        SetTimer, RcClearOkTip, -2000
        return 0
    }

    Sleep, 300
    Send, {PgDn}
    Sleep, 300
    Send, {Enter}
    Sleep, 450

    Loop, % jobs.MaxIndex() {
        job := jobs[A_Index]
        if (A_Index > 1) {
            Send, {Enter}
            Sleep, 350
        }
        RcPunchPluInOpenEditor(job.plu, job.qty)
        FileAppend, % "[" . A_Now . "] PUNCH_SERIES_JOB plu=" . job.plu . " qty=" . job.qty . "`n", %rcLogPath%
    }
    return 1
}

RcPunchPluInOpenEditor(pluCode, qty) {
    global itemX, itemY, rcLogPath, rhPunchBusy, dutyOn, kcForce, kcStop
    rhPunchBusy := 1
    dutyOn := 0
    kcForce := 0
    kcStop := 1
    SetTimer, KcDutyTick, Off
    SetTimer, KcMonitor, Off
    FileAppend, % "[" . A_Now . "] PUNCH_CALL plu=" . pluCode . " qty=" . qty . "`n", %rcLogPath%
    if (qty <= 0 || pluCode = "" || pluCode = "0000") {
        FileAppend, % "[" . A_Now . "] SKIP bad`n", %rcLogPath%
        return 1
    }

    ; Затримка на готовність інплейс-редактора DevExpress перед набором PLU
    Sleep, 250

    ; Набір PLU через SendEvent із KeyDelay (запобігає втраті символів у DevExpress)
    SetKeyDelay, 45, 25
    SendEvent, %pluCode%
    Sleep, 450
    Send, {Down}
    Sleep, 300
    Send, {Enter}
    Sleep, 450

    ; qty вводимо через SendEvent — DevExpress виділяє поле при вході
    SetKeyDelay, 45, 25
    SendEvent, %qty%
    Sleep, 250

    ; Верифікація: ^a → ^c — читаємо що реально в полі qty
    Send, ^a
    Sleep, 50
    Clipboard := ""
    Send, ^c
    ClipWait, 1.0
    ; iiko показує qty як "4,000" (кома = десятковий роздільник) — беремо тільки цілу частину
    _got := RegExReplace(Clipboard, ",.*$", "")   ; відрізаємо ",000"
    _got := RegExReplace(_got, "[^\d]", "")        ; лишаємо тільки цифри
    FileAppend, % "[" . A_Now . "] VERIFY exp=" . qty . " got=[" . _got . "] raw=[" . Clipboard . "]`n", %rcLogPath%

    if (_got + 0 = qty + 0) {
        RcPlaySound("ok")
        ToolTip, % "✓ OK  PLU:" . pluCode . "  x" . _got, 600, 400, 2
        Send, {Enter}                 ; коміт рядку
        Sleep, 400
        SetTimer, RcClearOkTip, -1200
    } else {
        ToolTip, % "❌ ERR  PLU:" . pluCode . "  exp:" . qty . "  got:" . _got, 600, 400, 2
        Send, {Escape}
        Sleep, 150
        RcPlaySound("err")
        SetTimer, RcClearOkTip, -2500
    }
    return 1
}

; Backward-compatible wrapper for older call sites.
RcPunchByPlu(pluCode, qty) {
    jobs := []
    RcAddPluJob(jobs, pluCode, qty)
    return RcPunchPluSeries(jobs)
}

RcClearOkTip:
    ToolTip, , , , 2
return

CloseSummaAlert:
    if WinExist("Сумма заказа") {
        WinActivate, Сумма заказа
        Sleep, 100
        Send, {Enter}
    }
return

; ========================================================
; ЗАКРИТТЯ ВІКОН
; ========================================================
RollGuiClose:
    Gui, Roll:Destroy
return
RollGuiEscape:
    Gui, Roll:Hide
return

; ── RollHelper: перемкнути бренд назад на Roll House ──
SwitchToRollHouse:
    IniWrite, rollhouse, %A_ScriptDir%\settings.ini, App, Brand
    Run, "%A_AhkPath%" "%A_ScriptDir%\main.ahk"
    ExitApp
return

; ── Птичка в пульті: вибір Roll House → запуск його движка ──
BrandChangeRC:
    GuiControlGet, _bs, Roll:, BrandSel
    if (_bs = 1) {
        IniWrite, rollhouse, %A_ScriptDir%\settings.ini, App, Brand
        Run, "%A_AhkPath%" "%A_ScriptDir%\main.ahk"
        ExitApp
    }
return

RestartRhServer:
    global RH_SERVER_OK

    RH_SERVER_OK := 0
    if WinExist("Rollclub PRO 33.0 ahk_class AutoHotkeyGUI")
        GuiControl, Roll:, RhServerPill, RESTART
    TrayTip, RollClub PRO, 🔄 Перезапускаю сервер iiko-моста..., 2, 1

    RcLaunchServerProcess(1)
    Loop, 20 {
        Sleep, 500
        if (RhPing())
            break
    }

    if (RH_SERVER_OK) {
        if WinExist("Rollclub PRO 33.0 ahk_class AutoHotkeyGUI")
            GuiControl, Roll:, RhServerPill, ONLINE
        TrayTip, RollClub PRO, 🟢 Сервер перезапущено, 2, 1
    } else {
        if WinExist("Rollclub PRO 33.0 ahk_class AutoHotkeyGUI")
            GuiControl, Roll:, RhServerPill, OFFLINE
        TrayTip, RollClub PRO, ⚠️ Сервер не відповідає після рестарту, 4, 2
    }
return



; ═══════════════════════════════════════════════════════════
; ЗОНА НА КАРТІ — авто-визначення по адресі замовлення
; ═══════════════════════════════════════════════════════════

; ── Завантаження KML через діалог вибору файлу ──
; ── Завантаження KML через діалог вибору файлу ──
RcLoadKmlFile:
    global RcZonesOk
    FileSelectFile, _kmlSrc, 3, , Оберіть KML-файл зон доставки, KML-файл (*.kml)
    if (_kmlSrc = "")
        return
    _kmlDst := RcWritableRollclubDataPath("zones.kml")
    FileCopy, %_kmlSrc%, %_kmlDst%, 1
    if (ErrorLevel) {
        MsgBox, 16, Помилка, Не вдалося скопіювати файл.
        return
    }
    RcZonesOk := 0
    RcLoadKml(_kmlDst)
    if (RcZonesOk) {
        _cnt := RcZones.MaxIndex()
        MsgBox, 64, KML завантажено, Завантажено зон: %_cnt%, 2
    } else {
        MsgBox, 16, Помилка KML, Файл скопійовано, але зон не знайдено.`nПеревір формат файлу.
    }
return

; ── Таймер: запускається після показу вікна, оновлює MapSearch ──
RcCheckZone:
    global rawAddress, hasPickup, RcZones, RcZonesOk, detectedCity, RcCurrentKitchen, extractedTimeAuto
    global RcZoneBoundaryWarnMeters, RcLastZoneBoundaryMeters, RcLastZoneUncertain, RcLastGeocodeApprox, RcLastZoneOverlap
    global RcLastZone, RcCurrentZoneMapped, RcCurrentDeliveryType, lastZoneName
    SetTimer, RcCheckZone, Off
    RcKitchenPresent("")
    RcLastZoneBoundaryMeters := -1
    RcLastZoneUncertain := 0
    RcLastGeocodeApprox := 0
    RcLastZoneOverlap := ""
    RcLastZone := ""
    RcCurrentKitchen := ""
    RcCurrentZoneMapped := 0
    RcCurrentDeliveryType := ""
    lastZoneName := ""
    if (!RcRefreshZonesModuleState()) {
        GuiControl, Roll:, MapSearch, Зони: встановіть доповнення
        GuiControl, Roll:, KitchenStatusText,
        return
    }
    if (!Kitchens.MaxIndex())
        GoSub, LoadKitchens
    addr := Trim(rawAddress)
    if (hasPickup) {
        _pTxt := "САМОВИВІЗ" . (pickupPoint != "" ? (": " . pickupPoint) : "")
        GuiControl, Roll:, MapSearch, %_pTxt%
        _pickupKitchen := RcFindKitchenFromPointOrConcept(_curPoint, _curConcept)
        if (!IsObject(_pickupKitchen))
            _pickupKitchen := RcFindKitchenFromText(pickupPoint)
        RcKitchenPresent(_pickupKitchen)
        RhRegColor(hZoneBox, RhB_Green, RhB_White)
        _pickupMin := RcKitchenMinutes("pickup", 40)
        RcApplyTimeEvaluation(_pickupMin, "PICKUP")
        return
    }
    if (addr = "") {
        if (RcApplyPointFallback("Адресу не знайдено"))
            return
        GuiControl, Roll:, MapSearch, Адресу не знайдено
        GuiControl, Roll:, KitchenStatusText, Натисни «Знайти точку» в Syrve і знову ~ (Тільду)
        RhRegColor(hZoneBox, 0xE8E8E8, 0x777777)
        return
    }
    addr := RegExReplace(addr, "i)[,\s]+(эт|поверх|кв|квартира|под|під|п|к|парадна)(?:\.?\s*/\s*(?:офис|офіс))?\.?\s*\d+.*$", "")
    addr := RegExReplace(addr, "i)^\s*(?:м|г)\.?\s+", "")
    if (detectedCity != "")
        addr := RegExReplace(addr, "i)^(Днепр|Дніпро|Харьков|Харків|Одесса|Одеса|Киев|Київ|Львов|Львів|Винница|Вінниця|Рівне|Ровно|Белая Церковь|Біла Церква|Ивано-Франковск|Івано-Франківськ)[,\s]+", "")
    addr := RegExReplace(addr, "i)(^|[,\s])(?:вул(?:иця)?|ул(?:ица)?)\.?\s+", "$1")
    addr := RegExReplace(addr, "i)(^|[,\s])(?:буд(?:инок)?|дом|дім)\.?\s*", "$1")
    addr := RegExReplace(addr, "i)(^|[,\s])(?:просп(?:ект)?|пр(?:оспект)?)\.?\s*", "$1")
    addr := RegExReplace(addr, "i)(^|[,\s])(?:пров(?:улок)?|пер(?:еулок)?)\.?\s*", "$1")
    addr := RegExReplace(addr, "i)(^|[,\s])(?:наб(?:ережна|ережная)?)\.?\s*", "$1")
    addr := RegExReplace(addr, "i)(^|[,\s])(?:пл(?:оща|ощадь)?)\.?\s*", "$1")
    addr := RegExReplace(addr, "i)(^|[,\s])(?:шосе|шоссе)\.?\s*", "$1")
    addr := RegExReplace(addr, "\s*\(.*?\)\s*", " ")
    addr := RegExReplace(addr, "i)Тополь[\-\s]*(\d)", "Тополя-$1")
    addr := RegExReplace(addr, "i)Победа[\-\s]*(\d)", "Перемога-$1")
    addr := RegExReplace(addr, "i)Сокол[\-\s]*(\d)", "Сокіл-$1")
    addr := RegExReplace(addr, "i)Красный Камень", "Червоний Камінь")
    addr := RegExReplace(addr, "i)Коммунар", "Покровський")
    addr := RegExReplace(addr, "i)Левобережный[\-\s]*(\d)", "Лівобережний-$1")
    addr := RegExReplace(addr, "i)Солнечный", "Сонячний")
    addr := RegExReplace(addr, "i)Северный", "Північний")
    addr := RegExReplace(addr, "i)Парус", "Парус")
    addr := Trim(addr)

    ; Show loading state
    GuiControl, Roll:, MapSearch, Шукаємо адресу...
    RhRegColor(hZoneBox, RhB_CardFill, RhB_Text)
    DllCall("InvalidateRect", "Ptr", hZoneBox, "Ptr", 0, "Int", 1)

    if (detectedCity != "") {
        encCity   := RcUriEncode(detectedCity)
        encStreet := RcUriEncode(addr)
        url := "https://nominatim.openstreetmap.org/search?format=json&limit=1&addressdetails=1&countrycodes=ua&city=" . encCity . "&street=" . encStreet
    } else {
        url := "https://nominatim.openstreetmap.org/search?format=json&limit=1&addressdetails=1&countrycodes=ua&q=" . RcUriEncode(addr)
    }
    resp := RcHttpGet(url, 6000)
    if (resp = "") {
        if (RcApplyPointFallback("Мережа недоступна"))
            return
        GuiControl, Roll:, MapSearch, Мережа недоступна
        return
    }
    lat := ""
    lng := ""
    if (!RcTryGeocodeResponse(resp, detectedCity, lat, lng)) {
        fallbackQuery := (detectedCity != "") ? (detectedCity . ", " . addr) : addr
        resp2 := RcHttpGet("https://nominatim.openstreetmap.org/search?format=json&limit=1&addressdetails=1&countrycodes=ua&q=" . RcUriEncode(fallbackQuery), 6000)
        if (!RcTryGeocodeResponse(resp2, detectedCity, lat, lng)) {
            ; Спробуємо фонетичну заміну е <-> и в назві вулиці (наприклад, Симеренка <-> Симиренка)
            _foundVar := 0
            if (InStr(addr, "е") || InStr(addr, "и")) {
                addrVar := InStr(addr, "е") ? RegExReplace(addr, "([а-яіїєґ])е([а-яіїєґ])", "$1и$2") : RegExReplace(addr, "([а-яіїєґ])и([а-яіїєґ])", "$1е$2")
                if (addrVar != "" && addrVar != addr) {
                    if (detectedCity != "") {
                        respVar := RcHttpGet("https://nominatim.openstreetmap.org/search?format=json&limit=1&addressdetails=1&countrycodes=ua&city=" . RcUriEncode(detectedCity) . "&street=" . RcUriEncode(addrVar), 6000)
                        if (!RcTryGeocodeResponse(respVar, detectedCity, lat, lng))
                            respVar := RcHttpGet("https://nominatim.openstreetmap.org/search?format=json&limit=1&addressdetails=1&countrycodes=ua&q=" . RcUriEncode(detectedCity . ", " . addrVar), 6000)
                    } else {
                        respVar := RcHttpGet("https://nominatim.openstreetmap.org/search?format=json&limit=1&addressdetails=1&countrycodes=ua&q=" . RcUriEncode(addrVar), 6000)
                    }
                    if (RcTryGeocodeResponse(respVar, detectedCity, lat, lng)) {
                        resp := respVar
                        _foundVar := 1
                    }
                }
            }
            if (!_foundVar) {
                if (InStr(addr, ",")) {
                    addrNoHouse := Trim(RegExReplace(addr, ",[^,]+$", ""))
                    resp3 := ""
                    if (detectedCity != "") {
                        resp3 := RcHttpGet("https://nominatim.openstreetmap.org/search?format=json&limit=1&addressdetails=1&countrycodes=ua&city=" . RcUriEncode(detectedCity) . "&street=" . RcUriEncode(addrNoHouse), 6000)
                        if (!RcTryGeocodeResponse(resp3, detectedCity, lat, lng))
                            resp3 := RcHttpGet("https://nominatim.openstreetmap.org/search?format=json&limit=1&addressdetails=1&countrycodes=ua&q=" . RcUriEncode(detectedCity . ", " . addrNoHouse), 6000)
                    } else {
                        resp3 := RcHttpGet("https://nominatim.openstreetmap.org/search?format=json&limit=1&addressdetails=1&countrycodes=ua&q=" . RcUriEncode(addrNoHouse), 6000)
                    }
                    if (!RcTryGeocodeResponse(resp3, detectedCity, lat, lng)) {
                        if (RcApplyPointFallback("Адресу не знайдено"))
                            return
                        GuiControl, Roll:, MapSearch, Адресу не знайдено
                        return
                    }
                    resp := resp3
                    RcLastGeocodeApprox := 1
                } else {
                    if (RcApplyPointFallback("Адресу не знайдено"))
                        return
                    GuiControl, Roll:, MapSearch, Адресу не знайдено
                    return
                }
            }
        } else {
            resp := resp2
        }
    }
    kmlPath := RcReadableRollclubDataPath("zones.kml")
    if (!RcZonesOk && FileExist(kmlPath))
        RcLoadKml(kmlPath)
    if (RcZonesOk && RcZones.MaxIndex() > 0) {
        zone := RcFindZone(lng, lat, detectedCity)
        RcLastZoneBoundaryMeters := RcDistanceToZoneBoundaryMeters(lng, lat, zone)
        RcLastZoneOverlap := RcFindOverlappingZone(lng, lat, zone, detectedCity)
        RcLastZoneUncertain := (RcLastGeocodeApprox || RcLastZoneOverlap != "" || (RcLastZoneBoundaryMeters >= 0 && RcLastZoneBoundaryMeters <= RcZoneBoundaryWarnMeters)) ? 1 : 0
        global RcCurrentDeliveryType, RcZoneMap, RcCurrentZoneMapped, lastZoneName
        lastZoneName := zone
        RcCurrentDeliveryType := ""
        RcCurrentZoneMapped := 0
        if (zone != "") {
            kAlertText := ""
            kAlertBeep := 0
            
            mappedKitchName := ""
            if (RcZoneMap.HasKey(zone)) {
                RcCurrentZoneMapped := 1
                RcCurrentDeliveryType := RcZoneMap[zone].Type
                mappedKitchName := RcZoneMap[zone].Kitchen
            } else {
                for _, k in Kitchens {
                    kSearchTerm := (k.KmlKey != "") ? k.KmlKey : k.Name
                    if (InStr(zone, kSearchTerm)) {
                        mappedKitchName := k.Name
                        break
                    }
                }
            }
            for _, k in Kitchens {
                if (k.Name = mappedKitchName) {
                    RcCurrentKitchen := k
                    break
                }
            }
            
            ; 🛡️ ЖОРСТКИЙ БАР'ЄР МІСТА: якщо місто замовлення не співпадає з містом кухні
            if (detectedCity != "" && IsObject(RcCurrentKitchen) && RcCurrentKitchen.City != "" && detectedCity != RcCurrentKitchen.City) {
                FileAppend, % "[" A_Now "] HARD_CITY_MISMATCH orderCity=[" detectedCity "] zone=[" zone "] kitchen=[" RcCurrentKitchen.Name "] kitchenCity=[" RcCurrentKitchen.City "]`n", %A_ScriptDir%\parse_debug.log
                zone := ""
                RcCurrentKitchen := ""
                RcCurrentZoneMapped := 0
                RcCurrentDeliveryType := ""
            }
            
            if (RcCurrentKitchen) {
                k := RcCurrentKitchen
                parts := ""
                if (k.Center != "Стандарт") {
                    parts .= "Центр: " . k.Center
                    kAlertBeep := 1
                }
                if (k.FarZone != "Стандарт") {
                    if (parts != "") parts .= " / "
                    parts .= "Дальня: " . k.FarZone
                    kAlertBeep := 1
                }
                if (k.Pickup != "Стандарт") {
                    if (parts != "") parts .= " / "
                    parts .= "Самовивіз: " . k.Pickup
                    kAlertBeep := 1
                }
                if (k.StopList != "" || k.StopWorkshop != "") {
                    if (parts != "") parts .= "   "
                    parts .= "СТОП: " . k.StopList . (k.StopWorkshop != "" ? " / " . k.StopWorkshop : "")
                    kAlertBeep := 1
                }
                if (k.Remark != "") {
                    if (parts != "") parts .= "   "
                    parts .= k.Remark
                }
                kAlertText := ""
            }
            if (kAlertBeep)
                RcPlaySound("notice")
            result := zone
            if (RcLastZoneUncertain) {
                if (RcLastGeocodeApprox)
                    result := "⚠ Адрес без точного дома: " . zone
                else if (RcLastZoneOverlap != "")
                    result := "⚠ Перетин зон: " . zone . " / " . RcLastZoneOverlap
                else
                    result := "⚠ Межа зон " . Round(RcLastZoneBoundaryMeters) . " м: " . zone
                if (kAlertText != "")
                    kAlertText .= "   "
                kAlertText .= "ПЕРЕВІРТЕ ТОЧКУ В SYRVE"
                FileAppend, % "[" A_Now "] ZONE_UNCERTAIN address=[" addr "] zone=[" zone "] overlap=[" RcLastZoneOverlap "] edge_m=" Round(RcLastZoneBoundaryMeters) " approximate=" RcLastGeocodeApprox "`n", %A_ScriptDir%\parse_debug.log
            }
            RcLastZone := zone
            GuiControl, Roll:, MapSearch, %result%
            mappedZone := RcKitchenFromKmlZone(RcLastZone)
            zType := "STANDARD"
            if (IsObject(mappedZone))
                zType := mappedZone.Type
            _deliveryMin := RcGetEffectiveTime(RcCurrentKitchen.Name, zType, false, cRaw, fRaw, minFar)
            RcLastDeliveryMin := _deliveryMin
            RcLastDeliveryKind := zType
            GuiControl, Roll:, RhCalcDeliveryBtn, % "ДОСТ +" . _deliveryMin
            RcApplyTimeEvaluation(_deliveryMin, zType)
            if (_deliveryMin > 90 || zType == "FAR") {
                _warnTime := "⚠ ЗБІЛЬШЕНИЙ ЧАС (" . _deliveryMin . " хв) — ПОПЕРЕДИТИ КЛІЄНТА!"
                if (kAlertText != "")
                    kAlertText := _warnTime . "   " . kAlertText
                else
                    kAlertText := _warnTime
            }
            if (RcLastZoneUncertain)
                RhRegColor(hZoneBox, RhB_TintAmber, RhB_Text)
            else
                RhRegColor(hZoneBox, RhB_Green, RhB_White)
            DllCall("InvalidateRect", "Ptr", hZoneBox, "Ptr", 0, "Int", 1)
            RcKitchenPresent(RcCurrentKitchen, kAlertText)
        } else {
            RcLastZone := ""
            if (RcApplyPointFallback("Точку не знайдено в зонах"))
                return
            result := "Точку не знайдено в зонах доставки"
            GuiControl, Roll:, MapSearch, %result%
            RhRegColor(hZoneBox, RhB_Red, RhB_White)
            DllCall("InvalidateRect", "Ptr", hZoneBox, "Ptr", 0, "Int", 1)
            GuiControl, Roll:, KitchenStatusText, Натисни «Знайти точку» в Syrve і знову ~ (Тільду)
        }

        ; (звірку точки тепер планує DrawRollclub незалежно від геокодингу)
    } else if (!FileExist(kmlPath)) {
        if (RcApplyPointFallback("Завантажте KML-файл зон"))
            return
        result := "Завантажте KML-файл зон (Налаштування → KML)"
        GuiControl, Roll:, MapSearch, %result%
        RhRegColor(hZoneBox, RhB_TintAmber, RhB_Text)
        DllCall("InvalidateRect", "Ptr", hZoneBox, "Ptr", 0, "Int", 1)
        GuiControl, Roll:, KitchenStatusText, Натисни «Знайти точку» в Syrve і знову ~ (Тільду)
    } else if (!RcZonesOk) {
        if (RcApplyPointFallback("KML: помилка читання"))
            return
        result := "KML: помилка читання"
        GuiControl, Roll:, MapSearch, %result%
        RhRegColor(hZoneBox, RhB_TintAmber, RhB_Text)
        DllCall("InvalidateRect", "Ptr", hZoneBox, "Ptr", 0, "Int", 1)
        GuiControl, Roll:, KitchenStatusText, Натисни «Знайти точку» в Syrve і знову ~ (Тільду)
    } else {
        if (RcApplyPointFallback("Немає зон"))
            return
        result := lat . ", " . lng
        GuiControl, Roll:, MapSearch, %result%
        RhRegColor(hZoneBox, RhB_CardFill, RhB_Text)
        DllCall("InvalidateRect", "Ptr", hZoneBox, "Ptr", 0, "Int", 1)
        GuiControl, Roll:, KitchenStatusText,
    }
return

; === ФОЛБЕК ПО ТОЧЦІ / КОНЦЕПЦІЇ ІЗ SYRVE ===
; Якщо геокодинг адреси не дав результату, підтягує актуальну кухню і всі умови замовлення напряму з Syrve.
RcApplyPointFallback(reasonText := "Адресу не знайдено") {
    global Kitchens, RcCurrentKitchen, hZoneBox, cRaw, fRaw, minFar, extractedTimeAuto, hasPickup
    global RhB_TintAmber, RhB_Red, RhB_White, RhB_Text, RH_SERVER_OK
    
    _curPoint := ""
    _curConcept := ""
    if (RH_SERVER_OK || RhPing()) {
        _idResp := RhGet("/api/iiko/read_identity_fast", 1200)
        if (RegExMatch(_idResp, """point""\s*:\s*""([^""]*)""", _mPt))
            _curPoint := StrReplace(Trim(_mPt1), "\u0022", """")
        if (RegExMatch(_idResp, """concept""\s*:\s*""([^""]*)""", _mCp))
            _curConcept := StrReplace(Trim(_mCp1), "\u0022", """")
    }
    if (_curPoint == "") {
        try _curPoint := RcUiaGetText("Точка (поле для звірки зони)", "lookUpEditDeliveryTerminal")
    }
    if (_curConcept == "") {
        try _curConcept := RcUiaGetText("Концепція (самовивіз)", "restoCompletionConception")
    }
    
    fallbackKitchen := RcFindKitchenFromPointOrConcept(_curPoint, _curConcept)
    
    if (IsObject(fallbackKitchen)) {
        RcCurrentKitchen := fallbackKitchen
        kAlertText := ""
        kAlertBeep := 0
        k := RcCurrentKitchen
        parts := ""
        if (k.Center != "Стандарт") {
            parts .= "Центр: " . k.Center
            kAlertBeep := 1
        }
        if (k.FarZone != "Стандарт") {
            if (parts != "") parts .= " / "
            parts .= "Дальня: " . k.FarZone
            kAlertBeep := 1
        }
        if (k.Pickup != "Стандарт") {
            if (parts != "") parts .= " / "
            parts .= "Самовивіз: " . k.Pickup
            kAlertBeep := 1
        }
        if (k.StopList != "" || k.StopWorkshop != "") {
            if (parts != "") parts .= "   "
            parts .= "СТОП: " . k.StopList . (k.StopWorkshop != "" ? " / " . k.StopWorkshop : "")
            kAlertBeep := 1
        }
        if (k.Remark != "") {
            if (parts != "") parts .= "   "
            parts .= k.Remark
        }
        kAlertText := ""
        
        _deliveryMin := RcGetEffectiveTime(RcCurrentKitchen.Name, "STANDARD", false, cRaw, fRaw, minFar)
        RcLastDeliveryMin := _deliveryMin
        RcLastDeliveryKind := "STANDARD"
        GuiControl, Roll:, RhCalcDeliveryBtn, % "ДОСТ +" . _deliveryMin
        RcApplyTimeEvaluation(_deliveryMin, "STANDARD")
        if (_deliveryMin > 90) {
            _warnTime := "⚠ ЗБІЛЬШЕНИЙ ЧАС (" . _deliveryMin . " хв) — ПОПЕРЕДИТИ КЛІЄНТА!"
            if (kAlertText != "")
                kAlertText := _warnTime . "   " . kAlertText
            else
                kAlertText := _warnTime
        }
            
        result := "⚠ ТОЧКА: " . RcCurrentKitchen.Name . " (перевір адресу)"
        GuiControl, Roll:, MapSearch, %result%
        RcKitchenPresent(RcCurrentKitchen, kAlertText)
        RhRegColor(hZoneBox, RhB_TintAmber, RhB_Text)
        DllCall("InvalidateRect", "Ptr", hZoneBox, "Ptr", 0, "Int", 1)
        RcPlaySound("ok")
        return 1
    }
    
    result := "⚠ " . reasonText . " → «Знайти точку»"
    GuiControl, Roll:, MapSearch, %result%
    GuiControl, Roll:, KitchenStatusText, Натисни «Знайти точку» в Syrve і знову ~ (Тільду)
    RhRegColor(hZoneBox, RhB_Red, RhB_White)
    DllCall("InvalidateRect", "Ptr", hZoneBox, "Ptr", 0, "Int", 1)
    RcPlaySound("warn")
    return 0
}

RcFindKitchenFromPointOrConcept(pointVal, conceptVal) {
    global Kitchens
    if (pointVal == "" && conceptVal == "")
        return ""
    kName := RcKitchenFromIikoPoint(pointVal)
    if (kName == "")
        kName := RcFindKitchenByConcept(conceptVal)
    if (kName == "")
        kName := RcFindKitchenByConcept(pointVal)
    if (kName == "")
        kName := RcKitchenFromIikoPoint(conceptVal)
    if (kName == "") {
        c := PickupConcept(pointVal)
        if (c != "")
            kName := RcFindKitchenByConcept(c)
    }
    if (kName == "") {
        c := PickupConcept(conceptVal)
        if (c != "")
            kName := RcFindKitchenByConcept(c)
    }
    if (kName == "") {
        combined := pointVal . " " . conceptVal
        for _, k in Kitchens {
            if (k.Name != "" && InStr(combined, k.Name)) {
                kName := k.Name
                break
            }
            if (k.KmlKey != "" && InStr(combined, k.KmlKey)) {
                kName := k.Name
                break
            }
        }
    }
    if (kName != "") {
        for _, k in Kitchens {
            if (k.Name == kName)
                return k
        }
    }
    return ""
}

; === RcBlockedStreetHit: чи адреса на перекритій вулиці? Повертає "Вулиця — ділянка" або "". ===
RcBlockedStreetHit(addr) {
    blkFile := A_ScriptDir . "\brands\rollclub\BlockedStreets.txt"
    if !FileExist(blkFile)
        return ""
    FileRead, raw, *P65001 %blkFile%
    if (raw = "")
        return ""

    addrLow  := RcBlkNorm(addr)
    cityGate := ""

    Loop, Parse, raw, `n, `r
    {
        line := Trim(A_LoopField)
        if (line = "")
            continue
        ; місто-гейт: "# МІСТО: Київ" або "[Київ]"
        if RegExMatch(line, "i)^[#;]\s*(?:МІСТО|MICTO|ГОРОД|CITY)\s*[:=]\s*(.+)$", mCity) {
            cityGate := RcBlkNorm(mCity1)
            continue
        }
        if RegExMatch(line, "^\[(.+)\]$", mSec) {
            cityGate := RcBlkNorm(mSec1)
            continue
        }
        c1 := SubStr(line, 1, 1)
        if (c1 = "#" || c1 = ";")
            continue
        ; якщо задано місто — адреса має його містити
        if (cityGate != "" && !InStr(addrLow, cityGate))
            continue

        ; назва вулиці = частина до "(" ; ділянка = у дужках
        segTxt   := ""
        namePart := line
        if RegExMatch(line, "^(.*?)\((.*)\)\s*$", mSeg) {
            namePart := Trim(mSeg1)
            segTxt   := Trim(mSeg2)
        }
        nameNorm := RcBlkNorm(namePart)
        if (nameNorm = "" || StrLen(nameNorm) < 3)
            continue
        if InStr(addrLow, nameNorm) {
            disp := Trim(RegExReplace(namePart, "i)^\s*(?:вул|просп|пров|бульв|пл|наб)\.?\s+", ""))
            if (segTxt != "")
                disp .= " — " . segTxt
            return disp
        }
    }
    return ""
}

; === RcBlkNorm: нижній регістр, прибрати типи вулиць і не-кирилицю, стиснути пробіли. ===
RcBlkNorm(s) {
    StringLower, s, s
    s := RegExReplace(s, "[^Ѐ-ӿ\s]", " ")            ; лишити тільки кирилицю
    s := " " . Trim(RegExReplace(s, "\s+", " ")) . " "
    types := "проспект|провулок|вулиця|бульвар|набережна|проїзд|узвіз|шосе|алея|площа|просп|пров|бульв|вул"
    Loop, Parse, types, |
        s := RegExReplace(s, "i)(?<=\s)" . A_LoopField . "(?=\s)", " ")
    s := Trim(RegExReplace(s, "\s+", " "))
    return s
}

; === RcVerifyPoint: натиснути «Найти точку», прочитати поле «Точка» і звірити з KML-зоною. ===
RcVerifyPoint:
    SetTimer, RcVerifyPoint, Off
    if (!CHECK_POINT_ENABLED || hasPickup || naitiX = 0 || tochkaX = 0 || RcLastZone = "") {
        return
    }
    ToolTip, Звірка доставки: підготовка...
    RcPlaySound("notice")
    
    _prepRes := RhGet("/api/iiko/diagnose_point_prepare", 10000)
    isOk := false
    if (RegExMatch(_prepRes, """ok""\s*:\s*(true|1)", _mOk))
        isOk := true
    sessionId := ""
    if (RegExMatch(_prepRes, """session_id""\s*:\s*""([^""]+)""", mSession))
        sessionId := Trim(mSession1)
        
    if (iikoWinExe != "" && iikoWinExe != "ERROR")
        WinActivate, ahk_exe %iikoWinExe%
    Sleep, 150
    if (!RcUiaClick("Найти точку (кнопка iiko)", "buttonAssignDeliveryTerminal"))
        IikoUI_AssignDeliveryTerminal()
    
    diagSuccess := false
    iikoPoint := ""
    if (isOk && sessionId != "") {
        _diagRes := RhGet("/api/iiko/diagnose_point_collect?session_id=" sessionId, 25000)
        if (RegExMatch(_diagRes, """point""\s*:\s*""([^""]*)""", _mPt)) {
            iikoPoint := Trim(_mPt1)
            diagSuccess := true
        }
    }
    
    if (!diagSuccess) {
        Sleep, 1000
        Loop, 4 {
            if WinExist("Сумма заказа") {
                WinActivate, Сумма заказа
                Sleep, 150
                Send, {Enter}
                Sleep, 300
            } else if WinExist("Внимание") {
                WinActivate, Внимание
                Sleep, 150
                Send, {Enter}
                Sleep, 300
            } else
                break
        }
        Sleep, 600
        Clipboard := ""
        Click, %tochkaX%, %tochkaY%
        Sleep, 250
        Send, {End}
        Sleep, 50
        Send, +{Home}
        Sleep, 50
        Send, ^c
        ClipWait, 0.8
        iikoPoint := Trim(Clipboard)
        Send, {Escape}
    }
    
    mappedZone := RcKitchenFromKmlZone(RcLastZone)
    expectedKey := mappedZone ? mappedZone.Kitchen : ""
    actualKey := RcKitchenFromIikoPoint(iikoPoint)
    
    matched := (expectedKey != "" && expectedKey == actualKey)
    
    logMsg := "DELIVERY_IDENTITY:`nzone=[" RcLastZone "]`nexpected=[" expectedKey "]`npoint=[" iikoPoint "]`nactual=[" actualKey "]`nmatch=" matched "`n`n"
    FileAppend, % logMsg, %A_ScriptDir%\parse_debug.log
    
    if (matched) {
        ToolTip, % "✅ Доставка ОК: " . actualKey
        RcPlaySound("ok")
        SetTimer, RemoveToolTip, -3000
    } else {
        _msg := "⚠ ДОСТАВКА РІЗНИТЬСЯ!`nExpected: " . expectedKey . "`nActual:  " . actualKey
        ToolTip, %_msg%
        RcPlaySound("err")
        SetTimer, RemoveToolTip, -8000
    }
return

RcPickupVerifyPoint:
    SetTimer, RcPickupVerifyPoint, Off
    if (!CHECK_POINT_ENABLED || !hasPickup)
        return
        
    pickKonts := PickupConcept(pickupPoint)
    if (pickKonts = "")
        pickKonts := PickupConcept(workComment)
    if (pickKonts = "" && IsObject(RcCurrentKitchen))
        pickKonts := RcConceptByKitchenName(RcCurrentKitchen.Name)
    expectedKey := RcFindKitchenByConcept(pickKonts)
    
    ToolTip, Перевірка самовивозу...
    
    startMs := A_TickCount
    actualKey := ""
    iikoPoint := ""
    
    Loop {
        elapsed := A_TickCount - startMs
        if (elapsed > 2000)
            break
            
        res := RhGet("/api/iiko/read_identity_fast", 1500)
        if (RegExMatch(res, """point""\s*:\s*""([^""]*)""", mPt)) {
            pt := StrReplace(Trim(mPt1), "\u0022", """")
            pt := StrReplace(pt, "\u005C", "\")
            iikoPoint := pt
            actualKey := RcKitchenFromIikoPoint(pt)
            
            if (actualKey == expectedKey && actualKey != "") {
                break
            }
        }
        Sleep, 100
    }
    
    matched := (expectedKey != "" && expectedKey == actualKey)
    elapsedTotal := A_TickCount - startMs
    
    logMsg := "PICKUP_IDENTITY:`npickupPoint=[" pickupPoint "]`nconcept=[" pickKonts "]`nexpected=[" expectedKey "]`npoint=[" iikoPoint "]`nactual=[" actualKey "]`nmatch=" matched "`nwaitMs=" elapsedTotal "`n`n"
    FileAppend, % logMsg, %A_ScriptDir%\parse_debug.log
    
    if (matched) {
        ToolTip, % "✅ Самовивіз ОК: " . actualKey
        RcPlaySound("ok")
        SetTimer, RemoveToolTip, -3000
    } else {
        _msg := "⚠ САМОВИВІЗ РІЗНИТЬСЯ!`nExpected: " . expectedKey . "`nActual:  " . actualKey . "`n[Точка: " . iikoPoint . "]"
        ToolTip, %_msg%
        RcPlaySound("err")
        SetTimer, RemoveToolTip, -8000
    }
return

RemoveToolTip:
    SetTimer, RemoveToolTip, Off
    ToolTip
return

RcHttpGet(url, timeoutMs := 5000) {
    try {
        whr := ComObjCreate("WinHttp.WinHttpRequest.5.1")
        whr.Open("GET", url, false)
        whr.SetTimeouts(timeoutMs, timeoutMs, timeoutMs, timeoutMs)
        whr.SetRequestHeader("User-Agent", "RollHelper/2.0")
        whr.Send()
        return whr.ResponseText
    } catch {
        return ""
    }
}

RcUriEncode(str) {
    VarSetCapacity(buf, StrPut(str, "UTF-8") * 3 + 1)
    StrPut(str, &buf, "UTF-8")
    out := ""
    Loop {
        byte := NumGet(buf, A_Index - 1, "UChar")
        if (!byte)
            break
        ch := Chr(byte)
        out .= RegExMatch(ch, "[A-Za-z0-9\-_.~]") ? ch : Format("%{:02X}", byte)
    }
    return out
}

RcLoadZoneMap() {
    global RcZoneMap
    RcZoneMap := {}
    mapPath := RcReadableRollclubDataPath("zones_map.ini")
    if (!FileExist(mapPath))
        return
    IniRead, SectionNames, %mapPath%
    Loop, Parse, SectionNames, `n
    {
        sec := Trim(A_LoopField)
        if (sec = "")
            continue
        IniRead, n, %mapPath%, %sec%, Name
        IniRead, k, %mapPath%, %sec%, Kitchen
        IniRead, t, %mapPath%, %sec%, Type
        if (n != "" && n != "ERROR") {
            normN := RcNormalizeZoneName(n)
            normK := Trim(k)
            normT := Trim(t)
            RcZoneMap[normN] := {Kitchen: normK, Type: normT}
            if (normN != n)
                RcZoneMap[n] := {Kitchen: normK, Type: normT}
        }
    }
}

RcKitchenFromIikoPoint(point) {
    if (point == "" || point == "Ролл Клаб КЦ: Ролл Клаб КЦ")
        return ""
    if InStr(point, "РК Харків Конституції")
        return "РЕСТОРАН"
    if InStr(point, "РК Харків Нові Дома")
        return "НД"
    if InStr(point, "Одеса Приморська")
        return "Приморська"
    if InStr(point, "РК Дніпро Мудрого")
        return "Мудрого"
    if InStr(point, "РК Київ Антонова")
        return "Антонова"
    if InStr(point, "РК Київ Драгоманова")
        return "Драгоманова"
    if (InStr(point, "Нова Англія") || InStr(point, "Новая Англия") || InStr(point, "Максимовича"))
        return "Нова Англія"
    if InStr(point, "РК Київ Стрільців")
        return "Лук'янівка"
    if InStr(point, "РК Київ Лаврухіна")
        return "Троєщина"
    if InStr(point, "Крива Липа")
        return "Крива Липа"
    if InStr(point, "Біла Церква")
        return "БЦ"
    if InStr(point, "РК Франківськ")
        return "Фудотека"
    if InStr(point, "РК Рівне")
        return "ТРЦ Екватор"
    if InStr(point, "РК Вінниця Мегамолл")
        return "Мегамолл"
    return ""
}

RcLoadKml(kmlPath) {
    global RcZones, RcZonesOk
    RcZones   := []
    RcZonesOk := 0
    xml := ComObjCreate("MSXML2.DOMDocument.6.0")
    xml.async := false
    xml.setProperty("SelectionLanguage", "XPath")
    if (!xml.load(kmlPath))
        return
    placemarks := xml.selectNodes("//*[local-name()='Placemark']")   ; ігнор namespace KML
    Loop % placemarks.length {
        pm := placemarks.item(A_Index - 1)
        nameNode := pm.selectSingleNode(".//*[local-name()='name']")
        zoneName := (nameNode) ? RcNormalizeZoneName(nameNode.text) : ("Зона " A_Index)
        coordNode := pm.selectSingleNode(".//*[local-name()='coordinates']")
        if (!coordNode)
            continue
        coordText := Trim(coordNode.text)
        coords := []
        cTextFixed := RegExReplace(coordText, "[\r\n\t]+", " ")
        Loop, Parse, cTextFixed, %A_Space%
        {
            lf := Trim(A_LoopField)
            if (lf = "")
                continue
            parts := StrSplit(lf, ",")
            if (parts.MaxIndex() >= 2)
                coords.Push([parts[1]+0, parts[2]+0])
        }
        if (coords.MaxIndex() >= 3)
            RcZones.Push({name: zoneName, coords: coords})
    }
    RcZonesOk := (RcZones.MaxIndex() > 0) ? 1 : 0
}

RcInPolygon(lng, lat, coords) {
    inside := 0
    n := coords.MaxIndex()
    j := n
    Loop % n {
        i  := A_Index
        xi := coords[i][1], yi := coords[i][2]
        xj := coords[j][1], yj := coords[j][2]
        if ((yi > lat) != (yj > lat))
            if (lng < (xj - xi) * (lat - yi) / (yj - yi) + xi)
                inside := !inside
        j := i
    }
    return inside
}

RcTryGeocodeResponse(resp, expectedCity, ByRef lat, ByRef lng) {
    if (resp = "")
        return 0
    if (!RegExMatch(resp, """lat"":""([^""]+)""", mLat) || !RegExMatch(resp, """lon"":""([^""]+)""", mLon))
        return 0
    if (expectedCity != "" && !RcGeocodeResponseHasCity(resp, expectedCity))
        return 0
    lat := mLat1 + 0
    lng := mLon1 + 0
    displayName := ""
    if (RegExMatch(resp, """display_name"":""([^""]*)""", mDisplay))
        displayName := mDisplay1
    FileAppend, % "[" A_Now "] GEOCODE city=[" expectedCity "] result=[" displayName "] lat=" lat " lon=" lng "`n", %A_ScriptDir%\parse_debug.log
    return 1
}

RcGeocodeResponseHasCity(resp, city) {
    if (resp = "" || city = "")
        return 0

    StringLower, needle, city
    needle := Trim(needle)
    aliases := needle
    if (needle = "днепр" || needle = "дніпро")
        aliases := "днепр|дніпро"
    else if (needle = "харьков" || needle = "харків")
        aliases := "харьков|харків"
    else if (needle = "одесса" || needle = "одеса")
        aliases := "одесса|одеса"
    else if (needle = "киев" || needle = "київ")
        aliases := "киев|київ"
    else if (needle = "львов" || needle = "львів")
        aliases := "львов|львів"
    else if (needle = "винница" || needle = "вінниця")
        aliases := "винница|вінниця"
    else if (needle = "ровно" || needle = "рівне")
        aliases := "ровно|рівне"
    else if (needle = "ивано-франковск" || needle = "івано-франківськ" || needle = "франківськ")
        aliases := "ивано-франковск|івано-франківськ|франківськ|іф"
    else if (needle = "белая церковь" || needle = "біла церква")
        aliases := "белая церковь|біла церква"

    ; 1. Перевірка структурованого поля адреси з Nominatim (address.city / town / village)
    if RegExMatch(resp, "i)""(?:city|town|village|municipality)""\s*:\s*""([^""]+)""", mCity) {
        StringLower, actualCity, mCity1
        actualCity := Trim(actualCity)
        Loop, Parse, aliases, |
        {
            if (A_LoopField = actualCity || InStr(actualCity, A_LoopField))
                return 1
        }
        ; Якщо Nominatim явно повернув інше місто (наприклад, "Біла Церква" замість "Київ") — відхиляємо
        return 0
    }

    ; 2. Перевірка display_name із захистом від назв областей:
    ; "Київська область" НЕ повинна зараховуватися як місто "Київ"!
    ; "Дніпропетровська область" НЕ повинна зараховуватися як "Дніпро"!
    StringLower, haystack, resp
    haystack := RegExReplace(haystack, "i)[а-яіїєґё\w\-]+(?:ська|цька|зька|ская|цкая|зкая)\s+(?:область|обл|район|р\-н|громада)\b", " ")
    haystack := RegExReplace(haystack, "i)[а-яіїєґё\w\-]+\s+(?:область|обл|район|р\-н|громада)\b", " ")

    Loop, Parse, aliases, |
    {
        pat := "i)(?<![а-яіїєґё\w\-])" . A_LoopField . "(?![а-яіїєґё\w\-])"
        if RegExMatch(haystack, pat)
            return 1
    }
    return 0
}

RcDistanceToSegmentMeters(lng, lat, lng1, lat1, lng2, lat2) {
    rad := 0.0174532925199433
    scaleX := 111320 * Cos(lat * rad)
    scaleY := 110540
    ax := (lng1 - lng) * scaleX
    ay := (lat1 - lat) * scaleY
    bx := (lng2 - lng) * scaleX
    by := (lat2 - lat) * scaleY
    dx := bx - ax
    dy := by - ay
    denom := dx * dx + dy * dy
    if (denom <= 0)
        return Sqrt(ax * ax + ay * ay)
    t := -(ax * dx + ay * dy) / denom
    if (t < 0)
        t := 0
    else if (t > 1)
        t := 1
    px := ax + t * dx
    py := ay + t * dy
    return Sqrt(px * px + py * py)
}

RcDistanceToZoneBoundaryMeters(lng, lat, zoneName) {
    global RcZones
    if (zoneName = "")
        return -1
    for _, zone in RcZones {
        if (zone.name != zoneName)
            continue
        coords := zone.coords
        n := coords.MaxIndex()
        if (n < 2)
            return -1
        best := -1
        j := n
        Loop % n {
            i := A_Index
            dist := RcDistanceToSegmentMeters(lng, lat, coords[j][1], coords[j][2], coords[i][1], coords[i][2])
            if (best < 0 || dist < best)
                best := dist
            j := i
        }
        return best
    }
    return -1
}

RcFindOverlappingZone(lng, lat, selectedZoneName, filterCity := "") {
    global RcZones, RcZoneMap, Kitchens
    for _, zone in RcZones {
        if (zone.name = selectedZoneName)
            continue
        if RcInPolygon(lng, lat, zone.coords) {
            if (filterCity != "") {
                zKitch := ""
                if (IsObject(RcZoneMap) && RcZoneMap.HasKey(zone.name))
                    zKitch := RcZoneMap[zone.name].Kitchen
                if (zKitch = "") {
                    for _, k in Kitchens {
                        kSearch := (k.KmlKey != "") ? k.KmlKey : k.Name
                        if (InStr(zone.name, kSearch)) {
                            zKitch := k.Name
                            break
                        }
                    }
                }
                if (zKitch != "") {
                    zCity := ""
                    for _, k in Kitchens {
                        if (k.Name = zKitch) {
                            zCity := k.City
                            break
                        }
                    }
                    if (zCity != "" && zCity != filterCity)
                        continue
                }
            }
            return zone.name
        }
    }
    return ""
}

RcFindZone(lng, lat, filterCity := "") {
    global RcZones, RcZoneMap, Kitchens
    for i, z in RcZones {
        if RcInPolygon(lng, lat, z.coords) {
            if (filterCity != "") {
                zKitch := ""
                if (IsObject(RcZoneMap) && RcZoneMap.HasKey(z.name))
                    zKitch := RcZoneMap[z.name].Kitchen
                if (zKitch = "") {
                    for _, k in Kitchens {
                        kSearch := (k.KmlKey != "") ? k.KmlKey : k.Name
                        if (InStr(z.name, kSearch)) {
                            zKitch := k.Name
                            break
                        }
                    }
                }
                if (zKitch != "") {
                    zCity := ""
                    for _, k in Kitchens {
                        if (k.Name = zKitch) {
                            zCity := k.City
                            break
                        }
                    }
                    if (zCity != "" && zCity != filterCity)
                        continue
                }
            }
            return z.name
        }
    }
    return ""
}

; ── RollHelper: HTTP до сервера iiko-моста ──
RhKillDuplicateInstances() {
    global RhSingleInstanceMutex

    currentPid := DllCall("GetCurrentProcessId", "UInt")
    thisScript := A_ScriptFullPath
    logPath := A_ScriptDir "\siv_debug.log"

    try wmi := ComObjGet("winmgmts:")
    catch {
        RhSingleInstanceMutex := DllCall("CreateMutex", "Ptr", 0, "Int", 0, "Str", "Global\RollHelper_RollClub_Engine_AHK_V1", "Ptr")
        if (RhSingleInstanceMutex && A_LastError = 183) {
            TrayTip, RollClub PRO, ⚠️ АНК Roll Club вже запущено. Другу копію не відкриваю., 4, 2
            ExitApp
        }
        return
    }

    FileAppend, % "[" A_Now "] RhKillDuplicateInstances enter pid=" currentPid "`n", %logPath%
    killedAny := 0
    try {
        for proc in wmi.ExecQuery("Select ProcessId, CommandLine, Name from Win32_Process where Name like 'AutoHotkey%'") {
            try {
                pid := proc.ProcessId + 0
                cmd := proc.CommandLine . ""
                if (pid && pid != currentPid && InStr(cmd, thisScript)) {
                    FileAppend, %A_Now% DUPLICATE_AHK_CLOSE pid=%pid% cmd=%cmd%`n, %logPath%
                    Process, Close, %pid%
                    Process, WaitClose, %pid%, 2
                    killedAny := 1
                }
            }
        }
    }

    Sleep, 150
    Loop, 15 {
        RhSingleInstanceMutex := DllCall("CreateMutex", "Ptr", 0, "Int", 0, "Str", "Global\RollHelper_RollClub_Engine_AHK_V1", "Ptr")
        _err := A_LastError
        if (RhSingleInstanceMutex && _err != 183)
            break
        if (RhSingleInstanceMutex)
            DllCall("CloseHandle", "Ptr", RhSingleInstanceMutex)
        Sleep, 100
    }
    FileAppend, % "[" A_Now "] RhKillDuplicateInstances mutex=" RhSingleInstanceMutex " err=" _err "`n", %logPath%
    if (RhSingleInstanceMutex && _err = 183 && !killedAny) {
        TrayTip, RollClub PRO, ⚠️ АНК Roll Club вже запущено. Другу копію не відкриваю., 4, 2
        ExitApp
    }
}

RhGet(endpoint, recvMs := 3000) {
    global RH_SERVER
    try {
        whr := ComObjCreate("WinHttp.WinHttpRequest.5.1")
        whr.Open("GET", RH_SERVER . endpoint, false)
        whr.SetProxy(1)   ; HTTPREQUEST_PROXYSETTING_DIRECT — мимо будь-якого проксі (лікує залишок mitmproxy)
        whr.SetTimeouts(1500, 1500, recvMs, recvMs)
        whr.Send()
        return whr.ResponseText
    }
    return ""
}

RhPing() {
    global RH_SERVER_OK
    resp := RhGet("/ping", 1200)
    RH_SERVER_OK := (resp != "") ? 1 : 0
    return RH_SERVER_OK
}

OpenWebPult:
    _wpUrl := "http://127.0.0.1:5000/pult?brand=rollclub"
    Run, msedge.exe --app=%_wpUrl% --window-size=384,780, , UseErrorLevel
    if (ErrorLevel)
        Run, %_wpUrl%
return


; ========================================================
; THEME ENGINE
; ========================================================
RhApplyTheme() {
    global uiTheme
    global RhFontName, RhC_BG, RhC_Panel, RhC_Header, RhC_Header2, RhC_HeaderText, RhC_HeaderSub, RhC_Neon, RhC_Text, RhC_Muted, RhC_Subtle, RhC_Soft, RhC_SoftText
    global RhC_Card, RhC_Shadow, RhC_BlueSoft, RhC_TealSoft, RhC_GreenSoft, RhC_OrangeSoft, RhC_RedSoft, RhC_StatusBar
    global RhB_Accent, RhB_Neon, RhB_Apply, RhB_ButtonOff, RhB_Cash, RhB_Card, RhB_Gift, RhB_Siv, RhB_Text, RhB_Muted, RhB_White, RhB_Header, RhB_SettingsGear
    global RhB_Blue, RhB_Teal, RhB_Green, RhB_Orange, RhB_Red, RhB_CardFill, RhB_StatusSoft
    global RhB_Chip, RhB_TintGreen, RhB_TintAmber, RhB_TintRed, RhB_GiftGunkan, RhB_GiftPepsi, RhB_GiftBurger, RhB_GiftSandwich

    RhFontName := "Segoe UI"

    if (uiTheme = "dark") {
        RhC_BG := "070B14"
        RhC_Panel := "111827"
        RhC_Header := "09111F"
        RhC_Header2 := "102A38"
        RhC_HeaderText := "EAF2FF"
        RhC_HeaderSub := "7DD3FC"
        RhC_Neon := "22D3EE"
        RhC_Text := "EAF2FF"
        RhC_Muted := "A7B0C2"
        RhC_Subtle := "060A12"
        RhC_Soft := "102A38"
        RhC_SoftText := "7DD3FC"
        RhC_Card := "111827"
        RhC_Shadow := "050814"
        RhC_BlueSoft := "0B1B35"
        RhC_TealSoft := "07313A"
        RhC_GreenSoft := "092B22"
        RhC_OrangeSoft := "3A2107"
        RhC_RedSoft := "3A1010"
        RhC_StatusBar := "0C1422"

        RhB_Accent := 0x4AA316
        RhB_Neon := 0xEED322
        RhB_Apply := 0x5EC522
        RhB_ButtonOff := 0x554133
        RhB_Cash := 0x1673F9
        RhB_Card := 0xEB6325
        RhB_Gift := 0x9948EC
        RhB_Siv := 0xA6B814
        RhB_Text := 0xFFF2EA
        RhB_Muted := 0xC2B0A7
        RhB_White := 0xFFFFFF
        RhB_Header := 0x1F1109
        RhB_SettingsGear := 0xEED322
        RhB_Blue := 0xEB6325
        RhB_Teal := 0xA6B814
        RhB_Green := 0x5EC522
        RhB_Orange := 0x1673F9
        RhB_Red := 0x4444EF
        RhB_CardFill := 0x271811
        RhB_StatusSoft := 0x22140C

        RhB_Chip         := 0x2A2A2A
        RhB_TintGreen    := 0x143A1E
        RhB_TintAmber    := 0x0C2A3A
        RhB_TintRed      := 0x101040
        RhB_GiftGunkan   := 0x2A1840
        RhB_GiftPepsi    := 0x2A2418
        RhB_GiftBurger   := 0x102840
        RhB_GiftSandwich := 0x183040
    } else {
        RhC_BG := "F5F6F8"
        RhC_Panel := "FFFFFF"
        RhC_Header := "FFFFFF"
        RhC_Header2 := "F5F6F8"
        RhC_HeaderText := "1F1F1F"
        RhC_HeaderSub := "6B6B6B"
        RhC_Neon := "2563EB"
        RhC_Text := "1F1F1F"
        RhC_Muted := "6B6B6B"
        RhC_Subtle := "F5F6F8"
        RhC_Soft := "E5E7EB"
        RhC_SoftText := "374151"
        RhC_Card := "FFFFFF"
        RhC_Shadow := "E5E7EB"
        RhC_BlueSoft := "EEF2FF"
        RhC_TealSoft := "F5F6F8"
        RhC_GreenSoft := "F5F6F8"
        RhC_OrangeSoft := "F5F6F8"
        RhC_RedSoft := "FEF2F2"
        RhC_StatusBar := "F5F6F8"

        RhB_Accent := 0xEB6325
        RhB_Neon := 0xEB6325
        RhB_Apply := 0xEB6325
        RhB_ButtonOff := 0xFFFFFF
        RhB_Cash := 0xEB6325
        RhB_Card := 0xEB6325
        RhB_Gift := 0xEB6325
        RhB_Siv := 0xEB6325
        RhB_Text := 0x1F1F1F
        RhB_Muted := 0x6B6B6B
        RhB_White := 0xFFFFFF
        RhB_Header := 0xFFFFFF
        RhB_SettingsGear := 0xEB6325
        RhB_Blue := 0xEB6325
        RhB_Teal := 0xEB6325
        RhB_Green := 0x4AA316
        RhB_Orange := 0xEB6325
        RhB_Red := 0x2626DC
        RhB_CardFill := 0xFFFFFF
        RhB_StatusSoft := 0xF8F6F5

        ; --- сигнальні tint-кольори (BGR; відображаються як #RRGGBB) ---
        RhB_Chip         := 0xECE9E8   ; #E8E9EC  нейтральна кнопка (не активна)
        RhB_TintGreen    := 0xE1F0D9   ; #D9F0E1  стан OK
        RhB_TintAmber    := 0xD0EFFC   ; #FCEFD0  увага
        RhB_TintRed      := 0xD5D9FA   ; #FAD9D5  критично
        RhB_GiftGunkan   := 0xFBE7ED   ; #EDE7FB  фіолет
        RhB_GiftPepsi    := 0xF4ECE4   ; #E4ECF4  холодний
        RhB_GiftBurger   := 0xD2E7FC   ; #FCE7D2  оранж
        RhB_GiftSandwich := 0xCCF1FB   ; #FBF1CC  жовтий
    }
}


RhRegColor(hwnd, bg, tx) {
    global RhStaticColors
    RhStaticColors[hwnd] := {bg: bg, tx: tx}
}

RhRepaintRollPult:
    RhForceRepaintRollPult()
    SetTimer, RhRepaintRollPultLate1, -80
    SetTimer, RhRepaintRollPultLate2, -220
return

RhRepaintRollPultLate1:
    RhForceRepaintRollPult()
return

RhRepaintRollPultLate2:
    RhForceRepaintRollPult()
return

RhForceRepaintRollPult() {
    global RollHwnd, RhStaticColors
    if (!RollHwnd)
        return
    for hwnd, _ in RhStaticColors {
        DllCall("user32\InvalidateRect", "Ptr", hwnd, "Ptr", 0, "Int", 1)
        DllCall("user32\UpdateWindow", "Ptr", hwnd)
    }
    ; RDW_INVALIDATE|RDW_ERASE|RDW_ALLCHILDREN|RDW_UPDATENOW = 0x185
    DllCall("user32\RedrawWindow", "Ptr", RollHwnd, "Ptr", 0, "Ptr", 0, "UInt", 0x185)
}

WM_CTLCOLORSTATIC(wParam, lParam) {
    global RhStaticColors, RhStaticBrush
    if (lParam < 0)
        lParam += 0x100000000      ; 32-бітний AHK віддає hwnd зі знаком → нормалізуємо
    if (!RhStaticColors.HasKey(lParam))
        return
    o := RhStaticColors[lParam]
    DllCall("gdi32\SetTextColor", "Ptr", wParam, "UInt", o.tx)
    DllCall("gdi32\SetBkColor",   "Ptr", wParam, "UInt", o.bg)
    if (!RhStaticBrush.HasKey(o.bg))
        RhStaticBrush[o.bg] := DllCall("gdi32\CreateSolidBrush", "UInt", o.bg, "Ptr")
    return RhStaticBrush[o.bg]
}

; --- ПРОВЕРКА СЕРВЕРНОЙ ДИАГНОСТИКИ ТОЧКИ ---
^F12::
RcDiagnosePointTest:
    if (naitiX = 0 || naitiY = 0) {
        ToolTip, % "Спочатку проскануй замовлення, щоб знайти кнопку 'Найти точку'."
        SetTimer, RemoveToolTip, -3000
        return
    }
    ToolTip, PREPARE: отримання базового стану...
    
    _prepRes := RhGet("/api/iiko/diagnose_point_prepare", 10000)
    FileAppend, % "[" A_Now "] PREPARE: " _prepRes "`n", %A_ScriptDir%\siv_debug.log
    
    isOk := false
    if (RegExMatch(_prepRes, """ok""\s*:\s*(true|1)", _mOk)) {
        isOk := true
    }
    
    sessionId := ""
    if (RegExMatch(_prepRes, """session_id""\s*:\s*""([^""]+)""", mSession)) {
        sessionId := Trim(mSession1)
    }
    
    if (!isOk || sessionId = "") {
        ToolTip, PREPARE ERROR — клік скасовано
        SetTimer, RemoveToolTip, -3000
        return
    }
    
    if (iikoWinExe != "" && iikoWinExe != "ERROR")
        WinActivate, ahk_exe %iikoWinExe%
    Sleep, 150
    ToolTip, CLICK: Натискаю "Найти точку"...
    if (!RcUiaClick("Найти точку (кнопка iiko)", "buttonAssignDeliveryTerminal"))
        Click, %naitiX%, %naitiY%
    
    ToolTip, COLLECT: Очікування popup та читання Точки...
    _diagRes := RhGet("/api/iiko/diagnose_point_collect?session_id=" sessionId, 25000)
    FileAppend, % "[" A_Now "] COLLECT: " _diagRes "`n", %A_ScriptDir%\siv_debug.log
    
    pointStr := "N/A"
    pointBeforeStr := "N/A"
    popupsCount := 0
    elapsedMs := 0
    compReason := "N/A"
    
    if (RegExMatch(_diagRes, """point""\s*:\s*""([^""]*)""", _matchPt))
        pointStr := Trim(_matchPt1)
    if (RegExMatch(_diagRes, """point_before""\s*:\s*""([^""]*)""", _matchPb))
        pointBeforeStr := Trim(_matchPb1)
    if (RegExMatch(_diagRes, """popups_handled""\s*:\s*(\d+)", _matchC))
        popupsCount := _matchC1
    if (RegExMatch(_diagRes, """elapsed_ms""\s*:\s*([\d\.]+)", _matchT))
        elapsedMs := Round(_matchT1)
    if (RegExMatch(_diagRes, """completion_reason""\s*:\s*""([^""]+)""", _matchR))
        compReason := Trim(_matchR1)
        
    if (InStr(_diagRes, "unknown_popup")) {
        ToolTip, % "Увага! Невідомий popup! Див. лог.`nЧас: " elapsedMs " ms"
    } else {
        ToolTip, % "Точка: " pointStr "`nБуло: " pointBeforeStr "`nPopup: " popupsCount "`nПричина: " compReason "`nЧас: " elapsedMs " ms"
    }
    SetTimer, RemoveToolTip, -5000
return
; --------------------------------------------

RcFindKitchenByConcept(concept) {
    if (concept = "Київ Драгоманова")
        return "Драгоманова"
    if (concept = "Київ Антонова")
        return "Антонова"
    if (concept = "Київ Нова Англія")
        return "Нова Англія"
    if (concept = "Київ Стрільців")
        return "Лук'янівка"
    if (concept = "Київ Лаврухіна")
        return "Троєщина"
    if (concept = "РК Харків Конституції Доставка")
        return "РЕСТОРАН"
    if (concept = "Харків Нові Дома")
        return "НД"
    if (concept = "Львов Липа")
        return "Крива Липа"
    if (concept = "Дніпро Мудрого")
        return "Мудрого"
    if (concept = "Біла Церква")
        return "БЦ"
    if (concept = "Приморська")
        return "Приморська"
    if (concept = "Франківськ Фудотека")
        return "Фудотека"
    if (concept = "Рівне")
        return "ТРЦ Екватор"
    if (concept = "Вінниця")
        return "Мегамолл"
    return ""
}


; === Identity Gatherer ===
    ToolTip, Читання ідентифікаторів...
    res := RhGet("/api/iiko/read_identity_fast")
    FileAppend, % "[" A_Now "] IDENTITY_RAW: " res "`n", %A_ScriptDir%\iiko_identity.log, UTF-8
    RegExMatch(res, """concept""\s*:\s*""([^""]*)""", mC)
    RegExMatch(res, """point""\s*:\s*""([^""]*)""", mP)
    conceptVal := Trim(mC1)
    pointVal := Trim(mP1)
    
    ToolTip, % "Concept: " conceptVal "`nPoint: " pointVal
    SetTimer, RemoveToolTip, -3000
    
    logLine := "[" A_Now "] Concept: [" conceptVal "] Point: [" pointVal "]`n"
    FileAppend, %logLine%, %A_ScriptDir%\iiko_identity.log, UTF-8
return

; ========================================================
;  WINAPI SCANNER — Roll Club
; ========================================================
RcUiaTargetCatalog() {
    targets := []
    targets.Push({role: "Коментар", label: "Основний коментар", x: "CommX", y: "CommY"})
    targets.Push({role: "Карта Клієнта", label: "Карта клієнта", x: "CardX", y: "CardY"})
    targets.Push({role: "Кухня", label: "Коментар кухні", x: "InfoX", y: "InfoY"})
    targets.Push({role: "Адреса", label: "Примітка кур'єру", x: "AddrX", y: "AddrY"})
    targets.Push({role: "Час", label: "Час замовлення", x: "TimeX", y: "TimeY"})
    targets.Push({role: "Табл. Страв", label: "Перша страва (PLU)", x: "ItemX", y: "ItemY"})
    targets.Push({role: "Хрестик Опл.", label: "Видалити оплату", x: "CrossX", y: "CrossY"})
    targets.Push({role: "Поле Оплати", label: "Тип оплати", x: "CashX", y: "CashY"})
    targets.Push({role: "Сума Замовлення", label: "Сума замовлення", x: "SumX", y: "SumY"})
    targets.Push({role: "Поле читання адреси", label: "Адреса замовлення", x: "AdrReadX", y: "AdrReadY"})
    targets.Push({role: "Концепція (самовивіз)", label: "Концепція самовивозу", x: "KontsX", y: "KontsY"})
    targets.Push({role: "Подтвердить (фініш)", label: "Підтвердити", x: "ConfirmX", y: "ConfirmY"})
    targets.Push({role: "Зберегти на точку", label: "Зберегти на точку", x: "SaveX", y: "SaveY"})
    targets.Push({role: "Найти точку (кнопка iiko)", label: "Знайти точку", x: "NaitiX", y: "NaitiY"})
    targets.Push({role: "Точка (поле для звірки зони)", label: "Поле «Точка»", x: "TochkaX", y: "TochkaY"})
    if (Module_IsEnabled("duty")) {
        targets.Push({role: "Поле Поиск (КЦ)", label: "Ctrl+F4: Пошук доставок", x: "PoiskX", y: "PoiskY"})
        targets.Push({role: "1-й рядок списку", label: "Ctrl+F4: Перший рядок", x: "RowX", y: "RowY"})
    }
    return targets
}

RcUiaCoordLabel(target) {
    global ConfigPath
    if (target.HasKey("zone")) {
        IniRead, x1, %ConfigPath%, WaitZone, X1, 0
        IniRead, y1, %ConfigPath%, WaitZone, Y1, 0
        IniRead, x2, %ConfigPath%, WaitZone, X2, 0
        IniRead, y2, %ConfigPath%, WaitZone, Y2, 0
        if (x1 = 0 && y1 = 0 && x2 = 0 && y2 = 0)
            return "—"
        return x1 . "," . y1 . "→" . x2 . "," . y2
    }

    IniRead, xVal, %ConfigPath%, Targets, % target.x, 0
    IniRead, yVal, %ConfigPath%, Targets, % target.y, 0
    if (xVal = 0 && yVal = 0)
        return "—"
    return xVal . "," . yVal
}

RcUiaSelectorIsRisky(selector) {
    selector := Trim(selector)
    if (selector = "")
        return 0
    if RegExMatch(selector, "^\d+$")
        return 1
    return selector = "Name=Элемент редактирования"
        || selector = "Name=поле"
        || selector = "Name=Edit"
}

RcUiaNameIsMeaningful(name) {
    name := Trim(name)
    if (name = "")
        return 0
    return name != "Элемент редактирования"
        && name != "поле"
        && name != "Edit"
}

RcBuildUiaSelector(automationId, elementName) {
    automationId := Trim(automationId)
    elementName := Trim(elementName)
    if (automationId != "" && !RegExMatch(automationId, "^\d+$"))
        return automationId
    if RcUiaNameIsMeaningful(elementName)
        return "Name=" . elementName
    return ""
}

RcKnownUiaSelector(role) {
    if (role = "Коментар")
        return "memoEditDeliveryComment"
    if (role = "Карта Клієнта")
        return "textEditCustomerCardNumber"
    if (role = "Інформація про клієнта" || role = "Коментар клієнта" || role = "Клієнт")
        return "memoEditCustomerComment"
    if (role = "Кухня")
        return "memoEditCustomerComment"
    if (role = "Адреса")
        return "memoEditDeliveryAddressComment"
    if (role = "Час")
        return "timeEditDeliveryTime"
    if (role = "Табл. Страв")
        return "treeListItems"
    if (role = "Хрестик Опл.")
        return "buttonDeletePaymentItem"
    if (role = "Поле Оплати")
        return "gridPaymentItems"
    if (role = "Сума Замовлення")
        return "labelOrderSum"
    if (role = "Поле читання адреси")
        return "gridLookUpEditStreetAddress"
    if (role = "Концепція (самовивіз)")
        return "restoCompletionConception"
    if (role = "Подтвердить (фініш)")
        return "buttonDeliveryConfirmation"
    if (role = "Зберегти на точку")
        return "buttonSaveAndClose"
    if (role = "Найти точку (кнопка iiko)")
        return "buttonAssignDeliveryTerminal"
    if (role = "Точка (поле для звірки зони)")
        return "lookUpEditDeliveryTerminal"
    return ""
}

RcSeedKnownUiaMap(configPath, force := 0) {
    changed := 0
    catalog := RcUiaTargetCatalog()
    for _, target in catalog {
        role := target.role
        selector := RcKnownUiaSelector(role)
        if (selector = "")
            continue
        IniRead, current, %configPath%, UiaMap, %role%, %A_Space%
        if (current = "ERROR")
            current := ""
        if (force || current = "" || RcUiaSelectorIsRisky(current)) {
            IniDelete, %configPath%, UiaHidden, %role%
            IniWrite, %selector%, %configPath%, UiaMap, %role%
            changed++
        }
    }
    return changed
}

LoadUiaMapToListView:
    RcSelectedUiaRow := 0
    Gui, Settings:Default
    Gui, ListView, UiaListView
    LV_Delete()
    _seenUiaRoles := {}
    _catalog := RcUiaTargetCatalog()
    for _idx, _target in _catalog
    {
        _role := _target.role
        IniRead, _hidden, %UIA_MAP_CONFIG%, UiaHidden, %_role%, 0
        if (_hidden = 1)
            continue
        IniRead, _savedId, %UIA_MAP_CONFIG%, UiaMap, %_role%, %A_Space%
        if (_savedId = "ERROR")
            _savedId := ""
        _coordLabel := RcUiaCoordLabel(_target)
        _label := _target.HasKey("label") ? _target.label : _role
        if RcUiaSelectorIsRisky(_savedId)
            _label := "⚠ " . _label
        LV_Add("", _label, _savedId, _coordLabel, _role)
        _seenUiaRoles[_role] := 1
    }
    IniRead, _uiaKeys, %UIA_MAP_CONFIG%, UiaMap
    if (_uiaKeys = "" || _uiaKeys = "ERROR")
        return
    Loop, Parse, _uiaKeys, `n, `r
    {
        if (A_LoopField = "")
            continue
        _pair := StrSplit(A_LoopField, "=", "", 2)
        if (_pair.Length() < 2)
            continue
        _name := Trim(_pair[1])
        _id := Trim(_pair[2])
        IniRead, _hidden, %UIA_MAP_CONFIG%, UiaHidden, %_name%, 0
        if (_name != "" && _id != "" && !_seenUiaRoles.HasKey(_name) && _hidden != 1) {
            _extraLabel := RcUiaSelectorIsRisky(_id) ? "⚠ " . _name : _name
            LV_Add("", _extraLabel, _id, "інше", _name)
        }
    }
return

RcLaunchServerProcess(forceRestart := 0) {
    _packageRoot := A_ScriptDir . "\.."
    _serverDir := _packageRoot . "\server"
    _serverApp := _serverDir . "\app.py"
    _embeddedPython := _packageRoot . "\runtime\python\pythonw.exe"
    _packageRestart := _packageRoot . "\restart_rollclub_server.bat"
    _developmentStart := _serverDir . "\start.bat"

    if (forceRestart && FileExist(_packageRestart)) {
        Run, %ComSpec% /c ""%_packageRestart%"", %_packageRoot%, Hide
        return 1
    }

    if (!forceRestart && FileExist(_embeddedPython) && FileExist(_serverApp)) {
        Run, "%_embeddedPython%" "%_serverApp%", %_serverDir%, Hide
        return 1
    }

    if FileExist(_developmentStart) {
        Run, %ComSpec% /c ""%_developmentStart%"", %_serverDir%, Hide
        return 1
    }

    TrayTip, RollClub, Не знайдено файли локального сервера., 4, 2
    return 0
}

UiaListClick:
    Gui, Settings:Default
    Gui, ListView, UiaListView
    _selectedRow := LV_GetNext(0, "S")
    if (!_selectedRow)
        _selectedRow := LV_GetNext(0, "F")
    if (_selectedRow)
        RcSelectedUiaRow := _selectedRow
    if (A_GuiEvent = "DoubleClick")
        GoSub, LaunchScanner
return

DeleteSelectedUiaBinding:
    _row := RcGetSelectedUiaRow()
    if (!_row) {
        MsgBox, 48, WinAPI Сканер, Спочатку виберіть елемент у списку.
        return
    }
    LV_GetText(_delName, _row, 1)
    LV_GetText(_delValue, _row, 2)
    LV_GetText(_delRole, _row, 4)
    if (_delRole = "")
        _delRole := _delName
    Gui, Settings:+OwnDialogs +Disabled
    if (_delValue != "")
        _deleteText := "Видалити прив'язку та прибрати елемент зі списку?`n`nЕлемент: " . _delName . "`nID: " . _delValue
    else
        _deleteText := "У цього елемента ще немає WinAPI-прив'язки.`nПрибрати його зі списку?`n`nЕлемент: " . _delName
    MsgBox, 292, Видалення WinAPI елемента, %_deleteText%
    Gui, Settings:-Disabled
    WinActivate, ahk_id %SettingsHwnd%
    IfMsgBox, No
        return
    IniDelete, %UIA_MAP_CONFIG%, UiaMap, %_delRole%
    IniWrite, 1, %UIA_MAP_CONFIG%, UiaHidden, %_delRole%
    IniRead, _remainingUiaMap, %UIA_MAP_CONFIG%, UiaMap
    if (_remainingUiaMap = "" || _remainingUiaMap = "ERROR")
        IniDelete, %UIA_MAP_CONFIG%, UiaMap
    GoSub, LoadUiaMapToListView
    FileAppend, % "[" . A_Now . "] UIA_MAP_DELETE role=" . _delRole . " value=" . _delValue . "`n", %A_ScriptDir%\ahk_debug.log
    MsgBox, 64, Видалено, Елемент "%_delName%" прибрано зі списку.
return

RestoreHiddenUiaTargets:
    IniDelete, %UIA_MAP_CONFIG%, UiaHidden
    GoSub, LoadUiaMapToListView
    MsgBox, 64, WinAPI Сканер, Приховані елементи повернуто до списку.
return

AutoDiscoverUiaTargets:
    _autoMapped := RcSeedKnownUiaMap(UIA_MAP_CONFIG, 1)
    GoSub, LoadUiaMapToListView
    MsgBox, 64, WinAPI Сканер, Збережено стабільні WinAPI-прив'язки: %_autoMapped%.`n`nРучний вибір потрібен лише для динамічних комірок, у яких Syrve не має постійного AutomationId.
return

LaunchScanner:
    _row := RcGetSelectedUiaRow()
    if (!_row) {
        MsgBox, 48, WinAPI Сканер, Спочатку виберіть старий приціл у списку, який потрібно замінити.
        return
    }
    LV_GetText(_targetName, _row, 1)
    LV_GetText(_targetRole, _row, 4)
    if (_targetRole = "")
        _targetRole := _targetName
    LV_GetText(_oldValue, _row, 2)
    if (_targetRole = "") {
        MsgBox, 48, WinAPI Сканер, Не вдалося прочитати роль вибраного рядка.
        return
    }
    _knownSelector := RcKnownUiaSelector(_targetRole)
    if (_knownSelector != "") {
        IniDelete, %UIA_MAP_CONFIG%, UiaHidden, %_targetRole%
        IniWrite, %_knownSelector%, %UIA_MAP_CONFIG%, UiaMap, %_targetRole%
        MsgBox, 64, Збережено, Елемент "%_targetName%" прив'язаний через стабільний WinAPI ID.`n`n%_knownSelector%
        GoSub, LoadUiaMapToListView
        return
    }
    Gui, Settings:Hide
    Sleep, 200
    MsgBox, 4160, WinAPI Сканер, Замінюємо роль:`n%_targetRole%`n`nНаведіть курсор на потрібний елемент у Syrve та натисніть ліву кнопку миші.
    KeyWait, LButton, Down
    MouseGetPos, _mx, _my, _mHwnd
    try {
        _uia := UIA_Interface()
        _root := ""
        if (_mHwnd)
            try _root := _uia.ElementFromHandle(_mHwnd)
        if (_root)
            _el := _uia.SmallestElementFromPoint(_mx, _my, true, _root)
        else
            _el := _uia.SmallestElementFromPoint(_mx, _my)
        _aId := ""
        _aName := ""
        try _aId := _el.CurrentAutomationId
        try _aName := _el.CurrentName
        _saveVal := RcBuildUiaSelector(_aId, _aName)
        if (_saveVal = "") {
            MsgBox, 48, Нестабільний елемент, Цей елемент має лише тимчасовий числовий ID або загальну назву.`n`nНе відкривайте поле на редагування. Клікніть саму комірку або кнопку Syrve.`n`nСтара координатна прив'язка залишилася без змін.
            GoSub, OpenSettings
            return
        }
        IniDelete, %UIA_MAP_CONFIG%, UiaHidden, %_targetRole%
        IniWrite, %_saveVal%, %UIA_MAP_CONFIG%, UiaMap, %_targetRole%
        MsgBox, 64, Збережено, Елемент "%_targetName%" тепер прив'язаний через WinAPI.`n`n%_saveVal%
    } catch _ex {
        MsgBox, 48, Помилка UIA, Не вдалося зчитати елемент:`n%_ex%
    }
    GoSub, OpenSettings
return

RcGetSelectedUiaRow() {
    global RcSelectedUiaRow

    Gui, Settings:Default
    Gui, ListView, UiaListView
    _row := LV_GetNext(0, "S")
    if (_row)
        return _row

    _row := LV_GetNext(0, "F")
    if (_row)
        return _row

    if (!RcSelectedUiaRow)
        return 0

    _role := ""
    LV_GetText(_role, RcSelectedUiaRow, 1)
    return _role != "" ? RcSelectedUiaRow : 0
}

RcStopLegacyDutyProcess() {
    DetectHiddenWindows, On
    WinGet, _dutyWindows, List, rollclub_duty.ahk ahk_class AutoHotkey
    Loop, %_dutyWindows%
    {
        _dutyHwnd := _dutyWindows%A_Index%
        WinClose, ahk_id %_dutyHwnd%
        WinWaitClose, ahk_id %_dutyHwnd%,, 1
        if WinExist("ahk_id " . _dutyHwnd)
        {
            WinGet, _dutyPid, PID, ahk_id %_dutyHwnd%
            if (_dutyPid)
                Process, Close, %_dutyPid%
        }
    }
    DetectHiddenWindows, Off
}
