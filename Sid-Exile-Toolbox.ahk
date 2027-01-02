#Requires AutoHotkey v2.0
#Warn VarUnset, Off
#Warn Unreachable, Off
#SingleInstance Force
InstallKeybdHook()
InstallMouseHook()
; #MaxHotkeysPerInterval 400 (v2 uses A_MaxHotkeysPerInterval)
; SetBatchLines -1 (removed in v2)
; ListLines, Off (removed in v2)
ProcessSetPriority("High")
SetKeyDelay(0)
SetMouseDelay(-1)
SetDefaultMouseSpeed(0)
SetWinDelay(0)
SetControlDelay(0)
CoordMode("Mouse", "Screen")
CoordMode("Pixel", "Screen")
SetTitleMatchMode(3)
SetWorkingDir(A_ScriptDir)

if A_IsCompiled {
    try {
        if !DirExist(A_ScriptDir . "\ui")
            DirCreate(A_ScriptDir . "\ui")
        FileInstall("ui\ui.html", "ui\ui.html", 1)
        FileInstall("ui\ui.css", "ui\ui.css", 1)
        FileInstall("ui\ui.js", "ui\ui.js", 1)
        FileInstall("ui\bootstrap.min.css", "ui\bootstrap.min.css", 1)
        FileInstall("ui\bootstrap.min.js", "ui\bootstrap.min.js", 1)
    }
    try {
        if !DirExist(A_ScriptDir . "\Lib\64bit")
            DirCreate(A_ScriptDir . "\Lib\64bit")
        if !FileExist(A_ScriptDir . "\Lib\64bit\WebView2Loader.dll")
            FileInstall("Lib\64bit\WebView2Loader.dll", "Lib\64bit\WebView2Loader.dll", 1)
    }
    SetTimer(ExtractBundledAssets, -150)
}

#Include Lib\WebViewToo.ahk
#Include Lib\BundledAssets.ahk

class AhkDispatch {
    static InvokeTarget(funcName, args*) {
        global mainWv
        fn := %funcName%
        if (fn.MaxParams = 0 && !fn.IsVariadic)
            return fn()
        return fn(mainWv, args*)
    }
    __Get(Name, Params) {
        return ((n, args*) => AhkDispatch.InvokeTarget(n, args*)).Bind(Name)
    }
}

class WinBridge {
    static InvokeAction(actionName, args*) {
        global mainWv
        switch actionName {
            case "Minimize":
                mainWv.Minimize()
            case "Maximize":
                if DllCall("IsZoomed", "Ptr", mainWv.Hwnd)
                    mainWv.Restore()
                else
                    mainWv.Maximize()
            case "Close":
                mainWv.Hide()
            case "DragTitleBar":
                StartMainWindowDrag()
        }
    }
    __Get(Name, Params) {
        return ((n, args*) => WinBridge.InvokeAction(n, args*)).Bind(Name)
    }
}

StartMainWindowDrag() {
    global mainWv, mainDragActive, mainDragStartMx, mainDragStartMy, mainDragStartWx, mainDragStartWy
    if (!IsObject(mainWv) || !mainWv.Hwnd)
        return
    if ((DllCall("GetAsyncKeyState", "Int", 0x01, "Short") & 0x8000) = 0)
        return
    DllCall("ReleaseCapture")
    if (DllCall("IsZoomed", "Ptr", mainWv.Hwnd))
        return
    GetRawCursorPos(&mainDragStartMx, &mainDragStartMy)
    rc := Buffer(16, 0)
    if (!DllCall("GetWindowRect", "Ptr", mainWv.Hwnd, "Ptr", rc))
        return
    mainDragStartWx := NumGet(rc, 0, "Int")
    mainDragStartWy := NumGet(rc, 4, "Int")
    mainDragActive := true
    SetTimer(PollMainWindowDragTimer, 12)
}

PollMainWindowDragTimer(*) {
    global mainWv, mainDragActive, mainDragStartMx, mainDragStartMy, mainDragStartWx, mainDragStartWy
    if (!mainDragActive || !IsObject(mainWv) || !mainWv.Hwnd || (DllCall("GetAsyncKeyState", "Int", 0x01, "Short") & 0x8000) = 0) {
        mainDragActive := false
        SetTimer(PollMainWindowDragTimer, 0)
        return
    }
    GetRawCursorPos(&curMx, &curMy)
    nx := mainDragStartWx + (curMx - mainDragStartMx)
    ny := mainDragStartWy + (curMy - mainDragStartMy)
    DllCall("SetWindowPos", "Ptr", mainWv.Hwnd, "Ptr", 0, "Int", nx, "Int", ny, "Int", 0, "Int", 0, "UInt", 0x0015)
}

wvDllPath := FileExist(A_ScriptDir . "\Lib\64bit\WebView2Loader.dll") ? (A_ScriptDir . "\Lib\64bit\WebView2Loader.dll") :
    (A_ScriptDir . "\WebView2Loader.dll")
global mainWv := WebViewGui("+Resize -Caption -DPIScale", "Sid 流亡工具箱 - 菜單設置", , { DllPath: wvDllPath, DataDir: A_Temp .
    "\SidExileToolbox_WV2" })
mainWv.OnEvent("Close", (*) => (mainWv.Hide(), 1))
mainWv.Control.wv.AddHostObjectToScript("ahk", AhkDispatch())
mainWv.Control.wv.AddHostObjectToScript("winCtrl", WinBridge())

; 改為直接載入由 FileInstall 解壓縮至本地目錄的 ui\ui.html
WebViewLoadLocal(mainWv, "ui\ui.html")
try mainWv.Control.NavigationCompleted((*) => ApplyWebViewZoom(GetEffectiveUiScalePct()))

WebViewLoadLocal(wvInstance, fileName) {
    url := "file:///" . StrReplace(A_ScriptDir, "\", "/") . "/" . StrReplace(fileName, "\", "/")
    wvInstance.Navigate(url)
}

WebCallJS(funcName, args*) {
    global mainWv
    if (funcName = "syncDataFromAHK" && args.Length = 0) {
        if (!IsObject(mainWv) || !mainWv.Hwnd || !DllCall("IsWindowVisible", "Ptr", mainWv.Hwnd))
            return
    }
    jsArgs := ""
    for idx, arg in args {
        if (idx > 1)
            jsArgs .= ", "
        if (arg is Number)
            jsArgs .= arg
        else {
            esc := StrReplace(String(arg), "\", "\\")
            esc := StrReplace(esc, '"', '\"')
            esc := StrReplace(esc, "`n", "\n")
            esc := StrReplace(esc, "`r", "\r")
            jsArgs .= '"' . esc . '"'
        }
    }
    try mainWv.ExecuteScriptAsync(funcName . "(" . jsArgs . ")")
}

; === 腳本最上方（自動執行段） ===
GroupAdd("PoEGames", "Path of Exile")
GroupAdd("PoEGames", "Path of Exile 2")
GroupAdd("PoEGames", "ahk_class POEWindowClass")
GroupAdd("PoE2Win", "Path of Exile 2")
GroupAdd("DualWins", "ahk_group PoEGames")
GroupAdd("DualWins", "ahk_id " . mainWv.hWnd)

activeGameProfile := "PoE1"
WASD模式 := 0
藏身處自動暫停循環 := 1
靜默啟動 := 0
狀態HUD顯示模式 := "icon_text"
介面縮放比例 := "auto"

; v2 動態變數預先宣告（供 %var% 索引讀寫）
顏色1_X := "", 顏色1_Y := "", 顏色1_C := ""
顏色2_X := "", 顏色2_Y := "", 顏色2_C := ""
顏色3_X := "", 顏色3_Y := "", 顏色3_C := ""
顏色4_X := "", 顏色4_Y := "", 顏色4_C := ""
顏色5_X := "", 顏色5_Y := "", 顏色5_C := ""
顏色6_X := "", 顏色6_Y := "", 顏色6_C := ""
顏色7_X := "", 顏色7_Y := "", 顏色7_C := ""
顏色8_X := "", 顏色8_Y := "", 顏色8_C := ""
顏色9_X := "", 顏色9_Y := "", 顏色9_C := ""
藥劑持續時間1 := "Off", 藥劑持續時間2 := "Off", 藥劑持續時間3 := "Off", 藥劑持續時間4 := "Off", 藥劑持續時間5 := "Off"
循環技能1 := "Off", 循環技能2 := "Off", 循環技能3 := "Off"
循環技能時間1 := "off", 循環技能時間2 := "off", 循環技能時間3 := "off"
洗詞目標_X := 0, 洗詞目標_Y := 0, 洗詞改造_X := 0, 洗詞改造_Y := 0, 洗詞增幅_X := 0, 洗詞增幅_Y := 0
洗詞蛻變_X := 0, 洗詞蛻變_Y := 0, 洗詞重鑄_X := 0, 洗詞重鑄_Y := 0, 洗詞混沌_X := 0, 洗詞混沌_Y := 0
洗詞點金_X := 0, 洗詞點金_Y := 0, 洗詞瓦爾_X := 0, 洗詞瓦爾_Y := 0, 洗詞工匠_X := 0, 洗詞工匠_Y := 0
洗詞連結_X := 0, 洗詞連結_Y := 0, 洗詞幻色_X := 0, 洗詞幻色_Y := 0
PoE2拆解_X := 0, PoE2拆解_Y := 0, PoE2重鑄鈕_X := 0, PoE2重鑄鈕_Y := 0, PoE2重鑄果_X := 0, PoE2重鑄果_Y := 0
PoE2蛻變_X := 0, PoE2蛻變_Y := 0, PoE2增幅_X := 0, PoE2增幅_Y := 0, PoE2點金_X := 0, PoE2點金_Y := 0
PoE2富豪_X := 0, PoE2富豪_Y := 0, PoE2崇高_X := 0, PoE2崇高_Y := 0, PoE2瓦爾_X := 0, PoE2瓦爾_Y := 0
PoE2點金崇高滿詞 := 0
清包掃描容許值 := 14
藥劑冷卻防呆 := 1
快捷鍵_F1 := "F1", 快捷鍵_F2 := "F2", 快捷鍵_F3 := "F3", 快捷鍵_F6 := "F6", 快捷鍵_F7 := "F7"
快捷鍵_OpenUI := "F10", 快捷鍵_Space := "Space", 快捷鍵_Insert := "Insert", 快捷鍵_End := "End"
快捷鍵_Inspect := "F4", 快捷鍵_Poe2Craft := "F6", 快捷鍵_Poe2Salvage := "F5", 快捷鍵_Poe2Reforge := "F8", 快捷鍵_RegexBar := "^+f"
快速交易提醒 := "開啟", 命運卡兌換模式 := "單次兌換模式"
activeDynSkillKeys := Map()
Toolbutton := 0, autoCraftActive := false, heldDetonateKey := ""
開始時間 := "", 右鍵開始時間 := ""
捕捉模式 := 0, 捕捉類型 := "", 捕捉代號 := 0
timedFlaskActiveFlags := [0, 0, 0, 0, 0], safeZoneSavedFlaskFlags := []
RegexBarGui := ""
regexBarVisible := false
regexBarX := -1
regexBarY := -1
regexPresets := []
skillHudSlots := []
skillHudEndTick := [0, 0, 0]
skillHudStartTick := [0, 0, 0]
skillHudWasReady := [true, true, true]
skillHudNotReadyStreak := [0, 0, 0]
skillHudReadyStreak := [0, 0, 0]
skillHudLastSfxTick := [0, 0, 0]
skillHudGuis := ["", "", ""]
skillHudTxtCtrls := ["", "", ""]
skillHudLastRenderKey := ["", "", ""]
statusHudScaleDirty := true
globalSfxMute := 0
skillHudPngCache := Map()
skillHudAlphaAttrs := []
skillHudGdipToken := 0
skillHudSize := 54
skillHudEnabled := 1
skillHudDragMode := false
skillHudDraggingSlot := 0
skillHudTestSlot := 0
skillHudTestEndTick := 0
狀態HUD_X := 12
狀態HUD_Y := 12
lowHpAlertEnabled := 0
lowHpAlertX := 0
lowHpAlertY := 0
lowHpAlertC := ""
lowHpAlertVisual := 1
lowHpAlertTol := 24
lowHpSafeZoneMute := 1
lowHpAlertSfx := ""
lowHpAlertVol := 75
lowHpAlertInterval := 1500
lowHpMissCount := 0
lowHpLastSfxTick := 0
lowHpTestEndTick := 0
lowHpBorderGuis := []
lowHpBorderVisible := false

LoadActiveProfileSettings()
讀取討價還價定位()
讀取洗詞設置()
讀取PoE2設置()
讀取介面設定()
讀取自動回復內容()
讀取自訂快捷鍵()
註冊動態熱鍵()
註冊動態連段熱鍵()
ApplyWebViewZoom(GetEffectiveUiScalePct())
InitStatusHud()
SetTimer(UpdateStatusHudTimer, 200)
SetTimer(CheckGameProfileTimer, 500)
SetTimer(MonitorClientLogTimer, 1000)
if (!A_IsAdmin)
    SetTimer(CheckPoEElevationTimer, 2000)
OnExit(OnToolboxExit)

;[寫入預設值]------------------------------------------------------------------------------------------------------

previewOverlayActive := false
previewRestoreUI := false
pendingPartyInviteId := ""
pendingPartyInviteTick := 0
pendingExitApp := false
lastMatchedCraftRule := ""
StatusHudTextHwnd := 0
ToastNormalGui := ""
ToastNormalTextCtrl := ""
ToastNormalLastH := 0
ToastAlertGui := ""
ToastAlertTextCtrl := ""
CaptureBannerGui := ""
CaptureBannerTextCtrl := ""
HudOverviewGui := ""
HudOverviewTextCtrl := ""
InspectCardGui := ""
InspectCardTextCtrl := ""
lastPoe1CraftSummary := ""
lastPoe2CraftSummary := ""

聲明顯示 := 0
clickStop := false
Toolbutton := 0
lastTextModeSource := ""
lastUISection := "intro"
batchCaptureQueue := []
batchCaptureTotal := 0
isComboRunning := false
comboSeqId := 0
comboPendingSeq := 0
comboPendingK2 := ""
comboPendingK3 := ""
comboPendingD2 := 100
comboExpectedEndTick := 0
comboPauseTipTick := 0
activeDynSkillKeys := Map()
mineSeqId := 0
minePendingSeq := 0
minePendingDetKey := "D"
smokeSeqId := 0
smokePendingSeq := 0
smokePendingDetKey := "D"
heldDetonateKey := ""
elevationWarningDismissed := false
isPoEElevatedWarning := false
clientLogState := Map("PoE1", { path: "", pos: -1, lastDefaultScanTick: 0 }, "PoE2", { path: "", pos: -1, lastDefaultScanTick: 0 })
safeZonePausedLoop := false
safeZonePausedFlask := false
safeZoneIsSafe := false
safeZoneCurrentZone := ""
isLoadingScreen := false
loadingScreenUntilTick := 0
Autodrinkbutton := 0
偵測場景顏色 := "變化中"
Enter除錯提醒次數 := 0
openI := 0
StopUser := 0
防呆藥水鎖1 := "無"
防呆藥水鎖2 := "無"
防呆藥水鎖3 := "無"
防呆藥水鎖4 := "無"
防呆藥水鎖5 := "無"
;=探險討價還價參數=
vMouseMoveDelaySpeedMin := 35
vMouseMoveDelaySpeedMax := 45
vClickDelaySpeed := 40
vHagglingScrollSpeedMin := 20
vHagglingScrollSpeedMax := 30
vFirstMin := 14
vFirstMax := 16
vLastMin := 5
vLastMax := 8
;=寶石交換參數=
vGemDelay := 60
寶石副手切換 := 0

A_TrayMenu.Delete()
A_IconTip := "Sid 流亡超級工具箱"
A_TrayMenu.Add("開啟設定面板", 呼叫菜單)
A_TrayMenu.Add()
A_TrayMenu.Add("PoE 1 設定", Tray_ProfilePoE1)
A_TrayMenu.Add("PoE 2 設定", Tray_ProfilePoE2)
A_TrayMenu.Add("暫停 / 恢復熱鍵 (F9)", Tray_TogglePause)
A_TrayMenu.Add("📐 調整所有浮層位置", Tray_ToggleUnifiedDrag)
A_TrayMenu.Add()
A_TrayMenu.Add("重新載入 (F11)", Tray_Reload)
A_TrayMenu.Add("結束工具 (F12)", Tray_Exit)
A_TrayMenu.Default := "開啟設定面板"
A_TrayMenu.ClickCount := 1
UpdateTrayProfileMenu()

起始盒子()
return

GetProfileIniSection(baseSection) {
    global activeGameProfile
    return (activeGameProfile = "PoE2") ? ("PoE2_" . baseSection) : baseSection
}

LoadActiveProfileSettings(*) {
    global
    讀取F7背包定位內容()
    背包運算作業()
    讀取F1按鍵模式()
    讀取F3按鍵模式()
    讀取清包保留格()
    讀取補充傳送卷軸設置()
    讀取背包初始顏色()
    讀取回復模式()
    讀取快速組隊提醒功能_Label()
    讀取連點模式()
    讀取滑鼠連點速度()
    座標顏色讀取()
    讀取地雷設置()
    讀取技能連段數據()
    讀取循環技能設置()
    讀取藥劑觸發紀錄()
    讀取交換寶石定位()
    讀取專用設定()
    讀取Regex快捷設定()
    讀取技能HUD設定()
    讀取低血警戒設定()
    ApplyProfileDefaults()
    return

}
ApplyProfileDefaults(*) {
    global
    if (連點模式 = "ERROR" || 連點模式 = "")
        連點模式 := "[Ctrl / Shift + 左鍵]"
    if (清包模式 = "ERROR" || 清包模式 = "")
        清包模式 := "自動式"
    if (快速組隊提醒 = "ERROR" || 快速組隊提醒 = "")
        快速組隊提醒 := "開啟"
    if (快速交易提醒 = "ERROR" || 快速交易提醒 = "")
        快速交易提醒 := "開啟"
    if (F1模式 = "ERROR" || F1模式 = "")
        F1模式 := "原始鍵盤模式"
    if (回復模式 = "ERROR" || 回復模式 = "")
        回復模式 := "暫離"
    if (命運卡兌換模式 = "ERROR" || 命運卡兌換模式 = "")
        命運卡兌換模式 := "單次兌換模式"
    if (循環技能1 = "ERROR" || 循環技能1 = "")
        循環技能1 := "T"
    if (循環技能2 = "ERROR" || 循環技能2 = "")
        循環技能2 := "T"
    if (循環技能3 = "ERROR" || 循環技能3 = "")
        循環技能3 := "T"
    if (循環技能時間1 = "ERROR" || 循環技能時間1 = "")
        循環技能時間1 := "Off"
    if (循環技能時間2 = "ERROR" || 循環技能時間2 = "")
        循環技能時間2 := "Off"
    if (循環技能時間3 = "ERROR" || 循環技能時間3 = "")
        循環技能時間3 := "Off"
    if (藥劑觸發模式 = "ERROR" || 藥劑觸發模式 = "" || 藥劑觸發模式 = "無" || 藥劑觸發模式 = "純藥劑防呆")
        藥劑觸發模式 := "僅手動一鍵喝水"
    if (藥劑冷卻防呆 != 0 && 藥劑冷卻防呆 != 1)
        藥劑冷卻防呆 := 1
    if (使用技能時觸發的藥劑 = "ERROR" || 使用技能時觸發的藥劑 = "")
        使用技能時觸發的藥劑 := 12345
    if (一鍵喝水時觸發的藥劑 = "ERROR" || 一鍵喝水時觸發的藥劑 = "")
        一鍵喝水時觸發的藥劑 := (activeGameProfile = "PoE2") ? "12" : "12345"
    if (啟用一鍵喝水 != 0 && 啟用一鍵喝水 != 1)
        啟用一鍵喝水 := (activeGameProfile = "PoE2") ? 0 : 1
    if (主要技能 = "ERROR" || 主要技能 = "")
        主要技能 := "Q"
    loop 5 {
        if (藥劑持續時間%A_Index% = "ERROR" || 藥劑持續時間%A_Index% = "")
            藥劑持續時間%A_Index% := "Off"
    }
    if (技1 = "ERROR" || 技1 = "")
        技1 := "Q"
    if (技2 = "ERROR" || 技2 = "")
        技2 := "Off"
    if (技3 = "ERROR" || 技3 = "")
        技3 := "Off"
    if (技1延遲 = "ERROR" || 技1延遲 = "")
        技1延遲 := 100
    if (技2延遲 = "ERROR" || 技2延遲 = "")
        技2延遲 := 100
    if (技能連段功能 = "ERROR" || 技能連段功能 = "")
        技能連段功能 := "關閉"
    if (地雷模式 = "ERROR" || 地雷模式 = "")
        地雷模式 := "關閉"
    if (地雷杖模式 = "ERROR" || 地雷杖模式 = "")
        地雷杖模式 := "關閉"
    if (地雷按鍵 = "ERROR" || 地雷按鍵 = "")
        地雷按鍵 := "Q"
    if (煙霧地雷 = "ERROR" || 煙霧地雷 = "")
        煙霧地雷 := "W"
    if (引爆延遲1 = "ERROR" || 引爆延遲1 = "")
        引爆延遲1 := 300
    if (引爆延遲2 = "ERROR" || 引爆延遲2 = "")
        引爆延遲2 := 300
    if (地雷引爆鍵 = "" || 地雷引爆鍵 = "ERROR")
        地雷引爆鍵 := "D"
    return

}
讀取專用設定(*) {
    global
    sec := GetProfileIniSection("專用設定")
    defWasd := (activeGameProfile = "PoE2") ? 1 : 0
    WASD模式 := IniRead("sidtooldata.ini", sec, "WASD模式", defWasd)
    return

}
SwitchActiveGameProfile(targetProfile, notifyTip := true) {
    global activeGameProfile, StopUser, isComboRunning, DialogValidOffsets, mainWv
    global safeZonePausedLoop, safeZonePausedFlask, lastUISection
    if (targetProfile != "PoE1" && targetProfile != "PoE2")
        return
    if (targetProfile = activeGameProfile)
        return
    ReleaseHeldDetonateKey()
    isComboRunning := false
    SetTimer(ComboStep2_Label, 0)
    SetTimer(ComboStep3_Label, 0)
    SetTimer(MineDetonate_Label, 0)
    SetTimer(SmokeDetonate_Label, 0)
    if (StopUser = 1) {
        StopUser := 0
        關閉循環技能_Label()
    }
    暫停讀秒循環喝水_Label()
    safeZonePausedLoop := false
    safeZonePausedFlask := false
    safeZoneIsSafe := false
    DialogValidOffsets := Map(1, "", 2, "")

    activeGameProfile := targetProfile
    lastUISection := SanitizeSectionForProfile(lastUISection, activeGameProfile)
    LoadActiveProfileSettings()
    註冊動態連段熱鍵()
    UpdateTrayProfileMenu()
    UpdateStatusHud()
    try {
        WebCallJS("syncDataFromAHK")
        WebCallJS("showSection", lastUISection)
    }
    if (notifyTip)
        ShowTip("🔄 已切換至 【" . ((targetProfile = "PoE2") ? "PoE 2" : "PoE 1") . "】 專屬設定")
}

SanitizeSectionForProfile(sec, prof) {
    if (sec = "")
        return "intro"
    if (prof = "PoE2" && sec = "mine")
        return "combo"
    if (prof = "PoE2" && sec = "craft")
        return "intro"
    if (prof = "PoE1" && sec = "poe2bench")
        return "intro"
    return sec
}

CheckGameProfileTimer(*) {
    global
    if (WinActive("Path of Exile 2"))
        SwitchActiveGameProfile("PoE2", true)
    else if (IsPoE1Active())
        SwitchActiveGameProfile("PoE1", true)
    return

}
UpdateTrayProfileMenu() {
    global activeGameProfile
    try {
        if (activeGameProfile = "PoE2") {
            A_TrayMenu.Uncheck("PoE 1 設定")
            A_TrayMenu.Check("PoE 2 設定")
        }
        else {
            A_TrayMenu.Check("PoE 1 設定")
            A_TrayMenu.Uncheck("PoE 2 設定")
        }
    }
}

Tray_ProfilePoE1(*) {
    global
    SwitchActiveGameProfile("PoE1", true)
    return

}
Tray_ProfilePoE2(*) {
    global
    SwitchActiveGameProfile("PoE2", true)
    return

}
HandleSuspendStateChanged() {
    if (A_IsSuspended) {
        ReleaseHeldDetonateKey()
        try {
            A_TrayMenu.Check("暫停 / 恢復熱鍵 (F9)")
        }
        ShowTip("⏸ 工具已暫停（再按 F9 或由系統匣恢復）", 4500)
    }
    else {
        try {
            A_TrayMenu.Uncheck("暫停 / 恢復熱鍵 (F9)")
        }
        ShowTip("▶️ 已恢復工具熱鍵運作")
    }
    UpdateStatusHud()
}

Tray_TogglePause(*) {
    global
    Suspend(-1)
    HandleSuspendStateChanged()
    return

}
Tray_ToggleUnifiedDrag(*) {
    global mainWv
    AhkToggleSkillHudDrag(mainWv)
}
Tray_Reload(*) {
    global
    Reload()
    return

}
Tray_Exit(*) {
    global
    ExitApp()
    return

    ;[菜單設置區]------------------------------------------------------------------------------------------------------

}
呼叫菜單(*) {
    global
    OpenUISection(lastUISection != "" ? lastUISection : "intro")
    return

}
GetEffectiveUiScalePct(&autoPct?, &resText?, &workW?, &workH?) {
    global 介面縮放比例, mainWv
    monLeft := 0, monTop := 0, monRight := A_ScreenWidth, monBottom := A_ScreenHeight
    workLeft := 0, workTop := 0, workRight := A_ScreenWidth, workBottom := A_ScreenHeight
    monCnt := MonitorGetCount()
    refX := 0, refY := 0
    hasRef := false
    if (mainWv.hWnd && DllCall("IsWindowVisible", "Ptr", mainWv.hWnd)) {
        WinGetPos(&wx, &wy, &ww, &wh, "ahk_id " . mainWv.hWnd)
        if (ww > 0 && wh > 0) {
            refX := wx + (ww // 2)
            refY := wy + (wh // 2)
            hasRef := true
        }
    }
    if (!hasRef) {
        MouseGetPos(&mx, &my)
        refX := mx
        refY := my
    }
    matched := false
    loop monCnt {
        MonitorGet(A_Index, &mLeft, &mTop, &mRight, &mBottom)
        if (refX >= mLeft && refX < mRight && refY >= mTop && refY < mBottom) {
            monLeft := mLeft, monTop := mTop, monRight := mRight, monBottom := mBottom
            MonitorGetWorkArea(A_Index, &mwLeft, &mwTop, &mwRight, &mwBottom)
            workLeft := mwLeft, workTop := mwTop, workRight := mwRight, workBottom := mwBottom
            matched := true
            break
        }
    }
    if (!matched) {
        pri := MonitorGetPrimary()
        MonitorGet(pri, &mLeft, &mTop, &mRight, &mBottom)
        monLeft := mLeft, monTop := mTop, monRight := mRight, monBottom := mBottom
        MonitorGetWorkArea(pri, &mwLeft, &mwTop, &mwRight, &mwBottom)
        workLeft := mwLeft, workTop := mwTop, workRight := mwRight, workBottom := mwBottom
    }
    monW := monRight - monLeft
    monH := monBottom - monTop
    workW := workRight - workLeft
    workH := workBottom - workTop
    if (monW <= 0)
        monW := A_ScreenWidth
    if (monH <= 0)
        monH := A_ScreenHeight
    if (workW <= 0)
        workW := monW
    if (workH <= 0)
        workH := monH
    resText := monW . "×" . monH
    if (monH >= 2000)
        autoPct := 175
    else if (monH >= 1550)
        autoPct := 140
    else if (monH >= 1350)
        autoPct := 125
    else
        autoPct := 100

    rawCfg := Trim(介面縮放比例)
    if (rawCfg != "" && rawCfg != "auto" && rawCfg != "ERROR") {
        num := Round(rawCfg + 0)
        if (num >= 85 && num <= 225)
            return num
    }
    return autoPct
}

ApplyWebViewZoom(pct) {
    global mainWv
    if (pct < 85)
        pct := 85
    else if (pct > 225)
        pct := 225
    try {
        mainWv.Control.wvc.ZoomFactor := Round(pct) / 100.0
    }
}

ShowMainUIWindow(resizeOnly := false) {
    global mainWv
    pct := GetEffectiveUiScalePct(&autoPct, &resText, &workW, &workH)
    targetW := Round(960 * (pct / 100.0))
    targetH := Round(680 * (pct / 100.0))
    maxW := Round(workW * 0.92)
    maxH := Round(workH * 0.92)
    if (targetW > maxW)
        targetW := maxW
    if (targetH > maxH)
        targetH := maxH
    if (targetW < 800 && maxW >= 800)
        targetW := 800
    if (targetH < 580 && maxH >= 580)
        targetH := 580

    ApplyWebViewZoom(pct)
    if (mainWv.Hwnd && DllCall("IsZoomed", "Ptr", mainWv.Hwnd)) {
        if (!resizeOnly)
            mainWv.Show()
        return
    }
    if (resizeOnly) {
        if (mainWv.Hwnd && DllCall("IsWindowVisible", "Ptr", mainWv.Hwnd))
            mainWv.Show("w" . targetW . " h" . targetH . " Center")
        return
    }
    mainWv.Show("w" . targetW . " h" . targetH . " Center")
}

OpenUISection(section) {
    global mainWv, lastUISection, activeGameProfile
    if (section != "")
        lastUISection := section
    lastUISection := SanitizeSectionForProfile(lastUISection, activeGameProfile)
    SetTimer(自動關閉起始視窗, 0)
    try {
        WebCallJS("hideStartupModal")
        WebCallJS("syncDataFromAHK", 1)
        WebCallJS("showSection", lastUISection)
    }
    ShowMainUIWindow(false)
}

AhkSetLastSection(mainWv, section) {
    global lastUISection
    if (section != "")
        lastUISection := section
}

AhkCancelStartupAutoHide(mainWv) {
    SetTimer(自動關閉起始視窗, 0)
}

;[熱鍵設置]------------------------------------------------------------------------------------------------------

#HotIf WinActive("ahk_group DualWins")

F9:: {
    global
    Suspend(-1)
    HandleSuspendStateChanged()
    return

}
F11:: {
    global
    Reload()
    return

}
F12:: {
    global
    pendingExitApp := true
    try {
        WebCallJS("showExitModal")
    }
    ShowMainUIWindow(false)
    SetTimer(延遲結束工具, -3000)
    return

}
延遲結束工具(*) {
    global
    pendingExitApp := false
    ExitApp()
    return

}
~*esc:: {
    global
    if (pendingExitApp) {
        pendingExitApp := false
        SetTimer(延遲結束工具, 0)
        try {
            WebCallJS("hideExitModal")
        }
        ShowTip("🛑 已取消結束工具")
        return
    }
    if (previewOverlayActive) {
        HidePointPreviewMarkers(true)
        ShowTip("🛑 已關閉定位預覽")
        return
    }
    if (regexBarVisible) {
        HideRegexBarOverlay()
        return
    }
    if (skillHudDragMode) {
        AhkToggleSkillHudDrag(mainWv)
        return
    }
    RemoveInspectCard()
    if (捕捉模式 = 1) {
        捕捉模式 := 0
        batchCaptureQueue := []
        batchCaptureTotal := 0
        SetTimer(UpdateCaptureOverlay, 0)
        HideCaptureOverlay()
        HideCaptureBanner()
        DisarmOverlayCancelEsc()
        ShowTip("🛑 已取消座標抓取", 2000)
        OpenUISection(lastUISection != "" ? lastUISection : "intro")
        return
    }
    if (autoCraftActive) {
        autoCraftStopRequested := true
        ShowTip((activeGameProfile = "PoE2") ? "🛑 偵測到 Esc，正在停止 PoE 2 自動作業..." : "🛑 偵測到 Esc，正在停止自動洗詞...")
    }
    if (pendingPartyInviteId != "") {
        pendingPartyInviteId := ""
        pendingPartyInviteTick := 0
        if (!autoCraftActive && WinActive("ahk_group PoEGames")) {
            ShowTip("🛑 已取消待確認組隊邀請")
            return
        }
    }
    openI := 0
    Toolbutton := 0
    lastTextModeSource := ""
    isComboRunning := false
    SetTimer(ComboStep2_Label, 0)
    SetTimer(ComboStep3_Label, 0)
    SetTimer(MineDetonate_Label, 0)
    SetTimer(SmokeDetonate_Label, 0)
    ReleaseHeldDetonateKey()
    if (!autoCraftActive && WinActive("ahk_group PoEGames"))
        ShowTip("(ESC)，關閉面板，返回遊戲模式")
    return

}
HK_OpenUI_Label(*) {
    global
    SetTimer(自動關閉起始視窗, 0)
    if (mainWv.hWnd && DllCall("IsWindowVisible", "Ptr", mainWv.hWnd)) {
        try {
            WebCallJS("flushPendingSaves")
            WebCallJS("hideStartupModal")
        }
        mainWv.Hide()
    }
    else {
        OpenUISection(lastUISection != "" ? lastUISection : "intro")
    }
    return

}
#HotIf WinActive("ahk_group PoEGames")

;[提示窗口基礎設定]------------------------------------------------------------------------------------------------------

ShowTip(label, durationMs := 3000) {
    global ToastNormalGui, ToastNormalTextCtrl, ToastNormalLastH, ToastAlertGui, ToastAlertTextCtrl
    if (label = "") {
        try {
            if (IsObject(ToastNormalGui))
                ToastNormalGui.Hide()
        }
        ToastNormalLastH := 0
        ToolTip("", , , 1)
        return
    }
    isAlert := (durationMs >= 4500 || InStr(label, "⚠️") = 1 || InStr(label, "🛑") = 1 || InStr(label, "🎉") = 1)
    if (isAlert) {
        bgCol := "161B26"
        fgCol := "38BDF8"
        if (InStr(label, "⚠️") = 1) {
            bgCol := "2B1D0E"
            fgCol := "FCD34D"
        }
        else if (InStr(label, "🛑") = 1) {
            bgCol := "2A1215"
            fgCol := "FCA5A5"
        }
        else if (InStr(label, "🎉") = 1) {
            bgCol := "0F291E"
            fgCol := "6EE7B7"
        }
        dpiScale := A_ScreenDPI / 96.0
        if (dpiScale < 1)
            dpiScale := 1.0
        alertY := Round(44 * dpiScale)
        try {
            if (IsObject(ToastNormalGui) && DllCall("IsWindowVisible", "Ptr", ToastNormalGui.Hwnd) && ToastNormalLastH >
            0)
                alertY += ToastNormalLastH + Round(8 * dpiScale)
        }
        RenderToastOverlay(&ToastAlertGui, &ToastAlertTextCtrl, label, Round(12 * dpiScale), alertY, bgCol, fgCol)
        SetTimer(RemoveAlertToolTip, "-" . ((durationMs > 0) ? durationMs : 5000))
    }
    else {
        dpiScale := A_ScreenDPI / 96.0
        if (dpiScale < 1)
            dpiScale := 1.0
        ToastNormalLastH := RenderToastOverlay(&ToastNormalGui, &ToastNormalTextCtrl, label, Round(12 * dpiScale),
        Round(44 * dpiScale), "161B26", "E2E8F0")
        SetTimer(RemoveToolTip, "-" . ((durationMs > 0) ? durationMs : 3000))
    }
}

MeasureMultilineTextSize(hCtrl, txt, &outW, &outH, maxW := 560) {
    hdc := DllCall("GetDC", "Ptr", hCtrl, "Ptr")
    if (!hdc) {
        outW := 220
        outH := 24
        return
    }
    hFont := DllCall("SendMessage", "Ptr", hCtrl, "UInt", 0x0031, "Ptr", 0, "Ptr", 0, "Ptr")
    hOldFont := hFont ? DllCall("SelectObject", "Ptr", hdc, "Ptr", hFont, "Ptr") : 0
    rc := Buffer(16, 0)
    NumPut("Int", 0, "Int", 0, "Int", maxW, "Int", 0, rc, 0)
    ; DT_CALCRECT (0x400) | DT_WORDBREAK (0x10) | DT_NOPREFIX (0x800)
    DllCall("DrawTextW", "Ptr", hdc, "WStr", txt, "Int", StrLen(txt), "Ptr", rc, "UInt", 0x0C10)
    outW := NumGet(rc, 8, "Int")
    outH := NumGet(rc, 12, "Int")
    if (hOldFont)
        DllCall("SelectObject", "Ptr", hdc, "Ptr", hOldFont, "Ptr")
    DllCall("ReleaseDC", "Ptr", hCtrl, "Ptr", hdc)
}

RenderToastOverlay(&guiObj, &txtCtrl, label, posX, posY, bgCol, fgCol, centerX := false, fontPt := 9.5, alpha := 235) {
    dpiScale := A_ScreenDPI / 96.0
    if (dpiScale < 1)
        dpiScale := 1.0
    cleanTxt := StrReplace(label, "`r`n", "`n")
    cleanTxt := StrReplace(cleanTxt, "`r", "`n")
    if (!IsObject(guiObj)) {
        guiObj := Gui("+AlwaysOnTop -Caption +ToolWindow -DPIScale +E0x20 +E0x08000000")
        guiObj.MarginX := 0
        guiObj.MarginY := 0
        guiObj.SetFont("s" . fontPt . " c" . fgCol, "Microsoft JhengHei")
        txtCtrl := guiObj.Add("Text", "x0 y0 w200 h28 +0x80", cleanTxt)
        guiObj.BackColor := bgCol
        guiObj.Show("x" . posX . " y" . posY . " w200 h28 Hide NoActivate")
    }
    else {
        guiObj.BackColor := bgCol
        txtCtrl.SetFont("s" . fontPt . " c" . fgCol, "Microsoft JhengHei")
    }
    maxTextW := Round(560 * dpiScale)
    MeasureMultilineTextSize(txtCtrl.Hwnd, cleanTxt, &tw, &th, maxTextW)
    padX := Round(14 * dpiScale)
    padY := Round(8 * dpiScale)
    boxW := tw + padX * 2 + 4
    boxH := th + padY * 2 + 2
    minW := Round(96 * dpiScale)
    minH := Round(30 * dpiScale)
    if (boxW < minW)
        boxW := minW
    if (boxH < minH)
        boxH := minH
    if (centerX)
        posX := Max(8, (A_ScreenWidth - boxW) // 2)
    txtCtrl.Move(padX, padY, boxW - padX * 2, boxH - padY * 2)
    txtCtrl.Text := cleanTxt
    guiObj.Show("x" . posX . " y" . posY . " w" . boxW . " h" . boxH . " NoActivate")
    r := Round(10 * dpiScale)
    WinSetRegion("0-0 W" . boxW . " H" . boxH . " R" . r . "-" . r, "ahk_id " . guiObj.Hwnd)
    WinSetTransparent(alpha, "ahk_id " . guiObj.Hwnd)
    return boxH
}

ShowCaptureBanner(txt) {
    global CaptureBannerGui, CaptureBannerTextCtrl
    dpiScale := A_ScreenDPI / 96.0
    if (dpiScale < 1)
        dpiScale := 1.0
    RenderToastOverlay(&CaptureBannerGui, &CaptureBannerTextCtrl, txt, 0, Round(16 * dpiScale), "0F172A", "38BDF8",
    true, 10, 232)
}

HideCaptureBanner() {
    global CaptureBannerGui
    try {
        if (IsObject(CaptureBannerGui))
            CaptureBannerGui.Hide()
    }
}

GetFlaskDuration(idx) {
    global 藥劑持續時間1, 藥劑持續時間2, 藥劑持續時間3, 藥劑持續時間4, 藥劑持續時間5
    if (idx = 1)
        return 藥劑持續時間1
    if (idx = 2)
        return 藥劑持續時間2
    if (idx = 3)
        return 藥劑持續時間3
    if (idx = 4)
        return 藥劑持續時間4
    if (idx = 5)
        return 藥劑持續時間5
    return "Off"
}

RemoveToolTip(*) {
    global ToastNormalGui, ToastNormalLastH
    try {
        if (IsObject(ToastNormalGui))
            ToastNormalGui.Hide()
    }
    ToastNormalLastH := 0
    ToolTip("", , , 1)
    return

}
RemoveAlertToolTip(*) {
    global ToastAlertGui
    try {
        if (IsObject(ToastAlertGui))
            ToastAlertGui.Hide()
    }
    ToolTip("", , , 2)
    return
}

;[跳程指令區]---------------------------------------------------------------------------------------------------

起始盒子(*) {
    global
    if (靜默啟動 = 1 || 靜默啟動 = "1" || 靜默啟動 = "true") {
        try {
            WebCallJS("syncDataFromAHK")
        }
        return
    }
    try {
        WebCallJS("syncDataFromAHK")
        WebCallJS("showStartupModal")
    }
    ShowMainUIWindow(false)
    SetTimer(自動關閉起始視窗, -3000)
    return

}
自動關閉起始視窗(*) {
    global
    try {
        WebCallJS("hideStartupModal")
    }
    mainWv.Hide()
    return

    ;---------------------------------------------------------

}
彈跳網頁(*) {
    global
    Run("https://sid-1996.github.io/sid-automation-lab/index.html")
    return

}
開啟Fork專案網址(*) {
    global
    Run("https://github.com/Seraveegd/Sid-Exile-Toolbox")
    return

}
開啟PoeRe網址(*) {
    global
    Run("https://poe.re/")
    return

}
開啟Poe2Re網址(*) {
    global
    Run("https://poe2.re/")
    return

}
暫停讀秒循環喝水_Label(*) {
    global
    SetTimer(藥劑1, 0)
    SetTimer(藥劑2, 0)
    SetTimer(藥劑3, 0)
    SetTimer(藥劑4, 0)
    SetTimer(藥劑5, 0)
    timedFlaskActiveFlags := [0, 0, 0, 0, 0]
    return

}
儲存藥劑觸發紀錄(*) {
    global
    sec := GetProfileIniSection("藥劑觸發數據")
    IniWrite(主要技能, "sidtooldata.ini", sec, "主要技能")
    IniWrite(藥劑觸發模式, "sidtooldata.ini", sec, "藥劑觸發模式")
    IniWrite(藥劑持續時間1, "sidtooldata.ini", sec, "藥劑持續時間1")
    IniWrite(藥劑持續時間2, "sidtooldata.ini", sec, "藥劑持續時間2")
    IniWrite(藥劑持續時間3, "sidtooldata.ini", sec, "藥劑持續時間3")
    IniWrite(藥劑持續時間4, "sidtooldata.ini", sec, "藥劑持續時間4")
    IniWrite(藥劑持續時間5, "sidtooldata.ini", sec, "藥劑持續時間5")
    IniWrite(使用技能時觸發的藥劑, "sidtooldata.ini", sec, "使用技能時觸發的藥劑")
    IniWrite(一鍵喝水時觸發的藥劑, "sidtooldata.ini", sec, "一鍵喝水時觸發的藥劑")
    IniWrite(啟用一鍵喝水, "sidtooldata.ini", sec, "啟用一鍵喝水")
    IniWrite(藥劑冷卻防呆, "sidtooldata.ini", sec, "藥劑冷卻防呆")
    註冊動態連段熱鍵()
    return

}
讀取藥劑觸發紀錄(*) {
    global
    sec := GetProfileIniSection("藥劑觸發數據")
    defOneKey := (activeGameProfile = "PoE2") ? 0 : 1
    主要技能 := IniRead("sidtooldata.ini", sec, "主要技能", "")
    rawMode := IniRead("sidtooldata.ini", sec, "藥劑觸發模式", "")
    rawGuard := IniRead("sidtooldata.ini", sec, "藥劑冷卻防呆", "__UNSET__")
    if (rawGuard = "__UNSET__" || rawGuard = "ERROR" || rawGuard = "") {
        if (rawMode = "無" || rawMode = "" || rawMode = "ERROR")
            藥劑冷卻防呆 := 0
        else
            藥劑冷卻防呆 := 1
    }
    else {
        藥劑冷卻防呆 := (rawGuard = 1 || rawGuard = "1" || rawGuard = "true") ? 1 : 0
    }
    if (rawMode = "無" || rawMode = "純藥劑防呆" || rawMode = "" || rawMode = "ERROR")
        藥劑觸發模式 := "僅手動一鍵喝水"
    else
        藥劑觸發模式 := rawMode
    藥劑持續時間1 := IniRead("sidtooldata.ini", sec, "藥劑持續時間1", "")
    藥劑持續時間2 := IniRead("sidtooldata.ini", sec, "藥劑持續時間2", "")
    藥劑持續時間3 := IniRead("sidtooldata.ini", sec, "藥劑持續時間3", "")
    藥劑持續時間4 := IniRead("sidtooldata.ini", sec, "藥劑持續時間4", "")
    藥劑持續時間5 := IniRead("sidtooldata.ini", sec, "藥劑持續時間5", "")
    使用技能時觸發的藥劑 := IniRead("sidtooldata.ini", sec, "使用技能時觸發的藥劑", "")
    一鍵喝水時觸發的藥劑 := IniRead("sidtooldata.ini", sec, "一鍵喝水時觸發的藥劑", "")
    啟用一鍵喝水 := IniRead("sidtooldata.ini", sec, "啟用一鍵喝水", defOneKey)
    啟用一鍵喝水 := (啟用一鍵喝水 = 1 || 啟用一鍵喝水 = "1" || 啟用一鍵喝水 = "true") ? 1 : 0
    return
}
座標顏色讀取(*) {
    global
    DialogValidOffsets := Map(1, "", 2, "")
    sec := GetProfileIniSection("顏色座標")
    loop 9 {
        顏色%A_Index%_X := IniRead("sidtooldata.ini", sec, "顏色" . A_Index . "_X", "")
        顏色%A_Index%_Y := IniRead("sidtooldata.ini", sec, "顏色" . A_Index . "_Y", "")
        顏色%A_Index%_C := IniRead("sidtooldata.ini", sec, "顏色" . A_Index . "_C", "")
    }
    return
}

;[藥劑防呆區]------------------------------------------------------------------------------------------

IsLoadingScreenActive() {
    global isLoadingScreen, loadingScreenUntilTick
    if (isLoadingScreen && A_TickCount >= loadingScreenUntilTick) {
        isLoadingScreen := false
        loadingScreenUntilTick := 0
    }
    return isLoadingScreen
}

PauseAllActionsForLoadingScreen() {
    global isComboRunning, comboSeqId
    isComboRunning := false
    comboSeqId += 1
    SetTimer(ComboStep2_Label, 0)
    SetTimer(ComboStep3_Label, 0)
    SetTimer(MineDetonate_Label, 0)
    SetTimer(SmokeDetonate_Label, 0)
    ReleaseHeldDetonateKey()
    ShowLowHpBorderAlert(false)
    HideSkillHudOverlays()
}

IsGameInputAllowed() {
    global Toolbutton, autoCraftActive
    return (!A_IsSuspended && Toolbutton = 0 && !autoCraftActive && !IsLoadingScreenActive() && WinActive("ahk_group PoEGames"))
}

UseFlaskSlot(slotIdx) {
    global 藥劑持續時間1, 藥劑持續時間2, 藥劑持續時間3, 藥劑持續時間4, 藥劑持續時間5
    global 防呆藥水鎖1, 防呆藥水鎖2, 防呆藥水鎖3, 防呆藥水鎖4, 防呆藥水鎖5, 藥劑冷卻防呆
    if (!IsGameInputAllowed())
        return
    dur := 藥劑持續時間%slotIdx%
    SetKeyDelay(0, 20)
    if (藥劑冷卻防呆 != 1 || Format("{:U}", Trim(dur)) = "OFF" || dur = "" || dur = "ERROR") {
        Send("{" . slotIdx . "}")
    }
    else if (防呆藥水鎖%slotIdx% = "無") {
        Send("{" . slotIdx . "}")
        防呆藥水鎖%slotIdx% := "有"
        SetTimer("防呆藥水" . slotIdx . "計時器", dur)
    }
}

TriggerNonFlaskKeys(keyStr) {
    extra := RegExReplace(Trim(keyStr), "[1-5\s]", "")
    if (extra = "" || !IsGameInputAllowed())
        return
    SetKeyDelay(0, 20)
    if (InStr(extra, "{")) {
        Send(extra)
        return
    }
    loop parse, extra {
        ch := A_LoopField
        if (ch != "")
            Send("{" . ch . "}")
    }
}

RunTimedFlaskSlot(slotIdx) {
    if (IsGameInputAllowed()) {
        SetKeyDelay(0, 20)
        Send("{" . slotIdx . "}")
    }
}

使用藥劑1(*) {
    global
    UseFlaskSlot(1)
    return

}
使用藥劑2(*) {
    global
    UseFlaskSlot(2)
    return

}
使用藥劑3(*) {
    global
    UseFlaskSlot(3)
    return

}
使用藥劑4(*) {
    global
    UseFlaskSlot(4)
    return

}
使用藥劑5(*) {
    global
    UseFlaskSlot(5)
    return

}
防呆藥水1計時器(*) {
    global
    if (防呆藥水鎖1 = "無")
        SetTimer(防呆藥水1計時器, 0)
    if (防呆藥水鎖1 = "有")
        防呆藥水鎖1 := "無"
    return

}
防呆藥水2計時器(*) {
    global
    if (防呆藥水鎖2 = "無")
        SetTimer(防呆藥水2計時器, 0)
    if (防呆藥水鎖2 = "有")
        防呆藥水鎖2 := "無"
    return

}
防呆藥水3計時器(*) {
    global
    if (防呆藥水鎖3 = "無")
        SetTimer(防呆藥水3計時器, 0)
    if (防呆藥水鎖3 = "有")
        防呆藥水鎖3 := "無"
    return

}
防呆藥水4計時器(*) {
    global
    if (防呆藥水鎖4 = "無")
        SetTimer(防呆藥水4計時器, 0)
    if (防呆藥水鎖4 = "有")
        防呆藥水鎖4 := "無"
    return

}
防呆藥水5計時器(*) {
    global
    if (防呆藥水鎖5 = "無")
        SetTimer(防呆藥水5計時器, 0)
    if (防呆藥水鎖5 = "有")
        防呆藥水鎖5 := "無"
    return

    ;[1|2|3|4|5藥劑按鍵區]---------------------------------------------------------------

}
~*1:: {
    global
    SetTimer(防呆藥水1計時器, 0)
    防呆藥水鎖1 := "無"
    return

}
~*2:: {
    global
    SetTimer(防呆藥水2計時器, 0)
    防呆藥水鎖2 := "無"
    return

}
~*3:: {
    global
    SetTimer(防呆藥水3計時器, 0)
    防呆藥水鎖3 := "無"
    return

}
~*4:: {
    global
    SetTimer(防呆藥水4計時器, 0)
    防呆藥水鎖4 := "無"
    return

}
~*5:: {
    global
    SetTimer(防呆藥水5計時器, 0)
    防呆藥水鎖5 := "無"
    return
}

;[Q|W|E|R|T技能按鍵區]---------------------------------------------------------------

IsWasdProtectedKey(keyName) {
    global WASD模式
    if (WASD模式 != 1 && WASD模式 != "1" && WASD模式 != "true")
        return false
    u := Format("{:U}", Trim(keyName))
    return (u = "W" || u = "A" || u = "S" || u = "D")
}

HandleSkillKey(keyName) {
    global 藥劑觸發模式, 主要技能, 使用技能時觸發的藥劑
    global 技能連段功能, 技1, Toolbutton, comboPauseTipTick
    global 地雷模式, 地雷按鍵, 引爆延遲1, 地雷杖模式, 煙霧地雷, 引爆延遲2, 地雷引爆鍵
    global mineSeqId, minePendingSeq, minePendingDetKey, smokeSeqId, smokePendingSeq, smokePendingDetKey
    if (IsWasdProtectedKey(keyName))
        return
    if (!IsGameInputAllowed()) {
        if (Toolbutton = 1 && WinActive("ahk_group PoEGames") && 技能連段功能 = "開啟") {
            cfgKey1 := NormalizeSkillKeyName(技1)
            if (cfgKey1 != "" && Format("{:U}", cfgKey1) = Format("{:U}", keyName)) {
                if (A_TickCount - comboPauseTipTick >= 3000) {
                    comboPauseTipTick := A_TickCount
                    ShowTip("⏸ 目前為文字模式，技能連段已暫停（長按左鍵或按 Esc 返回遊戲模式）")
                }
            }
        }
        return
    }
    if (藥劑觸發模式 = "使用技能時喝水" && Format("{:U}", NormalizeSkillKeyName(主要技能)) = Format("{:U}", keyName)) {
        loop 5 {
            if (!IsGameInputAllowed())
                return
            if InStr(使用技能時觸發的藥劑, A_Index)
                UseFlaskSlot(A_Index)
        }
    }
    if (技能連段功能 = "開啟") {
        cfgKey1 := NormalizeSkillKeyName(技1)
        if (cfgKey1 != "" && Format("{:U}", cfgKey1) = Format("{:U}", keyName))
            技能連段()
    }
    if (地雷模式 = "開啟" && activeGameProfile = "PoE1" && IsPoE1Active()) {
        cfgMineKey := NormalizeSkillKeyName(地雷按鍵)
        cfgSmokeKey := NormalizeSkillKeyName(煙霧地雷)
        cfgDetKey := NormalizeSkillKeyName(地雷引爆鍵)
        if (!IsValidSkillKeyName(cfgDetKey))
            cfgDetKey := "D"
        if (cfgMineKey != "" && Format("{:U}", cfgMineKey) = Format("{:U}", keyName)) {
            mineSeqId++
            minePendingSeq := mineSeqId
            minePendingDetKey := cfgDetKey
            dMine := (引爆延遲1 > 0) ? Round(引爆延遲1) : 10
            SetTimer(MineDetonate_Label, "-" . dMine)
        }
        if (cfgSmokeKey != "" && Format("{:U}", cfgSmokeKey) = Format("{:U}", keyName)) {
            ReleaseHeldDetonateKey(cfgDetKey)
            smokeSeqId++
            smokePendingSeq := smokeSeqId
            smokePendingDetKey := cfgDetKey
            dSmoke := (引爆延遲2 > 0) ? Round(引爆延遲2) : 10
            SetTimer(SmokeDetonate_Label, "-" . dSmoke)
        }
    }
}

ReleaseHeldDetonateKey(explicitKey := "") {
    global heldDetonateKey
    k := (explicitKey != "") ? explicitKey : heldDetonateKey
    if (k != "")
        Send("{" . k . " up}")
    if (explicitKey = "" || explicitKey = heldDetonateKey)
        heldDetonateKey := ""
}

MineDetonate_Label(*) {
    global
    if (minePendingSeq != mineSeqId || 地雷模式 != "開啟" || !IsGameInputAllowed())
        return
    SendComboSkillKey(minePendingDetKey)
    if (地雷杖模式 = "開啟" && IsGameInputAllowed()) {
        Send("{" . minePendingDetKey . " down}")
        heldDetonateKey := minePendingDetKey
    }
    return

}
SmokeDetonate_Label(*) {
    global
    if (smokePendingSeq != smokeSeqId || 地雷模式 != "開啟" || !IsGameInputAllowed())
        return
    SendComboSkillKey(smokePendingDetKey)
    return

}
~*Q:: {
    global
    HandleSkillKey("Q")
    return

}
~*W:: {
    global
    HandleSkillKey("W")
    return

}
~*E:: {
    global
    HandleSkillKey("E")
    return

}
~*R:: {
    global
    HandleSkillKey("R")
    return

}
~*T:: {
    global
    HandleSkillKey("T")
    return
}

;[技能連段指令]-------------------------------------------------------------------------------------------------

NormalizeSkillKeyName(rawKey) {
    k := Trim(rawKey)
    if (k = "")
        return ""
    upper := Format("{:U}", k)
    if (upper = "OFF" || upper = "ERROR")
        return ""
    if (StrLen(k) = 1 && RegExMatch(upper, "^[A-Z0-9]$"))
        return upper
    if (upper = "SPACE")
        return "Space"
    if (upper = "TAB")
        return "Tab"
    if (upper = "CAPSLOCK")
        return "CapsLock"
    if (upper = "RBUTTON")
        return "RButton"
    if (upper = "MBUTTON")
        return "MButton"
    if (upper = "XBUTTON1")
        return "XButton1"
    if (upper = "XBUTTON2")
        return "XButton2"
    if (RegExMatch(upper, "^F([1-9]|1[0-2])$"))
        return upper
    if (RegExMatch(upper, "^NUMPAD[0-9]$"))
        return "Numpad" . SubStr(upper, 7)
    return k
}

IsValidSkillKeyName(keyName) {
    if (keyName = "")
        return false
    return (RegExMatch(keyName,
        "i)^([A-Z0-9]|Space|Tab|CapsLock|RButton|MButton|XButton1|XButton2|F([1-9]|1[0-2])|Numpad[0-9])$") > 0)
}

SendComboSkillKey(keyName) {
    if (keyName = "")
        return
    preserveShift := (GetKeyState("Shift", "P") && !GetKeyState("Ctrl", "P") && !GetKeyState("Alt", "P"))
    prefix := preserveShift ? "{Blind}" : ""
    if (RegExMatch(keyName, "i)^(RButton|MButton|XButton1|XButton2)$")) {
        Send(prefix . "{" . keyName . " down}")
        Sleep(25)
        Send(prefix . "{" . keyName . " up}")
    }
    else {
        SetKeyDelay(0, 25)
        Send(prefix . "{" . keyName . "}")
    }
}

技能連段(*) {
    global
    if (isComboRunning && A_TickCount <= comboExpectedEndTick)
        return
    if (!IsGameInputAllowed())
        return

    k1 := NormalizeSkillKeyName(技1)
    k2 := NormalizeSkillKeyName(技2)
    k3 := NormalizeSkillKeyName(技3)
    if (!IsValidSkillKeyName(k1))
        return
    if (!IsValidSkillKeyName(k2))
        k2 := ""
    if (!IsValidSkillKeyName(k3))
        k3 := ""
    if (k2 = "" && k3 = "")
        return

    d1 := (技1延遲 > 0) ? Round(技1延遲) : 100
    d2 := (技2延遲 > 0) ? Round(技2延遲) : 100

    comboSeqId++
    comboPendingSeq := comboSeqId
    comboPendingK2 := k2
    comboPendingK3 := k3
    comboPendingD2 := d2
    isComboRunning := true

    SetTimer(ComboStep2_Label, 0)
    SetTimer(ComboStep3_Label, 0)

    if (k2 != "") {
        comboExpectedEndTick := A_TickCount + d1 + ((k3 != "") ? d2 : 0) + 500
        SetTimer(ComboStep2_Label, "-" . d1)
    }
    else {
        comboExpectedEndTick := A_TickCount + d2 + 500
        SetTimer(ComboStep3_Label, "-" . d2)
    }
    return

}
ComboStep2_Label(*) {
    global
    if (!isComboRunning || comboPendingSeq != comboSeqId || !IsGameInputAllowed()) {
        isComboRunning := false
        return
    }
    if (comboPendingK2 != "")
        SendComboSkillKey(comboPendingK2)
    if (comboPendingK3 != "" && IsGameInputAllowed()) {
        SetTimer(ComboStep3_Label, "-" . comboPendingD2)
    }
    else {
        isComboRunning := false
    }
    return

}
ComboStep3_Label(*) {
    global
    if (!isComboRunning || comboPendingSeq != comboSeqId || !IsGameInputAllowed()) {
        isComboRunning := false
        return
    }
    if (comboPendingK3 != "")
        SendComboSkillKey(comboPendingK3)
    isComboRunning := false
    return
}

IsSkillTriggerConfigured(keyName) {
    global 技能連段功能, 技1, 地雷模式, 地雷按鍵, 煙霧地雷, 藥劑觸發模式, 主要技能, skillHudSlots
    uKey := Format("{:U}", keyName)
    if (技能連段功能 = "開啟" && Format("{:U}", NormalizeSkillKeyName(技1)) = uKey)
        return true
    if (地雷模式 = "開啟" && (Format("{:U}", NormalizeSkillKeyName(地雷按鍵)) = uKey || Format("{:U}", NormalizeSkillKeyName(煙霧地雷
    )) = uKey))
        return true
    if (藥劑觸發模式 = "使用技能時喝水" && Format("{:U}", NormalizeSkillKeyName(主要技能)) = uKey)
        return true
    if (IsObject(skillHudSlots)) {
        for _, sl in skillHudSlots {
            if (sl.enabled && Format("{:U}", NormalizeSkillKeyName(sl.key)) = uKey)
                return true
        }
    }
    return false
}

HK_DynamicComboSkill_Label(*) {
    global
    dynTrigger := RegExReplace(A_ThisHotkey, "^[~*$^!+#]+", "")
    if (dynTrigger != "")
        HandleSkillKey(dynTrigger)
    return

}
解開動態連段熱鍵(*) {
    global
    if (IsObject(activeDynSkillKeys)) {
        HotIfWinActive("ahk_group PoEGames")
        for dynK, _ in activeDynSkillKeys {
            try {
                Hotkey("~*" . dynK, "Off")
            }
        }
        HotIf()
    }
    activeDynSkillKeys := Map()
    return

}
註冊動態連段熱鍵(*) {
    global
    解開動態連段熱鍵()
    candidates := []
    if (技能連段功能 = "開啟")
        candidates.Push(NormalizeSkillKeyName(技1))
    if (地雷模式 = "開啟" && activeGameProfile = "PoE1") {
        candidates.Push(NormalizeSkillKeyName(地雷按鍵))
        candidates.Push(NormalizeSkillKeyName(煙霧地雷))
    }
    if (藥劑觸發模式 = "使用技能時喝水")
        candidates.Push(NormalizeSkillKeyName(主要技能))
    if (IsObject(skillHudSlots)) {
        for _, sl in skillHudSlots {
            if (sl.enabled && sl.key != "" && Format("{:U}", sl.key) != "OFF")
                candidates.Push(NormalizeSkillKeyName(sl.key))
        }
    }

    HotIfWinActive("ahk_group PoEGames")
    for _, dynKey in candidates {
        if (!IsValidSkillKeyName(dynKey) || IsWasdProtectedKey(dynKey))
            continue
        upperDyn := Format("{:U}", dynKey)
        if RegExMatch(upperDyn,
            "^(Q|W|E|R|T|SPACE|MBUTTON|LBUTTON|1|2|3|4|5|F1|F2|F3|F4|F5|F6|F7|F8|F9|F10|F11|F12|INSERT|END|ESC|ESCAPE|ENTER)$"
        )
            continue
        if (activeDynSkillKeys.Has(upperDyn))
            continue
        try {
            Hotkey("~*" . dynKey, HK_DynamicComboSkill_Label, "On")
            activeDynSkillKeys[upperDyn] := dynKey
        }
    }
    HotIf()
    return

}
儲存並讀取技能連段數據(*) {
    global
    sec := GetProfileIniSection("連段設置")
    IniWrite(技1, "sidtooldata.ini", sec, "技1")
    IniWrite(技2, "sidtooldata.ini", sec, "技2")
    IniWrite(技3, "sidtooldata.ini", sec, "技3")
    IniWrite(技1延遲, "sidtooldata.ini", sec, "技1延遲")
    IniWrite(技2延遲, "sidtooldata.ini", sec, "技2延遲")
    IniWrite(技能連段功能, "sidtooldata.ini", sec, "技能連段功能")
    讀取技能連段數據()
    註冊動態連段熱鍵()
    return

}
讀取技能連段數據(*) {
    global
    sec := GetProfileIniSection("連段設置")
    技1 := IniRead("sidtooldata.ini", sec, "技1", "")
    技2 := IniRead("sidtooldata.ini", sec, "技2", "")
    技3 := IniRead("sidtooldata.ini", sec, "技3", "")
    技1延遲 := IniRead("sidtooldata.ini", sec, "技1延遲", "")
    技2延遲 := IniRead("sidtooldata.ini", sec, "技2延遲", "")
    技能連段功能 := IniRead("sidtooldata.ini", sec, "技能連段功能", "")
    return

}
儲存並讀取地雷設置(*) {
    global
    sec := GetProfileIniSection("地雷設置")
    IniWrite(地雷模式, "sidtooldata.ini", sec, "地雷模式")
    IniWrite(地雷杖模式, "sidtooldata.ini", sec, "地雷杖模式")
    IniWrite(地雷按鍵, "sidtooldata.ini", sec, "地雷按鍵")
    IniWrite(引爆延遲1, "sidtooldata.ini", sec, "引爆延遲1")
    IniWrite(煙霧地雷, "sidtooldata.ini", sec, "煙霧地雷")
    IniWrite(引爆延遲2, "sidtooldata.ini", sec, "引爆延遲2")
    IniWrite(地雷引爆鍵, "sidtooldata.ini", sec, "地雷引爆鍵")
    讀取地雷設置()
    if (地雷模式 != "開啟" || 地雷杖模式 != "開啟")
        ReleaseHeldDetonateKey()
    註冊動態連段熱鍵()
    return

}
讀取地雷設置(*) {
    global
    sec := GetProfileIniSection("地雷設置")
    地雷模式 := IniRead("sidtooldata.ini", sec, "地雷模式", "")
    地雷杖模式 := IniRead("sidtooldata.ini", sec, "地雷杖模式", "")
    地雷按鍵 := IniRead("sidtooldata.ini", sec, "地雷按鍵", "")
    引爆延遲1 := IniRead("sidtooldata.ini", sec, "引爆延遲1", "")
    煙霧地雷 := IniRead("sidtooldata.ini", sec, "煙霧地雷", "")
    引爆延遲2 := IniRead("sidtooldata.ini", sec, "引爆延遲2", "")
    地雷引爆鍵 := IniRead("sidtooldata.ini", sec, "地雷引爆鍵", "D")
    return

    ;[查價工具視窗指令]------------------------------------------------------------------------------------------------------

}
引導查價安裝網址(*) {
    global
    Run("https://github.com/Hsiung-Shao/exile-appraiser")
    return

    ;[Space空白一鍵喝水區(熱鍵)]------------------------------------------------------------------------------------------

}
HK_Space_Label(*) {
    global
    if (Toolbutton = 0) {
        if (IsSkillTriggerConfigured("Space")) {
            dialogState := IsPoEDialogActive(20)
            if (dialogState = 0)
                HandleSkillKey("Space")
        }
        if (啟用一鍵喝水 != 1 && 啟用一鍵喝水 != "1")
            return
        dialogState := IsPoEDialogActive(20)
        if (dialogState > 0) {
            ShowTip("偵測到對話框(" . dialogState . ")，略過本次 Space 喝水（未鎖定文字模式）")
            return
        }
        ShowTip("觸發一鍵喝水，打字誤觸建議您使用[F9]暫停工具。 ")
        if (一鍵喝水時觸發的藥劑 = "error" || 一鍵喝水時觸發的藥劑 = "") {
            ShowTip("⚠️ 尚未設定一鍵喝水所需藥劑，正在開啟「藥劑觸發設置」...", 4000)
            OpenUISection("flask")
            return
        }
        else if (藥劑觸發模式 = "讀秒循環喝水") {
            SetKeyDelay(0, 20)
            if !IsObject(timedFlaskActiveFlags)
                timedFlaskActiveFlags := [0, 0, 0, 0, 0]
            loop 5 {
                idx := A_Index
                if InStr(一鍵喝水時觸發的藥劑, idx) {
                    Send("{" . idx . "}")
                    flaskTimerFn := %("藥劑" . idx)%
                    SetTimer(flaskTimerFn, 0)
                    durVal := GetFlaskDuration(idx)
                    if (Format("{:U}", Trim(durVal)) != "OFF" && durVal > 0) {
                        SetTimer(flaskTimerFn, durVal)
                        timedFlaskActiveFlags[idx] := 1
                    }
                }
            }
            TriggerNonFlaskKeys(一鍵喝水時觸發的藥劑)
            return
        }
        else if (藥劑觸發模式 = "使用技能時喝水") {
            防呆藥水鎖1 := "無"
            防呆藥水鎖2 := "無"
            防呆藥水鎖3 := "無"
            防呆藥水鎖4 := "無"
            防呆藥水鎖5 := "無"
            if InStr(一鍵喝水時觸發的藥劑, "1")
                使用藥劑1()
            if InStr(一鍵喝水時觸發的藥劑, "2")
                使用藥劑2()
            if InStr(一鍵喝水時觸發的藥劑, "3")
                使用藥劑3()
            if InStr(一鍵喝水時觸發的藥劑, "4")
                使用藥劑4()
            if InStr(一鍵喝水時觸發的藥劑, "5")
                使用藥劑5()
            TriggerNonFlaskKeys(一鍵喝水時觸發的藥劑)
        }
        else {
            if InStr(一鍵喝水時觸發的藥劑, "1")
                使用藥劑1()
            if InStr(一鍵喝水時觸發的藥劑, "2")
                使用藥劑2()
            if InStr(一鍵喝水時觸發的藥劑, "3")
                使用藥劑3()
            if InStr(一鍵喝水時觸發的藥劑, "4")
                使用藥劑4()
            if InStr(一鍵喝水時觸發的藥劑, "5")
                使用藥劑5()
            TriggerNonFlaskKeys(一鍵喝水時觸發的藥劑)
        }

    }
    return

    ;[Space讀秒循環喝水計時器指令]-------------------------------------------------------------------------------------------------

}
藥劑1(*) {
    global
    RunTimedFlaskSlot(1)
    return

}
藥劑2(*) {
    global
    RunTimedFlaskSlot(2)
    return

}
藥劑3(*) {
    global
    RunTimedFlaskSlot(3)
    return

}
藥劑4(*) {
    global
    RunTimedFlaskSlot(4)
    return

}
藥劑5(*) {
    global
    RunTimedFlaskSlot(5)
    return

    ;[Enter偵測對話框區(熱鍵)]------------------------------------------------------------------------------------------

}
~enter:: {
    global
    if (顏色5_X = "error" or 顏色5_Y = "error" or 顏色6_X = "error" or 顏色6_Y = "error" or 顏色5_X = "" or 顏色5_Y = "" or 顏色6_X =
        "" or 顏色6_Y = "") {
        if (Enter除錯提醒次數 = 0) {
            ShowTip("⚠️ 尚未設定 Enter 對話框(1)(2)黑幕！請開啟設定視窗至「📍 座標與顏色定位」抓取對話框背景，避免打字誤觸熱鍵。", 5000)
            Enter除錯提醒次數 := 1
        }
        return
    }

    ; 短暫延遲等待遊戲 UI 渲染完成 (約 90ms)
    wasEnterTextMode := (Toolbutton = 1 && lastTextModeSource = "ENTER")
    Sleep(90)

    if (wasEnterTextMode) {
        Toolbutton := 0
        lastTextModeSource := ""
        ShowTip("對話框已關閉，已切換為遊戲模式")
        return
    }

    dialogState := IsPoEDialogActive(20)
    if (dialogState > 0) {
        ; 首次以 Enter 開啟對話框時進行框內有效採樣點校準快取
        if (dialogState = 1 && !IsObject(DialogValidOffsets[1]))
            CalibrateDialogOffsets(1, 顏色5_X, 顏色5_Y, 顏色5_C, 20)
        else if (dialogState = 2 && !IsObject(DialogValidOffsets[2]))
            CalibrateDialogOffsets(2, 顏色6_X, 顏色6_Y, 顏色6_C, 20)

        Toolbutton := 1
        lastTextModeSource := "ENTER"
        ShowTip("偵測到對話框(" . dialogState . ")，已切換為文字模式")
        暫停讀秒循環喝水_Label()
    }
    else {
        Toolbutton := 0
        lastTextModeSource := ""
        ShowTip("對話框已關閉，已切換為遊戲模式")
    }
    return

    ;[Ctrl + F 強調物品區(熱鍵)]--------------------------------------------------------------------------------------------

}
~*<^F:: {
    global
    if (Toolbutton = 0) {
        Toolbutton := 1
        lastTextModeSource := "CTRLF"
        ShowTip("偵測到使用Ctrl + F ,已切換為文字模式")
        暫停讀秒循環喝水_Label()
    }
    return

    ;[滑鼠區(熱鍵)]---------------------------------------------------------------------------------------------------------

}
~*LButton:: {
    global
    if (開始時間 != "" && !GetKeyState("LButton", "P"))
        開始時間 := ""
    if 開始時間
        return
    開始時間 := A_TickCount
    Hotkey("*LButton up", 左鍵彈起標籤, "On")
    return

}
左鍵彈起標籤(*) {
    global
    Hotkey("*LButton up", 左鍵彈起標籤, "Off")
    時間長度 := A_TickCount - 開始時間
    if (時間長度 >= 100) {
        if (Toolbutton = 1) {
            Toolbutton := 0
            lastTextModeSource := ""
            ShowTip("偵測左鍵有長時間的按壓彈起,因此切換為遊戲模式")
        }
    }
    開始時間 := ""
    return

}
~*RButton:: {
    global
    if (WASD模式 != 1 && WASD模式 != "1" && WASD模式 != "true")
        return
    if (右鍵開始時間 != "" && !GetKeyState("RButton", "P"))
        右鍵開始時間 := ""
    if 右鍵開始時間
        return
    右鍵開始時間 := A_TickCount
    Hotkey("*RButton up", 右鍵彈起標籤, "On")
    return

}
右鍵彈起標籤(*) {
    global
    Hotkey("*RButton up", 右鍵彈起標籤, "Off")
    右鍵時間長度 := A_TickCount - 右鍵開始時間
    if (右鍵時間長度 >= 80 && Toolbutton = 1) {
        Toolbutton := 0
        lastTextModeSource := ""
        ShowTip("偵測右鍵長按（WASD模式），已切換為遊戲模式")
    }
    右鍵開始時間 := ""
    return

}
~<!<^LButton:: {
    global
    if (Toolbutton = 0) {
        Toolbutton := 1
        lastTextModeSource := "PASTE"
        ShowTip("偵測到物品貼上,已切換為文字模式")
        暫停讀秒循環喝水_Label()
    }
    return

    ;[滑鼠連點區(熱鍵)]------------------------------------------------------------------------------------------------------

}
~*^LButton:: {
    global
    if (連點模式 = "[Ctrl + 左鍵]" || 連點模式 = "[Ctrl / Shift + 左鍵]")
        RunAutoClickLoop()
    return

}
~*+LButton:: {
    global
    if (連點模式 = "[Shift + 左鍵]" || 連點模式 = "[Ctrl / Shift + 左鍵]")
        RunAutoClickLoop()
    return

}
~*^LButton Up::
~*+LButton Up:: {
    global clickStop
    clickStop := true
    return
}
~*MButton:: {
    global
    if (IsSkillTriggerConfigured("MButton"))
        HandleSkillKey("MButton")
    if (連點模式 = "滑鼠滾輪按壓") {
        loop {
            if (!WinActive("ahk_group PoEGames") || !(GetKeyState("MButton") || GetKeyState("MButton", "P")))
                break
            Click
            Sleep(滑鼠連點速度)
        }
    }
    return

    ;[滑鼠連點設置數據讀取]------------------------------------------------------------------------------------------------------

}
讀取滑鼠連點速度(*) {
    global
    sec := GetProfileIniSection("按鍵模式切換")
    滑鼠連點速度 := IniRead("sidtooldata.ini", sec, "滑鼠連點速度", "")
    if (滑鼠連點速度 = "error")
        滑鼠連點速度 := 25
    return

}
讀取連點模式(*) {
    global
    sec := GetProfileIniSection("按鍵模式切換")
    連點模式 := IniRead("sidtooldata.ini", sec, "連點模式", "[Ctrl / Shift + 左鍵]")
    if (連點模式 = "ERROR" || 連點模式 = "")
        連點模式 := "[Ctrl / Shift + 左鍵]"
    return

    ;[Ins循環技能區(熱鍵)]------------------------------------------------------------------------------------------

}
HK_Insert_Label(*) {
    global
    if (Toolbutton = 1) {
        ShowTip("您現在是文字模式，已忽略循環技能切換")
        return
    }
    safeZonePausedLoop := false
    (StopUser = 0 ? (StopUser := 1, ShowTip("循環技能已開啟")) : (StopUser := 0, ShowTip("循環技能已關閉")))
    if (循環技能1 = "error" or 循環技能2 = "error" or 循環技能3 = "error" or 循環技能時間1 = "error" or 循環技能時間2 = "error" or 循環技能時間3 =
        "error") {
        StopUser := 0
        ShowTip("⚠️ 尚未完成循環技能設置，已為您開啟「⚔️ 技能連段與循環」...", 4000)
        OpenUISection("loop")
        return
    }
    if (StopUser = 1) {
        SetTimer(循環技能計時1, 0)
        SetTimer(循環技能計時2, 0)
        SetTimer(循環技能計時3, 0)
        if (Format("{:U}", Trim(循環技能時間1)) != "OFF" && 循環技能時間1 > 0) {
            循環技能計時1()
            SetTimer(循環技能計時1, 循環技能時間1)
        }
        if (Format("{:U}", Trim(循環技能時間2)) != "OFF" && 循環技能時間2 > 0) {
            循環技能計時2()
            SetTimer(循環技能計時2, 循環技能時間2)
        }
        if (Format("{:U}", Trim(循環技能時間3)) != "OFF" && 循環技能時間3 > 0) {
            循環技能計時3()
            SetTimer(循環技能計時3, 循環技能時間3)
        }
        return
    }
    if (StopUser = 0) {
        關閉循環技能_Label()
        return
    }
    return
}

RunLoopSkillSlot(skillRaw, timeRaw) {
    if (!IsGameInputAllowed())
        return
    tUpper := Format("{:U}", Trim(timeRaw))
    if (tUpper = "OFF" || tUpper = "" || tUpper = "ERROR")
        return
    k := NormalizeSkillKeyName(skillRaw)
    if (!IsValidSkillKeyName(k))
        return
    if (!GetKeyState("Ctrl", "P") && !GetKeyState("Shift", "P"))
        SendComboSkillKey(k)
}

ReleaseLoopSkillKey(skillRaw, timeRaw) {
    tUpper := Format("{:U}", Trim(timeRaw))
    if (tUpper = "OFF" || tUpper = "" || tUpper = "ERROR")
        return
    k := NormalizeSkillKeyName(skillRaw)
    if (IsValidSkillKeyName(k))
        Send("{" . k . " up}")
}

循環技能計時1(*) {
    global
    RunLoopSkillSlot(循環技能1, 循環技能時間1)
    return

}
循環技能計時2(*) {
    global
    RunLoopSkillSlot(循環技能2, 循環技能時間2)
    return

}
循環技能計時3(*) {
    global
    RunLoopSkillSlot(循環技能3, 循環技能時間3)
    return

}
關閉循環技能_Label(*) {
    global
    SetTimer(循環技能計時1, 0)
    SetTimer(循環技能計時2, 0)
    SetTimer(循環技能計時3, 0)
    ReleaseLoopSkillKey(循環技能1, 循環技能時間1)
    ReleaseLoopSkillKey(循環技能2, 循環技能時間2)
    ReleaseLoopSkillKey(循環技能3, 循環技能時間3)
    return
}

;[Ins循環技能數據儲存與讀取]------------------------------------------------------------------------------------------

儲存循環技能設置(*) {
    global
    sec := GetProfileIniSection("循環技能")
    IniWrite(循環技能1, "sidtooldata.ini", sec, "循環技能1")
    IniWrite(循環技能2, "sidtooldata.ini", sec, "循環技能2")
    IniWrite(循環技能3, "sidtooldata.ini", sec, "循環技能3")
    IniWrite(循環技能時間1, "sidtooldata.ini", sec, "循環技能時間1")
    IniWrite(循環技能時間2, "sidtooldata.ini", sec, "循環技能時間2")
    IniWrite(循環技能時間3, "sidtooldata.ini", sec, "循環技能時間3")
    return

}
讀取循環技能設置(*) {
    global
    sec := GetProfileIniSection("循環技能")
    循環技能1 := IniRead("sidtooldata.ini", sec, "循環技能1", "")
    循環技能2 := IniRead("sidtooldata.ini", sec, "循環技能2", "")
    循環技能3 := IniRead("sidtooldata.ini", sec, "循環技能3", "")
    循環技能時間1 := IniRead("sidtooldata.ini", sec, "循環技能時間1", "")
    循環技能時間2 := IniRead("sidtooldata.ini", sec, "循環技能時間2", "")
    循環技能時間3 := IniRead("sidtooldata.ini", sec, "循環技能時間3", "")
    return

    ;[End快速組隊(熱鍵)]------------------------------------------------------------------------------------------------------------

}
HK_End_Label(*) {
    global
    if (快速組隊提醒 = "關閉") {
        ClipSaved := ClipboardAll()
        獲取對方id()
        if (移除後完好的ID = "") {
            A_Clipboard := ClipSaved
            ClipSaved := ""
            ShowTip("⚠️ 未偵測到可邀請的密語玩家 ID", 3500)
            return
        }
        WinActivate("ahk_group PoEGames")
        WinWaitActive("ahk_group PoEGames", , 1)
        SendChatSlashCommand("/invite " . 移除後完好的ID)
        A_Clipboard := ClipSaved
        ClipSaved := ""
    }
    else {
        if (pendingPartyInviteId != "" && (A_TickCount - pendingPartyInviteTick) <= 10000) {
            targetId := pendingPartyInviteId
            pendingPartyInviteId := ""
            pendingPartyInviteTick := 0
            WinActivate("ahk_group PoEGames")
            WinWaitActive("ahk_group PoEGames", , 1)
            SendChatSlashCommand("/invite " . targetId)
            ShowTip("📨 已送出組隊邀請：/invite " . targetId, 3000)
            return
        }
        ClipSaved := ClipboardAll()
        獲取對方id()
        A_Clipboard := ClipSaved
        ClipSaved := ""
        if (移除後完好的ID = "") {
            pendingPartyInviteId := ""
            pendingPartyInviteTick := 0
            ShowTip("⚠️ 未偵測到可邀請的密語玩家 ID", 3500)
            return
        }
        pendingPartyInviteId := 移除後完好的ID
        pendingPartyInviteTick := A_TickCount
        hkEndDisp := FormatHotkeyDisplay(快捷鍵_End, "End")
        ShowTip("🤝 待確認組隊玩家：【" . 移除後完好的ID . "】`r10 秒內再按一次 [" . hkEndDisp . "] 送出邀請，按 Esc 取消", 10000)
    }
    return

}
獲取對方id(*) {
    global
    A_Clipboard := ""
    Send("^{enter}")
    Sleep(25)
    Send("^{a}")
    Sleep(20)
    Send("^{c}")
    ClipWait(0.25)
    copiedChat := A_Clipboard
    Send("{enter}")
    移除後完好的ID := ""
    if (RegExMatch(copiedChat, "^@([^\s]+)", &mId))
        移除後完好的ID := Trim(mId[1])
    return

}
HK_WinEnd_ModeLabel(*) {
    global
    if (快速組隊提醒 = "開啟")
        快速組隊提醒 := "關閉"
    else
        快速組隊提醒 := "開啟"
    sec := GetProfileIniSection("按鍵模式切換")
    IniWrite(快速組隊提醒, "sidtooldata.ini", sec, "快速組隊提醒")
    ShowTip("快速組隊提醒功能已變更為: " . 快速組隊提醒)
    try {
        WebCallJS("syncDataFromAHK")
    }
    return

}
讀取快速組隊提醒功能_Label(*) {
    global
    sec := GetProfileIniSection("按鍵模式切換")
    快速組隊提醒 := IniRead("sidtooldata.ini", sec, "快速組隊提醒", "")
    return

    ;[F1返回角色(熱鍵)]------------------------------------------------------------------------------------------------------------

}
HK_F1_Label(*) {
    global
    if (Toolbutton = 1) {
        ShowTip(GetTextModeExitHint())
    }
    else {
        if (F1模式 = "error" || F1模式 = "") {
            hkF1Disp := FormatHotkeyDisplay(快捷鍵_F1, "F1")
            ShowTip("ℹ️ 尚未選擇返角模式，請按 Win + " . hkF1Disp . " 切換或於設定視窗調整。", 4000)
            return
        }
        if (F1模式 = "返角模式")
            返角()
        if (F1模式 = "原始鍵盤模式") {
            cleanF1Key := CleanKeyName(快捷鍵_F1)
            Send("{" . cleanF1Key . "}")
        }
    }
    return

}
HK_WinF1_ModeLabel(*) {
    global
    if (F1模式 = "返角模式")
        F1模式 := "原始鍵盤模式"
    else
        F1模式 := "返角模式"
    sec := GetProfileIniSection("按鍵模式切換")
    IniWrite(F1模式, "sidtooldata.ini", sec, "F1模式")
    ShowTip("F1按鍵已變更為: " . F1模式)
    try {
        WebCallJS("syncDataFromAHK")
    }
    return

    ;[F1返回角色(指令)]------------------------------------------------------------------------------------------------------

}
返角(*) {
    global
    Critical
    暫停讀秒循環喝水_Label()
    BlockInput On
    Send("{Enter}")
    Sleep(100)
    Send("{NumpadDiv}")
    Send("{Shift down}")
    Send("exit")
    Send("{Shift up}")
    Send("{Enter}")
    BlockInput Off
    ShowTip("3秒後自動Enter登入")
    Sleep(1000)
    ShowTip("2秒後自動Enter登入")
    Sleep(1000)
    ShowTip("1秒後自動Enter登入")
    Sleep(1000)
    ShowTip("0秒後自動Enter登入")
    if WinActive("ahk_group PoEGames")
        Send("{Enter}")
    return

}
讀取F1按鍵模式(*) {
    global
    sec := GetProfileIniSection("按鍵模式切換")
    F1模式 := IniRead("sidtooldata.ini", sec, "F1模式", "")
    return

    ;[F2回復模式(熱鍵)]------------------------------------------------------------------------------------------------------

}
HK_F2_Label(*) {
    global
    if (Toolbutton = 1) {
        ShowTip(GetTextModeExitHint())
    }
    else {
        if (回復模式 = "error" || 回復模式 = "") {
            hkF2Disp := FormatHotkeyDisplay(快捷鍵_F2, "F2")
            ShowTip("ℹ️ 尚未選擇回復模式，請按 Win + " . hkF2Disp . " 切換或於設定視窗調整。", 4000)
            return
        }
        if (回復模式 = "暫離") {
            if (StopUser = 0) {
                暫離()
            }
            if (StopUser = 1) {
                StopUser := 0
                關閉循環技能_Label()
                hkInsDisp := FormatHotkeyDisplay(快捷鍵_Insert, "Insert")
                ShowTip("已關閉 [" . hkInsDisp . "] 技能循環，進入暫離狀態。 ")
                暫離()
            }
        }
        if (回復模式 = "勿擾")
            勿擾()
        if (回復模式 = "自動回復") {
            if (自動回復內容 = "error" || Trim(自動回復內容) = "") {
                ShowTip("⚠️ 尚未設定自動回復內容，請於「⚙️ 總覽與快速開關 → 💬 快速指令」填寫。", 4000)
                OpenUISection("intro")
                return
            }
            else {
                自動回復()
            }
        }
        return

    }
    return

}
SendChatSlashCommand(cmdText) {
    cleanCmd := RegExReplace(cmdText, "[\r\n]+", " ")
    ReleaseInputModifiers()
    BlockInput On
    Send("{Enter}")
    Sleep(55)
    Send("{Text}" . cleanCmd)
    Sleep(45)
    Send("{Enter}")
    BlockInput Off
}

暫離(*) {
    global
    extraMsg := (自動回復內容 != "error") ? Trim(自動回復內容) : ""
    SendChatSlashCommand(extraMsg != "" ? ("/afk " . extraMsg) : "/afk")
    return

}
勿擾(*) {
    global
    extraMsg := (自動回復內容 != "error") ? Trim(自動回復內容) : ""
    SendChatSlashCommand(extraMsg != "" ? ("/dnd " . extraMsg) : "/dnd")
    return

}
自動回復(*) {
    global
    SendChatSlashCommand("/autoreply " . 自動回復內容)
    return

}
HK_WinF2_ModeLabel(*) {
    global
    if (回復模式 = "暫離")
        回復模式 := "勿擾"
    else if (回復模式 = "勿擾")
        回復模式 := "自動回復"
    else
        回復模式 := "暫離"
    sec := GetProfileIniSection("按鍵模式切換")
    IniWrite(回復模式, "sidtooldata.ini", sec, "回復模式")
    ShowTip("F2回復模式已切換為: " . 回復模式)
    try {
        WebCallJS("syncDataFromAHK")
    }
    return

}
讀取回復模式(*) {
    global
    sec := GetProfileIniSection("按鍵模式切換")
    回復模式 := IniRead("sidtooldata.ini", sec, "回復模式", "")
    return

}
讀取自動回復內容(*) {
    global
    自動回復內容 := IniRead("sidtooldata.ini", "設定自動回復內容", "自動回復內容", "")
    return

    ;[F3清空背包區(熱鍵)]------------------------------------------------------------------------------------------------------------

}
HK_F3_Label(*) {
    global
    if (Toolbutton = 1) {
        ShowTip(GetTextModeExitHint())
    }
    else {
        Critical
        if (背包左上_X = "error" or 背包右下_X = "error" or 背包左上_X = "ERROR" or 背包右下_X = "ERROR" or 背包左上_X = "" or 背包右下_X = "" or
            背包左上_X = "未設定" or 背包右下_X = "未設定" or !RegExMatch(背包左上_X, "^\d+$") or !RegExMatch(背包右下_X, "^\d+$")) {
            ShowTip("⚠️ 尚未設定背包首末格座標，已為您開啟「📍 座標與顏色定位」...", 4500)
            OpenUISection("anchor")
            return
        }
        if (activeGameProfile = "PoE1" && 清包模式 != "變更顏色定位" && (補充傳送卷軸 = 1 || 補充傳送卷軸 = "1" || 補充傳送卷軸 = "true")) {
            if (!RefillPortalScroll())
                return
        }
        if (InStr(清包模式, "按壓")) {
            一鍵清包()
        }
        if (InStr(清包模式, "自動")) {
            一鍵清包()
        }
        if (InStr(清包模式, "掃描")) {
            if (背包初始顏色.Get(1, "error") = "error" and 背包初始顏色.Get(2, "error") = "error") {
                ShowTip("⚠️ 掃描式清包尚未校準空背包背景色！請清空背包後至「🎒 清包設置 → 📸 擷取空背包背景色」。", 5000)
                return
            }
            else {
                快速掃描並存倉()
            }
        }
        if (清包模式 = "變更顏色定位") {
            快速掃描背包顏色並儲存()
            return
        }
        return
    }
    return

}
HK_WinF3_ModeLabel(*) {
    global
    if (清包模式 = "按壓式")
        清包模式 := "自動式"
    else if (清包模式 = "自動式")
        清包模式 := "掃描式"
    else
        清包模式 := "按壓式"
    sec := GetProfileIniSection("按鍵模式切換")
    IniWrite(清包模式, "sidtooldata.ini", sec, "清包模式")
    ShowTip("F3清包模式已變更為: " . 清包模式)
    try {
        WebCallJS("syncDataFromAHK")
    }
    return

}
讀取F3按鍵模式(*) {
    global
    sec := GetProfileIniSection("按鍵模式切換")
    清包模式 := IniRead("sidtooldata.ini", sec, "清包模式", "自動式")
    if (清包模式 = "ERROR" || 清包模式 = "")
        清包模式 := "自動式"
    else if (InStr(清包模式, "快搜") || 清包模式 = "掃描快搜翻頁")
        清包模式 := "掃描式"
    return

}
讀取清包保留格(*) {
    global
    sec := GetProfileIniSection("清包設置")
    清包保留格 := IniRead("sidtooldata.ini", sec, "清包保留格", A_Space)
    if (清包保留格 = "ERROR")
        清包保留格 := ""
    清包保留格 := Trim(清包保留格)
    tolStr := Trim(IniRead("sidtooldata.ini", sec, "清包掃描容許值", "14"))
    if (IsInteger(tolStr) && Integer(tolStr) >= 4 && Integer(tolStr) <= 40)
        清包掃描容許值 := Integer(tolStr)
    else
        清包掃描容許值 := 14
    global 清包保留Array := Map()
    loop 60
        清包保留Array[A_Index] := 0
    if (清包保留格 != "") {
        loop parse, 清包保留格, "," {
            idxStr := Trim(A_LoopField)
            if (IsInteger(idxStr)) {
                idx := Integer(idxStr)
                if (idx >= 1 && idx <= 60)
                    清包保留Array[idx] := 1
            }
        }
    }
    return

}
儲存清包保留格(*) {
    global
    sec := GetProfileIniSection("清包設置")
    IniWrite(清包保留格, "sidtooldata.ini", sec, "清包保留格")
    return

}
讀取補充傳送卷軸設置(*) {
    global
    sec := GetProfileIniSection("清包設置")
    補充傳送卷軸 := IniRead("sidtooldata.ini", sec, "補充傳送卷軸", "0")
    傳送卷軸_X := IniRead("sidtooldata.ini", sec, "傳送卷軸_X", "0")
    傳送卷軸_Y := IniRead("sidtooldata.ini", sec, "傳送卷軸_Y", "0")
    return
}

RefillPortalScroll() {
    global 傳送卷軸_X, 傳送卷軸_Y
    if (傳送卷軸_X <= 0 || 傳送卷軸_Y <= 0) {
        ShowTip("⚠️ 已啟用補充傳送卷軸，請先於「清包設置」抓取傳送卷軸座標！")
        return false
    }
    ; 加強移動與按壓停留時間，避免 SetMouseDelay, -1 造成 Ctrl+點擊漏接而變成先清倉
    MouseMove(傳送卷軸_X, 傳送卷軸_Y, 0)
    Sleep(60)
    Send("{Ctrl down}")
    Sleep(50)
    Click("Down")
    Sleep(35)
    Click("Up")
    Sleep(50)
    Send("{Ctrl up}")
    Sleep(80)
    return true
}

;[F3快速掃描背包區].............................................................................................................................

讀取背包初始顏色(*) {
    global
    背包初始顏色 := Map()
    loop 60
        背包初始顏色[A_Index] := "error"
    sec := GetProfileIniSection("快速掃描顏色")
    colorSection := IniRead("sidtooldata.ini", sec, , "")
    if (colorSection != "" && colorSection != "ERROR") {
        loop parse, colorSection, "`n", "`r" {
            if (RegExMatch(A_LoopField, "^背包初始顏色(\d+)=(.*)$", &m))
                背包初始顏色[Integer(m[1])] := m[2]
        }
    }
    return

}
MoveCursorOutsideBagForSnapshot() {
    global 掃描開始左上_X, 掃描開始左上_Y, 掃描開始右下_X, 掃描開始右下_Y, 背包步長_X, 背包步長_Y
    padX := Max(24, Round(背包步長_X * 0.6))
    padY := Max(24, Round(背包步長_Y * 0.6))
    MouseGetPos(&mx, &my)
    if (mx >= 掃描開始左上_X - padX && mx <= 掃描開始右下_X + padX && my >= 掃描開始左上_Y - padY && my <= 掃描開始右下_Y + padY) {
        safeX := Max(2, Round(掃描開始左上_X - padX - 8))
        safeY := Max(2, Round(掃描開始左上_Y - padY - 8))
        MouseMove(safeX, safeY, 0)
        Sleep(40)
    }
}

CaptureBagGridColors(sampleMulti := false) {
    global 掃描開始左上_X, 掃描開始左上_Y, 掃描開始右下_X, 掃描開始右下_Y, 掃描水平數量, 掃描垂直數量, 背包步長_X, 背包步長_Y
    colors := []
    dx := Max(3, Round(背包步長_X * 0.22))
    dy := Max(3, Round(背包步長_Y * 0.22))
    x0 := Max(0, Round(掃描開始左上_X) - dx - 2)
    y0 := Max(0, Round(掃描開始左上_Y) - dy - 2)
    w := Max(1, Round(掃描開始右下_X - x0) + dx + 4)
    h := Max(1, Round(掃描開始右下_Y - y0) + dy + 4)
    hdcScreen := DllCall("GetDC", "Ptr", 0, "Ptr")
    hdcMem := DllCall("CreateCompatibleDC", "Ptr", hdcScreen, "Ptr")
    hbm := DllCall("CreateCompatibleBitmap", "Ptr", hdcScreen, "Int", w, "Int", h, "Ptr")
    hOld := DllCall("SelectObject", "Ptr", hdcMem, "Ptr", hbm, "Ptr")
    DllCall("BitBlt", "Ptr", hdcMem, "Int", 0, "Int", 0, "Int", w, "Int", h, "Ptr", hdcScreen, "Int", x0, "Int", y0,
        "UInt", 0x00CC0020)
    offsets := sampleMulti ? [[-dx, -dy], [0, -dy], [dx, -dy], [-dx, 0], [0, 0], [dx, 0], [-dx, dy], [0, dy], [dx, dy]] :
        [[0, 0]]
    loop 掃描水平數量 {
        colIdx := A_Index
        cx := Round(掃描開始左上_X + (colIdx - 1) * 背包步長_X) - x0
        loop 掃描垂直數量 {
            rowIdx := A_Index
            cy := Round(掃描開始左上_Y + (rowIdx - 1) * 背包步長_Y) - y0
            if (!sampleMulti) {
                bgr := DllCall("GetPixel", "Ptr", hdcMem, "Int", cx, "Int", cy, "UInt")
                colors.Push(Format("0x{:02X}{:02X}{:02X}", bgr & 0xFF, (bgr >> 8) & 0xFF, (bgr >> 16) & 0xFF))
            }
            else {
                pts := []
                for _, off in offsets {
                    px := Max(0, Min(w - 1, cx + off[1]))
                    py := Max(0, Min(h - 1, cy + off[2]))
                    bgr := DllCall("GetPixel", "Ptr", hdcMem, "Int", px, "Int", py, "UInt")
                    pts.Push(Format("0x{:02X}{:02X}{:02X}", bgr & 0xFF, (bgr >> 8) & 0xFF, (bgr >> 16) & 0xFF))
                }
                colors.Push(pts)
            }
        }
    }
    DllCall("SelectObject", "Ptr", hdcMem, "Ptr", hOld)
    DllCall("DeleteObject", "Ptr", hbm)
    DllCall("DeleteDC", "Ptr", hdcMem)
    DllCall("ReleaseDC", "Ptr", 0, "Ptr", hdcScreen)
    return colors
}

IsBagSlotOccupied(slotSamples, baseColor, tolerance := 14) {
    if (baseColor = "" || baseColor = "error" || baseColor = "ERROR")
        return true
    if !IsObject(slotSamples)
        return !IsColorWithinTolerance(slotSamples, baseColor, tolerance)
    for _, c in slotSamples {
        if (!IsColorWithinTolerance(c, baseColor, tolerance))
            return true
    }
    return false
}

快速掃描背包顏色並儲存(*) {
    global
    MoveCursorOutsideBagForSnapshot()
    ToolTip("開始掃描背包顏色...", 0, 0, 1)
    掃描顏色Array := CaptureBagGridColors(false)
    for idx, val in 掃描顏色Array
        背包初始顏色[idx] := val
    ToolTip("", , , 1)
    ; 掃描完成後批次寫入 INI
    sec := GetProfileIniSection("快速掃描顏色")
    for idx, val in 掃描顏色Array
        IniWrite(val, "sidtooldata.ini", sec, "背包初始顏色" . idx)
    ShowTip("✅ 已完成 60 格空背包背景色擷取與儲存！", 4000)
    return

}
AhkCalibrateBagColors(mainWv) {
    global 背包左上_X, 背包右下_X, 背包步長_X, 背包步長_Y, lastUISection
    if (背包左上_X = "error" || 背包左上_X = "" || 背包右下_X = "error" || 背包右下_X = "" || 背包步長_X <= 0 || 背包步長_Y <= 0) {
        ShowTip("⚠️ 請先至「📍 座標與顏色定位」抓取背包首末格座標！", 4000)
        return
    }
    mainWv.Hide()
    if WinExist("ahk_group PoEGames") {
        WinActivate("ahk_group PoEGames")
        WinWaitActive("ahk_group PoEGames", , 1)
    }
    Sleep(250)
    快速掃描背包顏色並儲存()
    try {
        WebCallJS("syncDataFromAHK")
    }
    OpenUISection(lastUISection != "" ? lastUISection : "clearbag")
}

AhkPreviewClearBagScan(mainWv) {
    global 背包左上_X, 背包右下_X, 背包步長_X, 背包步長_Y, 掃描開始左上_X, 掃描開始左上_Y
    global 掃描水平數量, 掃描垂直數量, 清包保留Array, 背包初始顏色, 清包掃描容許值
    if (背包左上_X = "error" || 背包左上_X = "" || 背包右下_X = "error" || 背包右下_X = "" || 背包步長_X <= 0 || 背包步長_Y <= 0) {
        ShowTip("⚠️ 請先至「📍 座標與顏色定位」抓取背包首末格座標！", 4000)
        return
    }
    if (!IsObject(背包初始顏色) || 背包初始顏色.Count < 60) {
        ShowTip("⚠️ 請先點擊「📸 擷取空背包背景色」完成校準！", 4000)
        return
    }
    mainWv.Hide()
    FocusGameForOverlay()
    Sleep(250)
    CoordMode("Pixel", "Screen")
    MoveCursorOutsideBagForSnapshot()
    snapColors := CaptureBagGridColors(true)
    markers := []
    hitCnt := 0
    emptyCnt := 0
    keptCnt := 0
    slotIdx := 0
    tol := IsInteger(清包掃描容許值) ? Integer(清包掃描容許值) : 14
    loop 掃描水平數量 {
        PosX := Round(掃描開始左上_X + (A_Index - 1) * 背包步長_X)
        loop 掃描垂直數量 {
            slotIdx++
            PosY := Round(掃描開始左上_Y + (A_Index - 1) * 背包步長_Y)
            if (清包保留Array[slotIdx]) {
                keptCnt++
                markers.Push({ x: PosX, y: PosY, label: "", color: "FACC15", isGridDot: true })
            }
            else if (IsBagSlotOccupied(snapColors[slotIdx], 背包初始顏色.Get(slotIdx, "error"), tol)) {
                hitCnt++
                markers.Push({ x: PosX, y: PosY, label: "", color: "22C55E", isGridDot: true })
            }
            else {
                emptyCnt++
                markers.Push({ x: PosX, y: PosY, label: "", color: "64748B", isGridDot: true })
            }
        }
    }
    ShowPointPreviewMarkers(markers, 6500, true, "👁️ 試掃預覽：綠=物品(" . hitCnt . ")  灰=空位(" . emptyCnt . ")  黃=保留(" . keptCnt . ") — 按 Esc 返回")
}

一鍵清包(*) {
    global
    cleanF3Key := CleanKeyName(快捷鍵_F3)
    if (InStr(清包模式, "按壓"))
        ToolTip("鬆開[" . cleanF3Key . "]停止。", 0, 22, 3)
    else if (InStr(清包模式, "自動"))
        ToolTip("按[Esc]或[~]停止。", 0, 22, 3)
    clickedCnt := 0
    keptCnt := 0
    Send("{ctrl down}")
    loop 掃描水平數量 {
        colIdx := A_Index
        PosX := Round(掃描開始左上_X + (colIdx - 1) * 背包步長_X)
        if (InStr(清包模式, "按壓")) {
            if not (GetKeyState(cleanF3Key, "P")) {
                Send("{ctrl up}")
                Send("{" . cleanF3Key . " up}")
                ToolTip("", , , 3)
                return
            }
        }
        if (InStr(清包模式, "自動")) {
            if (GetKeyState("Esc", "P") || GetKeyState("~", "P")) {
                Send("{" . cleanF3Key . " up}")
                Send("{ctrl up}")
                ToolTip("", , , 3)
                return
            }
        }
        loop 掃描垂直數量 {
            rowIdx := A_Index
            slotIdx := (colIdx - 1) * 掃描垂直數量 + rowIdx
            if (清包保留Array[slotIdx]) {
                keptCnt++
                continue
            }
            PosY := Round(掃描開始左上_Y + (rowIdx - 1) * 背包步長_Y)
            MouseClick(, PosX, PosY, 1, 0)
            clickedCnt++
            if (InStr(清包模式, "按壓")) {
                if not (GetKeyState(cleanF3Key, "P")) {
                    Send("{ctrl up}")
                    Send("{" . cleanF3Key . " up}")
                    ToolTip("", , , 3)
                    return
                }
            }
            if (InStr(清包模式, "自動")) {
                if (GetKeyState("Esc", "P") || GetKeyState("~", "P")) {
                    Send("{" . cleanF3Key . " up}")
                    Send("{ctrl up}")
                    ToolTip("", , , 3)
                    return
                }
            }
        }
    }
    ToolTip("", , , 3)
    Send("{ctrl up}")
    ShowTip("🎒 清包完成：共點擊 " . clickedCnt . " 格（略過保留 " . keptCnt . " 格）", 3000)
    return

}
快速掃描並存倉(*) {
    global
    hasCalibrated := false
    loop 60 {
        cVal := 背包初始顏色.Get(A_Index, "error")
        if (cVal != "" && cVal != "error" && cVal != "ERROR") {
            hasCalibrated := true
            break
        }
    }
    if (!hasCalibrated) {
        ShowTip("⚠️ 尚未校準目前代別的「空背包背景色」，請先至【清包設置】清空背包並點選擷取！", 5000)
        OpenUISection("clearbag")
        return
    }
    迴圈狀態 := 0
    clickedCnt := 0
    keptCnt := 0
    emptyCnt := 0
    CoordMode("Pixel", "Screen")
    MoveCursorOutsideBagForSnapshot()
    ToolTip("掃描背包並存倉中，按[Esc]或[~]停止。", 0, 0, 1)
    global 存倉掃描顏色Array := CaptureBagGridColors(true)
    Send("{ctrl down}")
    loop 掃描水平數量 {
        if (GetKeyState("Esc", "P") || GetKeyState("~", "P")) {
            Send("{ctrl up}")
            Send("{Shift up}")
            ToolTip("", , , 3)
            ToolTip("", , , 2)
            ToolTip("", , , 1)
            return
        }
        colIdx := A_Index
        PosX := Round(掃描開始左上_X + (colIdx - 1) * 背包步長_X)
        loop 掃描垂直數量 {
            rowIdx := A_Index
            if (GetKeyState("Esc", "P") || GetKeyState("~", "P")) {
                Send("{ctrl up}")
                Send("{Shift up}")
                ToolTip("", , , 3)
                ToolTip("", , , 2)
                ToolTip("", , , 1)
                return
            }
            迴圈狀態 := 迴圈狀態 + 1
            if (清包保留Array[迴圈狀態]) {
                keptCnt++
                continue
            }
            if (IsBagSlotOccupied(存倉掃描顏色Array[迴圈狀態], 背包初始顏色.Get(迴圈狀態, "error"), Integer(清包掃描容許值))) {
                PosY := Round(掃描開始左上_Y + (rowIdx - 1) * 背包步長_Y)
                MouseClick(, PosX, PosY, 1, 0)
                clickedCnt++
            }
            else {
                emptyCnt++
            }
        }
    }
    ToolTip("", , , 3)
    ToolTip("", , , 2)
    ToolTip("", , , 1)
    ShowTip("🎒 掃描清包完成：點擊 " . clickedCnt . " 格（保留 " . keptCnt . "／空位 " . emptyCnt . " 格）", 3500)
    Send("{ctrl up}")
    return

    ;[F7座標定位區]------------------------------------------------------------------------------------------------------

}
FormatHotkeyDisplay(hkStr, fallback := "F7") {
    s := RegExReplace(Trim(hkStr), "^[~*$]+", "")
    if (s = "")
        return fallback
    mods := ""
    if InStr(s, "#")
        mods .= "Win + "
    if InStr(s, "^")
        mods .= "Ctrl + "
    if InStr(s, "!")
        mods .= "Alt + "
    if InStr(s, "+")
        mods .= "Shift + "
    keyPart := RegExReplace(s, "[#^!+]", "")
    uKey := Format("{:U}", keyPart)
    if (uKey = "SPACE")
        keyPart := "Space"
    else if (uKey = "MBUTTON")
        keyPart := "滑鼠中鍵"
    else if (uKey = "XBUTTON1")
        keyPart := "滑鼠側鍵1"
    else if (uKey = "XBUTTON2")
        keyPart := "滑鼠側鍵2"
    else if (StrLen(keyPart) = 1 && keyPart >= "a" && keyPart <= "z")
        keyPart := uKey
    return (keyPart != "") ? (mods . keyPart) : fallback
}

HK_WinF7_ModeLabel(*) {
    global
    hkF7Disp := FormatHotkeyDisplay(快捷鍵_F7, "F7")
    ShowTip("ℹ️ 目前的抓取座標熱鍵為 [" . hkF7Disp . "]，請直接按該鍵觸發（無 Win 組合切換模式）。", 3000)
    return

}
HK_F7_Label(*) {
    global
    if (捕捉模式 = 1) {
        SetTimer(UpdateCaptureOverlay, 0)
        HideCaptureOverlay()
        MouseGetPos(&capX, &capY)
        capC := PixelGetColor(capX, capY)
        ShowTip("")
        if (捕捉類型 = "color") {
            if (捕捉代號 = 5 || 捕捉代號 = 6) {
                ; F7 抓點當下探測左右同色安全寬度，確保基準點未貼邊或點到雜訊
                leftSpan := 0
                loop 20 {
                    testX := capX - (A_Index * 6)
                    if (testX < 0)
                        break
                    testC := PixelGetColor(testX, capY)
                    if !IsColorWithinTolerance(testC, capC, 20)
                        break
                    leftSpan += 6
                }
                rightSpan := 0
                loop 20 {
                    testX := capX + (A_Index * 6)
                    testC := PixelGetColor(testX, capY)
                    if !IsColorWithinTolerance(testC, capC, 20)
                        break
                    rightSpan += 6
                }
                totalSpan := leftSpan + rightSpan
                if (totalSpan < 24) {
                    ShowTip("⚠️ 偵測到的背景同色寬度過窄 (" . totalSpan . "px)，可能點到邊框或雜訊，建議重抓輸入框內側！")
                }
                else {
                    ; 若基準點過度貼近單側邊緣，自動向內側安全區微調
                    if (leftSpan < 18 && rightSpan >= 36)
                        capX += 24
                    else if (rightSpan < 18 && leftSpan >= 36)
                        capX -= 24
                    ShowTip("已設定對話框(" . (捕捉代號 - 4) . ")偵測點，安全寬度約 " . totalSpan . "px")
                }
            }
            PosX := ["", "", "", "", "顏色5_X", "顏色6_X"]
            PosY := ["", "", "", "", "顏色5_Y", "顏色6_Y"]
            CosA := ["", "", "", "", "顏色5_C", "顏色6_C"]
            secColor := GetProfileIniSection("顏色座標")
            IniWrite(capX, "sidtooldata.ini", secColor, PosX[捕捉代號])
            IniWrite(capY, "sidtooldata.ini", secColor, PosY[捕捉代號])
            IniWrite(capC, "sidtooldata.ini", secColor, CosA[捕捉代號])
            座標顏色讀取()
        }
        else if (捕捉類型 = "bag") {
            PosX := ["背包左上_X", "背包右下_X"]
            PosY := ["背包左上_Y", "背包右下_Y"]
            CosA := ["背包左上_C", "背包右下_C"]
            secBag := GetProfileIniSection("背包定位")
            IniWrite(capX, "sidtooldata.ini", secBag, PosX[捕捉代號])
            IniWrite(capY, "sidtooldata.ini", secBag, PosY[捕捉代號])
            IniWrite(capC, "sidtooldata.ini", secBag, CosA[捕捉代號])
            讀取F7背包定位內容()
            背包運算作業()
        }
        else if (捕捉類型 = "haggle") {
            if (捕捉代號 = 1) {
                確認按鈕_X := capX
                確認按鈕_Y := capY
                IniWrite(capX, "sidtooldata.ini", "討價還價定位", "確認按鈕_X")
                IniWrite(capY, "sidtooldata.ini", "討價還價定位", "確認按鈕_Y")
                ShowTip("已設定討價還價【確認按鈕】座標: " . capX . ", " . capY)
            }
            else if (捕捉代號 = 2) {
                重骰按鈕_X := capX
                重骰按鈕_Y := capY
                IniWrite(capX, "sidtooldata.ini", "討價還價定位", "重骰按鈕_X")
                IniWrite(capY, "sidtooldata.ini", "討價還價定位", "重骰按鈕_Y")
                ShowTip("已設定討價還價【重骰按鈕】座標: " . capX . ", " . capY)
            }
            讀取討價還價定位()
        }
        else if (捕捉類型 = "gemSwap") {
            secGem := GetProfileIniSection("交換寶石定位")
            if (捕捉代號 = 1) {
                寶石1_X := capX
                寶石1_Y := capY
                IniWrite(capX, "sidtooldata.ini", secGem, "寶石1_X")
                IniWrite(capY, "sidtooldata.ini", secGem, "寶石1_Y")
                ShowTip("已設定【交換寶石1】座標: " . capX . ", " . capY)
            }
            else if (捕捉代號 = 2) {
                寶石2_X := capX
                寶石2_Y := capY
                IniWrite(capX, "sidtooldata.ini", secGem, "寶石2_X")
                IniWrite(capY, "sidtooldata.ini", secGem, "寶石2_Y")
                ShowTip("已設定【交換寶石2】座標: " . capX . ", " . capY)
            }
            讀取交換寶石定位()
        }
        else if (捕捉類型 = "craft") {
            craftKeys := ["洗詞目標", "洗詞改造", "洗詞增幅", "洗詞蛻變", "洗詞重鑄", "洗詞混沌", "洗詞點金", "洗詞瓦爾", "洗詞工匠", "洗詞連結", "洗詞幻色"]
            craftNames := ["目標裝備/地圖格", "改造石", "增幅石", "蛻變石", "重鑄石", "混沌石", "點金石", "瓦爾寶珠", "工匠石", "連結石", "幻色石"]
            cKey := craftKeys[捕捉代號]
            cName := craftNames[捕捉代號]
            if (cKey != "") {
                IniWrite(capX, "sidtooldata.ini", "自動洗詞定位", cKey . "_X")
                IniWrite(capY, "sidtooldata.ini", "自動洗詞定位", cKey . "_Y")
                ShowTip("已設定【" . cName . "】座標: " . capX . ", " . capY)
            }
            讀取洗詞設置()
        }
        else if (捕捉類型 = "portalScroll") {
            傳送卷軸_X := capX
            傳送卷軸_Y := capY
            secBag := GetProfileIniSection("清包設置")
            IniWrite(capX, "sidtooldata.ini", secBag, "傳送卷軸_X")
            IniWrite(capY, "sidtooldata.ini", secBag, "傳送卷軸_Y")
            ShowTip("已設定【傳送卷軸】座標: " . capX . ", " . capY)
            讀取補充傳送卷軸設置()
        }
        else if (捕捉類型 = "poe2Bench") {
            p2Keys := Map(1, "PoE2拆解", 5, "PoE2重鑄鈕", 6, "PoE2重鑄果", 7, "PoE2蛻變", 8, "PoE2增幅", 9, "PoE2點金", 10, "PoE2富豪",
                11, "PoE2崇高", 12, "PoE2瓦爾")
            p2K := p2Keys.Get(IsInteger(捕捉代號) ? Integer(捕捉代號) : 捕捉代號, "")
            p2N := GetAnchorDisplayName("poe2Bench", 捕捉代號)
            if (p2K != "") {
                IniWrite(capX, "sidtooldata.ini", "PoE2_工作台定位", p2K . "_X")
                IniWrite(capY, "sidtooldata.ini", "PoE2_工作台定位", p2K . "_Y")
                ShowTip("已設定 PoE 2【" . p2N . "】座標: " . capX . ", " . capY)
            }
            讀取PoE2設置()
        }
        else if (捕捉類型 = "skillHud") {
            idx := IsInteger(捕捉代號) ? Integer(捕捉代號) : 0
            if (idx >= 1 && idx <= 3) {
                secHud := GetProfileIniSection("技能HUD")
                IniWrite(capX, "sidtooldata.ini", secHud, "X" . idx)
                IniWrite(capY, "sidtooldata.ini", secHud, "Y" . idx)
                IniWrite(capC, "sidtooldata.ini", secHud, "C" . idx)
                讀取技能HUD設定()
                ShowTip("已設定技能 HUD 槽位 #" . idx . " 偵測點 (" . capX . ", " . capY . ")")
            }
        }
        else if (捕捉類型 = "lowHp") {
            secLowHp := GetProfileIniSection("低血警戒")
            IniWrite(capX, "sidtooldata.ini", secLowHp, "X")
            IniWrite(capY, "sidtooldata.ini", secLowHp, "Y")
            IniWrite(capC, "sidtooldata.ini", secLowHp, "C")
            讀取低血警戒設定()
            ShowTip("🩸 已設定低血／護盾警戒點 (" . capX . ", " . capY . ")")
        }
        try {
            WebCallJS("updateAnchorPoint", 捕捉類型, 捕捉代號, capX, capY, capC)
        } catch {
            WebCallJS("eval", "updateAnchorPoint('" . 捕捉類型 . "'," . 捕捉代號 . "," . capX . "," . capY . ",'" . capC . "')"
            )
        }
        try {
            WebCallJS("syncDataFromAHK")
        }
        if (捕捉類型 = "color" && (捕捉代號 = 5 || 捕捉代號 = 6)) {
            ; 短暫於最終採樣座標顯示亮青色鎖定框，讓使用者確認實際檢測區塊落點
            ShowCaptureOverlay(capX, capY, "00E5FF")
            Sleep(1000)
            HideCaptureOverlay()
        }
        if (IsObject(batchCaptureQueue) && batchCaptureQueue.Length > 0) {
            AdvanceBatchAnchorCapture(false)
            return
        }
        HideCaptureBanner()
        batchCaptureQueue := []
        batchCaptureTotal := 0
        DisarmOverlayCancelEsc()
        mainWv.Show()
        捕捉模式 := 0
    }
    return

}
讀取F7背包定位內容(*) {
    global
    sec := GetProfileIniSection("背包定位")
    背包左上_X := IniRead("sidtooldata.ini", sec, "背包左上_X", "")
    背包左上_Y := IniRead("sidtooldata.ini", sec, "背包左上_Y", "")
    背包左上_C := IniRead("sidtooldata.ini", sec, "背包左上_C", "")
    背包右下_X := IniRead("sidtooldata.ini", sec, "背包右下_X", "")
    背包右下_Y := IniRead("sidtooldata.ini", sec, "背包右下_Y", "")
    背包右下_C := IniRead("sidtooldata.ini", sec, "背包右下_C", "")
    return

}
讀取討價還價定位(*) {
    global
    確認按鈕_X := IniRead("sidtooldata.ini", "討價還價定位", "確認按鈕_X", "0")
    確認按鈕_Y := IniRead("sidtooldata.ini", "討價還價定位", "確認按鈕_Y", "0")
    重骰按鈕_X := IniRead("sidtooldata.ini", "討價還價定位", "重骰按鈕_X", "0")
    重骰按鈕_Y := IniRead("sidtooldata.ini", "討價還價定位", "重骰按鈕_Y", "0")
    return

}
讀取交換寶石定位(*) {
    global
    sec := GetProfileIniSection("交換寶石定位")
    寶石1_X := IniRead("sidtooldata.ini", sec, "寶石1_X", "0")
    寶石1_Y := IniRead("sidtooldata.ini", sec, "寶石1_Y", "0")
    寶石2_X := IniRead("sidtooldata.ini", sec, "寶石2_X", "0")
    寶石2_Y := IniRead("sidtooldata.ini", sec, "寶石2_Y", "0")
    寶石副手切換 := IniRead("sidtooldata.ini", sec, "副手切換", "0")
    return

}
背包運算作業(*) {
    global
    if (!RegExMatch(背包左上_X, "^\d+$") || !RegExMatch(背包右下_X, "^\d+$")) {
        掃描開始左上_X := 0
        掃描開始左上_Y := 0
        掃描開始右下_X := 0
        掃描開始右下_Y := 0
        背包步長_X := 0
        背包步長_Y := 0
        背包每格寬 := 0
        背包每格高 := 0
        return
    }
    掃描開始左上_X := 背包左上_X
    掃描開始左上_Y := 背包左上_Y
    掃描開始右下_X := 背包右下_X
    掃描開始右下_Y := 背包右下_Y
    掃描水平數量 := 12
    掃描垂直數量 := 5
    背包步長_X := (掃描水平數量 > 1) ? (掃描開始右下_X - 掃描開始左上_X) / (掃描水平數量 - 1) : 0
    背包步長_Y := (掃描垂直數量 > 1) ? (掃描開始右下_Y - 掃描開始左上_Y) / (掃描垂直數量 - 1) : 0
    背包每格寬 := 背包步長_X
    背包每格高 := 背包步長_Y
    return

    ;[WebViewToo 介面溝通 bridge 函數]--------------------------------------------------------------------------------------

}
AhkRunLabel(mainWv, labelName) {
    try (%labelName%())
}

AhkSaveFlaskConfig(mainWv, triggerMode, skillKey, skillFlasks, spaceFlasks, dur1, dur2, dur3, dur4, dur5, enableOneKey :=
    1, silent := 0, cooldownGuard := 1) {
    global
    藥劑觸發模式 := triggerMode
    主要技能 := skillKey
    使用技能時觸發的藥劑 := skillFlasks
    一鍵喝水時觸發的藥劑 := spaceFlasks
    藥劑持續時間1 := dur1
    藥劑持續時間2 := dur2
    藥劑持續時間3 := dur3
    藥劑持續時間4 := dur4
    藥劑持續時間5 := dur5
    啟用一鍵喝水 := (enableOneKey = 1 || enableOneKey = "1" || enableOneKey = "true") ? 1 : 0
    藥劑冷卻防呆 := (cooldownGuard = 1 || cooldownGuard = "1" || cooldownGuard = "true") ? 1 : 0
    儲存藥劑觸發紀錄()
    讀取藥劑觸發紀錄()
    註冊動態連段熱鍵()
    if (!silent)
        ShowTip("藥劑觸發設置已儲存！ ")
}

AhkSaveSkillComboConfig(mainWv, status, key1, delay1, key2, delay2, key3, silent := 0) {
    global
    技能連段功能 := status
    技1 := key1
    技1延遲 := delay1
    技2 := key2
    技2延遲 := delay2
    技3 := key3
    儲存並讀取技能連段數據()
    if (!silent)
        ShowTip("技能連段設置已儲存！ ")
}

AhkSaveLoopSkillConfig(mainWv, s1, t1, s2, t2, s3, t3, silent := 0) {
    global
    循環技能1 := s1
    循環技能時間1 := t1
    循環技能2 := s2
    循環技能時間2 := t2
    循環技能3 := s3
    循環技能時間3 := t3
    儲存循環技能設置()
    讀取循環技能設置()
    if (!silent)
        ShowTip("循環技能設置已儲存！ ")
}

AhkToggleLoopSkill(mainWv, targetOn := -1) {
    global StopUser, safeZonePausedLoop
    global 循環技能1, 循環技能2, 循環技能3, 循環技能時間1, 循環技能時間2, 循環技能時間3
    wantOn := (targetOn = 1 || targetOn = "1" || targetOn = "true") ? 1 : ((targetOn = 0 || targetOn = "0" || targetOn =
        "false") ? 0 : (StopUser = 0 ? 1 : 0))
    if (wantOn = 1) {
        hasValid := false
        loop 3 {
            sk := NormalizeSkillKeyName(循環技能%A_Index%)
            tm := Format("{:U}", Trim(循環技能時間%A_Index%))
            if (IsValidSkillKeyName(sk) && tm != "OFF" && tm != "" && tm != "ERROR" && (循環技能時間%A_Index% +0) > 0) {
                hasValid := true
                break
            }
        }
        if (!hasValid) {
            StopUser := 0
            safeZonePausedLoop := false
            ShowTip("⚠️ 尚未設定有效的循環技能與間隔時間（請至「⚔️ 技能連段與循環」填寫）", 4500)
            UpdateStatusHud()
            try {
                WebCallJS("syncDataFromAHK")
            }
            return
        }
        safeZonePausedLoop := false
        StopUser := 1
        SetTimer(循環技能計時1, 0)
        SetTimer(循環技能計時2, 0)
        SetTimer(循環技能計時3, 0)
        loop 3 {
            sk := NormalizeSkillKeyName(循環技能%A_Index%)
            tm := Format("{:U}", Trim(循環技能時間%A_Index%))
            tMs := 循環技能時間%A_Index% +0
            if (IsValidSkillKeyName(sk) && tm != "OFF" && tMs > 0) {
                loopTimers := [循環技能計時1, 循環技能計時2, 循環技能計時3]
                SetTimer(loopTimers[A_Index], tMs)
            }
        }
        ShowTip("🔄 定時循環技能已開啟")
    }
    else {
        StopUser := 0
        safeZonePausedLoop := false
        關閉循環技能_Label()
        ShowTip("⏸ 定時循環技能已關閉")
    }
    UpdateStatusHud()
    try {
        WebCallJS("syncDataFromAHK")
    }
}

AhkSaveMineConfig(mainWv, mode, staffMode, key, delay1, smokeKey, delay2, silent := 0, detonateKey := "__NOT_PASSED__") {
    global
    地雷模式 := mode
    地雷杖模式 := staffMode
    地雷按鍵 := key
    引爆延遲1 := delay1
    煙霧地雷 := smokeKey
    引爆延遲2 := delay2
    if (detonateKey != "__NOT_PASSED__")
        地雷引爆鍵 := detonateKey
    儲存並讀取地雷設置()
    if (!silent)
        ShowTip("自動引爆地雷設置已儲存！ ")
}

AhkSaveClickerConfig(mainWv, mode, speed, silent := 0) {
    global
    連點模式 := mode
    滑鼠連點速度 := speed
    sec := GetProfileIniSection("按鍵模式切換")
    IniWrite(連點模式, "sidtooldata.ini", sec, "連點模式")
    IniWrite(滑鼠連點速度, "sidtooldata.ini", sec, "滑鼠連點速度")
    讀取連點模式()
    讀取滑鼠連點速度()
    if (!silent)
        ShowTip("滑鼠連點設置已儲存！ ")
}

AhkSaveClearBagConfig(mainWv, mode, ignoredSlots := "__NOT_PASSED__", refillPortal := "__NOT_PASSED__", silent := 0,
    tolerance := "__NOT_PASSED__") {
    global
    清包模式 := mode
    secMode := GetProfileIniSection("按鍵模式切換")
    IniWrite(清包模式, "sidtooldata.ini", secMode, "清包模式")
    if (ignoredSlots != "__NOT_PASSED__") {
        清包保留格 := ignoredSlots
        儲存清包保留格()
        讀取清包保留格()
    }
    if (tolerance != "__NOT_PASSED__") {
        tolVal := IsInteger(Trim(tolerance)) ? Integer(Trim(tolerance)) : 14
        if (tolVal < 4 || tolVal > 40)
            tolVal := 14
        清包掃描容許值 := tolVal
        secBag := GetProfileIniSection("清包設置")
        IniWrite(清包掃描容許值, "sidtooldata.ini", secBag, "清包掃描容許值")
    }
    if (refillPortal != "__NOT_PASSED__") {
        補充傳送卷軸 := (refillPortal = 1 || refillPortal = "1" || refillPortal = "true" || refillPortal = "+checked") ? 1 :
            0
        secBag := GetProfileIniSection("清包設置")
        IniWrite(補充傳送卷軸, "sidtooldata.ini", secBag, "補充傳送卷軸")
        讀取補充傳送卷軸設置()
    }
    if (!silent)
        ShowTip("清包設置已儲存！ ")
}

AhkSwitchProfile(mainWv, profileName) {
    SwitchActiveGameProfile(profileName, false)
}

AhkSaveProfileSettings(mainWv, wasdEnabled, silent := 0) {
    global WASD模式
    WASD模式 := (wasdEnabled = 1 || wasdEnabled = "1" || wasdEnabled = "true") ? 1 : 0
    sec := GetProfileIniSection("專用設定")
    IniWrite(WASD模式, "sidtooldata.ini", sec, "WASD模式")
    註冊動態連段熱鍵()
    if (!silent)
        ShowTip("已更新 WASD 移動保護設定！")
}

讀取介面設定(*) {
    global
    啟用狀態HUD := IniRead("sidtooldata.ini", "介面設定", "啟用狀態HUD", "1")
    狀態HUD顯示模式 := IniRead("sidtooldata.ini", "介面設定", "狀態HUD顯示模式", "icon_text")
    if (狀態HUD顯示模式 != "icon" && 狀態HUD顯示模式 != "icon_text")
        狀態HUD顯示模式 := "icon_text"
    hxStr := Trim(IniRead("sidtooldata.ini", "介面設定", "狀態HUD_X", "12"))
    hyStr := Trim(IniRead("sidtooldata.ini", "介面設定", "狀態HUD_Y", "12"))
    狀態HUD_X := IsInteger(hxStr) ? Integer(hxStr) : 12
    狀態HUD_Y := IsInteger(hyStr) ? Integer(hyStr) : 12
    介面縮放比例 := IniRead("sidtooldata.ini", "介面設定", "介面縮放比例", "auto")
    if (介面縮放比例 = "" || 介面縮放比例 = "ERROR")
        介面縮放比例 := "auto"
    藏身處自動暫停循環 := IniRead("sidtooldata.ini", "介面設定", "藏身處自動暫停循環", "1")
    靜默啟動 := IniRead("sidtooldata.ini", "介面設定", "靜默啟動", "0")
    muteAllStr := Trim(IniRead("sidtooldata.ini", "介面設定", "全域靜音", "0"))
    globalSfxMute := (muteAllStr = "1" || muteAllStr = "true") ? 1 : 0
    return

}
AhkSaveUiScaleConfig(mainWv, scaleVal) {
    global 介面縮放比例, statusHudScaleDirty
    raw := Trim(scaleVal)
    if (raw = "" || raw = "auto") {
        介面縮放比例 := "auto"
    }
    else {
        num := Round(raw + 0)
        if (num < 85)
            num := 85
        else if (num > 225)
            num := 225
        介面縮放比例 := num
    }
    statusHudScaleDirty := true
    IniWrite(介面縮放比例, "sidtooldata.ini", "介面設定", "介面縮放比例")
    SetTimer(DeferredApplyUiScale, -15)
}

DeferredApplyUiScale(*) {
    ShowMainUIWindow(true)
    UpdateStatusHud()
    try {
        WebCallJS("syncDataFromAHK")
    }
}

AhkSaveSilentStartupConfig(mainWv, enabled) {
    global 靜默啟動
    靜默啟動 := (enabled = 1 || enabled = "1" || enabled = "true") ? 1 : 0
    IniWrite(靜默啟動, "sidtooldata.ini", "介面設定", "靜默啟動")
}

AhkSaveGlobalSfxMute(mainWv, muted) {
    global globalSfxMute
    globalSfxMute := (muted = 1 || muted = "1" || muted = "true") ? 1 : 0
    IniWrite(globalSfxMute, "sidtooldata.ini", "介面設定", "全域靜音")
}

AhkSaveHudConfig(mainWv, enabled, hudMode := "") {
    global 啟用狀態HUD, 狀態HUD顯示模式
    啟用狀態HUD := (enabled = 1 || enabled = "1" || enabled = "true") ? 1 : 0
    IniWrite(啟用狀態HUD, "sidtooldata.ini", "介面設定", "啟用狀態HUD")
    if (hudMode = "icon" || hudMode = "icon_text") {
        狀態HUD顯示模式 := hudMode
        IniWrite(狀態HUD顯示模式, "sidtooldata.ini", "介面設定", "狀態HUD顯示模式")
    }
    UpdateStatusHud()
}

AhkSaveHideoutAutoPauseConfig(mainWv, enabled) {
    global 藏身處自動暫停循環, safeZonePausedLoop, safeZonePausedFlask
    藏身處自動暫停循環 := (enabled = 1 || enabled = "1" || enabled = "true") ? 1 : 0
    IniWrite(藏身處自動暫停循環, "sidtooldata.ini", "介面設定", "藏身處自動暫停循環")
    if (!藏身處自動暫停循環) {
        safeZonePausedLoop := false
        safeZonePausedFlask := false
    }
}

AhkSaveQuickModeConfig(mainWv, f1Mode, f2Mode, autoReplyText, partyConfirm, silent := 0) {
    global F1模式, 回復模式, 自動回復內容, 快速組隊提醒
    F1模式 := (f1Mode = "返角模式") ? "返角模式" : "原始鍵盤模式"
    回復模式 := (f2Mode = "勿擾" || f2Mode = "自動回復") ? f2Mode : "暫離"
    自動回復內容 := autoReplyText
    快速組隊提醒 := (partyConfirm = "關閉" || partyConfirm = "0" || partyConfirm = "false") ? "關閉" : "開啟"

    secMode := GetProfileIniSection("按鍵模式切換")
    IniWrite(F1模式, "sidtooldata.ini", secMode, "F1模式")
    IniWrite(回復模式, "sidtooldata.ini", secMode, "回復模式")
    IniWrite(快速組隊提醒, "sidtooldata.ini", secMode, "快速組隊提醒")
    IniWrite(自動回復內容, "sidtooldata.ini", "設定自動回復內容", "自動回復內容")
    if (!silent)
        ShowTip("快速指令與開關設定已儲存！ ")
}

MonitorClientLogTimer(*) {
    global activeGameProfile, clientLogState
    targetProf := IsPoE2Active() ? "PoE2" : (IsPoE1Active() ? "PoE1" : activeGameProfile)
    if (targetProf = "")
        return
    if (!WinExist("ahk_group PoEGames") && IsObject(clientLogState) && clientLogState.Has(targetProf) && clientLogState[targetProf].pos >= 0)
        return
    PollClientLogForProfile(targetProf)
    return

}
AhkBrowseClientLog(mainWv) {
    global activeGameProfile, clientLogState, safeZoneCurrentZone
    prof := (activeGameProfile = "PoE2") ? "PoE2" : "PoE1"
    picked := FileSelect(3, , "選擇 " . prof . " 的 Client.txt / KakaoClient.txt", "遊戲日誌 (Client*.txt; KakaoClient.txt)")
    if (picked = "" || !FileExist(picked))
        return
    IniWrite(picked, "sidtooldata.ini", "ClientLog", prof . "Path")
    clientLogState[prof].path := picked
    clientLogState[prof].pos := -1
    safeZoneCurrentZone := ""
isLoadingScreen := false
loadingScreenUntilTick := 0
    PollClientLogForProfile(prof)
    try WebCallJS("syncDataFromAHK")
    ShowTip("📜 已指定 " . prof . " 日誌檔：" . picked, 3000)
}
FindDefaultClientLogPath(prof) {
    relSub := (prof = "PoE2") ? "Path of Exile 2" : "Path of Exile"
    bases := [
        "Program Files (x86)\Grinding Gear Games\" . relSub,
        "Program Files\Grinding Gear Games\" . relSub,
        "Grinding Gear Games\" . relSub,
        "Program Files (x86)\Steam\steamapps\common\" . relSub,
        "SteamLibrary\steamapps\common\" . relSub,
        "Steam\steamapps\common\" . relSub,
        "Games\" . relSub
    ]
    for _, drv in ["C:", "D:", "E:", "F:"] {
        for _, b in bases {
            for _, fn in ["Client.txt", "KakaoClient.txt"] {
                p := drv . "\" . b . "\logs\" . fn
                if (FileExist(p))
                    return p
            }
        }
    }
    return ""
}

PollClientLogForProfile(prof) {
    global clientLogState, safeZoneCurrentZone, isLoadingScreen, loadingScreenUntilTick
    if (!IsObject(clientLogState) || !IsObject(clientLogState[prof]))
        return
    logPath := clientLogState[prof].path
    if (logPath = "" || !FileExist(logPath)) {
        savedPath := Trim(IniRead("sidtooldata.ini", "ClientLog", prof . "Path", ""))
        if (savedPath != "" && savedPath != "ERROR" && FileExist(savedPath)) {
            clientLogState[prof].path := savedPath
            clientLogState[prof].pos := -1
            logPath := savedPath
        }
    }
    if (logPath = "" || !FileExist(logPath)) {
        winTitle := (prof = "PoE2") ? "Path of Exile 2" : "Path of Exile"
        exePath := ""
        try exePath := WinGetProcessPath(winTitle)
        if (exePath = "")
            try exePath := WinGetProcessPath("ahk_class POEWindowClass")
        cand := ""
        if (exePath != "") {
            SplitPath(exePath, , &exeDir)
            cand := exeDir . "\logs\Client.txt"
            if (!FileExist(cand))
                cand := exeDir . "\logs\KakaoClient.txt"
        }
        if (cand = "" || !FileExist(cand)) {
            nowScanTick := A_TickCount
            lastScan := clientLogState[prof].HasOwnProp("lastDefaultScanTick") ? clientLogState[prof].lastDefaultScanTick : 0
            if (lastScan = 0 || (nowScanTick - lastScan >= 30000)) {
                clientLogState[prof].lastDefaultScanTick := nowScanTick
                cand := FindDefaultClientLogPath(prof)
            }
        }
        if (cand = "" || !FileExist(cand))
            return
        clientLogState[prof].path := cand
        clientLogState[prof].pos := -1
        logPath := cand
    }
    try f := FileOpen(logPath, "r-d", "UTF-8")
    catch
        return
    if (!IsObject(f))
        return
    curLen := f.Length
    if (clientLogState[prof].pos < 0 || curLen < clientLogState[prof].pos) {
        tailZone := ""
        for _, winSize in [524288, 4194304, 16777216] {
            tailStart := Max(0, curLen - winSize)
            f.Seek(tailStart, 0)
            tailChunk := f.Read()
            if (A_Index = 1)
                clientLogState[prof].pos := f.Pos
            tailZone := ParseLastZoneFromChunk(tailChunk, &tailLoading, &tailEntered)
            if (tailZone != "" || tailStart = 0)
                break
        }
        f.Close()
        if (tailZone != "" && tailZone != safeZoneCurrentZone) {
            safeZoneCurrentZone := tailZone
            HandleZoneChanged(tailZone)
            UpdateStatusHud()
        }
        try WebCallJS("syncDataFromAHK")
        return
    }
    if (curLen = clientLogState[prof].pos) {
        f.Close()
        return
    }
    f.Seek(clientLogState[prof].pos, 0)
    newChunk := f.Read()
    clientLogState[prof].pos := f.Pos
    f.Close()

    sawLoading := false
    sawEntered := false
    lastZone := ParseLastZoneFromChunk(newChunk, &sawLoading, &sawEntered)
    if (sawLoading) {
        isLoadingScreen := true
        loadingScreenUntilTick := A_TickCount + 4000
        PauseAllActionsForLoadingScreen()
        UpdateStatusHud()
    }
    else if (sawEntered && isLoadingScreen) {
        isLoadingScreen := false
        loadingScreenUntilTick := 0
        UpdateStatusHud()
    }
    if (lastZone != "" && lastZone != safeZoneCurrentZone) {
        safeZoneCurrentZone := lastZone
        HandleZoneChanged(lastZone)
        UpdateStatusHud()
        try WebCallJS("syncDataFromAHK")
    }
}

ParseLastZoneFromChunk(chunk, &sawLoading, &sawEntered) {
    lastZone := ""
    sawLoading := false
    sawEntered := false
    loop parse, chunk, "`n", "`r" {
        lineTxt := A_LoopField
        if (InStr(lineTxt, "[LOADING SCREEN]")) {
            if (RegExMatch(lineTxt, "\[LOADING SCREEN\]\s*[（(](.+?)[）)]", &zm))
                lastZone := Trim(zm[1])
            if (InStr(lineTxt, "Duration =") || RegExMatch(lineTxt, "\bDuration\s*=")) {
                sawLoading := false
                sawEntered := true
            }
            else {
                sawLoading := true
            }
        }
        else if (RegExMatch(lineTxt, "You have entered (.+?)\.\s*$", &zm)) {
            lastZone := Trim(zm[1])
            sawLoading := false
            sawEntered := true
        }
        else if (RegExMatch(lineTxt, "(?:你|您)(?:已)?進入(?:了)?[：:\s]+(.+?)(?:[。\.]|\s)*$", &zm)) {
            lastZone := Trim(zm[1])
            sawLoading := false
            sawEntered := true
        }
    }
    return lastZone
}

IsZoneHideoutOrTown(zoneName, &zoneType) {
    if (InStr(zoneName, "Hideout") || InStr(zoneName, "藏身處") || InStr(zoneName, "藏身所")) {
        zoneType := "HIDEOUT"
        return true
    }
    townList :=
        "Lioneye's Watch,The Forest Encampment,The Sarn Encampment,Highgate,Overseer's Tower,Oriath Docks,Oriath,Karui Shores,Rogue Harbour,Kingsmarch,Menagerie,Clearfell Encampment,The Ardura Caravan,Ziggurat Encampment,The Refuge,獅眼守望,森林營地,薩恩營地,統治者之殿,監守高塔,奧瑞亞,卡魯濱岸,流亡港灣,金司馬區,獸園,皆伐營地,阿杜拉商隊,通靈塔營地,避難所"
    loop parse, townList, "`," {
        if (InStr(zoneName, A_LoopField)) {
            zoneType := "TOWN"
            return true
        }
    }
    zoneType := "COMBAT"
    return false
}

HandleZoneChanged(zoneName) {
    global 藏身處自動暫停循環, StopUser, safeZonePausedLoop, safeZonePausedFlask, safeZoneIsSafe, lowHpSafeZoneMute
    global timedFlaskActiveFlags, safeZoneSavedFlaskFlags
    global 藥劑觸發模式, 藥劑持續時間1, 藥劑持續時間2, 藥劑持續時間3, 藥劑持續時間4, 藥劑持續時間5
    global 循環技能時間1, 循環技能時間2, 循環技能時間3

    isSafe := IsZoneHideoutOrTown(zoneName, &zType)
    safeZoneIsSafe := isSafe
    if (isSafe) {
        if (lowHpSafeZoneMute)
            ShowLowHpBorderAlert(false)
        if (zType = "HIDEOUT" && !(藏身處自動暫停循環 = 1 || 藏身處自動暫停循環 = "1" || 藏身處自動暫停循環 = "true"))
            return
        didPause := false
        if (StopUser = 1) {
            StopUser := 0
            safeZonePausedLoop := true
            關閉循環技能_Label()
            didPause := true
        }
        if (藥劑觸發模式 = "讀秒循環喝水" && IsObject(timedFlaskActiveFlags)) {
            anyFlask := false
            safeZoneSavedFlaskFlags := [0, 0, 0, 0, 0]
            loop 5 {
                if (timedFlaskActiveFlags[A_Index] = 1) {
                    safeZoneSavedFlaskFlags[A_Index] := 1
                    anyFlask := true
                }
            }
            if (anyFlask) {
                safeZonePausedFlask := true
                暫停讀秒循環喝水_Label()
                didPause := true
            }
        }
        if (didPause)
            ShowTip("🏕️ 已進入安全區（" . zoneName . "），自動暫停循環")
    }
    else {
        didResume := false
        if (safeZonePausedLoop) {
            safeZonePausedLoop := false
            StopUser := 1
            loop 3 {
                tVal := 循環技能時間%A_Index%
                if (Format("{:U}", Trim(tVal)) != "OFF" && tVal > 0) {
                    loopTimers := [循環技能計時1, 循環技能計時2, 循環技能計時3]
                    SetTimer(loopTimers[A_Index], tVal)
                }
            }
            didResume := true
        }
        if (safeZonePausedFlask && 藥劑觸發模式 = "讀秒循環喝水" && IsObject(safeZoneSavedFlaskFlags)) {
            safeZonePausedFlask := false
            if !IsObject(timedFlaskActiveFlags)
                timedFlaskActiveFlags := [0, 0, 0, 0, 0]
            loop 5 {
                idx := A_Index
                durVal := 藥劑持續時間%idx%
                if (safeZoneSavedFlaskFlags[idx] = 1 && Format("{:U}", Trim(durVal)) != "OFF" && durVal > 0) {
                    SetTimer("藥劑" . idx, durVal)
                    timedFlaskActiveFlags[idx] := 1
                    didResume := true
                }
            }
        }
        if (didResume)
            ShowTip("⚔️ 已進入戰鬥區域（" . zoneName . "），自動恢復循環")
    }
}

InitStatusHud() {
    global StatusHudGui, StatusHudHwnd, StatusHudTextCtrl, StatusHudTextHwnd, 狀態HUD_X, 狀態HUD_Y
    dpiScale := A_ScreenDPI / 96.0
    if (dpiScale < 1)
        dpiScale := 1.0
    initW := Round(140 * dpiScale)
    initH := Round(26 * dpiScale)
    r := Round(13 * dpiScale)
    StatusHudGui := Gui("+AlwaysOnTop -Caption +ToolWindow -DPIScale +E0x20 +E0x08000000")
    StatusHudGui.MarginX := 0
    StatusHudGui.MarginY := 0
    StatusHudGui.SetFont("s9 Bold c6EE7B7", "Microsoft JhengHei")
    StatusHudTextCtrl := StatusHudGui.Add("Text", "x0 y0 w" initW " h" initH " Center +0x200", "● PoE 1 遊戲")
    StatusHudGui.BackColor := "0F291E"
    StatusHudGui.Show("x" . 狀態HUD_X . " y" . 狀態HUD_Y . " w" initW " h" initH " Hide NoActivate")
    StatusHudHwnd := StatusHudGui.Hwnd
    StatusHudTextHwnd := StatusHudTextCtrl.Hwnd
    WinSetRegion("0-0 W" . initW . " H" . initH . " R" . r . "-" . r, "ahk_id " . StatusHudHwnd)
    WinSetTransparent(235, "ahk_id " . StatusHudHwnd)
}

MeasureHudTextWidth(hCtrl, txt) {
    hdc := DllCall("GetDC", "Ptr", hCtrl, "Ptr")
    if (!hdc)
        return 0
    hFont := DllCall("SendMessage", "Ptr", hCtrl, "UInt", 0x0031, "Ptr", 0, "Ptr", 0, "Ptr")
    hOldFont := hFont ? DllCall("SelectObject", "Ptr", hdc, "Ptr", hFont, "Ptr") : 0
    sz := Buffer(8, 0)
    DllCall("GetTextExtentPoint32W", "Ptr", hdc, "WStr", txt, "Int", StrLen(txt), "Ptr", sz)
    w := NumGet(sz, 0, "Int")
    if (hOldFont)
        DllCall("SelectObject", "Ptr", hdc, "Ptr", hOldFont, "Ptr")
    DllCall("ReleaseDC", "Ptr", hCtrl, "Ptr", hdc)
    return w
}

UpdateStatusHudTimer(*) {
    global
    UpdateStatusHud()
    return

}
BuildHudOverviewText() {
    global Toolbutton, autoCraftActive, 技能連段功能, 技1, 技2, 技3
    global StopUser, 地雷模式, 地雷引爆鍵, 清包模式, 藥劑觸發模式, isPoEElevatedWarning
    global activeGameProfile, WASD模式, safeZonePausedLoop, safeZonePausedFlask, safeZoneIsSafe, safeZoneCurrentZone, 啟用一鍵喝水, 藥劑冷卻防呆
    profLabel := (activeGameProfile = "PoE2") ? "PoE 2" : "PoE 1"
    if (WASD模式 = 1 || WASD模式 = "1" || WASD模式 = "true")
        profLabel .= " (WASD保護)"
    modeLabel := A_IsSuspended ? "🔴 F9 已暫停運作" : (autoCraftActive ? "🔵 自動加工/洗詞中" : (Toolbutton = 1 ? "🟠 文字模式" :
        "🟢 遊戲模式"))
    comboLabel := (技能連段功能 = "開啟") ? ("開啟 (" . 技1 . " → " . 技2 . " → " . 技3 . ")") : "關閉"
    loopLabel := (StopUser = 1) ? "運行中 (Ins)" : ((safeZonePausedLoop || safeZonePausedFlask) ? "安全區自動暫停中" : "待機 (Ins)")
    mineLabel := (地雷模式 = "開啟") ? ("開啟 (引爆: " . 地雷引爆鍵 . ")") : "關閉"
    oneKeyTxt := (啟用一鍵喝水 = 1 || 啟用一鍵喝水 = "1") ? "開啟" : "關閉"
    guardTxt := (藥劑冷卻防呆 = 1 || 藥劑冷卻防呆 = "1") ? "開啟" : "關閉"
    permLabel := (isPoEElevatedWarning && !A_IsAdmin) ? "⚠️ 權限不對等（遊戲為系統管理員）" : "正常"
    txt := "=== Sid 流亡工具箱狀態總覽 ==="
    txt .= "`n設定檔位：" . profLabel
    txt .= "`n目前模式：" . modeLabel
    zoneStatusTxt := safeZoneIsSafe ? ("🏕️ 安全區/藏身處 (" . safeZoneCurrentZone . ")") : (safeZoneCurrentZone != "" ? ("⚔️ 戰鬥區 (" . safeZoneCurrentZone . ")") : "❓ 未偵測區域 (請確認 Client.txt)")
    txt .= "`n區域判斷：" . zoneStatusTxt
    txt .= "`n技能連段：" . comboLabel
    txt .= "`n循環技能：" . loopLabel
    txt .= "`n自動地雷：" . mineLabel
    txt .= "`n喝水模式：" . 藥劑觸發模式 . " (防呆:" . guardTxt . "｜一鍵:" . oneKeyTxt . ")"
    txt .= "`n清包模式：" . 清包模式
    txt .= "`n執行權限：" . permLabel
    return txt
}

UpdateStatusHud() {
    global 啟用狀態HUD, 狀態HUD顯示模式, 狀態HUD_X, 狀態HUD_Y, skillHudDragMode, regexBarVisible, Toolbutton, autoCraftActive, StatusHudGui, StatusHudHwnd, StatusHudTextCtrl,
        StatusHudTextHwnd, statusHudScaleDirty
    global activeGameProfile, safeZonePausedLoop, safeZonePausedFlask, safeZoneIsSafe, HudOverviewGui, HudOverviewTextCtrl
    static lastState := "", lastHudPt := 0, lastFgColor := "", hudHoverShown := false, curHudW := 140, curHudH := 26, cachedUiPct := 100, cachedPctTick := 0, curHudIv := 200
    if (regexBarVisible && !skillHudDragMode && !WinActive("ahk_group PoEGames"))
        HideRegexBarOverlay()
    enabled := (啟用狀態HUD = 1 || 啟用狀態HUD = "1" || 啟用狀態HUD = "true")
    if (!enabled || (!WinActive("ahk_group PoEGames") && !skillHudDragMode)) {
        ReleaseHeldDetonateKey()
        if (hudHoverShown) {
            try {
                if (IsObject(HudOverviewGui))
                    HudOverviewGui.Hide()
            }
            ToolTip("", , , 4)
            hudHoverShown := false
        }
        if (lastState != "HIDE") {
            try StatusHudGui.Hide()
            lastState := "HIDE"
        }
        if (curHudIv != 500) {
            curHudIv := 500
            SetTimer(UpdateStatusHudTimer, 500)
        }
        return
    }
    if (curHudIv != 200) {
        curHudIv := 200
        SetTimer(UpdateStatusHudTimer, 200)
    }
    isLoading := IsLoadingScreenActive()
    if (Toolbutton = 1 || autoCraftActive || isLoading)
        ReleaseHeldDetonateKey()
    isPausedSafe := (safeZonePausedLoop || safeZonePausedFlask)
    profShort := (activeGameProfile = "PoE2") ? "P2" : "P1"
    hudMode := (狀態HUD顯示模式 = "icon") ? "icon" : "icon_text"
    if (statusHudScaleDirty || (A_TickCount - cachedPctTick >= 2000)) {
        cachedUiPct := GetEffectiveUiScalePct()
        cachedPctTick := A_TickCount
        statusHudScaleDirty := false
    }
    uiPct := cachedUiPct
    if (A_IsSuspended) {
        stateKey := "SUSPEND|" . profShort . "|" . hudMode . "|" . uiPct
        color := (hudMode = "icon") ? "EF4444" : "2A1215"
        fgColor := "FCA5A5"
        hudLabel := (hudMode = "icon") ? "⏸" : "⏸ F9 已暫停"
    }
    else if (autoCraftActive) {
        stateKey := "CRAFT|" . profShort . "|" . hudMode . "|" . uiPct
        color := (hudMode = "icon") ? "3B82F6" : "0F172A"
        fgColor := "38BDF8"
        hudLabel := (hudMode = "icon") ? "⚙" : ("⚙ " . profShort . " 作業中")
    }
    else if (Toolbutton = 1) {
        stateKey := "TEXT|" . profShort . "|" . hudMode . "|" . uiPct
        color := (hudMode = "icon") ? "F59E0B" : "2B1D0E"
        fgColor := "FCD34D"
        hudLabel := (hudMode = "icon") ? "✎" : "✎ 文字｜Esc返"
    }
    else if (isLoading) {
        stateKey := "LOADING|" . profShort . "|" . hudMode . "|" . uiPct
        color := (hudMode = "icon") ? "F59E0B" : "2B1D0E"
        fgColor := "FDE047"
        hudLabel := (hudMode = "icon") ? "⏳" : "⏳ 載入中 (暫停)"
    }
    else if (safeZoneIsSafe) {
        stateKey := "SAFE|" . profShort . "|" . (isPausedSafe ? "1" : "0") . "|" . hudMode . "|" . uiPct
        color := (hudMode = "icon") ? "0EA5E9" : "0F1E2E"
        fgColor := "7DD3FC"
        hudLabel := (hudMode = "icon") ? "🏕️" : (isPausedSafe ? ("🏕️ " . profShort . " 藏身處｜暫停") : ("🏕️ " . profShort . " 藏身處"))
    }
    else if (isPausedSafe) {
        stateKey := "PAUSE|" . profShort . "|" . hudMode . "|" . uiPct
        color := (hudMode = "icon") ? "64748B" : "1E293B"
        fgColor := "94A3B8"
        hudLabel := (hudMode = "icon") ? "⏸" : ("⏸ " . profShort . " 暫停")
    }
    else {
        stateKey := "GAME|" . profShort . "|" . hudMode . "|" . uiPct
        color := (hudMode = "icon") ? "22C55E" : "0F291E"
        fgColor := "6EE7B7"
        hudLabel := (hudMode = "icon") ? "" : ((activeGameProfile = "PoE2") ? "● PoE 2 遊戲" : "● PoE 1 遊戲")
    }
    if (stateKey != lastState) {
        dpiScale := A_ScreenDPI / 96.0
        if (dpiScale < 1)
            dpiScale := 1.0
        uiScale := uiPct / 100.0
        effScale := (uiScale > dpiScale) ? uiScale : dpiScale
        if (hudMode = "icon") {
            hudPt := Round(6.5 * (effScale / dpiScale))
            if (hudPt < 6)
                hudPt := 6
            else if (hudPt > 12)
                hudPt := 12
        }
        else {
            hudPt := Round(9.0 * (effScale / dpiScale))
            if (hudPt < 8)
                hudPt := 8
            else if (hudPt > 20)
                hudPt := 20
        }
        if (hudPt != lastHudPt || fgColor != lastFgColor) {
            StatusHudGui.SetFont("s" hudPt " Bold c" fgColor, "Microsoft JhengHei")
            StatusHudTextCtrl.SetFont("s" hudPt " Bold c" fgColor, "Microsoft JhengHei")
            lastHudPt := hudPt
            lastFgColor := fgColor
        }
        if (hudMode = "icon") {
            curHudW := Round(14 * effScale)
            curHudH := Round(14 * effScale)
        }
        else {
            tw := MeasureHudTextWidth(StatusHudTextHwnd, hudLabel)
            padX := Round(26 * effScale)
            minW := Round(124 * effScale)
            curHudW := (tw + padX > minW) ? (tw + padX) : minW
            curHudH := Round(26 * effScale)
        }
        StatusHudTextCtrl.Move(0, 0, curHudW, curHudH)
        StatusHudTextCtrl.Text := hudLabel
        StatusHudGui.BackColor := color
        ClampOverlayPos(&狀態HUD_X, &狀態HUD_Y, curHudW, curHudH)
        StatusHudGui.Show("x" . 狀態HUD_X . " y" . 狀態HUD_Y . " w" curHudW " h" curHudH " NoActivate")
        if (hudMode = "icon")
            WinSetRegion("0-0 W" . curHudW . " H" . curHudH . " E", "ahk_id " . StatusHudHwnd)
        else {
            r := Round(curHudH / 2)
            WinSetRegion("0-0 W" . curHudW . " H" . curHudH . " R" . r . "-" . r, "ahk_id " . StatusHudHwnd)
        }
        WinSetTransparent(235, "ahk_id " . StatusHudHwnd)
        lastState := stateKey
    }
    MouseGetPos(&mx, &my)
    if (mx >= (狀態HUD_X - 8) && mx <= (狀態HUD_X + curHudW + 10) && my >= (狀態HUD_Y - 8) && my <= (狀態HUD_Y + curHudH + 10)) {
        overview := BuildHudOverviewText()
        tipY := 狀態HUD_Y + curHudH + 8
        RenderToastOverlay(&HudOverviewGui, &HudOverviewTextCtrl, overview, 狀態HUD_X, tipY, "161B26", "E2E8F0", false, 9, 238
        )
        hudHoverShown := true
    }
    else if (hudHoverShown) {
        try {
            if (IsObject(HudOverviewGui))
                HudOverviewGui.Hide()
        }
        ToolTip("", , , 4)
        hudHoverShown := false
    }
}

RestartAsAdmin() {
    try {
        if A_IsCompiled
            Run("*RunAs `"" . A_ScriptFullPath . "`"")
        else
            Run("*RunAs `"" . A_AhkPath . "`" `"" . A_ScriptFullPath . "`"")
        ExitApp()
    }
}

AhkRestartAsAdmin(mainWv) {
    RestartAsAdmin()
}

CheckPoEElevationTimer(*) {
    global
    if (A_IsAdmin) {
        isPoEElevatedWarning := false
        SetTimer(CheckPoEElevationTimer, 0)
        return
    }
    if !WinExist("ahk_group PoEGames") {
        isPoEElevatedWarning := false
        return
    }
    poePid := WinGetPID("ahk_group PoEGames")
    if (!poePid)
        return
    if (IsProcessElevated(poePid)) {
        isPoEElevatedWarning := true
        if (!elevationWarningDismissed) {
            elevationWarningDismissed := true
            ShowTip("⚠️ 偵測到《流亡黯道》以系統管理員身分執行！連點／洗詞／喝水將被系統阻擋，請打開設定面板按「🛡️ 以管理員重啟」", 8000)
            try {
                WebCallJS("syncDataFromAHK")
            }
        }
    }
    else {
        isPoEElevatedWarning := false
    }
    return

}
IsProcessElevated(pid) {
    ; PROCESS_QUERY_LIMITED_INFORMATION = 0x1000, TOKEN_QUERY = 0x0008, TokenElevation = 20
    hProc := DllCall("OpenProcess", "UInt", 0x1000, "Int", 0, "UInt", pid, "Ptr")
    if (!hProc)
        return true
    hTok := 0
    elev := 0
    if DllCall("Advapi32\OpenProcessToken", "Ptr", hProc, "UInt", 0x0008, "Ptr*", &hTok) {
        retLen := 0
        if DllCall("Advapi32\GetTokenInformation", "Ptr", hTok, "Int", 20, "UInt*", &elev, "UInt", 4, "UInt*", &retLen) {
            DllCall("CloseHandle", "Ptr", hTok)
            DllCall("CloseHandle", "Ptr", hProc)
            return (elev != 0)
        }
        DllCall("CloseHandle", "Ptr", hTok)
    }
    DllCall("CloseHandle", "Ptr", hProc)
    return false
}

GetTextModeExitHint() {
    global WASD模式
    if (WASD模式 = 1 || WASD模式 = "1" || WASD模式 = "true")
        return "您現在是文字模式，請長按左/右鍵移動，或按 Enter / Esc 返回遊戲模式"
    return "您現在是文字模式，請長按左鍵移動一小段，或按 Enter / Esc 返回遊戲模式"
}

GetAnchorDisplayName(type, id) {
    idKey := IsInteger(id) ? Integer(id) : id
    if (type = "color") {
        colorNames := Map(5, "Enter 對話框(1)", 6, "Enter 對話框(2)")
        name := colorNames.Get(idKey, "")
        return (name != "") ? name : ("對話框偵測 #" . id)
    }
    if (type = "bag") {
        bagNames := ["背包左上第一格", "背包右下最末格"]
        name := bagNames[idKey]
        return (name != "") ? name : ("背包定位 #" . id)
    }
    if (type = "haggle") {
        hagNames := ["討價還價確認按鈕", "討價還價重骰按鈕"]
        name := hagNames[idKey]
        return (name != "") ? name : ("討價還價 #" . id)
    }
    if (type = "gemSwap") {
        gemNames := ["交換寶石1 (插槽)", "交換寶石2 (背包)"]
        name := gemNames[idKey]
        return (name != "") ? name : ("交換寶石 #" . id)
    }
    if (type = "portalScroll")
        return "傳送卷軸座標"
    if (type = "craft") {
        craftNames := ["目標裝備/地圖格", "改造石", "增幅石", "蛻變石", "重鑄石", "混沌石", "點金石", "瓦爾寶珠", "工匠石", "連結石", "幻色石"]
        name := craftNames[idKey]
        return (name != "") ? name : ("洗詞定位 #" . id)
    }
    if (type = "poe2Bench") {
        p2Names := Map(1, "回收按鈕", 5, "獻祭按鈕", 6, "重鑄結果格", 7, "蛻變石", 8, "增幅石", 9, "點金石", 10, "富豪石", 11, "崇高石", 12, "瓦爾寶珠"
        )
        name := p2Names.Get(idKey, "")
        return (name != "") ? name : ("PoE2 工作台 #" . id)
    }
    if (type = "skillHud")
        return "技能 HUD 槽位 #" . id . " 技能圖示"
    if (type = "lowHp")
        return "低血量／能量護盾警戒位置"
    return type . " #" . id
}

FocusGameForOverlay() {
    if (WinExist("ahk_group PoEGames")) {
        WinActivate("ahk_group PoEGames")
        WinWaitActive("ahk_group PoEGames", , 0.6)
    }
}

ArmOverlayCancelEsc() {
    HotIf()
    try {
        Hotkey("~*Esc", CancelOverlayOrCapture_Label, "On")
        Hotkey("*Tab", SkipBatchAnchorStep_Label, "On")
    }
}

DisarmOverlayCancelEsc() {
    HotIf()
    try {
        Hotkey("~*Esc", "Off")
        Hotkey("*Tab", "Off")
    }
}

AdvanceBatchAnchorCapture(skipped := false) {
    global batchCaptureQueue, batchCaptureTotal, 捕捉類型, 捕捉代號, 捕捉模式, 快捷鍵_F7
    if (!IsObject(batchCaptureQueue) || batchCaptureQueue.Length = 0)
        return false
    prevLabel := GetAnchorDisplayName(捕捉類型, 捕捉代號)
    SetTimer(UpdateCaptureOverlay, 0)
    HideCaptureOverlay()
    nextItem := batchCaptureQueue.RemoveAt(1)
    捕捉類型 := nextItem.type
    捕捉代號 := nextItem.id
    捕捉模式 := 1
    stepNum := batchCaptureTotal - batchCaptureQueue.Length
    nextLabel := GetAnchorDisplayName(捕捉類型, 捕捉代號)
    hkF7Disp := FormatHotkeyDisplay(快捷鍵_F7, "F7")
    if (捕捉類型 = "color" && (捕捉代號 = 5 || 捕捉代號 = 6))
        SetTimer(UpdateCaptureOverlay, 30)
    hintTail := (batchCaptureQueue.Length > 0) ? "Tab 略過 / Esc 取消" : "Esc 取消"
    ShowCaptureBanner("⚡ 連續抓取 [" . stepNum . "/" . batchCaptureTotal . "]：請移至【" . nextLabel . "】按 [" . hkF7Disp .
        "] (" . hintTail . ")")
    ShowTip((skipped ? "⏭️ 已略過【" : "✅ 已儲存【") . prevLabel . "】", 2000)
    return true
}

SkipBatchAnchorStep_Label(*) {
    global 捕捉模式, batchCaptureQueue
    if (捕捉模式 != 1)
        return
    if (IsObject(batchCaptureQueue) && batchCaptureQueue.Length > 0) {
        AdvanceBatchAnchorCapture(true)
    }
    else {
        ShowTip("ℹ️ 已是最後一格，請按 F7 抓取或 Esc 取消", 1500)
    }
}

CancelOverlayOrCapture_Label(*) {
    global
    if (previewOverlayActive) {
        HidePointPreviewMarkers(true)
        ShowTip("🛑 已關閉定位預覽")
    }
    else if (捕捉模式 = 1) {
        捕捉模式 := 0
        batchCaptureQueue := []
        batchCaptureTotal := 0
        SetTimer(UpdateCaptureOverlay, 0)
        HideCaptureOverlay()
        HideCaptureBanner()
        DisarmOverlayCancelEsc()
        ShowTip("🛑 已取消座標抓取", 2000)
        OpenUISection(lastUISection != "" ? lastUISection : "intro")
    }
    else if (skillHudDragMode) {
        AhkToggleSkillHudDrag(mainWv)
    }
    else if (skillHudTestSlot > 0) {
        skillHudTestSlot := 0
        skillHudTestEndTick := 0
        SetMainWindowTestOpacity(false)
        DisarmOverlayCancelEsc()
    }
    else if (lowHpTestEndTick > 0) {
        lowHpTestEndTick := 0
        ShowLowHpBorderAlert(false)
        SetMainWindowTestOpacity(false)
        DisarmOverlayCancelEsc()
    }
    else if (regexBarVisible) {
        HideRegexBarOverlay()
    }
    return

}
ArmAnchorCaptureHotkey() {
    global 快捷鍵_F7
    hkF7Val := (快捷鍵_F7 != "" && 快捷鍵_F7 != "ERROR") ? 快捷鍵_F7 : "*F7"
    HotIfWinActive("ahk_group PoEGames")
    try {
        Hotkey(hkF7Val, HK_F7_Label, "On")
    }
    HotIf()
}

StartAnchorCapture(mainWv, type, id) {
    global
    batchCaptureQueue := []
    batchCaptureTotal := 0
    捕捉類型 := type
    捕捉代號 := id
    捕捉模式 := 1
    ArmAnchorCaptureHotkey()
    ArmOverlayCancelEsc()
    mainWv.Hide()
    FocusGameForOverlay()
    hkF7Disp := FormatHotkeyDisplay(快捷鍵_F7, "F7")
    if (type = "color" && (id = 5 || id = 6)) {
        SetTimer(UpdateCaptureOverlay, 0)
        SetTimer(UpdateCaptureOverlay, 30)
        ShowCaptureBanner("📍 請將滑鼠框對準對話框黑幕（綠框=安全、紅框=貼邊），按 [" . hkF7Disp . "] 完成抓取 (Esc 取消)")
    }
    else if (type = "skillHud") {
        ShowCaptureBanner("📍 請在技能「可使用（亮起）」狀態下對準圖示按 [" . hkF7Disp . "] 完成定位 (Esc 取消)")
    }
    else if (type = "lowHp") {
        ShowCaptureBanner("📍 請在血量／護盾「健康飽滿」時對準警戒高度按 [" . hkF7Disp . "] 完成定位 (Esc 取消)")
    }
    else {
        ShowCaptureBanner("📍 請將滑鼠游標移至【" . GetAnchorDisplayName(type, id) . "】，按 [" . hkF7Disp . "] 完成抓取 (Esc 取消)")
    }
}

StartBatchAnchorCapture(mainWv, type, idsStr) {
    global
    batchCaptureQueue := []
    loop parse, idsStr, "," {
        idNum := Trim(A_LoopField) + 0
        if (idNum > 0)
            batchCaptureQueue.Push({ type: type, id: idNum })
    }
    batchCaptureTotal := batchCaptureQueue.Length
    if (batchCaptureTotal <= 0)
        return
    firstItem := batchCaptureQueue.RemoveAt(1)
    捕捉類型 := firstItem.type
    捕捉代號 := firstItem.id
    捕捉模式 := 1
    ArmAnchorCaptureHotkey()
    ArmOverlayCancelEsc()
    mainWv.Hide()
    FocusGameForOverlay()
    firstLabel := GetAnchorDisplayName(捕捉類型, 捕捉代號)
    hkF7Disp := FormatHotkeyDisplay(快捷鍵_F7, "F7")
    if (捕捉類型 = "color" && (捕捉代號 = 5 || 捕捉代號 = 6))
        SetTimer(UpdateCaptureOverlay, 30)
    hintTail := (batchCaptureQueue.Length > 0) ? "Tab 略過 / Esc 取消" : "Esc 取消"
    ShowCaptureBanner("⚡ 連續抓取 [1/" . batchCaptureTotal . "]：請將滑鼠移至【" . firstLabel . "】位置，按 [" . hkF7Disp .
        "] 完成抓取 (" . hintTail . ")")
}

AhkClearAnchorPoint(mainWv, type, id) {
    global
    if (type = "color" && (id = 5 || id = 6)) {
        sec := GetProfileIniSection("顏色座標")
        IniWrite("", "sidtooldata.ini", sec, "顏色" . id . "_X")
        IniWrite("", "sidtooldata.ini", sec, "顏色" . id . "_Y")
        IniWrite("", "sidtooldata.ini", sec, "顏色" . id . "_C")
        DialogValidOffsets[id - 4] := ""
        座標顏色讀取()
    }
    else if (type = "bag" && (id = 1 || id = 2)) {
        sec := GetProfileIniSection("背包定位")
        keyBase := (id = 1) ? "背包左上" : "背包右下"
        IniWrite("", "sidtooldata.ini", sec, keyBase . "_X")
        IniWrite("", "sidtooldata.ini", sec, keyBase . "_Y")
        IniWrite("", "sidtooldata.ini", sec, keyBase . "_C")
        讀取F7背包定位內容()
        背包運算作業()
    }
    else if (type = "haggle" && (id = 1 || id = 2)) {
        keyBase := (id = 1) ? "確認按鈕" : "重骰按鈕"
        IniWrite("0", "sidtooldata.ini", "討價還價定位", keyBase . "_X")
        IniWrite("0", "sidtooldata.ini", "討價還價定位", keyBase . "_Y")
        讀取討價還價定位()
    }
    else if (type = "gemSwap" && (id = 1 || id = 2)) {
        secGem := GetProfileIniSection("交換寶石定位")
        IniWrite("0", "sidtooldata.ini", secGem, "寶石" . id . "_X")
        IniWrite("0", "sidtooldata.ini", secGem, "寶石" . id . "_Y")
        讀取交換寶石定位()
    }
    else if (type = "portalScroll") {
        secBag := GetProfileIniSection("清包設置")
        IniWrite("0", "sidtooldata.ini", secBag, "傳送卷軸_X")
        IniWrite("0", "sidtooldata.ini", secBag, "傳送卷軸_Y")
        讀取補充傳送卷軸設置()
    }
    else if (type = "craft") {
        craftKeys := ["洗詞目標", "洗詞改造", "洗詞增幅", "洗詞蛻變", "洗詞重鑄", "洗詞混沌", "洗詞點金", "洗詞瓦爾", "洗詞工匠", "洗詞連結", "洗詞幻色"]
        cKey := craftKeys[id]
        if (cKey != "") {
            IniWrite("0", "sidtooldata.ini", "自動洗詞定位", cKey . "_X")
            IniWrite("0", "sidtooldata.ini", "自動洗詞定位", cKey . "_Y")
            讀取洗詞設置()
        }
    }
    else if (type = "poe2Bench") {
        p2Keys := Map(1, "PoE2拆解", 5, "PoE2重鑄鈕", 6, "PoE2重鑄果", 7, "PoE2蛻變", 8, "PoE2增幅", 9, "PoE2點金", 10, "PoE2富豪", 11,
            "PoE2崇高", 12, "PoE2瓦爾")
        p2K := p2Keys.Get(IsInteger(id) ? Integer(id) : id, "")
        if (p2K != "") {
            IniWrite("0", "sidtooldata.ini", "PoE2_工作台定位", p2K . "_X")
            IniWrite("0", "sidtooldata.ini", "PoE2_工作台定位", p2K . "_Y")
            讀取PoE2設置()
        }
    }
    else if (type = "skillHud") {
        idx := IsInteger(id) ? Integer(id) : 0
        if (idx >= 1 && idx <= 3) {
            secHud := GetProfileIniSection("技能HUD")
            IniWrite("0", "sidtooldata.ini", secHud, "X" . idx)
            IniWrite("0", "sidtooldata.ini", secHud, "Y" . idx)
            IniWrite("", "sidtooldata.ini", secHud, "C" . idx)
            讀取技能HUD設定()
        }
    }
    try {
        WebCallJS("updateAnchorPoint", type, id, 0, 0, "")
        WebCallJS("syncDataFromAHK")
    }
    ShowTip("🗑️ 已清除【" . GetAnchorDisplayName(type, id) . "】座標")
}

AhkGetSettings(mainWv) {
    global
    json := "{"
    json .= "`"flaskMode`":`"" . 藥劑觸發模式 . "`","
    json .= "`"enableOneKeyFlask`":`"" . 啟用一鍵喝水 . "`","
    json .= "`"flaskCooldownGuard`":`"" . 藥劑冷卻防呆 . "`","
    json .= "`"mainSkill`":`"" . 主要技能 . "`","
    json .= "`"skillFlasks`":`"" . 使用技能時觸發的藥劑 . "`","
    json .= "`"spaceFlasks`":`"" . 一鍵喝水時觸發的藥劑 . "`","
    json .= "`"dur1`":`"" . 藥劑持續時間1 . "`","
    json .= "`"dur2`":`"" . 藥劑持續時間2 . "`","
    json .= "`"dur3`":`"" . 藥劑持續時間3 . "`","
    json .= "`"dur4`":`"" . 藥劑持續時間4 . "`","
    json .= "`"dur5`":`"" . 藥劑持續時間5 . "`","
    json .= "`"comboStatus`":`"" . 技能連段功能 . "`","
    json .= "`"comboKey1`":`"" . 技1 . "`","
    json .= "`"comboDelay1`":`"" . 技1延遲 . "`","
    json .= "`"comboKey2`":`"" . 技2 . "`","
    json .= "`"comboDelay2`":`"" . 技2延遲 . "`","
    json .= "`"comboKey3`":`"" . 技3 . "`","
    json .= "`"loop1`":`"" . 循環技能1 . "`","
    json .= "`"loopT1`":`"" . 循環技能時間1 . "`","
    json .= "`"loop2`":`"" . 循環技能2 . "`","
    json .= "`"loopT2`":`"" . 循環技能時間2 . "`","
    json .= "`"loop3`":`"" . 循環技能3 . "`","
    json .= "`"loopT3`":`"" . 循環技能時間3 . "`","
    json .= "`"mineMode`":`"" . 地雷模式 . "`","
    json .= "`"mineStaffMode`":`"" . 地雷杖模式 . "`","
    json .= "`"mineKey`":`"" . 地雷按鍵 . "`","
    json .= "`"mineDelay1`":`"" . 引爆延遲1 . "`","
    json .= "`"smokeKey`":`"" . 煙霧地雷 . "`","
    json .= "`"mineDelay2`":`"" . 引爆延遲2 . "`","
    json .= "`"detonateKey`":`"" . 地雷引爆鍵 . "`","
    json .= "`"clickMode`":`"" . 連點模式 . "`","
    json .= "`"clickSpeed`":`"" . 滑鼠連點速度 . "`","
    json .= "`"clearBagMode`":`"" . 清包模式 . "`","
    json .= "`"clearBagIgnoreSlots`":`"" . 清包保留格 . "`","
    json .= "`"clearBagRefillPortal`":`"" . 補充傳送卷軸 . "`","
    json .= "`"clearBagTolerance`":`"" . 清包掃描容許值 . "`","
    effPct := GetEffectiveUiScalePct(&autoPct, &resText)
    json .= "`"enableStatusHud`":`"" . 啟用狀態HUD . "`","
    json .= "`"statusHudMode`":`"" . 狀態HUD顯示模式 . "`","
    json .= "`"uiScale`":`"" . 介面縮放比例 . "`","
    json .= "`"effectiveUiScale`":`"" . effPct . "`","
    json .= "`"autoRecommendedScale`":`"" . autoPct . "`","
    json .= "`"screenResLabel`":`"" . EscapeJsonStr(resText) . "`","
    json .= "`"silentStartup`":`"" . 靜默啟動 . "`","
    json .= "`"hideoutAutoPause`":`"" . 藏身處自動暫停循環 . "`","
    json .= "`"activeProfile`":`"" . activeGameProfile . "`","
    json .= "`"wasdMode`":`"" . WASD模式 . "`","
    json .= "`"portalScroll_X`":`"" . 傳送卷軸_X . "`","
    json .= "`"portalScroll_Y`":`"" . 傳送卷軸_Y . "`","
    json .= "`"hk_F1`":`"" . 快捷鍵_F1 . "`","
    json .= "`"hk_F2`":`"" . 快捷鍵_F2 . "`","
    json .= "`"hk_F3`":`"" . 快捷鍵_F3 . "`","
    json .= "`"hk_F7`":`"" . 快捷鍵_F7 . "`","
    json .= "`"hk_Space`":`"" . 快捷鍵_Space . "`","
    json .= "`"hk_Insert`":`"" . 快捷鍵_Insert . "`","
    json .= "`"hk_End`":`"" . 快捷鍵_End . "`","
    json .= "`"color5_X`":`"" . 顏色5_X . "`","
    json .= "`"color5_Y`":`"" . 顏色5_Y . "`","
    json .= "`"color5_C`":`"" . 顏色5_C . "`","
    json .= "`"color6_X`":`"" . 顏色6_X . "`","
    json .= "`"color6_Y`":`"" . 顏色6_Y . "`","
    json .= "`"color6_C`":`"" . 顏色6_C . "`","
    json .= "`"bag1_X`":`"" . 背包左上_X . "`","
    json .= "`"bag1_Y`":`"" . 背包左上_Y . "`","
    json .= "`"bag1_C`":`"" . 背包左上_C . "`","
    json .= "`"bag2_X`":`"" . 背包右下_X . "`","
    json .= "`"bag2_Y`":`"" . 背包右下_Y . "`","
    json .= "`"bag2_C`":`"" . 背包右下_C . "`","
    json .= "`"haggleConfirm_X`":`"" . 確認按鈕_X . "`","
    json .= "`"haggleConfirm_Y`":`"" . 確認按鈕_Y . "`","
    json .= "`"haggleReroll_X`":`"" . 重骰按鈕_X . "`","
    json .= "`"haggleReroll_Y`":`"" . 重骰按鈕_Y . "`","
    json .= "`"gem1_X`":`"" . 寶石1_X . "`","
    json .= "`"gem1_Y`":`"" . 寶石1_Y . "`","
    json .= "`"gem2_X`":`"" . 寶石2_X . "`","
    json .= "`"gem2_Y`":`"" . 寶石2_Y . "`","
    json .= "`"gemWeaponSwap`":`"" . 寶石副手切換 . "`","
    json .= "`"hk_F6`":`"" . 快捷鍵_F6 . "`","
    json .= "`"hk_OpenUI`":`"" . 快捷鍵_OpenUI . "`","
    json .= "`"hk_Inspect`":`"" . 快捷鍵_Inspect . "`","
    json .= "`"hk_Poe2Craft`":`"" . 快捷鍵_Poe2Craft . "`","
    json .= "`"hk_Poe2Salvage`":`"" . 快捷鍵_Poe2Salvage . "`","
    json .= "`"hk_Poe2Reforge`":`"" . 快捷鍵_Poe2Reforge . "`","
    json .= "`"hk_RegexBar`":`"" . 快捷鍵_RegexBar . "`","
    loop 6 {
        pItem := (IsObject(regexPresets) && A_Index <= regexPresets.Length) ? regexPresets[A_Index] : { name: "",
            pattern: "" }
        json .= "`"regexName" . A_Index . "`":`"" . EscapeJsonStr(pItem.name) . "`","
        json .= "`"regexPattern" . A_Index . "`":`"" . EscapeJsonStr(pItem.pattern) . "`","
    }
    json .= "`"skillHudSize`":`"" . skillHudSize . "`","
    json .= "`"skillHudEnabled`":`"" . skillHudEnabled . "`","
    json .= "`"skillHudDragMode`":`"" . (skillHudDragMode ? 1 : 0) . "`","
    loop 3 {
        sl := (IsObject(skillHudSlots) && A_Index <= skillHudSlots.Length) ? skillHudSlots[A_Index] : { enabled: 0, key: "Off",
            mode: "timer", anchorTrigger: "cooldown", sec: "8", style: "tile", png: "", pngScale: 100, tint: "", sfx: "", vol: 70, x: 0, y: 0, c: "", hudX: 24 + (A_Index - 1) * 64, hudY: 120 }
        json .= "`"shEnabled" . A_Index . "`":`"" . sl.enabled . "`","
        json .= "`"shKey" . A_Index . "`":`"" . EscapeJsonStr(sl.key) . "`","
        json .= "`"shMode" . A_Index . "`":`"" . EscapeJsonStr(sl.mode) . "`","
        json .= "`"shAnchorTrigger" . A_Index . "`":`"" . EscapeJsonStr(sl.HasOwnProp("anchorTrigger") ? sl.anchorTrigger : "cooldown") . "`","
        json .= "`"shSec" . A_Index . "`":`"" . EscapeJsonStr(sl.sec) . "`","
        json .= "`"shStyle" . A_Index . "`":`"" . EscapeJsonStr(sl.style) . "`","
        json .= "`"shPng" . A_Index . "`":`"" . EscapeJsonStr(sl.png) . "`","
        json .= "`"shPngScale" . A_Index . "`":`"" . sl.pngScale . "`","
        json .= "`"shTint" . A_Index . "`":`"" . EscapeJsonStr(sl.tint) . "`","
        json .= "`"shSfx" . A_Index . "`":`"" . EscapeJsonStr(sl.HasOwnProp("sfx") ? sl.sfx : "") . "`","
        json .= "`"shVol" . A_Index . "`":`"" . (sl.HasOwnProp("vol") ? sl.vol : 70) . "`","
        json .= "`"shX" . A_Index . "`":`"" . sl.x . "`","
        json .= "`"shY" . A_Index . "`":`"" . sl.y . "`","
        json .= "`"shC" . A_Index . "`":`"" . EscapeJsonStr(sl.c) . "`","
        json .= "`"shHudX" . A_Index . "`":`"" . sl.hudX . "`","
        json .= "`"shHudY" . A_Index . "`":`"" . sl.hudY . "`","
    }
    json .= "`"lowHpAlertEnabled`":`"" . lowHpAlertEnabled . "`","
    json .= "`"lowHpAlertX`":`"" . lowHpAlertX . "`","
    json .= "`"lowHpAlertY`":`"" . lowHpAlertY . "`","
    json .= "`"lowHpAlertC`":`"" . EscapeJsonStr(lowHpAlertC) . "`","
    json .= "`"lowHpAlertVisual`":`"" . lowHpAlertVisual . "`","
    json .= "`"lowHpAlertTol`":`"" . lowHpAlertTol . "`","
    json .= "`"lowHpSafeZoneMute`":`"" . lowHpSafeZoneMute . "`","
    json .= "`"lowHpAlertSfx`":`"" . EscapeJsonStr(lowHpAlertSfx) . "`","
    json .= "`"lowHpAlertVol`":`"" . lowHpAlertVol . "`","
    json .= "`"lowHpAlertInterval`":`"" . lowHpAlertInterval . "`","
    json .= "`"globalSfxMute`":`"" . globalSfxMute . "`","
    json .= "`"craftScope`":`"" . EscapeJsonStr(洗詞範圍) . "`","
    json .= "`"craftMode`":`"" . EscapeJsonStr(洗詞模式) . "`","
    json .= "`"craftMatchLogic`":`"" . EscapeJsonStr(洗詞匹配邏輯) . "`","
    json .= "`"craftUseVaal`":`"" . 洗詞使用瓦爾 . "`","
    json .= "`"craftMaxTries`":`"" . 洗詞最大次數 . "`","
    json .= "`"craftDelay`":`"" . 洗詞延遲 . "`","
    json .= "`"craftWhitelist`":`"" . EscapeJsonStr(洗詞白名單) . "`","
    json .= "`"craftBlacklist`":`"" . EscapeJsonStr(洗詞黑名單) . "`","
    json .= "`"craft1_X`":`"" . 洗詞目標_X . "`","
    json .= "`"craft1_Y`":`"" . 洗詞目標_Y . "`","
    json .= "`"craft2_X`":`"" . 洗詞改造_X . "`","
    json .= "`"craft2_Y`":`"" . 洗詞改造_Y . "`","
    json .= "`"craft3_X`":`"" . 洗詞增幅_X . "`","
    json .= "`"craft3_Y`":`"" . 洗詞增幅_Y . "`","
    json .= "`"craft4_X`":`"" . 洗詞蛻變_X . "`","
    json .= "`"craft4_Y`":`"" . 洗詞蛻變_Y . "`","
    json .= "`"craft5_X`":`"" . 洗詞重鑄_X . "`","
    json .= "`"craft5_Y`":`"" . 洗詞重鑄_Y . "`","
    json .= "`"craft6_X`":`"" . 洗詞混沌_X . "`","
    json .= "`"craft6_Y`":`"" . 洗詞混沌_Y . "`","
    json .= "`"craft7_X`":`"" . 洗詞點金_X . "`","
    json .= "`"craft7_Y`":`"" . 洗詞點金_Y . "`","
    json .= "`"craft8_X`":`"" . 洗詞瓦爾_X . "`","
    json .= "`"craft8_Y`":`"" . 洗詞瓦爾_Y . "`","
    json .= "`"craft9_X`":`"" . 洗詞工匠_X . "`","
    json .= "`"craft9_Y`":`"" . 洗詞工匠_Y . "`","
    json .= "`"craft10_X`":`"" . 洗詞連結_X . "`","
    json .= "`"craft10_Y`":`"" . 洗詞連結_Y . "`","
    json .= "`"craft11_X`":`"" . 洗詞幻色_X . "`","
    json .= "`"craft11_Y`":`"" . 洗詞幻色_Y . "`","
    json .= "`"craftTargetSockets`":`"" . 洗詞目標洞數 . "`","
    json .= "`"craftTargetLinks`":`"" . 洗詞目標連線 . "`","
    json .= "`"craftColorR`":`"" . 洗詞目標紅洞 . "`","
    json .= "`"craftColorG`":`"" . 洗詞目標綠洞 . "`","
    json .= "`"craftColorB`":`"" . 洗詞目標藍洞 . "`","
    json .= "`"poe2Mode`":`"" . EscapeJsonStr(PoE2模式) . "`","
    json .= "`"poe2MinTier`":`"" . PoE2最小Tier . "`","
    json .= "`"poe2UseAlch`":`"" . PoE2使用點金 . "`","
    json .= "`"poe2AddRegalExalt`":`"" . PoE2補富豪崇高 . "`","
    json .= "`"poe2AlchExaltFull`":`"" . PoE2點金崇高滿詞 . "`","
    json .= "`"poe2TargetMods`":`"" . PoE2目標詞數 . "`","
    json .= "`"poe2UseVaal`":`"" . PoE2使用瓦爾 . "`","
    json .= "`"poe2MaxTries`":`"" . PoE2最大次數 . "`","
    json .= "`"poe2Delay`":`"" . PoE2延遲 . "`","
    json .= "`"poe2MatchLogic`":`"" . EscapeJsonStr(PoE2匹配邏輯) . "`","
    json .= "`"poe2Whitelist`":`"" . EscapeJsonStr(PoE2白名單) . "`","
    json .= "`"poe2Blacklist`":`"" . EscapeJsonStr(PoE2黑名單) . "`","
    json .= "`"poe2b1_X`":`"" . PoE2拆解_X . "`","
    json .= "`"poe2b1_Y`":`"" . PoE2拆解_Y . "`","
    json .= "`"poe2b5_X`":`"" . PoE2重鑄鈕_X . "`","
    json .= "`"poe2b5_Y`":`"" . PoE2重鑄鈕_Y . "`","
    json .= "`"poe2b6_X`":`"" . PoE2重鑄果_X . "`","
    json .= "`"poe2b6_Y`":`"" . PoE2重鑄果_Y . "`","
    json .= "`"poe2b7_X`":`"" . PoE2蛻變_X . "`","
    json .= "`"poe2b7_Y`":`"" . PoE2蛻變_Y . "`","
    json .= "`"poe2b8_X`":`"" . PoE2增幅_X . "`","
    json .= "`"poe2b8_Y`":`"" . PoE2增幅_Y . "`","
    json .= "`"poe2b9_X`":`"" . PoE2點金_X . "`","
    json .= "`"poe2b9_Y`":`"" . PoE2點金_Y . "`","
    json .= "`"poe2b10_X`":`"" . PoE2富豪_X . "`","
    json .= "`"poe2b10_Y`":`"" . PoE2富豪_Y . "`","
    json .= "`"poe2b11_X`":`"" . PoE2崇高_X . "`","
    json .= "`"poe2b11_Y`":`"" . PoE2崇高_Y . "`","
    json .= "`"poe2b12_X`":`"" . PoE2瓦爾_X . "`","
    json .= "`"poe2b12_Y`":`"" . PoE2瓦爾_Y . "`","
    json .= "`"isAdmin`":" . (A_IsAdmin ? "true" : "false") . ","
    json .= "`"poeElevatedWarning`":" . (isPoEElevatedWarning ? "true" : "false") . ","
    curProfLog := (IsObject(clientLogState) && clientLogState.Has(activeGameProfile)) ? clientLogState[activeGameProfile].path : ""
    json .= "`"clientLogPath`":`"" . EscapeJsonStr(curProfLog) . "`","
    json .= "`"clientLogZone`":`"" . EscapeJsonStr(safeZoneCurrentZone) . "`","
    json .= "`"safeZoneIsSafe`":" . (safeZoneIsSafe ? "true" : "false") . ","
    json .= "`"toolMode`":`"" . (Toolbutton = 1 ? "TEXT" : "GAME") . "`","
    json .= "`"loopRunning`":" . (StopUser = 1 ? "true" : "false") . ","
    json .= "`"f1Mode`":`"" . EscapeJsonStr(F1模式) . "`","
    json .= "`"f2Mode`":`"" . EscapeJsonStr(回復模式) . "`","
    json .= "`"autoReplyText`":`"" . EscapeJsonStr((自動回復內容 = "error") ? "" : 自動回復內容) . "`","
    json .= "`"quickPartyConfirm`":`"" . EscapeJsonStr(快速組隊提醒) . "`","
    bagCalOk := (背包初始顏色.Get(1, "error") != "" && 背包初始顏色.Get(1, "error") != "error" && 背包初始顏色.Get(2, "error") != "" &&
    背包初始顏色.Get(2, "error") != "error")
    json .= "`"bagScanCalibrated`":" . (bagCalOk ? "true" : "false") . ","
    json .= "`"lastPoe1CraftSummary`":`"" . EscapeJsonStr(lastPoe1CraftSummary) . "`","
    json .= "`"lastPoe2CraftSummary`":`"" . EscapeJsonStr(lastPoe2CraftSummary) . "`","
    json .= "`"craftPresets`":" . BuildCraftPresetsJson()
    json .= "}"
    return json
}

;[自訂快捷鍵相關函數與邏輯]----------------------------------------------------------------------------------

CleanKeyName(hk) {
    clean := RegExReplace(hk, "i)^[~*$^!+#]+", "")
    return clean
}

讀取自訂快捷鍵(*) {
    global
    快捷鍵_F1 := IniRead("sidtooldata.ini", "自訂快捷鍵", "快捷鍵_F1", "*F1")
    快捷鍵_F2 := IniRead("sidtooldata.ini", "自訂快捷鍵", "快捷鍵_F2", "F2")
    快捷鍵_F3 := IniRead("sidtooldata.ini", "自訂快捷鍵", "快捷鍵_F3", "F3")
    快捷鍵_F6 := IniRead("sidtooldata.ini", "自訂快捷鍵", "快捷鍵_F6", "F6")
    快捷鍵_F7 := IniRead("sidtooldata.ini", "自訂快捷鍵", "快捷鍵_F7", "*F7")
    快捷鍵_OpenUI := IniRead("sidtooldata.ini", "自訂快捷鍵", "快捷鍵_OpenUI", "ERROR")
    if (快捷鍵_OpenUI = "ERROR" || 快捷鍵_OpenUI = "") {
        legacyOpenUI := IniRead("sidtooldata.ini", "自訂快捷鍵", "快捷鍵_WinZ", "``")
        快捷鍵_OpenUI := (legacyOpenUI != "ERROR" && legacyOpenUI != "") ? legacyOpenUI : "``"
    }
    快捷鍵_Space := IniRead("sidtooldata.ini", "自訂快捷鍵", "快捷鍵_Space", "~*space")
    快捷鍵_Insert := IniRead("sidtooldata.ini", "自訂快捷鍵", "快捷鍵_Insert", "*Insert")
    快捷鍵_End := IniRead("sidtooldata.ini", "自訂快捷鍵", "快捷鍵_End", "End")
    快捷鍵_Inspect := IniRead("sidtooldata.ini", "自訂快捷鍵", "快捷鍵_Inspect", "F4")
    快捷鍵_Poe2Craft := IniRead("sidtooldata.ini", "自訂快捷鍵", "快捷鍵_Poe2Craft", "F6")
    快捷鍵_Poe2Salvage := IniRead("sidtooldata.ini", "自訂快捷鍵", "快捷鍵_Poe2Salvage", "F5")
    快捷鍵_Poe2Reforge := IniRead("sidtooldata.ini", "自訂快捷鍵", "快捷鍵_Poe2Reforge", "F8")
    快捷鍵_RegexBar := IniRead("sidtooldata.ini", "自訂快捷鍵", "快捷鍵_RegexBar", "^+f")
    return

}
註冊動態熱鍵(*) {
    global
    keysList := "F1,F2,F3,F6,F7,OpenUI,Space,Insert,End,Inspect,Poe2Craft,Poe2Salvage,Poe2Reforge,RegexBar"
    loop parse, keysList, "," {
        kName := A_LoopField
        hkVal := 快捷鍵_%kName%
        lbl := "HK_" . kName . "_Label"
        if (hkVal != "" && hkVal != "ERROR") {
            if (kName = "OpenUI")
                HotIfWinActive("ahk_group DualWins")
            else if (kName = "Poe2Salvage" || kName = "Poe2Reforge") {
                if (NormalizeHotkeyCompare(hkVal) != "" && NormalizeHotkeyCompare(hkVal) = NormalizeHotkeyCompare(
                    快捷鍵_F6))
                    continue
                HotIfWinActive("ahk_group PoE2Win")
            }
            else
                HotIfWinActive("ahk_group PoEGames")
            try {
                Hotkey(hkVal, %lbl%, "On")
            }
        }

        if (kName = "F1" || kName = "F2" || kName = "F3" || kName = "F7" || kName = "End") {
            cleanK := CleanKeyName(hkVal)
            if (cleanK != "") {
                winHk := "#" . cleanK
                winLbl := "HK_Win" . kName . "_ModeLabel"
                HotIfWinActive("ahk_group PoEGames")
                try {
                    Hotkey(winHk, %winLbl%, "On")
                }
            }
        }
    }
    HotIf()
    return

}
解開動態熱鍵(*) {
    global
    keysList := "F1,F2,F3,F6,F7,OpenUI,Space,Insert,End,Inspect,Poe2Craft,Poe2Salvage,Poe2Reforge,RegexBar"
    loop parse, keysList, "," {
        kName := A_LoopField
        hkVal := 快捷鍵_%kName%
        if (hkVal != "" && hkVal != "ERROR") {
            if (kName = "OpenUI")
                HotIfWinActive("ahk_group DualWins")
            else if (kName = "Poe2Salvage" || kName = "Poe2Reforge")
                HotIfWinActive("ahk_group PoE2Win")
            else
                HotIfWinActive("ahk_group PoEGames")
            try {
                Hotkey(hkVal, "Off")
            }
        }
        if (kName = "F1" || kName = "F2" || kName = "F3" || kName = "F7" || kName = "End") {
            cleanK := CleanKeyName(hkVal)
            if (cleanK != "") {
                winHk := "#" . cleanK
                HotIfWinActive("ahk_group PoEGames")
                try {
                    Hotkey(winHk, "Off")
                }
            }
        }
    }
    HotIf()
    return

}
AhkSaveCustomHotkeys(mainWv, hkF1, hkF2, hkF3, hkSpace, hkInsert, hkEnd, hkF6 := "F6", hkOpenUI := "``", hkInspect :=
    "F4", hkPoe2Craft := "F6", hkPoe2Salvage := "F5", hkPoe2Reforge := "F8", hkF7 := "*F7", hkRegexBar := "^+f") {
    global
    解開動態熱鍵()
    快捷鍵_F1 := hkF1
    快捷鍵_F2 := hkF2
    快捷鍵_F3 := hkF3
    快捷鍵_F6 := hkF6
    快捷鍵_F7 := hkF7
    快捷鍵_OpenUI := hkOpenUI
    快捷鍵_Space := hkSpace
    快捷鍵_Insert := hkInsert
    快捷鍵_End := hkEnd
    快捷鍵_Inspect := hkInspect
    快捷鍵_Poe2Craft := hkPoe2Craft
    快捷鍵_Poe2Salvage := hkPoe2Salvage
    快捷鍵_Poe2Reforge := hkPoe2Reforge
    快捷鍵_RegexBar := hkRegexBar

    keysList := "F1,F2,F3,F6,F7,OpenUI,Space,Insert,End,Inspect,Poe2Craft,Poe2Salvage,Poe2Reforge,RegexBar"
    loop parse, keysList, "," {
        kName := A_LoopField
        IniWrite(快捷鍵_%kName%, "sidtooldata.ini", "自訂快捷鍵", "快捷鍵_" . kName)
    }
    註冊動態熱鍵()
    ShowTip("自訂快捷鍵設置已儲存並生效！ ")
}

AhkSaveCraftConfig(mainWv, scope, mode, matchLogic, useVaal, maxTries, delayMs, whitelist, blacklist, silent := 0,
    targetSockets := 6, targetLinks := 6, colorR := 0, colorG := 0, colorB := 0) {
    global
    洗詞範圍 := scope
    洗詞模式 := mode
    洗詞匹配邏輯 := matchLogic
    洗詞使用瓦爾 := useVaal
    洗詞最大次數 := (maxTries > 0) ? maxTries : 200
    洗詞延遲 := (delayMs >= 40) ? delayMs : 120
    洗詞白名單 := StrReplace(whitelist, "`r", "")
    洗詞黑名單 := StrReplace(blacklist, "`r", "")
    洗詞目標洞數 := (targetSockets >= 1 && targetSockets <= 6) ? targetSockets : 6
    洗詞目標連線 := (targetLinks >= 2 && targetLinks <= 6) ? targetLinks : 6
    洗詞目標紅洞 := (colorR >= 0 && colorR <= 6) ? colorR : 0
    洗詞目標綠洞 := (colorG >= 0 && colorG <= 6) ? colorG : 0
    洗詞目標藍洞 := (colorB >= 0 && colorB <= 6) ? colorB : 0

    IniWrite(洗詞範圍, "sidtooldata.ini", "自動洗詞設置", "洗詞範圍")
    IniWrite(洗詞模式, "sidtooldata.ini", "自動洗詞設置", "洗詞模式")
    IniWrite(洗詞匹配邏輯, "sidtooldata.ini", "自動洗詞設置", "洗詞匹配邏輯")
    IniWrite(洗詞使用瓦爾, "sidtooldata.ini", "自動洗詞設置", "洗詞使用瓦爾")
    IniWrite(洗詞最大次數, "sidtooldata.ini", "自動洗詞設置", "洗詞最大次數")
    IniWrite(洗詞延遲, "sidtooldata.ini", "自動洗詞設置", "洗詞延遲")
    IniWrite(StrReplace(洗詞白名單, "`n", "§NL§"), "sidtooldata.ini", "自動洗詞設置", "洗詞白名單")
    IniWrite(StrReplace(洗詞黑名單, "`n", "§NL§"), "sidtooldata.ini", "自動洗詞設置", "洗詞黑名單")
    IniWrite(洗詞目標洞數, "sidtooldata.ini", "自動洗詞設置", "洗詞目標洞數")
    IniWrite(洗詞目標連線, "sidtooldata.ini", "自動洗詞設置", "洗詞目標連線")
    IniWrite(洗詞目標紅洞, "sidtooldata.ini", "自動洗詞設置", "洗詞目標紅洞")
    IniWrite(洗詞目標綠洞, "sidtooldata.ini", "自動洗詞設置", "洗詞目標綠洞")
    IniWrite(洗詞目標藍洞, "sidtooldata.ini", "自動洗詞設置", "洗詞目標藍洞")
    if (!silent)
        ShowTip("自動洗詞設置已儲存！ ")
}

AhkSaveCraftPreset(mainWv, presetName, whitelist, blacklist, matchLogic) {
    global
    cleanName := Trim(StrReplace(StrReplace(StrReplace(presetName, "=", "_"), "`r", ""), "`n", ""))
    if (cleanName = "")
        return
    cleanWL := StrReplace(whitelist, "`r", "")
    cleanBL := StrReplace(blacklist, "`r", "")
    wlEnc := StrReplace(cleanWL, "`n", "§NL§")
    blEnc := StrReplace(cleanBL, "`n", "§NL§")
    val := matchLogic . "§PSEP§" . wlEnc . "§PSEP§" . blEnc
    IniWrite(val, "sidtooldata.ini", "自動洗詞群組", cleanName)

    ; 同步更新目前使用中的白/黑名單與匹配方式，確保立即生效
    洗詞匹配邏輯 := matchLogic
    洗詞白名單 := cleanWL
    洗詞黑名單 := cleanBL
    IniWrite(洗詞匹配邏輯, "sidtooldata.ini", "自動洗詞設置", "洗詞匹配邏輯")
    IniWrite(wlEnc, "sidtooldata.ini", "自動洗詞設置", "洗詞白名單")
    IniWrite(blEnc, "sidtooldata.ini", "自動洗詞設置", "洗詞黑名單")

    讀取洗詞群組()
    try {
        WebCallJS("refreshCraftPresets", BuildCraftPresetsJson(), cleanName)
    }
    ShowTip("已儲存/更新洗詞群組：【" . cleanName . "】")
}

AhkDeleteCraftPreset(mainWv, presetName) {
    global
    cleanName := Trim(StrReplace(StrReplace(StrReplace(presetName, "=", "_"), "`r", ""), "`n", ""))
    if (cleanName = "")
        return
    IniDelete("sidtooldata.ini", "自動洗詞群組", cleanName)
    讀取洗詞群組()
    try {
        WebCallJS("refreshCraftPresets", BuildCraftPresetsJson(), "")
    }
    ShowTip("已刪除洗詞群組：【" . cleanName . "】")
}

AhkSaveGemSwapConfig(mainWv, weaponSwap) {
    global 寶石副手切換
    寶石副手切換 := weaponSwap
    sec := GetProfileIniSection("交換寶石定位")
    IniWrite(weaponSwap, "sidtooldata.ini", sec, "副手切換")
}

IsPoE1Active() {
    return WinActive("Path of Exile") && !WinActive("Path of Exile 2")
}

IsPoE2Active() {
    return WinActive("Path of Exile 2")
}

RunAutoClickLoop() {
    global clickStop, 連點模式, 滑鼠連點速度
    clickStop := false
    Sleep(100)
    if (clickStop || !WinActive("ahk_group PoEGames") || !IsAutoClickModifierHeld(連點模式)) {
        clickStop := false
        return
    }
    loop {
        if (clickStop || !WinActive("ahk_group PoEGames") || !IsAutoClickModifierHeld(連點模式)) {
            clickStop := false
            return
        }
        Click
        Sleep(滑鼠連點速度)
    }
}

IsAutoClickModifierHeld(mode) {
    ctrlHeld := GetKeyState("Ctrl") || GetKeyState("Ctrl", "P")
    shiftHeld := GetKeyState("Shift") || GetKeyState("Shift", "P")
    if (mode = "[Ctrl + 左鍵]")
        return ctrlHeld
    if (mode = "[Shift + 左鍵]")
        return shiftHeld
    if (mode = "[Ctrl / Shift + 左鍵]")
        return (ctrlHeld || shiftHeld)
    return false
}

IsColorWithinTolerance(c1, c2, tolerance := 20) {
    r1 := (c1 >> 16) & 0xFF
    g1 := (c1 >> 8) & 0xFF
    b1 := c1 & 0xFF

    r2 := (c2 >> 16) & 0xFF
    g2 := (c2 >> 8) & 0xFF
    b2 := c2 & 0xFF

    return (Abs(r1 - r2) <= tolerance && Abs(g1 - g2) <= tolerance && Abs(b1 - b2) <= tolerance)
}

CalibrateDialogOffsets(slot, targetX, targetY, savedColor, tolerance := 20) {
    global DialogValidOffsets
    if !IsObject(DialogValidOffsets)
        DialogValidOffsets := Map(1, "", 2, "")
    candidates := [-30, -24, -18, -12, -6, 0, 6, 12, 18, 24, 30]
    validList := []
    for _, off in candidates {
        checkX := targetX + off
        if (checkX < 0)
            continue
        curColor := PixelGetColor(checkX, targetY)
        if IsColorWithinTolerance(curColor, savedColor, tolerance)
            validList.Push(off)
    }
    if (validList.Length >= 3)
        DialogValidOffsets[slot] := validList
}

CheckDialogColorMatch(targetX, targetY, savedColor, tolerance := 20, slot := 0) {
    global DialogValidOffsets
    if (targetX = "" || targetX = "error" || targetX = "ERROR" || targetY = "" || targetY = "error" || targetY =
        "ERROR" || savedColor = "" || savedColor = "error" || savedColor = "ERROR")
        return false

    ; 若基準色為純黑或極暗色（如 0x000000），縮小容差以減少暗色遊戲場景誤判
    rRef := (savedColor >> 16) & 0xFF
    gRef := (savedColor >> 8) & 0xFF
    bRef := savedColor & 0xFF
    if (rRef <= 18 && gRef <= 18 && bRef <= 18 && tolerance > 8)
        tolerance := 8

    ; 1. 若已有 Enter 校準後的框內有效採樣點快取，僅採樣框內點（100% 不超框）
    if (slot > 0 && IsObject(DialogValidOffsets) && IsObject(DialogValidOffsets[slot]) && DialogValidOffsets[slot].Length >=
    3) {
        validOffsets := DialogValidOffsets[slot]
        total := validOffsets.Length
        reqHits := (total >= 3) ? 3 : total
        hits := 0
        for idx, off in validOffsets {
            checkX := targetX + off
            curColor := PixelGetColor(checkX, targetY)
            if IsColorWithinTolerance(curColor, savedColor, tolerance) {
                hits++
                if (hits >= reqHits)
                    return true
            }
            ; 若剩餘點數已不足以達成門檻，提早結束
            if (hits + (total - idx) < reqHits)
                return false
        }
        return false
    }

    ; 2. 尚未校準前的保底機制：雙向分段共識（左側組 + 中心 / 右側組 + 中心）
    centerColor := PixelGetColor(targetX, targetY)
    centerHit := IsColorWithinTolerance(centerColor, savedColor, tolerance) ? 1 : 0

    leftOffsets := [-6, -12, -18, -24]
    leftHits := centerHit
    for idx, off in leftOffsets {
        checkX := targetX + off
        if (checkX >= 0) {
            curColor := PixelGetColor(checkX, targetY)
            if IsColorWithinTolerance(curColor, savedColor, tolerance) {
                leftHits++
                if (leftHits >= 3)
                    return true
            }
        }
        if (leftHits + (4 - idx) < 3)
            break
    }

    rightOffsets := [6, 12, 18, 24]
    rightHits := centerHit
    for idx, off in rightOffsets {
        checkX := targetX + off
        curColor := PixelGetColor(checkX, targetY)
        if IsColorWithinTolerance(curColor, savedColor, tolerance) {
            rightHits++
            if (rightHits >= 3)
                return true
        }
        if (rightHits + (4 - idx) < 3)
            break
    }

    return false
}

IsPoEDialogActive(tolerance := 20) {
    global 顏色5_X, 顏色5_Y, 顏色5_C, 顏色6_X, 顏色6_Y, 顏色6_C
    if CheckDialogColorMatch(顏色5_X, 顏色5_Y, 顏色5_C, tolerance, 1)
        return 1
    if CheckDialogColorMatch(顏色6_X, 顏色6_Y, 顏色6_C, tolerance, 2)
        return 2
    return 0
}

ShowLayeredTransGui(guiObj, x, y, w, h, transColor := "FF00FF") {
    prevHidden := A_DetectHiddenWindows
    DetectHiddenWindows(true)
    guiObj.Show("x" . x . " y" . y . " w" . w . " h" . h . " Hide")
    WinSetTransColor(transColor, "ahk_id " . guiObj.Hwnd)
    DetectHiddenWindows(prevHidden)
    guiObj.Show("NoActivate")
}

MeasureTextRect(hWndCtrl, text, &outW, &outH) {
    hFont := DllCall("SendMessage", "Ptr", hWndCtrl, "UInt", 0x31, "Ptr", 0, "Ptr", 0, "Ptr")
    hdc := DllCall("GetDC", "Ptr", hWndCtrl, "Ptr")
    oldFont := hFont ? DllCall("SelectObject", "Ptr", hdc, "Ptr", hFont, "Ptr") : 0
    rc := Buffer(16, 0)
    DllCall("DrawText", "Ptr", hdc, "Str", text, "Int", -1, "Ptr", rc, "UInt", 0x400 | 0x800 | 0x20)
    if (oldFont)
        DllCall("SelectObject", "Ptr", hdc, "Ptr", oldFont, "Ptr")
    DllCall("ReleaseDC", "Ptr", hWndCtrl, "Ptr", hdc)
    outW := NumGet(rc, 8, "Int") - NumGet(rc, 0, "Int")
    outH := NumGet(rc, 12, "Int") - NumGet(rc, 4, "Int")
}

ShowCaptureOverlay(cx, cy, borderColor := "00FF88") {
    global CaptureOverlayGui
    static lastColor := ""
    w := 68
    h := 18
    b := 2
    x := cx - (w // 2)
    y := cy - (h // 2)

    if (!IsSet(CaptureOverlayGui) || !CaptureOverlayGui || !WinExist("ahk_id " . CaptureOverlayGui.Hwnd) || lastColor !=
    borderColor) {
        try CaptureOverlayGui.Destroy()
        CaptureOverlayGui := Gui("+AlwaysOnTop -Caption +ToolWindow +E0x20 +E0x08000000 +E0x80000 -DPIScale")
        CaptureOverlayGui.BackColor := "FF00FF"
        CaptureOverlayGui.MarginX := 0
        CaptureOverlayGui.MarginY := 0
        CaptureOverlayGui.Add("Progress", "x0 y0 w" . w . " h" . b . " Background" . borderColor, 0)
        CaptureOverlayGui.Add("Progress", "x0 y" . (h - b) . " w" . w . " h" . b . " Background" . borderColor, 0)
        CaptureOverlayGui.Add("Progress", "x0 y0 w" . b . " h" . h . " Background" . borderColor, 0)
        CaptureOverlayGui.Add("Progress", "x" . (w - b) . " y0 w" . b . " h" . h . " Background" . borderColor, 0)
        ShowLayeredTransGui(CaptureOverlayGui, x, y, w, h, "FF00FF")
        lastColor := borderColor
    }
    else {
        CaptureOverlayGui.Show("x" . x . " y" . y . " w" . w . " h" . h . " NoActivate")
    }
}

HideCaptureOverlay() {
    global CaptureOverlayGui
    try {
        if (IsSet(CaptureOverlayGui) && IsObject(CaptureOverlayGui))
            CaptureOverlayGui.Hide()
    }
}

UpdateCaptureOverlay(*) {
    global
    if (捕捉模式 != 1 || 捕捉類型 != "color" || (捕捉代號 != 5 && 捕捉代號 != 6)) {
        SetTimer(UpdateCaptureOverlay, 0)
        HideCaptureOverlay()
        return
    }
    MouseGetPos(&ovX, &ovY)
    ovCenterC := PixelGetColor(ovX, ovY)
    ovSafe := false
    if (ovX - 24 >= 0) {
        ovLeftC := PixelGetColor((ovX - 24), ovY)
        ovRightC := PixelGetColor((ovX + 24), ovY)
        if (IsColorWithinTolerance(ovLeftC, ovCenterC, 20) && IsColorWithinTolerance(ovRightC, ovCenterC, 20))
            ovSafe := true
    }
    if (捕捉模式 != 1 || 捕捉類型 != "color" || (捕捉代號 != 5 && 捕捉代號 != 6)) {
        SetTimer(UpdateCaptureOverlay, 0)
        HideCaptureOverlay()
        return
    }
    ShowCaptureOverlay(ovX, ovY, ovSafe ? "00FF88" : "FF4444")
    return

}
OnToolboxExit(ExitReason, ExitCode) {
    global StatusHudGui, ToastNormalGui, ToastAlertGui, CaptureBannerGui, HudOverviewGui, InspectCardGui
    DisarmOverlayCancelEsc()
    ReleaseHeldDetonateKey()
    ReleaseInputModifiers()
    HideCaptureOverlay()
    HideCaptureBanner()
    HideRegexBarOverlay()
    HideSkillHudOverlays()
    ShutdownSkillHudGdip()
    HidePointPreviewMarkers(false)
    RemoveInspectCard()
    try {
        if (IsObject(ToastNormalGui))
            ToastNormalGui.Hide()
    }
    try {
        if (IsObject(ToastAlertGui))
            ToastAlertGui.Hide()
    }
    try {
        if (IsObject(HudOverviewGui))
            HudOverviewGui.Hide()
    }
    try {
        if (IsSet(StatusHudGui) && StatusHudGui)
            StatusHudGui.Hide()
    }
    return 0
}

IsValidCoordPair(x, y) {
    return (x != "" && x != "error" && x != "ERROR" && y != "" && y != "error" && y != "ERROR" && (x + 0) > 0 && (y + 0
    ) > 0)
}

AddPreviewPointIfValid(markers, x, y, label, color := "00E5FF", compact := false) {
    if (IsValidCoordPair(x, y))
        markers.Push({ x: Round(x + 0), y: Round(y + 0), label: label, color: color, compact: compact, isGridDot: false })
}

AhkPreviewAnchors(mainWv, type, id := 0) {
    global 顏色5_X, 顏色5_Y, 顏色6_X, 顏色6_Y
    global 背包左上_X, 背包左上_Y, 背包右下_X, 背包右下_Y, 背包步長_X, 背包步長_Y
    global 確認按鈕_X, 確認按鈕_Y, 重骰按鈕_X, 重骰按鈕_Y
    global 寶石1_X, 寶石1_Y, 寶石2_X, 寶石2_Y, 傳送卷軸_X, 傳送卷軸_Y
    global PoE2拆解_X, PoE2拆解_Y, PoE2重鑄鈕_X, PoE2重鑄鈕_Y, PoE2重鑄果_X, PoE2重鑄果_Y
    global PoE2蛻變_X, PoE2蛻變_Y, PoE2增幅_X, PoE2增幅_Y, PoE2點金_X, PoE2點金_Y
    global PoE2富豪_X, PoE2富豪_Y, PoE2崇高_X, PoE2崇高_Y, PoE2瓦爾_X, PoE2瓦爾_Y
    global 洗詞目標_X, 洗詞目標_Y, 洗詞改造_X, 洗詞改造_Y, 洗詞增幅_X, 洗詞增幅_Y
    global 洗詞蛻變_X, 洗詞蛻變_Y, 洗詞重鑄_X, 洗詞重鑄_Y, 洗詞混沌_X, 洗詞混沌_Y
    global 洗詞點金_X, 洗詞點金_Y, 洗詞瓦爾_X, 洗詞瓦爾_Y, 洗詞工匠_X, 洗詞工匠_Y
    global 洗詞連結_X, 洗詞連結_Y, 洗詞幻色_X, 洗詞幻色_Y
    markers := []

    if (type = "color") {
        if (id = 0 || id = 5)
            AddPreviewPointIfValid(markers, 顏色5_X, 顏色5_Y, "對話框(1)", "00E5FF")
        if (id = 0 || id = 6)
            AddPreviewPointIfValid(markers, 顏色6_X, 顏色6_Y, "對話框(2)", "38BDF8")
    }
    else if (type = "bag") {
        if (id = 0 || id = 1)
            AddPreviewPointIfValid(markers, 背包左上_X, 背包左上_Y, "背包左上首格", "22C55E")
        if (id = 0 || id = 2)
            AddPreviewPointIfValid(markers, 背包右下_X, 背包右下_Y, "背包右下末格", "22C55E")
        if (id = 0 && IsValidCoordPair(背包左上_X, 背包左上_Y) && IsValidCoordPair(背包右下_X, 背包右下_Y) && 背包步長_X > 0 && 背包步長_Y > 0) {
            loop 12 {
                cIdx := A_Index
                gx := Round(背包左上_X + (cIdx - 1) * 背包步長_X)
                loop 5 {
                    rIdx := A_Index
                    if ((cIdx = 1 && rIdx = 1) || (cIdx = 12 && rIdx = 5))
                        continue
                    gy := Round(背包左上_Y + (rIdx - 1) * 背包步長_Y)
                    markers.Push({ x: gx, y: gy, label: "", color: "22C55E", compact: true, isGridDot: true })
                }
            }
        }
    }
    else if (type = "haggle") {
        if (id = 0 || id = 1)
            AddPreviewPointIfValid(markers, 確認按鈕_X, 確認按鈕_Y, "確認按鈕", "F59E0B")
        if (id = 0 || id = 2)
            AddPreviewPointIfValid(markers, 重骰按鈕_X, 重骰按鈕_Y, "重骰按鈕", "F59E0B")
    }
    else if (type = "gemSwap") {
        if (id = 0 || id = 1)
            AddPreviewPointIfValid(markers, 寶石1_X, 寶石1_Y, "交換寶石1 (插槽)", "A78BFA")
        if (id = 0 || id = 2)
            AddPreviewPointIfValid(markers, 寶石2_X, 寶石2_Y, "交換寶石2 (背包)", "A78BFA")
    }
    else if (type = "portalScroll") {
        AddPreviewPointIfValid(markers, 傳送卷軸_X, 傳送卷軸_Y, "傳送卷軸", "38BDF8")
    }
    else if (type = "craft") {
        craftVars := ["洗詞目標", "洗詞改造", "洗詞增幅", "洗詞蛻變", "洗詞重鑄", "洗詞混沌", "洗詞點金", "洗詞瓦爾", "洗詞工匠", "洗詞連結", "洗詞幻色"]
        if (id > 0) {
            vName := craftVars[id]
            if (vName != "")
                AddPreviewPointIfValid(markers, %vName%_X, %vName%_Y, GetAnchorDisplayName("craft", id), "F472B6")
        }
        else {
            loop 11 {
                vName := craftVars[A_Index]
                AddPreviewPointIfValid(markers, %vName%_X, %vName%_Y, A_Index . "." . GetAnchorDisplayName("craft",
                    A_Index), "F472B6", true)
            }
        }
    }
    else if (type = "poe2Bench") {
        p2Vars := Map(1, "PoE2拆解", 5, "PoE2重鑄鈕", 6, "PoE2重鑄果", 7, "PoE2蛻變", 8, "PoE2增幅", 9, "PoE2點金", 10, "PoE2富豪", 11,
            "PoE2崇高", 12, "PoE2瓦爾")
        if (id = -1) {
            for _, pIdx in [1, 5, 6] {
                vName := p2Vars[pIdx]
                AddPreviewPointIfValid(markers, %vName%_X, %vName%_Y, GetAnchorDisplayName("poe2Bench", pIdx), "00E5FF"
                )
            }
        }
        else if (id = 0) {
            for _, pIdx in [7, 8, 9, 10, 11, 12] {
                vName := p2Vars[pIdx]
                AddPreviewPointIfValid(markers, %vName%_X, %vName%_Y, GetAnchorDisplayName("poe2Bench", pIdx), "38BDF8",
                true)
            }
        }
        else {
            vName := p2Vars.Get(IsInteger(id) ? Integer(id) : id, "")
            if (vName != "")
                AddPreviewPointIfValid(markers, %vName%_X, %vName%_Y, GetAnchorDisplayName("poe2Bench", id), "00E5FF")
        }
    }
    else if (type = "skillHud") {
        idx := IsInteger(id) ? Integer(id) : 0
        if (IsObject(skillHudSlots) && idx >= 1 && idx <= skillHudSlots.Length) {
            sl := skillHudSlots[idx]
            AddPreviewPointIfValid(markers, sl.x, sl.y, "⏳ 技能 HUD 槽位 #" . idx, "38BDF8")
        }
    }
    else if (type = "lowHp") {
        AddPreviewPointIfValid(markers, lowHpAlertX, lowHpAlertY, "🩸 低血／護盾警戒點", "EF4444")
    }

    if (markers.Length = 0) {
        ShowTip("⚠️ 該項目尚未抓取座標，請先點「📍 抓取」完成定位！", 3500)
        return
    }
    ShowPointPreviewMarkers(markers, 4500, true)
}

ShowPointPreviewMarkers(markers, durationMs := 4500, restoreUI := true, bannerText := "") {
    global mainWv, previewOverlayActive, previewRestoreUI
    static previewHwnd := 0
    if (!IsObject(markers) || markers.Length = 0)
        return
    SetTimer(PreviewOverlayTimeout, 0)
    previewOverlayActive := true
    previewRestoreUI := restoreUI
    ArmOverlayCancelEsc()
    mainWv.Hide()
    FocusGameForOverlay()

    vX := SysGet(76)
    vY := SysGet(77)
    vW := SysGet(78)
    vH := SysGet(79)
    if (vW <= 0 || vH <= 0) {
        vX := 0
        vY := 0
        vW := A_ScreenWidth
        vH := A_ScreenHeight
    }

    dpiScale := A_ScreenDPI / 96.0
    if (dpiScale < 1)
        dpiScale := 1.0
    uiScale := GetEffectiveUiScalePct() / 100.0
    prevScale := (uiScale > dpiScale) ? uiScale : dpiScale
    prevPt := Round(10.0 * (prevScale / dpiScale))
    if (prevPt < 9)
        prevPt := 9
    else if (prevPt > 22)
        prevPt := 22

    global AnchorPreviewGui
    try AnchorPreviewGui.Destroy()
    AnchorPreviewGui := Gui("+AlwaysOnTop -Caption +ToolWindow +E0x20 +E0x08000000 +E0x80000 -DPIScale")
    AnchorPreviewGui.BackColor := "FF00FF"
    AnchorPreviewGui.MarginX := 0
    AnchorPreviewGui.MarginY := 0
    AnchorPreviewGui.SetFont("s" prevPt " Bold cF8FAFC", "Microsoft JhengHei UI")
    measureCtrl := AnchorPreviewGui.Add("Text", "x-2000 y-2000 w10 h10", "M")
    hMeasureCtrl := measureCtrl.Hwnd

    bannerTxt := (bannerText != "") ? bannerText : "👁️ 定位點視覺預覽中（按 Esc 或 4.5 秒後自動返回）"
    MeasureTextRect(hMeasureCtrl, bannerTxt, &bw, &bh)
    padBannerW := Round(32 * prevScale)
    padBannerH := Round(14 * prevScale)
    bannerW := bw + padBannerW
    bannerH := bh + padBannerH
    bannerX := (vW - bannerW) // 2
    if (bannerX < 10)
        bannerX := 10
    AnchorPreviewGui.Add("Progress", "x" . bannerX . " y16 w" . bannerW . " h" . bannerH . " Background38BDF8", 0)
    AnchorPreviewGui.Add("Progress", "x" . (bannerX + 1) . " y17 w" . (bannerW - 2) . " h" . (bannerH - 2) .
    " Background0F172A", 0)
    AnchorPreviewGui.Add("Text", "x" . (bannerX + (padBannerW // 2) - 2) . " y" . (16 + (padBannerH // 2)) . " w" . (bw +
        4) . " h" . bh . " Center c38BDF8 Background0F172A +0x80", bannerTxt)

    for idx, m in markers {
        lx := Round(m.x - vX)
        ly := Round(m.y - vY)
        ringBg := (m.color != "") ? m.color : "00E5FF"
        if (m.isGridDot) {
            AnchorPreviewGui.Add("Progress", "x" . (lx - 3) . " y" . (ly - 3) . " w6 h6 Background" . ringBg, 0)
            continue
        }
        AnchorPreviewGui.Add("Progress", "x" . (lx - 8) . " y" . (ly - 8) . " w16 h16 Background" . ringBg, 0)
        AnchorPreviewGui.Add("Progress", "x" . (lx - 6) . " y" . (ly - 6) . " w12 h12 Background0F172A", 0)
        AnchorPreviewGui.Add("Progress", "x" . (lx - 2) . " y" . (ly - 2) . " w4 h4 BackgroundFACC15", 0)

        lblText := m.compact ? m.label : (m.label . " (" . m.x . ", " . m.y . ")")
        MeasureTextRect(hMeasureCtrl, lblText, &tw, &th)
        lblW := tw + 24
        lblH := th + 10
        if (m.compact) {
            txtX := lx - (lblW // 2)
            txtY := (Mod(idx, 2) = 1) ? (ly + 11) : (ly - lblH - 10)
        }
        else {
            txtX := (lx + 14 + lblW > vW) ? (lx - lblW - 14) : (lx + 14)
            txtY := ly - (lblH // 2)
        }
        if (txtX < 4)
            txtX := 4
        if (txtX + lblW > vW - 4)
            txtX := vW - lblW - 4
        if (txtY < 4)
            txtY := 4
        if (txtY + lblH > vH - 4)
            txtY := vH - lblH - 4
        AnchorPreviewGui.Add("Progress", "x" . txtX . " y" . txtY . " w" . lblW . " h" . lblH . " Background" . ringBg,
            0)
        AnchorPreviewGui.Add("Progress", "x" . (txtX + 1) . " y" . (txtY + 1) . " w" . (lblW - 2) . " h" . (lblH - 2) .
        " Background0F172A", 0)
        AnchorPreviewGui.Add("Text", "x" . (txtX + 10) . " y" . (txtY + 5) . " w" . (tw + 4) . " h" . th .
        " Center cF8FAFC Background0F172A +0x80", lblText)
    }

    ShowLayeredTransGui(AnchorPreviewGui, vX, vY, vW, vH, "FF00FF")
    SetTimer(PreviewOverlayTimeout, "-" . ((durationMs > 0) ? durationMs : 4500))
}

HidePointPreviewMarkers(restore := false) {
    global previewOverlayActive, previewRestoreUI, lastUISection, AnchorPreviewGui
    SetTimer(PreviewOverlayTimeout, 0)
    DisarmOverlayCancelEsc()
    wasRestore := (restore && previewOverlayActive && previewRestoreUI)
    previewOverlayActive := false
    previewRestoreUI := false
    try {
        if (IsSet(AnchorPreviewGui) && AnchorPreviewGui)
            AnchorPreviewGui.Destroy()
    }
    if (wasRestore)
        OpenUISection(lastUISection != "" ? lastUISection : "intro")
}

PreviewOverlayTimeout(*) {
    global
    HidePointPreviewMarkers(true)
    return

    ;[探險討價還價(圖貞 Haggle) 快捷鍵]--------------------------------------------------------------------------------------

}
$1:: {
    global
    if (!GetKeyState("capslock", "T") || Toolbutton = 1 || WinActive("ahk_id " . mainWv.hWnd) || !IsPoE1Active()) {
        SetTimer(防呆藥水1計時器, 0)
        防呆藥水鎖1 := "無"
        Send("1")
    }
    else {
        if (確認按鈕_X = "" || 確認按鈕_X = 0 || 確認按鈕_Y = "" || 確認按鈕_Y = 0) {
            ShowTip("尚未設定【確認按鈕】座標！請先在菜單設置中進行定位抓取。 ")
            SetTimer(防呆藥水1計時器, 0)
            防呆藥水鎖1 := "無"
            Send("1")
            return
        }
        MouseClick("left")
        FirstH := Random(vFirstMin, vFirstMax)
        loop FirstH {
            Send("{WheelDown 1}")
            vHagglingScrollSpeed := Random(vHagglingScrollSpeedMin, vHagglingScrollSpeedMax)
            Sleep(vHagglingScrollSpeed)
        }
        MouseGetPos(&rCordXX, &rCordYY)
        BlockInput("MouseMove")
        MouseMove(確認按鈕_X, 確認按鈕_Y, 0)
        vMouseMoveDelaySpeed := Random(vMouseMoveDelaySpeedMin, vMouseMoveDelaySpeedMax)
        Sleep(vMouseMoveDelaySpeed)
        MouseClick("left")
        vMouseMoveDelaySpeed := Random(vMouseMoveDelaySpeedMin, vMouseMoveDelaySpeedMax)
        Sleep(vMouseMoveDelaySpeed)
        LastH := Random(vLastMin, vLastMax)
        loop LastH {
            Send("{WheelDown 1}")
            Sleep(vHagglingScrollSpeed)
        }
        vMouseMoveDelaySpeed := Random(vMouseMoveDelaySpeedMin, vMouseMoveDelaySpeedMax)
        Sleep(vMouseMoveDelaySpeed)
        MouseClick("left")
        Sleep(vClickDelaySpeed)
        MouseClick("left")
        MouseMove(rCordXX, rCordYY, 0)
        BlockInput("MouseMoveOff")
    }
    return

}
$2:: {
    global
    if (!GetKeyState("capslock", "T") || Toolbutton = 1 || WinActive("ahk_id " . mainWv.hWnd) || !IsPoE1Active()) {
        SetTimer(防呆藥水2計時器, 0)
        防呆藥水鎖2 := "無"
        Send("2")
    }
    else {
        if (重骰按鈕_X = "" || 重骰按鈕_X = 0 || 重骰按鈕_Y = "" || 重骰按鈕_Y = 0) {
            ShowTip("尚未設定【重骰按鈕】座標！請先在菜單設置中進行定位抓取。 ")
            SetTimer(防呆藥水2計時器, 0)
            防呆藥水鎖2 := "無"
            Send("2")
            return
        }
        BlockInput("MouseMove")
        MouseGetPos(&rCordXX, &rCordYY)
        MouseMove(重骰按鈕_X, 重骰按鈕_Y, 0)
        Sleep(vClickDelaySpeed)
        MouseClick("left")
        MouseMove(rCordXX, rCordYY, 0)
        BlockInput("MouseMoveOff")
    }
    return

    ;[一鍵快速交換寶石(Gem Swap) 快捷鍵]----------------------------------------------------------------------------------

}
$4:: {
    global
    if (!GetKeyState("capslock", "T") || Toolbutton = 1 || WinActive("ahk_id " . mainWv.hWnd) || activeGameProfile !=
    "PoE1" || !IsPoE1Active()) {
        SetTimer(防呆藥水4計時器, 0)
        防呆藥水鎖4 := "無"
        Send("4")
    }
    else {
        if (寶石1_X = "" || 寶石1_X = 0 || 寶石1_Y = "" || 寶石1_Y = 0 || 寶石2_X = "" || 寶石2_X = 0 || 寶石2_Y = "" || 寶石2_Y = 0) {
            ShowTip("尚未設定交換寶石座標！請先在菜單設置中進行定位抓取。 ")
            SetTimer(防呆藥水4計時器, 0)
            防呆藥水鎖4 := "無"
            Send("4")
            return
        }
        執行寶石交換()
    }
    return

}
執行寶石交換(*) {
    global
    BlockInput("MouseMove")
    MouseGetPos(&origGemX, &origGemY)

    ; 開啟背包
    Send("{i}")
    Sleep(100)

    ; 移動至【交換寶石1】插槽拔出寶石 (右鍵拔出)
    MouseMove(寶石1_X, 寶石1_Y, 0)
    Sleep(vGemDelay)
    Click("Right")
    Sleep(vGemDelay)

    ; 若有勾選切換副手，切換武器
    if (寶石副手切換 = 1 || 寶石副手切換 = "1" || 寶石副手切換 = "true") {
        Send("{x}")
        Sleep(vGemDelay)
    }

    ; 移動至【交換寶石2】背包對調寶石 (左鍵對調)
    MouseMove(寶石2_X, 寶石2_Y, 0)
    Sleep(vGemDelay)
    Click("Left")
    Sleep(vGemDelay)

    ; 若有切換副手，切換回主手
    if (寶石副手切換 = 1 || 寶石副手切換 = "1" || 寶石副手切換 = "true") {
        Send("{x}")
        Sleep(vGemDelay)
    }

    ; 移動回【交換寶石1】插槽鑲嵌新寶石 (左鍵鑲嵌)
    MouseMove(寶石1_X, 寶石1_Y, 0)
    Sleep(vGemDelay)
    Click("Left")
    Sleep(vGemDelay)

    ; 關閉背包
    Send("{i}")
    Sleep(50)

    ; 游標還原至原位
    MouseMove(origGemX, origGemY, 0)
    BlockInput("MouseMoveOff")
    ShowTip("寶石交換完成！ ")
    return

    ;[自動洗詞系統 (PoE 1 通貨頁 / 批次洗背包地圖)]------------------------------------------------------------------------

}
EscapeJsonStr(s) {
    s := StrReplace(s, "\", "\\")
    s := StrReplace(s, "`"", "\`"")
    s := StrReplace(s, "`r", "")
    s := StrReplace(s, "`n", "\n")
    return s
}

讀取洗詞設置(*) {
    global
    洗詞範圍 := IniRead("sidtooldata.ini", "自動洗詞設置", "洗詞範圍", "單一目標格")
    洗詞模式 := IniRead("sidtooldata.ini", "自動洗詞設置", "洗詞模式", "改造石模式")
    洗詞匹配邏輯 := IniRead("sidtooldata.ini", "自動洗詞設置", "洗詞匹配邏輯", "OR")
    洗詞使用瓦爾 := IniRead("sidtooldata.ini", "自動洗詞設置", "洗詞使用瓦爾", "0")
    洗詞最大次數 := IniRead("sidtooldata.ini", "自動洗詞設置", "洗詞最大次數", "200")
    洗詞延遲 := IniRead("sidtooldata.ini", "自動洗詞設置", "洗詞延遲", "120")
    rawWL := IniRead("sidtooldata.ini", "自動洗詞設置", "洗詞白名單", A_Space)
    rawBL := IniRead("sidtooldata.ini", "自動洗詞設置", "洗詞黑名單", A_Space)
    洗詞目標洞數 := IniRead("sidtooldata.ini", "自動洗詞設置", "洗詞目標洞數", "6")
    洗詞目標連線 := IniRead("sidtooldata.ini", "自動洗詞設置", "洗詞目標連線", "6")
    洗詞目標紅洞 := IniRead("sidtooldata.ini", "自動洗詞設置", "洗詞目標紅洞", "0")
    洗詞目標綠洞 := IniRead("sidtooldata.ini", "自動洗詞設置", "洗詞目標綠洞", "0")
    洗詞目標藍洞 := IniRead("sidtooldata.ini", "自動洗詞設置", "洗詞目標藍洞", "0")
    洗詞白名單 := (rawWL = "ERROR") ? "" : StrReplace(rawWL, "§NL§", "`n")
    洗詞黑名單 := (rawBL = "ERROR") ? "" : StrReplace(rawBL, "§NL§", "`n")

    craftKeys := ["洗詞目標", "洗詞改造", "洗詞增幅", "洗詞蛻變", "洗詞重鑄", "洗詞混沌", "洗詞點金", "洗詞瓦爾", "洗詞工匠", "洗詞連結", "洗詞幻色"]
    for _, cKey in craftKeys {
        tmpX := IniRead("sidtooldata.ini", "自動洗詞定位", cKey . "_X", "0")
        tmpY := IniRead("sidtooldata.ini", "自動洗詞定位", cKey . "_Y", "0")
        %cKey%_X := (tmpX = "ERROR" || tmpX = "") ? 0 : tmpX
        %cKey%_Y := (tmpY = "ERROR" || tmpY = "") ? 0 : tmpY
    }

    讀取洗詞群組()
    return

}
讀取洗詞群組(*) {
    global
    洗詞群組List := []
    presetSection := IniRead("sidtooldata.ini", "自動洗詞群組", , "")
    if (presetSection != "" && presetSection != "ERROR") {
        loop parse, presetSection, "`n", "`r" {
            eqPos := InStr(A_LoopField, "=")
            if (eqPos <= 1)
                continue
            pName := Trim(SubStr(A_LoopField, 1, eqPos - 1))
            pRaw := SubStr(A_LoopField, eqPos + 1)
            parts := StrSplit(pRaw, "§PSEP§")
            pLogic := (parts.Length >= 1 && parts[1] != "") ? parts[1] : "OR"
            pWL := (parts.Length >= 2) ? StrReplace(parts[2], "§NL§", "`n") : ""
            pBL := (parts.Length >= 3) ? StrReplace(parts[3], "§NL§", "`n") : ""
            洗詞群組List.Push({ name: pName, logic: pLogic, wl: pWL, bl: pBL })
        }
    }
    return

}
BuildCraftPresetsJson() {
    global 洗詞群組List
    out := "["
    if IsObject(洗詞群組List) {
        for idx, p in 洗詞群組List {
            if (idx > 1)
                out .= ","
            out .= "{`"name`":`"" . EscapeJsonStr(p.name) . "`",`"logic`":`"" . EscapeJsonStr(p.logic) . "`",`"wl`":`"" .
            EscapeJsonStr(p.wl) . "`",`"bl`":`"" . EscapeJsonStr(p.bl) . "`"}"
        }
    }
    out .= "]"
    return out
}

NormalizeHotkeyCompare(hk) {
    return Format("{:L}", RegExReplace(Trim(hk), "^[~*$]+", ""))
}

IsSameCraftAndPoe2Hotkey() {
    global 快捷鍵_F6, 快捷鍵_Poe2Craft
    n1 := NormalizeHotkeyCompare(快捷鍵_F6)
    n2 := NormalizeHotkeyCompare(快捷鍵_Poe2Craft)
    return (n1 != "" && n1 = n2)
}

HK_F6_Label(*) {
    global
    if (autoCraftActive) {
        autoCraftStopRequested := true
        ShowTip("正在停止自動洗詞...")
        return
    }
    if (IsPoE2Active()) {
        nF6 := NormalizeHotkeyCompare(快捷鍵_F6)
        if (IsSameCraftAndPoe2Hotkey()) {
            HK_Poe2Craft_Label()
            return
        }
        if (nF6 != "" && nF6 = NormalizeHotkeyCompare(快捷鍵_Poe2Salvage)) {
            HK_Poe2Salvage_Label()
            return
        }
        if (nF6 != "" && nF6 = NormalizeHotkeyCompare(快捷鍵_Poe2Reforge)) {
            HK_Poe2Reforge_Label()
            return
        }
    }
    if !IsPoE1Active() {
        ShowTip("自動洗詞目前僅支援在 Path of Exile 1 視窗內執行！ ")
        return
    }
    執行自動洗詞()
    return

}
執行自動洗詞(*) {
    global
    ; 驗證必要座標
    if (洗詞範圍 = "單一目標格" && (洗詞目標_X <= 0 || 洗詞目標_Y <= 0)) {
        ShowTip("⚠️ 尚未設定【目標裝備/地圖格】座標，已為您開啟「🔮 自動洗詞」...", 4500)
        OpenUISection("craft")
        return
    }
    if (洗詞範圍 = "批次洗背包地圖" && (背包左上_X = "error" || 背包左上_X = "" || 背包右下_X = "error" || 背包右下_X = "" || 背包步長_X <= 0 ||
        背包步長_Y <= 0)) {
        ShowTip("⚠️ 批次洗背包地圖需先完成背包首末格定位，已為您開啟「📍 座標定位」...", 4500)
        OpenUISection("anchor")
        return
    }
    if (洗詞模式 = "改造石模式" || 洗詞模式 = "改造+增幅模式") {
        if (洗詞改造_X <= 0 || 洗詞蛻變_X <= 0 || 洗詞重鑄_X <= 0 || 洗詞增幅_X <= 0) {
            ShowTip("⚠️ 改造石模式需設定【改造石】、【增幅石】、【蛻變石】與【重鑄石】座標，已為您開啟設定頁...", 4500)
            OpenUISection("craft")
            return
        }
    }
    else if (洗詞模式 = "點金+重鑄模式") {
        if (洗詞點金_X <= 0 || 洗詞重鑄_X <= 0) {
            ShowTip("⚠️ 點金+重鑄模式需設定【點金石】與【重鑄石】座標，已為您開啟設定頁...", 4500)
            OpenUISection("craft")
            return
        }
    }
    else if (洗詞模式 = "混沌石模式" && 洗詞混沌_X <= 0) {
        ShowTip("⚠️ 混沌石模式需設定【混沌石】座標，已為您開啟設定頁...", 4500)
        OpenUISection("craft")
        return
    }
    else if (洗詞模式 = "工匠石模式" && 洗詞工匠_X <= 0) {
        ShowTip("⚠️ 工匠石模式需設定【工匠石】座標，已為您開啟設定頁...", 4500)
        OpenUISection("craft")
        return
    }
    else if (洗詞模式 = "連結石模式" && 洗詞連結_X <= 0) {
        ShowTip("⚠️ 連結石模式需設定【連結石】座標，已為您開啟設定頁...", 4500)
        OpenUISection("craft")
        return
    }
    else if (洗詞模式 = "幻色石模式" && 洗詞幻色_X <= 0) {
        ShowTip("⚠️ 幻色石模式需設定【幻色石】座標，已為您開啟設定頁...", 4500)
        OpenUISection("craft")
        return
    }
    if ((洗詞使用瓦爾 = 1 || 洗詞使用瓦爾 = "1" || 洗詞使用瓦爾 = "true") && (洗詞瓦爾_X <= 0 || 洗詞瓦爾_Y <= 0)) {
        ShowTip("⚠️ 已勾選達標後使用瓦爾寶珠，請先設定【瓦爾寶珠】座標，已為您開啟設定頁...", 4500)
        OpenUISection("craft")
        return
    }

    global craftStats := Map()
    autoCraftActive := true
    autoCraftStopRequested := false
    UpdateStatusHud()
    ClipSaved := ClipboardAll()

    if (洗詞範圍 = "批次洗背包地圖") {
        craftedCount := 0
        skippedCount := 0
        stoppedEarly := false
        loop 12 {
            colIdx := A_Index
            slotX := Round(掃描開始左上_X + (colIdx - 1) * 背包步長_X)
            loop 5 {
                if (IsAutoCraftStopped()) {
                    ShowTip("🛑 已手動或切換視窗停止自動洗詞。" . FormatCraftStats(craftStats), 8000)
                    stoppedEarly := true
                    break
                }
                rowIdx := A_Index
                slotIdx := (colIdx - 1) * 5 + rowIdx
                if (清包保留Array[slotIdx])
                    continue
                slotY := Round(掃描開始左上_Y + (rowIdx - 1) * 背包步長_Y)
                ShowTip("🔮 批次洗圖中：第 " . colIdx . " 欄 第 " . rowIdx . " 列 (完成 " . craftedCount . " / 跳過 " . skippedCount .
                    " / 按 Esc 停止)")
                res := CraftSingleTarget(slotX, slotY, true)
                if (res = "STOP") {
                    stoppedEarly := true
                    break
                }
                else if (res = "SUCCESS")
                    craftedCount++
                else
                    skippedCount++
            }
            if (stoppedEarly)
                break
        }
        if (!stoppedEarly && craftedCount > 0)
            SoundBeep(750, 200)
        if (!stoppedEarly)
            ShowTip("🎉 批次洗圖完成！共洗好 " . craftedCount . " 張地圖，跳過 " . skippedCount . " 格。" . FormatCraftStats(craftStats),
            8000)
    }
    else {
        ShowTip("🔮 自動洗詞啟動中（按 Esc 或再按熱鍵立即停止）...")
        res := CraftSingleTarget(洗詞目標_X, 洗詞目標_Y, false)
        if (res = "SUCCESS") {
            SoundBeep(750, 200)
            hitNote := (lastMatchedCraftRule != "") ? ("【命中：" . lastMatchedCraftRule . "】") : ""
            ShowTip("🎉 自動洗詞達標完成！" . hitNote . FormatCraftStats(craftStats), 8000)
        }
    }

    finishTs := FormatTime(, "HH:mm:ss")
    statsPart := FormatCraftStats(craftStats)
    if (洗詞範圍 = "批次洗背包地圖")
        summaryStatus := stoppedEarly ? ("已中止（完成 " . craftedCount . " / 跳過 " . skippedCount . "）") : ("已完成 " .
            craftedCount . " 張地圖（跳過 " . skippedCount . "）")
    else
        summaryStatus := (res = "SUCCESS") ? ("達標完成" . ((lastMatchedCraftRule != "") ? ("【" . lastMatchedCraftRule .
            "】") : "")) : "已停止 / 未達標"
    lastPoe1CraftSummary := "[" . finishTs . "] " . 洗詞模式 . " — " . summaryStatus . ((statsPart != "") ? statsPart :
        "（無通貨消耗）")

    A_Clipboard := ClipSaved
    ClipSaved := ""
    autoCraftActive := false
    autoCraftStopRequested := false
    UpdateStatusHud()
    try {
        WebCallJS("syncDataFromAHK")
    }
    return

}
BuildItemReadFailHint(contextLabel := "背包／目標格") {
    global isPoEElevatedWarning
    if (isPoEElevatedWarning && !A_IsAdmin)
        return "⚠️ 無法讀取" . contextLabel . "物品：偵測到遊戲為「系統管理員」權限，請打開設定面板按「🛡️ 以管理員重啟」！"
    return "⚠️ 無法讀取" . contextLabel . "物品：請確認介面與背包已開啟、座標對準格子中心，且遊戲保留預設 Ctrl+Alt+C 複製詳細描述！"
}

CopyPoEItemAt(tgtX, tgtY) {
    MouseMove(tgtX, tgtY, 0)
    Sleep(30)
    A_Clipboard := ""
    Send("^!c")
    if !ClipWait(0.25)
        return ""
    return A_Clipboard
}

ReleaseInputModifiers() {
    if GetKeyState("Ctrl")
        Send("{Ctrl up}")
    if GetKeyState("Alt")
        Send("{Alt up}")
    if GetKeyState("Shift")
        Send("{Shift up}")
}

UseCurrencyOnTarget(currX, currY, tgtX, tgtY, delayMs, statKey := "") {
    global craftStats
    if (statKey != "") {
        if !IsObject(craftStats)
            craftStats := Map()
        craftStats[statKey] := (craftStats.Has(statKey) ? craftStats[statKey] : 0) + 1
    }
    ReleaseInputModifiers()
    MouseMove(currX, currY, 0)
    Sleep(45)
    Click("Right Down")
    Sleep(30)
    Click("Right Up")
    Sleep(50)
    MouseMove(tgtX, tgtY, 0)
    Sleep(45)
    Click("Left Down")
    Sleep(30)
    Click("Left Up")
    jitter := Random(0, 25)
    Sleep((delayMs + jitter))
}

FormatCraftStats(stats) {
    if !IsObject(stats)
        return ""
    order := ["改造", "增幅", "蛻變", "重鑄", "混沌", "點金", "富豪", "崇高", "工匠", "連結", "幻色", "瓦爾", "回收", "重鑄合成"]
    parts := ""
    for _, k in order {
        if (stats.Has(k) && stats[k] > 0)
            parts .= (parts != "" ? "、" : "") . k . " ×" . stats[k]
    }
    return (parts != "") ? ("｜統計：" . parts) : ""
}

IsNormalRarityText(itemText) {
    return (InStr(itemText, "稀有度: 普通") || InStr(itemText, "稀有度: 中") || InStr(itemText, "稀有度：普通") || InStr(itemText,
        "稀有度：中") || RegExMatch(itemText, "im)^(?:稀有度|Rarity)\s*[:：]\s*(?:普通|中|一般|Normal)\s*$"))
}

ParsePoEItemInfo(itemText) {
    info := { rarity: "", rawRarity: "", rawItemClass: "", isCorrupted: false, isUnidentified: false, isMap: false,
        isWaystone: false, waystoneTier: 0, itemLevel: 0, hasQuality: false, isGem: false, isCurrency: false,
        isFlaskOrCharm: false, baseName: "", itemTitle: "", modText: "", modLineCount: 0, modCount: 0, socketCount: 0,
        maxLink: 0, colors: { R: 0, G: 0, B: 0, W: 0, S: 0 } }
    if IsNormalRarityText(itemText)
        info.rarity := "Normal"
    else if RegExMatch(itemText, "im)^(?:稀有度|Rarity)\s*[:：]\s*(?:魔法|Magic)\s*$")
        info.rarity := "Magic"
    else if RegExMatch(itemText, "im)^(?:稀有度|Rarity)\s*[:：]\s*(?:稀有|Rare)\s*$")
        info.rarity := "Rare"
    else if RegExMatch(itemText, "im)^(?:稀有度|Rarity)\s*[:：]\s*(?:傳奇|Unique)\s*$")
        info.rarity := "Unique"

    if InStr(itemText, "物品種類: 地圖") || InStr(itemText, "Item Class: Maps")
        info.isMap := true
    if RegExMatch(itemText, "im)^(?:物品種類|Item Class)\s*[:：]\s*.*(?:換界石|引路石|界石|Waystones?)")
        info.isWaystone := true
    if InStr(itemText, "物品種類: 技能寶石") || InStr(itemText, "物品種類: 輔助寶石") || InStr(itemText, "Item Class: Skill Gems") ||
    InStr(itemText, "Item Class: Support Gems") || InStr(itemText, "Uncut")
        info.isGem := true
    if InStr(itemText, "物品種類: 可堆疊通貨") || InStr(itemText, "Item Class: Stackable Currency") || InStr(itemText,
        "物品種類: 符文") || InStr(itemText, "Item Class: Runes") || InStr(itemText, "物品種類: 靈魂核心") || InStr(itemText,
            "Item Class: Soul Cores") || InStr(itemText, "物品種類: 預兆") || InStr(itemText, "Item Class: Omens")
        info.isCurrency := true
    if InStr(itemText, "物品種類: 藥劑") || InStr(itemText, "物品種類: 護符") || InStr(itemText, "Item Class: Life Flasks") ||
    InStr(itemText, "Item Class: Mana Flasks") || InStr(itemText, "Item Class: Charms")
        info.isFlaskOrCharm := true

    ; 逐行 Trim 正規化檢查不可洗狀態與基本欄位
    normalized := StrReplace(itemText, "`r", "")
    loop parse, normalized, "`n" {
        chkLn := Trim(A_LoopField, " `t")
        if (chkLn = "已腐化" || chkLn = "已汙染" || chkLn = "已污染" || chkLn = "二次汙染" || chkLn = "二次污染" || chkLn = "Corrupted" ||
            chkLn = "Twice Corrupted" || chkLn = "已複製" || chkLn = "Mirrored")
            info.isCorrupted := true
        else if (chkLn = "未鑑定" || chkLn = "Unidentified")
            info.isUnidentified := true
        else if (RegExMatch(chkLn, "i)^(?:物品種類|Item Class)\s*[:：]\s*(.+)$", &icm))
            info.rawItemClass := Trim(icm[1])
        else if (RegExMatch(chkLn, "i)^(?:稀有度|Rarity)\s*[:：]\s*(.+)$", &rm))
            info.rawRarity := Trim(rm[1])
        else if (RegExMatch(chkLn, "i)^(?:Quality|品質)\s*[:：]\s*\+\d+"))
            info.hasQuality := true
        else if (RegExMatch(chkLn, "i)^(?:Item Level|物品等級)\s*[:：]\s*(\d+)", &im))
            info.itemLevel := im[1] + 0
        else if (RegExMatch(chkLn, "i)^(?:Waystone Tier|Map Tier|換界石階級|換界石等階|換界石級別|換界石等級|地圖階級|階級)\s*[:：]\s*(\d+)", &wm)) {
            info.isWaystone := true
            info.waystoneTier := wm[1] + 0
        }
        else if (RegExMatch(chkLn, "i)(?:換界石|Waystone)\s*[（(]\s*(?:階級|Tier|T)\s*[:：]?\s*(\d+)\s*[)）]", &wtm)) {
            info.isWaystone := true
            if (info.waystoneTier <= 0)
                info.waystoneTier := wtm[1] + 0
        }
        else if (RegExMatch(chkLn, "i)^(?:插槽|Sockets)\s*[:：]\s*(.+)$", &sm)) {
            sockStr := Trim(sm[1])
            loop parse, sockStr, A_Space {
                grp := Trim(A_LoopField)
                if (grp = "")
                    continue
                grpCount := 0
                loop parse, grp, "-" {
                    ch := Format("{:U}", Trim(A_LoopField))
                    if (ch = "R" || ch = "G" || ch = "B" || ch = "W" || ch = "A" || ch = "S") {
                        grpCount++
                        info.socketCount++
                        if (info.colors.HasOwnProp(ch))
                            info.colors.%ch% := info.colors.%ch% +1
                    }
                }
                if (grpCount > info.maxLink)
                    info.maxLink := grpCount
            }
        }
    }

    ; 擷取「物品等級 / Item Level」之後的純詞綴段落，排除名稱、基本資訊與 { ... } 進階詞綴標記行
    blocks := StrSplit(normalized, "--------")
    if (blocks.Length >= 1) {
        headLines := []
        loop parse, Trim(blocks[1], " `n`t"), "`n" {
            hl := Trim(A_LoopField, " `t")
            if (hl != "" && !InStr(hl, "物品種類:") && !InStr(hl, "Item Class:") && !InStr(hl, "稀有度:") && !InStr(hl,
                "Rarity:"))
                headLines.Push(hl)
        }
        if (headLines.Length >= 1) {
            info.itemTitle := headLines[1]
            info.baseName := headLines[headLines.Length]
        }
    }
    ilvlIdx := 0
    wsTierIdx := 0
    for idx, blk in blocks {
        if InStr(blk, "物品等級:") || InStr(blk, "Item Level:") {
            ilvlIdx := idx
            break
        }
        if (wsTierIdx = 0 && (InStr(blk, "換界石階級:") || InStr(blk, "Waystone Tier:")))
            wsTierIdx := idx
    }
    startIdx := (ilvlIdx > 0) ? (ilvlIdx + 1) : ((info.isWaystone && wsTierIdx > 0) ? (wsTierIdx + 1) : 2)
    modBuf := ""
    lastExplicitCount := 0
    advModCount := 0
    loop blocks.Length {
        if (A_Index < startIdx)
            continue
        blk := Trim(blocks[A_Index], " `n`t")
        if (blk = "" || blk = "已腐化" || blk = "Corrupted" || blk = "未鑑定" || blk = "Unidentified")
            continue
        if InStr(blk, "Note:") || InStr(blk, "備註:") || InStr(blk, "備註：") || InStr(blk, "分裂之物") || InStr(blk,
            "Synthesised")
            continue
        if InStr(blk, "換界石階級:") || InStr(blk, "Waystone Tier:") || InStr(blk, "可用的復活數:") || InStr(blk,
            "Revives Available:") || InStr(blk, "需求:") || InStr(blk, "Requirements:") || InStr(blk, "插槽:") || InStr(blk,
                "Sockets:")
            continue
        if InStr(blk, "將這顆換界石") || InStr(blk, "Place this Waystone") || InStr(blk, "Waystones can only be used") ||
        InStr(blk, "換界石只能使用") || InStr(blk, "可用於地圖裝置") || InStr(blk, "只能被使用一次")
            continue
        isImplicitBlk := (InStr(blk, "(implicit)") || InStr(blk, "(enchant)") || InStr(blk, "(rune)") || InStr(blk,
            "{ 固定詞綴") || InStr(blk, "{ Implicit") || InStr(blk, "{ Enchant") || InStr(blk, "{ Rune"))
        explicitLinesInBlk := 0
        loop parse, blk, "`n" {
            lineTxt := Trim(A_LoopField)
            if (lineTxt = "")
                continue
            if (SubStr(lineTxt, 1, 1) = "{") {
                if (!isImplicitBlk && RegExMatch(lineTxt, "i)^\{(Prefix|Suffix|前綴|後綴|Unique|傳奇詞綴)"))
                    advModCount++
                continue
            }
            modBuf .= (modBuf != "" ? "`n" : "") . lineTxt
            if (!isImplicitBlk)
                explicitLinesInBlk++
        }
        if (!isImplicitBlk && explicitLinesInBlk > 0)
            lastExplicitCount := explicitLinesInBlk
    }
    info.modText := modBuf
    info.modLineCount := lastExplicitCount
    info.modCount := (advModCount > 0) ? advModCount : lastExplicitCount
    return info
}

EvalNumericCondition(val, op, threshold) {
    v := val + 0.0
    t := threshold + 0.0
    if (op = ">")
        return (v > t)
    if (op = ">=")
        return (v >= t)
    if (op = "<")
        return (v < t)
    if (op = "<=")
        return (v <= t)
    if (op = "=" || op = "==")
        return (v = t)
    return false
}

CraftLineMatchesBase(text, pat) {
    if (pat = "")
        return false
    if (SubStr(pat, 1, 3) = "re:") {
        rePat := SubStr(pat, 4)
        try {
            return (RegExMatch(text, "im)" . rePat) > 0)
        } catch {
            return false
        }
    }
    if InStr(text, pat)
        return true
    if (InStr(pat, ".*") || InStr(pat, "|") || InStr(pat, "\d")) {
        try {
            return (RegExMatch(text, "im)" . pat) > 0)
        } catch {
            return false
        }
    }
    return false
}

CraftKeywordMatch(text, pattern) {
    pat := Trim(pattern)
    if (pat = "")
        return false

    ; 檢查行尾是否帶有括號數字比較條件，如：攻擊速度提高 (>10) 或 最大生命 (>=90)
    if RegExMatch(pat, "\s*(?:\(|（)\s*(>=|<=|==|>|<|=)\s*(-?\d+(?:\.\d+)?)\s*(?:\)|）)\s*$", &m) {
        condPos := RegExMatch(pat, "\s*(?:\(|（)\s*(>=|<=|==|>|<|=)\s*(-?\d+(?:\.\d+)?)\s*(?:\)|）)\s*$")
        basePat := Trim(SubStr(pat, 1, condPos - 1))
        op := m[1]
        threshold := m[2]
        if (basePat = "")
            return false

        loop parse, text, "`n", "`r" {
            line := Trim(A_LoopField)
            if (line = "" || !CraftLineMatchesBase(line, basePat))
                continue

            lineClean := InStr(line, basePat) ? StrReplace(line, basePat, " ") : line
            if !RegExMatch(lineClean, "-?\d+(?:\.\d+)?")
                lineClean := line

            pos := 1
            while (pos := RegExMatch(lineClean, "(-?\d+(?:\.\d+)?)", &nm, pos)) {
                if EvalNumericCondition(nm[1], op, threshold)
                    return true
                pos += nm.Len
            }
        }
        return false
    }

    return CraftLineMatchesBase(text, pat)
}

MatchCraftRules(modText, whitelistStr, blacklistStr, matchLogic, &matchedRule?) {
    matchedRule := ""
    ; 1. 黑名單優先過濾（命中任一不要的詞立即重洗）
    loop parse, blacklistStr, "`n", "`r" {
        kw := Trim(A_LoopField)
        if (kw != "" && CraftKeywordMatch(modText, kw)) {
            matchedRule := kw
            return "BLACKLIST"
        }
    }

    ; 2. 白名單檢查（若白名單留空，代表僅需無黑名單即可停手）
    wlItems := []
    loop parse, whitelistStr, "`n", "`r" {
        kw := Trim(A_LoopField)
        if (kw != "")
            wlItems.Push(kw)
    }
    if (wlItems.Length = 0) {
        matchedRule := "無黑名單即通過"
        return "MATCH"
    }

    if (matchLogic = "AND") {
        for _, kw in wlItems {
            if !CraftKeywordMatch(modText, kw)
                return "NOMATCH"
        }
        matchedRule := "全部 " . wlItems.Length . " 條白名單"
        return "MATCH"
    }
    else {
        for _, kw in wlItems {
            if CraftKeywordMatch(modText, kw) {
                matchedRule := kw
                return "MATCH"
            }
        }
        return "NOMATCH"
    }
}

IsAutoCraftStopped() {
    global autoCraftStopRequested
    return (autoCraftStopRequested || GetKeyState("Esc", "P") || GetKeyState("Esc") || !IsPoE1Active())
}

IsChromaticTargetMet(colors, reqR, reqG, reqB) {
    ; 白色插槽不再作為填充，僅依現有紅、綠、藍插槽各自達標計算
    return (colors.R >= reqR && colors.G >= reqG && colors.B >= reqB)
}

CraftSingleTarget(tgtX, tgtY, mapOnly := false) {
    global autoCraftStopRequested, craftStats, lastMatchedCraftRule
    global 洗詞模式, 洗詞匹配邏輯, 洗詞使用瓦爾, 洗詞最大次數, 洗詞延遲, 洗詞白名單, 洗詞黑名單
    global 洗詞目標洞數, 洗詞目標連線, 洗詞目標紅洞, 洗詞目標綠洞, 洗詞目標藍洞
    global 洗詞改造_X, 洗詞改造_Y, 洗詞增幅_X, 洗詞增幅_Y, 洗詞蛻變_X, 洗詞蛻變_Y
    global 洗詞重鑄_X, 洗詞重鑄_Y, 洗詞混沌_X, 洗詞混沌_Y, 洗詞點金_X, 洗詞點金_Y, 洗詞瓦爾_X, 洗詞瓦爾_Y
    global 洗詞工匠_X, 洗詞工匠_Y, 洗詞連結_X, 洗詞連結_Y, 洗詞幻色_X, 洗詞幻色_Y

    maxTries := (洗詞最大次數 > 0) ? 洗詞最大次數 : 200
    delayMs := (洗詞延遲 >= 40) ? 洗詞延遲 : 120
    useVaal := (洗詞使用瓦爾 = 1 || 洗詞使用瓦爾 = "1" || 洗詞使用瓦爾 = "true")
    tries := 0
    unchangedCount := 0
    prevText := ""
    lastAction := ""
    augAttemptedOnCurrent := false

    loop {
        if (IsAutoCraftStopped()) {
            ShowTip("🛑 已手動或切換視窗停止自動洗詞。" . FormatCraftStats(craftStats), 8000)
            return "STOP"
        }

        itemText := CopyPoEItemAt(tgtX, tgtY)
        if (IsAutoCraftStopped()) {
            ShowTip("🛑 已手動或切換視窗停止自動洗詞。" . FormatCraftStats(craftStats), 8000)
            return "STOP"
        }
        if (itemText = "") {
            if (mapOnly && tries = 0)
                return "SKIP"
            unchangedCount++
            if (unchangedCount >= 2) {
                ShowTip(BuildItemReadFailHint("目標格") . FormatCraftStats(craftStats), 8000)
                return "STOP"
            }
            Sleep(80)
            continue
        }

        info := ParsePoEItemInfo(itemText)
        if (info.rarity = "" || info.rarity = "Unique" || info.isCorrupted || info.isUnidentified) {
            isSocketMode := (洗詞模式 = "工匠石模式" || 洗詞模式 = "連結石模式" || 洗詞模式 = "幻色石模式")
            if (mapOnly)
                return "SKIP"
            if (!(isSocketMode && info.rarity = "Unique" && !info.isCorrupted && !info.isUnidentified)) {
                ShowTip("⚠️ 目標為傳奇/未鑑定/已汙染/已腐化/無法洗詞物品，已安全停止。" . FormatCraftStats(craftStats), 8000)
                return "STOP"
            }
        }
        if (mapOnly && !info.isMap)
            return "SKIP"

        if (tries > 0 && itemText = prevText) {
            ; 若上一動作為增幅石且文字未變，表示該裝備為複合詞綴其實已滿 2 詞，改標記為已增幅不誤判為斷水
            if (lastAction = "AUG" && !augAttemptedOnCurrent) {
                augAttemptedOnCurrent := true
            }
            else if (lastAction != "AUG") {
                unchangedCount++
                if (unchangedCount >= 2) {
                    ShowTip("⚠️ 物品連續未變化（通貨可能已用盡或已達上限），已安全停止。" . FormatCraftStats(craftStats), 8000)
                    return "STOP"
                }
            }
        }
        else {
            unchangedCount := 0
        }
        prevText := itemText

        if (tries >= maxTries) {
            ShowTip("⚠️ 已達最大洗詞次數上限 (" . maxTries . ")，已安全停止。" . FormatCraftStats(craftStats), 8000)
            return "STOP"
        }

        if (洗詞模式 = "工匠石模式") {
            tgtS := (洗詞目標洞數 >= 1 && 洗詞目標洞數 <= 6) ? 洗詞目標洞數 : 6
            if (info.socketCount <= 0) {
                ShowTip("⚠️ 目標物品沒有插槽，無法使用工匠石。" . FormatCraftStats(craftStats), 8000)
                return "STOP"
            }
            if (info.socketCount >= tgtS) {
                if (useVaal)
                    UseCurrencyOnTarget(洗詞瓦爾_X, 洗詞瓦爾_Y, tgtX, tgtY, delayMs, "瓦爾")
                return "SUCCESS"
            }
            UseCurrencyOnTarget(洗詞工匠_X, 洗詞工匠_Y, tgtX, tgtY, delayMs, "工匠")
            tries++
            continue
        }
        else if (洗詞模式 = "連結石模式") {
            tgtL := (洗詞目標連線 >= 2 && 洗詞目標連線 <= 6) ? 洗詞目標連線 : 6
            if (info.socketCount < tgtL) {
                ShowTip("⚠️ 目標物品目前僅 " . info.socketCount . " 洞，無法洗出 " . tgtL . " 連！" . FormatCraftStats(craftStats),
                8000)
                return "STOP"
            }
            if (info.maxLink >= tgtL) {
                if (useVaal)
                    UseCurrencyOnTarget(洗詞瓦爾_X, 洗詞瓦爾_Y, tgtX, tgtY, delayMs, "瓦爾")
                return "SUCCESS"
            }
            UseCurrencyOnTarget(洗詞連結_X, 洗詞連結_Y, tgtX, tgtY, delayMs, "連結")
            tries++
            continue
        }
        else if (洗詞模式 = "幻色石模式") {
            reqR := (洗詞目標紅洞 >= 0) ? 洗詞目標紅洞 : 0
            reqG := (洗詞目標綠洞 >= 0) ? 洗詞目標綠洞 : 0
            reqB := (洗詞目標藍洞 >= 0) ? 洗詞目標藍洞 : 0
            if ((reqR + reqG + reqB) > info.socketCount) {
                ShowTip("⚠️ 目標色洞總數超過物品目前插槽數 (" . info.socketCount . ")！" . FormatCraftStats(craftStats), 8000)
                return "STOP"
            }
            if (IsChromaticTargetMet(info.colors, reqR, reqG, reqB)) {
                if (useVaal)
                    UseCurrencyOnTarget(洗詞瓦爾_X, 洗詞瓦爾_Y, tgtX, tgtY, delayMs, "瓦爾")
                return "SUCCESS"
            }
            UseCurrencyOnTarget(洗詞幻色_X, 洗詞幻色_Y, tgtX, tgtY, delayMs, "幻色")
            tries++
            continue
        }
        else if (洗詞模式 = "改造石模式" || 洗詞模式 = "改造+增幅模式") {
            if (info.rarity = "Rare") {
                UseCurrencyOnTarget(洗詞重鑄_X, 洗詞重鑄_Y, tgtX, tgtY, delayMs, "重鑄")
                lastAction := "SCOUR"
                augAttemptedOnCurrent := false
                tries++
                continue
            }
            if (info.rarity = "Normal") {
                UseCurrencyOnTarget(洗詞蛻變_X, 洗詞蛻變_Y, tgtX, tgtY, delayMs, "蛻變")
                lastAction := "TRANS"
                augAttemptedOnCurrent := false
                tries++
                continue
            }
            ruleRes := MatchCraftRules(info.modText, 洗詞白名單, 洗詞黑名單, 洗詞匹配邏輯, &matchedRule)
            if (ruleRes = "BLACKLIST") {
                UseCurrencyOnTarget(洗詞改造_X, 洗詞改造_Y, tgtX, tgtY, delayMs, "改造")
                lastAction := "ALT"
                augAttemptedOnCurrent := false
                tries++
                continue
            }

            if (洗詞模式 = "改造石模式") {
                if (ruleRes = "MATCH") {
                    if (info.modCount < 2 && !augAttemptedOnCurrent) {
                        UseCurrencyOnTarget(洗詞增幅_X, 洗詞增幅_Y, tgtX, tgtY, delayMs, "增幅")
                        lastAction := "AUG"
                        augAttemptedOnCurrent := true
                        tries++
                        continue
                    }
                    lastMatchedCraftRule := matchedRule
                    if (useVaal)
                        UseCurrencyOnTarget(洗詞瓦爾_X, 洗詞瓦爾_Y, tgtX, tgtY, delayMs, "瓦爾")
                    return "SUCCESS"
                }
                UseCurrencyOnTarget(洗詞改造_X, 洗詞改造_Y, tgtX, tgtY, delayMs, "改造")
                lastAction := "ALT"
                augAttemptedOnCurrent := false
                tries++
                continue
            }
            else {
                ; 改造+增幅模式：① 已於上方排除黑名單 → ② 無黑名單且單詞先補增幅 → ③ 下一輪重新判斷黑白名單
                if (info.modCount < 2 && !augAttemptedOnCurrent) {
                    UseCurrencyOnTarget(洗詞增幅_X, 洗詞增幅_Y, tgtX, tgtY, delayMs, "增幅")
                    lastAction := "AUG"
                    augAttemptedOnCurrent := true
                    tries++
                    continue
                }
                if (ruleRes = "MATCH") {
                    lastMatchedCraftRule := matchedRule
                    if (useVaal)
                        UseCurrencyOnTarget(洗詞瓦爾_X, 洗詞瓦爾_Y, tgtX, tgtY, delayMs, "瓦爾")
                    return "SUCCESS"
                }
                UseCurrencyOnTarget(洗詞改造_X, 洗詞改造_Y, tgtX, tgtY, delayMs, "改造")
                lastAction := "ALT"
                augAttemptedOnCurrent := false
                tries++
                continue
            }
        }
        else if (洗詞模式 = "點金+重鑄模式") {
            if (info.rarity = "Normal") {
                UseCurrencyOnTarget(洗詞點金_X, 洗詞點金_Y, tgtX, tgtY, delayMs, "點金")
                tries++
                continue
            }
            if (info.rarity = "Magic") {
                UseCurrencyOnTarget(洗詞重鑄_X, 洗詞重鑄_Y, tgtX, tgtY, delayMs, "重鑄")
                tries++
                continue
            }
            ruleRes := MatchCraftRules(info.modText, 洗詞白名單, 洗詞黑名單, 洗詞匹配邏輯, &matchedRule)
            if (ruleRes = "MATCH") {
                lastMatchedCraftRule := matchedRule
                if (useVaal)
                    UseCurrencyOnTarget(洗詞瓦爾_X, 洗詞瓦爾_Y, tgtX, tgtY, delayMs, "瓦爾")
                return "SUCCESS"
            }
            UseCurrencyOnTarget(洗詞重鑄_X, 洗詞重鑄_Y, tgtX, tgtY, delayMs, "重鑄")
            tries++
            continue
        }
        else if (洗詞模式 = "混沌石模式") {
            if (info.rarity = "Normal") {
                if (洗詞點金_X > 0 && 洗詞點金_Y > 0) {
                    UseCurrencyOnTarget(洗詞點金_X, 洗詞點金_Y, tgtX, tgtY, delayMs, "點金")
                    tries++
                    continue
                }
                ShowTip("⚠️ 混沌石模式遇白裝需設定【點金石】座標或手動先點金。" . FormatCraftStats(craftStats))
                return "STOP"
            }
            if (info.rarity = "Magic") {
                if (洗詞重鑄_X > 0 && 洗詞點金_X > 0) {
                    UseCurrencyOnTarget(洗詞重鑄_X, 洗詞重鑄_Y, tgtX, tgtY, delayMs, "重鑄")
                    tries++
                    continue
                }
                ShowTip("⚠️ 混沌石模式遇藍裝需設定【重鑄石】與【點金石】座標。" . FormatCraftStats(craftStats))
                return "STOP"
            }
            ruleRes := MatchCraftRules(info.modText, 洗詞白名單, 洗詞黑名單, 洗詞匹配邏輯, &matchedRule)
            if (ruleRes = "MATCH") {
                lastMatchedCraftRule := matchedRule
                if (useVaal)
                    UseCurrencyOnTarget(洗詞瓦爾_X, 洗詞瓦爾_Y, tgtX, tgtY, delayMs, "瓦爾")
                return "SUCCESS"
            }
            UseCurrencyOnTarget(洗詞混沌_X, 洗詞混沌_Y, tgtX, tgtY, delayMs, "混沌")
            tries++
            continue
        }
    }
}

;[一鍵裝備數值快檢 / DPS 與詞綴摘要]-----------------------------------------------------------------------------------

HK_Inspect_Label(*) {
    global
    if (!WinActive("ahk_group PoEGames"))
        return
    ClipSaved := ClipboardAll()
    A_Clipboard := ""
    Send("^!c")
    clipOk := ClipWait(0.25)
    if (!clipOk || A_Clipboard = "") {
        A_Clipboard := ""
        Send("^c")
        ClipWait(0.2)
    }
    inspectedText := A_Clipboard
    A_Clipboard := ClipSaved
    ClipSaved := ""
    if (inspectedText = "") {
        ShowTip("⚠️ 請將滑鼠懸停於裝備、武器或地圖/換界石上再按快檢熱鍵", 2500)
        return
    }
    summary := AnalyzeItemQuickSummary(inspectedText)
    MouseGetPos(&inspX, &inspY)
    ShowInspectCard(summary, inspX, inspY)
    return
}

ShowInspectCard(summary, cursorX, cursorY) {
    global InspectCardGui, InspectCardTextCtrl
    dpiScale := A_ScreenDPI / 96.0
    if (dpiScale < 1)
        dpiScale := 1.0
    cleanTxt := StrReplace(summary, "`r`n", "`n")
    cleanTxt := StrReplace(cleanTxt, "`r", "`n")
    if (!IsObject(InspectCardGui)) {
        InspectCardGui := Gui("+AlwaysOnTop -Caption +ToolWindow -DPIScale +E0x20 +E0x08000000")
        InspectCardGui.MarginX := 0
        InspectCardGui.MarginY := 0
        InspectCardGui.SetFont("s9.5 cE2E8F0", "Microsoft JhengHei")
        InspectCardTextCtrl := InspectCardGui.Add("Text", "x0 y0 w240 h40 +0x80", cleanTxt)
        InspectCardGui.BackColor := "161B26"
        InspectCardGui.Show("x0 y0 w240 h40 Hide NoActivate")
    }
    maxTextW := Round(540 * dpiScale)
    MeasureMultilineTextSize(InspectCardTextCtrl.Hwnd, cleanTxt, &tw, &th, maxTextW)
    padX := Round(14 * dpiScale)
    padY := Round(10 * dpiScale)
    boxW := Max(Round(140 * dpiScale), tw + padX * 2 + 4)
    boxH := Max(Round(40 * dpiScale), th + padY * 2 + 2)
    offset := Round(18 * dpiScale)
    margin := Round(10 * dpiScale)
    posX := cursorX + offset
    posY := cursorY + offset
    if (posX + boxW > A_ScreenWidth - margin)
        posX := Max(margin, cursorX - boxW - offset)
    if (posY + boxH > A_ScreenHeight - margin)
        posY := Max(margin, A_ScreenHeight - boxH - margin)
    InspectCardTextCtrl.Move(padX, padY, boxW - padX * 2, boxH - padY * 2)
    InspectCardTextCtrl.Text := cleanTxt
    InspectCardGui.Show("x" . posX . " y" . posY . " w" . boxW . " h" . boxH . " NoActivate")
    r := Round(10 * dpiScale)
    WinSetRegion("0-0 W" . boxW . " H" . boxH . " R" . r . "-" . r, "ahk_id " . InspectCardGui.Hwnd)
    WinSetTransparent(240, "ahk_id " . InspectCardGui.Hwnd)
    SetTimer(RemoveInspectCard, -6000)
}

RemoveInspectCard(*) {
    global InspectCardGui
    SetTimer(RemoveInspectCard, 0)
    try {
        if (IsObject(InspectCardGui))
            InspectCardGui.Hide()
    }
}

GetDefaultRegexPresets() {
    global activeGameProfile
    if (activeGameProfile = "PoE2") {
        return [{ name: "安全換界石", pattern: "`"!refl|no regen|less rec`"" }, { name: "高掉落/稀有度", pattern: "`"rarity|quantity`"" }, { name: "已汙染",
            pattern: "`"corrupted`"" }, { name: "高品質/插槽", pattern: "`"quality|socket`"" }, { name: "", pattern: "" }, { name: "",
                pattern: "" }
        ]
    }
    return [{ name: "安全地圖", pattern: "`"!refl|no regen|cannot leech`"" }, { name: "8詞/高數量", pattern: "`"quantity.*(1[0-9]{2}|[89][0-9])%`"" }, { name: "通貨/碎片",
        pattern: "`"currency|fragment`"" }, { name: "未鑑定", pattern: "`"unidentified`"" }, { name: "", pattern: "" }, { name: "",
            pattern: "" }
    ]
}

讀取Regex快捷設定(*) {
    global regexPresets
    sec := GetProfileIniSection("Regex快捷")
    defs := GetDefaultRegexPresets()
    regexPresets := []
    hasAny := IniRead("sidtooldata.ini", sec, "已初始化", "0")
    bxStr := Trim(IniRead("sidtooldata.ini", sec, "BarX", "-1"))
    byStr := Trim(IniRead("sidtooldata.ini", sec, "BarY", "-1"))
    global regexBarX := IsInteger(bxStr) ? Integer(bxStr) : -1
    global regexBarY := IsInteger(byStr) ? Integer(byStr) : -1
    loop 6 {
        defN := defs[A_Index].name
        defP := defs[A_Index].pattern
        if (hasAny != "1") {
            regexPresets.Push({ name: defN, pattern: defP })
        }
        else {
            n := IniRead("sidtooldata.ini", sec, "名稱" . A_Index, "")
            p := IniRead("sidtooldata.ini", sec, "詞綴" . A_Index, "")
            if (n = "ERROR")
                n := ""
            if (p = "ERROR")
                p := ""
            regexPresets.Push({ name: n, pattern: p })
        }
    }
}

AhkSaveRegexPresets(mainWv, n1, p1, n2, p2, n3, p3, n4, p4, n5, p5, n6, p6, silent := 0) {
    global regexPresets
    regexPresets := [{ name: Trim(n1), pattern: Trim(p1) }, { name: Trim(n2), pattern: Trim(p2) }, { name: Trim(n3),
        pattern: Trim(p3) }, { name: Trim(n4), pattern: Trim(p4) }, { name: Trim(n5), pattern: Trim(p5) }, { name: Trim(
            n6), pattern: Trim(p6) }
    ]
    sec := GetProfileIniSection("Regex快捷")
    IniWrite("1", "sidtooldata.ini", sec, "已初始化")
    loop 6 {
        IniWrite(regexPresets[A_Index].name, "sidtooldata.ini", sec, "名稱" . A_Index)
        IniWrite(regexPresets[A_Index].pattern, "sidtooldata.ini", sec, "詞綴" . A_Index)
    }
    if (!silent)
        ShowTip("🗺️ Regex 快捷搜尋設定已儲存！", 2500)
}

HK_RegexBar_Label(*) {
    global regexBarVisible
    if (!WinActive("ahk_group PoEGames"))
        return
    if (regexBarVisible)
        HideRegexBarOverlay()
    else
        ShowRegexBarOverlay()
}

ShowRegexBarOverlay(previewMode := false) {
    global RegexBarGui, regexBarVisible, regexPresets, regexBarX, regexBarY
    if (!IsObject(regexPresets) || regexPresets.Length = 0)
        讀取Regex快捷設定()
    activeItems := []
    loop 6 {
        item := regexPresets[A_Index]
        if (Trim(item.pattern) != "")
            activeItems.Push({ idx: A_Index, name: (Trim(item.name) != "" ? Trim(item.name) : ("Regex #" . A_Index)),
                pattern: item.pattern })
    }
    if (activeItems.Length = 0) {
        if (previewMode)
            activeItems.Push({ idx: 0, name: "Regex 快捷膠囊條", pattern: "" })
        else {
            ShowTip("⚠️ 尚未設定任何 Regex 快捷詞綴，請至「🎒 清包設置」下方填寫！", 3500)
            return
        }
    }
    try {
        if (IsObject(RegexBarGui))
            RegexBarGui.Destroy()
    }
    dpiScale := A_ScreenDPI / 96.0
    if (dpiScale < 1)
        dpiScale := 1.0
    RegexBarGui := Gui("+AlwaysOnTop -Caption +ToolWindow -DPIScale +E0x08000000")
    RegexBarGui.BackColor := "0F172A"
    RegexBarGui.MarginX := Round(10 * dpiScale)
    RegexBarGui.MarginY := Round(8 * dpiScale)
    RegexBarGui.SetFont("s9.5 Bold c38BDF8", "Microsoft JhengHei")
    curX := Round(12 * dpiScale)
    btnY := Round(8 * dpiScale)
    btnH := Round(28 * dpiScale)
    gap := Round(8 * dpiScale)
    for _, it in activeItems {
        txt := "🔍 " . it.name
        btnW := Max(Round(92 * dpiScale), Round((StrLen(txt) * 14 + 22) * dpiScale))
        btn := RegexBarGui.Add("Text", "x" . curX . " y" . btnY . " w" . btnW . " h" . btnH .
            " Center +0x200 Background1E293B cE2E8F0", txt)
        if (!previewMode && it.idx > 0)
            btn.OnEvent("Click", OnRegexPresetClick.Bind(it.idx))
        curX += btnW + gap
    }
    closeW := Round(36 * dpiScale)
    closeBtn := RegexBarGui.Add("Text", "x" . curX . " y" . btnY . " w" . closeW . " h" . btnH .
        " Center +0x200 Background2A1215 cFCA5A5", "✕")
    if (!previewMode)
        closeBtn.OnEvent("Click", (*) => HideRegexBarOverlay())
    totalW := curX + closeW + Round(12 * dpiScale)
    totalH := btnH + btnY * 2
    posX := (regexBarX >= 0) ? regexBarX : Max(8, (A_ScreenWidth - totalW) // 2)
    posY := (regexBarY >= 0) ? regexBarY : Round(54 * dpiScale)
    ClampOverlayPos(&posX, &posY, totalW, totalH)
    RegexBarGui.Show("x" . posX . " y" . posY . " w" . totalW . " h" . totalH . " NoActivate")
    r := Round(12 * dpiScale)
    WinSetRegion("0-0 W" . totalW . " H" . totalH . " R" . r . "-" . r, "ahk_id " . RegexBarGui.Hwnd)
    WinSetTransparent(240, "ahk_id " . RegexBarGui.Hwnd)
    regexBarVisible := true
    if (!previewMode)
        ArmOverlayCancelEsc()
}

HideRegexBarOverlay() {
    global RegexBarGui, regexBarVisible, skillHudDragMode
    regexBarVisible := false
    if (!skillHudDragMode)
        DisarmOverlayCancelEsc()
    try {
        if (IsObject(RegexBarGui))
            RegexBarGui.Hide()
    }
}

OnRegexPresetClick(slotIdx, *) {
    global regexPresets
    HideRegexBarOverlay()
    if (!IsObject(regexPresets) || slotIdx < 1 || slotIdx > regexPresets.Length)
        return
    pat := regexPresets[slotIdx].pattern
    if (Trim(pat) = "")
        return
    if (WinExist("ahk_group PoEGames")) {
        WinActivate("ahk_group PoEGames")
        WinWaitActive("ahk_group PoEGames", , 0.5)
    }
    Sleep(60)
    ClipSaved := ClipboardAll()
    A_Clipboard := pat
    ClipWait(0.3)
    Send("^f")
    Sleep(70)
    Send("^v")
    Sleep(40)
    Send("{Enter}")
    Sleep(120)
    A_Clipboard := ClipSaved
    ClipSaved := ""
    ShowTip("🔍 已貼上搜尋：" . (regexPresets[slotIdx].name != "" ? regexPresets[slotIdx].name : pat), 2000)
}

讀取技能HUD設定(*) {
    global skillHudSlots, skillHudSize, skillHudEnabled, skillHudEndTick, skillHudPngCache
    sec := GetProfileIniSection("技能HUD")
    enMaster := Trim(IniRead("sidtooldata.ini", sec, "總開關", "1"))
    skillHudEnabled := (enMaster = "0" || enMaster = "false") ? 0 : 1
    szStr := Trim(IniRead("sidtooldata.ini", sec, "方格大小", "54"))
    skillHudSize := (IsInteger(szStr) && Integer(szStr) >= 24 && Integer(szStr) <= 512) ? Integer(szStr) : 54
    skillHudSlots := []
    anyEnabled := false
    loop 3 {
        idx := A_Index
        en := IniRead("sidtooldata.ini", sec, "啟用" . idx, "0")
        enVal := (en = 1 || en = "1" || en = "true") ? 1 : 0
        if (enVal = 1)
            anyEnabled := true
        k := IniRead("sidtooldata.ini", sec, "按鍵" . idx, "Off")
        m := IniRead("sidtooldata.ini", sec, "模式" . idx, "timer")
        if (m != "timer" && m != "anchor" && m != "both")
            m := "timer"
        at := IniRead("sidtooldata.ini", sec, "顯示條件" . idx, "cooldown")
        if (at != "ready" && at != "cooldown")
            at := "cooldown"
        s := IniRead("sidtooldata.ini", sec, "秒數" . idx, "8")
        st := IniRead("sidtooldata.ini", sec, "樣式" . idx, "tile")
        if (st != "tile" && st != "png")
            st := "tile"
        png := IniRead("sidtooldata.ini", sec, "圖片" . idx, "")
        if (png = "ERROR")
            png := ""
        psStr := Trim(IniRead("sidtooldata.ini", sec, "縮放" . idx, "100"))
        psVal := (IsInteger(psStr) && Integer(psStr) >= 20 && Integer(psStr) <= 400) ? Integer(psStr) : 100
        tintStr := Trim(IniRead("sidtooldata.ini", sec, "顏色" . idx, ""))
        if (tintStr = "ERROR" || !RegExMatch(tintStr, "^#?[0-9A-Fa-f]{6}$"))
            tintStr := ""
        else if (SubStr(tintStr, 1, 1) != "#")
            tintStr := "#" . tintStr
        ax := IniRead("sidtooldata.ini", sec, "X" . idx, "0")
        ay := IniRead("sidtooldata.ini", sec, "Y" . idx, "0")
        ac := IniRead("sidtooldata.ini", sec, "C" . idx, "")
        if (ac = "ERROR")
            ac := ""
        sfxPath := Trim(IniRead("sidtooldata.ini", sec, "音效" . idx, ""))
        if (sfxPath = "ERROR")
            sfxPath := ""
        volStr := Trim(IniRead("sidtooldata.ini", sec, "音量" . idx, "70"))
        volVal := (IsInteger(volStr) && Integer(volStr) >= 0 && Integer(volStr) <= 100) ? Integer(volStr) : 70
        hx := IniRead("sidtooldata.ini", sec, "HudX" . idx, String(24 + (idx - 1) * 66))
        hy := IniRead("sidtooldata.ini", sec, "HudY" . idx, "120")
        skillHudSlots.Push({
            enabled: enVal,
            key: (k = "ERROR" || k = "") ? "Off" : k,
            mode: m,
            anchorTrigger: at,
            sec: (s = "ERROR" || s = "") ? "8" : s,
            style: st,
            png: png,
            pngScale: psVal,
            tint: tintStr,
            sfx: sfxPath,
            vol: volVal,
            x: IsInteger(ax) ? Integer(ax) : 0,
            y: IsInteger(ay) ? Integer(ay) : 0,
            c: ac,
            hudX: IsInteger(hx) ? Integer(hx) : (24 + (idx - 1) * 66),
            hudY: IsInteger(hy) ? Integer(hy) : 120
        })
    }
    ClearSkillHudPngCache()
    if (skillHudEnabled && anyEnabled)
        SetTimer(UpdateSkillHudTimer, 80)
    else {
        SetTimer(UpdateSkillHudTimer, 0)
        HideSkillHudOverlays()
    }
}

AhkToggleSkillHudMaster(mainWv, enabled) {
    global skillHudEnabled, skillHudSlots, skillHudDragMode
    skillHudEnabled := (enabled = 1 || enabled = "1" || enabled = "true") ? 1 : 0
    sec := GetProfileIniSection("技能HUD")
    IniWrite(skillHudEnabled, "sidtooldata.ini", sec, "總開關")
    anyEnabled := false
    if (IsObject(skillHudSlots)) {
        for _, sl in skillHudSlots {
            if (sl.enabled) {
                anyEnabled := true
                break
            }
        }
    }
    if ((skillHudEnabled && anyEnabled) || skillHudDragMode) {
        SetTimer(UpdateSkillHudTimer, 80)
    } else {
        SetTimer(UpdateSkillHudTimer, 0)
        HideSkillHudOverlays()
    }
}

AhkSaveSkillHudConfig(mainWv, hudSize, e1, k1, m1, s1, st1, p1, hx1, hy1, e2, k2, m2, s2, st2, p2, hx2, hy2, e3, k3, m3,
    s3, st3, p3, hx3, hy3, silent := 0, ps1 := 100, ps2 := 100, ps3 := 100, t1 := "", t2 := "", t3 := "", at1 := "cooldown", at2 := "cooldown", at3 := "cooldown", sfx1 := "", sfx2 := "", sfx3 := "", vol1 := 70, vol2 := 70, vol3 := 70) {
    global
    sec := GetProfileIniSection("技能HUD")
    sz := IsInteger(Trim(hudSize)) ? Integer(Trim(hudSize)) : 54
    sz := Max(24, Min(512, sz))
    IniWrite(sz, "sidtooldata.ini", sec, "方格大小")
    arr := [{ e: e1, k: k1, m: m1, at: at1, s: s1, st: st1, p: p1, ps: ps1, t: t1, sfx: sfx1, vol: vol1, hx: hx1, hy: hy1 }, { e: e2, k: k2, m: m2, at: at2, s: s2, st: st2, p: p2, ps: ps2, t: t2, sfx: sfx2, vol: vol2,
        hx: hx2, hy: hy2 }, { e: e3, k: k3, m: m3, at: at3, s: s3, st: st3, p: p3, ps: ps3, t: t3, sfx: sfx3, vol: vol3, hx: hx3, hy: hy3 }
    ]
    loop 3 {
        idx := A_Index
        it := arr[idx]
        enV := (it.e = 1 || it.e = "1" || it.e = "true") ? 1 : 0
        IniWrite(enV, "sidtooldata.ini", sec, "啟用" . idx)
        IniWrite(Trim(it.k) != "" ? Trim(it.k) : "Off", "sidtooldata.ini", sec, "按鍵" . idx)
        IniWrite(it.m, "sidtooldata.ini", sec, "模式" . idx)
        atV := (it.at = "ready") ? "ready" : "cooldown"
        IniWrite(atV, "sidtooldata.ini", sec, "顯示條件" . idx)
        IniWrite(Trim(it.s) != "" ? Trim(it.s) : "8", "sidtooldata.ini", sec, "秒數" . idx)
        IniWrite(it.st, "sidtooldata.ini", sec, "樣式" . idx)
        IniWrite(Trim(it.p), "sidtooldata.ini", sec, "圖片" . idx)
        psV := IsInteger(Trim(it.ps)) ? Max(20, Min(400, Integer(Trim(it.ps)))) : 100
        IniWrite(psV, "sidtooldata.ini", sec, "縮放" . idx)
        tV := Trim(it.t)
        if (!RegExMatch(tV, "^#?[0-9A-Fa-f]{6}$"))
            tV := ""
        else if (SubStr(tV, 1, 1) != "#")
            tV := "#" . tV
        IniWrite(tV, "sidtooldata.ini", sec, "顏色" . idx)
        IniWrite(Trim(it.sfx), "sidtooldata.ini", sec, "音效" . idx)
        volV := IsInteger(Trim(it.vol)) ? Max(0, Min(100, Integer(Trim(it.vol)))) : 70
        IniWrite(volV, "sidtooldata.ini", sec, "音量" . idx)
        IniWrite(IsInteger(Trim(it.hx)) ? Integer(Trim(it.hx)) : (24 + (idx - 1) * 66), "sidtooldata.ini", sec, "HudX" .
        idx)
        IniWrite(IsInteger(Trim(it.hy)) ? Integer(Trim(it.hy)) : 120, "sidtooldata.ini", sec, "HudY" . idx)
    }
    loop 3 {
        try {
            if (IsObject(skillHudGuis[A_Index]))
                skillHudGuis[A_Index].Destroy()
        }
        skillHudGuis[A_Index] := ""
        skillHudTxtCtrls[A_Index] := ""
    }
    讀取技能HUD設定()
    註冊動態連段熱鍵()
    if (!silent)
        ShowTip("⏳ 技能／Buff HUD 設定已儲存！", 2500)
}

AhkBrowseSkillHudPng(mainWv, slotIdx) {
    idx := IsInteger(slotIdx) ? Integer(slotIdx) : 1
    if (idx < 1 || idx > 3)
        return
    initDir := DirExist(A_ScriptDir . "\Image\Textures") ? (A_ScriptDir . "\Image\Textures") : A_ScriptDir
    chosen := FileSelect(1, initDir, "選擇技能／Buff 圖示 (PNG / TGA)", "圖片檔案 (*.png;*.tga)")
    if (chosen != "") {
        prefix := A_ScriptDir . "\"
        if (SubStr(chosen, 1, StrLen(prefix)) = prefix)
            chosen := SubStr(chosen, StrLen(prefix) + 1)
        sec := GetProfileIniSection("技能HUD")
        IniWrite(chosen, "sidtooldata.ini", sec, "圖片" . idx)
        IniWrite("png", "sidtooldata.ini", sec, "樣式" . idx)
        讀取技能HUD設定()
        try {
            WebCallJS("syncDataFromAHK")
        }
    }
}

ResolveSkillHudImagePath(rawPath) {
    p := Trim(rawPath)
    if (p = "")
        return ""
    if (FileExist(p))
        return p
    rel := A_ScriptDir . "\" . p
    if (FileExist(rel))
        return rel
    return ""
}

SetMainWindowTestOpacity(translucent := false) {
    global mainWv
    if (!IsObject(mainWv) || !mainWv.Hwnd)
        return
    try {
        if (translucent)
            WinSetTransparent(65, "ahk_id " . mainWv.Hwnd)
        else
            WinSetTransparent("Off", "ahk_id " . mainWv.Hwnd)
    }
}

AhkGetSkillHudSingleThumb(mainWv, rawPath) {
    realPath := ResolveSkillHudImagePath(rawPath)
    if (realPath = "")
        return ""
    if (RegExMatch(realPath, "i)\.png$"))
        return "file:///" . StrReplace(realPath, "\", "/")
    if (RegExMatch(realPath, "i)\.tga$")) {
        thumbDir := A_Temp . "\SidExileTexThumb"
        if (!DirExist(thumbDir))
            try DirCreate(thumbDir)
        SplitPath(realPath, &fName)
        thumbFile := thumbDir . "\single_" . fName . ".png"
        if (!FileExist(thumbFile)) {
            EnsureSkillHudGdip()
            clsid := Buffer(16, 0)
            DllCall("ole32\CLSIDFromString", "WStr", "{557CF406-1A04-11D3-9A73-0000F81EF32E}", "Ptr", clsid)
            CreateTgaThumbnailPng(realPath, thumbFile, 48, clsid)
        }
        return FileExist(thumbFile) ? ("file:///" . StrReplace(thumbFile, "\", "/")) : ""
    }
    return ""
}

AhkGetSkillHudImagePresets(mainWv) {
    if (A_IsCompiled)
        ExtractBundledAssets()
    items := []
    thumbDir := A_Temp . "\SidExileTexThumb"
    if (!DirExist(thumbDir))
        try DirCreate(thumbDir)
    EnsureSkillHudGdip()
    clsid := Buffer(16, 0)
    DllCall("ole32\CLSIDFromString", "WStr", "{557CF406-1A04-11D3-9A73-0000F81EF32E}", "Ptr", clsid)

    texDir := A_ScriptDir . "\Image\Textures"
    if (DirExist(texDir)) {
        loop files texDir . "\*.tga" {
            thumbFile := thumbDir . "\" . A_LoopFileName . ".png"
            if (!FileExist(thumbFile))
                CreateTgaThumbnailPng(A_LoopFileFullPath, thumbFile, 48, clsid)
            thumbUrl := FileExist(thumbFile) ? ("file:///" . StrReplace(thumbFile, "\", "/")) : ""
            items.Push({ name: A_LoopFileName, group: "WeakAuras", path: "Image\Textures\" . A_LoopFileName, thumb: thumbUrl })
        }
        loop files texDir . "\*.png" {
            thumbUrl := "file:///" . StrReplace(A_LoopFileFullPath, "\", "/")
            items.Push({ name: A_LoopFileName, group: "WeakAuras", path: "Image\Textures\" . A_LoopFileName, thumb: thumbUrl })
        }
    }
    imgDir := A_ScriptDir . "\Image"
    if (DirExist(imgDir)) {
        loop files imgDir . "\*.png" {
            thumbUrl := "file:///" . StrReplace(A_LoopFileFullPath, "\", "/")
            items.Push({ name: A_LoopFileName, group: "Image", path: "Image\" . A_LoopFileName, thumb: thumbUrl })
        }
        loop files imgDir . "\*.tga" {
            thumbFile := thumbDir . "\img_" . A_LoopFileName . ".png"
            if (!FileExist(thumbFile))
                CreateTgaThumbnailPng(A_LoopFileFullPath, thumbFile, 48, clsid)
            thumbUrl := FileExist(thumbFile) ? ("file:///" . StrReplace(thumbFile, "\", "/")) : ""
            items.Push({ name: A_LoopFileName, group: "Image", path: "Image\" . A_LoopFileName, thumb: thumbUrl })
        }
    }
    out := "["
    for idx, it in items {
        if (idx > 1)
            out .= ","
        out .= "{`"name`":`"" . EscapeJsonStr(it.name) . "`",`"group`":`"" . EscapeJsonStr(it.group) . "`",`"path`":`"" . EscapeJsonStr(it.path) . "`",`"thumb`":`"" . EscapeJsonStr(it.thumb) . "`"}"
    }
    out .= "]"
    return out
}

AhkGetSoundPresets(mainWv) {
    if (A_IsCompiled)
        ExtractBundledAssets()
    items := []
    sndDir := A_ScriptDir . "\sound"
    if (DirExist(sndDir)) {
        for _, ext in ["ogg", "mp3", "wav"] {
            loop files sndDir . "\*." . ext {
                dispName := RegExReplace(A_LoopFileName, "\.[^.]+$", "")
                items.Push({ name: dispName, file: A_LoopFileName, path: "sound\" . A_LoopFileName })
            }
        }
    }
    out := "["
    for idx, it in items {
        if (idx > 1)
            out .= ","
        out .= "{`"name`":`"" . EscapeJsonStr(it.name) . "`",`"file`":`"" . EscapeJsonStr(it.file) . "`",`"path`":`"" . EscapeJsonStr(it.path) . "`"}"
    }
    out .= "]"
    return out
}

PlaySfxAudio(relPath, volPct := 70) {
    global globalSfxMute
    if (globalSfxMute || Trim(relPath) = "")
        return
    fullPath := (InStr(relPath, ":\") || SubStr(relPath, 1, 2) = "\\") ? relPath : (A_ScriptDir . "\" . relPath)
    if (!FileExist(fullPath))
        return
    fileUrl := "file:///" . StrReplace(fullPath, "\", "/")
    v := IsInteger(volPct) ? Max(0, Min(100, Integer(volPct))) : 70
    try {
        WebCallJS("playSfxFile", fileUrl, v)
    }
}

讀取低血警戒設定(*) {
    global lowHpAlertEnabled, lowHpAlertX, lowHpAlertY, lowHpAlertC, lowHpAlertVisual, lowHpAlertTol, lowHpSafeZoneMute, lowHpAlertSfx, lowHpAlertVol, lowHpAlertInterval, lowHpMissCount, lowHpTestEndTick
    sec := GetProfileIniSection("低血警戒")
    enStr := Trim(IniRead("sidtooldata.ini", sec, "啟用", "0"))
    lowHpAlertEnabled := (enStr = "1" || enStr = "true") ? 1 : 0
    xStr := Trim(IniRead("sidtooldata.ini", sec, "X", "0"))
    yStr := Trim(IniRead("sidtooldata.ini", sec, "Y", "0"))
    lowHpAlertX := IsInteger(xStr) ? Integer(xStr) : 0
    lowHpAlertY := IsInteger(yStr) ? Integer(yStr) : 0
    cStr := Trim(IniRead("sidtooldata.ini", sec, "C", ""))
    lowHpAlertC := (cStr = "ERROR") ? "" : cStr
    visStr := Trim(IniRead("sidtooldata.ini", sec, "視覺紅框", "1"))
    lowHpAlertVisual := (visStr = "0" || visStr = "false") ? 0 : 1
    tolStr := Trim(IniRead("sidtooldata.ini", sec, "容許度", "24"))
    lowHpAlertTol := (IsInteger(tolStr) && Integer(tolStr) >= 8 && Integer(tolStr) <= 60) ? Integer(tolStr) : 24
    muteStr := Trim(IniRead("sidtooldata.ini", sec, "安全區靜音", "1"))
    lowHpSafeZoneMute := (muteStr = "0" || muteStr = "false") ? 0 : 1
    sfxStr := Trim(IniRead("sidtooldata.ini", sec, "音效", ""))
    lowHpAlertSfx := (sfxStr = "ERROR") ? "" : sfxStr
    volStr := Trim(IniRead("sidtooldata.ini", sec, "音量", "75"))
    lowHpAlertVol := (IsInteger(volStr) && Integer(volStr) >= 0 && Integer(volStr) <= 100) ? Integer(volStr) : 75
    ivStr := Trim(IniRead("sidtooldata.ini", sec, "間隔", "1500"))
    lowHpAlertInterval := (IsInteger(ivStr) && Integer(ivStr) >= 300 && Integer(ivStr) <= 10000) ? Integer(ivStr) : 1500
    lowHpMissCount := 0
    if ((lowHpAlertEnabled && lowHpAlertX > 0 && lowHpAlertY > 0 && lowHpAlertC != "") || (lowHpTestEndTick > A_TickCount))
        SetTimer(UpdateLowHpAlertTimer, 120)
    else {
        SetTimer(UpdateLowHpAlertTimer, 0)
        ShowLowHpBorderAlert(false)
    }
}

AhkSaveLowHpAlertConfig(mainWv, enabled, visual, sfx, vol, intervalMs, safeMute := 1, tol := 24) {
    global
    sec := GetProfileIniSection("低血警戒")
    enV := (enabled = 1 || enabled = "1" || enabled = "true") ? 1 : 0
    visV := (visual = 1 || visual = "1" || visual = "true") ? 1 : 0
    muteV := (safeMute = 1 || safeMute = "1" || safeMute = "true") ? 1 : 0
    tolV := IsInteger(Trim(tol)) ? Max(8, Min(60, Integer(Trim(tol)))) : 24
    volV := IsInteger(Trim(vol)) ? Max(0, Min(100, Integer(Trim(vol)))) : 75
    ivV := IsInteger(Trim(intervalMs)) ? Max(300, Min(10000, Integer(Trim(intervalMs)))) : 1500
    IniWrite(enV, "sidtooldata.ini", sec, "啟用")
    IniWrite(visV, "sidtooldata.ini", sec, "視覺紅框")
    IniWrite(tolV, "sidtooldata.ini", sec, "容許度")
    IniWrite(muteV, "sidtooldata.ini", sec, "安全區靜音")
    IniWrite(Trim(sfx), "sidtooldata.ini", sec, "音效")
    IniWrite(volV, "sidtooldata.ini", sec, "音量")
    IniWrite(ivV, "sidtooldata.ini", sec, "間隔")
    讀取低血警戒設定()
}

AhkTestLowHpAlert(mainWv) {
    global lowHpTestEndTick, lowHpAlertSfx, lowHpAlertVol
    lowHpTestEndTick := A_TickCount + 2500
    SetMainWindowTestOpacity(true)
    ArmOverlayCancelEsc()
    SetTimer(UpdateLowHpAlertTimer, 80)
    if (lowHpAlertSfx != "")
        PlaySfxAudio(lowHpAlertSfx, lowHpAlertVol)
}

ShowLowHpBorderAlert(show, alpha := 185) {
    global lowHpBorderGuis, lowHpBorderVisible
    static cachedSw := 0, cachedSh := 0
    if (!show) {
        if (lowHpBorderVisible) {
            for _, item in lowHpBorderGuis {
                try item.g.Hide()
            }
            lowHpBorderVisible := false
        }
        return
    }
    sw := A_ScreenWidth
    sh := A_ScreenHeight
    if (lowHpBorderGuis.Length < 4 || cachedSw != sw || cachedSh != sh) {
        for _, item in lowHpBorderGuis {
            try {
                item.g.Destroy()
                if (item.hbm)
                    DllCall("DeleteObject", "Ptr", item.hbm)
            }
        }
        lowHpBorderGuis := []
        cachedSw := sw
        cachedSh := sh
        EnsureSkillHudGdip()
        dpiScale := A_ScreenDPI / 96.0
        if (dpiScale < 1)
            dpiScale := 1.0
        edgeW := Max(64, Round(88 * dpiScale))
        specs := [
            { x: 0, y: 0, w: sw, h: edgeW, dir: 0 },           ; Top: opaque -> transparent
            { x: 0, y: sh - edgeW, w: sw, h: edgeW, dir: 1 },  ; Bottom: transparent -> opaque
            { x: 0, y: 0, w: edgeW, h: sh, dir: 2 },           ; Left: opaque -> transparent
            { x: sw - edgeW, y: 0, w: edgeW, h: sh, dir: 3 }   ; Right: transparent -> opaque
        ]
        for _, sp in specs {
            g := Gui("+AlwaysOnTop -Caption +ToolWindow -DPIScale +E0x20 +E0x08000000 +E0x80000")
            g.Show("x" . sp.x . " y" . sp.y . " w" . sp.w . " h" . sp.h . " NoActivate")
            bi := Buffer(40, 0)
            NumPut("UInt", 40, bi, 0), NumPut("Int", sp.w, bi, 4), NumPut("Int", -sp.h, bi, 8)
            NumPut("UShort", 1, bi, 12), NumPut("UShort", 32, bi, 14)
            pBits := 0
            hbm := DllCall("CreateDIBSection", "Ptr", 0, "Ptr", bi, "UInt", 0, "Ptr*", &pBits, "Ptr", 0, "UInt", 0, "Ptr")
            hdcS := DllCall("GetDC", "Ptr", 0, "Ptr")
            hdcM := DllCall("CreateCompatibleDC", "Ptr", hdcS, "Ptr")
            hOld := DllCall("SelectObject", "Ptr", hdcM, "Ptr", hbm, "Ptr")
            pGfx := 0
            if (DllCall("gdiplus\GdipCreateFromHDC", "Ptr", hdcM, "Ptr*", &pGfx, "Int") = 0 && pGfx) {
                DllCall("gdiplus\GdipGraphicsClear", "Ptr", pGfx, "UInt", 0x00000000)
                pt1 := Buffer(8, 0), pt2 := Buffer(8, 0)
                c1 := 0xE6DC2626, c2 := 0x00DC2626
                if (sp.dir = 0) {
                    NumPut("Float", 0, "Float", 0, pt1)
                    NumPut("Float", 0, "Float", sp.h, pt2)
                }
                else if (sp.dir = 1) {
                    NumPut("Float", 0, "Float", 0, pt1)
                    NumPut("Float", 0, "Float", sp.h, pt2)
                    c1 := 0x00DC2626, c2 := 0xE6DC2626
                }
                else if (sp.dir = 2) {
                    NumPut("Float", 0, "Float", 0, pt1)
                    NumPut("Float", sp.w, "Float", 0, pt2)
                }
                else {
                    NumPut("Float", 0, "Float", 0, pt1)
                    NumPut("Float", sp.w, "Float", 0, pt2)
                    c1 := 0x00DC2626, c2 := 0xE6DC2626
                }
                pBrush := 0
                if (DllCall("gdiplus\GdipCreateLineBrush", "Ptr", pt1, "Ptr", pt2, "UInt", c1, "UInt", c2, "Int", 3, "Ptr*", &pBrush, "Int") = 0 && pBrush) {
                    DllCall("gdiplus\GdipFillRectangleI", "Ptr", pGfx, "Ptr", pBrush, "Int", 0, "Int", 0, "Int", sp.w, "Int", sp.h)
                    DllCall("gdiplus\GdipDeleteBrush", "Ptr", pBrush)
                }
                DllCall("gdiplus\GdipDeleteGraphics", "Ptr", pGfx)
            }
            DllCall("SelectObject", "Ptr", hdcM, "Ptr", hOld)
            DllCall("DeleteDC", "Ptr", hdcM)
            DllCall("ReleaseDC", "Ptr", 0, "Ptr", hdcS)
            lowHpBorderGuis.Push({ g: g, x: sp.x, y: sp.y, w: sp.w, h: sp.h, hbm: hbm })
        }
    }
    hdcScreen := DllCall("GetDC", "Ptr", 0, "Ptr")
    hdcMem := DllCall("CreateCompatibleDC", "Ptr", hdcScreen, "Ptr")
    for _, item in lowHpBorderGuis {
        try {
            item.g.Show("NoActivate")
            hOld := DllCall("SelectObject", "Ptr", hdcMem, "Ptr", item.hbm, "Ptr")
            ptDst := Buffer(8, 0), NumPut("Int", item.x, "Int", item.y, ptDst, 0)
            szBuf := Buffer(8, 0), NumPut("Int", item.w, "Int", item.h, szBuf, 0)
            ptSrc := Buffer(8, 0)
            blend := (alpha << 16) | (1 << 24)
            DllCall("UpdateLayeredWindow", "Ptr", item.g.Hwnd, "Ptr", hdcScreen, "Ptr", ptDst, "Ptr", szBuf, "Ptr", hdcMem, "Ptr", ptSrc, "UInt", 0, "UInt*", blend, "UInt", 2)
            DllCall("SelectObject", "Ptr", hdcMem, "Ptr", hOld)
        }
    }
    DllCall("DeleteDC", "Ptr", hdcMem)
    DllCall("ReleaseDC", "Ptr", 0, "Ptr", hdcScreen)
    lowHpBorderVisible := true
}

UpdateLowHpAlertTimer(*) {
    global lowHpAlertEnabled, lowHpAlertX, lowHpAlertY, lowHpAlertC, lowHpAlertVisual, lowHpAlertTol, lowHpSafeZoneMute, lowHpAlertSfx, lowHpAlertVol
    global lowHpAlertInterval, lowHpMissCount, lowHpLastSfxTick, lowHpTestEndTick, safeZoneIsSafe, skillHudDragMode
    static pulsePhase := 0, curLowHpIv := 120
    nowTick := A_TickCount
    isTesting := (lowHpTestEndTick > 0 && nowTick < lowHpTestEndTick)
    if (lowHpTestEndTick > 0 && !isTesting) {
        lowHpTestEndTick := 0
        SetMainWindowTestOpacity(false)
        DisarmOverlayCancelEsc()
        if (!lowHpAlertEnabled || lowHpAlertX <= 0 || lowHpAlertY <= 0 || lowHpAlertC = "") {
            curLowHpIv := 0
            SetTimer(UpdateLowHpAlertTimer, 0)
            ShowLowHpBorderAlert(false)
            return
        }
        curLowHpIv := 120
        SetTimer(UpdateLowHpAlertTimer, 120)
    }
    if (isTesting) {
        if (curLowHpIv != 80) {
            curLowHpIv := 80
            SetTimer(UpdateLowHpAlertTimer, 80)
        }
        if (lowHpAlertVisual) {
            pulsePhase := Mod(pulsePhase + 1, 8)
            alphaTable := [95, 135, 180, 225, 240, 210, 165, 115]
            ShowLowHpBorderAlert(true, alphaTable[pulsePhase + 1])
        }
        return
    }
    if (!lowHpAlertEnabled || lowHpAlertX <= 0 || lowHpAlertY <= 0 || lowHpAlertC = "" || skillHudDragMode || IsLoadingScreenActive() || (lowHpSafeZoneMute && safeZoneIsSafe) || !WinActive("ahk_group PoEGames")) {
        lowHpMissCount := 0
        ShowLowHpBorderAlert(false)
        if (curLowHpIv != 300) {
            curLowHpIv := 300
            SetTimer(UpdateLowHpAlertTimer, 300)
        }
        return
    }
    if (curLowHpIv != 120) {
        curLowHpIv := 120
        SetTimer(UpdateLowHpAlertTimer, 120)
    }
    CoordMode("Pixel", "Screen")
    isSafeColor := false
    for _, dy in [0, -2, 2] {
        py := Max(0, lowHpAlertY + dy)
        curC := PixelGetColor(lowHpAlertX, py)
        if (IsColorWithinTolerance(curC, lowHpAlertC, lowHpAlertTol)) {
            isSafeColor := true
            break
        }
    }
    if (!isSafeColor) {
        lowHpMissCount++
        if (lowHpMissCount >= 2) {
            if (lowHpAlertVisual) {
                pulsePhase := Mod(pulsePhase + 1, 8)
                alphaTable := [95, 135, 180, 225, 240, 210, 165, 115]
                ShowLowHpBorderAlert(true, alphaTable[pulsePhase + 1])
            }
            if (lowHpAlertSfx != "" && (nowTick - lowHpLastSfxTick >= lowHpAlertInterval)) {
                lowHpLastSfxTick := nowTick
                PlaySfxAudio(lowHpAlertSfx, lowHpAlertVol)
            }
        }
    }
    else {
        lowHpMissCount := 0
        ShowLowHpBorderAlert(false)
    }
}

CreateTgaThumbnailPng(tgaPath, outPngPath, thumbSize, pngClsidBuf) {
    pSrc := LoadTgaAsGdipBitmap(tgaPath)
    if (!pSrc)
        return false
    ow := 0, oh := 0
    DllCall("gdiplus\GdipGetImageWidth", "Ptr", pSrc, "UInt*", &ow, "Int")
    DllCall("gdiplus\GdipGetImageHeight", "Ptr", pSrc, "UInt*", &oh, "Int")
    dw := thumbSize, dh := thumbSize
    if (ow > 0 && oh > 0) {
        if (ow >= oh)
            dh := Max(1, Round(thumbSize * (oh / ow)))
        else
            dw := Max(1, Round(thumbSize * (ow / oh)))
    }
    pThumb := 0
    if (DllCall("gdiplus\GdipCreateBitmapFromScan0", "Int", thumbSize, "Int", thumbSize, "Int", 0, "Int", 0x26200A, "Ptr", 0, "Ptr*", &pThumb, "Int") = 0 && pThumb) {
        pGfx := 0
        if (DllCall("gdiplus\GdipGetImageGraphicsContext", "Ptr", pThumb, "Ptr*", &pGfx, "Int") = 0 && pGfx) {
            DllCall("gdiplus\GdipGraphicsClear", "Ptr", pGfx, "UInt", 0x00000000)
            DllCall("gdiplus\GdipSetInterpolationMode", "Ptr", pGfx, "Int", 7)
            ox := (thumbSize - dw) // 2
            oy := (thumbSize - dh) // 2
            DllCall("gdiplus\GdipDrawImageRectI", "Ptr", pGfx, "Ptr", pSrc, "Int", ox, "Int", oy, "Int", dw, "Int", dh)
            DllCall("gdiplus\GdipDeleteGraphics", "Ptr", pGfx)
        }
        DllCall("gdiplus\GdipSaveImageToFile", "Ptr", pThumb, "WStr", outPngPath, "Ptr", pngClsidBuf, "Ptr", 0)
        DllCall("gdiplus\GdipDisposeImage", "Ptr", pThumb)
    }
    DllCall("gdiplus\GdipDisposeImage", "Ptr", pSrc)
    return FileExist(outPngPath) != ""
}

LoadTgaAsGdipBitmap(tgaPath) {
    if (!FileExist(tgaPath))
        return 0
    buf := FileRead(tgaPath, "RAW")
    if (buf.Size < 18)
        return 0
    idLen := NumGet(buf, 0, "UChar")
    colorMapType := NumGet(buf, 1, "UChar")
    imgType := NumGet(buf, 2, "UChar")
    cmLen := NumGet(buf, 5, "UShort")
    cmBits := NumGet(buf, 7, "UChar")
    w := NumGet(buf, 12, "UShort")
    h := NumGet(buf, 14, "UShort")
    bpp := NumGet(buf, 16, "UChar")
    desc := NumGet(buf, 17, "UChar")
    if (w <= 0 || h <= 0 || (bpp != 8 && bpp != 24 && bpp != 32))
        return 0
    if (imgType != 2 && imgType != 3 && imgType != 10 && imgType != 11)
        return 0

    offset := 18 + idLen + (colorMapType ? (cmLen * ((cmBits + 7) // 8)) : 0)
    bytesPerPx := bpp // 8
    totalPx := w * h
    bgra := Buffer(totalPx * 4, 0)
    isTopDown := (desc & 0x20) != 0
    isRle := (imgType = 10 || imgType = 11)
    srcPtr := buf.Ptr
    dstPtr := bgra.Ptr

    if (!isRle && bytesPerPx = 4) {
        if (offset + totalPx * 4 > buf.Size)
            return 0
        DllCall("RtlMoveMemory", "Ptr", dstPtr, "Ptr", srcPtr + offset, "Ptr", totalPx * 4)
    } else if (!isRle) {
        if (offset + totalPx * bytesPerPx > buf.Size)
            return 0
        sOff := offset
        dOff := 0
        loop totalPx {
            if (bytesPerPx = 3)
                val := (0xFF << 24) | (NumGet(srcPtr + sOff + 2, "UChar") << 16) | (NumGet(srcPtr + sOff + 1, "UChar") << 8) | NumGet(srcPtr + sOff, "UChar")
            else {
                v := NumGet(srcPtr + sOff, "UChar")
                val := (v << 24) | (v << 16) | (v << 8) | v
            }
            NumPut("UInt", val, dstPtr + dOff)
            sOff += bytesPerPx
            dOff += 4
        }
    } else {
        pos := offset
        pxIdx := 0
        dOff := 0
        bufSize := buf.Size
        while (pxIdx < totalPx && pos < bufSize) {
            hdr := NumGet(srcPtr + pos, "UChar"), pos++
            cnt := (hdr & 0x7F) + 1
            if (pxIdx + cnt > totalPx)
                cnt := totalPx - pxIdx
            if (hdr & 0x80) {
                if (pos + bytesPerPx > bufSize)
                    break
                if (bytesPerPx = 4)
                    val := NumGet(srcPtr + pos, "UInt")
                else if (bytesPerPx = 3)
                    val := (0xFF << 24) | (NumGet(srcPtr + pos + 2, "UChar") << 16) | (NumGet(srcPtr + pos + 1, "UChar") << 8) | NumGet(srcPtr + pos, "UChar")
                else {
                    v := NumGet(srcPtr + pos, "UChar")
                    val := (v << 24) | (v << 16) | (v << 8) | v
                }
                pos += bytesPerPx
                if (val != 0) {
                    loop cnt {
                        NumPut("UInt", val, dstPtr + dOff)
                        dOff += 4
                    }
                } else {
                    dOff += cnt * 4
                }
                pxIdx += cnt
            } else {
                if (bytesPerPx = 4) {
                    avail := Min(cnt, (bufSize - pos) // 4)
                    if (avail > 0) {
                        DllCall("RtlMoveMemory", "Ptr", dstPtr + dOff, "Ptr", srcPtr + pos, "Ptr", avail * 4)
                        pos += avail * 4
                        dOff += avail * 4
                        pxIdx += avail
                    }
                } else {
                    loop cnt {
                        if (pos + bytesPerPx > bufSize)
                            break
                        if (bytesPerPx = 3)
                            val := (0xFF << 24) | (NumGet(srcPtr + pos + 2, "UChar") << 16) | (NumGet(srcPtr + pos + 1, "UChar") << 8) | NumGet(srcPtr + pos, "UChar")
                        else {
                            v := NumGet(srcPtr + pos, "UChar")
                            val := (v << 24) | (v << 16) | (v << 8) | v
                        }
                        NumPut("UInt", val, dstPtr + dOff)
                        pos += bytesPerPx
                        dOff += 4
                        pxIdx++
                    }
                }
            }
        }
    }

    pBmp := 0
    DllCall("gdiplus\GdipCreateBitmapFromScan0", "Int", w, "Int", h, "Int", w * 4, "Int", 0x26200A, "Ptr", dstPtr, "Ptr*", &pBmp, "Int")
    pClone := 0
    if (pBmp) {
        if (!isTopDown)
            DllCall("gdiplus\GdipImageRotateFlip", "Ptr", pBmp, "Int", 6)
        DllCall("gdiplus\GdipCloneBitmapAreaI", "Int", 0, "Int", 0, "Int", w, "Int", h, "Int", 0x26200A, "Ptr", pBmp, "Ptr*", &pClone, "Int")
        DllCall("gdiplus\GdipDisposeImage", "Ptr", pBmp)
    }
    return pClone
}

EnsureSkillHudGdip() {
    global skillHudGdipToken
    if (skillHudGdipToken != 0)
        return true
    DllCall("LoadLibrary", "Str", "gdiplus", "Ptr")
    si := Buffer(24, 0)
    NumPut("UInt", 1, si, 0)
    hr := DllCall("gdiplus\GdiplusStartup", "Ptr*", &tok := 0, "Ptr", si, "Ptr", 0, "Int")
    if (hr = 0 && tok != 0) {
        skillHudGdipToken := tok
        return true
    }
    return false
}

ClearSkillHudPngCache() {
    global skillHudPngCache
    if (!IsObject(skillHudPngCache))
        return
    for _, entry in skillHudPngCache {
        try {
            if (entry.hbm)
                DllCall("DeleteObject", "Ptr", entry.hbm)
            if (entry.HasOwnProp("workHbm") && entry.workHbm)
                DllCall("DeleteObject", "Ptr", entry.workHbm)
            if (entry.HasOwnProp("pScaledBmp") && entry.pScaledBmp)
                DllCall("gdiplus\GdipDisposeImage", "Ptr", entry.pScaledBmp)
        }
    }
    skillHudPngCache.Clear()
}

ShutdownSkillHudGdip() {
    global skillHudGdipToken, skillHudAlphaAttrs
    ClearSkillHudPngCache()
    if (IsObject(skillHudAlphaAttrs)) {
        for _, pAttr in skillHudAlphaAttrs {
            try {
                if (pAttr)
                    DllCall("gdiplus\GdipDisposeImageAttributes", "Ptr", pAttr)
            }
        }
        skillHudAlphaAttrs := []
    }
    if (skillHudGdipToken != 0) {
        DllCall("gdiplus\GdiplusShutdown", "Ptr", skillHudGdipToken)
        skillHudGdipToken := 0
    }
}

EnsureSkillHudAlphaAttrs() {
    global skillHudAlphaAttrs
    if (IsObject(skillHudAlphaAttrs) && skillHudAlphaAttrs.Length = 25)
        return true
    if (!EnsureSkillHudGdip())
        return false
    skillHudAlphaAttrs := []
    loop 25 {
        a := A_Index / 25.0
        pAttr := 0
        DllCall("gdiplus\GdipCreateImageAttributes", "Ptr*", &pAttr, "Int")
        if (pAttr) {
            cm := Buffer(100, 0)
            NumPut("Float", 1.0, cm, 0)
            NumPut("Float", 1.0, cm, 24)
            NumPut("Float", 1.0, cm, 48)
            NumPut("Float", a, cm, 72)
            NumPut("Float", 1.0, cm, 96)
            DllCall("gdiplus\GdipSetImageAttributesColorMatrix", "Ptr", pAttr, "Int", 0, "Int", 1, "Ptr", cm, "Ptr", 0, "Int", 0, "Int")
        }
        skillHudAlphaAttrs.Push(pAttr)
    }
    return (skillHudAlphaAttrs.Length = 25)
}

GetScaledPngBitmap(pngPath, pngScalePct := 100, forDrag := false, tintHex := "") {
    global skillHudPngCache
    realPath := ResolveSkillHudImagePath(pngPath)
    if (realPath = "")
        return ""
    scalePct := Max(20, Min(400, Integer(pngScalePct)))
    cleanTint := RegExReplace(Trim(tintHex), "^#", "")
    if (!RegExMatch(cleanTint, "^[0-9A-Fa-f]{6}$"))
        cleanTint := ""
    cacheKey := realPath . "|" . scalePct . "|" . (forDrag ? "D" : "N") . "|" . cleanTint
    if (skillHudPngCache.Has(cacheKey))
        return skillHudPngCache[cacheKey]
    if (!EnsureSkillHudGdip())
        return ""
    pImg := 0
    if (RegExMatch(realPath, "i)\.tga$"))
        pImg := LoadTgaAsGdipBitmap(realPath)
    else
        DllCall("gdiplus\GdipCreateBitmapFromFile", "WStr", realPath, "Ptr*", &pImg, "Int")
    if (!pImg)
        return ""
    origW := 0, origH := 0
    DllCall("gdiplus\GdipGetImageWidth", "Ptr", pImg, "UInt*", &origW, "Int")
    DllCall("gdiplus\GdipGetImageHeight", "Ptr", pImg, "UInt*", &origH, "Int")
    if (origW <= 0 || origH <= 0) {
        origW := 64
        origH := 64
    }
    drawW := Max(16, Round(origW * (scalePct / 100.0)))
    drawH := Max(16, Round(origH * (scalePct / 100.0)))
    pTintAttr := 0
    if (cleanTint != "") {
        rgbVal := Integer("0x" . cleanTint)
        rf := ((rgbVal >> 16) & 0xFF) / 255.0
        gf := ((rgbVal >> 8) & 0xFF) / 255.0
        bf := (rgbVal & 0xFF) / 255.0
        DllCall("gdiplus\GdipCreateImageAttributes", "Ptr*", &pTintAttr, "Int")
        if (pTintAttr) {
            cm := Buffer(100, 0)
            NumPut("Float", rf, cm, 0)
            NumPut("Float", gf, cm, 24)
            NumPut("Float", bf, cm, 48)
            NumPut("Float", 1.0, cm, 72)
            NumPut("Float", 1.0, cm, 96)
            DllCall("gdiplus\GdipSetImageAttributesColorMatrix", "Ptr", pTintAttr, "Int", 0, "Int", 1, "Ptr", cm, "Ptr", 0, "Int", 0, "Int")
        }
    }
    bi := Buffer(40, 0)
    NumPut("UInt", 40, bi, 0)
    NumPut("Int", drawW, bi, 4)
    NumPut("Int", drawH, bi, 8)
    NumPut("UShort", 1, bi, 12)
    NumPut("UShort", 32, bi, 14)
    hdcScreen := DllCall("GetDC", "Ptr", 0, "Ptr")
    hbm := DllCall("CreateDIBSection", "Ptr", hdcScreen, "Ptr", bi, "UInt", 0, "Ptr*", &pBits := 0, "Ptr", 0, "UInt", 0,
        "Ptr")
    hdcMem := DllCall("CreateCompatibleDC", "Ptr", hdcScreen, "Ptr")
    hOld := DllCall("SelectObject", "Ptr", hdcMem, "Ptr", hbm, "Ptr")
    pGfx := 0
    if (DllCall("gdiplus\GdipCreateFromHDC", "Ptr", hdcMem, "Ptr*", &pGfx, "Int") = 0 && pGfx) {
        DllCall("gdiplus\GdipSetInterpolationMode", "Ptr", pGfx, "Int", 7)
        if (pTintAttr)
            DllCall("gdiplus\GdipDrawImageRectRectI", "Ptr", pGfx, "Ptr", pImg, "Int", 0, "Int", 0, "Int", drawW, "Int", drawH, "Int", 0, "Int", 0, "Int", origW, "Int", origH, "Int", 2, "Ptr", pTintAttr, "Ptr", 0, "Ptr", 0)
        else
            DllCall("gdiplus\GdipDrawImageRectI", "Ptr", pGfx, "Ptr", pImg, "Int", 0, "Int", 0, "Int", drawW, "Int", drawH)
        DllCall("gdiplus\GdipDeleteGraphics", "Ptr", pGfx)
    }

    contentTop := 0
    contentBot := drawH - 1
    contentLeft := 0
    contentRight := drawW - 1
    if (pBits) {
        foundTop := false
        stride := drawW * 4
        loop drawH {
            sy := A_Index - 1
            rowPtr := pBits + (drawH - 1 - sy) * stride
            loop drawW {
                if (NumGet(rowPtr + (A_Index - 1) * 4 + 3, "UChar") > 24) {
                    contentTop := sy
                    foundTop := true
                    break
                }
            }
            if (foundTop)
                break
        }
        if (foundTop) {
            foundBot := false
            loop drawH {
                sy := drawH - A_Index
                if (sy < contentTop)
                    break
                rowPtr := pBits + (drawH - 1 - sy) * stride
                loop drawW {
                    if (NumGet(rowPtr + (A_Index - 1) * 4 + 3, "UChar") > 24) {
                        contentBot := sy
                        foundBot := true
                        break
                    }
                }
                if (foundBot)
                    break
            }
            cLeft := drawW - 1
            cRight := 0
            sy := contentTop
            while (sy <= contentBot) {
                rowPtr := pBits + (drawH - 1 - sy) * stride
                loop drawW {
                    sx := A_Index - 1
                    if (NumGet(rowPtr + sx * 4 + 3, "UChar") > 24) {
                        if (sx < cLeft)
                            cLeft := sx
                        if (sx > cRight)
                            cRight := sx
                    }
                }
                sy++
            }
            if (cLeft <= cRight) {
                contentLeft := cLeft
                contentRight := cRight
            }
        }
    }

    pScaledBmp := 0
    workHbm := 0
    if (DllCall("gdiplus\GdipCreateBitmapFromScan0", "Int", drawW, "Int", drawH, "Int", 0, "Int", 0x26200A, "Ptr", 0, "Ptr*", &pScaledBmp, "Int") = 0 && pScaledBmp) {
        pSGfx := 0
        if (DllCall("gdiplus\GdipGetImageGraphicsContext", "Ptr", pScaledBmp, "Ptr*", &pSGfx, "Int") = 0 && pSGfx) {
            DllCall("gdiplus\GdipSetInterpolationMode", "Ptr", pSGfx, "Int", 7)
            if (pTintAttr)
                DllCall("gdiplus\GdipDrawImageRectRectI", "Ptr", pSGfx, "Ptr", pImg, "Int", 0, "Int", 0, "Int", drawW, "Int", drawH, "Int", 0, "Int", 0, "Int", origW, "Int", origH, "Int", 2, "Ptr", pTintAttr, "Ptr", 0, "Ptr", 0)
            else
                DllCall("gdiplus\GdipDrawImageRectI", "Ptr", pSGfx, "Ptr", pImg, "Int", 0, "Int", 0, "Int", drawW, "Int", drawH)
            DllCall("gdiplus\GdipDeleteGraphics", "Ptr", pSGfx)
        }
    }
    hdcS2 := DllCall("GetDC", "Ptr", 0, "Ptr")
    workHbm := DllCall("CreateDIBSection", "Ptr", hdcS2, "Ptr", bi, "UInt", 0, "Ptr*", &pWBits := 0, "Ptr", 0, "UInt", 0, "Ptr")
    DllCall("ReleaseDC", "Ptr", 0, "Ptr", hdcS2)

    if (forDrag) {
        pDGfx := 0
        if (DllCall("gdiplus\GdipCreateFromHDC", "Ptr", hdcMem, "Ptr*", &pDGfx, "Int") = 0 && pDGfx) {
            boxW := Max(1, contentRight - contentLeft + 1)
            boxH := Max(1, contentBot - contentTop + 1)
            pBgBrush := 0
            DllCall("gdiplus\GdipCreateSolidFill", "UInt", 0x260F172A, "Ptr*", &pBgBrush)
            if (pBgBrush) {
                DllCall("gdiplus\GdipFillRectangleI", "Ptr", pDGfx, "Ptr", pBgBrush, "Int", contentLeft, "Int", contentTop, "Int", boxW, "Int", boxH)
                DllCall("gdiplus\GdipDeleteBrush", "Ptr", pBgBrush)
            }
            pPen := 0
            DllCall("gdiplus\GdipCreatePen1", "UInt", 0xFF38BDF8, "Float", 2.0, "Int", 2, "Ptr*", &pPen)
            if (pPen) {
                DllCall("gdiplus\GdipDrawRectangleI", "Ptr", pDGfx, "Ptr", pPen, "Int", contentLeft, "Int", contentTop, "Int", Max(1, boxW - 1), "Int", Max(1, boxH - 1))
                DllCall("gdiplus\GdipDeletePen", "Ptr", pPen)
            }
            DllCall("gdiplus\GdipDeleteGraphics", "Ptr", pDGfx)
        }
    }
    DllCall("SelectObject", "Ptr", hdcMem, "Ptr", hOld)
    DllCall("DeleteDC", "Ptr", hdcMem)
    DllCall("ReleaseDC", "Ptr", 0, "Ptr", hdcScreen)

    if (pTintAttr)
        DllCall("gdiplus\GdipDisposeImageAttributes", "Ptr", pTintAttr)
    DllCall("gdiplus\GdipDisposeImage", "Ptr", pImg)
    entry := { hbm: hbm, workHbm: workHbm, pScaledBmp: pScaledBmp, w: drawW, h: drawH, origW: origW, origH: origH,
        contentTop: contentTop, contentBot: contentBot, contentLeft: contentLeft, contentRight: contentRight }
    skillHudPngCache[cacheKey] := entry
    return entry
}

RenderPngTopDownFade(entry, remRatio, showDragGuide := false) {
    global skillHudAlphaAttrs
    if ((remRatio >= 0.995 && !showDragGuide) || !entry.pScaledBmp || !entry.workHbm || !EnsureSkillHudAlphaAttrs())
        return entry.hbm
    r := Max(0.0, Min(1.0, remRatio))
    cleared := 1.0 - r
    cTop := entry.contentTop
    cBot := entry.contentBot
    cLeft := entry.contentLeft
    cRight := entry.contentRight
    cH := Max(1, cBot - cTop + 1)
    feather := Max(12, Min(36, Round(cH * 0.08)))
    wipeLine := cTop + Round(cleared * cH)
    wipeTop := wipeLine - (feather // 2)
    wipeBot := wipeTop + feather

    hdcS := DllCall("GetDC", "Ptr", 0, "Ptr")
    hdcM := DllCall("CreateCompatibleDC", "Ptr", hdcS, "Ptr")
    hOld := DllCall("SelectObject", "Ptr", hdcM, "Ptr", entry.workHbm, "Ptr")
    pGfx := 0
    if (DllCall("gdiplus\GdipCreateFromHDC", "Ptr", hdcM, "Ptr*", &pGfx, "Int") = 0 && pGfx) {
        DllCall("gdiplus\GdipGraphicsClear", "Ptr", pGfx, "UInt", 0x00000000)
        if (showDragGuide) {
            pBgBrush := 0
            DllCall("gdiplus\GdipCreateSolidFill", "UInt", 0x220F172A, "Ptr*", &pBgBrush)
            if (pBgBrush) {
                DllCall("gdiplus\GdipFillRectangleI", "Ptr", pGfx, "Ptr", pBgBrush, "Int", cLeft, "Int", cTop, "Int", Max(1, cRight - cLeft + 1), "Int", cH)
                DllCall("gdiplus\GdipDeleteBrush", "Ptr", pBgBrush)
            }
        }
        bands := 24
        loop bands {
            bIdx := A_Index
            y0 := wipeTop + Round(((bIdx - 1) / bands) * feather)
            y1 := wipeTop + Round((bIdx / bands) * feather)
            cy0 := Max(cTop, y0)
            cy1 := Min(cBot + 1, y1)
            if (cy1 > cy0) {
                bh := cy1 - cy0
                pAttr := skillHudAlphaAttrs[bIdx]
                DllCall("gdiplus\GdipDrawImageRectRectI", "Ptr", pGfx, "Ptr", entry.pScaledBmp, "Int", 0, "Int", cy0, "Int", entry.w, "Int", bh, "Int", 0, "Int", cy0, "Int", entry.w, "Int", bh, "Int", 2, "Ptr", pAttr, "Ptr", 0, "Ptr", 0)
            }
        }
        solidY := Max(cTop, wipeBot)
        if (solidY <= cBot) {
            sh := (cBot + 1) - solidY
            DllCall("gdiplus\GdipDrawImageRectRectI", "Ptr", pGfx, "Ptr", entry.pScaledBmp, "Int", 0, "Int", solidY, "Int", entry.w, "Int", sh, "Int", 0, "Int", solidY, "Int", entry.w, "Int", sh, "Int", 2, "Ptr", skillHudAlphaAttrs[25], "Ptr", 0, "Ptr", 0)
        }
        if (showDragGuide) {
            boxW := Max(1, cRight - cLeft + 1)
            pPen := 0
            DllCall("gdiplus\GdipCreatePen1", "UInt", 0xFF38BDF8, "Float", 2.0, "Int", 2, "Ptr*", &pPen)
            if (pPen) {
                DllCall("gdiplus\GdipDrawRectangleI", "Ptr", pGfx, "Ptr", pPen, "Int", cLeft, "Int", cTop, "Int", Max(1, boxW - 1), "Int", Max(1, cH - 1))
                DllCall("gdiplus\GdipDeletePen", "Ptr", pPen)
            }
            pEndPen := 0
            DllCall("gdiplus\GdipCreatePen1", "UInt", 0xFFFCD34D, "Float", 2.0, "Int", 2, "Ptr*", &pEndPen)
            if (pEndPen) {
                DllCall("gdiplus\GdipDrawLineI", "Ptr", pGfx, "Ptr", pEndPen, "Int", cLeft, "Int", cTop, "Int", cRight, "Int", cTop)
                DllCall("gdiplus\GdipDrawLineI", "Ptr", pGfx, "Ptr", pEndPen, "Int", cLeft, "Int", cBot, "Int", cRight, "Int", cBot)
                DllCall("gdiplus\GdipDeletePen", "Ptr", pEndPen)
            }
        }
        DllCall("gdiplus\GdipDeleteGraphics", "Ptr", pGfx)
    }
    DllCall("SelectObject", "Ptr", hdcM, "Ptr", hOld)
    DllCall("DeleteDC", "Ptr", hdcM)
    DllCall("ReleaseDC", "Ptr", 0, "Ptr", hdcS)
    return entry.workHbm
}

ClampOverlayPos(&px, &py, objW := 60, objH := 30) {
    vX := SysGet(76), vY := SysGet(77), vW := SysGet(78), vH := SysGet(79)
    if (vW <= 0 || vH <= 0) {
        vX := 0, vY := 0, vW := A_ScreenWidth, vH := A_ScreenHeight
    }
    maxX := vX + Max(0, vW - Max(24, objW))
    maxY := vY + Max(0, vH - Max(24, objH))
    if (px < vX)
        px := vX
    else if (px > maxX)
        px := maxX
    if (py < vY)
        py := vY
    else if (py > maxY)
        py := maxY
}

AhkResetAllOverlayPositions(mainWv) {
    global 狀態HUD_X, 狀態HUD_Y, regexBarX, regexBarY, skillHudSlots, skillHudLastRenderKey
    狀態HUD_X := 12
    狀態HUD_Y := 12
    IniWrite(12, "sidtooldata.ini", "介面設定", "狀態HUD_X")
    IniWrite(12, "sidtooldata.ini", "介面設定", "狀態HUD_Y")
    regexBarX := -1
    regexBarY := -1
    secRx := GetProfileIniSection("Regex快捷")
    IniWrite(-1, "sidtooldata.ini", secRx, "BarX")
    IniWrite(-1, "sidtooldata.ini", secRx, "BarY")
    secHud := GetProfileIniSection("技能HUD")
    defX := [24, 90, 156]
    loop 3 {
        IniWrite(defX[A_Index], "sidtooldata.ini", secHud, "HudX" . A_Index)
        IniWrite(120, "sidtooldata.ini", secHud, "HudY" . A_Index)
        if (IsObject(skillHudSlots) && A_Index <= skillHudSlots.Length) {
            skillHudSlots[A_Index].hudX := defX[A_Index]
            skillHudSlots[A_Index].hudY := 120
        }
        skillHudLastRenderKey[A_Index] := ""
    }
    UpdateStatusHud()
    try WebCallJS("syncDataFromAHK", 1)
    ShowTip("↺ 已重置所有浮層位置至預設值", 2500)
}

HideSkillHudOverlays() {
    global skillHudGuis, skillHudLastRenderKey
    loop 3 {
        skillHudLastRenderKey[A_Index] := ""
        try {
            if (IsObject(skillHudGuis[A_Index]))
                skillHudGuis[A_Index].Hide()
        }
    }
}

SkillHudDrag_StayInGame(*) {
    global mainWv, skillHudDragMode
    if (skillHudDragMode)
        AhkToggleSkillHudDrag(mainWv, true)
}

AhkToggleSkillHudDrag(mainWv, stayInGame := false) {
    global skillHudDragMode, skillHudDraggingSlot, skillHudSlots, skillHudGuis, skillHudTxtCtrls, skillHudLastRenderKey, lastUISection
    global StatusHudHwnd, 啟用狀態HUD
    newMode := !skillHudDragMode
    skillHudDragMode := newMode
    skillHudDraggingSlot := 0
    if (!newMode) {
        SetTimer(PollSkillHudDragTimer, 0)
        HotIf()
        try Hotkey("*Enter", "Off")
        HotIf(IsMouseOverSkillHudSlot)
        try {
            Hotkey("WheelUp", "Off")
            Hotkey("WheelDown", "Off")
        }
        HotIf()
        if (StatusHudHwnd)
            try WinSetExStyle("+0x20", "ahk_id " . StatusHudHwnd)
        DisarmOverlayCancelEsc()
        HideCaptureBanner()
    }
    loop 3 {
        skillHudLastRenderKey[A_Index] := ""
        try {
            if (IsObject(skillHudGuis[A_Index]))
                skillHudGuis[A_Index].Destroy()
        }
        skillHudGuis[A_Index] := ""
        skillHudTxtCtrls[A_Index] := ""
    }
    if (newMode) {
        hasAny := (啟用狀態HUD = 1 || 啟用狀態HUD = "1" || 啟用狀態HUD = "true")
        if (IsObject(skillHudSlots)) {
            for _, sl in skillHudSlots {
                if (sl.enabled)
                    hasAny := true
            }
        }
        if (!hasAny) {
            skillHudDragMode := false
            ShowTip("⚠️ 請先開啟「漂浮狀態列」或任一技能 HUD 槽位，再調整位置！", 3000)
            return
        }
        mainWv.Hide()
        FocusGameForOverlay()
        ArmOverlayCancelEsc()
        HotIf()
        try Hotkey("*Enter", SkillHudDrag_StayInGame, "On")
        UpdateStatusHud()
        if (StatusHudHwnd)
            try WinSetExStyle("-0x20", "ahk_id " . StatusHudHwnd)
        ShowRegexBarOverlay(true)
        UpdateSkillHudTimer()
        SetTimer(PollSkillHudDragTimer, 15)
        HotIf(IsMouseOverSkillHudSlot)
        try {
            Hotkey("WheelUp", SkillHudDrag_WheelUp, "On")
            Hotkey("WheelDown", SkillHudDrag_WheelDown, "On")
        }
        HotIf()
        ShowCaptureBanner("📐 統一調整浮層位置：左鍵拖曳各浮層｜滾輪縮放圖示｜[Enter] 鎖定留於遊戲 / [Esc] 鎖定返回介面")
    }
    else {
        HideSkillHudOverlays()
        HideRegexBarOverlay()
        UpdateStatusHud()
        ShowTip("🔒 已鎖定所有浮層位置並恢復點擊穿透", 2500)
        if (!stayInGame)
            OpenUISection(lastUISection != "" ? lastUISection : "combo")
    }
    SetTimer(DeferredSyncSkillHudUI, -60)
}

DeferredSyncSkillHudUI(*) {
    try {
        WebCallJS("syncDataFromAHK")
    }
}

GetRawCursorPos(&mx, &my) {
    pt := Buffer(8, 0)
    DllCall("GetCursorPos", "Ptr", pt)
    mx := NumGet(pt, 0, "Int")
    my := NumGet(pt, 4, "Int")
}

GetSkillHudSlotAtCursor() {
    global skillHudDragMode, skillHudGuis, skillHudSlots, StatusHudHwnd, 啟用狀態HUD, RegexBarGui, regexBarVisible
    if (!skillHudDragMode || !IsObject(skillHudSlots))
        return 0
    GetRawCursorPos(&mx, &my)
    rc := Buffer(16, 0)
    loop 3 {
        idx := A_Index
        g := skillHudGuis[idx]
        if (IsObject(g) && idx <= skillHudSlots.Length && skillHudSlots[idx].enabled) {
            try {
                if (DllCall("GetWindowRect", "Ptr", g.Hwnd, "Ptr", rc)) {
                    gx := NumGet(rc, 0, "Int")
                    gy := NumGet(rc, 4, "Int")
                    gr := NumGet(rc, 8, "Int")
                    gb := NumGet(rc, 12, "Int")
                    if (mx >= gx && mx <= gr && my >= gy && my <= gb)
                        return idx
                }
            }
        }
    }
    if (regexBarVisible && IsObject(RegexBarGui)) {
        try {
            if (DllCall("GetWindowRect", "Ptr", RegexBarGui.Hwnd, "Ptr", rc)) {
                gx := NumGet(rc, 0, "Int")
                gy := NumGet(rc, 4, "Int")
                gr := NumGet(rc, 8, "Int")
                gb := NumGet(rc, 12, "Int")
                if (mx >= gx && mx <= gr && my >= gy && my <= gb)
                    return 98
            }
        }
    }
    if ((啟用狀態HUD = 1 || 啟用狀態HUD = "1" || 啟用狀態HUD = "true") && StatusHudHwnd) {
        if (DllCall("GetWindowRect", "Ptr", StatusHudHwnd, "Ptr", rc)) {
            gx := NumGet(rc, 0, "Int")
            gy := NumGet(rc, 4, "Int")
            gr := NumGet(rc, 8, "Int")
            gb := NumGet(rc, 12, "Int")
            if (mx >= gx && mx <= gr && my >= gy && my <= gb)
                return 99
        }
    }
    return 0
}

IsMouseOverSkillHudSlot(*) {
    return (GetSkillHudSlotAtCursor() > 0)
}

SkillHudDrag_WheelUp(*) {
    ScaleSkillHudAtCursor(1)
}

SkillHudDrag_WheelDown(*) {
    ScaleSkillHudAtCursor(-1)
}

PollSkillHudDragTimer(*) {
    global skillHudDragMode, skillHudDraggingSlot, skillHudGuis, skillHudSlots, StatusHudHwnd, 狀態HUD_X, 狀態HUD_Y, RegexBarGui, regexBarX, regexBarY
    static startMx := 0, startMy := 0, startGx := 0, startGy := 0
    if (!skillHudDragMode) {
        SetTimer(PollSkillHudDragTimer, 0)
        skillHudDraggingSlot := 0
        return
    }
    lDown := (DllCall("GetAsyncKeyState", "Int", 0x01, "Short") & 0x8000) != 0
    GetRawCursorPos(&curMx, &curMy)
    if (lDown) {
        if (skillHudDraggingSlot = 0) {
            idx := GetSkillHudSlotAtCursor()
            targetHwnd := (idx = 99) ? StatusHudHwnd : ((idx = 98 && IsObject(RegexBarGui)) ? RegexBarGui.Hwnd : ((idx > 0 && IsObject(skillHudGuis[idx])) ? skillHudGuis[idx].Hwnd : 0))
            if (targetHwnd) {
                skillHudDraggingSlot := idx
                startMx := curMx
                startMy := curMy
                rc := Buffer(16, 0)
                if (DllCall("GetWindowRect", "Ptr", targetHwnd, "Ptr", rc)) {
                    startGx := NumGet(rc, 0, "Int")
                    startGy := NumGet(rc, 4, "Int")
                }
            }
        }
        else {
            idx := skillHudDraggingSlot
            nx := startGx + (curMx - startMx)
            ny := startGy + (curMy - startMy)
            if (idx = 99 && StatusHudHwnd) {
                狀態HUD_X := nx
                狀態HUD_Y := ny
                DllCall("SetWindowPos", "Ptr", StatusHudHwnd, "Ptr", 0, "Int", nx, "Int", ny, "Int", 0, "Int", 0, "UInt", 0x0015)
            }
            else if (idx = 98 && IsObject(RegexBarGui)) {
                regexBarX := nx
                regexBarY := ny
                DllCall("SetWindowPos", "Ptr", RegexBarGui.Hwnd, "Ptr", 0, "Int", nx, "Int", ny, "Int", 0, "Int", 0, "UInt", 0x0015)
            }
            else if (IsObject(skillHudGuis[idx])) {
                if (IsObject(skillHudSlots) && idx <= skillHudSlots.Length) {
                    skillHudSlots[idx].hudX := nx
                    skillHudSlots[idx].hudY := ny
                    sl := skillHudSlots[idx]
                    if (sl.style = "png" && ResolveSkillHudImagePath(sl.png) != "") {
                        ptDst := Buffer(8, 0), NumPut("Int", nx, "Int", ny, ptDst, 0)
                        DllCall("UpdateLayeredWindow", "Ptr", skillHudGuis[idx].Hwnd, "Ptr", 0, "Ptr", ptDst, "Ptr", 0, "Ptr", 0, "Ptr", 0, "UInt", 0, "Ptr", 0, "UInt", 0)
                    }
                    else {
                        DllCall("SetWindowPos", "Ptr", skillHudGuis[idx].Hwnd, "Ptr", 0, "Int", nx, "Int", ny, "Int", 0, "Int", 0, "UInt", 0x0015)
                    }
                }
                else {
                    DllCall("SetWindowPos", "Ptr", skillHudGuis[idx].Hwnd, "Ptr", 0, "Int", nx, "Int", ny, "Int", 0, "Int", 0, "UInt", 0x0015)
                }
            }
        }
    }
    else if (skillHudDraggingSlot > 0) {
        idx := skillHudDraggingSlot
        skillHudDraggingSlot := 0
        if (idx = 99 && StatusHudHwnd) {
            rc := Buffer(16, 0)
            if (DllCall("GetWindowRect", "Ptr", StatusHudHwnd, "Ptr", rc)) {
                狀態HUD_X := NumGet(rc, 0, "Int")
                狀態HUD_Y := NumGet(rc, 4, "Int")
                IniWrite(狀態HUD_X, "sidtooldata.ini", "介面設定", "狀態HUD_X")
                IniWrite(狀態HUD_Y, "sidtooldata.ini", "介面設定", "狀態HUD_Y")
            }
        }
        else if (idx = 98 && IsObject(RegexBarGui)) {
            rc := Buffer(16, 0)
            if (DllCall("GetWindowRect", "Ptr", RegexBarGui.Hwnd, "Ptr", rc)) {
                regexBarX := NumGet(rc, 0, "Int")
                regexBarY := NumGet(rc, 4, "Int")
                secRx := GetProfileIniSection("Regex快捷")
                IniWrite(regexBarX, "sidtooldata.ini", secRx, "BarX")
                IniWrite(regexBarY, "sidtooldata.ini", secRx, "BarY")
            }
        }
        else if (IsObject(skillHudGuis[idx]) && IsObject(skillHudSlots) && idx <= skillHudSlots.Length) {
            rc := Buffer(16, 0)
            if (DllCall("GetWindowRect", "Ptr", skillHudGuis[idx].Hwnd, "Ptr", rc)) {
                nx := NumGet(rc, 0, "Int")
                ny := NumGet(rc, 4, "Int")
                skillHudSlots[idx].hudX := nx
                skillHudSlots[idx].hudY := ny
                sec := GetProfileIniSection("技能HUD")
                IniWrite(nx, "sidtooldata.ini", sec, "HudX" . idx)
                IniWrite(ny, "sidtooldata.ini", sec, "HudY" . idx)
                SetTimer(DeferredSyncSkillHudUI, -60)
            }
        }
    }
}

ScaleSkillHudAtCursor(stepDir) {
    global skillHudDragMode, skillHudGuis, skillHudSlots, skillHudSize
    if (!skillHudDragMode)
        return
    idx := GetSkillHudSlotAtCursor()
    if (idx <= 0 || !IsObject(skillHudGuis[idx]))
        return
    g := skillHudGuis[idx]
    sl := skillHudSlots[idx]
    if (sl.style = "png" && ResolveSkillHudImagePath(sl.png) != "") {
        sl.pngScale := Max(20, Min(400, sl.pngScale + stepDir * 10))
        entry := GetScaledPngBitmap(sl.png, sl.pngScale, true, sl.tint)
        if (IsObject(entry)) {
            hdcScreen := DllCall("GetDC", "Ptr", 0, "Ptr")
            hdcMem := DllCall("CreateCompatibleDC", "Ptr", hdcScreen, "Ptr")
            hOld := DllCall("SelectObject", "Ptr", hdcMem, "Ptr", entry.hbm, "Ptr")
            ptDst := Buffer(8, 0), NumPut("Int", sl.hudX, "Int", sl.hudY, ptDst, 0)
            szBuf := Buffer(8, 0), NumPut("Int", entry.w, "Int", entry.h, szBuf, 0)
            ptSrc := Buffer(8, 0)
            blend := (235 << 16) | (1 << 24)
            DllCall("UpdateLayeredWindow", "Ptr", g.Hwnd, "Ptr", hdcScreen, "Ptr", ptDst, "Ptr", szBuf, "Ptr", hdcMem, "Ptr", ptSrc, "UInt", 0, "UInt*", blend, "UInt", 2)
            DllCall("SelectObject", "Ptr", hdcMem, "Ptr", hOld)
            DllCall("DeleteDC", "Ptr", hdcMem)
            DllCall("ReleaseDC", "Ptr", 0, "Ptr", hdcScreen)
        }
        ShowTip("🖼️ 槽位 #" . idx . " 縮放：" . sl.pngScale . "%", 1200)
    }
    else {
        skillHudSize := Max(24, Min(512, skillHudSize + stepDir * 4))
        dpiScale := A_ScreenDPI / 96.0
        if (dpiScale < 1)
            dpiScale := 1.0
        szPx := Round(skillHudSize * dpiScale)
        try g.Move(, , szPx, szPx)
        r := Round(10 * dpiScale)
        WinSetRegion("0-0 W" . szPx . " H" . szPx . " R" . r . "-" . r, "ahk_id " . g.Hwnd)
        ShowTip("📐 方格尺寸：" . skillHudSize . " px", 1200)
    }
    SetTimer(DeferredSaveSkillHudWheel, -200)
}

DeferredSaveSkillHudWheel(*) {
    global skillHudSlots, skillHudSize
    sec := GetProfileIniSection("技能HUD")
    IniWrite(skillHudSize, "sidtooldata.ini", sec, "方格大小")
    if (IsObject(skillHudSlots)) {
        loop skillHudSlots.Length
            IniWrite(skillHudSlots[A_Index].pngScale, "sidtooldata.ini", sec, "縮放" . A_Index)
    }
    try {
        WebCallJS("syncDataFromAHK")
    }
}

AhkTestSkillHudSlot(mainWv, slotIdx) {
    global skillHudTestSlot, skillHudTestEndTick, skillHudStartTick, skillHudEndTick
    idx := IsInteger(slotIdx) ? Integer(slotIdx) : 0
    if (idx < 1 || idx > 3)
        return
    skillHudTestSlot := idx
    skillHudTestEndTick := A_TickCount + 3500
    skillHudStartTick[idx] := A_TickCount
    skillHudEndTick[idx] := skillHudTestEndTick
    SetMainWindowTestOpacity(true)
    ArmOverlayCancelEsc()
    SetTimer(UpdateSkillHudTimer, 33)
}

UpdateSkillHudTimer(*) {
    global skillHudEnabled, skillHudSlots, skillHudEndTick, skillHudStartTick, skillHudWasReady, skillHudNotReadyStreak, skillHudReadyStreak, skillHudLastSfxTick, skillHudGuis, skillHudTxtCtrls, skillHudLastRenderKey,
        skillHudSize, skillHudDragMode, skillHudDraggingSlot, skillHudTestSlot, skillHudTestEndTick, mainWv
    static curInterval := 80
    if (skillHudDragMode && GetKeyState("Esc", "P")) {
        AhkToggleSkillHudDrag(mainWv)
        return
    }
    isTestActive := (skillHudTestSlot > 0 && A_TickCount < skillHudTestEndTick)
    if (skillHudTestSlot > 0 && !isTestActive) {
        skillHudTestSlot := 0
        skillHudTestEndTick := 0
        SetMainWindowTestOpacity(false)
        DisarmOverlayCancelEsc()
    }
    if ((!skillHudEnabled && !skillHudDragMode && !isTestActive) || !IsObject(skillHudSlots) || (!skillHudDragMode && !isTestActive && (IsLoadingScreenActive() || !WinActive("ahk_group PoEGames")))) {
        HideSkillHudOverlays()
        if (curInterval != 300) {
            curInterval := 300
            SetTimer(UpdateSkillHudTimer, 300)
        }
        return
    }
    CoordMode("Pixel", "Screen")
    dpiScale := A_ScreenDPI / 96.0
    if (dpiScale < 1)
        dpiScale := 1.0
    sz := Round(skillHudSize * dpiScale)
    nowTick := A_TickCount
    anyAnimating := false
    exStyle := skillHudDragMode ? "" : "+E0x20 +E0x08000000"
    loop 3 {
        idx := A_Index
        if (skillHudDraggingSlot = idx)
            continue
        if (idx > skillHudSlots.Length || (!skillHudSlots[idx].enabled && !(isTestActive && skillHudTestSlot = idx))) {
            skillHudLastRenderKey[idx] := ""
            try {
                if (IsObject(skillHudGuis[idx]))
                    skillHudGuis[idx].Hide()
            }
            continue
        }
        sl := skillHudSlots[idx]
        hx := sl.hudX, hy := sl.hudY
        ClampOverlayPos(&hx, &hy, sz, sz)
        sl.hudX := hx, sl.hudY := hy
        isSlotTesting := (isTestActive && skillHudTestSlot = idx)
        slotSec := IsNumber(sl.sec) ? (sl.sec + 0.0) : 0.0
        durSec := isSlotTesting ? (slotSec > 0 ? 3.5 : 0.0) : slotSec
        hasAnchor := (sl.x > 0 && sl.y > 0 && sl.c != "")
        trigMode := sl.HasOwnProp("anchorTrigger") ? sl.anchorTrigger : "cooldown"
        isReady := true
        if (isSlotTesting) {
            isReady := (trigMode = "ready")
            remMs := (!isReady && durSec > 0) ? Max(0, skillHudTestEndTick - nowTick) : 0
        }
        else {
            if (hasAnchor) {
                curC := PixelGetColor(sl.x, sl.y)
                rawReady := IsColorWithinTolerance(curC, sl.c, 20)
                if (rawReady) {
                    skillHudReadyStreak[idx] += 1
                    skillHudNotReadyStreak[idx] := 0
                }
                else {
                    skillHudNotReadyStreak[idx] += 1
                    skillHudReadyStreak[idx] := 0
                }
                isReady := skillHudWasReady[idx]
                if (skillHudWasReady[idx] && skillHudNotReadyStreak[idx] >= 2)
                    isReady := false
                else if (!skillHudWasReady[idx] && skillHudReadyStreak[idx] >= 2)
                    isReady := true

                sfxPath := sl.HasOwnProp("sfx") ? sl.sfx : ""
                sfxVol := sl.HasOwnProp("vol") ? sl.vol : 70
                if (skillHudWasReady[idx] && !isReady) {
                    if (durSec > 0) {
                        skillHudStartTick[idx] := nowTick
                        skillHudEndTick[idx] := nowTick + Round(durSec * 1000)
                    }
                    if (trigMode = "cooldown" && sfxPath != "" && (nowTick - skillHudLastSfxTick[idx] >= 400)) {
                        skillHudLastSfxTick[idx] := nowTick
                        PlaySfxAudio(sfxPath, sfxVol)
                    }
                }
                else if (!skillHudWasReady[idx] && isReady) {
                    if (trigMode = "ready" && sfxPath != "" && (nowTick - skillHudLastSfxTick[idx] >= 400)) {
                        skillHudLastSfxTick[idx] := nowTick
                        PlaySfxAudio(sfxPath, sfxVol)
                    }
                    skillHudEndTick[idx] := 0
                }
                else if (isReady) {
                    skillHudEndTick[idx] := 0
                }
                skillHudWasReady[idx] := isReady
            }
            remMs := (!isReady && skillHudEndTick[idx] > nowTick) ? (skillHudEndTick[idx] - nowTick) : 0
        }
        remSec := remMs / 1000.0

        ; Auto-hide when idle: only show during drag mode, test preview, or matching active-detected anchor state
        shouldShow := skillHudDragMode || isSlotTesting || (hasAnchor && ((trigMode = "ready") ? isReady : !isReady))
        if (!shouldShow) {
            skillHudLastRenderKey[idx] := ""
            try {
                if (IsObject(skillHudGuis[idx]))
                    skillHudGuis[idx].Hide()
            }
            continue
        }

        if (sl.style = "png" && ResolveSkillHudImagePath(sl.png) != "") {
            entry := GetScaledPngBitmap(sl.png, sl.pngScale, skillHudDragMode, sl.tint)
            if (IsObject(entry)) {
                needCreatePng := (!IsObject(skillHudGuis[idx]) || skillHudTxtCtrls[idx] != "PNG_LAYERED")
                if (needCreatePng) {
                    try {
                        if (IsObject(skillHudGuis[idx]))
                            skillHudGuis[idx].Destroy()
                    }
                    g := Gui("+AlwaysOnTop -Caption +ToolWindow -DPIScale " . exStyle . " +E0x80000")
                    g.Show("x" . sl.hudX . " y" . sl.hudY . " w" . entry.w . " h" . entry.h . " NoActivate")
                    skillHudGuis[idx] := g
                    skillHudTxtCtrls[idx] := "PNG_LAYERED"
                    skillHudLastRenderKey[idx] := ""
                }
                alpha := 245
                useHbm := entry.hbm
                isStaticPng := false
                if (skillHudDragMode) {
                    anyAnimating := true
                    alpha := 235
                    demoRatio := 1.0 - (Mod(nowTick, 2500) / 2500.0)
                    useHbm := RenderPngTopDownFade(entry, demoRatio, true)
                }
                else if (remSec > 0 && durSec > 0) {
                    anyAnimating := true
                    useHbm := RenderPngTopDownFade(entry, remSec / durSec)
                }
                else {
                    isStaticPng := true
                    if (!isReady)
                        alpha := 95
                }
                pngKey := isStaticPng ? ("PNG|" . sl.png . "|" . sl.pngScale . "|" . sl.tint . "|" . alpha . "|" . sl.hudX . "|" . sl.hudY . "|" . entry.w . "|" . entry.h) : ""
                if (isStaticPng && !needCreatePng && skillHudLastRenderKey[idx] = pngKey)
                    continue
                if (!needCreatePng && !skillHudDragMode)
                    skillHudGuis[idx].Show("x" . sl.hudX . " y" . sl.hudY . " w" . entry.w . " h" . entry.h . " NoActivate")
                hdcScreen := DllCall("GetDC", "Ptr", 0, "Ptr")
                hdcMem := DllCall("CreateCompatibleDC", "Ptr", hdcScreen, "Ptr")
                hOld := DllCall("SelectObject", "Ptr", hdcMem, "Ptr", useHbm, "Ptr")
                ptDst := Buffer(8, 0), NumPut("Int", sl.hudX, "Int", sl.hudY, ptDst, 0)
                szBuf := Buffer(8, 0), NumPut("Int", entry.w, "Int", entry.h, szBuf, 0)
                ptSrc := Buffer(8, 0)
                blend := (alpha << 16) | (1 << 24)
                DllCall("UpdateLayeredWindow", "Ptr", skillHudGuis[idx].Hwnd, "Ptr", hdcScreen, "Ptr", ptDst, "Ptr",
                    szBuf, "Ptr", hdcMem, "Ptr", ptSrc, "UInt", 0, "UInt*", blend, "UInt", 2)
                DllCall("SelectObject", "Ptr", hdcMem, "Ptr", hOld)
                DllCall("DeleteDC", "Ptr", hdcMem)
                DllCall("ReleaseDC", "Ptr", 0, "Ptr", hdcScreen)
                skillHudLastRenderKey[idx] := pngKey
                continue
            }
        }

        bgCol := "0F291E", fgCol := "6EE7B7"
        dispTxt := "#" . idx
        if (skillHudDragMode) {
            bgCol := "1E293B", fgCol := "FCD34D"
            dispTxt := "拖曳 #" . idx
        }
        else if (remSec > 0) {
            bgCol := "0F172A", fgCol := "38BDF8"
            dispTxt := Format("{:.1f}s", remSec)
        }
        else if (!isReady) {
            bgCol := "2A1215", fgCol := "FCA5A5"
            dispTxt := dispTxt . " ⏳"
        }
        else {
            dispTxt := dispTxt . " ✓"
        }
        tileKey := "TILE|" . bgCol . "|" . fgCol . "|" . dispTxt . "|" . sz . "|" . sl.hudX . "|" . sl.hudY . "|" . (skillHudDragMode ? 1 : 0)
        if (!IsObject(skillHudGuis[idx]) || skillHudTxtCtrls[idx] = "PNG_LAYERED" || !IsObject(skillHudTxtCtrls[idx])) {
            try {
                if (IsObject(skillHudGuis[idx]))
                    skillHudGuis[idx].Destroy()
            }
            g := Gui("+AlwaysOnTop -Caption +ToolWindow -DPIScale " . exStyle)
            g.MarginX := 0, g.MarginY := 0
            g.SetFont("s10.5 Bold c" . fgCol, "Microsoft JhengHei")
            tc := g.Add("Text", "x0 y0 w" . sz . " h" . sz . " Center +0x200 +0x100", dispTxt)
            g.BackColor := bgCol
            g.Show("x" . sl.hudX . " y" . sl.hudY . " w" . sz . " h" . sz . " NoActivate")
            r := Round(10 * dpiScale)
            WinSetRegion("0-0 W" . sz . " H" . sz . " R" . r . "-" . r, "ahk_id " . g.Hwnd)
            WinSetTransparent(232, "ahk_id " . g.Hwnd)
            skillHudGuis[idx] := g
            skillHudTxtCtrls[idx] := tc
            skillHudLastRenderKey[idx] := tileKey
        }
        else if (skillHudLastRenderKey[idx] != tileKey) {
            skillHudGuis[idx].BackColor := bgCol
            skillHudTxtCtrls[idx].SetFont("s10.5 Bold c" . fgCol, "Microsoft JhengHei")
            skillHudTxtCtrls[idx].Move(0, 0, sz, sz)
            skillHudTxtCtrls[idx].Text := dispTxt
            if (!skillHudDragMode)
                skillHudGuis[idx].Show("x" . sl.hudX . " y" . sl.hudY . " w" . sz . " h" . sz . " NoActivate")
            r := Round(10 * dpiScale)
            WinSetRegion("0-0 W" . sz . " H" . sz . " R" . r . "-" . r, "ahk_id " . skillHudGuis[idx].Hwnd)
            WinSetTransparent(232, "ahk_id " . skillHudGuis[idx].Hwnd)
            skillHudLastRenderKey[idx] := tileKey
        }
    }
    wantInterval := anyAnimating ? 33 : 100
    if (wantInterval != curInterval) {
        curInterval := wantInterval
        SetTimer(UpdateSkillHudTimer, wantInterval)
    }
}

SumDamageRangesAvg(textVal) {
    avg := 0.0
    pos := 1
    while (pos := RegExMatch(textVal, "i)(\d+)\s*(?:到|至|-|~|to)\s*(\d+)", &m, pos)) {
        avg += (m[1] + m[2]) / 2.0
        pos += m.Len
    }
    return avg
}

AnalyzeItemQuickSummary(itemText) {
    info := ParsePoEItemInfo(itemText)
    normalized := StrReplace(itemText, "`r", "")
    t1Count := 0
    t2Count := 0
    pos := 1
    while (pos := RegExMatch(normalized, "i)\((?:Tier|階級|階層)\s*[:：]\s*(\d+)\)", &tm, pos)) {
        tNum := tm[1] + 0
        if (tNum = 1)
            t1Count++
        else if (tNum = 2)
            t2Count++
        pos += tm.Len
    }

    ; 武器 DPS 計算（僅解析物品等級前的屬性段落，支援 PoE 1 "-" 與 PoE 2 "到"）
    pDmgAvg := 0.0
    eDmgAvg := 0.0
    cDmgAvg := 0.0
    aps := 0.0
    ilvlPos := RegExMatch(normalized, "im)^(?:物品等級|Item Level)\s*[:：]")
    propsSection := ilvlPos ? SubStr(normalized, 1, ilvlPos - 1) : normalized
    loop parse, propsSection, "`n" {
        lineTxt := Trim(A_LoopField, " `t")
        if (RegExMatch(lineTxt, "i)^(?:Physical Damage|物理傷害)\s*[:：]\s*(.+)$", &pm))
            pDmgAvg += SumDamageRangesAvg(pm[1])
        else if (RegExMatch(lineTxt,
            "i)^(?:Elemental Damage|元素傷害|Fire Damage|火焰傷害|Cold Damage|冰冷傷害|Lightning Damage|閃電傷害)\s*[:：]\s*(.+)$", &em))
            eDmgAvg += SumDamageRangesAvg(em[1])
        else if (RegExMatch(lineTxt, "i)^(?:Chaos Damage|混沌傷害)\s*[:：]\s*(.+)$", &cm))
            cDmgAvg += SumDamageRangesAvg(cm[1])
        else if (RegExMatch(lineTxt, "i)^(?:Attacks per Second|每秒攻擊次數)\s*[:：]\s*(\d+(?:\.\d+)?)", &am))
            aps := am[1] + 0.0
    }

    ; 防具 / 飾品屬性統計
    flatLife := 0
    flatES := 0
    pctES := 0
    fireRes := 0
    coldRes := 0
    lightRes := 0
    chaosRes := 0
    loop parse, info.modText, "`n", "`r" {
        ml := Trim(A_LoopField)
        if (ml = "")
            continue
        if !RegExMatch(ml, "([+-]?\d+)", &vm)
            continue
        val := Abs(vm[1] + 0)
        if (InStr(ml, "最大生命") || InStr(ml, "to maximum Life")) && !InStr(ml, "%")
            flatLife += val
        else if (InStr(ml, "最大能量護盾") || InStr(ml, "to maximum Energy Shield")) {
            if (InStr(ml, "%"))
                pctES += val
            else
                flatES += val
        }
        if (InStr(ml, "全部元素抗性") || InStr(ml, "all Elemental Resistances")) {
            fireRes += val
            coldRes += val
            lightRes += val
        }
        else {
            if (InStr(ml, "火焰抗性") || InStr(ml, "Fire") && InStr(ml, "Resistance"))
                fireRes += val
            if (InStr(ml, "冰冷抗性") || InStr(ml, "Cold") && InStr(ml, "Resistance"))
                coldRes += val
            if (InStr(ml, "閃電抗性") || InStr(ml, "Lightning") && InStr(ml, "Resistance"))
                lightRes += val
            if (InStr(ml, "混沌抗性") || InStr(ml, "Chaos") && InStr(ml, "Resistance"))
                chaosRes += val
        }
    }
    totalEleRes := fireRes + coldRes + lightRes

    titleTxt := (info.itemTitle != "") ? info.itemTitle : "物品摘要"
    out := "📋 " . titleTxt
    if (info.itemLevel > 0)
        out .= "  (iLvl " . info.itemLevel . ")"
    if (info.waystoneTier > 0)
        out .= "  [T" . info.waystoneTier . "]"

    if (aps > 0 && (pDmgAvg > 0 || eDmgAvg > 0 || cDmgAvg > 0)) {
        pDps := Round(pDmgAvg * aps, 1)
        eDps := Round(eDmgAvg * aps, 1)
        cDps := Round(cDmgAvg * aps, 1)
        totDps := Round((pDmgAvg + eDmgAvg + cDmgAvg) * aps, 1)
        dpsDetail := "pDPS: " . pDps . " / eDPS: " . eDps . (cDps > 0 ? (" / cDPS: " . cDps) : "") . " / APS: " . Round(
            aps, 2)
        out .= "`n⚔️ 總 DPS: " . totDps . "  (" . dpsDetail . ")"
    }
    if (totalEleRes > 0 || chaosRes > 0)
        out .= "`n🛡️ 總元素抗: " . totalEleRes . "% (火" . fireRes . "/冰" . coldRes . "/電" . lightRes . ")  混沌抗: " .
            chaosRes . "%"
    if (flatLife > 0 || flatES > 0 || pctES > 0)
        out .= "`n❤️ 生命 +" . flatLife . "  ｜ 能量護盾 +" . flatES . (pctES > 0 ? (" (+" . pctES . "%)") : "")
    if (info.isMap || info.isWaystone) {
        global 洗詞黑名單, PoE2黑名單
        blStr := info.isWaystone ? PoE2黑名單 : 洗詞黑名單
        blRes := (blStr != "") ? MatchCraftRules(info.modText, "", blStr, "OR") : "NOMATCH"
        out .= "`n🗺️ 詞綴數: " . info.modCount . "  ｜ 黑名單狀態: " . (blRes = "BLACKLIST" ? "🚫 命中危險詞" : "✅ 安全")
    }
    if (t1Count > 0 || t2Count > 0 || info.modCount > 0)
        out .= "`n✨ 高階詞綴: T1×" . t1Count . " / T2×" . t2Count . "  ｜ 總顯性詞數: " . info.modCount
    return out
}

;[PoE 2 專屬工作台 & 換界石/底材做裝流水線]------------------------------------------------------------------------

讀取PoE2設置(*) {
    global
    PoE2模式 := IniRead("sidtooldata.ini", "PoE2_做裝設置", "PoE2模式", "換界石加工")
    if (PoE2模式 = "" || PoE2模式 = "ERROR" || PoE2模式 = "智慧回收台" || PoE2模式 = "智慧拆解台" || PoE2模式 = "3合1重鑄台")
        PoE2模式 := "換界石加工"
    PoE2最小Tier := IniRead("sidtooldata.ini", "PoE2_做裝設置", "PoE2最小Tier", "1")
    PoE2使用點金 := IniRead("sidtooldata.ini", "PoE2_做裝設置", "PoE2使用點金", "0")
    PoE2補富豪崇高 := IniRead("sidtooldata.ini", "PoE2_做裝設置", "PoE2補富豪崇高", "0")
    PoE2點金崇高滿詞 := IniRead("sidtooldata.ini", "PoE2_做裝設置", "PoE2點金崇高滿詞", "0")
    PoE2目標詞數 := IniRead("sidtooldata.ini", "PoE2_做裝設置", "PoE2目標詞數", "4")
    PoE2使用瓦爾 := IniRead("sidtooldata.ini", "PoE2_做裝設置", "PoE2使用瓦爾", "0")
    PoE2最大次數 := IniRead("sidtooldata.ini", "PoE2_做裝設置", "PoE2最大次數", "120")
    PoE2延遲 := IniRead("sidtooldata.ini", "PoE2_做裝設置", "PoE2延遲", "120")
    PoE2匹配邏輯 := IniRead("sidtooldata.ini", "PoE2_做裝設置", "PoE2匹配邏輯", "OR")
    rawP2WL := IniRead("sidtooldata.ini", "PoE2_做裝設置", "PoE2白名單", A_Space)
    rawP2BL := IniRead("sidtooldata.ini", "PoE2_做裝設置", "PoE2黑名單", A_Space)
    PoE2白名單 := (rawP2WL = "ERROR") ? "" : StrReplace(rawP2WL, "§NL§", "`n")
    PoE2黑名單 := (rawP2BL = "ERROR") ? "" : StrReplace(rawP2BL, "§NL§", "`n")

    p2Keys := ["PoE2拆解", "PoE2重鑄鈕", "PoE2重鑄果", "PoE2蛻變", "PoE2增幅", "PoE2點金", "PoE2富豪", "PoE2崇高", "PoE2瓦爾"]
    for _, k in p2Keys {
        tmpX := IniRead("sidtooldata.ini", "PoE2_工作台定位", k . "_X", "0")
        tmpY := IniRead("sidtooldata.ini", "PoE2_工作台定位", k . "_Y", "0")
        %k%_X := (tmpX = "ERROR" || tmpX = "") ? 0 : tmpX
        %k%_Y := (tmpY = "ERROR" || tmpY = "") ? 0 : tmpY
    }
    return

}
AhkSavePoe2Config(mainWv, mode, minTier, useAlch, addRegalExalt, targetMods, useVaal, maxTries, delayMs, matchLogic, wl,
    bl, silent := 0, alchExaltFull := 0) {
    global
    PoE2模式 := mode
    PoE2最小Tier := (minTier >= 1 && minTier <= 16) ? minTier : 1
    PoE2使用點金 := (useAlch = 1 || useAlch = "1" || useAlch = "true") ? 1 : 0
    PoE2補富豪崇高 := (addRegalExalt = 1 || addRegalExalt = "1" || addRegalExalt = "true") ? 1 : 0
    PoE2點金崇高滿詞 := (alchExaltFull = 1 || alchExaltFull = "1" || alchExaltFull = "true") ? 1 : 0
    PoE2目標詞數 := (targetMods >= 2 && targetMods <= 6) ? targetMods : 4
    PoE2使用瓦爾 := (useVaal = 1 || useVaal = "1" || useVaal = "true") ? 1 : 0
    PoE2最大次數 := (maxTries > 0) ? maxTries : 120
    PoE2延遲 := (delayMs >= 40) ? delayMs : 120
    PoE2匹配邏輯 := matchLogic
    PoE2白名單 := StrReplace(wl, "`r", "")
    PoE2黑名單 := StrReplace(bl, "`r", "")

    IniWrite(PoE2模式, "sidtooldata.ini", "PoE2_做裝設置", "PoE2模式")
    IniWrite(PoE2最小Tier, "sidtooldata.ini", "PoE2_做裝設置", "PoE2最小Tier")
    IniWrite(PoE2使用點金, "sidtooldata.ini", "PoE2_做裝設置", "PoE2使用點金")
    IniWrite(PoE2補富豪崇高, "sidtooldata.ini", "PoE2_做裝設置", "PoE2補富豪崇高")
    IniWrite(PoE2點金崇高滿詞, "sidtooldata.ini", "PoE2_做裝設置", "PoE2點金崇高滿詞")
    IniWrite(PoE2目標詞數, "sidtooldata.ini", "PoE2_做裝設置", "PoE2目標詞數")
    IniWrite(PoE2使用瓦爾, "sidtooldata.ini", "PoE2_做裝設置", "PoE2使用瓦爾")
    IniWrite(PoE2最大次數, "sidtooldata.ini", "PoE2_做裝設置", "PoE2最大次數")
    IniWrite(PoE2延遲, "sidtooldata.ini", "PoE2_做裝設置", "PoE2延遲")
    IniWrite(PoE2匹配邏輯, "sidtooldata.ini", "PoE2_做裝設置", "PoE2匹配邏輯")
    IniWrite(StrReplace(PoE2白名單, "`n", "§NL§"), "sidtooldata.ini", "PoE2_做裝設置", "PoE2白名單")
    IniWrite(StrReplace(PoE2黑名單, "`n", "§NL§"), "sidtooldata.ini", "PoE2_做裝設置", "PoE2黑名單")
    if (!silent)
        ShowTip("PoE 2 工作台 / 做裝設置已儲存！ ")
}

IsPoe2CraftStopped() {
    global autoCraftStopRequested
    return (autoCraftStopRequested || GetKeyState("Esc", "P") || GetKeyState("Esc") || !IsPoE2Active())
}

CopyPoe2SlotQuick(tgtX, tgtY, useAdv := false) {
    ReleaseInputModifiers()
    MouseMove(tgtX, tgtY, 0)
    Sleep(45)
    A_Clipboard := ""
    Send("^c")
    clipOk := ClipWait(0.15)
    ReleaseInputModifiers()
    if (!clipOk || A_Clipboard = "")
        return ""
    basicText := A_Clipboard
    if (!useAdv)
        return basicText
    if (IsNormalRarityText(basicText) || RegExMatch(basicText, "im)^(?:Corrupted|已汙染|已腐化|Unidentified|未鑑定)\s*$"))
        return basicText
    A_Clipboard := ""
    Send("^!c")
    clipOk2 := ClipWait(0.22)
    ReleaseInputModifiers()
    Sleep(25)
    if (clipOk2 && A_Clipboard != "")
        return A_Clipboard
    return basicText
}

CtrlClickAt(x, y, waitMs := 80) {
    ReleaseInputModifiers()
    MouseMove(x, y, 0)
    Sleep(55)
    Send("{Ctrl down}")
    Sleep(60)
    Click("Down")
    Sleep(40)
    Click("Up")
    Sleep(60)
    Send("{Ctrl up}")
    Sleep(waitMs)
}

HK_Poe2Craft_Label(*) {
    global
    if (autoCraftActive) {
        autoCraftStopRequested := true
        ShowTip("正在停止 PoE 2 自動作業...")
        return
    }
    if (IsPoE1Active() && IsSameCraftAndPoe2Hotkey()) {
        HK_F6_Label()
        return
    }
    ExecutePoe2BenchTask(PoE2模式)
    return

}
HK_Poe2Salvage_Label(*) {
    global
    if (autoCraftActive) {
        autoCraftStopRequested := true
        ShowTip("正在停止 PoE 2 智慧回收台...")
        return
    }
    ExecutePoe2BenchTask("智慧回收台")
    return

}
HK_Poe2Reforge_Label(*) {
    global
    if (autoCraftActive) {
        autoCraftStopRequested := true
        ShowTip("正在停止 PoE 2 3合1重鑄台...")
        return
    }
    ExecutePoe2BenchTask("3合1重鑄台")
    return
}

ExecutePoe2BenchTask(taskMode) {
    global autoCraftActive, autoCraftStopRequested, craftStats, lastPoe2CraftSummary
    global 背包左上_X, 背包右下_X, 背包步長_X, 背包步長_Y
    if (!IsPoE2Active()) {
        ShowTip("⚠️ 此 PoE 2 功能僅支援在 Path of Exile 2 視窗內執行！")
        return
    }
    if (背包左上_X = "error" || 背包左上_X = "" || 背包右下_X = "error" || 背包右下_X = "" || 背包步長_X <= 0 || 背包步長_Y <= 0) {
        ShowTip("⚠️ 請先至 PoE 2「📍 座標與顏色定位」完成背包首末格定位...", 4500)
        OpenUISection("anchor")
        return
    }
    craftStats := Map()
    autoCraftActive := true
    autoCraftStopRequested := false
    UpdateStatusHud()
    ClipSaved := ClipboardAll()

    if (taskMode = "智慧回收台" || taskMode = "智慧拆解台")
        RunPoe2SalvageBench()
    else if (taskMode = "3合1重鑄台")
        RunPoe2ReforgeBench()
    else if (taskMode = "底材蛻變增幅篩選")
        RunPoe2BaseFilterCraft()
    else
        RunPoe2WaystoneCraft()

    finishTs := FormatTime(, "HH:mm:ss")
    statsPart := FormatCraftStats(craftStats)
    wasStopped := (autoCraftStopRequested || GetKeyState("Esc", "P") || GetKeyState("Esc"))
    lastPoe2CraftSummary := "[" . finishTs . "] " . taskMode . (wasStopped ? "（已停止）" : "（已結束）") . ((statsPart != "") ?
        statsPart : "（無通貨／作業紀錄）")

    A_Clipboard := ClipSaved
    ClipSaved := ""
    autoCraftActive := false
    autoCraftStopRequested := false
    UpdateStatusHud()
    OpenUISection("poe2bench")
    try {
        WebCallJS("highlightLastCraftSummary", "poe2")
    }
}

RunPoe2SalvageBench() {
    global PoE2拆解_X, PoE2拆解_Y, PoE2延遲, 掃描開始左上_X, 掃描開始左上_Y, 背包步長_X, 背包步長_Y, 清包保留Array, craftStats
    if (PoE2拆解_X <= 0 || PoE2拆解_Y <= 0) {
        ShowTip("⚠️ 請先抓取 PoE 2【回收按鈕】座標，已為您開啟「📍 座標定位」...", 4500)
        OpenUISection("anchor")
        return
    }
    delayMs := (PoE2延遲 >= 40) ? PoE2延遲 : 120
    salvaged := 0
    toolArmed := false

    loop 12 {
        colIdx := A_Index
        slotX := Round(掃描開始左上_X + (colIdx - 1) * 背包步長_X)
        loop 5 {
            if (IsPoe2CraftStopped()) {
                if (toolArmed)
                    Click("Right")
                ShowTip("🛑 已停止智慧回收（已回收 " . salvaged . " 件）", 6000)
                return
            }
            rowIdx := A_Index
            slotIdx := (colIdx - 1) * 5 + rowIdx
            if (清包保留Array[slotIdx])
                continue
            slotY := Round(掃描開始左上_Y + (rowIdx - 1) * 背包步長_Y)
            if (toolArmed) {
                Click("Right")
                Sleep(40)
                toolArmed := false
            }
            itemText := CopyPoe2SlotQuick(slotX, slotY, false)
            if (itemText = "")
                continue
            info := ParsePoEItemInfo(itemText)
            if (info.rarity = "Unique" || info.isWaystone || info.isGem || info.isCurrency || info.isFlaskOrCharm)
                continue
            if (info.socketCount > 0 || info.hasQuality) {
                MouseMove(PoE2拆解_X, PoE2拆解_Y, 0)
                Sleep(35)
                Click
                Sleep(45)
                toolArmed := true
                MouseMove(slotX, slotY, 0)
                Sleep(35)
                Click
                Sleep(delayMs)
                salvaged++
                craftStats["回收"] := salvaged
            }
        }
    }
    if (toolArmed)
        Click("Right")
    SoundBeep(750, 180)
    ShowTip("🎉 PoE 2 智慧回收完成！共回收 " . salvaged . " 件帶洞／品質裝備。", 8000)
}

RunPoe2ReforgeBench() {
    global PoE2重鑄鈕_X, PoE2重鑄鈕_Y, PoE2重鑄果_X, PoE2重鑄果_Y, PoE2延遲
    global 掃描開始左上_X, 掃描開始左上_Y, 背包步長_X, 背包步長_Y, 清包保留Array, craftStats
    if (PoE2重鑄鈕_X <= 0 || PoE2重鑄果_X <= 0) {
        ShowTip("⚠️ 請先抓取 PoE 2 重鑄台【獻祭按鈕】與【重鑄結果格】座標，已為您開啟「📍 座標定位」...", 4500)
        OpenUISection("anchor")
        return
    }
    scannedItems := 0
    skippedBad := 0
    merged := 0
    rarityOrder := ["Normal", "Magic", "Rare", "Unique"]
    rarityBuckets := Map("Normal", [], "Magic", [], "Rare", [], "Unique", [])

    loop 12 {
        colIdx := A_Index
        slotX := Round(掃描開始左上_X + (colIdx - 1) * 背包步長_X)
        ShowTip("🔍 重鑄台掃描分類中：第 " . colIdx . "/12 欄...", 3000)
        loop 5 {
            if (IsPoe2CraftStopped()) {
                ShowTip("🛑 已停止重鑄台作業（已完成 " . merged . " 次）", 5000)
                return
            }
            rowIdx := A_Index
            slotIdx := (colIdx - 1) * 5 + rowIdx
            if (清包保留Array[slotIdx])
                continue
            slotY := Round(掃描開始左上_Y + (rowIdx - 1) * 背包步長_Y)
            itemText := CopyPoe2SlotQuick(slotX, slotY, false)
            if (itemText = "")
                continue
            info := ParsePoEItemInfo(itemText)
            if (info.isCorrupted || info.isUnidentified || !rarityBuckets.Has(info.rarity)) {
                skippedBad++
                continue
            }
            scannedItems++
            rarityBuckets[info.rarity].Push({ x: slotX, y: slotY })
        }
    }

    if (scannedItems = 0 && skippedBad = 0) {
        ShowTip(BuildItemReadFailHint("重鑄台與背包"), 8000)
        return
    }

    for _, rName in rarityOrder {
        bucket := rarityBuckets[rName]
        while (bucket.Length >= 3) {
            if (IsPoe2CraftStopped()) {
                ShowTip("🛑 已停止重鑄台作業（已完成 " . merged . " 次）", 5000)
                return
            }
            ShowTip("⚒️ 重鑄台合成中（" . rName . " 3合1｜已完成 " . merged . " 次）...", 3500)
            placedInBench := 0
            batchFailed := false
            while (placedInBench < 3 && (placedInBench + bucket.Length) >= 3) {
                if (IsPoe2CraftStopped()) {
                    ShowTip("🛑 已停止重鑄台作業（已完成 " . merged . " 次）", 5000)
                    return
                }
                itemPos := bucket.RemoveAt(1)
                CtrlClickAt(itemPos.x, itemPos.y, 85)
                if (CopyPoe2SlotQuick(itemPos.x, itemPos.y, false) != "") {
                    ReleaseInputModifiers()
                    MouseMove(itemPos.x, itemPos.y, 0)
                    Sleep(65)
                    Send("{LCtrl down}")
                    Sleep(70)
                    MouseClick("Left", itemPos.x, itemPos.y, 1, 0)
                    Sleep(70)
                    Send("{LCtrl up}")
                    Sleep(110)
                    if (CopyPoe2SlotQuick(itemPos.x, itemPos.y, false) != "") {
                        if (placedInBench = 0) {
                            skippedBad++
                            continue
                        }
                        ShowTip("⚠️ 已放入 " . placedInBench . " 件但後續物品未能放入重鑄台，請手動確認重鑄台狀態！", 8000)
                        batchFailed := true
                        break
                    }
                }
                placedInBench++
            }
            if (batchFailed)
                return
            if (placedInBench < 3)
                break

            ReleaseInputModifiers()
            Sleep(120)
            MouseMove(PoE2重鑄鈕_X, PoE2重鑄鈕_Y, 0)
            Sleep(80)
            MouseClick("Left", PoE2重鑄鈕_X, PoE2重鑄鈕_Y, 1, 0, "D")
            Sleep(60)
            MouseClick("Left", PoE2重鑄鈕_X, PoE2重鑄鈕_Y, 1, 0, "U")
            loop 20 {
                if (IsPoe2CraftStopped()) {
                    ShowTip("🛑 已停止重鑄台作業（已完成 " . merged . " 次）", 5000)
                    return
                }
                Sleep(100)
            }
            CtrlClickAt(PoE2重鑄果_X, PoE2重鑄果_Y, 100)
            merged++
            craftStats["重鑄合成"] := merged
        }
    }

    leftoverCnt := 0
    for _, rName in rarityOrder
        leftoverCnt += rarityBuckets[rName].Length
    skipNote := (skippedBad > 0) ? ("（已略過不可用／未鑑定／已汙染 " . skippedBad . " 件）") : ""
    if (merged > 0) {
        SoundBeep(750, 200)
        remNote := (leftoverCnt > 0) ? ("（背包尚餘 " . leftoverCnt . " 件同稀有度不足 3 件）") : ""
        ShowTip("🎉 PoE 2 重鑄台 3 合 1 完成！共獻祭 " . merged . " 次。" . remNote . skipNote, 8000)
    }
    else {
        ShowTip("ℹ️ 背包內沒有相同稀有度滿 3 件的可重鑄物品。" . skipNote, 8000)
    }
}

RunPoe2WaystoneCraft() {
    global PoE2最小Tier, PoE2使用點金, PoE2補富豪崇高, PoE2點金崇高滿詞, PoE2目標詞數, PoE2使用瓦爾, PoE2最大次數, PoE2延遲
    global PoE2白名單, PoE2黑名單, PoE2匹配邏輯
    global PoE2蛻變_X, PoE2蛻變_Y, PoE2增幅_X, PoE2增幅_Y, PoE2點金_X, PoE2點金_Y
    global PoE2富豪_X, PoE2富豪_Y, PoE2崇高_X, PoE2崇高_Y, PoE2瓦爾_X, PoE2瓦爾_Y
    global 掃描開始左上_X, 掃描開始左上_Y, 背包步長_X, 背包步長_Y, 清包保留Array, craftStats

    delayMs := (PoE2延遲 >= 40) ? PoE2延遲 : 120
    alchExaltFull := (PoE2點金崇高滿詞 = 1 || PoE2點金崇高滿詞 = "1" || PoE2點金崇高滿詞 = "true")
    useAlch := alchExaltFull || (PoE2使用點金 = 1 || PoE2使用點金 = "1" || PoE2使用點金 = "true")
    addRegal := (!alchExaltFull) && (PoE2補富豪崇高 = 1 || PoE2補富豪崇高 = "1" || PoE2補富豪崇高 = "true")
    targetModGoal := alchExaltFull ? 6 : PoE2目標詞數
    useVaal := (PoE2使用瓦爾 = 1 || PoE2使用瓦爾 = "1" || PoE2使用瓦爾 = "true")
    if (useAlch && PoE2點金_X <= 0) {
        ShowTip("⚠️ 已選擇使用點金石，請先設定【點金石】座標，已為您開啟設定頁...", 4500)
        OpenUISection("poe2bench")
        return
    }
    if (!useAlch && (PoE2蛻變_X <= 0 || PoE2增幅_X <= 0)) {
        ShowTip("⚠️ 請先設定 PoE 2【蛻變石】與【增幅石】座標，已為您開啟設定頁...", 4500)
        OpenUISection("poe2bench")
        return
    }
    if (alchExaltFull && PoE2崇高_X <= 0) {
        ShowTip("⚠️ 已勾選「點金＋崇高滿詞」，請先設定【崇高石】座標，已為您開啟設定頁...", 4500)
        OpenUISection("poe2bench")
        return
    }
    if (addRegal && (PoE2富豪_X <= 0 || PoE2崇高_X <= 0)) {
        ShowTip("⚠️ 已勾選自動補富豪／崇高，請先設定【富豪石】與【崇高石】座標，已為您開啟設定頁...", 4500)
        OpenUISection("poe2bench")
        return
    }
    if (useVaal && PoE2瓦爾_X <= 0) {
        ShowTip("⚠️ 已勾選達標後點瓦爾，請先設定【瓦爾寶珠】座標，已為您開啟設定頁...", 4500)
        OpenUISection("poe2bench")
        return
    }

    scannedItems := 0
    foundWaystones := 0
    doneCnt := 0
    blCnt := 0
    lowTierCnt := 0
    corruptedCnt := 0
    unidCnt := 0
    wlMissCnt := 0
    totalOps := 0
    maxOps := (PoE2最大次數 + 0 > 0) ? (PoE2最大次數 + 0) : 120
    minTierReq := (PoE2最小Tier + 0 >= 1) ? (PoE2最小Tier + 0) : 1
    sampleDiag := ""

    loop 12 {
        colIdx := A_Index
        slotX := Round(掃描開始左上_X + (colIdx - 1) * 背包步長_X)
        ShowTip("🪨 換界石加工掃描中：第 " . colIdx . "/12 欄（已找到 " . foundWaystones . " 張 / 達標 " . doneCnt . " 張）", 3000)
        loop 5 {
            rowIdx := A_Index
            slotIdx := (colIdx - 1) * 5 + rowIdx
            if (清包保留Array[slotIdx])
                continue
            slotY := Round(掃描開始左上_Y + (rowIdx - 1) * 背包步長_Y)
            prevItemText := ""
            didCraftAction := false
            loop 10 {
                if (IsPoe2CraftStopped() || totalOps >= maxOps) {
                    ShowTip("🛑 已停止換界石加工（完成 " . doneCnt . " / 黑名單 " . blCnt . "）" . FormatCraftStats(craftStats), 8000)
                    return
                }
                itemText := CopyPoe2SlotQuick(slotX, slotY, A_Index > 1)
                if (itemText = "")
                    break
                if (didCraftAction && itemText = prevItemText) {
                    ShowTip("⚠️ 換界石內容未變化（通貨可能已用盡或座標未對準），已安全停止。" . FormatCraftStats(craftStats), 8000)
                    return
                }
                prevItemText := itemText
                didCraftAction := false

                info := ParsePoEItemInfo(itemText)
                if (A_Index = 1) {
                    scannedItems++
                    if (sampleDiag = "")
                        sampleDiag := info.rawItemClass . "/" . info.rawRarity . "(WS=" . info.isWaystone . ",T=" .
                            info.waystoneTier . ")"
                    if (!info.isWaystone)
                        break
                    foundWaystones++
                    if (info.isCorrupted) {
                        corruptedCnt++
                        Sleep(25)
                        break
                    }
                    if (info.isUnidentified) {
                        unidCnt++
                        Sleep(25)
                        break
                    }
                    if (info.waystoneTier < minTierReq) {
                        lowTierCnt++
                        Sleep(25)
                        break
                    }
                    if (info.rarity != "Normal" && !(useAlch && info.rarity = "Magic")) {
                        advText := CopyPoe2SlotQuick(slotX, slotY, true)
                        if (advText != "") {
                            itemText := advText
                            prevItemText := itemText
                            info := ParsePoEItemInfo(itemText)
                        }
                    }
                }
                else if (!info.isWaystone || info.isCorrupted)
                    break

                if (info.rarity = "Normal" || (useAlch && info.rarity = "Magic")) {
                    if (useAlch)
                        UseCurrencyOnTarget(PoE2點金_X, PoE2點金_Y, slotX, slotY, delayMs, "點金")
                    else
                        UseCurrencyOnTarget(PoE2蛻變_X, PoE2蛻變_Y, slotX, slotY, delayMs, "蛻變")
                    didCraftAction := true
                    totalOps++
                    continue
                }

                if (PoE2黑名單 != "" && MatchCraftRules(info.modText, "", PoE2黑名單, "OR") = "BLACKLIST") {
                    blCnt++
                    break
                }
                if (info.rarity = "Magic" && info.modCount < 2 && PoE2增幅_X > 0) {
                    UseCurrencyOnTarget(PoE2增幅_X, PoE2增幅_Y, slotX, slotY, delayMs, "增幅")
                    didCraftAction := true
                    totalOps++
                    continue
                }
                if ((addRegal || alchExaltFull) && info.modCount < targetModGoal) {
                    if (addRegal && info.rarity = "Magic" && PoE2富豪_X > 0) {
                        UseCurrencyOnTarget(PoE2富豪_X, PoE2富豪_Y, slotX, slotY, delayMs, "富豪")
                        didCraftAction := true
                        totalOps++
                        continue
                    }
                    if (info.rarity = "Rare" && PoE2崇高_X > 0) {
                        UseCurrencyOnTarget(PoE2崇高_X, PoE2崇高_Y, slotX, slotY, delayMs, "崇高")
                        didCraftAction := true
                        totalOps++
                        continue
                    }
                }
                wlOk := (PoE2白名單 = "" || MatchCraftRules(info.modText, PoE2白名單, PoE2黑名單, PoE2匹配邏輯) = "MATCH")
                if (wlOk) {
                    if (useVaal && PoE2瓦爾_X > 0) {
                        UseCurrencyOnTarget(PoE2瓦爾_X, PoE2瓦爾_Y, slotX, slotY, delayMs, "瓦爾")
                        totalOps++
                    }
                    doneCnt++
                }
                else {
                    wlMissCnt++
                }
                break
            }
        }
    }
    if (scannedItems = 0) {
        ShowTip(BuildItemReadFailHint("倉庫／背包換界石"), 8000)
        return
    }
    if (foundWaystones = 0) {
        ShowTip("ℹ️ 已掃描 " . scannedItems . " 件物品，未發現可加工的換界石（樣本：" . sampleDiag . "）。", 9000)
        return
    }
    if (doneCnt > 0)
        SoundBeep(750, 200)
    ShowTip("🎉 換界石加工完成！達標 " . doneCnt . " / 黑名單 " . blCnt . " / 低階 " . lowTierCnt . " / 腐化 " . corruptedCnt .
        " / 未達白名單 " . wlMissCnt . FormatCraftStats(craftStats), 8000)
}

RunPoe2BaseFilterCraft() {
    global PoE2延遲, PoE2白名單, PoE2黑名單, PoE2匹配邏輯, PoE2蛻變_X, PoE2蛻變_Y, PoE2增幅_X, PoE2增幅_Y
    global 掃描開始左上_X, 掃描開始左上_Y, 背包步長_X, 背包步長_Y, 清包保留Array, craftStats
    if (PoE2蛻變_X <= 0) {
        ShowTip("⚠️ 請先抓取 PoE 2【蛻變石】座標，已為您開啟設定頁...", 4500)
        OpenUISection("poe2bench")
        return
    }
    hasWhitelist := (Trim(PoE2白名單, " `t`r`n") != "")
    hasBlacklist := (Trim(PoE2黑名單, " `t`r`n") != "")
    delayMs := (PoE2延遲 >= 40) ? PoE2延遲 : 120
    scannedItems := 0
    checked := 0
    craftedCnt := 0
    seenMagicText := Map()

    loop 12 {
        colIdx := A_Index
        slotX := Round(掃描開始左上_X + (colIdx - 1) * 背包步長_X)
        ShowTip("🔍 底材蛻變增幅" . (hasWhitelist ? "篩選" : "流水線") . "中：第 " . colIdx . "/12 欄（已檢查 " . checked . " 件 / 加工 " .
        craftedCnt . " 件）", 3000)
        loop 5 {
            rowIdx := A_Index
            slotIdx := (colIdx - 1) * 5 + rowIdx
            if (清包保留Array[slotIdx])
                continue
            slotY := Round(掃描開始左上_Y + (rowIdx - 1) * 背包步長_Y)
            augTried := false
            prevItemText := ""
            didCraftAction := false
            lastAction := ""
            slotCrafted := false
            loop 4 {
                if (IsPoe2CraftStopped()) {
                    ShowTip("🛑 已停止底材作業（檢查 " . checked . " / 加工 " . craftedCnt . "）" . FormatCraftStats(craftStats),
                    8000)
                    return
                }
                itemText := CopyPoe2SlotQuick(slotX, slotY, true)
                if (itemText = "")
                    break
                if (didCraftAction && itemText = prevItemText) {
                    if (lastAction = "AUG") {
                        augTried := true
                        didCraftAction := false
                        seenMagicText[itemText] := 1
                        if (slotCrafted)
                            craftedCnt++
                        break
                    }
                    ShowTip("⚠️ 底材內容未變化（蛻變石可能已用盡或座標未對準），已安全停止。" . FormatCraftStats(craftStats), 8000)
                    return
                }
                prevItemText := itemText
                didCraftAction := false

                info := ParsePoEItemInfo(itemText)
                if (A_Index = 1) {
                    scannedItems++
                    if (info.rarity = "Magic" && seenMagicText.Has(itemText))
                        break
                }
                if (info.rarity = "" || info.rarity = "Unique" || info.rarity = "Rare" || info.isCorrupted || info.isUnidentified ||
                    info.isWaystone || info.isGem || info.isCurrency || info.isFlaskOrCharm)
                    break

                if (A_Index = 1)
                    checked++
                if (info.rarity = "Normal") {
                    UseCurrencyOnTarget(PoE2蛻變_X, PoE2蛻變_Y, slotX, slotY, delayMs, "蛻變")
                    didCraftAction := true
                    lastAction := "TRANS"
                    slotCrafted := true
                    continue
                }
                if (hasBlacklist && MatchCraftRules(info.modText, "", PoE2黑名單, "OR") = "BLACKLIST") {
                    seenMagicText[itemText] := 1
                    if (slotCrafted)
                        craftedCnt++
                    break
                }
                if (hasWhitelist && MatchCraftRules(info.modText, PoE2白名單, PoE2黑名單, PoE2匹配邏輯, &matchedRule) = "MATCH") {
                    SoundBeep(750, 250)
                    MouseMove(slotX, slotY, 0)
                    ShowTip("🎉 底材命中白名單【" . matchedRule . "】！位置：第 " . colIdx . " 欄 第 " . rowIdx . " 列" .
                        FormatCraftStats(craftStats), 8000)
                    return
                }
                if (info.modCount < 2 && !augTried && PoE2增幅_X > 0) {
                    augTried := true
                    UseCurrencyOnTarget(PoE2增幅_X, PoE2增幅_Y, slotX, slotY, delayMs, "增幅")
                    didCraftAction := true
                    lastAction := "AUG"
                    slotCrafted := true
                    continue
                }
                seenMagicText[itemText] := 1
                if (slotCrafted)
                    craftedCnt++
                break
            }
        }
    }
    if (scannedItems = 0) {
        ShowTip(BuildItemReadFailHint("倉庫／背包底材"), 8000)
        return
    }
    if (checked = 0) {
        ShowTip("ℹ️ 已掃描 " . scannedItems . " 件物品，未發現可製作的白／藍裝備底材。", 8000)
        return
    }
    augNote := (PoE2增幅_X <= 0) ? "（未設定增幅石座標，僅執行蛻變）" : ""
    if (!hasWhitelist) {
        if (craftedCnt > 0)
            SoundBeep(750, 180)
        ShowTip("🎉 底材蛻變＋增幅流水線完成！共檢查 " . checked . " 件，已加工 " . craftedCnt . " 件。" . augNote . FormatCraftStats(
            craftStats), 8000)
        return
    }
    ShowTip("ℹ️ 背包底材篩選完畢（共檢查 " . checked . " 件，未發現新達標裝備）。" . augNote . FormatCraftStats(craftStats), 8000)
}

AhkDryRunCraftRules(mainWv, scopeMode) {
    global autoCraftActive, autoCraftStopRequested
    global 洗詞範圍, 洗詞白名單, 洗詞黑名單, 洗詞匹配邏輯, 洗詞目標_X, 洗詞目標_Y, lastPoe1CraftSummary
    global PoE2模式, PoE2最小Tier, PoE2白名單, PoE2黑名單, PoE2匹配邏輯, lastPoe2CraftSummary
    global 背包左上_X, 背包右下_X, 掃描開始左上_X, 掃描開始左上_Y, 背包步長_X, 背包步長_Y, 清包保留Array

    if (scopeMode = "poe1") {
        if (洗詞範圍 = "單一目標格" && (洗詞目標_X <= 0 || 洗詞目標_Y <= 0)) {
            ShowTip("⚠️ 請先設定【目標裝備/地圖格】座標再進行試掃！", 4500)
            OpenUISection("craft")
            return
        }
        if (洗詞範圍 = "批次洗背包地圖" && (背包左上_X = "error" || 背包左上_X = "" || 背包右下_X = "error" || 背包右下_X = "" || 背包步長_X <= 0 ||
            背包步長_Y <= 0)) {
            ShowTip("⚠️ 批次掃描需先完成背包首末格定位！", 4500)
            OpenUISection("anchor")
            return
        }
    }
    else {
        if (背包左上_X = "error" || 背包左上_X = "" || 背包右下_X = "error" || 背包右下_X = "" || 背包步長_X <= 0 || 背包步長_Y <= 0) {
            ShowTip("⚠️ 請先至 PoE 2「📍 座標定位」完成背包首末格定位再進行試掃！", 4500)
            OpenUISection("anchor")
            return
        }
    }

    mainWv.Hide()
    FocusGameForOverlay()
    Sleep(120)
    if ((scopeMode = "poe1" && !IsPoE1Active()) || (scopeMode = "poe2" && !IsPoE2Active())) {
        ShowTip("⚠️ 未偵測到對應代別的遊戲視窗在前景，無法進行規則試掃！", 4500)
        return
    }

    autoCraftActive := true
    autoCraftStopRequested := false
    UpdateStatusHud()
    ClipSaved := ClipboardAll()

    matchCnt := 0
    blCnt := 0
    missCnt := 0
    skipCnt := 0
    scannedCnt := 0
    firstMatchInfo := ""
    firstBlInfo := ""

    if (scopeMode = "poe1" && 洗詞範圍 != "批次洗背包地圖") {
        itemText := CopyPoEItemAt(洗詞目標_X, 洗詞目標_Y)
        if (itemText = "") {
            ShowTip(BuildItemReadFailHint("目標格"), 6500)
        }
        else {
            info := ParsePoEItemInfo(itemText)
            ruleRes := MatchCraftRules(info.modText, 洗詞白名單, 洗詞黑名單, 洗詞匹配邏輯, &matchedRule)
            titleTag := (info.itemTitle != "") ? info.itemTitle : "目標物品"
            if (ruleRes = "BLACKLIST")
                resTxt := "🚫 命中黑名單【" . matchedRule . "】"
            else if (ruleRes = "MATCH")
                resTxt := "🎉 命中白名單【" . matchedRule . "】"
            else
                resTxt := "ℹ️ 未達白名單"
            ShowTip("🧪 試掃完成（未消耗通貨）｜" . titleTag . " → " . resTxt, 8000)
            ts := FormatTime(, "HH:mm:ss")
            lastPoe1CraftSummary := "[" . ts . "] 規則試掃 — " . resTxt
        }
    }
    else {
        minTierReq := (PoE2最小Tier + 0 > 0) ? (PoE2最小Tier + 0) : 1
        loop 12 {
            colIdx := A_Index
            slotX := Round(掃描開始左上_X + (colIdx - 1) * 背包步長_X)
            ShowTip("🧪 規則試掃中（不點通貨）：第 " . colIdx . "/12 欄 (Esc 中止)...", 3000)
            loop 5 {
                if (autoCraftStopRequested || GetKeyState("Esc", "P") || GetKeyState("Esc"))
                    break 2
                rowIdx := A_Index
                slotIdx := (colIdx - 1) * 5 + rowIdx
                if (清包保留Array[slotIdx])
                    continue
                slotY := Round(掃描開始左上_Y + (rowIdx - 1) * 背包步長_Y)
                itemText := (scopeMode = "poe2") ? CopyPoe2SlotQuick(slotX, slotY, false) : CopyPoEItemAt(slotX, slotY)
                if (itemText = "")
                    continue
                scannedCnt++
                info := ParsePoEItemInfo(itemText)
                if (scopeMode = "poe1") {
                    if (!info.isMap || info.isCorrupted || info.isUnidentified) {
                        skipCnt++
                        continue
                    }
                    res := MatchCraftRules(info.modText, 洗詞白名單, 洗詞黑名單, 洗詞匹配邏輯, &mRule)
                }
                else {
                    if (PoE2模式 = "底材蛻變增幅篩選") {
                        if (info.rarity = "" || info.rarity = "Unique" || info.rarity = "Rare" || info.isCorrupted ||
                            info.isUnidentified || info.isWaystone || info.isGem || info.isCurrency || info.isFlaskOrCharm
                        ) {
                            skipCnt++
                            continue
                        }
                    }
                    else {
                        if (!info.isWaystone || info.isCorrupted || info.isUnidentified || info.waystoneTier <
                            minTierReq) {
                            skipCnt++
                            continue
                        }
                    }
                    res := MatchCraftRules(info.modText, PoE2白名單, PoE2黑名單, PoE2匹配邏輯, &mRule)
                }
                if (res = "BLACKLIST") {
                    blCnt++
                    if (firstBlInfo = "")
                        firstBlInfo := "第" . colIdx . "欄" . rowIdx . "列【" . mRule . "】"
                }
                else if (res = "MATCH") {
                    matchCnt++
                    if (firstMatchInfo = "")
                        firstMatchInfo := "第" . colIdx . "欄" . rowIdx . "列【" . mRule . "】"
                }
                else
                    missCnt++
            }
        }
        summaryMsg := "掃描 " . scannedCnt . " 件｜達標 " . matchCnt . " / 黑名單 " . blCnt . " / 未達標 " . missCnt . " / 略過 " .
            skipCnt
        detailNote := ""
        if (firstMatchInfo != "")
            detailNote .= "`r✅ 首個達標：" . firstMatchInfo
        if (firstBlInfo != "")
            detailNote .= "`r🚫 首個黑名單：" . firstBlInfo
        ShowTip("🧪 試掃完成（未消耗通貨）｜" . summaryMsg . detailNote, 9000)
        ts := FormatTime(, "HH:mm:ss")
        if (scopeMode = "poe1")
            lastPoe1CraftSummary := "[" . ts . "] 規則試掃 — " . summaryMsg
        else
            lastPoe2CraftSummary := "[" . ts . "] 規則試掃 — " . summaryMsg
    }

    A_Clipboard := ClipSaved
    ClipSaved := ""
    autoCraftActive := false
    autoCraftStopRequested := false
    UpdateStatusHud()
    OpenUISection("poe2bench")
    try {
        WebCallJS("highlightLastCraftSummary", "poe2")
    }
}
