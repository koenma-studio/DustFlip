-- DustFlip: 공용 도구 — 언어, 이벤트, 출력, 돈 표시, 아이템 정보, 가방 칸.
local ADDON, ns = ...
ns.ADDON = ADDON

------------------------------------------------------------------ 언어
-- L[키]: 고른 언어(koKR 등) → enUS → 키 그대로 순서로 찾는다.
-- v0.6.17: 와우의 모든 언어. 처음에는 클라이언트 언어를 따르고, 설정 창의 [언어](ns.db.lang, nil = 자동)나
-- /df lang 으로 바꾼다. 글 안의 {salv}·{nexus} 는 게임 아이템 이름(비전 수거기·마력의 결정체)으로 바꾼다: 고른 언어가
-- 클라이언트 언어와 같으면 게임이 주는 이름(번역자가 짐작한 이름과 다를 수 있다), 다르거나 아직 모르면 그 언어 파일의
-- SALV_NAME·NEXUS_NAME.
ns.LOCALES = ns.LOCALES or {}

--- 고를 수 있는 언어(설정 창 목록 순서). 이름은 그 언어로 적어, 못 읽는 언어로 바꿨어도 자기 언어를 찾게 한다.
--- en: 라틴 글자가 아닌 이름의 영어 이름. 게임 글꼴에 그 글자가 없을 수 있어(다른 언어 클라이언트) 함께 적는다.
ns.LANGUAGES = {
    { code = "enUS", name = "English" },
    { code = "deDE", name = "Deutsch" },
    { code = "esES", name = "Español (EU)" },
    { code = "esMX", name = "Español (AL)" },
    { code = "frFR", name = "Français" },
    { code = "itIT", name = "Italiano" },
    { code = "ptBR", name = "Português (BR)" },
    { code = "ruRU", name = "Русский", en = "Russian" },
    { code = "koKR", name = "한국어", en = "Korean" },
    { code = "zhCN", name = "简体中文", en = "Chinese (Simplified)" },
    { code = "zhTW", name = "繁體中文", en = "Chinese (Traditional)" },
}
-- 따로 파일이 없는 클라이언트 언어는 가까운 언어로(영국·중국·대만 영어 → 영어, 포르투갈 → 브라질).
local SAME_AS = { enGB = "enUS", enCN = "enUS", enTW = "enUS", ptPT = "ptBR" }
-- /df lang 의 짧은 이름
local SHORT = { en = "enUS", de = "deDE", es = "esES", mx = "esMX", fr = "frFR", it = "itIT", pt = "ptBR",
    br = "ptBR", ru = "ruRU", ko = "koKR", kr = "koKR", cn = "zhCN", zh = "zhCN", tw = "zhTW" }
ns.LANG_SHORT = "auto|en|de|es|mx|fr|it|pt|ru|ko|cn|tw"

local active, names = {}, {}

local function raw(key)
    local v = active[key]
    if v == nil then
        local en = ns.LOCALES.enUS
        v = en and en[key]
    end
    return v
end

--- {salv}·{nexus} 를 이름으로 바꾼다. 표(도움말 줄 목록)는 바꿀 줄이 있을 때만 새 표로.
local function fill(v)
    if type(v) == "string" then
        if v:find("{", 1, true) then v = (v:gsub("{(%l+)}", names)) end
        return v
    end
    if type(v) == "table" then
        local out
        for i, s in ipairs(v) do
            if type(s) == "string" and s:find("{", 1, true) then
                out = out or { unpack(v) }
                out[i] = (s:gsub("{(%l+)}", names))
            end
        end
        return out or v
    end
    return v
end

ns.L = setmetatable({}, {
    __index = function(_, key)
        local v = raw(key)
        if v == nil then return key end
        return fill(v)
    end,
})

--- 언어 코드를 파일이 있는 언어로(enGB → enUS, esMX 파일이 없으면 esES, 모르면 enUS).
function ns.KnownLanguage(code)
    code = SAME_AS[code] or code
    if code == "esMX" and not ns.LOCALES.esMX then code = "esES" end
    if type(code) == "string" and ns.LOCALES[code] then return code end
    return "enUS"
end

--- 언어 이름(목록에 적힌 대로). 클라이언트 언어가 아니고 라틴 글자가 아니면 영어 이름을 괄호로 붙인다:
--- "Русский (Russian)". 클라이언트 언어의 글자는 늘 보인다.
function ns.LanguageName(code)
    for _, l in ipairs(ns.LANGUAGES) do
        if l.code == code then
            if l.en and code ~= ns.clientLanguage then return l.name .. " (" .. l.en .. ")" end
            return l.name
        end
    end
    return tostring(code)
end

--- 설정 값(ns.db.lang, nil = 자동)을 보이는 이름으로: "자동 (한국어)", "Deutsch".
function ns.LanguageLabel(setting)
    if setting == nil then return string.format(ns.L.LANG_AUTO_FMT, ns.LanguageName(ns.clientLanguage)) end
    return ns.LanguageName(ns.KnownLanguage(setting))
end

--- /df lang 의 인자를 언어 코드로: "auto"(자동), "de"·"deDE"·"dede" → "deDE", "enGB" → "enUS".
--- 모르거나 언어 파일이 없으면 nil.
function ns.ParseLanguage(arg)
    arg = (arg or ""):lower()
    if arg == "auto" or arg == "자동" then return "auto" end
    local code = SHORT[arg]
    if not code then
        for _, l in ipairs(ns.LANGUAGES) do
            if l.code:lower() == arg then code = l.code end
        end
    end
    if not code and #arg == 4 then code = SAME_AS[arg:sub(1, 2) .. arg:sub(3):upper()] end
    if code and (ns.LOCALES[code] or (code == "esMX" and ns.LOCALES.esES)) then return code end
    return nil
end

--- 게임이 주는 아이템 이름(정보가 없으면 묻고 nil). 끝내 없는 아이템이면 두 번까지만 묻는다.
local asked = {}
local function gameItemName(id)
    if type(id) ~= "number" or ns.ItemPending(id) then return nil end
    local name = (C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(id)) or (GetItemInfo and GetItemInfo(id))
    if type(name) == "string" and name ~= "" and not ns.Secret(name) then return name end
    asked[id] = (asked[id] or 0) + 1
    if asked[id] <= 2 then ns.RequestItem(id) end
    return nil
end

--- {salv}·{nexus} 이름을 다시 정한다(언어를 바꿀 때, 시작·접속할 때, 아이템 정보가 올 때). 게임 이름을 둘 다
--- 받았으면 다시 묻지 않는다.
local gotGameNames
function ns.RefreshGameNames()
    if gotGameNames then return end
    names.salv, names.nexus = raw("SALV_NAME"), raw("NEXUS_NAME")
    local D = ns.Data
    if not D or ns.language ~= ns.clientLanguage then return end
    local got = 0
    for token, id in pairs({ salv = D.SALVAGER_ITEM, nexus = D.SHARD and D.SHARD.nexus }) do
        local name = gameItemName(id)
        if name then
            names[token] = name
            got = got + 1
        end
    end
    gotGameNames = got == 2
end

--- code: "koKR" 같은 언어 코드, 또는 nil(클라이언트 언어).
function ns.SetLanguage(code)
    ns.clientLanguage = ns.KnownLanguage(GetLocale and GetLocale() or "enUS")
    ns.language = code and ns.KnownLanguage(code) or ns.clientLanguage
    active = ns.LOCALES[ns.language] or {}
    gotGameNames = nil
    ns.RefreshGameNames()
end
ns.SetLanguage(nil)

------------------------------------------------------------------ 이벤트
-- 게임 이벤트와 애드온 내부 이벤트(이름이 DF_ 로 시작)를 같은 방식으로 받는다.
local eventFrame = CreateFrame("Frame")
local handlers = {}

local function dispatch(event, ...)
    local list = handlers[event]
    if not list then return end
    for i = 1, #list do
        local ok, err = pcall(list[i], ...)
        if not ok then geterrorhandler()(err) end
    end
end

function ns.On(event, fn)
    local list = handlers[event]
    if not list then
        list = {}
        handlers[event] = list
        if not event:find("^DF_") then
            -- 이 클라이언트에 없는 이벤트면 조용히 넘어간다.
            pcall(eventFrame.RegisterEvent, eventFrame, event)
        end
    end
    list[#list + 1] = fn
end

--- 한 유닛(보통 "player")의 이벤트만 받는다. 파티·공격대에서 UNIT_AURA 같은 이벤트가 쏟아지는 것을 막는다.
function ns.OnUnit(event, unit, fn)
    local list = handlers[event]
    if not list then
        list = {}
        handlers[event] = list
        local f = CreateFrame("Frame")
        local ok = f.RegisterUnitEvent and pcall(f.RegisterUnitEvent, f, event, unit)
        if not ok then pcall(f.RegisterEvent, f, event) end
        f:SetScript("OnEvent", function(_, ev, ...) dispatch(ev, ...) end)
    end
    list[#list + 1] = fn
end

eventFrame:SetScript("OnEvent", function(_, event, ...) dispatch(event, ...) end)

--- 내부 이벤트 보내기(예: "DF_PRICES").
function ns.Fire(event, ...) dispatch(event, ...) end

--- 같은 이름의 호출을 `delay`초 안에 한 번으로 묶는다(화면 갱신용).
local pending = {}
function ns.Debounce(name, delay, fn)
    if pending[name] then return end
    pending[name] = true
    C_Timer.After(delay or 0.2, function()
        pending[name] = nil
        local ok, err = pcall(fn)
        if not ok then geterrorhandler()(err) end
    end)
end

------------------------------------------------------------------ 상태
--- 전투 중(보안 프레임을 바꿀 수 없음)인가.
function ns.Combat() return InCombatLockdown ~= nil and InCombatLockdown() == true end

--- '비밀값'(전투 중 애드온이 비교·계산할 수 없는 값)인가. 이런 값은 비교하는 순간 Lua 오류가 난다.
function ns.Secret(v) return issecretvalue ~= nil and issecretvalue(v) == true end

------------------------------------------------------------------ 출력
function ns.Print(msg)
    local frame = DEFAULT_CHAT_FRAME or ChatFrame1
    if frame then frame:AddMessage("|cff9b7bffDustFlip|r: " .. tostring(msg)) end
end

--- 같은 알림을 3초 안에 또 띄우지 않는다(키를 연타할 때 채팅창이 도배되지 않게).
local lastNotice, lastNoticeAt = nil, -100
function ns.Notice(msg)
    local now = GetTime and GetTime() or 0
    if msg == lastNotice and now - lastNoticeAt < 3 then return end
    lastNotice, lastNoticeAt = msg, now
    ns.Print(msg)
end

------------------------------------------------------------------ 돈
-- /df layout long(v0.6.17): 글자 점검 동안(ns.layoutLong) 모든 골드 값을 네 자리 골드(9999g 49s 99c, "9999.50g",
-- 합계 "9999g")로 그려 칸 폭을 본다. 99999999 는 "10000.00g"로 올라가 다섯 자리가 된다.
ns.LONG_COPPER = 99994999
local function longCopper(copper)
    if ns.layoutLong then return copper < 0 and -ns.LONG_COPPER or ns.LONG_COPPER end
    return copper
end

--- 아이콘이 붙은 전체 표기(툴팁·합계용). 포에버에는 전역 GetCoinTextureString 이 없고 C_CurrencyInfo 쪽에 있다.
function ns.Money(copper)
    if not copper then return "-" end
    copper = longCopper(copper)
    copper = math.floor(copper + 0.5)
    local sign = copper < 0 and "-" or ""
    copper = math.abs(copper)
    local coin = (C_CurrencyInfo and C_CurrencyInfo.GetCoinTextureString) or _G.GetCoinTextureString
    if coin then
        local ok, s = pcall(coin, copper)
        if ok and type(s) == "string" then return sign .. s end
    end
    return sign .. ns.Gold(copper)
end

--- 짧은 표기 "1.47g"(목록용). signed: 양수 앞에 + 를 붙인다.
--- est: 추정 구매가로 셈한 값(구매 기록이 없어 추정: AH/Bought.lua)이면 앞에 ns.EST_MARK("~1.47g", "~+0.32g").
ns.EST_MARK = "~"
function ns.Gold(copper, signed, est)
    if not copper then return "-" end
    copper = longCopper(copper)
    local s = string.format("%.2fg", copper / 10000)
    if signed and copper > 0 then s = "+" .. s end
    if est then s = ns.EST_MARK .. s end
    return s
end

--- 짧은 표기인데 실버 아래를 버린다("6.48g"). 상한처럼 '이 값 이하'인 값을 보일 때 쓴다: 반올림하면 상한 6g 48s 80c 가
--- "6.49g"로 보여서 6.49g 경매가 상한 이하처럼 보였다(v0.6.9).
function ns.GoldDown(copper)
    if not copper then return "-" end
    copper = longCopper(copper)
    return string.format("%.2fg", math.floor(copper / 100) / 100)
end

--- 합계용 짧은 표기: 100g 이상이면 골드 단위로 반올림("2592g", "~+492g"), 그 아래는 ns.Gold 와 같다("~+99.99g").
--- 날짜 줄·합계 줄·세션 줄처럼 칸이 좁은 곳에 쓴다. 정확한 값은 툴팁(ns.Money)에 둔다.
--- v0.6.13: 분해 기록 창의 날짜 줄은 칸 폭이 60이라 "2592.07g"(8글자)까지만 들어가고 "~2096.13g"·"~+491.94g"는
--- "~2096…"으로 잘렸다. 전체 합계 줄도 "순이익 ~+…"로 잘렸다(2026-12-12 스크린샷).
ns.SUM_WHOLE = 100 * 10000
function ns.GoldSum(copper, signed, est)
    if not copper then return "-" end
    copper = longCopper(copper)
    if math.abs(copper) < ns.SUM_WHOLE then return ns.Gold(copper, signed, est) end
    local g = math.floor(math.abs(copper) / 10000 + 0.5)
    local s = (copper < 0 and "-" or (signed and "+" or "")) .. g .. "g"
    if est then s = ns.EST_MARK .. s end
    return s
end

--- 남은 시간 "12:34".
function ns.Clock(seconds)
    seconds = math.max(0, math.floor(seconds or 0))
    return string.format("%d:%02d", math.floor(seconds / 60), seconds % 60)
end

--- 지난 시간(초) → "3분 전".
function ns.AgeText(age)
    if not age then return ns.L.AGE_NEVER end
    if age < 60 then return ns.L.AGE_NOW end
    if age < 3600 then return string.format(ns.L.AGE_MIN_FMT, math.floor(age / 60)) end
    if age < 86400 then return string.format(ns.L.AGE_HOUR_FMT, math.floor(age / 3600)) end
    return string.format(ns.L.AGE_DAY_FMT, math.floor(age / 86400))
end

--- 시각 → "3분 전".
function ns.Age(t)
    if not t then return ns.L.AGE_NEVER end
    return ns.AgeText(math.max(0, time() - t))
end

------------------------------------------------------------------ 아이템 정보
local GetItemInfo = (C_Item and C_Item.GetItemInfo) or _G.GetItemInfo
local GetItemInfoInstant = (C_Item and C_Item.GetItemInfoInstant) or _G.GetItemInfoInstant
ns.GetItemInfo, ns.GetItemInfoInstant = GetItemInfo, GetItemInfoInstant

--- 링크에서 아이템 ID.
function ns.ItemIDFromLink(link)
    if type(link) ~= "string" then return nil end
    return tonumber(link:match("item:(%d+)"))
end

------------------------------------------------------------------ 아이템 정보 기다리기(v0.6.13)
-- 클라이언트에 없는 아이템 정보를 읽으면(GetItemInfo 등) 클라이언트가 서버에 묻고, 답이 오면 GET_ITEM_INFO_RECEIVED
-- 가 온다(경매장 아이템 키 이름은 GetItemKeyInfo → ITEM_KEY_ITEM_INFO_RECEIVED). 이 두 이벤트는 기본 창의 목록,
-- 툴팁, 다른 애드온이 정보를 받을 때에도 쉬지 않고 온다.
-- 예전에는 DustFlip 이 이 이벤트마다 매물 목록을 새로 만들고 경매장 패널·가방 패널·기록 창을 다시 그렸고, 그러면서
-- 정보가 없는 아이템을 또 물었다. 그래서 답이 끝내 없는 아이템이 하나라도 있으면 "묻기 → 답 → 다시 그리기 → 또
-- 묻기"가 0.2초마다 그치지 않았다(2026-12-12 녹화: 경매장을 연 채로 렉이 심해지고 경매장 응답이 느려졌으며, 기본
-- 창에서 가리킨 줄의 툴팁이 0.2~1초마다 "아이템 정보 검색 중"으로 한 순간 바뀌었다. 기본 창은 가리킨 줄의 툴팁을
-- 0.2초마다 새로 만든다: AuctionHouseUtil.LineOnEnterCallback 의 UpdateTooltip. DustFlip 을 끄면 그렇지 않았다).
-- 이제는
--   - DustFlip 이 물은(정보가 없던) 아이템의 답이 왔을 때만 DF_ITEM_INFO 를 보내 다시 그린다(0.2초에 한 번으로 묶음).
--     다른 곳이 받은 정보의 이벤트로는 아무것도 하지 않는다.
--   - 아이템마다 ITEM_RETRY 초에 한 번만 묻는다: 묻고(asked) → 답이 오면 다시 그리며 한 번 더 읽고(answered) → 그래도
--     없거나 없는 아이템이라는 답(success = false)이면 ITEM_RETRY 가 지날 때까지 읽지도 묻지도 않는다(dead). 답을
--     기다리는 동안에도 읽지 않는다(읽기만 해도 클라이언트가 다시 묻는다).
--   - 아이템 키 이름은 한 번 받으면 기억해 두고 다시 묻지 않는다.
ns.ITEM_RETRY = 30

local itemAsked = {}     -- [아이템 ID] = { t = 물은 때(GetTime), state = "asked" | "answered" | "dead" }
local keyAsked = {}      -- [아이템 ID] = 같은 모양(경매장 아이템 키 이름)
local keyNames = {}      -- [키 문자열] = { name, quality }: 받은 아이템 키 이름(바뀌지 않는다)

local function clock() return GetTime and GetTime() or 0 end

local function idOf(linkOrID)
    if type(linkOrID) == "number" then return linkOrID end
    return ns.ItemIDFromLink(linkOrID)
end

local function recent(e) return e ~= nil and clock() - e.t < ns.ITEM_RETRY end

--- 지금 읽으면 안 되는가: 물은 뒤 답을 기다리거나, 답이 와도 없었다(ITEM_RETRY 초 안).
local function blocked(e) return recent(e) and e.state ~= "answered" end

--- 정보가 없었다(읽기 실패). 처음이거나 ITEM_RETRY 가 지났으면 물은 것으로 적고 true. 답이 왔는데도 없었으면 쉰다.
local function missed(map, id)
    local e = map[id]
    if recent(e) then
        if e.state == "answered" then e.state = "dead" end
        return false
    end
    map[id] = { t = clock(), state = "asked" }
    return true
end

--- 묻던 아이템의 답이 왔다: 한 번 다시 그린다(없는 아이템이라는 답이면 쉰다). 묻지 않았거나 이미 답을 받았으면 그대로.
local function answered(map, id, success)
    local e = map[id]
    if not (e and e.state == "asked") then return end
    if success == false then
        e.state = "dead"
        return
    end
    e.state = "answered"
    ns.Debounce("item.info", 0.2, function() ns.Fire("DF_ITEM_INFO") end)
end

--- 이 아이템의 정보를 지금 읽지 않는가(물어 두고 답을 기다리거나, 답이 와도 없어 쉬는 중). 그 사이 정보가 이벤트
--- 없이 들어왔으면(가방에 들어온 아이템 등. C_Item.IsItemDataCachedByID 는 묻지 않고 보기만 한다) 기다림을 지운다.
function ns.ItemPending(linkOrID)
    local id = idOf(linkOrID)
    if not (id and blocked(itemAsked[id])) then return false end
    if C_Item and C_Item.IsItemDataCachedByID then
        local ok, cached = pcall(C_Item.IsItemDataCachedByID, id)
        if ok and cached == true then
            itemAsked[id] = nil
            return false
        end
    end
    return true
end

--- 클라이언트에 아이템 정보를 요청한다(GET_ITEM_INFO_RECEIVED 로 돌아옴). 이미 있으면 아무것도 하지 않고, 물어
--- 두었으면 ITEM_RETRY 초가 지날 때까지 다시 묻지 않는다.
function ns.RequestItem(id)
    if type(id) ~= "number" or ns.ItemPending(id) then return end
    if C_Item and C_Item.IsItemDataCachedByID then
        local ok, cached = pcall(C_Item.IsItemDataCachedByID, id)
        if ok and cached == true then return end
    elseif GetItemInfo(id) ~= nil then
        return
    end
    if missed(itemAsked, id) and C_Item and C_Item.RequestLoadItemDataByID then
        pcall(C_Item.RequestLoadItemDataByID, id)
    end
end

ns.On("GET_ITEM_INFO_RECEIVED", function(itemID, success)
    if type(itemID) == "number" then answered(itemAsked, itemID, success) end
end)
ns.On("ITEM_KEY_ITEM_INFO_RECEIVED", function(itemID)
    if type(itemID) == "number" then answered(keyAsked, itemID) end
end)

-- 한 번 읽은 등급·템렙은 아이템 ID 마다 기억한다(v0.6.13). 아이템 ID 의 등급과 기본 템렙은 바뀌지 않는데, 클라이언트는
-- 받은 아이템 정보를 다 들고 있지 않는다: 다른 애드온이 아이템 수천 개의 정보를 한꺼번에 받으면(Auctionator 의 [전체
-- 검색]은 경매장의 모든 장비 정보를 받는다) 먼저 받은 정보가 빠져, 다시 읽으면 없고 또 물어야 한다. 매물 목록은 다른
-- 창의 찾아보기 줄의 등급을 이것으로 아는데, 그래서 정보가 빠졌다 다시 오는 아이템이 목록에서 빠졌다 들어오기를
-- 되풀이했다(2026-12-13: 전체 검색 뒤 이득 매물 1608 ↔ 1647개). 링크로 읽은 값은 기억하지 않는다(링크마다 다를 수 있다).
local knownQuality, knownLevel = {}, {}

--- 아이템 등급(0 회색 ~ 4 보라). 아직 캐시에 없으면 nil(그때 정보를 묻는다).
function ns.ItemQuality(linkOrID)
    local id = type(linkOrID) == "number" and linkOrID or nil
    if id and knownQuality[id] then return knownQuality[id] end
    if ns.ItemPending(linkOrID) then return nil end
    local q
    if C_Item and C_Item.GetItemQualityByID then
        local ok, got = pcall(C_Item.GetItemQualityByID, linkOrID)
        if ok then q = got end
    end
    if q == nil then
        q = select(3, GetItemInfo(linkOrID))
        if q == nil then ns.RequestItem(idOf(linkOrID)) end
    end
    if id and type(q) == "number" and not ns.Secret(q) then knownQuality[id] = q end
    return q
end

--- 아이템 레벨. 링크가 있으면 실제 레벨(무작위 옵션 포함)을 먼저 본다. 모르면 nil(그때 정보를 묻는다).
function ns.ItemLevel(linkOrID)
    if type(linkOrID) == "string" then
        local fn = (C_Item and C_Item.GetDetailedItemLevelInfo) or _G.GetDetailedItemLevelInfo
        if fn then
            local ok, lvl = pcall(fn, linkOrID)
            if ok and lvl and lvl > 0 then return lvl end
        end
    end
    local id = type(linkOrID) == "number" and linkOrID or nil
    if id and knownLevel[id] then return knownLevel[id] end
    if ns.ItemPending(linkOrID) then return nil end
    local _, _, _, lvl = GetItemInfo(linkOrID)
    if lvl == nil then ns.RequestItem(idOf(linkOrID)) end
    if id and type(lvl) == "number" and not ns.Secret(lvl) and lvl > 0 then knownLevel[id] = lvl end
    return lvl
end

--- 분류: classID(2 무기, 4 방어구), subclassID, 착용 부위.
function ns.ItemClass(linkOrID)
    local _, _, _, equipLoc, _, classID, subclassID = GetItemInfoInstant(linkOrID)
    return classID, subclassID, equipLoc
end

--- 아이콘 텍스처.
function ns.ItemIcon(linkOrID)
    local _, _, _, _, icon = GetItemInfoInstant(linkOrID)
    return icon
end

--- 글자 앞에 넣는 아이템 아이콘("|T…|t "). size 기본 14. 아이콘을 모르면 빈 문자열.
function ns.IconTag(linkOrID, size)
    local icon = linkOrID and ns.ItemIcon(linkOrID)
    if icon == nil then return "" end
    size = size or 14
    return string.format("|T%s:%d:%d|t ", tostring(icon), size, size)
end

--- 상점 판매가(동, 1개). 모르면 nil(그때 정보를 묻는다).
function ns.SellPrice(linkOrID)
    if ns.ItemPending(linkOrID) then return nil end
    local price = select(11, GetItemInfo(linkOrID))
    if price == nil then ns.RequestItem(idOf(linkOrID)) end
    return price
end

--- 아이템 이름(클라이언트 언어). 캐시에 없으면(그때 정보를 묻는다) 재료 표의 이름으로 대신한다.
function ns.ItemName(id)
    if not ns.ItemPending(id) then
        local name = (C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(id)) or GetItemInfo(id)
        if name then return name end
        ns.RequestItem(id)
    end
    local m = ns.Data and ns.Data.MATERIAL_BY_ID[id]
    if m then return (ns.clientLanguage == "koKR" and m.ko) or m.en end    -- 아이템 이름은 클라이언트 언어를 따른다
    return "item:" .. tostring(id)
end

--- 등급 이름: 게임의 정식 이름(ITEM_QUALITY2_DESC 등: 고급·희귀·영웅). 고른 언어가 게임 언어와 다르면 언어 파일의
--- 이름({salv}와 같은 규칙. v0.6.17: 영어로 바꾼 한국어 클라이언트의 설정 창에 "고급·희귀·영웅"만 한국어로 남았다).
--- colored 면 등급 색을 입힌다.
function ns.QualityName(q, colored)
    local name = ns.language == ns.clientLanguage and _G["ITEM_QUALITY" .. tostring(q) .. "_DESC"] or nil
    if type(name) ~= "string" or name == "" then name = ns.L["QUALITY_" .. tostring(q)] end
    local color = colored and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q]
    if color and color.hex then return color.hex .. name .. "|r" end
    return name
end

--- 등급 색을 입힌 이름.
function ns.ColoredName(id, link)
    local name = link and link:match("%[(.-)%]") or ns.ItemName(id)
    local q = ns.ItemQuality(link or id)
    local color = q and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q]
    if color and color.hex then return color.hex .. name .. "|r" end
    return name
end

--- 경매장 아이템 키의 이름을 등급 색으로. 무작위 접미사가 붙은 이름이다(예: "힘의 신월 도끼").
--- 클라이언트에 정보가 아직 없으면 기본 이름을 주고, 정보를 받아 오면 ITEM_KEY_ITEM_INFO_RECEIVED 가 온다(위
--- "아이템 정보 기다리기": 받은 이름은 기억하고, 묻는 것은 ITEM_RETRY 초에 한 번).
function ns.ItemKeyName(key)
    local ks = string.format("%s:%s:%s:%s", tostring(key.itemID), tostring(key.itemLevel or 0),
        tostring(key.itemSuffix or 0), tostring(key.battlePetSpeciesID or 0))
    local got = keyNames[ks]
    if not got and not blocked(keyAsked[key.itemID]) then
        local AH = C_AuctionHouse
        local info = AH and AH.GetItemKeyInfo and AH.GetItemKeyInfo(key)
        local name = info and info.itemName
        if type(name) == "string" and name ~= "" and not ns.Secret(name) then
            got = { name = name, quality = info.quality }
            keyNames[ks] = got
        else
            missed(keyAsked, key.itemID)          -- GetItemKeyInfo 가 이미 물었다
        end
    end
    if got then
        local color = got.quality and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[got.quality]
        if color and color.hex then return color.hex .. got.name .. "|r" end
        return got.name
    end
    return ns.ColoredName(key.itemID)
end

--- 채팅 입력창에 아이템 링크를 넣는다(Shift+클릭).
function ns.InsertLink(link)
    if not link then return end
    local insert = (ChatFrameUtil and ChatFrameUtil.InsertLink) or _G.ChatEdit_InsertLink
    if insert then pcall(insert, link) end
end

------------------------------------------------------------------ 가방
--- 마지막 가방 번호(배낭 0 ~ 가방 4).
local function lastBag()
    return (Constants and Constants.InventoryConstants and Constants.InventoryConstants.NumBagSlots)
        or _G.NUM_BAG_SLOTS or 4
end

--- 가방 칸마다 fn(bag, slot)을 부른다. fn 이 true 를 돌려주면 멈춘다. (배낭 0 ~ 가방 4)
function ns.EachBagSlot(fn)
    for bag = 0, lastBag() do
        for slot = 1, (C_Container.GetContainerNumSlots(bag) or 0) do
            if fn(bag, slot) then return end
        end
    end
end

--- 분해할 수 있는 자리인가: 메고 있는 가방(배낭 0 ~ 가방 4)의 있는 칸. 착용 칸·은행·열쇠고리는 아니다.
--- 보안 버튼은 target-slot 만 있고 target-bag 이 없으면 착용 칸(장비 칸 번호)을 겨누므로, 겨누기 전에 늘 본다.
function ns.IsBagSlot(bag, slot)
    if type(bag) ~= "number" or type(slot) ~= "number" then return false end
    if bag < 0 or bag > lastBag() or bag % 1 ~= 0 or slot < 1 or slot % 1 ~= 0 then return false end
    return slot <= (C_Container.GetContainerNumSlots(bag) or 0)
end

--- 착용 중인 아이템(장비 칸 1~19)의 GUID → 장비 칸 번호. 분해 큐·[분해] 버튼은 이 아이템을 언제나 뺀다.
--- 장비를 바꾸면(PLAYER_EQUIPMENT_CHANGED) 다시 읽는다.
local equipped
function ns.EquippedGUIDs()
    if equipped then return equipped end
    local out = {}
    local first, last = _G.INVSLOT_FIRST_EQUIPPED or 1, _G.INVSLOT_LAST_EQUIPPED or 19
    if ItemLocation and ItemLocation.CreateFromEquipmentSlot and C_Item and C_Item.GetItemGUID then
        for slot = first, last do
            local ok, loc = pcall(ItemLocation.CreateFromEquipmentSlot, ItemLocation, slot)
            if ok and loc then
                local exists = true
                if C_Item.DoesItemExist then
                    local okE, e = pcall(C_Item.DoesItemExist, loc)
                    exists = okE and e
                end
                if exists then
                    local okG, guid = pcall(C_Item.GetItemGUID, loc)
                    if okG and type(guid) == "string" and guid ~= "" and not ns.Secret(guid) then out[guid] = slot end
                end
            end
        end
    end
    equipped = out
    return out
end

--- 이 GUID 의 아이템을 착용 중인가.
function ns.IsEquipped(guid)
    return guid ~= nil and ns.EquippedGUIDs()[guid] ~= nil
end

--- 착용 정보를 다음에 다시 읽는다.
function ns.ForgetEquipped() equipped = nil end
ns.On("PLAYER_EQUIPMENT_CHANGED", function() equipped = nil end)
ns.On("PLAYER_ENTERING_WORLD", function() equipped = nil end)
ns.On("BAG_UPDATE_DELAYED", function() equipped = nil end)

--- 가방 칸에 든 아이템의 고유 식별자(GUID). 가방을 정리해도 같은 물건을 가리킨다.
--- GUID 를 얻지 못하는 경우에만 "칸 + 아이템 ID"로 대신한다.
function ns.SlotGUID(bag, slot)
    if ItemLocation and ItemLocation.CreateFromBagAndSlot and C_Item and C_Item.GetItemGUID then
        local ok, loc = pcall(ItemLocation.CreateFromBagAndSlot, ItemLocation, bag, slot)
        if ok and loc then
            local exists = true
            if C_Item.DoesItemExist then
                local okE, e = pcall(C_Item.DoesItemExist, loc)
                exists = okE and e
            end
            if exists then
                local okG, guid = pcall(C_Item.GetItemGUID, loc)
                if okG and type(guid) == "string" and guid ~= "" and not ns.Secret(guid) then return guid end
            end
        end
    end
    local id = C_Container.GetContainerItemID(bag, slot)
    if id then return "slot:" .. bag .. ":" .. slot .. ":" .. id end
    return nil
end

--- 경매장이 열려 있는가. 닫힘 이벤트를 받았으면 창 상태와 상관없이 닫힌 것으로 본다.
ns.On("AUCTION_HOUSE_SHOW", function() ns.ahOpen = true end)
ns.On("AUCTION_HOUSE_CLOSED", function() ns.ahOpen = false end)
function ns.AuctionHouseOpen()
    if ns.ahOpen == false then return false end
    return AuctionHouseFrame ~= nil and AuctionHouseFrame:IsShown()
end
