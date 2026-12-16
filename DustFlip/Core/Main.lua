-- DustFlip: 시작, 단축키 이름, 슬래시 명령어.
local ADDON, ns = ...
local L = ns.L

ns.version = (C_AddOns and C_AddOns.GetAddOnMetadata and C_AddOns.GetAddOnMetadata(ADDON, "Version"))
    or (GetAddOnMetadata and GetAddOnMetadata(ADDON, "Version")) or "dev"

-- 단축키 설정 화면에 보일 이름(Bindings.xml 과 짝). 고른 언어는 저장 값을 읽은 뒤에 알므로 그때 다시 적는다.
BINDING_HEADER_DUSTFLIP = "DustFlip"
local function setBindingNames()
    _G["BINDING_NAME_CLICK DustFlipDEButton:LeftButton"] = L.BINDING_DE
    _G["BINDING_NAME_CLICK DustFlipBuyButton:LeftButton"] = L.BINDING_BUY
    _G["BINDING_NAME_CLICK DustFlipSkipButton:LeftButton"] = L.BINDING_SKIP
end
setBindingNames()

ns.On("ADDON_LOADED", function(name)
    if name ~= ADDON then return end
    ns.InitDB()
    -- 고른 언어(nil = 자동). 지금 없는 언어 파일이면 자동으로 되돌린다.
    local lang = ns.db.lang
    if lang ~= nil and not (type(lang) == "string" and ns.LOCALES[lang]) then
        lang = nil
        ns.db.lang = nil
    end
    ns.SetLanguage(lang)
    setBindingNames()
end)

-- 게임 아이템 이름({salv}·{nexus}): 그 두 아이템의 정보가 늦게 오면 그때 받는다.
ns.On("GET_ITEM_INFO_RECEIVED", function(id)
    local D = ns.Data
    if D and (id == D.SALVAGER_ITEM or id == (D.SHARD and D.SHARD.nexus)) then ns.RefreshGameNames() end
end)

------------------------------------------------------------------ 게임이 막은 기능
-- "DustFlip이 지원하는 기능이 차단되었습니다" 창(ADDON_ACTION_FORBIDDEN: 블리자드 전용 함수)이나 전투 중 막힘
-- (ADDON_ACTION_BLOCKED)이 DustFlip 때문이면, 막힌 함수 이름과 그때 상황을 저장하고(ns.db.blocked, 최근 20개)
-- 채팅에 함수마다 한 번 알린다. 원인을 찾을 때 본다(게임 창은 함수 이름을 보여 주지 않는다).
local BLOCKED_MAX = 20
local blockedSaid = {}
local function onBlocked(kind, addon, func)
    if addon ~= ADDON then return end
    if type(func) ~= "string" or ns.Secret(func) then func = "?" end
    local db = ns.db
    if db then
        local list = db.blocked
        if type(list) ~= "table" then list = {} db.blocked = list end
        list[#list + 1] = { at = time(), e = kind, f = func,
            tgt = (SpellIsTargeting and SpellIsTargeting()) and 1 or nil,
            fight = (InCombatLockdown and InCombatLockdown()) and 1 or nil }
        while #list > BLOCKED_MAX do table.remove(list, 1) end
    end
    if not blockedSaid[func] then
        blockedSaid[func] = true
        ns.Print(string.format(L.BLOCKED_FMT, func))
    end
end
ns.On("ADDON_ACTION_FORBIDDEN", function(addon, func) onBlocked("forbidden", addon, func) end)
ns.On("ADDON_ACTION_BLOCKED", function(addon, func) onBlocked("blocked", addon, func) end)

------------------------------------------------------------------ 슬래시 명령어
local function onOff(arg)
    arg = (arg or ""):lower()
    if arg == "on" or arg == "켬" then return true end
    if arg == "off" or arg == "끔" then return false end
    return nil
end

local function say(label, value) ns.Print(string.format(L.MSG_SET_FMT, label, tostring(value))) end

local function itemArg(arg)
    return ns.ItemIDFromLink(arg) or tonumber(arg)
end

local function printLines(lines)
    for _, line in ipairs(lines) do
        if not ns.shortSlash then line = line:gsub("/df ", "/dflip ") end
        ns.Print(line)
    end
end

--- /df help: 처음 쓰는 사람의 한 사이클(사기 → 분해)과 안내 보는 법 몇 줄(v0.6.16. 전에는 명령어 24줄이 한꺼번에
--- 나와 대부분 채팅창 위로 밀려 올라갔다). /df help all (/df 도움말 전체): 명령어 전체.
local function printHelp(arg)
    arg = (arg or ""):lower()
    printLines((arg == "all" or arg == "전체") and L.HELP or L.HELP_START)
end

local function printCaps()
    ns.Print(L.CAPS_HEADER)
    for _, row in ipairs(ns.Valuation.CapTable(35)) do
        local ilvl, req = ns.Valuation.BandLabel(row.up)
        local a, w = row.armor, row.weapon
        local line = string.format(L.CAPS_ROW_FMT, ilvl, req, ns.Gold(a.value), ns.GoldDown(a.cap), ns.Gold(w.value),
            ns.GoldDown(w.cap))
        if a.missing or w.missing then line = line .. " |cffff5555*|r" end
        ns.Print(line)
    end
end

local function printStats()
    local s = ns.Stats.Summary()
    if not s then ns.Print(L.ST_NONE) return end
    ns.Print(string.format(L.ST_PRINT_FMT, s.de, ns.Clock(s.seconds), ns.Money(s.actual), ns.Money(s.expected)))
    if s.net then
        ns.Print(string.format(L.ST_PRINT_NET_FMT, s.costCount, ns.Money(s.boughtActual), ns.Money(s.cost),
            ns.Money(s.net), ns.Money(s.gph)))
        if s.est > 0 then ns.Print(string.format(L.ST_PRINT_EST_FMT, s.est, ns.Money(s.estCost))) end
    end
    if s.free > 0 then ns.Print(string.format(L.ST_PRINT_FREE_FMT, s.free, ns.Money(s.freeActual))) end
    if s.bought > 0 then ns.Print(string.format(L.ST_PRINT_SPENT_FMT, ns.Money(s.spent), s.bought)) end
end

local commands = {}

-- /df, /df queue: 가방 패널(분해 큐 + [분해] 버튼) 켜기/끄기. 분해 큐 창은 따로 없다.
commands[""] = function() ns.BagPanel.Toggle() end
commands.help = printHelp
commands.queue = commands[""]
commands.add = function()
    local n = ns.DEQueue.Fill()
    ns.Print(n > 0 and string.format(L.FILL_DONE_FMT, n) or L.FILL_NONE)
end
commands.clear = function() ns.DEQueue.Clear() end
-- /df bag [on|off]: 가방 옆 패널(가방 창 왼쪽 위 [DustFlip] 버튼과 같다)
commands.bag = function(arg) ns.BagPanel.Toggle(onOff(arg)) end
-- /df ah [on|off]: 경매장 옆 패널(경매장 창 아래 [DustFlip] 탭과 같다). 경매장이 닫혀 있으면 다음에 열 때 적용
commands.ah = function(arg) ns.Panel.Toggle(onOff(arg)) end
commands.protect = function(arg)
    local id = itemArg(arg)
    if id then ns.Protect.Set(id, true) else ns.ProtectFrame.Toggle() end
end
commands.unprotect = function(arg)
    local id = itemArg(arg)
    if id then ns.Protect.Set(id, false) end
end
commands.stats = function(arg)
    if arg == "reset" or arg == "초기화" then ns.Stats.Reset() ns.Print(L.ST_RESET_DONE) return end
    printStats()
end
-- /df log: 분해 기록 창(날짜별, 지우기). 가방 패널의 [분해 기록] 버튼과 같다
commands.log = function() ns.LogFrame.Toggle() end
-- /df trend [재료] (/df 추이): 날짜별 재료 시세 창(설정 창의 [시세 추이], 경매장 패널의 시세 줄을 누른 것과 같다).
-- 재료 이름(일부)이나 링크를 주면 그 재료를 골라 연다: /df 추이 꿈가루
commands.trend = function(arg)
    local id = itemArg(arg)
    if not (id and ns.Data.MATERIAL_BY_ID[id]) and arg and arg ~= "" then
        id = nil
        local want = arg:lower()
        for _, m in ipairs(ns.Data.MATERIALS_BY_LEVEL) do
            for _, name in ipairs({ ns.ItemName(m.id), m.ko, m.en }) do
                if not id and type(name) == "string" and name:lower():find(want, 1, true) then id = m.id end
            end
        end
        if not id then ns.Print(string.format(L.TREND_NO_MAT_FMT, arg)) end
    end
    if id and ns.Data.MATERIAL_BY_ID[id] then ns.TrendFrame.Toggle(true, id) else ns.TrendFrame.Toggle() end
end
-- /df scan: 패널의 [매물]과 같다(저장된 재료 시세로 고른 등급의 무기·방어구 전체) · /df scan mats: [재료](재료 시세만)
-- /df scan all: [전체](재료 시세를 받은 다음 매물) · /df scan stop: 모두 멈춤. 한글: 매물·재료·전체·중지
commands.scan = function(arg)
    arg = (arg or ""):lower()
    local GS = ns.GearScan
    if arg == "stop" or arg == "중지" then
        GS.Stop()
    elseif arg == "mats" or arg == "mat" or arg == "prices" or arg == "재료" then
        GS.ScanMats()
    elseif arg == "all" or arg == "full" or arg == "전체" then
        GS.ScanAll()
    else
        GS.ScanGear()
    end
end
commands.auto = function(arg)
    local v = onOff(arg)
    if v ~= nil then ns.db.autoScan = v end
    say(L.OPT_AUTOSCAN, ns.db.autoScan and L.ON or L.OFF)
    ns.Fire("DF_PRICES")
end
-- /df verify on|off: 매물 확인(목록 맨 위 매물의 경매 목록을 알아서 받아 입찰만 되는 매물을 뺌). 끄면 확인 검색만
-- 멈춘다(매물을 열어 이미 확인한 값은 그대로 쓴다).
commands.verify = function(arg)
    local v = onOff(arg)
    if v ~= nil then ns.db.verifyDeals = v end
    say(L.OPT_VERIFY, ns.db.verifyDeals and L.ON or L.OFF)
end
-- /df spike on|off|1.3 (/df 급등): 급등 상한. 숫자를 주면 그 비율(평소 값의 몇 배까지)로 켠다. 낮춘 재료를 알린다.
commands.spike = function(arg)
    local P = ns.Prices
    local v, r = onOff(arg), tonumber(arg)
    if v ~= nil then
        P.SetGuard(v)
    elseif r then
        if not P.SetSpikeRatio(r) then ns.Print(L.SPIKE_RATIO_BAD) return end
        if not P.GuardOn() then P.SetGuard(true) end
    end
    say(L.OPT_SPIKE, (P.GuardOn() and L.ON or L.OFF) .. " · " .. string.format(L.SPIKE_RATIO_FMT, P.RatioText(P.SpikeRatio())))
    for _, line in ipairs(P.SpikeLines()) do ns.Print(line) end
end
commands.price = function(arg)
    local map = { min = "min", ["최저"] = "min", ["최저가"] = "min",
        ["10"] = "p10", ["10%"] = "p10", p10 = "p10", ["하위10"] = "p10",
        ["20"] = "p20", ["20%"] = "p20", p20 = "p20", ["하위20"] = "p20" }
    if map[arg] then ns.Prices.SetMethod(map[arg]) end
    say(L.OPT_METHOD_TIP_TITLE, ns.Prices.MethodName())
end
commands.caps = printCaps
commands.salv = function(arg)
    local v = onOff(arg)
    if v ~= nil then ns.Valuation.SetSalvager(v) end
    say("salvager", ns.db.salvager and L.ON or L.OFF)
end
commands.cap = function(arg)
    local pct = tonumber(arg)
    if pct and pct > 0 and pct <= 100 then ns.db.capRatio = pct / 100 end
    say("cap", math.floor((ns.db.capRatio or ns.DEFAULTS.capRatio) * 100 + 0.5) .. "%")
    ns.Fire("DF_PRICES")
end
-- /df budget: 지금 예산 보기 · /df budget 300: 300골드로 고정 · /df budget gold (또는 0): 보유 골드(기본)
commands.budget = function(arg)
    local a = (arg or ""):lower()
    local g = tonumber(a)
    if a == "gold" or a == "auto" or a == "골드" or a == "보유" or (g and g <= 0) then
        ns.db.budgetMode = "gold"
    elseif g then
        ns.db.budgetMode = "fixed"
        ns.db.sessionBudget = math.floor(g * 10000)
    end
    say(L.BUDGET_LABEL, ns.Buy.BudgetText())
    ns.Fire("DF_BUY")
end
commands.max = function(arg)
    local g = tonumber(arg)
    if g and g >= 0 then ns.db.maxPrice = math.floor(g * 10000) end
    say("max", ns.db.maxPrice > 0 and ns.Gold(ns.db.maxPrice) or "-")
    ns.Fire("DF_PRICES")
end
-- /df minprofit 0.3: 최소 이익(골드). 기대값 - 가격이 이만큼 이상이어야 [다음 매물 구매]로 산다.
commands.minprofit = function(arg)
    local g = tonumber(arg)
    if g and g >= 0 then ns.db.minProfit = math.floor(g * 10000 + 0.5) end
    say("minprofit", ns.Gold(ns.db.minProfit or 0))
    ns.Fire("DF_PRICES")
end
-- /df rules: 구매 기준 보기(경매장에서 패널이 떠 있으면 구매 기준 창을 여닫는다)
commands.rules = function()
    ns.Print(ns.Buy.RulesText())
    local f = ns.Panel.frame
    if ns.AuctionHouseOpen() and f and f:IsShown() then ns.Panel.ToggleRules() end
end
commands.reset = function() ns.Buy.Reset() say("session", "0") end
commands.sell = function(arg)
    if arg == "faction" or arg == "neutral" then ns.db.sellHouse = arg end
    say("sell", ns.db.sellHouse)
    ns.Fire("DF_PRICES")
end
-- /df green|blue|epic on|off: 경매장 이득 매물·[스캔]·[다음 매물 구매]에 넣는 등급(고급·희귀·영웅)
local function qualityCommand(q)
    local key = ns.Valuation.QUALITY_KEY[q]
    return function(arg)
        local v = onOff(arg)
        if v ~= nil then ns.db.ahQuality[key] = v end
        say(ns.QualityName(q), ns.db.ahQuality[key] and L.ON or L.OFF)
        ns.Fire("DF_DEALS")
    end
end
commands.green = qualityCommand(2)
commands.blue = qualityCommand(3)
commands.epic = qualityCommand(4)
commands.delevel = function(arg)
    local lo, hi = (arg or ""):match("^(%d+)%s+(%d+)$")
    if lo then ns.db.deMinItemLevel, ns.db.deMaxItemLevel = tonumber(lo), tonumber(hi) end
    say("delevel", ns.db.deMinItemLevel .. "-" .. ns.db.deMaxItemLevel)
end
--- /df mark on|off: 기본 가방 칸에 분해 큐 표시(분해 아이콘·큐 순서)
commands.mark = function(arg)
    local v = onOff(arg)
    if v == nil then v = not ns.db.bagMarks end
    ns.BagPanel.SetMarks(v)
    say("mark", ns.db.bagMarks and L.ON or L.OFF)
end
commands.marks = commands.mark
commands.overlay = function(arg)
    local v, x = onOff(arg), tonumber(arg)
    if v ~= nil then ns.db.overlay.enabled = v end
    if x then ns.db.overlay.offset = x ns.db.overlay.enabled = true end
    say("overlay", (ns.db.overlay.enabled and L.ON or L.OFF) .. " " .. tostring(ns.db.overlay.offset))
    ns.Fire("DF_OVERLAY")
end
commands.options = function() ns.Options.Open() end
-- /df guide (/df 안내): 사용법 안내 다시 보기(UI/Guide.lua). 보이는 패널이 있으면 그 패널의 안내를 바로 띄운다.
commands.guide = function()
    if ns.Guide then ns.Guide.Command() end
end

------------------------------------------------------------------ /df trace: 렉·깜빡임 점검(v0.6.13)
-- 정해진 시간(기본 15초, /df trace 30) 동안 세어서 채팅창에 알리고 ns.db.trace 에 남긴다(다음 /reload·접속 종료 때
-- 저장 파일에 적힌다): 게임 전체의 아이템 정보 이벤트·요청과 아이템 키 정보 이벤트·조회(어느 애드온이 했든),
-- DustFlip 이 물은 정보의 도착(DF_ITEM_INFO), DustFlip 이 매물 목록을 새로 만들고 패널을 다시 그린 횟수와 걸린
-- 시간, 기본 툴팁을 새로 만든 횟수(SetItemKey), 찾아보기·아이템 검색 결과. 세는 것 말고는 바꾸지 않는다: 게임
-- 함수는 hooksecurefunc 로 뒤에서 엿보기만 하고, DustFlip 함수는 세는 동안만 감쌌다가 되돌린다.
local trace, traceHooked

local function bump(name, ms)
    if not trace then return end
    local c = trace.c[name]
    if not c then
        c = { n = 0, ms = 0 }
        trace.c[name] = c
    end
    c.n = c.n + 1
    if ms then c.ms = c.ms + ms end
end

local function nowMs() return debugprofilestop and debugprofilestop() or 0 end

local TRACE_EVENTS = { "GET_ITEM_INFO_RECEIVED", "ITEM_KEY_ITEM_INFO_RECEIVED", "AUCTION_HOUSE_BROWSE_RESULTS_UPDATED",
    "ITEM_SEARCH_RESULTS_UPDATED", "DF_ITEM_INFO" }

local function traceHooks()
    if traceHooked then return end
    traceHooked = true
    for _, ev in ipairs(TRACE_EVENTS) do ns.On(ev, function() bump(ev) end) end
    if hooksecurefunc then
        if C_Item and C_Item.RequestLoadItemDataByID then
            hooksecurefunc(C_Item, "RequestLoadItemDataByID", function() bump("RequestLoadItemDataByID") end)
        end
        if C_AuctionHouse and C_AuctionHouse.GetItemKeyInfo then
            hooksecurefunc(C_AuctionHouse, "GetItemKeyInfo", function() bump("GetItemKeyInfo") end)
        end
        if GameTooltip and GameTooltip.SetItemKey then
            hooksecurefunc(GameTooltip, "SetItemKey", function() bump("SetItemKey") end)
        end
    end
end

-- 세는 동안 감싸는 DustFlip 함수: { 모듈, 함수, 셀 이름 }. 매물 목록(Deals)은 새로 만들 때만 센다.
local TRACE_WRAP = { { "GearScan", "Deals", "deals" }, { "Panel", "RefreshDeals", "panel" },
    { "BagPanel", "Refresh", "bag" }, { "LogFrame", "Refresh", "log" } }

local function traceWrap()
    for _, w in ipairs(TRACE_WRAP) do
        local mod, name, label = ns[w[1]], w[2], w[3]
        local fn = type(mod) == "table" and mod[name] or nil
        if type(fn) == "function" then
            trace.orig[#trace.orig + 1] = { mod, name, fn }
            mod[name] = function(...)
                local count = label ~= "deals" or mod.cache == nil
                local t0 = nowMs()
                local a, b, c = fn(...)
                if count then bump(label, nowMs() - t0) end
                return a, b, c
            end
        end
    end
end

local function traceFinish()
    local t = trace
    if not t then return end
    trace = nil
    for _, o in ipairs(t.orig) do o[1][o[2]] = o[3] end
    local function n(k) return t.c[k] and t.c[k].n or 0 end
    local function ms(k) return math.floor((t.c[k] and t.c[k].ms or 0) + 0.5) end
    ns.Print(string.format(L.TRACE_LINE1_FMT, t.secs, n("GET_ITEM_INFO_RECEIVED"), n("RequestLoadItemDataByID"),
        n("ITEM_KEY_ITEM_INFO_RECEIVED"), n("GetItemKeyInfo")))
    ns.Print(string.format(L.TRACE_LINE2_FMT, n("DF_ITEM_INFO"), n("deals"), ms("deals"), n("panel"), ms("panel"),
        n("bag"), ms("bag")))
    ns.Print(string.format(L.TRACE_LINE3_FMT, n("SetItemKey"), n("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED"),
        n("ITEM_SEARCH_RESULTS_UPDATED")))
    local counts = {}
    for k, c in pairs(t.c) do counts[k] = { n = c.n, ms = math.floor(c.ms + 0.5) } end
    ns.db.trace = { at = time(), secs = t.secs, version = ns.version, ah = ns.AuctionHouseOpen(), counts = counts }
end

--- /df trace [초]: 렉·깜빡임 점검(위).
commands.trace = function(arg)
    if trace then
        ns.Print(L.TRACE_BUSY)
        return
    end
    local secs = math.floor(tonumber(arg) or 15)
    secs = math.max(5, math.min(120, secs))
    traceHooks()
    trace = { c = {}, orig = {}, secs = secs }
    traceWrap()
    ns.Print(string.format(L.TRACE_START_FMT, secs))
    C_Timer.After(secs, traceFinish)
end

--- /df lang [auto|en|de|…] (/df 언어): 언어. 설정 창 오른쪽 위 [언어]와 같다(고르면 UI 다시 불러오기를 묻는다).
--- 인자가 없거나 모르는 값이면 지금 언어와 고를 수 있는 값을 알린다.
commands.lang = function(arg)
    local code = ns.ParseLanguage(arg)
    if not code then
        ns.Print(string.format(L.LANG_NOW_FMT, ns.LanguageLabel(ns.db.lang)) .. " · /df lang " .. ns.LANG_SHORT)
        return
    end
    ns.Options.PickLanguage(code ~= "auto" and code or nil)
end
commands.language = commands.lang

--- /df layout [long] (/df 글자): 열린 DustFlip 창의 글자 점검(잘림·넘침·창 밖). long: 긴 골드 숫자로 그려 보고 점검.
commands.layout = function(arg)
    if ns.LayoutCheck then ns.LayoutCheck.Run((arg or ""):lower() == "long") end
end

-- 한글 명령어
local ALIASES = {
    ["큐"] = "queue", ["채우기"] = "add", ["비우기"] = "clear", ["가방"] = "bag", ["경매장"] = "ah",
    ["금지"] = "protect", ["금지해제"] = "unprotect", ["기록"] = "log", ["세션"] = "stats", ["스캔"] = "scan",
    ["자동"] = "auto", ["가격"] = "price", ["설정"] = "options", ["도움말"] = "help",
    ["예산"] = "budget", ["고급"] = "green", ["희귀"] = "blue", ["영웅"] = "epic",
    ["기준"] = "rules", ["최소이익"] = "minprofit", ["상한"] = "cap", ["최대"] = "max", ["표시"] = "mark",
    ["확인"] = "verify", ["급등"] = "spike", ["점검"] = "trace", ["추이"] = "trend", ["안내"] = "guide",
    ["언어"] = "lang", ["글자"] = "layout",
}

local function run(msg)
    local cmd, arg = (msg or ""):match("^%s*(%S*)%s*(.-)%s*$")
    cmd = (cmd or ""):lower()
    cmd = ALIASES[cmd] or cmd
    local fn = commands[cmd] or commands.help
    fn(arg)
end
ns.RunCommand = run

SLASH_DUSTFLIP1 = "/dustflip"
SLASH_DUSTFLIP2 = "/dflip"
SlashCmdList.DUSTFLIP = run

--- 다른 애드온이 이미 쓰는 슬래시 명령어인가.
local function slashTaken(cmd)
    for name in pairs(SlashCmdList) do
        if name ~= "DUSTFLIP" and name ~= "DUSTFLIPSHORT" then
            local i = 1
            while true do
                local s = _G["SLASH_" .. name .. i]
                if type(s) ~= "string" then break end
                if s:lower() == cmd then return true end
                i = i + 1
            end
        end
    end
    return false
end

ns.On("PLAYER_LOGIN", function()
    -- /df 는 짧아서 다른 애드온과 겹칠 수 있다. 비어 있을 때만 쓴다(겹치면 /dflip).
    if not slashTaken("/df") then
        SLASH_DUSTFLIPSHORT1 = "/df"
        SlashCmdList.DUSTFLIPSHORT = run
        ns.shortSlash = true
    end
    ns.RefreshGameNames()
    -- [분해] 버튼은 단축키가 바로 동작하도록 접속 때 만들어 둔다(가방 패널이 보이면 패널 위로 올라온다).
    ns.DEFrame.Create()
    ns.Options.Create()
    local slash = ns.shortSlash and "/df" or "/dflip"
    ns.Print(string.format(L.MSG_LOADED_FMT, ns.version, slash, slash))
end)

-- 미니맵 애드온 메뉴(있으면): 가방 패널(분해 큐) 열기/닫기.
function DustFlip_OnCompartmentClick()
    ns.BagPanel.Toggle()
end
