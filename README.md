# Sid's Exile Super Toolbox (Open Source Edition) / Sid 流亡超級工具箱 (開源版)

[![License: AGPL v3](https://img.shields.io/badge/License-AGPL%20v3-blue.svg)](https://www.gnu.org/licenses/agpl-3.0)![GitHub Downloads (all assets, all releases)](https://img.shields.io/github/downloads/Sid-1996/Sid-Exile-Toolbox/total)

> 🌐 [**English**](#english) | [**繁體中文**](#chinese)

---

<h2 id="english">English</h2>

**Target game**: Path of Exile 1 & Path of Exile 2 (POE 1 & POE 2)  
**Language / UI**: AutoHotkey v2.0 + WebViewToo (Edge WebView2 + Bootstrap 5.3)  
**Repository (Fork)**: https://github.com/Seraveegd/Sid-Exile-Toolbox  
**License**: GNU AGPLv3 (open source, protects user freedom; derivatives must use the same license)

---

## ✨ Feature Overview

This toolbox provides a variety of auxiliary features to help players enjoy Path of Exile more easily. All features are unlocked and free of charge.

| Category | Feature | Hotkey |
|----------|---------|--------|
| General | Toggle settings panel (remembers last tab & PoE 1/2 profile) | F10 (customizable) |
|          | Item / Weapon DPS / Waystone quick inspect | F4 |
|          | Visual coordinate capture (with top banner) / screen preview overlay | F7 / UI `👁️` |
| Combat | One-key flask / cyclic flask / skill-triggered + Cooldown Guard | Space (configured via UI) |
|        | Manual logout (F1 toggle to logout mode) | F1 (Win+F1 or UI toggle) |
|        | Skill combo (with optional WASD protection for PoE 2) | Q/W/E/R/T/Mouse/Space |
|        | Cycling skills (with Hideout/Town auto-pause) | Insert |
| Inventory | One-key cleanup (auto / hold / 9-point color scan + tolerance) | F3 (Win+F3 or UI toggle) |
| Trade & Party | Quick party request (non-blocking 10s double-tap confirmation) | End (Win+End or UI toggle) |
| Mouse | Auto-click (`[Ctrl/Shift+LButton]`, wheel, etc.) | Ctrl/Shift+LButton / MButton |
| **PoE 1 Only** | Auto detonate mines | Q/W/E/R/T (configured via UI) |
|                | Tujen haggle quick buy & reroll | CapsLock + 1 / CapsLock + 2 |
|                | One-key gem swap | CapsLock + 4 |
|                | Auto crafting & socket/link/chrome rolling | F6 (Esc to stop) |
| **PoE 2 Only** | Smart Salvage Bench (sockets / quality equipment) | F5 (Esc to stop) |
|                | 3-to-1 Reforge Bench pipeline (skips unid/corrupted/unplaceable) | F8 (Esc to stop) |
|                | Waystone & normal/magic base crafting (supports Alch+Exalt full-mod) | F6 (Esc to stop) |
| System | AFK / Do-Not-Disturb / Auto-reply (custom text for all 3 modes) | F2 (Win+F2 or UI toggle) |
|        | Pause tool (restore keyboard) | F9 |
|        | Reload tool / Exit tool | F11 / F12 |
| Mode Detection | Text / game mode auto switch | Enter / Ctrl+F / paste / hold LButton (or RButton in WASD mode) |

**Advanced Settings**:
- **Tray Icon / `F10` Hotkey**: Open the resolution-aware WebViewToo UI (**automatic PoE 1 / PoE 2 profile separation** & tray quick switches)
  - Overview & Quick Switches (global preferences: WASD protection, Hideout auto-pause, dark translucent Capsule/Icon HUD, silent startup, WebView2 UI scale, unified HUD overlay positioning + collapsible feature cards & one-click master switches)
  - Hotkeys & Guides (customizable keyboard/mouse side-button hotkeys, F4 inspect, Tujen / Gem Swap / PoE 2 bench quick guides)
  - Coordinate & color anchors (**F7** capture with top translucent guide banner, smart missing-item batch capture with Tab skip, and **👁️ visual dot & label overlay preview**)
  - Inventory cleanup settings (ignore matrix, 9-point empty-bag color calibration & dry-run **👁️ scan preview**, tolerance selector, PoE 1 portal scroll refill, and **🗺️ Regex Quick Bar** with `poe.re` / `poe2.re` links)
  - Flask trigger settings (3 trigger modes + independent Cooldown Guard switch) & Skill Combo / Cycling skills (automatic Hideout/Town pause via `Client.txt`)
  - **⏳ Skill / Buff Visual & Sound HUD** (3 active F7-detected slots, ready/cooldown trigger modes, tile & WeakAuras `.tga`/`.png` top-down fade, `.ogg`/`.mp3` sound alerts, wheel zoom & drag positioning)
  - **🔔 Alerts & Reminders** (Low HP / ES pixel threshold alert with screen-edge red vignette pulse, sound alert, safe-zone mute & test preview)
  - Mouse auto-click & Auto detonate mines (**PoE 1** mines auto-hidden under PoE 2)
  - Auto crafting (**PoE 1**, **F6**) & Waystone/Base crafting (**PoE 2**, **F6**) with **🧪 dry-run rule scanner**
  - External links: [Exile Appraiser](https://github.com/Hsiung-Shao/exile-appraiser), Sid's original website, and this [Fork repository](https://github.com/Seraveegd/Sid-Exile-Toolbox)
- **Win + F1 / F2 / F3 / End**: In-game mode toggles (synced live with UI & dark capsule toast overlays)

## 📺 Tutorials

For detailed video tutorials and step-by-step image guides, visit the official website:
> **https://sid-1996.github.io/sid-automation-lab/sidexiletoolbox.html**

The website contains more in-depth information than this README, including setup walkthroughs and visual references.

## ⚠️ Disclaimer

This software is an external tool developed for educational and learning purposes. It only interacts with the game through screenshots and simulated keyboard input; it does not modify any game files or code, nor does it read game memory.

This software is for personal study and exchange only, limited to personal game accounts, and must not be used for any commercial or profit-making purposes. The development team reserves the right of final interpretation of this project. Any issues arising from the use of this software are unrelated to the project and its developers. If you find merchants using this software for paid power-leveling, that is the merchant's own behavior; this software is not authorized for power-leveling services, and any resulting issues are unrelated to this software. This software is not authorized for resale by anyone; resold software may contain malicious code that could lead to the theft of game accounts or computer data, which is unrelated to this software.

**Important reminder**: According to Grinding Gear Games' Path of Exile terms of service, the game may prohibit the use of any third-party automation tools. Using this tool carries account risk; please evaluate carefully.

### Risk Warnings

1. **Account risk**: Using this tool may result in account banning. Please understand the risks before use.
2. **Personal responsibility**: Any account issues caused by using this tool are the user's own responsibility.
3. **Compliant use**: Please ensure that you use this tool within the scope permitted by local laws.

---

## 📖 Quick Start

### 1. Requirements
- Run the compiled `Sid-Exile-Toolbox.exe` directly, **or** install [AutoHotkey v2.0](https://www.autohotkey.com/) to run `Sid-Exile-Toolbox.ahk` from source (Edge WebView2 Runtime required, built into Windows 10/11).
- This tool only supports **Path of Exile windowed mode** (fullscreen windowed or windowed)

### 2. Download and Run
Click `Code` in the top-right → `Download ZIP`, or clone with Git:

```bash
git clone https://github.com/Seraveegd/Sid-Exile-Toolbox.git
```

After extracting, launch `Sid-Exile-Toolbox.exe` (or double-click `Sid-Exile-Toolbox.ahk` with AHK v2.0 installed).

### 3. Initial Setup
1. Open the menu via **Tray Icon** or **F10** and switch/confirm **PoE 1** or **PoE 2** profile (also switches automatically when focusing the game window)
2. Go to **📍 Coordinate & Color Setup** and press **F7** to capture **Enter dialog box (1)(2)** and **Bag top-left / bottom-right**, then click **👁️ Preview** to visually verify alignment on screen
3. Configure your flasks, combos (enable WASD mode for PoE 2), and crafting/bench coordinates as needed

---

## 🔍 Anchor & Color Setup (F7)

Press **F7** (or click **📍 Capture** in UI → **📍 座標與顏色定位設置**) to capture screen positions and preview them visually via **👁️**:

| # / Group | Description |
|-----------|-------------|
| Dialog (1 & 2) | Enter dialog box (1)(2) black background (auto-detects chat/typing mode) |
| Bag (1 & 2) | Inventory top-left & bottom-right slots (builds the 5×12 grid) |
| Skill HUD / Low HP | Active F7 skill-slot detection & Low HP / ES threshold pixel |
| PoE 1 / PoE 2 Benches | Tujen Haggle, Gem Swap, PoE 1 Currency/Crafting, PoE 2 Salvage / Reforge / Waystone currencies |

Settings are stored in `sidtooldata.ini`, with automatic separate sections for **PoE 1** and **PoE 2**.

---

## 📁 File Description

| File | Purpose |
|------|---------|
| `Sid-Exile-Toolbox.ahk` | Main AutoHotkey v2.0 script |
| `Sid-Exile-Toolbox.exe` | Compiled standalone executable (bundles `ui/`, `Image/`, `Sound/`) |
| `Lib/` | Edge WebView2 bridge (`WebViewToo.ahk`, `WebView2.ahk`) & `BundledAssets.ahk` |
| `ui/` | Bootstrap 5.3 UI (`ui.html`, `ui.css`, `ui.js`, `bootstrap.min.*`) |
| `Image/` & `Sound/` | Built-in WeakAuras `.tga` textures (145) & `.ogg`/`.mp3` sound alerts (66) |
| `sidtooldata.ini` | Settings file (auto-generated) |

> ⚠️ `.ini` files are included in `.gitignore`; personal coordinate data will not be uploaded.

---

## 💬 Author's Note

In the pre-AI era, every line was hand-typed.

Changed again and again, broken then fixed—a 4,000-line script accumulated character by character.
When I ran into problems, no one could answer my questions; I could only study old forum threads on my own.
When my reasoning was wrong, I thought it through again!

Eight years.

Later, POE2 came out, and I haven't touched this for a long time.
Rather than letting it gather dust, I'd rather open-source it—
let those still playing continue to improve it.

— Sid

---

## 🙏 Acknowledgements

Original author: **Sid**  
Independently developed in full. Thank you for your continued support and love, fellow exiles.

If you like this tool, please give it a ⭐ Star and share it with other players!

---

<h2 id="chinese">繁體中文</h2>

**適用遊戲**：Path of Exile 1 & Path of Exile 2（流亡黯道 1 代 & 2 代）  
**開發語言 / 介面**：AutoHotkey v2.0 + WebViewToo（Edge WebView2 + Bootstrap 5.3）  
**專案分支 (Fork)**：https://github.com/Seraveegd/Sid-Exile-Toolbox  
**授權**：GNU AGPLv3（開源、保障使用者自由，衍生軟體需以同授權釋出）

---

## ✨ 功能總覽

本工具提供多樣化的輔助功能，協助玩家更輕鬆地遊玩《流亡黯道》。所有功能皆已解鎖，無須付費。

| 類別 | 功能 | 熱鍵 |
|------|------|------|
| 一般與設定 | 開啟／關閉設定面板（記憶上次分頁與 PoE 1/2 檔位） | F10（可自訂） |
|            | 裝備／武器 DPS／換界石一鍵數值快檢 | F4 |
|            | 座標抓取（含頂部導引橫幅） ／ 畫面圓點與標籤視覺化預覽 | F7 ／ UI `👁️` |
| 戰鬥輔助 | 僅手動一鍵 / 讀秒循環 / 施放技能觸發 + 冷卻防重按保護 | Space (於介面設定) |
|          | 手動返角 (F1 切換至返角模式) | F1 (Win+F1 或介面切換) |
|          | 技能連段（PoE 2 支援 WASD 移動保護） | Q/W/E/R/T/滑鼠/Space |
|          | 循環使用技能（進藏身處／城鎮自動暫停） | Insert |
| 背包管理 | 一鍵清包 (自動 / 按壓 / 9 點採樣掃描 + 容許度調整) | F3 (Win+F3 或介面切換) |
| 交易組隊 | 快速申請組隊 (遊戲內 10 秒雙按二次確認，不搶焦點) | End (Win+End 或介面切換) |
| 滑鼠輔助 | 滑鼠連點（預設 `[Ctrl / Shift + 左鍵]` 存倉做裝雙用） | Ctrl/Shift+左鍵 / 滾輪中鍵 |
| **PoE 1 專屬** | 自動引爆地雷 / 地雷杖 | Q/W/E/R/T (於介面設定) |
|                | 探險討價還價 (圖貞快速購買/重骰) | CapsLock + 1 / CapsLock + 2 |
|                | 一鍵快速交換寶石 | CapsLock + 4 |
|                | 自動洗詞與工匠/連結/幻色加工 | F6 (Esc 或再按停止) |
| **PoE 2 專屬** | 智慧回收台（僅回收帶洞／品質裝） | F5 (Esc 或再按停止) |
|                | 3 合 1 重鑄台（略過未鑑定／已汙染／不可放入物品，滿 3 獻祭 2 秒取回） | F8 (Esc 或再按停止) |
|                | 換界石批次加工（支援點金＋崇高滿詞）與白／藍底材篩選 | F6 (Esc 或再按停止) |
| 系統控制 | 暫離/勿擾/自動回復 (三模式均支援自訂文字) | F2 (Win+F2 或介面切換) |
|          | 暫停工具 (回復鍵盤) | F9 |
|          | 重新載入工具 / 結束工具 | F11 / F12 |
| 模式偵測 | 文字/遊戲模式自動切換 | Enter / Ctrl+F / 貼上物品 / 長按左鍵 (WASD模式含右鍵) |

**進階設定**：  
- **系統匣圖示 ／ `F10` 快捷鍵**：開啟基於 WebView2 + Bootstrap 5.3 的設定菜單（**依 PoE 1 / PoE 2 自動隔離頁面與功能**，支援系統匣右鍵快速切換）  
  - ⚙️ 總覽與快速開關（全域偏好：WASD 保護、藏身處暫停、深色半透明 HUD 圖示/膠囊模式、靜默啟動、介面縮放比例、📐 統一調整浮層位置 ＋ 全卡片可收合與一鍵總開關看板）  
  - ⌨️ 快捷鍵與說明（支援鍵盤／滑鼠側鍵錄製，F4 快檢、圖貞、換寶石與回收／重鑄操作說明）  
  - 📍 座標與顏色定位（**F7** 抓取座標並於螢幕頂部顯示半透明導引橫幅、智慧補抓未設項目與 `Tab` 略過，支援點擊 **👁️ 視覺化預覽**於畫面直接繪出圓點與標籤）  
  - 🎒 背包與清包（60 格保留矩陣、9 點空包背景色校準與 **👁️ 不點擊試掃預覽**、容許度調整、PoE 1 補充傳送卷軸，以及 **🗺️ Regex 快捷膠囊條**含 `poe.re` / `poe2.re` 連結）  
  - 🧪 藥劑觸發（三種觸發模式 ＋ 獨立「冷卻防重按保護」開關）、⚔️ 技能連段、循環與地雷輔助（支援藏身處自動暫停，**PoE 1** 地雷於 PoE 2 自動隱藏）  
  - ⏳ **技能／Buff 視覺與音效 HUD**（3 槽位 `F7` 主動偵測、可使用／冷卻雙顯示條件、方格與 WeakAuras `.tga`/`.png` 由上往下漸淡、`.ogg`/`.mp3` 提示音、滾輪縮放與拖曳定位）  
  - 🔔 **警戒與提醒**（低血量／能量護盾 `F7` 警戒點偵測、螢幕四邊紅暈脈衝閃爍、提示音效、藏身處自動靜音與 2.5 秒測試預覽）  
  - 🔮 自動洗詞（**PoE 1**）、🔧 換界石 & 做裝（**PoE 2**），內建 **🧪 不耗通貨規則乾跑試掃** 與正則即時驗證  
  - 🔗 外部連結：查價工具（[Exile Appraiser](https://github.com/Hsiung-Shao/exile-appraiser)）、Sid 原作者官方網站、本 [Fork 專案 GitHub](https://github.com/Seraveegd/Sid-Exile-Toolbox)
- **Win + F1 / F2 / F3 / End**：遊戲內快速切換對應模式（與介面及深色半透明膠囊 Toast 提示即時同步）

## 📺 教學影片與圖片

更詳細的教學影片與步驟圖解請至官方網站：
> **https://sid-1996.github.io/sid-automation-lab/sidexiletoolbox.html**

網站包含比 README 更深入的資訊，含設定教學與圖文對照。

## ⚠️ 免責聲明

本軟體是一個外部工具，專為教育和學習目的而開發。它僅通過螢幕截圖和模擬鍵盤輸入與遊戲交互，不會修改任何遊戲文件或代碼，也不會讀取遊戲記憶體。

本軟體僅供個人學習交流使用，僅限於個人遊戲帳號，不得用於任何商業或營利性目的。開發者團隊擁有本項目的最終解釋權。使用本軟體產生的所有問題與本項目及開發者團隊無關。若您發現商家使用本軟體進行代練並收費，這是商家的個人行為，本軟體不授權用於代練服務，產生的問題及後果與本軟體無關。本軟體不授權任何人進行售賣，售賣的軟體可能被加入惡意代碼，導致遊戲帳號或電腦資料被盜，與本軟體無關。

**重要提醒**：根據 Grinding Gear Games 的《Path of Exile》服務條款，遊戲可能禁止使用任何第三方自動化工具。使用此工具存在帳號風險，請謹慎評估。

### 風險警告

1. **帳號風險**：使用本工具可能導致帳號被封。請在了解風險後再使用。
2. **個人責任**：任何因使用本工具導致的帳號問題，均由使用者自行承擔。
3. **合規使用**：請確保在當地法律允許的範圍內使用本工具。

---

## 📖 快速入門

### 1. 環境需求
- 直接執行已編譯的 `Sid-Exile-Toolbox.exe`，**或**安裝 [AutoHotkey v2.0](https://www.autohotkey.com/) 以原始碼啟動 `Sid-Exile-Toolbox.ahk`（需具備 Edge WebView2 Runtime，Windows 10/11 預設內建）。
- 本工具僅支援 **Path of Exile 視窗模式**（全螢幕視窗化或視窗化）

### 2. 下載與執行
點選右上角 `Code` → `Download ZIP`，或使用 Git 克隆：

```bash
git clone https://github.com/Seraveegd/Sid-Exile-Toolbox.git
```

解壓後直接啟動 `Sid-Exile-Toolbox.exe`（或於安裝 AHK v2.0 後雙擊 `Sid-Exile-Toolbox.ahk`）即可使用。

### 3. 初始設定
1. 點擊右下角**系統匣圖示**或按 **F10** 打開設定面板（可切換或隨遊戲視窗自動對應 **PoE 1** / **PoE 2** 檔位）
2. 進入「📍 **座標與顏色定位設置**」按 **F7** 抓取 **Enter 對話框 (1)(2) 黑幕**與 **背包首末格**，並可點擊 **👁️ 預覽**在遊戲畫面上直接確認圓點與標籤是否對準
3. 依需求調整喝水、連段（PoE 2 建議開啟 WASD 保護）或工作台／洗詞座標即可開始使用

---

## 🔍 基礎座標與定位設定 (F7)

在設定面板的「📍 **座標與顏色定位設置**」按下 **📍 抓取** 後回遊戲對準位置按 **F7** 即可完成定位，並可隨時點擊 **👁️ 預覽**於畫面檢查對準狀況：

| 定位項目 | 說明 |
|----------|------|
| 對話框黑幕 (順序 1、2) | Enter 對話框一般列與開包位移列底色，用於自動切換遊戲／文字模式 |
| 背包首末格 (順序 1、2) | 背包左上第一格與右下最後一格中心點，用於計算 5×12 背包格座標 |
| 技能 HUD / 低血警戒 | `F7` 主動偵測技能格與低血／護盾警戒高度像素點 |
| PoE 1 / PoE 2 專屬座標 | 討價還價、交換寶石、自動洗詞通貨、PoE 2 智慧回收台與 3 合 1 重鑄台按鈕 |

設定自動儲存於 `sidtooldata.ini`，並依 **PoE 1** 與 **PoE 2** 自動分開存檔管理。

---

## 📁 檔案說明

| 檔案 | 用途 |
|------|------|
| `Sid-Exile-Toolbox.ahk` | 主程式腳本（AutoHotkey v2.0） |
| `Sid-Exile-Toolbox.exe` | 已編譯的獨立執行檔（內嵌打包 `ui/`、`Image/`、`Sound/`） |
| `Lib/` | Edge WebView2 介面橋接（`WebViewToo.ahk`、`WebView2.ahk`）與 `BundledAssets.ahk` |
| `ui/` | Bootstrap 5.3 設定介面（`ui.html`、`ui.css`、`ui.js`、`bootstrap.min.*`） |
| `Image/` 與 `Sound/` | 內建 WeakAuras `.tga` 材質庫（145 檔）與 `.ogg`/`.mp3` 音效庫（66 檔） |
| `sidtooldata.ini` | 設定檔（自動產生） |

> ⚠️ `.ini` 檔案已納入 `.gitignore`，不會上傳個人座標資訊。

---

## 💬 作者感言

沒有 AI 的年代，每一行都是手打的。

改了又改、壞了再修，4000 行就這樣一個字一個字積出來。
遇到問題沒有人問，只能對著 AHK 論壇的過去文檔自己研究。
想錯了，再想!

八年。

後來 POE2 出了，我也很久沒再碰它了。
與其讓它就這樣躺著，不如開源——
讓還在玩的人自己接著改。

— Sid

---

## 🙏 致謝

原創作者：**Sid**  
完全獨立開發，感謝一直以來支持與厚愛，謝謝各位流亡者們。

如果你喜歡這個工具，歡迎給顆 ⭐ Star，並分享給其他玩家！
