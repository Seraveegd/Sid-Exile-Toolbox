//讓AutoHotkey能夠讀取這個ui.js
// WebView2 / WebViewToo 橋接相容層：透過 Proxy 轉發至 hostObjects.sync，保留完整同步呼叫鏈
if (window.chrome && window.chrome.webview && window.chrome.webview.hostObjects && window.chrome.webview.hostObjects.sync) {
    try {
        window.ahk = new Proxy(function () {}, {
            get: function (_t, prop) {
                return function (...args) {
                    return window.chrome.webview.hostObjects.sync.ahk[prop](...args);
                };
            }
        });
        window.winCtrl = new Proxy(function () {}, {
            get: function (_t, prop) {
                return function (...args) {
                    return window.chrome.webview.hostObjects.sync.winCtrl[prop](...args);
                };
            }
        });
    } catch (e) {}
}

var currentUISection = 'intro';
var startupAutoHideArmed = false;
var saveToastTimer = null;

function showSaveToast(msg, isError) {
    var toast = document.getElementById('saveToast');
    if (!toast) return;
    toast.textContent = msg || '✓ 已即時自動儲存';
    toast.className = 'show' + (isError ? ' toast-error' : '');
    if (saveToastTimer) clearTimeout(saveToastTimer);
    saveToastTimer = setTimeout(function () {
        toast.className = '';
        saveToastTimer = null;
    }, isError ? 3200 : 1400);
}

function cancelStartupAutoHide() {
    if (!startupAutoHideArmed) return;
    startupAutoHideArmed = false;
    try {
        if (typeof ahk !== 'undefined') {
            ahk.AhkCancelStartupAutoHide();
        }
    } catch (e) {}
}

//顯示選單內容
function showSection(sectionId, explicitTargetId) {
    var scrollTargetId = explicitTargetId || '';
    if (sectionId === 'loop') {
        sectionId = 'combo';
        if (!scrollTargetId) scrollTargetId = 'loopCard';
    } else if (sectionId === 'mine') {
        sectionId = 'combo';
        if (!scrollTargetId) scrollTargetId = 'mine';
    }
    currentUISection = sectionId || 'intro';
    try {
        if (typeof ahk !== 'undefined') {
            ahk.AhkSetLastSection(currentUISection);
        }
    } catch (e) {}

    var items = document.querySelectorAll('.menu-item');
    for (var i = 0; i < items.length; i++) {
        items[i].className = items[i].className.replace(/\bactive\b/g, '').replace(/\s+/g, ' ').replace(/^\s+|\s+$/g, '');
    }

    var panels = document.querySelectorAll('.panel');
    for (var j = 0; j < panels.length; j++) {
        panels[j].className = panels[j].className.replace(/\bactive\b/g, '').replace(/\s+/g, ' ').replace(/^\s+|\s+$/g, '');
    }

    var targetPanel = document.getElementById(sectionId);
    if (targetPanel) {
        targetPanel.className += ' active';
    }

    for (var k = 0; k < items.length; k++) {
        var onclickAttr = items[k].getAttribute('onclick') || '';
        if (onclickAttr.indexOf("'" + sectionId + "'") !== -1 || onclickAttr.indexOf('"' + sectionId + '"') !== -1) {
            items[k].className += ' active';
        }
    }

    if (scrollTargetId) {
        var subEl = document.getElementById(scrollTargetId);
        if (subEl) {
            var parentCard = subEl.closest ? subEl.closest('.card') : null;
            if (parentCard && parentCard.classList.contains('card-collapsed')) {
                setCardCollapsed(parentCard, false, loadCardCollapseState());
            }
            if (subEl.scrollIntoView) {
                try { subEl.scrollIntoView(true); } catch (e) {}
            }
            if (subEl.className.indexOf('summary-flash') === -1) {
                subEl.className += ' summary-flash';
            }
            setTimeout(function () {
                subEl.className = subEl.className.replace(/\bsummary-flash\b/g, '').replace(/\s+/g, ' ').replace(/^\s+|\s+$/g, '');
            }, 1400);
        }
    }

    if (sectionId === 'intro' && typeof ahk !== 'undefined') {
        try {
            var jsonStr = ahk.AhkGetSettings();
            if (jsonStr) updateSystemStatusUI(JSON.parse(jsonStr));
        } catch (e) {}
    }
}

//安全取得 AHK 同步欄位值，避免 literal "null" / "undefined" 造成 UI 顯示錯誤
function safeValue(value) {
    if (value === null || value === undefined) return '';
    if (typeof value === 'string' && (value.toLowerCase() === 'null' || value.toLowerCase() === 'undefined')) return '';
    return value;
}

function escapeHtmlBasic(str) {
    return String(str === null || str === undefined ? '' : str)
        .replace(/&/g, '&amp;')
        .replace(/</g, '&lt;')
        .replace(/>/g, '&gt;');
}

var SKILL_KEY_GROUPS = [
    {
        label: '🖱️ 滑鼠按鍵',
        items: [
            { value: 'RButton', label: '滑鼠右鍵 (RButton)' },
            { value: 'MButton', label: '滑鼠中鍵 (MButton)' },
            { value: 'XButton1', label: '滑鼠側鍵 1 (XButton1)' },
            { value: 'XButton2', label: '滑鼠側鍵 2 (XButton2)' }
        ]
    },
    {
        label: '⚡ 常用技能鍵',
        items: [
            { value: 'Q', label: 'Q' },
            { value: 'W', label: 'W' },
            { value: 'E', label: 'E' },
            { value: 'R', label: 'R' },
            { value: 'T', label: 'T' },
            { value: 'D', label: 'D' },
            { value: 'F', label: 'F' },
            { value: 'S', label: 'S' },
            { value: 'Space', label: 'Space (空白鍵)' },
            { value: 'Tab', label: 'Tab' },
            { value: 'CapsLock', label: 'CapsLock' }
        ]
    },
    {
        label: '🔤 其他字母鍵 (A–Z)',
        items: (function () {
            var arr = [];
            var skip = { Q: 1, W: 1, E: 1, R: 1, T: 1, D: 1, F: 1, S: 1 };
            for (var c = 65; c <= 90; c++) {
                var ch = String.fromCharCode(c);
                if (!skip[ch]) arr.push({ value: ch, label: ch });
            }
            return arr;
        })()
    },
    {
        label: '🔢 數字鍵 (0–9)',
        items: (function () {
            var arr = [];
            for (var d = 1; d <= 9; d++) arr.push({ value: String(d), label: String(d) });
            arr.push({ value: '0', label: '0' });
            return arr;
        })()
    },
    {
        label: '🎹 功能鍵 (F1–F12)',
        items: (function () {
            var arr = [];
            for (var f = 1; f <= 12; f++) arr.push({ value: 'F' + f, label: 'F' + f });
            return arr;
        })()
    },
    {
        label: '🔢 小鍵盤 (Numpad 0–9)',
        items: (function () {
            var arr = [];
            for (var n = 0; n <= 9; n++) arr.push({ value: 'Numpad' + n, label: 'Numpad' + n });
            return arr;
        })()
    }
];

function populateSkillKeySelects() {
    var selects = document.querySelectorAll('select.skill-key-select');
    for (var i = 0; i < selects.length; i++) {
        var sel = selects[i];
        if (sel.getAttribute('data-populated') === '1') continue;
        sel.innerHTML = '';
        if (sel.getAttribute('data-allow-off') === '1') {
            var offOpt = document.createElement('option');
            offOpt.value = 'Off';
            offOpt.textContent = '⛔ Off (停用此欄)';
            sel.appendChild(offOpt);
        }
        for (var g = 0; g < SKILL_KEY_GROUPS.length; g++) {
            var grpDef = SKILL_KEY_GROUPS[g];
            var og = document.createElement('optgroup');
            og.label = grpDef.label;
            for (var k = 0; k < grpDef.items.length; k++) {
                var item = grpDef.items[k];
                var opt = document.createElement('option');
                opt.value = item.value;
                opt.textContent = item.label;
                og.appendChild(opt);
            }
            sel.appendChild(og);
        }
        sel.setAttribute('data-populated', '1');
    }
}

function normalizeSkillKeyForSelect(rawVal, allowOff) {
    var s = safeValue(rawVal).replace(/^\s+|\s+$/g, '');
    if (!s || /^off$/i.test(s) || /^error$/i.test(s)) {
        return allowOff ? 'Off' : 'Q';
    }
    var upper = s.toUpperCase();
    if (upper === 'RBUTTON') return 'RButton';
    if (upper === 'MBUTTON') return 'MButton';
    if (upper === 'XBUTTON1') return 'XButton1';
    if (upper === 'XBUTTON2') return 'XButton2';
    if (upper === 'SPACE') return 'Space';
    if (upper === 'TAB') return 'Tab';
    if (upper === 'CAPSLOCK') return 'CapsLock';
    if (/^F([1-9]|1[0-2])$/.test(upper)) return upper;
    if (/^NUMPAD[0-9]$/.test(upper)) return 'Numpad' + upper.substring(6);
    if (upper.length === 1 && /^[A-Z0-9]$/.test(upper)) return upper;
    return s;
}

function setSkillSelectValue(sel, rawVal) {
    if (!sel) return;
    if (sel.getAttribute('data-populated') !== '1') populateSkillKeySelects();
    var allowOff = (sel.getAttribute('data-allow-off') === '1');
    var norm = normalizeSkillKeyForSelect(rawVal, allowOff);
    sel.value = norm;
    if (sel.value !== norm && norm !== '') {
        var customOpt = document.createElement('option');
        customOpt.value = norm;
        customOpt.textContent = norm + ' (舊設定值)';
        sel.appendChild(customOpt);
        sel.value = norm;
    }
}

function formatSkillKeyDisplay(rawVal) {
    var norm = normalizeSkillKeyForSelect(rawVal, true);
    if (norm === 'RButton') return '滑鼠右鍵';
    if (norm === 'MButton') return '滑鼠中鍵';
    if (norm === 'XButton1') return '滑鼠側鍵1';
    if (norm === 'XButton2') return '滑鼠側鍵2';
    return norm;
}

//與AutoHotkey同步資料
function syncDataFromAHK() {
    try {
        if (typeof ahk === 'undefined') return;
        var jsonStr = ahk.AhkGetSettings();
        if (!jsonStr) return;
        var data = JSON.parse(jsonStr);

        var fieldMap = {
            flaskMode: 'flaskMode',
            enableOneKeyFlask: 'enableOneKeyFlask',
            flaskCooldownGuard: 'flaskCooldownGuard',
            mainSkill: 'mainSkill',
            skillFlasks: 'skillFlasks',
            spaceFlasks: 'spaceFlasks',
            dur1: 'dur1',
            dur2: 'dur2',
            dur3: 'dur3',
            dur4: 'dur4',
            dur5: 'dur5',
            comboStatus: 'comboStatus',
            comboKey1: 'comboKey1',
            comboDelay1: 'comboDelay1',
            comboKey2: 'comboKey2',
            comboDelay2: 'comboDelay2',
            comboKey3: 'comboKey3',
            loop1: 'loop1',
            loopT1: 'loopT1',
            loop2: 'loop2',
            loopT2: 'loopT2',
            loop3: 'loop3',
            loopT3: 'loopT3',
            clickMode: 'clickMode',
            clickSpeed: 'clickSpeed',
            clearBagMode: 'clearBagMode',
            clearBagTolerance: 'clearBagTolerance',
            clearBagRefillPortal: 'clearBagRefillPortal',
            enableStatusHud: 'enableStatusHud',
            statusHudMode: 'statusHudMode',
            uiScale: 'uiScaleSelect',
            silentStartup: 'silentStartup',
            mineMode: 'mineMode',
            mineStaffMode: 'mineStaffMode',
            mineKey: 'mineKey',
            mineDelay1: 'mineDelay1',
            smokeKey: 'smokeKey',
            mineDelay2: 'mineDelay2',
            detonateKey: 'detonateKey',
            wasdMode: 'wasdMode',
            hideoutAutoPause: 'hideoutAutoPause',
            poe2Mode: 'poe2Mode',
            poe2MinTier: 'poe2MinTier',
            poe2UseAlch: 'poe2UseAlch',
            poe2AddRegalExalt: 'poe2AddRegalExalt',
            poe2AlchExaltFull: 'poe2AlchExaltFull',
            poe2TargetMods: 'poe2TargetMods',
            poe2UseVaal: 'poe2UseVaal',
            poe2MaxTries: 'poe2MaxTries',
            poe2Delay: 'poe2Delay',
            poe2MatchLogic: 'poe2MatchLogic',
            poe2Whitelist: 'poe2Whitelist',
            poe2Blacklist: 'poe2Blacklist',
            f1Mode: 'f1ModeSelect',
            f2Mode: 'f2ModeSelect',
            autoReplyText: 'autoReplyTextInput',
            quickPartyConfirm: 'quickPartyConfirmSelect',
            craftScope: 'craftScope',
            craftMode: 'craftMode',
            craftMatchLogic: 'craftMatchLogic',
            craftUseVaal: 'craftUseVaal',
            craftMaxTries: 'craftMaxTries',
            craftDelay: 'craftDelay',
            craftWhitelist: 'craftWhitelist',
            craftBlacklist: 'craftBlacklist',
            craftTargetSockets: 'craftTargetSockets',
            craftTargetLinks: 'craftTargetLinks',
            craftColorR: 'craftColorR',
            craftColorG: 'craftColorG',
            craftColorB: 'craftColorB',
            regexName1: 'regexName1', regexPattern1: 'regexPattern1',
            regexName2: 'regexName2', regexPattern2: 'regexPattern2',
            regexName3: 'regexName3', regexPattern3: 'regexPattern3',
            regexName4: 'regexName4', regexPattern4: 'regexPattern4',
            regexName5: 'regexName5', regexPattern5: 'regexPattern5',
            regexName6: 'regexName6', regexPattern6: 'regexPattern6',
            skillHudSize: 'skillHudSize',
            skillHudEnabled: 'skillHudEnabled',
            shEnabled1: 'shEnabled1', shAnchorTrigger1: 'shAnchorTrigger1', shSec1: 'shSec1', shStyle1: 'shStyle1', shPng1: 'shPng1', shPngScale1: 'shPngScale1', shTint1: 'shTint1', shSfx1: 'shSfx1', shVol1: 'shVol1', shHudX1: 'shHudX1', shHudY1: 'shHudY1',
            shEnabled2: 'shEnabled2', shAnchorTrigger2: 'shAnchorTrigger2', shSec2: 'shSec2', shStyle2: 'shStyle2', shPng2: 'shPng2', shPngScale2: 'shPngScale2', shTint2: 'shTint2', shSfx2: 'shSfx2', shVol2: 'shVol2', shHudX2: 'shHudX2', shHudY2: 'shHudY2',
            shEnabled3: 'shEnabled3', shAnchorTrigger3: 'shAnchorTrigger3', shSec3: 'shSec3', shStyle3: 'shStyle3', shPng3: 'shPng3', shPngScale3: 'shPngScale3', shTint3: 'shTint3', shSfx3: 'shSfx3', shVol3: 'shVol3', shHudX3: 'shHudX3', shHudY3: 'shHudY3',
            lowHpAlertEnabled: 'lowHpAlertEnabled', lowHpAlertVisual: 'lowHpAlertVisual', lowHpAlertTol: 'lowHpAlertTol', lowHpSafeZoneMute: 'lowHpSafeZoneMute', lowHpAlertSfx: 'lowHpAlertSfx', lowHpAlertVol: 'lowHpAlertVol', lowHpAlertInterval: 'lowHpAlertInterval',
            globalSfxMute: 'globalSfxMute'
        };

        ensureSoundPresetsPopulated();

        Object.keys(fieldMap).forEach(function (key) {
            var el = document.getElementById(fieldMap[key]);
            if (!el) return;
            if (el.type === 'checkbox') {
                el.checked = safeValue(data[key]) === '+checked' || safeValue(data[key]) === '+Checked' || safeValue(data[key]) === '1' || safeValue(data[key]) === '開啟';
            } else if (el.tagName === 'SELECT' && el.className && el.className.indexOf('skill-key-select') !== -1) {
                setSkillSelectValue(el, data[key]);
            } else if (key === 'flaskMode') {
                var fVal = safeValue(data[key]);
                el.value = (!fVal || fVal === '無' || fVal === '純藥劑防呆') ? '僅手動一鍵喝水' : fVal;
            } else if (key === 'clearBagMode') {
                var val = safeValue(data[key]);
                el.value = (val && (val.indexOf('快搜') !== -1 || val.indexOf('翻頁') !== -1)) ? '掃描式' : val;
            } else if (key === 'clearBagTolerance') {
                var tol = safeValue(data[key]);
                el.value = (tol === '8' || tol === '14' || tol === '20') ? tol : '14';
            } else if (key === 'poe2Mode') {
                var p2Val = safeValue(data[key]);
                el.value = (!p2Val || p2Val === '智慧回收台' || p2Val === '智慧拆解台' || p2Val === '3合1重鑄台') ? '換界石加工' : p2Val;
            } else {
                el.value = safeValue(data[key]);
            }
        });

        if (data.clearBagIgnoreSlots !== undefined) {
            loadClearBagIgnoreSlots(data.clearBagIgnoreSlots);
        }
        for (var shi = 1; shi <= 3; shi++) {
            var shStEl = document.getElementById('shAnchorStatus' + shi);
            if (shStEl) {
                var sx = parseInt(data['shX' + shi], 10) || 0;
                var sy = parseInt(data['shY' + shi], 10) || 0;
                shStEl.textContent = (sx > 0 && sy > 0) ? ('✓ ' + sx + ', ' + sy) : '未定位';
                shStEl.className = (sx > 0 && sy > 0) ? 'small text-success' : 'small text-secondary';
            }
            var shTVal = safeValue(data['shTint' + shi]);
            var shColorEl = document.getElementById('shTintColor' + shi);
            if (shColorEl) {
                shColorEl.value = /^#[0-9A-Fa-f]{6}$/.test(shTVal) ? shTVal : '#ffffff';
                shColorEl.style.opacity = shTVal ? '1' : '0.45';
            }
        }
        updateSkillHudUIState();
        var lowStEl = document.getElementById('lowHpAnchorStatus');
        if (lowStEl) {
            var lx = parseInt(data.lowHpAlertX, 10) || 0;
            var ly = parseInt(data.lowHpAlertY, 10) || 0;
            lowStEl.textContent = (lx > 0 && ly > 0) ? ('✓ ' + lx + ', ' + ly) : '未定位';
            lowStEl.className = (lx > 0 && ly > 0) ? 'small text-success' : 'small text-secondary';
        }
        updateLowHpAlertUIState();
        var btnDrag = document.getElementById('btnToggleSkillHudDrag');
        if (btnDrag && data.skillHudDragMode !== undefined) {
            var isDrag = (data.skillHudDragMode === '1' || data.skillHudDragMode === 1 || data.skillHudDragMode === true);
            btnDrag.textContent = isDrag ? '🔒 鎖定並完成位置' : '🔓 拖曳調整位置';
            btnDrag.className = isDrag ? 'btn btn-warning btn-sm text-dark fw-bold' : 'btn btn-outline-warning btn-sm';
        }

        var hkFields = ['hk_F1', 'hk_F2', 'hk_F3', 'hk_F6', 'hk_F7', 'hk_OpenUI', 'hk_Space', 'hk_Insert', 'hk_End', 'hk_Inspect', 'hk_Poe2Craft', 'hk_Poe2Salvage', 'hk_Poe2Reforge', 'hk_RegexBar'];
        hkFields.forEach(function (id) {
            var el = document.getElementById(id);
            if (el && data[id]) {
                el.setAttribute('data-ahk', data[id]);
                el.value = parseAHKHotkeyToDisplay(data[id]);
            }
        });
        updateHotkeyMirrors(data);

        // 同步畫面偵測點 (5~6) 與背包定位點 (1, 2)
        [5, 6].forEach(function (c) {
            updateAnchorPoint('color', c, data['color' + c + '_X'], data['color' + c + '_Y'], data['color' + c + '_C']);
        });
        [1, 2].forEach(function (b) {
            updateAnchorPoint('bag', b, data['bag' + b + '_X'], data['bag' + b + '_Y'], data['bag' + b + '_C']);
        });

        // 同步探險討價還價定位點 (1: 確認按鈕, 2: 重骰按鈕)
        updateAnchorPoint('haggle', 1, data['haggleConfirm_X'], data['haggleConfirm_Y'], '');
        updateAnchorPoint('haggle', 2, data['haggleReroll_X'], data['haggleReroll_Y'], '');

        // 同步交換寶石定位點 (1: 裝備插槽, 2: 背包寶石) 與副手切換開關
        updateAnchorPoint('gemSwap', 1, data['gem1_X'], data['gem1_Y'], '');
        updateAnchorPoint('gemSwap', 2, data['gem2_X'], data['gem2_Y'], '');

        // 同步自動洗詞定位點 (1~11)
        [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11].forEach(function (cr) {
            updateAnchorPoint('craft', cr, data['craft' + cr + '_X'], data['craft' + cr + '_Y'], '');
        });

        // 同步 PoE 2 工作台與通貨定位點 (1, 5~12)
        [1, 5, 6, 7, 8, 9, 10, 11, 12].forEach(function (p2) {
            updateAnchorPoint('poe2Bench', p2, data['poe2b' + p2 + '_X'], data['poe2b' + p2 + '_Y'], '');
        });

        // 同步傳送卷軸定位點
        updateAnchorPoint('portalScroll', 1, data['portalScroll_X'], data['portalScroll_Y'], '');

        // 同步自動洗詞群組清單
        if (data.craftPresets !== undefined) {
            renderCraftPresets(data.craftPresets);
        }

        updateCraftUIHints();
        updatePoe2UIHints();
        updateFlaskUIState();
        updateHudModeUIState();
        updateQuickModeUIState();
        updateClearBagUIState();
        updateComboUIState();
        updateMineUIState();
        syncUiScaleUI(data);
        updateClearBagHint();
        updatePreviewAndClearButtons();
        validateAllRuleTextareas();
        var elSilent = document.getElementById('silentStartup');
        var elSilentModal = document.getElementById('silentStartupModalCheck');
        if (elSilent && elSilentModal) elSilentModal.checked = !!elSilent.checked;
        var elCraftSum = document.getElementById('craftLastSummaryText');
        if (elCraftSum) {
            elCraftSum.textContent = (data.lastPoe1CraftSummary !== undefined && data.lastPoe1CraftSummary !== '') ? data.lastPoe1CraftSummary : '尚無執行紀錄';
        }
        var elPoe2Sum = document.getElementById('poe2LastSummaryText');
        if (elPoe2Sum) {
            elPoe2Sum.textContent = (data.lastPoe2CraftSummary !== undefined && data.lastPoe2CraftSummary !== '') ? data.lastPoe2CraftSummary : '尚無執行紀錄';
        }
        setHotkeyDirty(false);

        var elGemSwap = document.getElementById('gemWeaponSwap');
        if (elGemSwap && data['gemWeaponSwap'] !== undefined) {
            elGemSwap.checked = (data['gemWeaponSwap'] === '1' || data['gemWeaponSwap'] === 1 || data['gemWeaponSwap'] === true || data['gemWeaponSwap'] === 'true');
        }

        updateSystemStatusUI(data);

    } catch (err) {
        // Log error
    }
}

var poe1OnlySections = ['craft'];
var poe2OnlySections = ['poe2bench'];

function setElementVisible(id, visible, displayVal) {
    var el = document.getElementById(id);
    if (!el) return;
    el.style.display = visible ? (displayVal || '') : 'none';
}

function updateSystemStatusUI(data) {
    lastLoopRunningFlag = !!data.loopRunning;
    var isP2 = (data.activeProfile === 'PoE2');
    var btnP1 = document.getElementById('btnProfPoE1');
    var btnP2 = document.getElementById('btnProfPoE2');
    if (btnP1 && btnP2) {
        btnP1.className = isP2 ? 'btn btn-outline-secondary' : 'btn btn-primary';
        btnP2.className = isP2 ? 'btn btn-primary' : 'btn btn-outline-secondary';
    }

    // 互斥隱藏 PoE 1 / PoE 2 專屬分頁、卡片與快捷鍵
    setElementVisible('navCraft', !isP2, 'flex');
    setElementVisible('navTagMine', !isP2, 'inline-block');
    setElementVisible('mine', !isP2, '');
    setElementVisible('masterMineWrap', !isP2, 'inline-block');
    setElementVisible('masterMineStaffWrap', !isP2, 'inline-block');
    setElementVisible('masterGemSwapWrap', !isP2, 'inline-block');
    setElementVisible('hkF6Wrap', !isP2, '');
    setElementVisible('tujenInfoCard', !isP2, '');
    setElementVisible('tujenAnchorCard', !isP2, '');
    setElementVisible('gemSwapInfoCard', !isP2, '');
    setElementVisible('gemSwapAnchorCard', !isP2, '');
    setElementVisible('clearBagPortalCard', !isP2, '');
    setElementVisible('navPoe2', isP2, 'flex');
    setElementVisible('hkPoe2CraftWrap', isP2, '');
    setElementVisible('hkPoe2SalvageWrap', isP2, '');
    setElementVisible('hkPoe2ReforgeWrap', isP2, '');
    setElementVisible('poe2BenchInfoCard', isP2, '');
    setElementVisible('poe2BenchAnchorCard', isP2, '');
    setElementVisible('flaskPoe2Notice', isP2, 'block');
    [3, 4, 5].forEach(function (idx) {
        var elHint = document.getElementById('flaskDurHint' + idx);
        if (elHint) elHint.textContent = isP2 ? ' (PoE 2 護符欄)' : '';
    });
    syncMasterSwitches();

    if ((isP2 && poe1OnlySections.indexOf(currentUISection) !== -1) || (!isP2 && poe2OnlySections.indexOf(currentUISection) !== -1)) {
        showSection('intro');
    }

    var bagScanBadge = document.getElementById('bagScanStatusBadge');
    if (bagScanBadge && data.bagScanCalibrated !== undefined) {
        var calOk = (data.bagScanCalibrated === true || data.bagScanCalibrated === 'true' || data.bagScanCalibrated === 1 || data.bagScanCalibrated === '1');
        window.isBagScanCalibrated = calOk;
        bagScanBadge.className = calOk ? 'badge bg-success-subtle text-success border border-success-subtle' : 'badge bg-warning-subtle text-warning border border-warning-subtle';
        bagScanBadge.textContent = calOk ? '✓ 已校準空背包背景色' : '⚠️ 尚未校準（掃描式必填）';
    }
    updateRegexCharCounters();
    updateAnchorHealthUI(isP2);
    updateGlobalReadinessBar();

    var modeBadge = document.getElementById('statusModeBadge');
    var adminBadge = document.getElementById('statusAdminBadge');
    var btnAdmin = document.getElementById('btnRestartAdmin');
    var summaryEl = document.getElementById('statusFeatureSummary');
    if (modeBadge) {
        var profTag = (data.activeProfile === 'PoE2') ? '[PoE 2] ' : '[PoE 1] ';
        if (data.toolMode === 'TEXT') {
            modeBadge.className = 'badge bg-warning-subtle text-warning border border-warning-subtle';
            modeBadge.textContent = '🟠 ' + profTag + '文字模式';
        } else {
            modeBadge.className = 'badge bg-success-subtle text-success border border-success-subtle';
            modeBadge.textContent = '🟢 ' + profTag + '遊戲模式';
        }
    }
    if (adminBadge && btnAdmin) {
        if (data.poeElevatedWarning && !data.isAdmin) {
            adminBadge.className = 'badge bg-danger text-white';
            adminBadge.textContent = '⚠️ 遊戲為管理員權限，功能可能被阻擋';
            btnAdmin.style.display = 'inline-block';
        } else {
            adminBadge.className = 'badge bg-success-subtle text-success border border-success-subtle';
            adminBadge.textContent = data.isAdmin ? '🛡️ 系統管理員權限' : '🛡️ 權限正常';
            btnAdmin.style.display = 'none';
        }
    }
    var logBadge = document.getElementById('statusClientLogBadge');
    if (logBadge) {
        var logPath = safeValue(data.clientLogPath);
        var zoneName = safeValue(data.clientLogZone);
        if (logPath) {
            logBadge.className = 'badge bg-success-subtle text-success border border-success-subtle';
            logBadge.title = '監聽檔案：' + logPath;
            if (zoneName) {
                logBadge.textContent = '📜 日誌已監聽｜📍 ' + zoneName + (data.safeZoneIsSafe ? ' (安全區)' : ' (戰鬥區)');
            } else {
                logBadge.textContent = '📜 日誌已監聽（等待切換區域紀錄）';
            }
        } else {
            logBadge.className = 'badge bg-warning-subtle text-warning border border-warning-subtle';
            logBadge.title = '尚未偵測到遊戲目錄下的 logs\\Client.txt，可點擊右側按鈕手動指定';
            logBadge.textContent = '📜 Client.txt：未偵測（請開啟遊戲或手動指定）';
        }
    }
    var loopBadge = document.getElementById('loopCardStateBadge');
    if (loopBadge) {
        loopBadge.className = data.loopRunning
            ? 'badge bg-success-subtle text-success border border-success-subtle ms-2'
            : 'badge bg-secondary-subtle text-secondary border border-secondary-subtle ms-2';
        loopBadge.textContent = data.loopRunning ? '● 運行中' : '⏸ 待機中';
    }
    if (summaryEl) {
        var c1 = formatSkillKeyDisplay(data.comboKey1);
        var c2 = formatSkillKeyDisplay(data.comboKey2);
        var c3 = formatSkillKeyDisplay(data.comboKey3);
        var comboTxt = (data.comboStatus === '開啟') ? ('⚔️ 連段: 開 (' + c1 + '→' + c2 + '→' + c3 + ')') : '⚔️ 連段: 關';
        var loopTxt = data.loopRunning ? '🔄 循環: 運行中' : '🔄 循環: 待機';
        var mineTxt = (data.mineMode === '開啟') ? ('💣 地雷: 開 (' + formatSkillKeyDisplay(data.detonateKey || 'D') + ')') : '💣 地雷: 關';
        var oneKeyOn = (data.enableOneKeyFlask === undefined || data.enableOneKeyFlask === '1' || data.enableOneKeyFlask === 1 || data.enableOneKeyFlask === true || data.enableOneKeyFlask === 'true');
        var guardOn = (data.flaskCooldownGuard === undefined || data.flaskCooldownGuard === '1' || data.flaskCooldownGuard === 1 || data.flaskCooldownGuard === true || data.flaskCooldownGuard === 'true');
        var fModeDisp = (!data.flaskMode || data.flaskMode === '無' || data.flaskMode === '純藥劑防呆') ? '僅手動一鍵喝水' : data.flaskMode;
        var flaskTxt = '🧪 喝水: ' + fModeDisp + (guardOn ? ' (冷卻保護)' : '') + (oneKeyOn ? '' : ' (一鍵喝水關)');
        var bagTxt = '🎒 清包: ' + (safeValue(data.clearBagMode) || '未設定');
        var wasdOn = (data.wasdMode === '1' || data.wasdMode === 1 || data.wasdMode === 'true');
        var wasdTxt = wasdOn ? '🎮 WASD保護: 開' : '🎮 WASD保護: 關';
        var shMasterOn = (data.skillHudEnabled === undefined || data.skillHudEnabled === '1' || data.skillHudEnabled === 1 || data.skillHudEnabled === true || data.skillHudEnabled === 'true');
        var shActiveCnt = 0;
        for (var shc = 1; shc <= 3; shc++) {
            var sv = data['shEnabled' + shc];
            if (sv === '1' || sv === 1 || sv === true || sv === 'true') shActiveCnt++;
        }
        var shTxt = (shMasterOn && shActiveCnt > 0) ? ('⏳ 技能HUD: 開 (' + shActiveCnt + '/3)') : '⏳ 技能HUD: 關';
        var lowHpOn = (data.lowHpAlertEnabled === '1' || data.lowHpAlertEnabled === 1 || data.lowHpAlertEnabled === true || data.lowHpAlertEnabled === 'true');
        var lowHpTxt = lowHpOn ? '🩸 低血警戒: 開' : '🩸 低血警戒: 關';
        var chips = [
            { text: comboTxt, on: (data.comboStatus === '開啟') },
            { text: loopTxt, on: !!data.loopRunning },
            { text: mineTxt, on: (data.mineMode === '開啟'), poe1Only: true },
            { text: flaskTxt, info: true },
            { text: bagTxt, info: true },
            { text: wasdTxt, on: wasdOn },
            { text: shTxt, on: (shMasterOn && shActiveCnt > 0) },
            { text: lowHpTxt, on: lowHpOn }
        ];
        var chipHtml = [];
        for (var ci = 0; ci < chips.length; ci++) {
            if (isP2 && chips[ci].poe1Only) continue;
            var cCls = 'status-chip ' + (chips[ci].info ? 'chip-info' : (chips[ci].on ? 'chip-on' : 'chip-off'));
            chipHtml.push('<span class="' + cCls + '">' + escapeHtmlBasic(chips[ci].text) + '</span>');
        }
        summaryEl.innerHTML = chipHtml.join('');
    }
}

function switchGameProfile(prof) {
    if (typeof ahk !== 'undefined') {
        if (flushPendingSaves() === false) return;
        try { ahk.AhkSwitchProfile(prof); } catch (e) {}
    }
}

function saveProfileSettings() {
    var el = document.getElementById('wasdMode');
    if (!el || typeof ahk === 'undefined') return;
    try {
        ahk.AhkSaveProfileSettings(el.checked ? 1 : 0, 1);
        showSaveToast();
    } catch (e) {}
}

function saveHideoutAutoPauseConfig() {
    var el = document.getElementById('hideoutAutoPause');
    if (!el || typeof ahk === 'undefined') return;
    try {
        ahk.AhkSaveHideoutAutoPauseConfig(el.checked ? 1 : 0);
        showSaveToast();
    } catch (e) {}
}

function restartAsAdmin() {
    if (typeof ahk !== 'undefined') {
        try { ahk.AhkRestartAsAdmin(); } catch (e) {}
    }
}

var defaultHotkeys = {
    hk_F1: '*F1',
    hk_F2: 'F2',
    hk_F3: 'F3',
    hk_F6: 'F6',
    hk_F7: '*F7',
    hk_OpenUI: '`',
    hk_Space: '~*space',
    hk_Insert: '*Insert',
    hk_End: 'End',
    hk_Inspect: 'F4',
    hk_Poe2Craft: 'F6',
    hk_Poe2Salvage: 'F5',
    hk_Poe2Reforge: 'F8',
    hk_RegexBar: '^+f'
};

function parseAHKHotkeyToDisplay(ahkStr) {
    if (!ahkStr) return '';
    var str = ahkStr.replace(/^[~*$]+/g, '');
    var mods = [];
    if (str.indexOf('#') !== -1) mods.push('Win');
    if (str.indexOf('^') !== -1) mods.push('Ctrl');
    if (str.indexOf('!') !== -1) mods.push('Alt');
    if (str.indexOf('+') !== -1) mods.push('Shift');

    var key = str.replace(/[#^!+]/g, '');
    var lowerKey = key.toLowerCase();
    if (lowerKey === 'space') key = 'Space';
    else if (lowerKey === 'pgup') key = 'PgUp';
    else if (lowerKey === 'pgdn') key = 'PgDn';
    else if (lowerKey === 'mbutton') key = '滑鼠中鍵';
    else if (lowerKey === 'xbutton1') key = '滑鼠側鍵1';
    else if (lowerKey === 'xbutton2') key = '滑鼠側鍵2';
    else if (key.length === 1 && key >= 'a' && key <= 'z') key = key.toUpperCase();

    if (mods.length > 0) {
        return mods.join(' + ') + ' + ' + key;
    }
    return key;
}

function getRawKeyNameFromEvent(e) {
    var keyCode = e.keyCode || e.which || 0;

    if (keyCode >= 48 && keyCode <= 57) {
        return String.fromCharCode(keyCode);
    }
    if (keyCode >= 65 && keyCode <= 90) {
        return String.fromCharCode(keyCode).toLowerCase();
    }
    if (keyCode >= 112 && keyCode <= 123) {
        return 'F' + (keyCode - 111);
    }
    if (keyCode >= 96 && keyCode <= 105) {
        return 'Numpad' + (keyCode - 96);
    }

    switch (keyCode) {
        case 32: return 'space';
        case 33: return 'PgUp';
        case 34: return 'PgDn';
        case 35: return 'End';
        case 36: return 'Home';
        case 37: return 'Left';
        case 38: return 'Up';
        case 39: return 'Right';
        case 40: return 'Down';
        case 45: return 'Insert';
        case 27: return 'Escape';
        case 9: return 'Tab';
        case 192: return '`';
        case 189: return '-';
        case 187: return '=';
        case 219: return '[';
        case 221: return ']';
        case 220: return '\\';
        case 186: return ';';
        case 222: return "'";
        case 188: return ',';
        case 190: return '.';
        case 191: return '/';
    }

    if (e.key && e.key.length === 1 && e.key.charCodeAt(0) >= 32) {
        return e.key.toLowerCase();
    }

    return '';
}

var isHotkeyDirtyState = false;
function setHotkeyDirty(isDirty) {
    isHotkeyDirtyState = !!isDirty;
    var badge = document.getElementById('hotkeyDirtyBadge');
    if (badge) {
        badge.className = isDirty ? 'hotkey-dirty-badge visible' : 'hotkey-dirty-badge';
    }
    var card = document.getElementById('hotkeysCard');
    if (card) {
        if (isDirty) {
            if (card.className.indexOf('hotkey-card-dirty') === -1) {
                card.className += ' hotkey-card-dirty';
            }
        } else {
            card.className = card.className.replace(/\bhotkey-card-dirty\b/g, '').replace(/\s+/g, ' ').replace(/^\s+|\s+$/g, '');
        }
    }
}

function initHotkeyRecorder() {
    var inputs = document.querySelectorAll('.hotkey-input');
    Array.prototype.forEach.call(inputs, function (input) {
        input.addEventListener('focus', function () {
            input.setAttribute('data-orig-val', input.value);
            input.setAttribute('data-orig-ahk', input.getAttribute('data-ahk') || '');
            input.setAttribute('placeholder', '請按下新按鍵 (Esc 取消)...');
        });
        input.addEventListener('blur', function () {
            input.setAttribute('placeholder', '點擊按下新按鍵');
        });
        input.addEventListener('mousedown', function (e) {
            e = e || window.event;
            var btn = e.button;
            var mouseKey = '';
            if (btn === 1) mouseKey = 'MButton';
            else if (btn === 3) mouseKey = 'XButton1';
            else if (btn === 4) mouseKey = 'XButton2';
            if (!mouseKey) return;
            if (e.preventDefault) e.preventDefault();
            if (e.stopPropagation) e.stopPropagation();

            var modifiers = [];
            if (e.ctrlKey) modifiers.push('^');
            if (e.altKey) modifiers.push('!');
            if (e.shiftKey) modifiers.push('+');
            if (e.metaKey) modifiers.push('#');

            var ahkVal = modifiers.join('') + mouseKey;
            input.value = parseAHKHotkeyToDisplay(ahkVal);
            input.setAttribute('data-ahk', ahkVal);
            setHotkeyDirty(true);
        });
        input.addEventListener('keydown', function (e) {
            e = e || window.event;
            e.preventDefault();
            e.stopPropagation();

            var key = e.key || '';
            var keyCode = e.keyCode || e.which || 0;

            // 按 Esc 取消本次錄製，還原進入焦點前的值並移開焦點
            if (key === 'Escape' || key === 'Esc' || keyCode === 27) {
                var origVal = input.getAttribute('data-orig-val');
                var origAhk = input.getAttribute('data-orig-ahk');
                if (origVal !== null) input.value = origVal;
                if (origAhk !== null) input.setAttribute('data-ahk', origAhk);
                input.blur();
                return;
            }

            // 清除按鍵
            if (key === 'Backspace' || key === 'Delete' || keyCode === 8 || keyCode === 46) {
                input.value = '';
                input.setAttribute('data-ahk', '');
                setHotkeyDirty(true);
                return;
            }

            // 忽略單獨按下修飾鍵
            if (['Control', 'Alt', 'Shift', 'Meta', 'OS'].indexOf(key) !== -1 || keyCode === 16 || keyCode === 17 || keyCode === 18 || keyCode === 91 || keyCode === 92 || keyCode === 225) {
                return;
            }

            var modifiers = [];
            if (e.ctrlKey) modifiers.push('^');
            if (e.altKey) modifiers.push('!');
            if (e.shiftKey) modifiers.push('+');
            if (e.metaKey) modifiers.push('#');

            var keyName = getRawKeyNameFromEvent(e);
            if (!keyName) return;

            var ahkVal = modifiers.join('') + keyName;
            input.value = parseAHKHotkeyToDisplay(ahkVal);
            input.setAttribute('data-ahk', ahkVal);
            setHotkeyDirty(true);
        });
    });
}

function saveCustomHotkeys() {
    if (typeof ahk === 'undefined') return false;

    var hkFields = [
        'hk_F1', 'hk_F2', 'hk_F3', 'hk_F6', 'hk_F7', 'hk_OpenUI',
        'hk_Space', 'hk_Insert', 'hk_End', 'hk_Inspect', 'hk_Poe2Craft', 'hk_Poe2Salvage', 'hk_Poe2Reforge', 'hk_RegexBar'
    ];

    var values = {};
    var counts = {};
    var keyIdsByNorm = {};
    var labelMap = {
        hk_F1: '返回角色',
        hk_F2: '暫離 / 勿擾',
        hk_F3: '清包切換',
        hk_F6: '自動洗詞',
        hk_F7: '座標與顏色抓取',
        hk_OpenUI: '開啟程式設定視窗',
        hk_Space: '一鍵喝水',
        hk_Insert: '自動循環技能',
        hk_End: '快速申請組隊',
        hk_Inspect: '裝備數值快檢',
        hk_Poe2Craft: '換界石與底材做裝',
        hk_Poe2Salvage: '智慧回收台',
        hk_Poe2Reforge: '3合1重鑄台',
        hk_RegexBar: 'Regex 搜尋膠囊條'
    };

    var conflictFound = false;

    hkFields.forEach(function (id) {
        var el = document.getElementById(id);
        var val = el ? (el.getAttribute('data-ahk') || el.value) : '';
        var normVal = val.replace(/^[~*$]+/g, '').toLowerCase();
        values[id] = val;

        if (normVal) {
            if (!counts[normVal]) {
                counts[normVal] = [labelMap[id]];
                keyIdsByNorm[normVal] = [id];
            } else {
                counts[normVal].push(labelMap[id]);
                keyIdsByNorm[normVal].push(id);
            }
        }
    });

    var conflictMsgs = [];
    var openUiNorm = (values.hk_OpenUI || '').replace(/^[~*$]+/g, '');
    if (!openUiNorm) {
        showSaveToast('⚠️ 「開啟程式設定視窗」熱鍵不可留空，請設定有效按鍵或點擊恢復預設！', true);
        return false;
    }

    var reservedMap = {
        f9: 'F9 (暫停工具)',
        f11: 'F11 (重新啟動)',
        f12: 'F12 (結束工具)'
    };
    hkFields.forEach(function (id) {
        var norm = (values[id] || '').replace(/^[~*$]+/g, '').toLowerCase();
        if (reservedMap[norm]) {
            conflictFound = true;
            conflictMsgs.push('「' + labelMap[id] + '」不可使用系統保留鍵 [' + reservedMap[norm] + ']');
        }
    });

    Object.keys(keyIdsByNorm).forEach(function (k) {
        var idsForKey = keyIdsByNorm[k];
        if (idsForKey.length > 1) {
            var poe2ExclusiveKeys = ['hk_Poe2Craft', 'hk_Poe2Salvage', 'hk_Poe2Reforge'];
            var isOnlyPoe1AndOnePoe2Key = (idsForKey.length === 2 && idsForKey.indexOf('hk_F6') !== -1 && (poe2ExclusiveKeys.indexOf(idsForKey[0]) !== -1 || poe2ExclusiveKeys.indexOf(idsForKey[1]) !== -1));
            if (!isOnlyPoe1AndOnePoe2Key) {
                conflictFound = true;
                conflictMsgs.push('「' + counts[k].join('」與「') + '」設定了重複按鍵 [' + parseAHKHotkeyToDisplay(k) + ']');
            }
        }
    });

    if (conflictFound) {
        showSaveToast('⚠️ 按鍵衝突，無法儲存：' + conflictMsgs.join('；'), true);
        return false;
    }

    ahk.AhkSaveCustomHotkeys(
        values.hk_F1, values.hk_F2, values.hk_F3,
        values.hk_Space, values.hk_Insert, values.hk_End, values.hk_F6, values.hk_OpenUI,
        values.hk_Inspect, values.hk_Poe2Craft, values.hk_Poe2Salvage, values.hk_Poe2Reforge,
        values.hk_F7, values.hk_RegexBar
    );
    setHotkeyDirty(false);
    updateHotkeyMirrors(values);
    showSaveToast('✓ 自訂快捷鍵已套用並儲存');
    return true;
}

function updateHotkeyMirrors(sourceMap) {
    var mirrors = document.querySelectorAll('[data-hk-mirror]');
    Array.prototype.forEach.call(mirrors, function (node) {
        var hkKey = node.getAttribute('data-hk-mirror');
        if (!hkKey) return;
        var raw = (sourceMap && sourceMap[hkKey]) ? sourceMap[hkKey] : '';
        if (!raw) {
            var inputEl = document.getElementById(hkKey);
            raw = inputEl ? (inputEl.getAttribute('data-ahk') || inputEl.value) : (defaultHotkeys[hkKey] || '');
        }
        var disp = parseAHKHotkeyToDisplay(raw);
        if (disp) node.textContent = disp;
    });
}

function isAnchorCoordReady(elId) {
    var el = document.getElementById(elId);
    if (!el) return false;
    var txt = (el.textContent || '').replace(/^\s+|\s+$/g, '');
    return (txt !== '' && txt !== '-' && txt !== '未設定' && txt !== 'error' && txt !== 'ERROR' && txt !== '0');
}

function updateAnchorHealthUI(isP2Override) {
    var btnP2 = document.getElementById('btnProfPoE2');
    var isP2 = (typeof isP2Override === 'boolean') ? isP2Override : (btnP2 && btnP2.className.indexOf('btn-primary') !== -1);
    var dialogOk = isAnchorCoordReady('c5_x') && isAnchorCoordReady('c6_x');
    var bagOk = isAnchorCoordReady('b1_x') && isAnchorCoordReady('b2_x');
    var salvageOk = isAnchorCoordReady('poe2b1_x');
    var reforgeOk = isAnchorCoordReady('poe2b5_x') && isAnchorCoordReady('poe2b6_x');
    var benchOk = isP2 ? (salvageOk || reforgeOk) : (isAnchorCoordReady('craft1_x') || isAnchorCoordReady('craft2_x'));
    var benchTarget = isP2 ? 'anchor' : 'craft';
    var benchLabel = isP2 ? '回收／重鑄座標' : '洗詞座標';

    var p2QuickEl = document.getElementById('poe2AnchorsQuickStatus');
    if (p2QuickEl) {
        var salCls = salvageOk
            ? 'badge bg-success-subtle text-success border border-success-subtle text-decoration-none'
            : 'badge bg-warning-subtle text-warning border border-warning-subtle text-decoration-none';
        var refCls = reforgeOk
            ? 'badge bg-success-subtle text-success border border-success-subtle text-decoration-none'
            : 'badge bg-warning-subtle text-warning border border-warning-subtle text-decoration-none';
        p2QuickEl.innerHTML =
            '<span class="text-secondary fw-bold">工作台座標狀態：</span>' +
            '<a href="javascript:void(0)" onclick="showSection(\'anchor\')" class="' + salCls + '">' + (salvageOk ? '✓ ' : '⚠️ ') + 'F5 智慧回收鈕' + (salvageOk ? '' : ' (點擊定位)') + '</a>' +
            '<a href="javascript:void(0)" onclick="showSection(\'anchor\')" class="' + refCls + '">' + (reforgeOk ? '✓ ' : '⚠️ ') + 'F8 重鑄鈕與結果格' + (reforgeOk ? '' : ' (點擊定位)') + '</a>';
    }

    var rowEl = document.getElementById('onboardingHealthRow');
    if (rowEl) {
        var items = [
            { ok: dialogOk, label: '對話框偵測(1/2)', sec: 'anchor', target: 'anchorDialogCard' },
            { ok: bagOk, label: '背包首末格', sec: 'anchor', target: 'anchorBagCard' },
            { ok: benchOk, label: benchLabel, sec: benchTarget, target: '' }
        ];
        var htmlParts = ['<span class="text-secondary fw-bold">基礎健檢：</span>'];
        items.forEach(function (it) {
            var cls = it.ok
                ? 'badge bg-success-subtle text-success border border-success-subtle text-decoration-none'
                : 'badge bg-warning-subtle text-warning border border-warning-subtle text-decoration-none';
            var prefix = it.ok ? '✓ ' : '⚠️ ';
            var onclickCall = it.target
                ? "showSection('" + it.sec + "', '" + it.target + "')"
                : "showSection('" + it.sec + "')";
            htmlParts.push('<a href="javascript:void(0)" onclick="' + onclickCall + '" class="' + cls + '">' + prefix + it.label + '</a>');
        });
        rowEl.innerHTML = htmlParts.join(' ');
    }

    var bannerEl = document.getElementById('anchorHealthBanner');
    if (bannerEl) {
        var missing = [];
        if (!dialogOk) missing.push('Enter 對話框(1/2)黑幕');
        if (!bagOk) missing.push('背包首末格');
        if (missing.length === 0) {
            bannerEl.innerHTML = '<div class="alert alert-success py-2 px-3 small mb-0">✓ 基礎偵測點（對話框黑幕與背包首末格）皆已就緒，可隨時點擊各列 <span class="badge bg-secondary">👁️</span> 在畫面上核對位置。</div>';
        } else {
            bannerEl.innerHTML = '<div class="alert alert-warning py-2 px-3 small mb-0">⚠️ <strong>待完成基礎定位：</strong>尚未設定 <strong>' + missing.join('、') + '</strong>，建議優先抓取以啟用文字防呆與清包／做裝掃描。</div>';
        }
    }
}

function syncMasterSwitches() {
    var pairs = [
        ['enableOneKeyFlask', 'masterOneKeyFlask'],
        ['comboStatus', 'masterComboStatus'],
        ['mineMode', 'masterMineMode'],
        ['mineStaffMode', 'masterMineStaff'],
        ['gemWeaponSwap', 'masterGemSwap'],
        ['skillHudEnabled', 'masterSkillHud']
    ];
    for (var i = 0; i < pairs.length; i++) {
        var src = document.getElementById(pairs[i][0]);
        var dst = document.getElementById(pairs[i][1]);
        if (src && dst) dst.checked = !!src.checked;
    }
    var f1Sel = document.getElementById('f1ModeSelect');
    var mF1 = document.getElementById('masterF1Exit');
    if (f1Sel && mF1) mF1.checked = (f1Sel.value === '返角模式');
    if (lastLoopRunningFlag !== null) {
        var mLoop = document.getElementById('masterLoopRunning');
        if (mLoop) mLoop.checked = !!lastLoopRunningFlag;
        var sLoop = document.getElementById('loopStatusSwitch');
        if (sLoop) sLoop.checked = !!lastLoopRunningFlag;
    }
    updateComboUIState();
    updateMineUIState();
}

function onLoopStatusToggle() {
    var el = document.getElementById('loopStatusSwitch');
    if (!el || typeof ahk === 'undefined') return;
    saveLoopConfig(true);
    try {
        ahk.AhkToggleLoopSkill(el.checked ? 1 : 0);
    } catch (e) {}
}

var lastLoopRunningFlag = null;

function highlightLastCraftSummary(scopeMode) {
    var cardId = (scopeMode === 'poe1') ? 'craftLastRunCard' : 'poe2LastRunCard';
    var card = document.getElementById(cardId);
    if (!card) return;
    var baseCls = (card.className || '').replace(/\bsummary-flash\b/g, '').replace(/\s+/g, ' ').replace(/^\s+|\s+$/g, '');
    card.className = baseCls + ' summary-flash';
    if (card.scrollIntoView) {
        try { card.scrollIntoView(false); } catch (e) {}
    }
    setTimeout(function () {
        if (!card) return;
        card.className = (card.className || '').replace(/\bsummary-flash\b/g, '').replace(/\s+/g, ' ').replace(/^\s+|\s+$/g, '');
    }, 2400);
}

function onMasterSwitchToggle(which) {
    var m;
    if (which === 'flask') {
        m = document.getElementById('masterOneKeyFlask');
        var el = document.getElementById('enableOneKeyFlask');
        if (m && el) { el.checked = !!m.checked; onOneKeyFlaskToggle(); }
    } else if (which === 'combo') {
        m = document.getElementById('masterComboStatus');
        var cEl = document.getElementById('comboStatus');
        if (m && cEl) { cEl.checked = !!m.checked; saveComboConfig(true); showSaveToast(); }
    } else if (which === 'mine') {
        m = document.getElementById('masterMineMode');
        var mmEl = document.getElementById('mineMode');
        if (m && mmEl) { mmEl.checked = !!m.checked; saveMineConfig(true); showSaveToast(); }
    } else if (which === 'mineStaff') {
        m = document.getElementById('masterMineStaff');
        var msEl = document.getElementById('mineStaffMode');
        if (m && msEl) { msEl.checked = !!m.checked; saveMineConfig(true); showSaveToast(); }
    } else if (which === 'gemSwap') {
        m = document.getElementById('masterGemSwap');
        var gEl = document.getElementById('gemWeaponSwap');
        if (m && gEl) { gEl.checked = !!m.checked; saveGemSwapConfig(); }
    } else if (which === 'f1Exit') {
        m = document.getElementById('masterF1Exit');
        var f1El = document.getElementById('f1ModeSelect');
        if (m && f1El) { f1El.value = m.checked ? '返角模式' : '原始鍵盤模式'; onQuickModeChange(); }
    } else if (which === 'loop') {
        m = document.getElementById('masterLoopRunning');
        if (m && typeof ahk !== 'undefined') {
            try {
                ahk.AhkToggleLoopSkill(m.checked ? 1 : 0);
            } catch (e) {}
        }
    } else if (which === 'skillHud') {
        m = document.getElementById('masterSkillHud');
        var shEl = document.getElementById('skillHudEnabled');
        if (m && shEl) {
            shEl.checked = !!m.checked;
            onSkillHudMasterToggle();
        }
    }
}

function onSkillHudMasterToggle() {
    var el = document.getElementById('skillHudEnabled');
    if (!el) return;
    var m = document.getElementById('masterSkillHud');
    if (m) m.checked = !!el.checked;
    if (typeof ahk !== 'undefined') {
        try {
            ahk.AhkToggleSkillHudMaster(el.checked ? 1 : 0);
        } catch (e) {}
    }
    updateGlobalReadinessBar();
    showSaveToast();
}

var quickModeSaveTimer = null;
function saveQuickModeConfig(silent) {
    if (typeof ahk === 'undefined') return;
    var elF1 = document.getElementById('f1ModeSelect');
    var elF2 = document.getElementById('f2ModeSelect');
    var elReply = document.getElementById('autoReplyTextInput');
    var elParty = document.getElementById('quickPartyConfirmSelect');
    if (!elF1 || !elF2 || !elReply || !elParty) return;
    var partyVal = (elParty.type === 'checkbox') ? (elParty.checked ? '開啟' : '關閉') : elParty.value;
    try {
        ahk.AhkSaveQuickModeConfig(elF1.value, elF2.value, elReply.value, partyVal, silent ? 1 : 0);
        if (silent) showSaveToast();
    } catch (e) {}
}

function setSubGroupEnabled(wrapId, isEnabled, toggleInputs) {
    var el = document.getElementById(wrapId);
    if (!el) return;
    var baseCls = (el.className || '').replace(/\bsub-group-disabled\b/g, '').replace(/\s+/g, ' ').replace(/^\s+|\s+$/g, '');
    el.className = isEnabled ? baseCls : (baseCls ? baseCls + ' sub-group-disabled' : 'sub-group-disabled');
    if (toggleInputs) {
        var controls = el.querySelectorAll('input, select, button');
        for (var i = 0; i < controls.length; i++) {
            controls[i].disabled = !isEnabled;
        }
    }
}

function updateQuickModeUIState() {
    var elF2 = document.getElementById('f2ModeSelect');
    var elReply = document.getElementById('autoReplyTextInput');
    if (!elF2 || !elReply) return;
    elReply.disabled = false;
    setSubGroupEnabled('autoReplyTextWrap', true, false);
}

function onQuickModeChange() {
    syncMasterSwitches();
    updateQuickModeUIState();
    updateGlobalReadinessBar();
    if (quickModeSaveTimer) {
        clearTimeout(quickModeSaveTimer);
        quickModeSaveTimer = null;
    }
    saveQuickModeConfig(true);
}

function onQuickModeTextInput() {
    if (quickModeSaveTimer) clearTimeout(quickModeSaveTimer);
    quickModeSaveTimer = setTimeout(function () {
        quickModeSaveTimer = null;
        saveQuickModeConfig(true);
    }, 300);
}

function calibrateClearBagColors() {
    if (typeof ahk === 'undefined') return;
    try {
        ahk.AhkCalibrateBagColors();
    } catch (e) {}
}

function previewClearBagScan() {
    if (!isAnchorCoordReady('b1_x') || !isAnchorCoordReady('b2_x')) {
        showSaveToast('⚠️ 請先至「📍 座標與顏色定位」抓取背包首末格座標！', true);
        return;
    }
    if (!window.isBagScanCalibrated) {
        showSaveToast('⚠️ 請先點擊「📸 擷取空背包背景色」完成校準！', true);
        return;
    }
    if (typeof ahk === 'undefined') return;
    try {
        ahk.AhkPreviewClearBagScan();
    } catch (e) {}
}

function resetDefaultHotkeys() {
    Object.keys(defaultHotkeys).forEach(function (id) {
        var el = document.getElementById(id);
        if (el) {
            var defVal = defaultHotkeys[id];
            el.value = parseAHKHotkeyToDisplay(defVal);
            el.setAttribute('data-ahk', defVal);
        }
    });
    setHotkeyDirty(true);
}

function updateFlaskUIState() {
    var elChk = document.getElementById('enableOneKeyFlask');
    var elSpace = document.getElementById('spaceFlasks');
    var elMode = document.getElementById('flaskMode');
    var elMain = document.getElementById('mainSkill');
    var elSkillFlasks = document.getElementById('skillFlasks');
    var elGuard = document.getElementById('flaskCooldownGuard');
    var elHint = document.getElementById('flaskModeHint');
    var elDurCard = document.getElementById('flaskDurationCard');
    var elDurHint = document.getElementById('flaskDurationHint');

    var oneKeyOn = !elChk || !!elChk.checked;
    var modeVal = elMode ? (elMode.value || '僅手動一鍵喝水') : '僅手動一鍵喝水';
    var guardOn = !elGuard || !!elGuard.checked;

    if (elChk && elSpace) {
        elSpace.disabled = !oneKeyOn;
        setSubGroupEnabled('spaceFlasksWrap', oneKeyOn, false);
    }
    if (elMode && elMain && elSkillFlasks) {
        var isSkillMode = (modeVal === '使用技能時喝水');
        elMain.disabled = !isSkillMode;
        elSkillFlasks.disabled = !isSkillMode;
        setSubGroupEnabled('mainSkillWrap', isSkillMode, false);
        setSubGroupEnabled('skillFlasksWrap', isSkillMode, false);
    }
    if (elDurCard) {
        var needDur = (modeVal === '讀秒循環喝水' || guardOn);
        elDurCard.style.opacity = needDur ? '1' : '0.55';
        for (var i = 1; i <= 5; i++) {
            var durInput = document.getElementById('dur' + i);
            if (durInput) durInput.disabled = !needDur;
        }
        if (elDurHint) {
            if (modeVal === '讀秒循環喝水') {
                elDurHint.textContent = '1秒 = 1000毫秒，讀秒循環會依以下時間定時自動補喝（若不使用該格請輸入 off）';
            } else if (guardOn) {
                elDurHint.textContent = '1秒 = 1000毫秒，冷卻保護會在此時間內略過重複喝水（若該格不需保護請輸入 off）';
            } else {
                elDurHint.textContent = '目前未啟用讀秒循環且已關閉冷卻保護，下方持續時間暫不使用';
            }
        }
    }
    if (elHint) {
        if (modeVal === '讀秒循環喝水') {
            elHint.textContent = oneKeyOn
                ? '💡 讀秒循環：按一次「一鍵喝水」後，會依下方毫秒數自動定時續喝（進入藏身處自動暫停）。'
                : '⚠️ 目前已關閉「一鍵喝水」，需先開啟才能用快捷鍵啟動讀秒循環。';
        } else if (modeVal === '使用技能時喝水') {
            elHint.textContent = guardOn
                ? '💡 施放技能觸發：使用「主要觸發技能」時自動補水（受下方冷卻保護）；按「一鍵喝水」會強制立即補喝。'
                : '💡 施放技能觸發：使用「主要觸發技能」時每次都會送出設定藥劑（目前已關閉冷卻保護）。';
        } else {
            if (!oneKeyOn) {
                elHint.textContent = '⚠️ 目前已關閉「一鍵喝水」，「僅手動一鍵喝水」模式將不會自動或透過熱鍵喝水。';
            } else if (guardOn) {
                elHint.textContent = '💡 僅手動一鍵喝水（含冷卻保護）：按「一鍵喝水」才喝水，並在下方持續時間內略過重複按壓。';
            } else {
                elHint.textContent = '💡 僅手動一鍵喝水（無冷卻鎖）：每次按「一鍵喝水」都會直接送出設定的藥劑按鍵。';
            }
        }
    }
}

function updateComboUIState() {
    var elCombo = document.getElementById('comboStatus');
    if (!elCombo) return;
    setSubGroupEnabled('comboSubParamsWrap', !!elCombo.checked, true);
}

function updateMineUIState() {
    var elMine = document.getElementById('mineMode');
    if (!elMine) return;
    setSubGroupEnabled('mineSubParamsWrap', !!elMine.checked, true);
}

function updateClearBagUIState() {
    var modeEl = document.getElementById('clearBagMode');
    var scanBox = document.getElementById('clearBagScanCalibrateBox');
    var tolEl = document.getElementById('clearBagTolerance');
    var isScan = !!(modeEl && ((modeEl.value || '').indexOf('掃描') !== -1));
    if (scanBox) {
        scanBox.style.opacity = isScan ? '1' : '0.55';
    }
    if (tolEl) {
        tolEl.disabled = !isScan;
        tolEl.style.opacity = isScan ? '1' : '0.55';
    }
    var refillEl = document.getElementById('clearBagRefillPortal');
    if (refillEl) {
        setSubGroupEnabled('clearBagPortalCoordWrap', !!refillEl.checked, true);
    }
    updateGlobalReadinessBar();
}

function onOneKeyFlaskToggle() {
    updateFlaskUIState();
    syncMasterSwitches();
    saveFlaskConfig(true);
    showSaveToast();
}

//儲存喝水設定
function saveFlaskConfig(silent) {
    if (typeof ahk === 'undefined') return;
    var elOneKey = document.getElementById('enableOneKeyFlask');
    var elGuard = document.getElementById('flaskCooldownGuard');
    ahk.AhkSaveFlaskConfig(
        document.getElementById('flaskMode').value,
        document.getElementById('mainSkill').value,
        document.getElementById('skillFlasks').value,
        document.getElementById('spaceFlasks').value,
        document.getElementById('dur1').value,
        document.getElementById('dur2').value,
        document.getElementById('dur3').value,
        document.getElementById('dur4').value,
        document.getElementById('dur5').value,
        elOneKey ? (elOneKey.checked ? 1 : 0) : 1,
        silent ? 1 : 0,
        elGuard ? (elGuard.checked ? 1 : 0) : 1
    );
}

function clampNumericValue(rawVal, minVal, maxVal, defVal) {
    var n = parseInt(String(rawVal), 10);
    if (isNaN(n)) return defVal;
    if (n < minVal) return minVal;
    if (maxVal !== null && maxVal !== undefined && n > maxVal) return maxVal;
    return n;
}

//儲存技能連段設定
function saveComboConfig(silent) {
    if (typeof ahk === 'undefined') return;
    var d1 = clampNumericValue(document.getElementById('comboDelay1').value, 0, 10000, 100);
    var d2 = clampNumericValue(document.getElementById('comboDelay2').value, 0, 10000, 100);
    var elCombo = document.getElementById('comboStatus');
    var comboVal = (elCombo && elCombo.type === 'checkbox') ? (elCombo.checked ? '開啟' : '關閉') : (elCombo ? elCombo.value : '關閉');
    ahk.AhkSaveSkillComboConfig(
        comboVal,
        document.getElementById('comboKey1').value,
        d1,
        document.getElementById('comboKey2').value,
        d2,
        document.getElementById('comboKey3').value,
        silent ? 1 : 0
    );
    updateComboUIState();
    syncMasterSwitches();
}

//儲存循環技能設定
function saveLoopConfig(silent) {
    if (typeof ahk === 'undefined') return;
    ahk.AhkSaveLoopSkillConfig(
        document.getElementById('loop1').value,
        document.getElementById('loopT1').value,
        document.getElementById('loop2').value,
        document.getElementById('loopT2').value,
        document.getElementById('loop3').value,
        document.getElementById('loopT3').value,
        silent ? 1 : 0
    );
}

function updateClearBagHint() {
    var modeEl = document.getElementById('clearBagMode');
    var hintEl = document.getElementById('clearBagModeHint');
    if (!modeEl || !hintEl) return;
    var m = modeEl.value || '';
    if (m.indexOf('掃描') !== -1) {
        hintEl.textContent = '💡 掃描式：比對空背包背景色後只點擊有物品的格子；若更改遊戲解析度、UI 縮放或跨代遊玩，請清空背包後重新擷取背景色。';
    } else if (m.indexOf('按壓') !== -1) {
        hintEl.textContent = '💡 按壓式：開啟背包後按住清包鍵依序快速存倉／移動物品（適合只清部分區域或搭配手動控制節奏）。';
    } else {
        hintEl.textContent = '💡 自動式：按一下清包熱鍵即自動依序 Ctrl+點擊 全部非保留格（建議一般日常刷圖清倉使用）。';
    }
    updateClearBagUIState();
}

//儲存清包模式與保留格子設定
function saveRegexPresetsConfig(silent) {
    if (typeof ahk === 'undefined') return;
    var g = function (id) { var e = document.getElementById(id); return e ? e.value : ''; };
    ahk.AhkSaveRegexPresets(
        g('regexName1'), g('regexPattern1'),
        g('regexName2'), g('regexPattern2'),
        g('regexName3'), g('regexPattern3'),
        g('regexName4'), g('regexPattern4'),
        g('regexName5'), g('regexPattern5'),
        g('regexName6'), g('regexPattern6'),
        silent ? 1 : 0
    );
    if (!silent) showSaveToast('✓ Regex 快捷設定已儲存');
}

var skillHudGalleryItems = null;
var skillHudGalleryTargetSlot = 1;

function openSkillHudGallery(slotIdx) {
    skillHudGalleryTargetSlot = slotIdx;
    if (!skillHudGalleryItems && typeof ahk !== 'undefined') {
        try {
            var jsonStr = ahk.AhkGetSkillHudImagePresets();
            if (jsonStr) skillHudGalleryItems = JSON.parse(jsonStr);
        } catch (e) { skillHudGalleryItems = []; }
    }
    var searchEl = document.getElementById('skillHudGallerySearch');
    if (searchEl) searchEl.value = '';
    renderSkillHudGallery(skillHudGalleryItems || []);
    var modalEl = document.getElementById('skillHudGalleryModal');
    if (modalEl && typeof bootstrap !== 'undefined' && bootstrap.Modal) {
        bootstrap.Modal.getOrCreateInstance(modalEl).show();
    } else if (modalEl) {
        modalEl.style.display = 'block';
        modalEl.classList.add('show');
    }
}

function closeSkillHudGallery() {
    var modalEl = document.getElementById('skillHudGalleryModal');
    if (modalEl && typeof bootstrap !== 'undefined' && bootstrap.Modal) {
        bootstrap.Modal.getOrCreateInstance(modalEl).hide();
    } else if (modalEl) {
        modalEl.style.display = 'none';
        modalEl.classList.remove('show');
    }
}

function browseSkillHudLocalFromGallery() {
    var slot = skillHudGalleryTargetSlot || 1;
    closeSkillHudGallery();
    if (typeof ahk !== 'undefined' && ahk.AhkBrowseSkillHudPng) {
        try { ahk.AhkBrowseSkillHudPng(slot); } catch (e) {}
    }
}

function resetAllOverlayPositions() {
    if (!confirm('確定要將狀態膠囊、Regex 膠囊條與技能 HUD 的螢幕位置全部重置為預設值嗎？')) return;
    if (typeof ahk !== 'undefined' && ahk.AhkResetAllOverlayPositions) {
        try { ahk.AhkResetAllOverlayPositions(); } catch (e) {}
    }
}

function filterSkillHudGallery() {
    var q = (document.getElementById('skillHudGallerySearch') ? document.getElementById('skillHudGallerySearch').value : '').toLowerCase().trim();
    var all = skillHudGalleryItems || [];
    if (!q) {
        renderSkillHudGallery(all);
        return;
    }
    var filtered = [];
    for (var i = 0; i < all.length; i++) {
        if ((all[i].name || '').toLowerCase().indexOf(q) !== -1) filtered.push(all[i]);
    }
    renderSkillHudGallery(filtered);
}

function renderSkillHudGallery(items) {
    var grid = document.getElementById('skillHudGalleryGrid');
    var cntEl = document.getElementById('skillHudGalleryCount');
    if (cntEl) cntEl.textContent = '共 ' + items.length + ' 張圖示';
    if (!grid) return;
    var html = '';
    for (var i = 0; i < items.length; i++) {
        var it = items[i];
        var imgTag = it.thumb
            ? '<img src="' + escapeHtmlBasic(it.thumb) + '" style="width:48px;height:48px;object-fit:contain;">'
            : '<span class="text-secondary small">無縮圖</span>';
        html += '<div class="col">'
            + '<button type="button" class="btn btn-dark border-secondary-subtle w-100 p-2 d-flex flex-column align-items-center gap-1" '
            + 'data-path="' + escapeHtmlBasic(it.path) + '" onclick="pickSkillHudGalleryItem(this.getAttribute(\'data-path\'))">'
            + '<div class="d-flex align-items-center justify-content-center rounded bg-black bg-opacity-50" style="width:56px;height:56px;">' + imgTag + '</div>'
            + '<div class="small text-light text-truncate w-100" style="font-size:11px;" title="' + escapeHtmlBasic(it.name) + '">' + escapeHtmlBasic(it.name) + '</div>'
            + '</button></div>';
    }
    grid.innerHTML = html;
}

function pickSkillHudGalleryItem(relPath) {
    var idx = skillHudGalleryTargetSlot || 1;
    var pngEl = document.getElementById('shPng' + idx);
    var stEl = document.getElementById('shStyle' + idx);
    if (pngEl) pngEl.value = relPath || '';
    if (stEl) stEl.value = 'png';
    updateSkillHudUIState();
    saveSkillHudConfig(true);
    closeSkillHudGallery();
}

function onSkillHudFieldChange() {
    updateSkillHudUIState();
    updateGlobalReadinessBar();
    saveSkillHudConfig(true);
}

function ensureSkillHudGalleryItemsLoaded() {
    if (!skillHudGalleryItems && typeof ahk !== 'undefined') {
        try {
            var jsonStr = ahk.AhkGetSkillHudImagePresets();
            if (jsonStr) skillHudGalleryItems = JSON.parse(jsonStr);
        } catch (e) { skillHudGalleryItems = []; }
    }
    return skillHudGalleryItems || [];
}

var skillHudSingleThumbCache = {};
function findSkillHudThumb(rawPath) {
    if (!rawPath) return '';
    var norm = rawPath.replace(/\//g, '\\').toLowerCase();
    if (skillHudGalleryItems) {
        for (var i = 0; i < skillHudGalleryItems.length; i++) {
            if ((skillHudGalleryItems[i].path || '').replace(/\//g, '\\').toLowerCase() === norm) {
                return skillHudGalleryItems[i].thumb || '';
            }
        }
    }
    if (skillHudSingleThumbCache[norm] !== undefined) {
        return skillHudSingleThumbCache[norm];
    }
    if (typeof ahk !== 'undefined' && ahk.AhkGetSkillHudSingleThumb) {
        try {
            var thumb = ahk.AhkGetSkillHudSingleThumb(rawPath) || '';
            skillHudSingleThumbCache[norm] = thumb;
            return thumb;
        } catch (e) {}
    }
    if (/\.png$/i.test(rawPath) && rawPath.indexOf(':') !== -1) {
        return 'file:///' + rawPath.replace(/\\/g, '/');
    }
    return '';
}

function updateSkillHudUIState() {
    var anyTile = false;
    for (var i = 1; i <= 3; i++) {
        var enEl = document.getElementById('shEnabled' + i);
        var bodyEl = document.getElementById('shBody' + i);
        var badgeEl = document.getElementById('shSummaryBadge' + i);
        var hdrThumbEl = document.getElementById('shHeaderThumb' + i);
        var cardEl = document.getElementById('shCard' + i);
        var trigEl = document.getElementById('shAnchorTrigger' + i);
        var secEl = document.getElementById('shSec' + i);
        var secWrap = document.getElementById('shSecWrap' + i);
        var styleEl = document.getElementById('shStyle' + i);
        var tileHint = document.getElementById('shTileHint' + i);
        var pngWrap = document.getElementById('shPngWrap' + i);
        var pngEl = document.getElementById('shPng' + i);
        var tintEl = document.getElementById('shTint' + i);
        var thumbEl = document.getElementById('shThumbPreview' + i);

        var enabled = !!(enEl && enEl.checked);
        var trig = trigEl ? (trigEl.value || 'cooldown') : 'cooldown';
        var style = styleEl ? (styleEl.value || 'tile') : 'tile';
        var secNum = secEl ? parseFloat(secEl.value || '0') : 0;
        var secTxt = (secNum > 0) ? (secNum + 's') : '不倒數';
        var pngPath = pngEl ? (pngEl.value || '') : '';
        var tintVal = tintEl ? (tintEl.value || '') : '';

        if (enabled && style === 'tile') anyTile = true;
        if (bodyEl) bodyEl.style.display = enabled ? 'block' : 'none';
        if (cardEl) cardEl.style.opacity = enabled ? '1' : '0.68';
        if (secWrap) secWrap.style.opacity = (trig === 'ready') ? '0.55' : '1';
        if (tileHint) tileHint.style.display = (style === 'tile') ? 'block' : 'none';
        if (pngWrap) pngWrap.style.display = (style === 'png') ? 'block' : 'none';

        var thumbUrl = (style === 'png') ? findSkillHudThumb(pngPath) : '';
        var tintFilter = (tintVal && /^#[0-9A-Fa-f]{6}$/.test(tintVal)) ? ('drop-shadow(0 0 2px ' + tintVal + ')') : '';
        var borderStyle = (tintVal && /^#[0-9A-Fa-f]{6}$/.test(tintVal)) ? ('2px solid ' + tintVal) : '';

        if (thumbEl) {
            thumbEl.style.border = borderStyle || '';
            thumbEl.innerHTML = thumbUrl
                ? '<img src="' + escapeHtmlBasic(thumbUrl) + '" style="width:32px;height:32px;object-fit:contain;filter:' + tintFilter + ';">'
                : '<span class="text-secondary" style="font-size:10px;">無圖</span>';
        }
        if (hdrThumbEl) {
            if (enabled && thumbUrl) {
                hdrThumbEl.style.setProperty('display', 'inline-flex', 'important');
                hdrThumbEl.style.border = borderStyle || '';
                hdrThumbEl.innerHTML = '<img src="' + escapeHtmlBasic(thumbUrl) + '" style="width:20px;height:20px;object-fit:contain;filter:' + tintFilter + ';">';
            } else {
                hdrThumbEl.style.setProperty('display', 'none', 'important');
                hdrThumbEl.innerHTML = '';
            }
        }
        if (badgeEl) {
            if (!enabled) {
                badgeEl.className = 'badge bg-secondary-subtle text-secondary';
                badgeEl.textContent = '未啟用';
            } else {
                var trigName = (trig === 'ready') ? '可用提醒' : ('冷卻顯示 (' + secTxt + ')');
                var styleName = (style === 'png') ? '圖片漸變' : '方格';
                badgeEl.className = 'badge bg-info-subtle text-info border border-info-subtle';
                badgeEl.textContent = trigName + ' ｜ ' + styleName;
            }
        }
    }
    var sizeWrap = document.getElementById('skillHudSizeWrap');
    if (sizeWrap) sizeWrap.style.opacity = anyTile ? '1' : '0.5';

    // 同步更新「套用樣式至」選單中的已啟用標記
    [1, 2, 3].forEach(function (src) {
        [1, 2, 3].forEach(function (dst) {
            if (src === dst) return;
            var item = document.getElementById('shCopyTarget' + src + '_' + dst);
            if (!item) return;
            var dstEn = document.getElementById('shEnabled' + dst);
            if (dstEn && dstEn.checked) {
                item.innerHTML = '套用至 槽位 ' + dst + ' <span class="text-warning small">(已啟用)</span>';
            } else {
                item.textContent = '套用至 槽位 ' + dst;
            }
        });
    });
}

function onSkillHudTintChange(slotIdx) {
    var cEl = document.getElementById('shTintColor' + slotIdx);
    var tEl = document.getElementById('shTint' + slotIdx);
    if (!cEl || !tEl) return;
    tEl.value = cEl.value;
    cEl.style.opacity = '1';
    updateSkillHudUIState();
    saveSkillHudConfig(true);
}

function clearSkillHudTint(slotIdx) {
    var cEl = document.getElementById('shTintColor' + slotIdx);
    var tEl = document.getElementById('shTint' + slotIdx);
    if (tEl) tEl.value = '';
    if (cEl) {
        cEl.value = '#ffffff';
        cEl.style.opacity = '0.45';
    }
    updateSkillHudUIState();
    saveSkillHudConfig(true);
}

function toggleSkillHudDragMode() {
    if (typeof ahk === 'undefined') return;
    saveSkillHudConfig(true, true);
    ahk.AhkToggleSkillHudDrag();
}

function testSkillHudSlot(slotIdx) {
    saveSkillHudConfig(true, true);
    if (typeof ahk === 'undefined') return;
    try {
        ahk.AhkTestSkillHudSlot(slotIdx);
    } catch (e) {}
}

function closeAllSkillHudCopyMenus() {
    [1, 2, 3].forEach(function (i) {
        var m = document.getElementById('shCopyMenu' + i);
        if (m) m.style.display = 'none';
    });
}

function toggleSkillHudCopyMenu(slotIdx, ev) {
    if (ev && ev.stopPropagation) ev.stopPropagation();
    var target = document.getElementById('shCopyMenu' + slotIdx);
    if (!target) return;
    var wasOpen = (target.style.display === 'block');
    closeAllSkillHudCopyMenus();
    target.style.display = wasOpen ? 'none' : 'block';
}

document.addEventListener('click', function () {
    closeAllSkillHudCopyMenus();
});

function copySkillHudStyleTo(srcIdx, targetMode) {
    closeAllSkillHudCopyMenus();
    var targets = [];
    if (targetMode === 'unused') {
        [1, 2, 3].forEach(function (i) {
            if (i === srcIdx) return;
            var en = document.getElementById('shEnabled' + i);
            if (!en || !en.checked) targets.push(i);
        });
        if (targets.length === 0) {
            showSaveToast('ℹ️ 其餘槽位皆已啟用，未覆蓋任何設定');
            return;
        }
    } else if (targetMode === 'all') {
        var anyEnabled = false;
        [1, 2, 3].forEach(function (i) {
            if (i === srcIdx) return;
            targets.push(i);
            var en = document.getElementById('shEnabled' + i);
            if (en && en.checked) anyEnabled = true;
        });
        if (anyEnabled && !confirm('其餘槽位中有已啟用的設定，確定要將槽位 ' + srcIdx + ' 的外觀樣式覆蓋過去嗎？')) return;
    } else {
        var dstIdx = parseInt(targetMode, 10);
        if (!dstIdx || dstIdx === srcIdx) return;
        var dstEn = document.getElementById('shEnabled' + dstIdx);
        if (dstEn && dstEn.checked && !confirm('槽位 ' + dstIdx + ' 目前已啟用，確定要用槽位 ' + srcIdx + ' 的外觀樣式覆蓋嗎？')) return;
        targets.push(dstIdx);
    }

    var styleEl = document.getElementById('shStyle' + srcIdx);
    var pngEl = document.getElementById('shPng' + srcIdx);
    var scaleEl = document.getElementById('shPngScale' + srcIdx);
    var tintEl = document.getElementById('shTint' + srcIdx);
    var tintColorEl = document.getElementById('shTintColor' + srcIdx);
    var srcStyle = styleEl ? styleEl.value : 'tile';
    var srcPng = pngEl ? pngEl.value : '';
    var srcScale = scaleEl ? scaleEl.value : '100';
    var srcTint = tintEl ? tintEl.value : '';
    var srcTintColor = tintColorEl ? tintColorEl.value : '#ffffff';
    targets.forEach(function (i) {
        var st = document.getElementById('shStyle' + i);
        var pg = document.getElementById('shPng' + i);
        var sc = document.getElementById('shPngScale' + i);
        var tn = document.getElementById('shTint' + i);
        var tc = document.getElementById('shTintColor' + i);
        if (st) st.value = srcStyle;
        if (pg) pg.value = srcPng;
        if (sc) sc.value = srcScale;
        if (tn) tn.value = srcTint;
        if (tc) tc.value = srcTintColor;
    });
    onSkillHudFieldChange();
    showSaveToast('📋 已將槽位 ' + srcIdx + ' 樣式套用至槽位 ' + targets.join('、'));
}

function updateRegexCharCounters() {
    for (var i = 1; i <= 6; i++) {
        var inp = document.getElementById('regexPattern' + i);
        var badge = document.getElementById('regexLen' + i);
        if (!inp || !badge) continue;
        var len = (inp.value || '').length;
        badge.textContent = len + '/50';
        if (len > 50) {
            badge.className = 'input-group-text font-monospace bg-danger text-white border-danger';
            badge.title = '超過 PoE 搜尋框 50 字元上限，貼上時會被截斷';
        } else {
            badge.className = 'input-group-text font-monospace text-secondary';
            badge.title = '';
        }
    }
}

function updateGlobalReadinessBar() {
    var bar = document.getElementById('globalReadinessBar');
    if (!bar) return;
    var items = [];
    var isP2 = (window.currentActiveProfile === 'PoE2');

    // 1. 背包兩角定位（所有清包模式皆需要）＋ 掃描式背景色校準
    var cbModeEl = document.getElementById('clearBagMode');
    if (!isAnchorCoordReady('b1_x') || !isAnchorCoordReady('b2_x')) {
        items.push({ label: '🎒 背包兩角定位未設', section: 'anchor', targetId: 'anchorBagCard' });
    } else if (cbModeEl && cbModeEl.value === '掃描式' && !window.isBagScanCalibrated) {
        items.push({ label: '🎒 掃描式背景色未校準', section: 'clearbag', targetId: 'clearBagScanCalibrateBox' });
    }

    // 2. 補充傳送卷軸（僅 PoE 1 且勾選補充傳送卷軸時檢查）
    var refillEl = document.getElementById('clearBagRefillPortal');
    if (!isP2 && refillEl && refillEl.checked && !isAnchorCoordReady('portalScroll1_x')) {
        items.push({ label: '📜 傳送卷軸座標未設', section: 'clearbag', targetId: 'clearBagPortalCard' });
    }

    // 3. 對話框定位（僅 F1 或 F2 非原始鍵盤模式時檢查）
    var f1El = document.getElementById('f1ModeSelect');
    var f2El = document.getElementById('f2ModeSelect');
    var needDialog = (f1El && f1El.value !== '原始鍵盤模式') || (f2El && f2El.value !== '原始鍵盤模式');
    if (needDialog && (!isAnchorCoordReady('c5_x') || !isAnchorCoordReady('c6_x'))) {
        items.push({ label: '💬 對話框定位未設', section: 'anchor', targetId: 'anchorDialogCard' });
    }

    // 4. 技能 HUD 技能格定位（總開關開啟且槽位啟用時檢查）
    var shMaster = document.getElementById('skillHudEnabled');
    if (shMaster && shMaster.checked) {
        for (var i = 1; i <= 3; i++) {
            var en = document.getElementById('shEnabled' + i);
            var st = document.getElementById('shAnchorStatus' + i);
            if (en && en.checked) {
                if (st && st.textContent.indexOf('未定位') !== -1) {
                    items.push({ label: '⏳ 技能 HUD 槽位 ' + i + ' 未定位', section: 'combo', targetId: 'shCard' + i });
                }
            }
        }
    }

    // 5. 低血／護盾警戒（僅在啟用時檢查）
    var lowEn = document.getElementById('lowHpAlertEnabled');
    var lowSt = document.getElementById('lowHpAnchorStatus');
    if (lowEn && lowEn.checked && lowSt && lowSt.textContent.indexOf('未定位') !== -1) {
        items.push({ label: '🩸 低血／護盾警戒未定位', section: 'alerts', targetId: 'lowHpAlertCard' });
    }

    if (items.length === 0) {
        bar.style.display = 'none';
        bar.innerHTML = '';
        return;
    }

    bar.innerHTML = '<span class="fw-bold">⚠️ 已啟用功能尚缺設定：</span>';
    items.forEach(function (it) {
        var pill = document.createElement('button');
        pill.type = 'button';
        pill.className = 'readiness-pill';
        pill.textContent = it.label;
        pill.onclick = function () { showSection(it.section, it.targetId); };
        bar.appendChild(pill);
    });
    bar.style.display = 'flex';
}

function saveSkillHudConfig(silent, suppressToast) {
    if (typeof ahk === 'undefined') return;
    var g = function (id) { var e = document.getElementById(id); return e ? e.value : ''; };
    var c = function (id) { var e = document.getElementById(id); return (e && e.checked) ? 1 : 0; };
    ahk.AhkSaveSkillHudConfig(
        g('skillHudSize') || '54',
        c('shEnabled1'), 'Off', 'anchor', g('shSec1') || '0', g('shStyle1') || 'tile', g('shPng1'), g('shHudX1') || '24', g('shHudY1') || '120',
        c('shEnabled2'), 'Off', 'anchor', g('shSec2') || '0', g('shStyle2') || 'tile', g('shPng2'), g('shHudX2') || '90', g('shHudY2') || '120',
        c('shEnabled3'), 'Off', 'anchor', g('shSec3') || '0', g('shStyle3') || 'tile', g('shPng3'), g('shHudX3') || '156', g('shHudY3') || '120',
        silent ? 1 : 0,
        g('shPngScale1') || '100', g('shPngScale2') || '100', g('shPngScale3') || '100',
        g('shTint1'), g('shTint2'), g('shTint3'),
        g('shAnchorTrigger1') || 'cooldown', g('shAnchorTrigger2') || 'cooldown', g('shAnchorTrigger3') || 'cooldown',
        g('shSfx1'), g('shSfx2'), g('shSfx3'),
        g('shVol1') || '70', g('shVol2') || '70', g('shVol3') || '70'
    );
    if (!suppressToast) showSaveToast();
}

var soundPresetsCache = null;
function ensureSoundPresetsPopulated() {
    if (!soundPresetsCache && typeof ahk !== 'undefined') {
        try {
            var jsonStr = ahk.AhkGetSoundPresets();
            soundPresetsCache = jsonStr ? JSON.parse(jsonStr) : [];
        } catch (e) { soundPresetsCache = []; }
    }
    var list = soundPresetsCache || [];
    var selects = document.querySelectorAll('select.sfx-select');
    Array.prototype.forEach.call(selects, function (sel) {
        if (sel.getAttribute('data-sfx-loaded') === '1') return;
        var prev = sel.value;
        sel.innerHTML = '<option value="">（無音效）</option>';
        list.forEach(function (it) {
            var opt = document.createElement('option');
            opt.value = it.path;
            opt.textContent = it.name;
            sel.appendChild(opt);
        });
        if (prev) sel.value = prev;
        sel.setAttribute('data-sfx-loaded', '1');
    });
}

function playSfxFile(fileUrl, volPct) {
    if (!fileUrl) return;
    var audio = document.getElementById('sfxPlayer');
    if (!audio) return;
    var v = parseFloat(volPct);
    if (isNaN(v)) v = 70;
    audio.volume = Math.max(0, Math.min(1, v / 100));
    audio.src = fileUrl;
    audio.currentTime = 0;
    var p = audio.play();
    if (p && p.catch) p.catch(function () {});
}

function previewSelectedSfx(selectId, volId) {
    var sel = document.getElementById(selectId);
    var volEl = document.getElementById(volId);
    if (!sel || !sel.value) {
        showSaveToast('ℹ️ 請先選擇一個音效檔');
        return;
    }
    var v = volEl ? parseInt(volEl.value || '70', 10) : 70;
    var p = sel.value.replace(/\\/g, '/');
    var url = (p.indexOf(':') !== -1) ? ('file:///' + p) : ('../' + p);
    playSfxFile(url, v);
}

function updateLowHpAlertUIState() {
    var enEl = document.getElementById('lowHpAlertEnabled');
    var wrap = document.getElementById('lowHpSubParamsWrap');
    if (enEl && wrap) {
        setSubGroupEnabled('lowHpSubParamsWrap', !!enEl.checked, true);
    }
}

function onGlobalSfxMuteToggle() {
    var el = document.getElementById('globalSfxMute');
    if (!el || typeof ahk === 'undefined') return;
    try {
        ahk.AhkSaveGlobalSfxMute(el.checked ? 1 : 0);
    } catch (e) {}
    showSaveToast();
}

function onLowHpAlertFieldChange() {
    updateLowHpAlertUIState();
    updateGlobalReadinessBar();
    if (typeof ahk === 'undefined') return;
    var en = document.getElementById('lowHpAlertEnabled');
    var vis = document.getElementById('lowHpAlertVisual');
    var tol = document.getElementById('lowHpAlertTol');
    var mute = document.getElementById('lowHpSafeZoneMute');
    var sfx = document.getElementById('lowHpAlertSfx');
    var vol = document.getElementById('lowHpAlertVol');
    var iv = document.getElementById('lowHpAlertInterval');
    ahk.AhkSaveLowHpAlertConfig(
        (en && en.checked) ? 1 : 0,
        vis ? vis.value : '1',
        sfx ? sfx.value : '',
        vol ? (vol.value || '75') : '75',
        iv ? (iv.value || '1500') : '1500',
        (mute && mute.checked) ? 1 : 0,
        tol ? (tol.value || '24') : '24'
    );
    showSaveToast();
}

function testLowHpAlert() {
    if (typeof ahk === 'undefined') return;
    try {
        ahk.AhkTestLowHpAlert();
    } catch (e) {}
}

var skillHudDebounceTimer = null;
function scheduleSkillHudSave() {
    updateSkillHudUIState();
    if (skillHudDebounceTimer) clearTimeout(skillHudDebounceTimer);
    skillHudDebounceTimer = setTimeout(function () {
        skillHudDebounceTimer = null;
        saveSkillHudConfig(true);
    }, 150);
}

var lowHpDebounceTimer = null;
function scheduleLowHpSave() {
    if (lowHpDebounceTimer) clearTimeout(lowHpDebounceTimer);
    lowHpDebounceTimer = setTimeout(function () {
        lowHpDebounceTimer = null;
        onLowHpAlertFieldChange();
    }, 150);
}

document.addEventListener('DOMContentLoaded', function () {
    ['skillHudSize', 'shSec1', 'shSec2', 'shSec3', 'shPngScale1', 'shPngScale2', 'shPngScale3', 'shHudX1', 'shHudX2', 'shHudX3', 'shHudY1', 'shHudY2', 'shHudY3', 'shVol1', 'shVol2', 'shVol3'].forEach(function (id) {
        var el = document.getElementById(id);
        if (el) el.addEventListener('input', scheduleSkillHudSave);
    });
    ['lowHpAlertVol', 'lowHpAlertInterval'].forEach(function (id) {
        var el = document.getElementById(id);
        if (el) el.addEventListener('input', scheduleLowHpSave);
    });
});

function saveClearBagConfig(silent) {
    if (typeof ahk === 'undefined') return;
    var modeEl = document.getElementById('clearBagMode');
    var mode = modeEl ? modeEl.value : '';
    var ignoreSlots = getClearBagIgnoreSlots();
    var refillEl = document.getElementById('clearBagRefillPortal');
    var refillPortal = (refillEl && refillEl.checked) ? 1 : 0;
    var tolEl = document.getElementById('clearBagTolerance');
    var tolerance = tolEl ? tolEl.value : '14';
    ahk.AhkSaveClearBagConfig(mode, ignoreSlots, refillPortal, silent ? 1 : 0, tolerance);
}

// 點擊格子切換勾選
function toggleBagSlot(slot, event) {
    var cb = document.getElementById('bag_slot_' + slot);
    if (!cb) return;
    cb.checked = !cb.checked;
    onBagSlotChange(slot, event);
}

// 格子狀態變更
function onBagSlotChange(slot, event) {
    if (event) {
        if (event.stopPropagation) event.stopPropagation();
        else event.cancelBubble = true;
    }
    var cb = document.getElementById('bag_slot_' + slot);
    var isChecked = cb ? cb.checked : false;
    setSlotCheckedUI(slot, isChecked);
    saveClearBagConfig(true);
}

function setSlotCheckedUI(slot, isChecked) {
    var cb = document.getElementById('bag_slot_' + slot);
    var box = document.getElementById('bag_slot_box_' + slot);
    if (cb) cb.checked = isChecked;
    if (box) {
        var cls = box.className || '';
        if (isChecked) {
            if (cls.indexOf('checked') === -1) {
                box.className = (cls + ' checked').trim();
            }
        } else {
            box.className = cls.replace(/\bchecked\b/g, '').replace(/\s+/g, ' ').trim();
        }
    }
}

// 取得勾選(保留)的格子字串，以逗號分隔
function getClearBagIgnoreSlots() {
    var ignored = [];
    for (var i = 1; i <= 60; i++) {
        var el = document.getElementById('bag_slot_' + i);
        if (el && el.checked) {
            ignored.push(i);
        }
    }
    return ignored.join(',');
}

// 載入勾選狀態
function loadClearBagIgnoreSlots(str) {
    var set = {};
    if (str) {
        var parts = String(str).split(',');
        for (var i = 0; i < parts.length; i++) {
            var num = parseInt(parts[i].trim(), 10);
            if (!isNaN(num) && num >= 1 && num <= 60) {
                set[num] = true;
            }
        }
    }
    for (var s = 1; s <= 60; s++) {
        setSlotCheckedUI(s, !!set[s]);
    }
}

// 預設快速選擇
function clearBagSelectPreset(preset) {
    for (var s = 1; s <= 60; s++) {
        var el = document.getElementById('bag_slot_' + s);
        var shouldCheck = false;
        var col = Math.floor((s - 1) / 5) + 1; // 1 to 12
        if (preset === 'all') {
            shouldCheck = true;
        } else if (preset === 'clear') {
            shouldCheck = false;
        } else if (preset === 'right1') {
            shouldCheck = (col === 12);
        } else if (preset === 'right2') {
            shouldCheck = (col >= 11);
        } else if (preset === 'invert') {
            shouldCheck = el ? !el.checked : false;
        }
        setSlotCheckedUI(s, shouldCheck);
    }
    saveClearBagConfig(true);
}

//儲存滑鼠連點設定
function saveClickerConfig(silent) {
    if (typeof ahk === 'undefined') return;
    var spd = clampNumericValue(document.getElementById('clickSpeed').value, 20, 2000, 50);
    ahk.AhkSaveClickerConfig(
        document.getElementById('clickMode').value,
        spd,
        silent ? 1 : 0
    );
}

//儲存地雷設置
function saveMineConfig(silent) {
    if (typeof ahk === 'undefined') return;
    var detEl = document.getElementById('detonateKey');
    var md1 = clampNumericValue(document.getElementById('mineDelay1').value, 10, 5000, 300);
    var md2 = clampNumericValue(document.getElementById('mineDelay2').value, 10, 5000, 300);
    var elMm = document.getElementById('mineMode');
    var elMs = document.getElementById('mineStaffMode');
    var mmVal = (elMm && elMm.type === 'checkbox') ? (elMm.checked ? '開啟' : '關閉') : (elMm ? elMm.value : '關閉');
    var msVal = (elMs && elMs.type === 'checkbox') ? (elMs.checked ? '開啟' : '關閉') : (elMs ? elMs.value : '關閉');
    ahk.AhkSaveMineConfig(
        mmVal,
        msVal,
        document.getElementById('mineKey').value,
        md1,
        document.getElementById('smokeKey').value,
        md2,
        silent ? 1 : 0,
        detEl ? detEl.value : 'D'
    );
    updateMineUIState();
    syncMasterSwitches();
}



function updateHudModeUIState() {
    var elChk = document.getElementById('enableStatusHud');
    var elMode = document.getElementById('statusHudMode');
    var elWrap = document.getElementById('statusHudModeWrap');
    if (!elChk || !elMode) return;
    if (!elMode.value) elMode.value = 'icon_text';
    elMode.disabled = !elChk.checked;
    if (elWrap) elWrap.style.opacity = elChk.checked ? '1' : '0.45';
}

function saveHudConfig() {
    var el = document.getElementById('enableStatusHud');
    var elMode = document.getElementById('statusHudMode');
    updateHudModeUIState();
    if (!el || typeof ahk === 'undefined') return;
    ahk.AhkSaveHudConfig(el.checked ? 1 : 0, elMode ? elMode.value : 'icon_text');
    showSaveToast();
}

var lastEffectiveUiScalePct = 100;

function syncUiScaleUI(data) {
    if (!data) return;
    var autoRec = data.autoRecommendedScale || '100';
    var eff = data.effectiveUiScale || autoRec || '100';
    lastEffectiveUiScalePct = parseInt(eff, 10) || 100;

    var autoOpt = document.getElementById('uiScaleAutoOpt');
    if (autoOpt) {
        autoOpt.textContent = '🖥️ 自動依解析度 (建議 ' + autoRec + '%)';
    }
    var sel = document.getElementById('uiScaleSelect');
    if (sel) {
        var targetVal = (data.uiScale !== undefined && data.uiScale !== '') ? String(data.uiScale) : 'auto';
        sel.value = targetVal;
        if (sel.value !== targetVal) sel.value = 'auto';
    }
    var badge = document.getElementById('uiScaleInfoBadge');
    if (badge) {
        var resTxt = data.screenResLabel || '-';
        badge.textContent = '偵測螢幕：' + resTxt + ' → 目前套用：' + lastEffectiveUiScalePct + '%';
    }
}

function onUiScaleChange() {
    var sel = document.getElementById('uiScaleSelect');
    if (!sel || typeof ahk === 'undefined') return;
    try {
        ahk.AhkSaveUiScaleConfig(sel.value || 'auto');
        showSaveToast('✓ 介面縮放比例已套用：' + (sel.value === 'auto' ? '自動' : (sel.value + '%')));
    } catch (e) {}
}

function stepUiScale(dir) {
    var steps = [90, 100, 115, 125, 140, 150, 175, 200, 225];
    var cur = lastEffectiveUiScalePct || 100;
    var nextVal = steps[0];
    if (dir > 0) {
        nextVal = steps[steps.length - 1];
        for (var i = 0; i < steps.length; i++) {
            if (steps[i] > cur) {
                nextVal = steps[i];
                break;
            }
        }
    } else {
        nextVal = steps[0];
        for (var j = steps.length - 1; j >= 0; j--) {
            if (steps[j] < cur) {
                nextVal = steps[j];
                break;
            }
        }
    }
    var sel = document.getElementById('uiScaleSelect');
    if (sel) {
        sel.value = String(nextVal);
        onUiScaleChange();
    }
}

function saveSilentStartupConfig(fromModal) {
    var elMain = document.getElementById('silentStartup');
    var elModal = document.getElementById('silentStartupModalCheck');
    var isOn = fromModal ? (elModal ? elModal.checked : false) : (elMain ? elMain.checked : false);
    if (elMain) elMain.checked = isOn;
    if (elModal) elModal.checked = isOn;
    if (typeof ahk === 'undefined') return;
    try {
        ahk.AhkSaveSilentStartupConfig(isOn ? 1 : 0);
        showSaveToast();
    } catch (e) {}
}

var autoSaveTimers = {};
function bindAutoSavePanel(panelId, saveFn) {
    var panel = document.getElementById(panelId);
    if (!panel) return;
    var els = panel.querySelectorAll('select, input');
    for (var i = 0; i < els.length; i++) {
        (function (el) {
            if (el.getAttribute('data-custom-autosave') === '1') return;
            if (el.tagName === 'SELECT' || el.type === 'checkbox') {
                el.onchange = function () { saveFn(true); showSaveToast(); };
            } else {
                el.onchange = function () { saveFn(true); showSaveToast(); };
                el.onkeyup = function () {
                    if (autoSaveTimers[panelId]) clearTimeout(autoSaveTimers[panelId]);
                    autoSaveTimers[panelId] = setTimeout(function () { saveFn(true); showSaveToast(); }, 300);
                };
            }
        })(els[i]);
    }
}

function flushPendingSaves() {
    var hotkeysOk = true;
    if (isHotkeyDirtyState) {
        hotkeysOk = saveCustomHotkeys();
        if (!hotkeysOk && typeof showSection === 'function') {
            showSection('hotkeys');
        }
    }
    var map = {
        flask: saveFlaskConfig,
        combo: saveComboConfig,
        comboCard: saveComboConfig,
        loop: saveLoopConfig,
        loopCard: saveLoopConfig,
        clicker: saveClickerConfig,
        clickerCard: saveClickerConfig,
        mine: saveMineConfig
    };
    Object.keys(autoSaveTimers).forEach(function (panelId) {
        if (autoSaveTimers[panelId]) {
            clearTimeout(autoSaveTimers[panelId]);
            autoSaveTimers[panelId] = null;
            if (map[panelId]) map[panelId](true);
        }
    });
    if (craftSaveTimer) {
        clearTimeout(craftSaveTimer);
        craftSaveTimer = null;
        saveCraftConfig(true);
    }
    if (typeof poe2SaveTimer !== 'undefined' && poe2SaveTimer) {
        clearTimeout(poe2SaveTimer);
        poe2SaveTimer = null;
        savePoe2Config(true);
    }
    if (typeof quickModeSaveTimer !== 'undefined' && quickModeSaveTimer) {
        clearTimeout(quickModeSaveTimer);
        quickModeSaveTimer = null;
        saveQuickModeConfig(true);
    }
    return hotkeysOk;
}

function closeWindowSafely() {
    flushPendingSaves();
    if (typeof winCtrl !== 'undefined' && winCtrl.Close) {
        winCtrl.Close();
    }
}

if (window.addEventListener) {
    window.addEventListener('DOMContentLoaded', function () {
        initCollapsibleCards();
        populateSkillKeySelects();
        bindAutoSavePanel('flask', saveFlaskConfig);
        bindAutoSavePanel('comboCard', saveComboConfig);
        bindAutoSavePanel('loopCard', saveLoopConfig);
        bindAutoSavePanel('clickerCard', saveClickerConfig);
        bindAutoSavePanel('mine', saveMineConfig);
        document.addEventListener('mousedown', cancelStartupAutoHide, true);
        document.addEventListener('keydown', cancelStartupAutoHide, true);
    });
    window.addEventListener('blur', flushPendingSaves);
    window.addEventListener('beforeunload', flushPendingSaves);
}

//格式化 0xRRGGBB / 0xBBGGRR 色碼為 HTML #RRGGBB 供預覽色塊使用
function formatHexColor(cStr) {
    if (!cStr || cStr === 'error' || cStr === '未設定' || cStr === '-') return '#333';
    var hex = cStr.toString().replace(/^0x/i, '');
    while (hex.length < 6) hex = '0' + hex;
    return '#' + hex;
}

//觸發定位點抓取 (隱藏 UI 視窗，提示使用者按 F7)
function captureAnchorPoint(type, id) {
    if (typeof ahk === 'undefined') return;
    ahk.StartAnchorCapture(type, id);
}

function getAnchorDomPrefix(type) {
    if (type === 'color') return 'c';
    if (type === 'bag') return 'b';
    if (type === 'haggle') return 'h';
    if (type === 'craft') return 'craft';
    if (type === 'portalScroll') return 'portalScroll';
    if (type === 'poe2Bench') return 'poe2b';
    return 'gem';
}

//觸發視覺化定位點預覽 (在畫面上繪製圓點與標籤)
function previewAnchorPoint(type, id) {
    if (typeof ahk === 'undefined') return;
    try {
        ahk.AhkPreviewAnchors(type, (id !== undefined && id !== null) ? id : 0);
    } catch (e) {}
}

//清除單一定位點座標
function clearAnchorPoint(type, id) {
    if (typeof ahk === 'undefined') return;
    try {
        ahk.AhkClearAnchorPoint(type, id);
        showSaveToast('✓ 已清除定位座標');
    } catch (e) {}
}

//根據座標是否已設定，更新預覽與清除按鈕狀態
function updatePreviewAndClearButtons() {
    var singleBtns = document.querySelectorAll('[data-preview-btn], [data-clear-btn]');
    Array.prototype.forEach.call(singleBtns, function (btn) {
        var attr = btn.getAttribute('data-preview-btn') || btn.getAttribute('data-clear-btn') || '';
        var parts = attr.split(':');
        if (parts.length !== 2) return;
        var elId = getAnchorDomPrefix(parts[0]) + parts[1] + '_x';
        var ready = isAnchorCoordReady(elId);
        btn.disabled = !ready;
        btn.style.opacity = ready ? '1' : '0.4';
    });

    var groupMap = {
        'color:0': ['c', [5, 6]],
        'bag:0': ['b', [1, 2]],
        'haggle:0': ['h', [1, 2]],
        'gemSwap:0': ['gem', [1, 2]],
        'poe2Bench:-1': ['poe2b', [1, 5, 6]],
        'poe2Bench:0': ['poe2b', [7, 8, 9, 10, 11, 12]],
        'craft:0': ['craft', [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11]]
    };
    var groupBtns = document.querySelectorAll('[data-preview-group]');
    Array.prototype.forEach.call(groupBtns, function (btn) {
        var key = btn.getAttribute('data-preview-group') || '';
        var spec = groupMap[key];
        if (!spec) return;
        var anyReady = false;
        for (var i = 0; i < spec[1].length; i++) {
            if (isAnchorCoordReady(spec[0] + spec[1][i] + '_x')) {
                anyReady = true;
                break;
            }
        }
        btn.disabled = !anyReady;
        btn.style.opacity = anyReady ? '1' : '0.4';
    });

    updateCoordSummaryBadges();
}

function updateCoordSummaryBadges() {
    var craftBadge = document.getElementById('craftCoordSummaryBadge');
    if (craftBadge) {
        var cReady = 0;
        for (var ci = 1; ci <= 11; ci++) {
            if (isAnchorCoordReady('craft' + ci + '_x')) cReady++;
        }
        craftBadge.textContent = cReady + '/11 已設定';
        craftBadge.className = (cReady > 0)
            ? 'badge bg-success-subtle text-success ms-1'
            : 'badge bg-secondary-subtle text-secondary ms-1';
    }
    var p2Badge = document.getElementById('poe2CoordSummaryBadge');
    if (p2Badge) {
        var p2Ready = 0;
        [7, 8, 9, 10, 11, 12].forEach(function (pi) {
            if (isAnchorCoordReady('poe2b' + pi + '_x')) p2Ready++;
        });
        p2Badge.textContent = p2Ready + '/6 已設定';
        p2Badge.className = (p2Ready > 0)
            ? 'badge bg-success-subtle text-success ms-1'
            : 'badge bg-secondary-subtle text-secondary ms-1';
    }
}

function toggleCoordCard(bodyId, btnId) {
    var body = document.getElementById(bodyId);
    var btn = document.getElementById(btnId);
    if (!body || !btn) return;
    var isHidden = (body.style.display === 'none');
    body.style.display = isHidden ? 'block' : 'none';
    btn.textContent = isHidden ? '🔽 收合' : '▶️ 展開';
}

var CARD_COLLAPSE_STORAGE_KEY = 'sidExileCardCollapseState';

function loadCardCollapseState() {
    try {
        var raw = localStorage.getItem(CARD_COLLAPSE_STORAGE_KEY);
        return raw ? JSON.parse(raw) : {};
    } catch (e) {
        return {};
    }
}

function saveCardCollapseState(stateMap) {
    try {
        localStorage.setItem(CARD_COLLAPSE_STORAGE_KEY, JSON.stringify(stateMap || {}));
    } catch (e) {}
}

function setCardCollapsed(card, collapsed, stateMap) {
    if (!card) return;
    if (collapsed) {
        card.classList.add('card-collapsed');
    } else {
        card.classList.remove('card-collapsed');
    }
    var btn = card.querySelector('.card-collapse-btn');
    if (btn) {
        btn.textContent = collapsed ? '▶️' : '🔽';
        btn.title = collapsed ? '展開此設定區塊' : '收合此設定區塊';
    }
    var key = card.getAttribute('data-collapse-key');
    if (key && stateMap) {
        stateMap[key] = collapsed ? 1 : 0;
        saveCardCollapseState(stateMap);
    }
}

function initCollapsibleCards() {
    var stateMap = loadCardCollapseState();
    var skipIds = { systemStatusCard: 1, craftLastRunCard: 1, poe2LastRunCard: 1 };
    var panels = document.querySelectorAll('.panel');
    Array.prototype.forEach.call(panels, function (panel) {
        if (panel.id === 'links') return;
        var cards = panel.querySelectorAll('.card');
        Array.prototype.forEach.call(cards, function (card, idx) {
            if (card.id && skipIds[card.id]) return;
            if (card.querySelector('.card-titlebar')) return;
            var body = null;
            for (var c = 0; c < card.children.length; c++) {
                if (card.children[c].classList && card.children[c].classList.contains('card-body')) {
                    body = card.children[c];
                    break;
                }
            }
            if (!body) return;

            var titleEl = body.querySelector('h6.card-title');
            if (!titleEl) return;

            var collapseKey = card.id ? ('card_' + card.id) : ('panel_' + (panel.id || 'p') + '_' + idx);
            card.setAttribute('data-collapse-key', collapseKey);

            var titleBar = document.createElement('div');
            titleBar.className = 'card-titlebar';

            var mainWrap = document.createElement('div');
            mainWrap.className = 'card-titlebar-main';

            var actionsWrap = document.createElement('div');
            actionsWrap.className = 'card-titlebar-actions';

            // Find the top header container inside card-body if titleEl is wrapped in a d-flex row
            var firstChild = body.firstElementChild;
            if (firstChild && firstChild !== titleEl && firstChild.contains(titleEl) && firstChild.classList.contains('d-flex')) {
                var subKids = [];
                for (var sk = 0; sk < firstChild.children.length; sk++) {
                    subKids.push(firstChild.children[sk]);
                }
                if (subKids.length >= 2) {
                    mainWrap.appendChild(subKids[0]);
                    for (var ak = 1; ak < subKids.length; ak++) {
                        // Remove redundant legacy toggleCoordCard buttons since titlebar provides unified collapse
                        if (subKids[ak].id === 'btnToggleHotkeysGrid' || subKids[ak].id === 'btnToggleCraftCoords' || subKids[ak].id === 'btnTogglePoe2Coords') {
                            if (subKids[ak].parentNode) subKids[ak].parentNode.removeChild(subKids[ak]);
                            continue;
                        }
                        var legacyBtn = subKids[ak].querySelector ? subKids[ak].querySelector('#btnToggleHotkeysGrid, #btnToggleCraftCoords, #btnTogglePoe2Coords') : null;
                        if (legacyBtn && legacyBtn.parentNode) {
                            legacyBtn.parentNode.removeChild(legacyBtn);
                        }
                        actionsWrap.appendChild(subKids[ak]);
                    }
                } else {
                    mainWrap.appendChild(firstChild);
                }
                if (firstChild.parentNode === body && firstChild.children.length === 0) {
                    body.removeChild(firstChild);
                }
            } else {
                titleEl.classList.remove('mb-2', 'mb-3');
                titleEl.classList.add('mb-0');
                mainWrap.appendChild(titleEl);
            }

            // Ensure legacy inner collapse wrappers stay open so .card-body controls collapse cleanly
            ['hotkeysGridBody', 'craftCoordsBody', 'poe2CoordsBody'].forEach(function (legacyId) {
                var leg = card.querySelector('#' + legacyId);
                if (leg) leg.style.display = 'block';
            });

            var collapseBtn = document.createElement('button');
            collapseBtn.type = 'button';
            collapseBtn.className = 'card-collapse-btn';
            collapseBtn.textContent = '🔽';
            collapseBtn.title = '收合此設定區塊';
            actionsWrap.appendChild(collapseBtn);

            titleBar.appendChild(mainWrap);
            titleBar.appendChild(actionsWrap);
            card.insertBefore(titleBar, body);

            titleBar.addEventListener('click', function (ev) {
                var t = ev.target;
                if (t && t.closest) {
                    var interactive = t.closest('button, a, input, select, textarea, label');
                    if (interactive && interactive !== collapseBtn) return;
                }
                var isNowCollapsed = !card.classList.contains('card-collapsed');
                setCardCollapsed(card, isNowCollapsed, stateMap);
            });

            if (stateMap[collapseKey] === 1) {
                setCardCollapsed(card, true, null);
            }
        });
    });
}

function validateRuleTextarea(textareaId, errId) {
    var ta = document.getElementById(textareaId);
    var errEl = document.getElementById(errId);
    if (!ta || !errEl) return true;
    var raw = ta.value || '';
    var lines = raw.split(/\r?\n/);
    var errs = [];
    for (var i = 0; i < lines.length; i++) {
        var ln = lines[i].replace(/^\s+|\s+$/g, '');
        if (!ln) continue;
        ln = ln.replace(/\(\s*(>=|<=|>|<|==|=)\s*[+-]?\d+(?:\.\d+)?\s*\)$/, '').replace(/^\s+|\s+$/g, '');
        if (!ln) continue;
        var rePattern = null;
        if (ln.indexOf('re:') === 0) {
            rePattern = ln.substring(3);
        } else if (ln.indexOf('.*') !== -1 || ln.indexOf('|') !== -1 || ln.indexOf('\\d') !== -1) {
            rePattern = ln;
        }
        if (rePattern !== null) {
            try {
                new RegExp(rePattern);
            } catch (e) {
                errs.push('第 ' + (i + 1) + ' 行正則語法異常');
            }
        }
    }
    var baseCls = (ta.className || '').replace(/\bis-regex-invalid\b/g, '').replace(/\s+/g, ' ').replace(/^\s+|\s+$/g, '');
    if (errs.length > 0) {
        ta.className = baseCls + ' is-regex-invalid';
        errEl.textContent = '⚠️ ' + errs.join('；');
        errEl.className = 'regex-err-msg show';
        return false;
    }
    ta.className = baseCls;
    errEl.textContent = '';
    errEl.className = 'regex-err-msg';
    return true;
}

function validateAllRuleTextareas() {
    validateRuleTextarea('craftWhitelist', 'craftWhitelistErr');
    validateRuleTextarea('craftBlacklist', 'craftBlacklistErr');
    validateRuleTextarea('poe2Whitelist', 'poe2WhitelistErr');
    validateRuleTextarea('poe2Blacklist', 'poe2BlacklistErr');
}

//由 AHK 抓取完成後回呼更新 UI 表格項目
function updateAnchorPoint(type, id, x, y, color) {
    var prefix = getAnchorDomPrefix(type);
    var elX = document.getElementById(prefix + id + '_x');
    var elY = document.getElementById(prefix + id + '_y');
    var elC = document.getElementById(prefix + id + '_c');
    var elBox = document.getElementById(prefix + id + '_box');

    var valX = (x !== undefined && x !== null && x !== 'error' && x !== '' && x !== '0' && x !== 0) ? x : '未設定';
    var valY = (y !== undefined && y !== null && y !== 'error' && y !== '' && y !== '0' && y !== 0) ? y : '未設定';
    var valC = (color !== undefined && color !== null && color !== 'error' && color !== '') ? color : '未設定';

    if (elX) elX.textContent = valX;
    if (elY) elY.textContent = valY;
    if (elC) elC.textContent = valC;
    if (elBox) elBox.style.backgroundColor = formatHexColor(valC);
    updateAnchorHealthUI();
    updatePreviewAndClearButtons();
}

// 儲存寶石副手切換設定
function saveGemSwapConfig() {
    var el = document.getElementById('gemWeaponSwap');
    if (!el || typeof ahk === 'undefined') return;
    ahk.AhkSaveGemSwapConfig(el.checked ? 1 : 0);
    showSaveToast();
}

// 儲存自動洗詞設置
var craftSaveTimer = null;

function saveCraftConfig(silent) {
    if (typeof ahk === 'undefined') return;
    var elSock = document.getElementById('craftTargetSockets');
    var elLink = document.getElementById('craftTargetLinks');
    var elR = document.getElementById('craftColorR');
    var elG = document.getElementById('craftColorG');
    var elB = document.getElementById('craftColorB');
    var maxTries = clampNumericValue(document.getElementById('craftMaxTries').value, 1, 99999, 200);
    var craftDel = clampNumericValue(document.getElementById('craftDelay').value, 40, 5000, 120);
    ahk.AhkSaveCraftConfig(
        document.getElementById('craftScope').value,
        document.getElementById('craftMode').value,
        document.getElementById('craftMatchLogic').value,
        document.getElementById('craftUseVaal').checked ? 1 : 0,
        maxTries,
        craftDel,
        document.getElementById('craftWhitelist').value,
        document.getElementById('craftBlacklist').value,
        silent ? 1 : 0,
        elSock ? elSock.value : 6,
        elLink ? elLink.value : 6,
        elR ? elR.value : 0,
        elG ? elG.value : 0,
        elB ? elB.value : 0
    );
    if (silent) showSaveToast();
}

function updateCraftUIHints() {
    var elScope = document.getElementById('craftScope');
    var elMode = document.getElementById('craftMode');
    var elVaal = document.getElementById('craftUseVaal');
    var elBatchHint = document.getElementById('craftBatchHint');
    var elSockOpts = document.getElementById('craftSocketOptions');
    var elSockGrp = document.getElementById('craftSocketsGroup');
    var elLinkGrp = document.getElementById('craftLinksGroup');
    var elColorGrp = document.getElementById('craftColorsGroup');
    var elRulesCard = document.getElementById('craftRulesCard');
    if (!elScope || !elMode) return;

    var scope = elScope.value;
    var mode = elMode.value;
    var useVaal = elVaal ? elVaal.checked : false;
    var isSocketMode = (mode === '工匠石模式' || mode === '連結石模式' || mode === '幻色石模式');

    if (elBatchHint) {
        elBatchHint.style.display = (scope === '批次洗背包地圖') ? 'block' : 'none';
    }
    if (elSockOpts) elSockOpts.style.display = isSocketMode ? 'block' : 'none';
    if (elSockGrp) elSockGrp.style.display = (mode === '工匠石模式') ? 'block' : 'none';
    if (elLinkGrp) elLinkGrp.style.display = (mode === '連結石模式') ? 'block' : 'none';
    if (elColorGrp) elColorGrp.style.display = (mode === '幻色石模式') ? 'block' : 'none';
    if (elRulesCard) elRulesCard.style.display = isSocketMode ? 'none' : 'block';

    var reqMap = {};
    if (scope === '單一目標格') reqMap[1] = '★ 必填';
    if (mode === '改造石模式' || mode === '改造+增幅模式') {
        reqMap[2] = '★ 必填';
        reqMap[3] = '★ 必填';
        reqMap[4] = '★ 必填';
        reqMap[5] = '★ 必填';
    } else if (mode === '點金+重鑄模式') {
        reqMap[5] = '★ 必填';
        reqMap[7] = '★ 必填';
    } else if (mode === '混沌石模式') {
        reqMap[6] = '★ 必填';
    } else if (mode === '工匠石模式') {
        reqMap[9] = '★ 必填';
    } else if (mode === '連結石模式') {
        reqMap[10] = '★ 必填';
    } else if (mode === '幻色石模式') {
        reqMap[11] = '★ 必填';
    }
    if (useVaal) reqMap[8] = '★ 必填';

    for (var i = 1; i <= 11; i++) {
        var row = document.getElementById('craftRow' + i);
        var badge = document.getElementById('craftReq' + i);
        if (row) {
            if (reqMap[i]) row.className = 'craft-row-required';
            else row.className = '';
        }
        if (badge) {
            badge.textContent = reqMap[i] || '';
        }
    }
}

function onCraftOptionChange() {
    updateCraftUIHints();
    validateRuleTextarea('craftWhitelist', 'craftWhitelistErr');
    validateRuleTextarea('craftBlacklist', 'craftBlacklistErr');
    saveCraftConfig(true);
}

function onCraftTextChange() {
    validateRuleTextarea('craftWhitelist', 'craftWhitelistErr');
    validateRuleTextarea('craftBlacklist', 'craftBlacklistErr');
    if (craftSaveTimer) clearTimeout(craftSaveTimer);
    craftSaveTimer = setTimeout(function () {
        saveCraftConfig(true);
    }, 300);
}

var craftPresetsCache = {};

function renderCraftPresets(presets) {
    var sel = document.getElementById('craftPresetSelect');
    if (!sel) return;
    var prevVal = sel.value;
    craftPresetsCache = {};
    sel.innerHTML = '<option value="">-- 請選擇詞綴群組 --</option>';
    if (Array.isArray(presets)) {
        presets.forEach(function (p) {
            if (!p || !p.name) return;
            craftPresetsCache[p.name] = p;
            var opt = document.createElement('option');
            opt.value = p.name;
            opt.textContent = p.name;
            sel.appendChild(opt);
        });
    }
    if (prevVal && craftPresetsCache[prevVal]) {
        sel.value = prevVal;
    }
}

function onCraftPresetSelect() {
    var sel = document.getElementById('craftPresetSelect');
    var nameInput = document.getElementById('craftPresetName');
    if (!sel) return;
    var name = sel.value;
    if (!name || !craftPresetsCache[name]) return;
    var p = craftPresetsCache[name];
    if (nameInput) nameInput.value = name;
    var elWL = document.getElementById('craftWhitelist');
    var elBL = document.getElementById('craftBlacklist');
    var elLogic = document.getElementById('craftMatchLogic');
    if (elWL) elWL.value = p.wl || '';
    if (elBL) elBL.value = p.bl || '';
    if (elLogic && p.logic) elLogic.value = p.logic;
    validateRuleTextarea('craftWhitelist', 'craftWhitelistErr');
    validateRuleTextarea('craftBlacklist', 'craftBlacklistErr');
    saveCraftConfig(true);
}

function refreshCraftPresets(presetsJson, selectedName) {
    try {
        var list = (typeof presetsJson === 'string') ? JSON.parse(presetsJson) : presetsJson;
        renderCraftPresets(list);
        var sel = document.getElementById('craftPresetSelect');
        if (sel && selectedName && craftPresetsCache[selectedName]) {
            sel.value = selectedName;
        }
    } catch (e) {}
}

function saveCraftPreset() {
    if (typeof ahk === 'undefined') return;
    var nameInput = document.getElementById('craftPresetName');
    var name = nameInput ? nameInput.value.trim() : '';
    if (!name) {
        showSaveToast('⚠️ 請先輸入群組名稱！', true);
        return;
    }
    ahk.AhkSaveCraftPreset(
        name,
        document.getElementById('craftWhitelist').value,
        document.getElementById('craftBlacklist').value,
        document.getElementById('craftMatchLogic').value
    );
}

function deleteCraftPreset() {
    if (typeof ahk === 'undefined') return;
    var sel = document.getElementById('craftPresetSelect');
    var nameInput = document.getElementById('craftPresetName');
    var name = (sel && sel.value) ? sel.value : (nameInput ? nameInput.value.trim() : '');
    if (!name) {
        showSaveToast('⚠️ 請先選擇或輸入要刪除的群組名稱！', true);
        return;
    }
    ahk.AhkDeleteCraftPreset(name);
    if (nameInput && nameInput.value.trim() === name) nameInput.value = '';
}

function showStartupModal() {
    startupAutoHideArmed = true;
    var el = document.getElementById('startupModal');
    if (el) {
        el.style.display = 'block';
        el.classList.add('show');
        el.style.backgroundColor = 'rgba(0, 0, 0, 0.7)';
    }
}

function hideStartupModal() {
    cancelStartupAutoHide();
    var el = document.getElementById('startupModal');
    if (el) {
        el.classList.remove('show');
        el.style.display = 'none';
    }
}

function showExitModal() {
    var el = document.getElementById('exitModal');
    if (el) {
        el.style.display = 'block';
        el.classList.add('show');
        el.style.backgroundColor = 'rgba(0, 0, 0, 0.7)';
    }
}

function hideExitModal() {
    var el = document.getElementById('exitModal');
    if (el) {
        el.classList.remove('show');
        el.style.display = 'none';
    }
}

function dryRunCraftRules(scopeMode) {
    if (typeof ahk === 'undefined') return;
    var ok = true;
    if (scopeMode === 'poe1') {
        ok = validateRuleTextarea('craftWhitelist', 'craftWhitelistErr') && validateRuleTextarea('craftBlacklist', 'craftBlacklistErr');
        if (!ok) {
            showSaveToast('⚠️ 請先修正白名單／黑名單內的紅色正則語法錯誤！', true);
            return;
        }
        saveCraftConfig(true);
    } else {
        ok = validateRuleTextarea('poe2Whitelist', 'poe2WhitelistErr') && validateRuleTextarea('poe2Blacklist', 'poe2BlacklistErr');
        if (!ok) {
            showSaveToast('⚠️ 請先修正白名單／黑名單內的紅色正則語法錯誤！', true);
            return;
        }
        savePoe2Config(true);
    }
    try {
        ahk.AhkDryRunCraftRules(scopeMode);
    } catch (e) {}
}

var poe2SaveTimer = null;

function setDisplay(id, visible, displayVal) {
    var el = document.getElementById(id);
    if (!el) return;
    el.style.display = visible ? (displayVal || '') : 'none';
}

function updatePoe2UIHints() {
    var elMode = document.getElementById('poe2Mode');
    if (!elMode) return;
    var mode = elMode.value;
    var elAlch = document.getElementById('poe2UseAlch');
    var elRegal = document.getElementById('poe2AddRegalExalt');
    var elAlchExaltFull = document.getElementById('poe2AlchExaltFull');
    var elVaal = document.getElementById('poe2UseVaal');
    var alchExaltFull = elAlchExaltFull ? elAlchExaltFull.checked : false;
    var useAlch = alchExaltFull || (elAlch ? elAlch.checked : false);
    var addRegal = (!alchExaltFull) && (elRegal ? elRegal.checked : false);
    var useVaal = elVaal ? elVaal.checked : false;

    if (elAlch) elAlch.disabled = alchExaltFull;
    if (elRegal) elRegal.disabled = alchExaltFull;
    var elTargetMods = document.getElementById('poe2TargetMods');
    if (elTargetMods) elTargetMods.disabled = alchExaltFull;

    var isWaystone = (mode === '換界石加工');
    var isBaseFilter = (mode === '底材蛻變增幅篩選');

    setDisplay('poe2MinTierWrap', isWaystone, 'inline-block');
    setDisplay('poe2TargetModsWrap', isWaystone, 'inline-block');
    setDisplay('poe2MatchLogicWrap', isWaystone || isBaseFilter, 'inline-block');
    setDisplay('poe2MaxTriesWrap', isWaystone, 'inline-block');
    setDisplay('poe2DelayWrap', true, 'inline-block');
    setDisplay('poe2WaystoneOptsWrap', isWaystone, '');
    setDisplay('poe2RulesCard', isWaystone || isBaseFilter, '');

    var elHint = document.getElementById('poe2ModeHint');
    if (elHint) {
        if (isWaystone && alchExaltFull) elHint.textContent = '💡 點金＋崇高滿詞：自動挑出達標 Tier 換界石，白／藍直接點金並過濾黑名單後，自動補崇高至 6 詞（免設富豪石）。';
        else if (isWaystone) elHint.textContent = '💡 換界石加工：自動挑出達標 Tier 換界石，勾選點金時白／藍皆直接點金，再依白／黑名單與目標詞數補富豪／崇高（及可選瓦爾）。';
        else elHint.textContent = '💡 底材蛻變增幅篩選：白名單留空＝純流水線模式，自動將背包未保留格的白裝點蛻變、1 詞藍裝補增幅並處理整包；若有填白名單則命中目標詞即停止並音效提示。';
    }

    var reqMap = {};
    if (isWaystone) {
        if (alchExaltFull) {
            reqMap[9] = '★ 必填';
            reqMap[11] = '★ 必填';
        } else {
            if (useAlch) {
                reqMap[9] = '★ 必填';
            } else {
                reqMap[7] = '★ 必填';
                reqMap[8] = '★ 必填';
            }
            if (addRegal) {
                reqMap[10] = '★ 必填';
                reqMap[11] = '★ 必填';
            }
        }
        if (useVaal) {
            reqMap[12] = '★ 必填';
        }
    } else if (isBaseFilter) {
        reqMap[7] = '★ 必填';
        reqMap[8] = '★ 必填';
    }

    [7, 8, 9, 10, 11, 12].forEach(function (i) {
        var row = document.getElementById('poe2Row' + i);
        var badge = document.getElementById('poe2Req' + i);
        if (row) row.className = reqMap[i] ? 'craft-row-required' : '';
        if (badge) badge.textContent = reqMap[i] || '';
    });
}

function startBatchCapture(type) {
    if (typeof ahk === 'undefined') return;
    var targetIds = (type === 'craft') ? [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11] : [7, 8, 9, 10, 11, 12];
    var prefix = (type === 'craft') ? 'craftReq' : 'poe2Req';
    var anchorPrefix = (type === 'craft') ? 'craft' : 'poe2b';
    var requiredIds = [];
    var missingIds = [];
    targetIds.forEach(function (id) {
        var badge = document.getElementById(prefix + id);
        if (badge && badge.textContent) {
            requiredIds.push(id);
            if (!isAnchorCoordReady(anchorPrefix + id + '_x')) {
                missingIds.push(id);
            }
        }
    });
    if (requiredIds.length === 0) {
        showSaveToast('⚠️ 目前選擇的模式沒有需要連續抓取的必填座標項目！', true);
        return;
    }
    var ids = (missingIds.length > 0 && missingIds.length < requiredIds.length) ? missingIds : requiredIds;
    if (missingIds.length > 0 && missingIds.length < requiredIds.length) {
        showSaveToast('⚡ 將只補抓尚未設定的 ' + missingIds.length + ' 個必填座標（Tab 可略過）');
    }
    try {
        ahk.StartBatchAnchorCapture(type, ids.join(','));
    } catch (e) {}
}

function savePoe2Config(silent) {
    if (typeof ahk === 'undefined') return;
    try {
        var p2Tries = clampNumericValue(document.getElementById('poe2MaxTries').value, 1, 99999, 120);
        var p2Delay = clampNumericValue(document.getElementById('poe2Delay').value, 40, 5000, 120);
        var elFull = document.getElementById('poe2AlchExaltFull');
        ahk.AhkSavePoe2Config(
            document.getElementById('poe2Mode').value,
            document.getElementById('poe2MinTier').value,
            document.getElementById('poe2UseAlch').checked ? 1 : 0,
            document.getElementById('poe2AddRegalExalt').checked ? 1 : 0,
            document.getElementById('poe2TargetMods').value,
            document.getElementById('poe2UseVaal').checked ? 1 : 0,
            p2Tries,
            p2Delay,
            document.getElementById('poe2MatchLogic').value,
            document.getElementById('poe2Whitelist').value,
            document.getElementById('poe2Blacklist').value,
            silent ? 1 : 0,
            (elFull && elFull.checked) ? 1 : 0
        );
        if (silent) showSaveToast();
    } catch (e) {}
}

function onPoe2OptionChange() {
    updatePoe2UIHints();
    validateRuleTextarea('poe2Whitelist', 'poe2WhitelistErr');
    validateRuleTextarea('poe2Blacklist', 'poe2BlacklistErr');
    savePoe2Config(true);
}

function onPoe2TextChange() {
    validateRuleTextarea('poe2Whitelist', 'poe2WhitelistErr');
    validateRuleTextarea('poe2Blacklist', 'poe2BlacklistErr');
    if (poe2SaveTimer) clearTimeout(poe2SaveTimer);
    poe2SaveTimer = setTimeout(function () {
        savePoe2Config(true);
    }, 300);
}

//載入時同步資料
window.onload = function () {
    initHotkeyRecorder();
    setTimeout(syncDataFromAHK, 200);
};