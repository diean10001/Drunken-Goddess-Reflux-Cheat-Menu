-- PukeyCheatMenu: 《酒鬼女神的酒诡》/ Drunken Goddess Reflux Cheat Menu Mod (F1 Toggle)
-- Bilingual (中文 / English) with auto-detection + 1-click switch
-- Features: Anti-Vomit Lock / Glass X-Ray / Add Opponent Alcohol (+5/+10/+30) / Normal & Overkill Drunk / Card Spawner

local MOD_NAME = "PukeyCheatMenu"
local LOG_PREFIX = "[" .. MOD_NAME .. "] "

local function log(msg)
    print(LOG_PREFIX .. tostring(msg) .. "\n")
end

local function safe(fn, ...)
    local ok, a, b, c = pcall(fn, ...)
    if ok then return a, b, c end
    return nil
end

-- ============================================================
-- 清理热重载残留的旧 UI
-- ============================================================
if _G.__PG_CHEAT_OLD then
    local old = _G.__PG_CHEAT_OLD
    old.dead = true
    if old.loopHandle then
        pcall(CancelDelayedAction, old.loopHandle)
    end
    ExecuteInGameThread(function()
        safe(function() if old.menuWidget and old.menuWidget:IsValid() then old.menuWidget:RemoveFromParent() end end)
        safe(function() if old.xrayWidget and old.xrayWidget:IsValid() then old.xrayWidget:RemoveFromParent() end end)
    end)
end

-- ============================================================
-- 双语文本表 (zh / en)
-- ============================================================
local I18N = {
    zh = {
        title               = "酒诡作弊菜单 [F1]",
        langBtn             = " EN ",
        loading             = "读取状态中...",
        waiting             = "等待进入对局...",
        waitingCoinsFmt     = "硬币 %d  |  未在对局中",
        notInMatch          = "未在对局中",
        noProgress          = "无法获取玩家进度",
        statusFmt           = "我方 %d/%d | 梵 %d/%d%s | 硬币 %d",
        overkillTag         = " [超醉]",
        cupsNone            = "桌上酒杯：暂无",
        cupsPrefix          = "酒杯：",
        cupItemFmt          = "%d号:%s",
        antiVomitOn         = "防呕吐锁：已开启",
        antiVomitOff        = "防呕吐锁：已关闭",
        antiVomitToastOn    = "防呕吐锁已开启（醉意最高锁在上限）",
        antiVomitToastOff   = "防呕吐锁已关闭",
        xrayOn              = "透视酒杯：已开启",
        xrayOff             = "透视酒杯：已关闭",
        xrayToastOn         = "透视酒杯已开启（隐藏菜单也生效）",
        xrayToastOff        = "透视酒杯已关闭",
        secAddAlc           = "对手叠加酒精",
        addAlcToastFmt      = "对手醉意 +%d → %d / %d",
        secDrunk            = "一键灌醉对手",
        btnNormalDrunk      = "普通灌醉",
        btnOverkillDrunk    = "  超醉  ",
        normalToastFmt      = "普通灌醉已就绪 (%d/%d)，干杯即胜",
        overkillToastFmt    = "超醉已就绪 (%d/%d)，干杯即触发超醉",
        secAddCoin          = "一键增加硬币",
        addCoinToastFmt     = "硬币 +%d → 当前 %d",
        cardsCollapsed      = "自选卡牌  ▸",
        cardsExpanded       = "自选卡牌  ▾",
        specialCollapsed    = "特殊卡 (恶魔之肝/烂醉) ▸",
        specialExpanded     = "特殊卡 (恶魔之肝/烂醉) ▾",
        cardLoadFail        = "加载卡牌失败: ",
        cardAdded           = "已加入手牌：",
        btnErr              = "执行出错，请查看日志",
    },
    en = {
        title               = "Drunken Goddess Menu [F1]",
        langBtn             = " 中文 ",
        loading             = "Loading status...",
        waiting             = "Waiting for match...",
        waitingCoinsFmt     = "Coins %d  |  Not in match",
        notInMatch          = "Not in a match",
        noProgress          = "Progress subsystem unavailable",
        statusFmt           = "You %d/%d | Fam %d/%d%s | Coins %d",
        overkillTag         = " [OVERKILL]",
        cupsNone            = "Glasses: None",
        cupsPrefix          = "Glasses: ",
        cupItemFmt          = "#%d:%s",
        antiVomitOn         = "Anti-Vomit Lock: ON",
        antiVomitOff        = "Anti-Vomit Lock: OFF",
        antiVomitToastOn    = "Anti-Vomit ON (capped at max alcohol)",
        antiVomitToastOff   = "Anti-Vomit OFF",
        xrayOn              = "Glass X-Ray: ON",
        xrayOff             = "Glass X-Ray: OFF",
        xrayToastOn         = "X-Ray ON (stays visible when menu hidden)",
        xrayToastOff        = "X-Ray OFF",
        secAddAlc           = "Add Alcohol to Opponent (Fam)",
        addAlcToastFmt      = "Fam Alcohol +%d -> %d / %d",
        secDrunk            = "Instant Drunk Opponent",
        btnNormalDrunk      = "Normal Win",
        btnOverkillDrunk    = " Overkill ",
        normalToastFmt      = "Normal bust ready (%d/%d) - cheer to win",
        overkillToastFmt    = "Overkill ready (%d/%d) - cheer to overkill",
        secAddCoin          = "Add Coins",
        addCoinToastFmt     = "Coins +%d -> Now %d",
        cardsCollapsed      = "Spawn Cards  ▸",
        cardsExpanded       = "Spawn Cards  ▾",
        specialCollapsed    = "Special Cards (Liver/Drunk) ▸",
        specialExpanded     = "Special Cards (Liver/Drunk) ▾",
        cardLoadFail        = "Failed to load card: ",
        cardAdded           = "Added to hand: ",
        btnErr              = "Action error, check UE4SS.log",
    },
}

local STATE = {
    dead = false,
    lang = nil,
    menuOpen = false,
    cardsExpanded = false,
    showSpecialCards = false,
    antiVomit = false,
    xrayEnabled = false,
    famNormalClamp = false,

    -- 防呕吐锁内部状态
    clampGuard = false,
    loopHandle = nil,
    cachedMG = nil,
    cachedPP = nil,
    lastStatusStr = nil,
    lastCupsStr = nil,
    lastCupsVisible = nil,

    -- UI 引用
    menuWidget = nil,
    xrayWidget = nil,
    xrayCanvas = nil,
    xrayTags = {},
    buttons = {},
    cardButtonRefs = {},
    titleText = nil,
    langBtnText = nil,
    statusText = nil,
    cupsText = nil,
    toastText = nil,
    toastUntil = 0,
    antiVomitBtnText = nil,
    antiVomitBtn = nil,
    xrayBtnText = nil,
    xrayBtn = nil,
    secAddAlcText = nil,
    secDrunkText = nil,
    secAddCoinText = nil,
    normalDrunkText = nil,
    overkillDrunkText = nil,
    cardsToggleText = nil,
    cardsPanel = nil,
    specialToggleText = nil,
    specialCardsPanel = nil,

    -- 鼠标光标恢复
    savedCursor = nil,
}
_G.__PG_CHEAT_OLD = STATE

-- ============================================================
-- 全部酒诡卡清单 (DA_SkillItemV2_*)
-- ============================================================
local ACTIVE_CARDS = {
    { path = "/Game/Bacchus/Gameplay/MainGame/SkillItem/DA_SkillItemV2_0001.DA_SkillItemV2_0001", zh = "查验",       en = "Check" },
    { path = "/Game/Bacchus/Gameplay/MainGame/SkillItem/DA_SkillItemV2_0002.DA_SkillItemV2_0002", zh = "双杯双饮",   en = "Double Drink" },
    { path = "/Game/Bacchus/Gameplay/MainGame/SkillItem/DA_SkillItemV2_0003.DA_SkillItemV2_0003", zh = "冷静",       en = "Cool Off" },
    { path = "/Game/Bacchus/Gameplay/MainGame/SkillItem/DA_SkillItemV2_0004.DA_SkillItemV2_0004", zh = "恶魔的祝福", en = "Devil Blessing" },
    { path = "/Game/Bacchus/Gameplay/MainGame/SkillItem/DA_SkillItemV2_0005.DA_SkillItemV2_0005", zh = "错乱之钟",   en = "Chaos Clock" },
    { path = "/Game/Bacchus/Gameplay/MainGame/SkillItem/DA_SkillItemV2_0006.DA_SkillItemV2_0006", zh = "碎杯破局",   en = "Break Glass" },
    { path = "/Game/Bacchus/Gameplay/MainGame/SkillItem/DA_SkillItemV2_0007.DA_SkillItemV2_0007", zh = "兴奋剂",     en = "Stimulant" },
    { path = "/Game/Bacchus/Gameplay/MainGame/SkillItem/DA_SkillItemV2_0008.DA_SkillItemV2_0008", zh = "天堂地狱",   en = "Heaven & Hell" },
    { path = "/Game/Bacchus/Gameplay/MainGame/SkillItem/DA_SkillItemV2_0009.DA_SkillItemV2_0009", zh = "呕吐之吻",   en = "Vomit Kiss" },
    { path = "/Game/Bacchus/Gameplay/MainGame/SkillItem/DA_SkillItemV2_0010.DA_SkillItemV2_0010", zh = "重置一饮",   en = "Reset Drink" },
}

local SPECIAL_CARDS = {
    { path = "/Game/Bacchus/Gameplay/MainGame/SkillItem/DA_SkillItemV2_0101.DA_SkillItemV2_0101", zh = "恶魔之肝 Lv.1", en = "Devil Liver Lv.1" },
    { path = "/Game/Bacchus/Gameplay/MainGame/SkillItem/DA_SkillItemV2_0102.DA_SkillItemV2_0102", zh = "恶魔之肝 Lv.2", en = "Devil Liver Lv.2" },
    { path = "/Game/Bacchus/Gameplay/MainGame/SkillItem/DA_SkillItemV2_0103.DA_SkillItemV2_0103", zh = "恶魔之肝 Lv.3", en = "Devil Liver Lv.3" },
    { path = "/Game/Bacchus/Gameplay/MainGame/SkillItem/DA_SkillItemV2_0104.DA_SkillItemV2_0104", zh = "恶魔之肝 MAX",  en = "Devil Liver MAX" },
    { path = "/Game/Bacchus/Gameplay/MainGame/SkillItem/DA_SkillItemV2_0201.DA_SkillItemV2_0201", zh = "烂醉 Lv.1",     en = "Wasted Lv.1" },
    { path = "/Game/Bacchus/Gameplay/MainGame/SkillItem/DA_SkillItemV2_0202.DA_SkillItemV2_0202", zh = "烂醉 Lv.2",     en = "Wasted Lv.2" },
    { path = "/Game/Bacchus/Gameplay/MainGame/SkillItem/DA_SkillItemV2_0203.DA_SkillItemV2_0203", zh = "烂醉 Lv.3",     en = "Wasted Lv.3" },
    { path = "/Game/Bacchus/Gameplay/MainGame/SkillItem/DA_SkillItemV2_0204.DA_SkillItemV2_0204", zh = "烂醉 MAX",      en = "Wasted MAX" },
}

local function detectLanguage()
    local culture = nil
    safe(function()
        local kil = StaticFindObject("/Script/Engine.Default__KismetInternationalizationLibrary")
        if kil and kil:IsValid() then
            local c = kil:GetCurrentLanguage()
            if type(c) == "string" and c ~= "" then
                culture = c:lower()
            elseif c ~= nil then
                local s = safe(function() return c:ToString() end)
                if s and s ~= "" then culture = s:lower() end
            end
        end
    end)
    if not culture then
        safe(function()
            local da = StaticFindObject(ACTIVE_CARDS[1].path)
            if da and da:IsValid() then
                local s = da.ItemName:ToString()
                if s and (s:find("查") or s:find("驗")) then
                    culture = "zh"
                end
            end
        end)
    end
    if culture and culture:sub(1, 2) == "zh" then
        return "zh"
    end
    return "en"
end

local function L(key)
    if not STATE.lang then STATE.lang = detectLanguage() end
    local tbl = I18N[STATE.lang] or I18N.en
    return tbl[key] or I18N.en[key] or key
end

local function getCardLabel(ci)
    local da = StaticFindObject(ci.path)
    if da and da:IsValid() then
        local s = safe(function() return da.ItemName:ToString() end)
        if s and s ~= "" then
            local hasNonAscii = (s:find("[\128-\255]") ~= nil)
            if STATE.lang == "en" and not hasNonAscii then
                return s
            elseif STATE.lang == "zh" and hasNonAscii then
                return s
            end
        end
    end
    return (STATE.lang == "zh") and ci.zh or ci.en
end

-- ============================================================
-- 游戏对象辅助函数
-- ============================================================
local function getMainGame()
    if STATE.cachedMG and STATE.cachedMG:IsValid() then return STATE.cachedMG end
    local mg = FindFirstOf("BCS_MainGameSubsystem")
    if mg and mg:IsValid() then
        STATE.cachedMG = mg
        return mg
    end
    STATE.cachedMG = nil
    return nil
end

local function getProgress()
    if STATE.cachedPP and STATE.cachedPP:IsValid() then return STATE.cachedPP end
    local pp = FindFirstOf("BCS_PlayerProgressSubsystem")
    if pp and pp:IsValid() then
        STATE.cachedPP = pp
        return pp
    end
    STATE.cachedPP = nil
    return nil
end

local function getPC()
    local pc = FindFirstOf("BCS_PlayerController")
    if pc and pc:IsValid() then return pc end
    pc = FindFirstOf("PlayerController")
    if pc and pc:IsValid() then return pc end
    return nil
end

local function getPlayerStatus(mg)
    mg = mg or getMainGame()
    if not mg then return nil end
    local p = mg.Player
    if not p or not p:IsValid() then return nil end
    local st = p.DrinkerStatus
    if not st or not st:IsValid() then return nil end
    return st
end

local function getFamStatus(mg)
    mg = mg or getMainGame()
    if not mg then return nil end
    local b = mg.Bartender
    if not b or not b:IsValid() then return nil end
    local st = b.DrinkerStatus
    if not st or not st:IsValid() then return nil end
    return st
end

local function isSameObj(a, b)
    if not a or not b then return false end
    if not a:IsValid() or not b:IsValid() then return false end
    return a:GetAddress() == b:GetAddress()
end

local function setToast(msg)
    STATE.toastUntil = os.clock() + 3.0
    if STATE.toastText and STATE.toastText:IsValid() then
        STATE.toastText:SetText(FText(msg))
        STATE.toastText:SetVisibility(0)
    end
end

-- ============================================================
-- 颜色与字体工具
-- ============================================================
local COL = {
    panelBg      = { R = 0.06, G = 0.06, B = 0.09, A = 0.90 },
    btnOff       = { R = 0.22, G = 0.22, B = 0.28, A = 1.00 },
    btnOn        = { R = 0.14, G = 0.56, B = 0.30, A = 1.00 },
    btnAction    = { R = 0.24, G = 0.30, B = 0.44, A = 1.00 },
    btnLang      = { R = 0.26, G = 0.22, B = 0.34, A = 1.00 },
    btnWarn      = { R = 0.62, G = 0.32, B = 0.12, A = 1.00 },
    btnDanger    = { R = 0.68, G = 0.14, B = 0.22, A = 1.00 },
    btnCard      = { R = 0.20, G = 0.18, B = 0.28, A = 1.00 },
    btnSpecial   = { R = 0.28, G = 0.16, B = 0.24, A = 1.00 },
    textWhite    = { SpecifiedColor = { R = 0.96, G = 0.96, B = 0.98, A = 1.0 }, ColorUseRule = 0 },
    textSub      = { SpecifiedColor = { R = 0.78, G = 0.80, B = 0.86, A = 1.0 }, ColorUseRule = 0 },
    textGold     = { SpecifiedColor = { R = 1.00, G = 0.85, B = 0.35, A = 1.0 }, ColorUseRule = 0 },
    textGreen    = { SpecifiedColor = { R = 0.45, G = 0.95, B = 0.55, A = 1.0 }, ColorUseRule = 0 },
    xrayBg       = { R = 0.05, G = 0.04, B = 0.08, A = 0.88 },
}

local function getGameFont()
    local f = StaticFindObject("/Game/Bacchus/Gameplay/Font/Composite/Font_Main.Font_Main")
    if f and f:IsValid() then return f end
    f = StaticFindObject("/Game/Bacchus/Gameplay/Font/MiSans-Demibold_Font.MiSans-Demibold_Font")
    if f and f:IsValid() then return f end
    local fws = FindFirstOf("BCS_FontWarmupSubsystem")
    if fws and fws:IsValid() and fws.KeptFonts:GetArrayNum() > 0 then
        local first = fws.KeptFonts[1]
        if first and first:IsValid() then return first end
    end
    return nil
end

local function styleText(tb, str, size, color)
    local pc = getPC()
    local font = getGameFont()
    local bpfl = StaticFindObject("/Game/Bacchus/Gameplay/Library/BPFL_Common.Default__BPFL_Common_C")
    if font and bpfl and bpfl:IsValid() and pc then
        safe(function() bpfl["Change TextBlock Font"](bpfl, tb, font, pc) end)
    end
    safe(function() tb:SetFontSize(size or 14) end)
    tb:SetText(FText(str))
    if color then
        safe(function() tb:SetColorAndOpacity(color) end)
    end
end

-- ============================================================
-- 刷新界面语言文本
-- ============================================================
local updateXrayAndStatus

local function refreshMenuTexts()
    local function setT(tb, str)
        if tb and tb:IsValid() then tb:SetText(FText(str)) end
    end
    setT(STATE.titleText,         L("title"))
    setT(STATE.langBtnText,       L("langBtn"))
    setT(STATE.antiVomitBtnText,  STATE.antiVomit and L("antiVomitOn") or L("antiVomitOff"))
    setT(STATE.xrayBtnText,       STATE.xrayEnabled and L("xrayOn") or L("xrayOff"))
    setT(STATE.secAddAlcText,     L("secAddAlc"))
    setT(STATE.secDrunkText,      L("secDrunk"))
    setT(STATE.secAddCoinText,    L("secAddCoin"))
    setT(STATE.normalDrunkText,   L("btnNormalDrunk"))
    setT(STATE.overkillDrunkText, L("btnOverkillDrunk"))
    setT(STATE.cardsToggleText,   STATE.cardsExpanded and L("cardsExpanded") or L("cardsCollapsed"))
    setT(STATE.specialToggleText, STATE.showSpecialCards and L("specialExpanded") or L("specialCollapsed"))
    for _, ref in ipairs(STATE.cardButtonRefs) do
        setT(ref.tb, getCardLabel(ref.ci))
    end
    if updateXrayAndStatus then safe(updateXrayAndStatus) end
end

local function toggleLanguage()
    STATE.lang = (STATE.lang == "zh") and "en" or "zh"
    refreshMenuTexts()
end

-- ============================================================
-- 核心作弊功能
-- ============================================================
local function clampPlayerNow()
    if not STATE.antiVomit or STATE.clampGuard then return end
    local st = getPlayerStatus()
    if not st then return end
    local max = st.AlcoholMax
    if st.AlcoholCurrent > max then
        STATE.clampGuard = true
        safe(function() st:SetCurrentAlcohol(max, false) end)
        STATE.clampGuard = false
    end
    if st.bBusted then
        st.bBusted = false
    end
end

local function toggleAntiVomit()
    STATE.antiVomit = not STATE.antiVomit
    if STATE.antiVomit then
        clampPlayerNow()
    end
    if STATE.antiVomitBtnText and STATE.antiVomitBtnText:IsValid() then
        STATE.antiVomitBtnText:SetText(FText(STATE.antiVomit and L("antiVomitOn") or L("antiVomitOff")))
    end
    if STATE.antiVomitBtn and STATE.antiVomitBtn:IsValid() then
        STATE.antiVomitBtn:SetBackgroundColor(STATE.antiVomit and COL.btnOn or COL.btnOff)
    end
    setToast(STATE.antiVomit and L("antiVomitToastOn") or L("antiVomitToastOff"))
end

local function addFamAlcohol(delta)
    local mg = getMainGame()
    local bst = getFamStatus(mg)
    if not bst then
        setToast(L("notInMatch"))
        return
    end
    STATE.famNormalClamp = false
    bst:AddCurrentAlcohol(delta)
    setToast(string.format(L("addAlcToastFmt"), delta, bst.AlcoholCurrent, bst.AlcoholMax))
end

local function drunkFamNormal()
    local mg = getMainGame()
    local bst = getFamStatus(mg)
    if not bst then
        setToast(L("notInMatch"))
        return
    end
    local target = bst.AlcoholMax + 1
    bst.bFamDefeatSealedOnCheer = false
    STATE.famNormalClamp = true
    bst:SetCurrentAlcohol(target, true)
    setToast(string.format(L("normalToastFmt"), bst.AlcoholCurrent, bst.AlcoholMax))
end

local function drunkFamOverkill()
    local mg = getMainGame()
    local bst = getFamStatus(mg)
    if not bst then
        setToast(L("notInMatch"))
        return
    end
    local margin = 10
    safe(function()
        if mg.MainGameRule and mg.MainGameRule:IsValid() then
            margin = mg.MainGameRule.OverkillAlcoholMargin
        end
    end)
    local target = bst.AlcoholMax + margin + 50
    bst.bFamDefeatSealedOnCheer = false
    STATE.famNormalClamp = false
    bst:SetCurrentAlcohol(target, true)
    setToast(string.format(L("overkillToastFmt"), bst.AlcoholCurrent, bst.AlcoholMax))
end

local function addCoins(delta)
    local pp = getProgress()
    if not pp then
        setToast(L("noProgress"))
        return
    end
    local before = safe(function() return pp.CurrentCoins end) or 0
    local called = false

    local addFn = StaticFindObject("/Script/Bacchus.BCS_PlayerProgressSubsystem:AddCoin")
    if addFn and addFn:IsValid() then
        local ok = pcall(function() pp:AddCoin(delta) end)
        if ok then called = true end
    end

    if not called then
        local setFn = StaticFindObject("/Script/Bacchus.BCS_PlayerProgressSubsystem:SetCoin")
        if setFn and setFn:IsValid() then
            local ok = pcall(function() pp:SetCoin(before + delta) end)
            if ok then called = true end
        end
    end

    if not called then
        safe(function() pp.CurrentCoins = before + delta end)
    end

    local after = safe(function() return pp.CurrentCoins end) or (before + delta)
    setToast(string.format(L("addCoinToastFmt"), delta, after))
    if updateXrayAndStatus then safe(updateXrayAndStatus) end
end

local function giveCard(cardInfo)
    local pp = getProgress()
    if not pp then
        setToast(L("noProgress"))
        return
    end
    local da = StaticFindObject(cardInfo.path)
    if not da or not da:IsValid() then
        setToast(L("cardLoadFail") .. getCardLabel(cardInfo))
        return
    end

    local cardName = getCardLabel(cardInfo)
    local beforeN = safe(function() return pp.CurrentSkillItems:GetArrayNum() end) or 0
    pp:AddCurrentSkillItemAllowOverLimit(da)
    local afterN = safe(function() return pp.CurrentSkillItems:GetArrayNum() end) or 0

    -- 立即将新卡加入当前手牌界面（使用单对象参数 Add Card，避免 TArray 传参崩溃）
    if afterN > beforeN then
        safe(function()
            local newItem = pp.CurrentSkillItems[afterN]
            local mg = getMainGame()
            local dir = mg and mg.MainGameDirector or nil
            local hw = dir and dir:IsValid() and dir.HandCardsWidget or nil
            if newItem and newItem:IsValid() and hw and hw:IsValid() and hw:IsInViewport() and not hw.bDiscardMode then
                hw["Add Card"](hw, newItem)
            end
        end)
    end

    setToast(L("cardAdded") .. cardName)
end

-- ============================================================
-- 透视酒杯浮标 (独立于菜单显隐)
-- ============================================================
local function ensureXrayWidget()
    if STATE.xrayWidget and STATE.xrayWidget:IsValid() and STATE.xrayWidget:IsInViewport() then
        return true
    end
    local pc = getPC()
    if not pc then return false end
    local WBL = StaticFindObject("/Script/UMG.Default__WidgetBlueprintLibrary")
    local hostCls = StaticFindObject("/Game/Bacchus/Art/UI/Common/WB_LetterBox.WB_LetterBox_C")
    if not WBL or not WBL:IsValid() or not hostCls or not hostCls:IsValid() then return false end

    local w = WBL:Create(pc, hostCls, pc)
    if not w or not w:IsValid() then return false end
    local tree = w.WidgetTree
    local canvas = StaticConstructObject(StaticFindObject("/Script/UMG.CanvasPanel"), tree)
    tree.RootWidget = canvas
    canvas:SetVisibility(3) -- HitTestInvisible
    w:SetVisibility(3)
    w:AddToViewport(9990)

    STATE.xrayWidget = w
    STATE.xrayCanvas = canvas
    STATE.xrayTags = {}
    return true
end

local function ensureXrayTag(idx)
    if STATE.xrayTags[idx] and STATE.xrayTags[idx].border:IsValid() then
        return STATE.xrayTags[idx]
    end
    local tree = STATE.xrayWidget.WidgetTree
    local border = StaticConstructObject(StaticFindObject("/Script/UMG.Border"), tree)
    border:SetBrushColor(COL.xrayBg)
    border:SetPadding({ Left = 8, Top = 3, Right = 8, Bottom = 3 })
    border:SetVisibility(3)

    local tb = StaticConstructObject(StaticFindObject("/Script/UMG.TextBlock"), tree)
    styleText(tb, "", 16, COL.textGold)
    tb:SetVisibility(3)
    border:SetContent(tb)

    local slot = STATE.xrayCanvas:AddChildToCanvas(border)
    slot:SetAutoSize(true)
    slot:SetAlignment({ X = 0.5, Y = 1.0 })

    local tag = { border = border, text = tb, slot = slot, lastLabel = nil, lastColor = nil, lastX = nil, lastY = nil, visible = false }
    STATE.xrayTags[idx] = tag
    return tag
end

local function hideAllXrayTags()
    for _, tag in ipairs(STATE.xrayTags) do
        if tag.visible and tag.border and tag.border:IsValid() then
            tag.border:SetVisibility(1) -- Collapsed
            tag.visible = false
        end
    end
end

local function setTextCached(tb, str, cacheKey)
    if not tb or not tb:IsValid() then return end
    if STATE[cacheKey] ~= str then
        STATE[cacheKey] = str
        tb:SetText(FText(str))
    end
end

local function setCupsVisible(vis)
    if STATE.lastCupsVisible ~= vis and STATE.cupsText and STATE.cupsText:IsValid() then
        STATE.lastCupsVisible = vis
        STATE.cupsText:SetVisibility(vis)
    end
end

updateXrayAndStatus = function()
    local mg = getMainGame()
    local pst = getPlayerStatus(mg)
    local bst = getFamStatus(mg)

    if STATE.toastText and STATE.toastText:IsValid() and STATE.toastUntil > 0 and os.clock() > STATE.toastUntil then
        STATE.toastText:SetVisibility(1)
        STATE.toastUntil = 0
    end

    if STATE.menuOpen and STATE.statusText and STATE.statusText:IsValid() then
        local pp = getProgress()
        local coins = pp and safe(function() return pp.CurrentCoins end) or nil
        local str
        if pst and bst then
            local overkillTag = safe(function() return mg:IsFamOverkill() end) and L("overkillTag") or ""
            str = string.format(L("statusFmt"),
                pst.AlcoholCurrent, pst.AlcoholMax, bst.AlcoholCurrent, bst.AlcoholMax, overkillTag, coins or 0)
        elseif coins ~= nil then
            str = string.format(L("waitingCoinsFmt"), coins)
        else
            str = L("waiting")
        end
        setTextCached(STATE.statusText, str, "lastStatusStr")
    end

    if STATE.famNormalClamp and bst and bst.AlcoholCurrent == 0 then
        STATE.famNormalClamp = false
    end

    if not STATE.xrayEnabled then
        hideAllXrayTags()
        setCupsVisible(1)
        return
    end

    local gph = mg and mg.GlassPlacementHandler or nil
    if not gph or not gph:IsValid() then
        hideAllXrayTags()
        setCupsVisible(1)
        return
    end

    local n = gph.GlassesOnBoard:GetArrayNum()
    if n <= 0 then
        hideAllXrayTags()
        if STATE.menuOpen then
            setTextCached(STATE.cupsText, L("cupsNone"), "lastCupsStr")
            setCupsVisible(0)
        end
        return
    end

    local pc = getPC()
    local wll = StaticFindObject("/Script/UMG.Default__WidgetLayoutLibrary")
    local canOverlay = pc and wll and wll:IsValid() and ensureXrayWidget()
    local summaryParts = {}
    local used = 0

    local glassList = {}
    gph.GlassesOnBoard:ForEach(function(i, e)
        local g = e:get()
        if not g or not g:IsValid() then return end
        local dd = g.DrinkData
        if not dd or not dd:IsValid() then return end
        local baseAlc = safe(function() return mg:GetBlessedAlcohol(dd) end) or dd.Alcohol
        local mult = safe(function() return g.EffectToDrink.Multiplier end) or 1.0
        local effAlc = math.floor(baseAlc * mult + 0.5)
        local dname = safe(function() return dd.DrinkName:ToString() end) or ""
        local loc = safe(function() return g:K2_GetActorLocation() end)
        local posX, posY, projOk = 0, 0, false
        if canOverlay and loc then
            local outPos = {}
            local topLoc = { X = loc.X, Y = loc.Y, Z = loc.Z + 22.0 }
            projOk = safe(function() return wll:ProjectWorldLocationToWidgetPosition(pc, topLoc, outPos, false) end) or false
            if projOk and outPos.X and outPos.Y then
                posX, posY = outPos.X, outPos.Y
            else
                projOk = false
            end
        end
        glassList[#glassList + 1] = {
            base = baseAlc,
            mult = mult,
            eff = effAlc,
            name = dname,
            projOk = projOk,
            x = posX,
            y = posY,
        }
    end)

    table.sort(glassList, function(a, b) return a.x < b.x end)

    for idx, info in ipairs(glassList) do
        local degStr
        if math.abs(info.mult - 1.0) > 0.01 then
            degStr = string.format("%d°(x%.1f=%d°)", info.base, info.mult, info.eff)
        else
            degStr = string.format("%d°", info.eff)
        end
        summaryParts[#summaryParts + 1] = string.format(L("cupItemFmt"), idx, degStr)

        if canOverlay and info.projOk then
            used = used + 1
            local tag = ensureXrayTag(used)
            local label = (info.name ~= "") and (degStr .. " " .. info.name) or degStr
            if tag.lastLabel ~= label then
                tag.lastLabel = label
                tag.text:SetText(FText(label))
            end
            local colorKey = (info.eff >= 5) and "red" or ((info.eff <= 0) and "green" or "gold")
            if tag.lastColor ~= colorKey then
                tag.lastColor = colorKey
                if colorKey == "red" then
                    tag.text:SetColorAndOpacity({ SpecifiedColor = { R = 1.0, G = 0.35, B = 0.35, A = 1.0 }, ColorUseRule = 0 })
                elseif colorKey == "green" then
                    tag.text:SetColorAndOpacity(COL.textGreen)
                else
                    tag.text:SetColorAndOpacity(COL.textGold)
                end
            end
            local rx = math.floor(info.x + 0.5)
            local ry = math.floor(info.y + 0.5)
            if tag.lastX ~= rx or tag.lastY ~= ry then
                tag.lastX = rx
                tag.lastY = ry
                tag.slot:SetPosition({ X = info.x, Y = info.y })
            end
            if not tag.visible then
                tag.border:SetVisibility(0)
                tag.visible = true
            end
        end
    end

    for k = used + 1, #STATE.xrayTags do
        local tag = STATE.xrayTags[k]
        if tag.visible and tag.border and tag.border:IsValid() then
            tag.border:SetVisibility(1)
            tag.visible = false
        end
    end

    if STATE.menuOpen then
        setTextCached(STATE.cupsText, L("cupsPrefix") .. table.concat(summaryParts, "  "), "lastCupsStr")
        setCupsVisible(0)
    end
end

local function toggleXray()
    STATE.xrayEnabled = not STATE.xrayEnabled
    if STATE.xrayBtnText and STATE.xrayBtnText:IsValid() then
        STATE.xrayBtnText:SetText(FText(STATE.xrayEnabled and L("xrayOn") or L("xrayOff")))
    end
    if STATE.xrayBtn and STATE.xrayBtn:IsValid() then
        STATE.xrayBtn:SetBackgroundColor(STATE.xrayEnabled and COL.btnOn or COL.btnOff)
    end
    updateXrayAndStatus()
    setToast(STATE.xrayEnabled and L("xrayToastOn") or L("xrayToastOff"))
end

-- ============================================================
-- 构建简洁双语 F1 菜单
-- ============================================================
local function buildMenu()
    if not STATE.lang then STATE.lang = detectLanguage() end
    local pc = getPC()
    if not pc then return false end
    local WBL = StaticFindObject("/Script/UMG.Default__WidgetBlueprintLibrary")
    local hostCls = StaticFindObject("/Game/Bacchus/Art/UI/Common/WB_LetterBox.WB_LetterBox_C")
    if not WBL or not WBL:IsValid() or not hostCls or not hostCls:IsValid() then return false end

    local w = WBL:Create(pc, hostCls, pc)
    if not w or not w:IsValid() then return false end
    local tree = w.WidgetTree

    local function newW(cls)
        return StaticConstructObject(StaticFindObject("/Script/UMG." .. cls), tree)
    end

    STATE.buttons = {}
    STATE.cardButtonRefs = {}

    local function addButton(parent, label, bgColor, fontSize, onClick, isHoriz, fillRule, group)
        local btn = newW("Button")
        btn:SetBackgroundColor(bgColor or COL.btnAction)
        local tb = newW("TextBlock")
        styleText(tb, label, fontSize or 13, COL.textWhite)
        btn:SetContent(tb)
        local slot
        if isHoriz then
            slot = parent:AddChildToHorizontalBox(btn)
            safe(function() slot:SetPadding({ Left = 2, Top = 2, Right = 2, Bottom = 2 }) end)
            if fillRule ~= false then
                safe(function() slot:SetSize({ Value = 1.0, SizeRule = 1 }) end)
            end
        else
            slot = parent:AddChildToVerticalBox(btn)
            safe(function() slot:SetPadding({ Left = 0, Top = 3, Right = 0, Bottom = 3 }) end)
        end
        STATE.buttons[#STATE.buttons + 1] = { btn = btn, was = false, onClick = onClick, group = group or "main" }
        return btn, tb
    end

    local function addLabel(parent, text, size, color, topPad)
        local tb = newW("TextBlock")
        styleText(tb, text, size or 12, color or COL.textSub)
        local slot = parent:AddChildToVerticalBox(tb)
        safe(function() slot:SetPadding({ Left = 2, Top = topPad or 4, Right = 2, Bottom = 2 }) end)
        return tb
    end

    local canvas = newW("CanvasPanel")
    tree.RootWidget = canvas
    canvas:SetVisibility(4) -- SelfHitTestInvisible

    local rootBorder = newW("Border")
    rootBorder:SetBrushColor(COL.panelBg)
    rootBorder:SetPadding({ Left = 12, Top = 10, Right = 12, Bottom = 10 })
    rootBorder:SetVisibility(0) -- Visible

    local slot = canvas:AddChildToCanvas(rootBorder)
    slot:SetPosition({ X = 24, Y = 24 })
    slot:SetAutoSize(true)

    local vb = newW("VerticalBox")
    rootBorder:SetContent(vb)

    -- 标题栏 + 一键切换中/英按钮
    local headerRow = newW("HorizontalBox")
    vb:AddChildToVerticalBox(headerRow)
    local titleTb = newW("TextBlock")
    styleText(titleTb, L("title"), 15, COL.textGold)
    local tSlot = headerRow:AddChildToHorizontalBox(titleTb)
    safe(function() tSlot:SetSize({ Value = 1.0, SizeRule = 1 }) end)
    safe(function() tSlot:SetPadding({ Left = 2, Top = 2, Right = 10, Bottom = 2 }) end)
    STATE.titleText = titleTb
    local _, langTb = addButton(headerRow, L("langBtn"), COL.btnLang, 11, toggleLanguage, true, false)
    STATE.langBtnText = langTb

    STATE.statusText = addLabel(vb, L("loading"), 12, COL.textSub, 2)
    STATE.cupsText = addLabel(vb, "", 12, COL.textGreen, 2)
    STATE.cupsText:SetVisibility(1)

    -- 1. 防呕吐锁 & 透视酒杯
    STATE.antiVomitBtn, STATE.antiVomitBtnText = addButton(
        vb,
        STATE.antiVomit and L("antiVomitOn") or L("antiVomitOff"),
        STATE.antiVomit and COL.btnOn or COL.btnOff,
        13,
        toggleAntiVomit,
        false
    )

    STATE.xrayBtn, STATE.xrayBtnText = addButton(
        vb,
        STATE.xrayEnabled and L("xrayOn") or L("xrayOff"),
        STATE.xrayEnabled and COL.btnOn or COL.btnOff,
        13,
        toggleXray,
        false
    )

    -- 2. 自选叠加酒精（对手梵）：+5 / +10 / +30
    STATE.secAddAlcText = addLabel(vb, L("secAddAlc"), 12, COL.textSub, 6)
    local alcRow = newW("HorizontalBox")
    vb:AddChildToVerticalBox(alcRow)
    addButton(alcRow, " +5 ",  COL.btnAction, 13, function() addFamAlcohol(5)  end, true)
    addButton(alcRow, " +10 ", COL.btnAction, 13, function() addFamAlcohol(10) end, true)
    addButton(alcRow, " +30 ", COL.btnAction, 13, function() addFamAlcohol(30) end, true)

    -- 3. 一键灌醉对手：普通灌醉 & 超醉
    STATE.secDrunkText = addLabel(vb, L("secDrunk"), 12, COL.textSub, 6)
    local drunkRow = newW("HorizontalBox")
    vb:AddChildToVerticalBox(drunkRow)
    local _, nDrunkTb = addButton(drunkRow, L("btnNormalDrunk"),   COL.btnWarn,   13, drunkFamNormal,   true)
    local _, oDrunkTb = addButton(drunkRow, L("btnOverkillDrunk"), COL.btnDanger, 13, drunkFamOverkill, true)
    STATE.normalDrunkText = nDrunkTb
    STATE.overkillDrunkText = oDrunkTb

    -- 4. 一键增加硬币：+100 / +500 / +1000
    STATE.secAddCoinText = addLabel(vb, L("secAddCoin"), 12, COL.textSub, 6)
    local coinRow = newW("HorizontalBox")
    vb:AddChildToVerticalBox(coinRow)
    addButton(coinRow, " +100 ",  COL.btnAction, 13, function() addCoins(100)  end, true)
    addButton(coinRow, " +500 ",  COL.btnAction, 13, function() addCoins(500)  end, true)
    addButton(coinRow, " +1000 ", COL.btnAction, 13, function() addCoins(1000) end, true)

    -- 5. 自选卡牌
    local _, cToggleTxt = addButton(vb, STATE.cardsExpanded and L("cardsExpanded") or L("cardsCollapsed"), COL.btnCard, 13, function()
        STATE.cardsExpanded = not STATE.cardsExpanded
        if STATE.cardsPanel and STATE.cardsPanel:IsValid() then
            STATE.cardsPanel:SetVisibility(STATE.cardsExpanded and 0 or 1)
        end
        if STATE.cardsToggleText and STATE.cardsToggleText:IsValid() then
            STATE.cardsToggleText:SetText(FText(STATE.cardsExpanded and L("cardsExpanded") or L("cardsCollapsed")))
        end
    end, false)
    STATE.cardsToggleText = cToggleTxt

    local cardsPanel = newW("VerticalBox")
    cardsPanel:SetVisibility(STATE.cardsExpanded and 0 or 1)
    vb:AddChildToVerticalBox(cardsPanel)
    STATE.cardsPanel = cardsPanel

    for i = 1, #ACTIVE_CARDS, 2 do
        local row = newW("HorizontalBox")
        cardsPanel:AddChildToVerticalBox(row)
        for j = 0, 1 do
            local ci = ACTIVE_CARDS[i + j]
            if ci then
                local _, ctb = addButton(row, getCardLabel(ci), COL.btnCard, 12, function() giveCard(ci) end, true, true, "cards")
                STATE.cardButtonRefs[#STATE.cardButtonRefs + 1] = { tb = ctb, ci = ci }
            end
        end
    end

    local _, spToggleTxt = addButton(cardsPanel, STATE.showSpecialCards and L("specialExpanded") or L("specialCollapsed"), COL.btnSpecial, 11, function()
        STATE.showSpecialCards = not STATE.showSpecialCards
        if STATE.specialCardsPanel and STATE.specialCardsPanel:IsValid() then
            STATE.specialCardsPanel:SetVisibility(STATE.showSpecialCards and 0 or 1)
        end
        if STATE.specialToggleText and STATE.specialToggleText:IsValid() then
            STATE.specialToggleText:SetText(FText(STATE.showSpecialCards and L("specialExpanded") or L("specialCollapsed")))
        end
    end, false, true, "cards")
    STATE.specialToggleText = spToggleTxt

    local spPanel = newW("VerticalBox")
    spPanel:SetVisibility(STATE.showSpecialCards and 0 or 1)
    cardsPanel:AddChildToVerticalBox(spPanel)
    STATE.specialCardsPanel = spPanel

    for i = 1, #SPECIAL_CARDS, 2 do
        local row = newW("HorizontalBox")
        spPanel:AddChildToVerticalBox(row)
        for j = 0, 1 do
            local ci = SPECIAL_CARDS[i + j]
            if ci then
                local _, ctb = addButton(row, getCardLabel(ci), COL.btnSpecial, 11, function() giveCard(ci) end, true, true, "special")
                STATE.cardButtonRefs[#STATE.cardButtonRefs + 1] = { tb = ctb, ci = ci }
            end
        end
    end

    STATE.toastText = addLabel(vb, "", 12, COL.textGreen, 4)
    STATE.toastText:SetVisibility(1)

    STATE.lastStatusStr = nil
    STATE.lastCupsStr = nil
    STATE.lastCupsVisible = nil
    w:AddToViewport(9999)
    STATE.menuWidget = w
    return true
end

local function setMenuVisible(show)
    STATE.menuOpen = show
    if show then
        if not STATE.menuWidget or not STATE.menuWidget:IsValid() or not STATE.menuWidget:IsInViewport() then
            if not buildMenu() then
                STATE.menuOpen = false
                log("buildMenu failed (not in world yet?)")
                return
            end
        end
        STATE.menuWidget:SetVisibility(4) -- SelfHitTestInvisible root
        local pc = getPC()
        if pc then
            STATE.savedCursor = pc.bShowMouseCursor
            if not pc.bShowMouseCursor then
                pc.bShowMouseCursor = true
            end
        end
        updateXrayAndStatus()
    else
        if STATE.menuWidget and STATE.menuWidget:IsValid() then
            STATE.menuWidget:SetVisibility(1) -- Collapsed
        end
        local pc = getPC()
        if pc and STATE.savedCursor == false then
            pc.bShowMouseCursor = false
        end
        STATE.savedCursor = nil
    end
end

-- ============================================================
-- Hooks：防呕吐锁 + 普通灌醉上限防溢出
-- ============================================================
local function registerGameplayHooks()
    local savedMax = {}

    local function guardPre(key, self)
        if not STATE.antiVomit or STATE.clampGuard then return end
        if isSameObj(self, getPlayerStatus()) then
            if not savedMax[key] then
                savedMax[key] = self.AlcoholMax
                self.AlcoholMax = 999999
            end
        end
    end

    local function guardPost(key, self, clampAfter)
        local orig = savedMax[key]
        if orig then
            savedMax[key] = nil
            self.AlcoholMax = orig
            if STATE.antiVomit and clampAfter then
                if self.AlcoholCurrent > orig then
                    STATE.clampGuard = true
                    safe(function() self:SetCurrentAlcohol(orig, false) end)
                    STATE.clampGuard = false
                end
                self.bBusted = false
            end
        end
    end

    safe(function()
        RegisterHook("/Script/Bacchus.BCS_DrinkerStatusComponent:Drink",
            function(Context)
                guardPre("drink", Context:get())
            end,
            function(Context)
                local self = Context:get()
                guardPost("drink", self, true)

                if STATE.famNormalClamp and isSameObj(self, getFamStatus()) then
                    local target = self.AlcoholMax + 1
                    if self.AlcoholCurrent > target then
                        safe(function() self:SetCurrentAlcohol(target, false) end)
                    end
                    STATE.famNormalClamp = false
                end
            end
        )
    end)

    safe(function()
        RegisterHook("/Script/Bacchus.BCS_DrinkerStatusComponent:WouldBustOnDrink",
            function(Context)
                guardPre("wouldbust", Context:get())
            end,
            function(Context)
                local self = Context:get()
                guardPost("wouldbust", self, false)
                if STATE.antiVomit and isSameObj(self, getPlayerStatus()) then
                    return false
                end
            end
        )
    end)

    safe(function()
        RegisterHook("/Script/Bacchus.BCS_DrinkerStatusComponent:AddCurrentAlcohol",
            function(Context)
                guardPre("add", Context:get())
            end,
            function(Context)
                guardPost("add", Context:get(), true)
            end
        )
    end)

    safe(function()
        RegisterHook("/Script/Bacchus.BCS_DrinkerStatusComponent:SetCurrentAlcohol",
            function(Context)
                guardPre("set", Context:get())
            end,
            function(Context)
                guardPost("set", Context:get(), true)
            end
        )
    end)

    safe(function()
        RegisterHook("/Script/Bacchus.BCS_DrinkerStatusComponent:Bust",
            function() end,
            function(Context)
                if not STATE.antiVomit then return end
                local self = Context:get()
                if isSameObj(self, getPlayerStatus()) then
                    self.bBusted = false
                end
            end
        )
    end)

    safe(function()
        RegisterHook("/Script/Bacchus.BCS_DrinkerStatusComponent:IsBustable",
            function() end,
            function(Context)
                if not STATE.antiVomit then return end
                local self = Context:get()
                if isSameObj(self, getPlayerStatus()) then
                    return false
                end
            end
        )
    end)

    safe(function()
        RegisterHook("/Script/Bacchus.BCS_DrinkerStatusComponent:IsBusted",
            function() end,
            function(Context)
                if not STATE.antiVomit then return end
                local self = Context:get()
                if isSameObj(self, getPlayerStatus()) then
                    return false
                end
            end
        )
    end)
end

registerGameplayHooks()

-- ============================================================
-- 快捷键：F1 开关作弊菜单
-- ============================================================
RegisterKeyBind(Key.F1, function()
    ExecuteInGameThread(function()
        if STATE.dead then return end
        setMenuVisible(not STATE.menuOpen)
    end)
end)

-- ============================================================
-- 主循环：在游戏线程定时轮询可见按钮 + 仅在变化时刷新文本
-- ============================================================
local tickCount = 0
local function onLoopTick()
    if STATE.dead then
        if STATE.loopHandle then pcall(CancelDelayedAction, STATE.loopHandle) end
        return
    end
    tickCount = tickCount + 1
    local needBtnPoll = STATE.menuOpen
    local needStatus = (tickCount % 5 == 0) and (STATE.menuOpen or STATE.xrayEnabled)
    if not needBtnPoll and not needStatus then
        return
    end

    if STATE.menuOpen and STATE.menuWidget and (not STATE.menuWidget:IsValid() or not STATE.menuWidget:IsInViewport()) then
        STATE.menuWidget = nil
        STATE.buttons = {}
        setMenuVisible(true)
        return
    end

    if needBtnPoll then
        for _, item in ipairs(STATE.buttons) do
            local visible = (item.group == "main")
                or (item.group == "cards" and STATE.cardsExpanded)
                or (item.group == "special" and STATE.cardsExpanded and STATE.showSpecialCards)
            if visible and item.btn and item.btn:IsValid() then
                local pressed = item.btn:IsPressed()
                if pressed and not item.was then
                    local ok, err = pcall(item.onClick)
                    if not ok then
                        log("button error: " .. tostring(err))
                        setToast(L("btnErr"))
                    end
                end
                item.was = pressed
            else
                item.was = false
            end
        end
    end

    if needStatus then
        safe(updateXrayAndStatus)
    end
end

if LoopInGameThreadWithDelay then
    STATE.loopHandle = LoopInGameThreadWithDelay(50, onLoopTick)
else
    LoopAsync(50, function()
        if STATE.dead then return true end
        if STATE.menuOpen or STATE.xrayEnabled then
            ExecuteInGameThread(onLoopTick)
        end
        return false
    end)
end

log("loaded (bilingual CN/EN)! Press F1 in game to toggle cheat menu.")
