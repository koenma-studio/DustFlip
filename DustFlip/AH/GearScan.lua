-- DustFlip: 스캔 — [재료] 재료 시세, [매물] 고른 등급의 무기·방어구 경매 전체(이득 매물 찾기), [전체] 둘 다.
--
-- 0. 버튼 셋(v0.6.8). v0.6.7 까지는 [스캔] 하나가 재료 시세(오래됐으면)와 장비를 이어서 읽었다. 재료 24종은 하나씩
--    검색해야 해서 느리고(첫 요청에 답이 없는 일이 잦다: AH/Prices.lua), 장비 찾아보기는 쪽마다 바로 답이 와서 몇 초면
--    끝난다. 그래서 매물만 찾을 때 재료를 기다리지 않게 나눴다.
--    [재료] = Prices.Scan. [매물] = 저장된 재료 시세로 장비만(시세가 하나도 없으면 재료부터). [전체] = 재료 → 장비.
--    재료 검색과 장비 검색은 같은 요청 줄을 쓰고, 장비 쪽이 우선이라(AH/Queue.lua) 함께 돌면 장비부터 끝난다.
--    열 때 자동 스캔(autoScan): 경매장을 열면 [매물](마지막 매물 스캔이 autoScanMinutes 보다 오래됐거나 안 읽은 등급이
--    있으면)과, 재료 시세가 그보다 오래됐으면 재료도 받는다. v0.6.7 까지는 재료만 받아서, 열고 기다려도 목록이 비어
--    기본 창에서 무기·방어구를 직접 검색해야 매물이 떴다. 패널을 꺼 두었으면 매물은 찾지 않는다.
-- 1. 재료: Prices.Scan(재료 24종 중 고른 재료: [재료] 왼쪽 톱니, v0.6.13). [전체]의 장비 검색은 재료 시세가 다 들어온 뒤 시작한다.
-- 2. 장비: 등급(고급·희귀·영웅 중 고른 것) × 종류(방어구·무기 중 구매 기준 창에서 고른 것, v0.6.25)마다 경매장
--    '찾아보기'(SendBrowseQuery)를 한 번씩 보내고, 모든 쪽을 끝까지 읽는다(RequestMoreBrowseResults). 포에버 경매장은
--    찾아보기 결과를 가격순으로 주지 않아 중간에 멈출 수 없다. 쪽이 오면 줄마다 바로 판정한다: 등급·종류는 검색
--    조건으로 알고, 템렙은 줄의 아이템 키에 있으므로 서버에 아이템 정보를 묻지 않는다.
--    분해 기대값의 KEEP_RATIO 배보다 비싼 줄은 버린다(가격 기준을 바꿔도 이득이 될 일이 없는 줄).
--    템렙 범위(구매 기준 창)는 검색 조건에 없어서(찾아보기의 레벨 칸은 착용 레벨) 줄은 모두 기억하고 매물 목록에서
--    거른다. 그래서 범위를 바꾸면 다시 스캔하지 않아도 목록이 바로 바뀐다.
-- 3. 요청은 경매장 요청 줄(Queue)로 하나씩 보낸다. 쪽이 WAITS 초 안에 안 오면 다시 요청하고, 그래도 안 오면 그 검색은
--    읽은 데까지만 쓰고 QUIET 초 뒤 다음 검색으로 넘어간다(포기한 검색의 늦은 쪽이 다음 검색에 섞이지 않게).
--    종류(방어구·무기)가 번갈아 가도록 검색 순서를 짜서, 다른 종류의 줄이 대부분인 쪽은 이전 검색의 쪽으로 보고 버린다.
--    한 종류만 찾으면 번갈아 갈 수 없어 늦은 쪽을 종류로 가려내지 못한다(다른 등급으로 잘못 셀 수 있다). 그래서 포기한
--    검색 다음 검색이 같은 종류면 QUIET_SAME 초를 쉰다.
-- 4. 다른 창·애드온이 찾아보기를 보내면 결과 목록이 바뀌므로 장비 스캔을 멈춘다(그때까지 찾은 매물은 둔다).
--    재료 시세를 기다리던 장비 검색도 취소한다(플레이어가 직접 검색한 목록을 나중에 덮어쓰지 않게).
--    그 찾아보기의 무기·방어구 줄은 기억해 매물 목록에 함께 둔다(GS.extra, v0.6.9: 그 목록이 다음 검색으로 바뀌어도
--    빠지지 않게).
-- 5. 매물을 골라 그 아이템의 경매를 검색하면(또는 사면) 그 결과로 최저가를 확인한다(GS.checked). 살 수 있는 경매가
--    없으면 목록에서 뺀다. 확인한 값은 경매장의 요약 값(찾아보기의 최저가·개수)이 그대로인 동안 쓴다. 새 스캔 뒤에도
--    요약 값이 같으면 쓴다(v0.6.11. 0.6.10 까지는 새 스캔에서 지워서, 입찰만 되는 매물이 스캔마다 되살아났다).
-- 6. 매물 확인(v0.6.11, 아래 "매물 확인"): 찾아보기의 요약 최저가는 즉시 구입가인지 입찰가인지 알려 주지 않는다.
--    입찰만 되는 경매(즉시 구입가 없음)는 시작 입찰가가 낮아 이익이 커 보여 목록 맨 위에 섰다가, 열면 빠졌다.
--    그래서 목록 맨 위 매물의 경매 목록을 알아서 하나씩 받아 보고, 즉시 구입할 경매가 없는 매물은 뺀다.
local _, ns = ...
local L = ns.L
local Data = ns.Data
local AH = C_AuctionHouse

local GS = { state = "idle", seq = 0, rows = {}, extra = {}, checked = {}, stamp = 0, seen = 0, ownBrowse = false,
    memo = {}, mode = nil, auto = false, vfail = {}, vtask = nil, verifying = false, userAt = nil, oneSlot = false }
ns.GearScan = GS

GS.WAITS = { 2.5, 4, 5.5 } -- 다음 쪽을 시도마다 기다리는 시간(초). 셋 다 답이 없으면 그 검색은 읽은 데까지만 쓴다
GS.BROWSE_WAITS = { 4, 4, 4 } -- 검색의 첫 쪽(새 검색을 다시 보내면 처음부터 다시 읽으므로 넉넉히 기다린다)
GS.MAX_PAGES = 80     -- 한 검색에서 읽는 최대 쪽 수(한 쪽 = 최대 500줄)
GS.KEEP_RATIO = 2     -- 분해 기대값의 이 배수보다 비싼 줄은 버린다
GS.QUIET = 1.5        -- 포기한 검색 다음 검색을 보내기 전에 기다리는 시간(초)
GS.QUIET_SAME = 5     -- 그 다음 검색이 같은 종류일 때(한 종류만 찾을 때, v0.6.25): 늦은 쪽을 종류로 가려낼 수 없다
GS.PRIO = 1           -- 요청 줄 우선순위: 재료 검색(0)보다 먼저, 플레이어가 고른 검색(2)보다 나중
GS.AUTO_DELAY = 1     -- 경매장을 열고 자동 스캔을 시작하기까지(초): 블리자드 창이 열 때 보내는 검색 뒤에

local FILTER = Enum and Enum.AuctionHouseFilter
local QUALITY_FILTER = {}
if FILTER then
    QUALITY_FILTER[2], QUALITY_FILTER[3], QUALITY_FILTER[4] = FILTER.UncommonQuality, FILTER.RareQuality, FILTER.EpicQuality
end
-- 방어구와 무기를 번갈아 검색한다(위 3의 '이전 검색의 쪽' 판별이 이 순서에 기댄다).
local CLASSES = { Data.CLASS_ARMOR, Data.CLASS_WEAPON }
GS.CLASSES = CLASSES

local ourSend = false
local startPass, nextPass

--- 아이템 키 → "아이템ID:템렙:접미사" (같은 아이템의 템렙·접미사별 줄을 따로 센다).
function GS.KeyString(k)
    return tostring(k.itemID) .. ":" .. tostring(k.itemLevel or 0) .. ":" .. tostring(k.itemSuffix or 0)
end

--- 무기·방어구 이름(화면용).
function GS.ClassName(classID)
    if classID == Data.CLASS_WEAPON then return L.GEAR_WEAPON end
    return L.GEAR_ARMOR
end

--- 스캔할 등급(경매장 패널에서 고른 것, 고급 → 영웅 순).
local function qualities()
    local out = {}
    for q = 2, 4 do
        if ns.Valuation.Wanted(q) then out[#out + 1] = q end
    end
    return out
end

--- 스캔할 종류(구매 기준 창에서 고른 것, 방어구 → 무기 순, v0.6.25).
local function classes()
    local out = {}
    for _, c in ipairs(CLASSES) do
        if ns.Valuation.WantedClass(c) then out[#out + 1] = c end
    end
    return out
end

--- 장비 스캔이 돌고 있는가(재료 시세를 기다리는 중 포함). GS.mode = "gear"([매물]) | "all"([전체]).
function GS.Busy() return GS.state ~= "idle" end

------------------------------------------------------------------ 줄 판정
--- 클라이언트 자료에 있는 아이템의 분류(서버에 묻지 않는다). 모르면 nil.
local function classOf(id)
    local info = ns.GetItemInfoInstant
    if not info then return nil end
    local _, _, _, _, _, c = info(id)
    return c
end

--- 등급·종류·템렙의 분해 기대값(시세가 빠진 재료가 있으면 nil). 스캔과 매물 목록(couldPay)이 함께 쓰고, 기억해 둔다
--- (시세·설정·경매장 종류가 바뀌거나 새 스캔을 시작하면 지운다).
--- id 를 주면 유연한 자연의 정수가 함께 나오는 아이템(Valuation.NatureSource)은 따로 센다(음수 칸, v0.6.22).
--- 비전 수거기 보너스는 매물 평가와 같이 녹템 분해표 결과(고급, 템렙 5~20 희귀)에만 넣는다.
local function bandValue(q, c, ilvl, id)
    local byQ = GS.memo[q]
    if not byQ then byQ = {} GS.memo[q] = byQ end
    local byC = byQ[c]
    if not byC then byC = {} byQ[c] = byC end
    local nature = ns.Valuation.NatureSource(id)
    local slot = nature and -ilvl or ilvl
    local v = byC[slot]
    if v == nil then
        v = false
        local out = ns.Valuation.Outcomes(q, c, ilvl, nature and id or nil)
        if out then
            local value, missing = ns.Valuation.ValueOf(out, ns.db.salvager and out.green == true)
            if not missing and value > 0 then v = value end
        end
        byC[slot] = v
    end
    return v or nil
end

--- 찾아보기 결과 한 줄을 판정해 쓸 만하면 기억한다.
local function take(r, pass)
    GS.seen = GS.seen + 1
    local key = type(r) == "table" and r.itemKey
    local id, price = key and key.itemID, type(r) == "table" and r.minPrice
    if not id or type(price) ~= "number" or price <= 0 then return end
    local c = classOf(id)
    if c and c ~= pass.classID then return end
    if ns.NoDisenchant and ns.NoDisenchant(id) then return end
    local ilvl = tonumber(key.itemLevel) or 0
    if ilvl < 1 then return end
    local value = bandValue(pass.quality, pass.classID, ilvl, id)
    if not value or price > value * GS.KEEP_RATIO then return end
    GS.rows[GS.KeyString(key)] = { r = r, quality = pass.quality, classID = pass.classID, stamp = GS.stamp }
end

--- 쪽의 줄 중 이 종류인 줄 수와 다른 종류인 줄 수(클라이언트 자료로 알 수 있는 줄만).
local function classCount(list, from, classID)
    local same, other = 0, 0
    for i = from, #list do
        local k = type(list[i]) == "table" and list[i].itemKey
        local c = k and k.itemID and classOf(k.itemID)
        if c then
            if c == classID then same = same + 1 else other = other + 1 end
        end
    end
    return same, other
end

------------------------------------------------------------------ 검색 순서
local function advance()
    local pass = GS.pass
    if GS.state ~= "browsing" or not pass then return end
    local full = AH.HasFullBrowseResults and AH.HasFullBrowseResults()
    if full or pass.pages >= GS.MAX_PAGES then
        pass.full = full and true or false
        return nextPass(false)
    end
    local t = { kind = "more", prio = GS.PRIO, waits = GS.WAITS,
        send = function() AH.RequestMoreBrowseResults() end }
    t.onDone = advance
    t.onFail = function() if GS.task == t then nextPass(true) end end
    GS.task = t
    ns.Queue.Add(t)
end

--- 다음 검색으로. gaveUp = 이번 검색이 끝까지 오지 않았다(늦은 쪽이 섞이지 않게 잠깐 쉬었다 간다). 다음 검색이 같은
--- 종류면(한 종류만 찾을 때) 늦은 쪽을 종류로 가려낼 수 없어서 더 오래(QUIET_SAME) 쉰다.
function nextPass(gaveUp)
    GS.task = nil
    if not gaveUp then return startPass() end
    local seq = GS.seq
    local now, after = GS.pass, GS.passes and GS.passes[GS.index + 1]
    local same = now and after and now.classID == after.classID
    C_Timer.After(same and GS.QUIET_SAME or GS.QUIET, function()
        if GS.seq == seq and GS.state == "browsing" and GS.task == nil then startPass() end
    end)
end

function startPass()
    GS.index = GS.index + 1
    local pass = GS.passes[GS.index]
    if not pass then return GS.Finish() end
    GS.pass = pass
    local query = {
        searchString = "",
        sorts = ns.Queue.SORTS,
        filters = { QUALITY_FILTER[pass.quality] },
        itemClassFilters = { { classID = pass.classID } },
    }
    local t = { kind = "browse", prio = GS.PRIO, waits = GS.BROWSE_WAITS }
    t.send = function()
        ourSend = true
        local ok, err = pcall(AH.SendBrowseQuery, query)
        ourSend = false
        if not ok then error(err, 0) end
        GS.ownBrowse = true
        GS.Dirty()
    end
    t.onDone = advance
    t.onFail = function() if GS.task == t then nextPass(true) end end
    GS.task = t
    ns.Queue.Add(t)
    ns.Fire("DF_SCAN")
end

--- 경매장이 찾아보기 결과를 보냈다. added = 다음 쪽에서 새로 온 줄(ADDED), nil = 목록 전체를 읽는다(UPDATED).
function GS.OnResults(added)
    local t = GS.task
    if GS.state ~= "browsing" or not t or ns.Queue.busy ~= t then return end
    local pass = GS.pass
    local list, from
    if type(added) == "table" then
        if t.kind ~= "more" then return end            -- 새 검색의 첫 쪽은 UPDATED 로 온다
        list, from = added, 1
    else
        list = (AH.GetBrowseResults and AH.GetBrowseResults()) or {}
        from = pass.got + 1
        -- 같은 목록이 또 왔다(아이템 정보가 들어올 때 게임이 되풀이한다): 새 쪽이 아니다.
        if #list < from and not (t.kind == "browse" and pass.pages == 0) then return end
    end
    local same, other = classCount(list, from, pass.classID)
    if other > same then return end                   -- 다른 종류가 대부분: 이전 검색의 늦은 쪽
    GS.stamp = GS.stamp + 1
    for i = from, #list do take(list[i], pass) end
    GS.Dirty()
    pass.got = pass.got + math.max(0, #list - from + 1)
    pass.pages = pass.pages + 1
    ns.Fire("DF_DEALS")
    ns.Queue.Answer(t)
end

------------------------------------------------------------------ 시작·끝
--- 장비 검색을 시작한다(재료 시세가 다 들어온 뒤).
function GS.Begin()
    local passes, kinds = {}, classes()
    for _, q in ipairs(qualities()) do
        for _, c in ipairs(kinds) do passes[#passes + 1] = { quality = q, classID = c, got = 0, pages = 0 } end
    end
    if #passes == 0 then
        GS.state = "idle"
        ns.Print(#kinds == 0 and L.GEAR_NO_CLASS or L.GEAR_NO_QUALITY)
        ns.Fire("DF_SCAN")
        return
    end
    GS.passes, GS.index, GS.pass, GS.task = passes, 0, nil, nil
    -- 새 스캔은 경매장을 처음부터 다시 읽는다: 다른 창의 찾아보기 줄도 지운다. 지금부터 오는 찾아보기 결과는 이 스캔의
    -- 것으로 본다(첫 검색을 보내기 전에 늦게 온 다른 창의 결과를 다시 담지 않게).
    -- 경매 목록으로 확인한 값(GS.checked) 중 본 것이 있는 값은 남긴다(v0.6.11): 즉시 구입 최저가, 또는 입찰만 되는
    -- 경매만 있음. 새 요약 줄의 최저가·개수가 확인할 때와 같으면 그대로 쓰고(입찰만 되는 매물이 스캔마다 되살아나지
    -- 않게), 다르면 요약 줄을 쓴다. 살 경매가 하나도 없던 값(다 팔림, 내 경매·사려던 경매뿐)은 지운다: 산 직후처럼
    -- 결과가 잠깐 비어 보였을 수 있고, 정말 팔렸으면 새 스캔에 그 줄이 없다. 줄에서 기다리던 확인 검색은 뺀다.
    GS.rows, GS.extra, GS.seen, GS.memo = {}, {}, 0, {}
    for ks, c in pairs(GS.checked) do
        if not (c.lo or c.bid) then GS.checked[ks] = nil end
    end
    ns.Queue.Cancel(function(t) return t.verify == true and t ~= ns.Queue.busy end)
    GS.ownBrowse = true
    GS.Dirty()
    GS.qualities, GS.classes = {}, {}
    for _, p in ipairs(passes) do GS.qualities[p.quality], GS.classes[p.classID] = true, true end
    GS.startedAt, GS.house = time(), ns.House.Key()
    GS.state = "browsing"
    ns.Fire("DF_DEALS")
    startPass()
end

--- 모든 검색을 다 읽었다.
function GS.Finish()
    local n, auto = #GS.AllDeals(), GS.auto
    GS.state, GS.task, GS.pass, GS.mode, GS.auto = "idle", nil, nil, nil, false
    GS.at = time()
    -- 끝까지 읽은 마지막 스캔(자동 스캔이 본다)
    GS.done = { at = GS.at, house = GS.house, qualities = GS.qualities, classes = GS.classes }
    -- 경매장을 열 때 알아서 한 스캔은 알리지 않는다(재료 자동 갱신과 같다). 결과는 패널의 매물 줄에 나온다.
    if not auto then
        ns.Print(string.format(L.GEAR_DONE_FMT, GS.seen, n, ns.Clock(time() - (GS.startedAt or time()))))
    end
    ns.Fire("DF_SCAN")
    ns.Fire("DF_DEALS")
end

local function isGear(t) return t.kind == "browse" or t.kind == "more" end

--- 장비 스캔을 끝낸다(남은 검색은 보내지 않는다). 그때까지 찾은 매물은 둔다.
local function halt()
    GS.seq = GS.seq + 1
    ns.Queue.Cancel(isGear)
    if GS.state == "browsing" then GS.at = time() end
    GS.state, GS.task, GS.pass, GS.mode, GS.auto = "idle", nil, nil, nil, false
end

--- 장비 스캔을 시작할 수 있는가. 아니면 이유를 알리고(auto 면 조용히) false.
local function canStart(auto)
    local function say(msg) if not auto then ns.Print(msg) end end
    if GS.state ~= "idle" then
        if not auto then ns.Notice(L.GEAR_RUNNING) end
        return false
    end
    if not ns.AuctionHouseOpen() then say(L.MSG_AH_CLOSED) return false end
    if not next(QUALITY_FILTER) then say(L.GEAR_NO_FILTER) return false end
    if #qualities() == 0 then say(L.GEAR_NO_QUALITY) return false end
    if #classes() == 0 then say(L.GEAR_NO_CLASS) return false end
    return true
end

--- [매물]: 고른 등급의 무기·방어구 경매를 모두 읽어 이득 매물을 찾는다. 재료 시세는 저장된 것을 쓴다(다시 받지 않는다).
--- 시세가 하나도 없으면(처음) 재료부터 받는다. 재료 시세가 갱신 중이어도 기다리지 않는다(요청 줄에서 장비가 먼저 간다).
--- auto = 경매장을 열 때 자동으로. @return boolean started
function GS.ScanGear(auto)
    if not canStart(auto) then return false end
    local P = ns.Prices
    GS.seq = GS.seq + 1
    GS.mode, GS.auto, GS.state = "gear", auto and true or false, "waiting"
    local priced = P.HasPrices()
    if not priced and not P.scanning then
        if not P.Scan(auto) then
            GS.state, GS.mode, GS.auto = "idle", nil, false
            return false
        end
        if not auto then ns.Print(L.GEAR_NEED_PRICES) end
    end
    ns.Fire("DF_SCAN")
    if priced and GS.state == "waiting" then GS.Begin() end
    return true
end

--- [전체]: 재료 시세를 새로 받은 다음 고른 등급의 무기·방어구 전체. 재료 시세가 이미 갱신 중이면 그것을 기다린다.
--- 재료 고르기 창에서 재료를 모두 껐으면 매물만 찾는다([매물]과 같다).
--- auto = 경매장을 열 때 자동으로(재료 시세가 하나도 없을 때). @return boolean started
function GS.ScanAll(auto)
    local P = ns.Prices
    if GS.state == "idle" and ns.AuctionHouseOpen() and not next(QUALITY_FILTER) then
        -- 등급 검색이 없는 클라이언트: 재료 시세만
        P.Scan(auto)
        if not auto then ns.Print(L.GEAR_NO_FILTER) end
        return false
    end
    if not P.scanning and #P.ScanList() == 0 and P.HasPrices() then
        if not GS.ScanGear(auto) then return false end
        GS.mode = "all"                     -- [전체]로 시작했다: [전체]가 [중지]가 된다
        ns.Fire("DF_SCAN")
        return true
    end
    if not canStart(auto) then return false end
    GS.seq = GS.seq + 1
    GS.mode, GS.auto, GS.state = "all", auto and true or false, "waiting"
    if not P.scanning and not P.Scan(auto) then
        GS.state, GS.mode, GS.auto = "idle", nil, false
        return false
    end
    ns.Fire("DF_SCAN")
    return true
end

--- [재료]: 고른 재료(재료 고르기 창)의 시세만 새로 받는다(걸린 시간을 알린다). @return boolean started
function GS.ScanMats()
    if ns.Prices.scanning then ns.Notice(L.MATS_RUNNING) return false end
    return ns.Prices.Scan()
end

--- 모두 멈춘다([전체] 중지, /df scan stop): 장비 스캔과 재료 시세 갱신. 그때까지 받은 시세와 찾은 매물은 둔다.
function GS.Stop()
    local running = GS.state ~= "idle"
    if not running and not ns.Prices.scanning then return end
    if running then halt() end
    ns.Prices.Stop()
    ns.Print(L.GEAR_STOPPED)
    ns.Fire("DF_SCAN")
    ns.Fire("DF_DEALS")
end

--- [매물] 중지: 장비 스캔만 멈춘다(재료 시세 갱신은 하던 대로 끝까지). 찾은 매물은 둔다.
function GS.StopGear()
    if GS.state == "idle" then return end
    halt()
    ns.Print(L.GEAR_STOPPED)
    ns.Fire("DF_SCAN")
    ns.Fire("DF_DEALS")
end

--- [재료] 중지: 재료 시세 갱신을 멈춘다(받은 시세는 그대로 쓴다). 장비 검색이 이 시세를 기다리던 중이면 그것도 멈춘다.
function GS.StopMats()
    if not ns.Prices.scanning then return end
    local waiting = GS.state == "waiting"
    if waiting then halt() end
    ns.Prices.Stop()
    ns.Print(waiting and L.GEAR_STOPPED or L.MATS_STOPPED)
    ns.Fire("DF_SCAN")
    ns.Fire("DF_DEALS")
end

--- 패널 버튼: 그 부분이 돌고 있으면 멈추고, 아니면 시작한다.
function GS.ToggleMats() if ns.Prices.scanning then GS.StopMats() else GS.ScanMats() end end
function GS.ToggleGear() if GS.Busy() then GS.StopGear() else GS.ScanGear() end end
function GS.ToggleAll() if GS.Busy() and GS.mode == "all" then GS.Stop() else GS.ScanAll() end end

--- 경매장을 열 때 매물을 자동으로 찾아야 하는가: 자동 스캔이 켜져 있고 패널을 쓰며, 마지막으로 끝까지 읽은 매물 스캔이
--- 자동 갱신 간격(autoScanMinutes)보다 오래됐거나, 다른 경매장의 것이거나, 지금 고른 등급·종류를 다 읽지 않았다.
function GS.NeedsAutoScan()
    if not ns.db.autoScan or not (ns.db.panel and ns.db.panel.shown) then return false end
    if not next(QUALITY_FILTER) or #qualities() == 0 or #classes() == 0 then return false end
    local done = GS.done
    if not done or done.house ~= ns.House.Key() then return true end
    if (time() - done.at) >= (ns.db.autoScanMinutes or 10) * 60 then return true end
    for _, q in ipairs(qualities()) do
        if not done.qualities[q] then return true end
    end
    for _, c in ipairs(classes()) do
        if not (done.classes and done.classes[c]) then return true end
    end
    return false
end

--- 경매장을 열 때 자동 스캔: 매물(필요하면)과 오래된 재료 시세. 재료 시세가 하나도 없으면 [전체]처럼 재료부터.
--- 경매장 창이 아직 안 떴으면 조금 뒤 다시 본다.
local autoTries = 0
function GS.AutoScan()
    if not ns.ahOpen or not ns.db.autoScan then return end
    if not ns.AuctionHouseOpen() then
        autoTries = autoTries + 1
        if autoTries < 10 then C_Timer.After(0.5, GS.AutoScan) end
        return
    end
    local P = ns.Prices
    if GS.state == "idle" and GS.NeedsAutoScan() then
        if not P.HasPrices() then
            GS.ScanAll(true)
        else
            GS.ScanGear(true)
        end
    end
    if not P.scanning and P.NeedsAutoScan() then P.Scan(true) end
end

ns.On("AUCTION_HOUSE_SHOW", function()
    autoTries = 0
    C_Timer.After(GS.AUTO_DELAY, GS.AutoScan)
end)

--- 패널용 진행 글(장비 검색 중, 매물 확인 중일 때만). 재료 스캔 중이면 nil(재료 진행 글을 쓴다).
function GS.StatusText()
    if GS.state == "waiting" then
        if ns.Prices.scanning then return nil end
        return L.GEAR_WAIT
    end
    if GS.state == "browsing" then
        local p = GS.pass
        if not p then return L.GEAR_WAIT end
        return string.format(L.GEAR_SCANNING_FMT, ns.QualityName(p.quality), GS.ClassName(p.classID),
            p.pages + 1, GS.index, #GS.passes)
    end
    if (GS.vtask or GS.verifying) and not ns.Prices.scanning then
        local done, total = GS.VerifyProgress()
        local text = string.format(L.VERIFY_FMT, done, total)
        local n = GS.Deals().bidOnly or 0
        if n > 0 then text = text .. " · " .. string.format(L.DEALS_BID_ONLY_FMT, n) end
        return text
    end
    return nil
end

------------------------------------------------------------------ 매물
-- 매물 목록은 바뀔 때만 다시 만든다(GS.Dirty): 줄이 늘거나 바뀜, 시세·설정·등급 칸이 바뀜, 다른 창의 찾아보기 결과.
-- 패널은 버튼 줄을 경매 검색 결과·골드가 바뀔 때마다 다시 그리는데, 그때마다 스캔한 줄 수천 개를 다시 평가하면
-- 경매장 창이 끊겼다(v0.6.1). 돌려준 목록은 여러 곳이 함께 쓰므로 고치면 안 된다.
-- 매물의 값은 두 가지에서 온다(v0.6.9).
--   요약 줄: 찾아보기 결과 한 줄(아이템 키, 최저가 minPrice, 개수). [매물] 스캔의 줄(GS.rows)과 다른 창의 찾아보기
--     줄(GS.extra) 중 나중에 받은 것(stamp). 경매장의 요약 값에는 내 경매나 입찰만 되는 경매, 방금 팔린 경매가 들어
--     있을 수 있다.
--   확인한 값(GS.checked): 그 아이템의 경매 목록(아이템 검색)에서 살 수 있는 경매의 최저가·개수, 없으면 없음.
--     확인할 때의 요약 최저가(m)·개수(n)를 함께 적어 두고, 요약 줄의 최저가·개수가 그대로면 확인한 값을 쓴다. 요약
--     값이 바뀌면 경매장이 바뀐 것이라 요약 줄을 쓴다(열거나 매물 확인이 다시 확인한다). v0.6.11 부터 개수도 본다:
--     입찰만 되는 경매 곁에 즉시 구입가가 있는 경매가 새로 올라오면 최저가(입찰가)는 그대로라도 개수가 바뀐다.
--     입찰만 되는 경매만 있으면(bid) 목록에서 빠지고, 목록 제목에 그렇게 뺀 매물 수가 나온다.
-- v0.6.8 까지는 다른 창의 찾아보기 결과를 그때그때 읽어서 그 목록이 다른 검색으로 바뀌면 매물이 빠졌고, 그 줄이 확인한
-- 값을 덮어쓰고 다 팔린 매물도 되살렸다. 그래서 사다 보면 매물이 사라졌다가 기본 창에서 무기·방어구를 검색하면 다시
-- 나타나고, 열면 다시 사라지기를 되풀이했다.

--- 매물 목록을 다음에 다시 만든다.
function GS.Dirty() GS.cache = nil end

--- 확인한 값(또는 확인 실패 기록) c 가 요약 줄 r 과 같은 경매장 상태의 것인가: 확인할 때의 요약 최저가·개수가 지금과
--- 같다.
local function sameSummary(c, r)
    return c ~= nil and r ~= nil and c.m == r.minPrice and c.n == r.totalQuantity
end

--- 이 아이템(키 문자열)의 요약 줄: 스캔한 줄과 다른 창의 찾아보기 줄 중 나중에 받은 것. 없으면 nil.
function GS.Summary(ks)
    local a, b = GS.rows[ks], GS.extra[ks]
    if a and b then
        if (b.stamp or 0) >= (a.stamp or 0) then return b end
        return a
    end
    return a or b
end

--- 다른 창의 찾아보기 줄(등급을 모름)이 값 price 에 이득일 수 있는가: 고른 등급 중 그 분류·템렙의 분해 기대값이
--- 가장 큰 것이 값보다 크다. 아니면 등급을 알아보지 않는다(v0.6.13). 등급은 아이템 정보를 받아야 아는데, Auctionator
--- 의 [전체 검색]은 경매장의 모든 무기·방어구(수천 개)를 찾아보기 목록에 올려서, 그 줄마다 등급을 읽으면 클라이언트가
--- 아이템 정보를 수천 개 받아야 하고 먼저 받은 정보가 빠진다(Core/Util.lua "한 번 읽은 등급"). 대부분은 비싸서 이득일
--- 수 없는 줄이라 묻지 않는다. 분류(클라이언트 자료)나 템렙을 모르는 줄은 알아본다.
--- 기대값은 매물 평가(Valuation.Evaluate)와 같은 계산이라 이것으로 빠지는 줄은 등급을 알아도 이득이 아니다.
local function couldPay(key, price)
    local V = ns.Valuation
    local c, ilvl = classOf(key.itemID), tonumber(key.itemLevel) or 0
    -- 찾지 않는 종류·템렙(구매 기준 창)이면 등급을 알아볼 것도 없다.
    if (c and not V.WantedClass(c)) or (ilvl >= 1 and not V.WantedLevel(ilvl)) then return false end
    if not c or ilvl < 1 then return true end
    if not (price and price > 0) then return false end
    for q = 2, 4 do
        if ns.Valuation.Wanted(q) then
            local v = bandValue(q, c, ilvl, key.itemID)
            if v and v > price then return true end
        end
    end
    return false
end

--- 이득 매물: 요약 줄(스캔한 줄 + 다른 창의 찾아보기 줄)에 확인한 값을 얹은 것. 시세가 빠진 아이템과 고르지 않은
--- 등급은 뺀다. 확인해 보니 살 수 있는 경매가 없는 매물(다 팔림, 내 경매뿐)도 뺀다.
--- profit 은 설정(비전 수거기 보너스 포함)을 따른 지금 이익으로, 이것으로 거른다(0 이하면 뺌).
--- 줄 순서(v0.6.10): rank(기준 열의 지금 이익 = 기대값 - 값) 큰 순, 같으면 키 순. 기준 열은 설정(비전 수거기 보너스
--- 포함)을 따른다: 켜면 수거기 열, 끄면 이익 열. 구매 기준에 맞는지(초록 가격)는 순서에 넣지 않는다. 버튼은 초록 매물만
--- 알아서 열고 그 사이의 흰 매물은 건너뛰며, 몇 개를 건너뛰는지 알린다(AH/Buy.lua B.Next 의 skipped).
--- (v0.6.10 처음에는 초록 매물을 위로 모았는데, 기준 열로 더 이익인 매물이 아래에 있어 헷갈려서 뺐다.)
--- 버튼이 지금 살피는 매물(AH/Buy.lua 의 자리 B.cursor)만은 연 때의 값으로 줄 선다: 사는 동안 값이 올라도 자리를
--- 지키다가, 다른 매물로 옮기면 지금 값으로 다시 줄 선다. 그래서 사서 이익이 줄어든 매물은 그때 제자리(아래)로
--- 내려간다. v0.6.6~0.6.9 는 처음 본 값으로 줄 세워서 산 매물이 맨 위에 남았고, v0.6.5 까지는 지금 값으로만 줄 세워서
--- 사는 도중에 매물이 아래로 내려가 금색 테두리가 위아래로 오갔다.
--- plainProfit 은 수거기 없이, salvProfit 은 수거기 버프가 있을 때의 이익(고급만 다르다). checked 는 값이 그 아이템의
--- 경매 목록으로 확인한 값인가(아니면 찾아보기의 요약 값: 입찰만 되는 경매일 수 있다. 매물 확인이 위에서부터 본다).
--- 목록의 bidOnly 는 입찰만 되는 경매만 있어 뺀 매물 수(요약 값으로는 이득이었던 것)다.
--- 찾을 장비(구매 기준 창 맨 위의 종류·템렙 범위, v0.6.25)가 아닌 매물도 뺀다. 기준 밖 매물 숨기기를 켜면 기준 이하
--- 매물만 돌려주고, 숨긴 매물까지 든 목록은 all 에 둔다(숨기지 않으면 all 은 목록 자신).
--- @return table { { r, key, ks, ev, price, profit, rank, plainProfit, salvProfit, qty, checked }, ..., bidOnly = n,
---   all = 숨긴 매물까지 든 목록 }
------------------------------------------------------------------ 매물 순서(v0.6.13, 열 제목 클릭)
-- 2026-12-13 "상단에 다 화살표 넣고 내림차순인지 오름차순인지… 가끔은 템렙으로도 보고싶거든": 열 제목을 누르면 그 열
-- 순서로, 다시 누르면 반대로. 기본은 기준 이익(rank) 큰 순이다. 같으면 이익 큰 순, 그다음 키 순.
-- [다음 매물 구매]·[넘기기]도 보이는 순서를 따른다(Buy 의 자리 비교가 GS.Before 를 쓴다).
GS.SORTS = { profit = true, ilvl = true, price = true, name = true }
GS.SORT_FIRST_DESC = { profit = true, ilvl = true, price = false, name = false }   -- 처음 누를 때: 큰 이익·높은 템렙, 싼 값·가나다

--- 지금 순서: 열("profit"|"ilvl"|"price"|"name"), 큰 것부터인가.
function GS.SortBy()
    local by = ns.db.dealSortBy
    if not GS.SORTS[by] then by = "profit" end
    return by, ns.db.dealSortDesc ~= false
end

--- 이름 순서에 쓰는 이름(색 코드 뺌). 이름 순서일 때만 묻는다(모르는 아이템이면 서버에 물으므로).
function GS.SortName(key)
    local n = ns.ItemKeyName(key) or ""
    return (n:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))
end

local function sortValue(d, by)
    if by == "ilvl" then return d.ilvl or 0 end
    if by == "price" then return d.at or d.price or 0 end   -- 지금 살피는 매물은 연 때의 값(rank 와 같다)
    if by == "name" then return d.name or "" end
    return d.rank or 0
end

--- a 가 b 보다 목록 위인가.
function GS.Before(a, b)
    local by, desc = GS.SortBy()
    local va, vb = sortValue(a, by), sortValue(b, by)
    if va ~= vb then
        if desc then return va > vb end
        return va < vb
    end
    local ra, rb = a.rank or 0, b.rank or 0
    if by ~= "profit" and ra ~= rb then return ra > rb end
    return a.ks < b.ks
end

--- 목록 안의 자리(Buy 의 cursor): 순서를 정하는 값과 연 때의 값(price).
function GS.Place(d)
    return { ks = d.ks, rank = d.rank, price = d.price, at = d.at, ilvl = d.ilvl, name = d.name }
end

--- 순서를 바꾼다(열 제목 클릭): 다시 줄 세우고 패널을 다시 그린다.
function GS.SetSort(by, desc)
    if not GS.SORTS[by] then return end
    ns.db.dealSortBy, ns.db.dealSortDesc = by, desc and true or false
    GS.Dirty()
    ns.Fire("DF_DEALS")
end

function GS.Deals()
    if GS.cache then return GS.cache end
    local V = ns.Valuation
    local cur = ns.Buy and ns.Buy.cursor
    local keys = {}
    for ks in pairs(GS.rows) do keys[ks] = true end
    for ks in pairs(GS.extra) do keys[ks] = true end
    local deals, bidOnly = {}, 0
    for ks in pairs(keys) do
        -- 등급·종류는 스캔한 줄(known)의 것: 아이템 정보 없이 평가한다.
        local s, known = GS.Summary(ks), GS.rows[ks]
        local r = s.r
        local key = r.itemKey
        local price, qty = r.minPrice, r.totalQuantity or 0
        local c = GS.checked[ks]
        local checked = sameSummary(c, r)
        if checked then price, qty = c.lo, c.qty end                 -- 요약 값이 그대로면 확인한 값
        local live = price and price > 0
        if live or (checked and c.bid) then
            local ev
            if known then
                ev = V.EvaluateKnown(key.itemID, known.quality, known.classID, key.itemLevel)
            elseif couldPay(key, live and price or r.minPrice) then
                ev = V.Evaluate(key.itemID, key.itemLevel)
            end
            if ev and ev.value and not ev.noDE and not ev.missing and V.WantedGear(ev) then
                if not live then
                    -- 입찰만 되는 경매만 있다: 요약 값(입찰가)으로는 이득이었으면 뺀 매물로 센다.
                    if (r.minPrice or 0) > 0 and ev.value > r.minPrice then bidOnly = bidOnly + 1 end
                else
                    local profit = ev.value - price
                    if profit > 0 then
                        local at = (cur and cur.ks == ks and cur.price) or price   -- 지금 살피는 매물은 연 때의 값
                        deals[#deals + 1] = { r = r, key = key, ks = ks, ev = ev, price = price, profit = profit,
                            rank = ev.value - at, at = at, ilvl = tonumber(key.itemLevel or ev.ilvl) or 0,
                            plainProfit = (ev.plain or ev.value) - price, salvProfit = (ev.salv or ev.value) - price,
                            qty = qty, checked = checked or nil }
                    end
                end
            end
        end
    end
    if GS.SortBy() == "name" then
        for _, d in ipairs(deals) do d.name = GS.SortName(d.key) end
    end
    table.sort(deals, GS.Before)
    deals.bidOnly = bidOnly
    deals.all = deals
    if ns.db.hideOverCap then
        -- 기준 밖 매물 숨기기(v0.6.25): 구매 기준 이하(초록 가격)만 둔다. 지금 살피는 매물은 기준 밖이 되어도 둔다(사다가
        -- 값이 올라도 자리가 보이게). 숨긴 매물까지 든 목록은 .all(제목·구매 기준 창의 개수).
        local shown = { bidOnly = bidOnly, all = deals }
        for _, d in ipairs(deals) do
            -- 기준 이하 = AH/Buy.lua B.Buyable(목록의 초록 가격, 버튼이 여는 매물)
            if d.price <= d.ev.cap or (cur and cur.ks == d.ks) then shown[#shown + 1] = d end
        end
        deals = shown
    end
    GS.cache = deals
    return deals
end

--- 숨긴 매물(기준 밖 매물 숨기기)까지 모두 든 이득 매물 목록. 숨기지 않으면 GS.Deals() 와 같다.
function GS.AllDeals() return GS.Deals().all end

--- 기본 경매장 창의 레벨 필터가 켜져 있는가. 블리자드 창은 아이템 검색에도 이 필터를 걸어서,
--- 그때는 검색 결과가 비어도 다 팔렸다고 볼 수 없다.
function GS.LevelFiltered()
    local bar = AuctionHouseFrame and AuctionHouseFrame.SearchBar
    if not (bar and bar.GetLevelFilterRange) then return false end
    local ok, lo, hi = pcall(bar.GetLevelFilterRange, bar)
    if not ok then return false end
    return (tonumber(lo) or 0) > 0 or (tonumber(hi) or 0) > 0
end

--- 아이템의 경매 검색 결과로 그 매물을 확인한다(GS.checked): 살 수 있는 경매의 최저가·개수. 내 경매, 입찰만 되는
--- 경매(즉시 구입가 없음), 구매 응답을 기다리거나 이미 산 경매(AH/Buy.lua B.Tried)는 뺀다. 살 수 있는 경매가 없으면
--- 목록에서 빠진다(기본 창의 레벨 필터가 켜져 있으면 그 필터 때문에 비었을 수 있어 그대로 둔다). 다시 검색해서 경매가
--- 보이면 다시 나타난다(산 직후 결과가 잠깐 비어 보여도 잃지 않게). 스캔하지 않은 아이템도 적는다(다른 창의 찾아보기 줄).
--- 확인할 때의 요약 최저가(m)·개수(n)를 함께 적는다(GS.Deals 는 요약 값이 그대로일 때만 확인한 값을 쓴다). 살 경매가
--- 없는데 입찰만 되는 경매가 있었으면 bid 로 적는다(목록 제목의 "입찰만 n개 뺌").
function GS.FromSearch(itemKey)
    if type(itemKey) ~= "table" or not itemKey.itemID then return end
    -- 결과가 있거나, 답은 왔는데 경매가 하나도 없을 때(다 팔림: AH/Buy.lua B.Answered)만 본다.
    local has = AH.HasSearchResults and AH.HasSearchResults(itemKey)
    if not has and not (ns.Buy and ns.Buy.Answered(itemKey)) then return end
    local tried = ns.Buy and ns.Buy.Tried
    local lo, qty, bid = nil, 0, false
    for i = 1, (AH.GetNumItemSearchResults(itemKey) or 0) do
        local r = AH.GetItemSearchResultInfo(itemKey, i)
        if r then
            if not (r.buyoutAmount and r.buyoutAmount > 0) then
                bid = true                                   -- 입찰만 되는 경매
            elseif not r.containsOwnerItem and not (r.auctionID and tried and tried(r.auctionID)) then
                local n = r.quantity or 1
                local each = math.floor(r.buyoutAmount / n)
                if not lo or each < lo then lo = each end
                qty = qty + n
            end
        end
    end
    -- 결과가 비었으면 레벨 필터 때문일 수 있다. 입찰만 되는 경매라도 보였으면 필터에 걸린 것이 아니다(같은 아이템의
    -- 경매는 레벨이 같다).
    if not lo and not bid and GS.LevelFiltered() then return end
    local ks = GS.KeyString(itemKey)
    local s = GS.Summary(ks)
    local c = { lo = lo, qty = qty, m = s and s.r.minPrice, n = s and s.r.totalQuantity, bid = (not lo and bid) or nil }
    local old = GS.checked[ks]
    if old and old.lo == c.lo and old.qty == c.qty and old.m == c.m and old.n == c.n and old.bid == c.bid then return end
    GS.checked[ks] = c
    GS.Dirty()
    ns.Fire("DF_DEALS")
end

------------------------------------------------------------------ 매물 확인(v0.6.11)
-- 찾아보기의 요약 최저가(minPrice)에는 입찰만 되는 경매(즉시 구입가 없음)의 입찰가도 들어가고, 그것인지 알려 주지
-- 않는다. 그런 경매는 시작 입찰가가 낮아 이익이 커 보여 목록 맨 위에 섰다가, 누르면(경매 목록을 받으면) 빠졌다.
-- 그 아이템의 경매 목록(아이템 검색)을 받아야 알 수 있어서, 목록 맨 위 GS.VERIFY_TOP 개 중 확인하지 않은 매물의 경매
-- 목록을 위에서부터 하나씩 알아서 받는다. 답은 GS.FromSearch 가 적는다: 즉시 구입할 경매가 없으면 빠지고, 입찰가가
-- 섞여 싸 보이던 매물은 즉시 구입 최저가로 고쳐진다. 그 아래 매물이 올라오면 그것도 본다.
-- 플레이어를 막지 않게 한다. 경매장은 요청을 한 번에 하나만 받고, 답한 뒤 0.5초쯤은 구매를 버릴 수 있어서 DustFlip
-- 구매 버튼은 그때 구매를 보내지 않는다(AH/Buy.lua "경매장이 바쁠 때"). 그래서 확인 검색은 이럴 때만 보낸다.
--   - 다음 누름이 구매(B.Next 가 buy)가 아니다. 구매여도 버튼을 GS.VERIFY_BUY_IDLE 초 넘게 누르지 않았으면 본다.
--     경매 목록을 받는 중(load)이면 보내지 않는다. 열기·보기는 요청 줄에서 잠깐 기다리면 된다.
--   - 기본 창이 찾아보기 목록을 보이는 중이다(아이템 구매·판매·내 경매 화면, Auctionator 탭이면 보내지 않는다).
--   - 구매 응답을 기다리지 않고, 장비 스캔 중이 아니며, 요청 줄에 재료 검색 말고는 없다(확인 검색은 하나씩).
--   - 경매장 패널을 쓴다(꺼 두었으면 매물 목록을 안 쓰니 확인하지 않는다: 자동 스캔과 같다).
--   - 버튼을 누르거나 매물을 열거나, 기본 창·다른 애드온이 경매장에 요청을 보낸 뒤 GS.VERIFY_QUIET 초가 지났다.
--   - 플레이어가 기본 창을 보고 있지 않다(GS.Watching: 마우스가 기본 창 위에 있지 않고, 찾아보기 목록을 내려 두지
--     않았다). 기본 창에서 마우스를 뗀 뒤에도 GS.VERIFY_QUIET 초를 더 쉰다. 아직 보내지 않은 확인 검색은 뺀다.
--     왜(v0.6.13): 아이템 검색의 답이 오면 게임은 찾아보기 결과에서 그 아이템의 최저가·개수를 고치고
--     AUCTION_HOUSE_BROWSE_RESULTS_UPDATED 를 다시 보낸다(목록 크기와 상관없이).
--     기본 창은 그때마다 목록 줄을 모두 다시 만들고 맨 위로 올린다(BrowseResultsFrame:UpdateBrowseResults →
--     ItemList:Reset). 가리킨 줄은 마우스가 나갔다 들어온 것이 되어 툴팁과 강조가 꺼졌다 켜진다. 그래서 패널을 켜 두면
--     기본 창에서 주문식 같은 아이템을 가리키고 있는 동안 툴팁이 1초쯤마다 깜빡였고, 내려 둔 목록은 맨 위로 돌아갔다.
-- 확인 검색 때문에 지금 아이템의 경매 목록이 사라지면(아이템 검색 결과를 하나만 드는 클라이언트) 그 목록을 다시
-- 받고, 그 뒤로는 지금 아이템이 있는 동안 확인하지 않는다(GS.oneSlot). 답이 없던 매물은 같은 요약 값으로
-- GS.VERIFY_TRIES 번이면 건너뛴다(GS.vfail). 경매장이 열린 동안 1초마다, 그리고 확인 하나가 끝나면 GS.VerifyStep 이
-- 본다. /df verify off 로 끈다(이미 확인한 값은 그대로 쓴다).
GS.VERIFY_TOP = 20          -- 목록 맨 위 이만큼의 매물을 확인한다(패널 한 화면 12줄 + 아래 몇 줄)
GS.VERIFY_QUIET = 2         -- 플레이어·다른 애드온이 경매장에서 무언가 한 뒤 이만큼(초) 조용해야 확인 검색을 보낸다
GS.VERIFY_BUY_IDLE = 15     -- 다음 누름이 구매일 때는 버튼을 이만큼(초) 누르지 않았을 때만 확인한다
GS.VERIFY_PRIO = 0.5        -- 요청 줄 우선순위: 재료 검색(0)보다 먼저, 장비 쪽(1)·고른 아이템 검색(2)보다 나중
GS.VERIFY_WAITS = { 1.5, 3 } -- 확인 검색의 답을 기다리는 시간(초). 둘 다 답이 없으면 그 매물은 실패로 센다
GS.VERIFY_TRIES = 2         -- 같은 요약 값으로 답이 없던 횟수가 이만큼이면 그 매물은 다시 확인하지 않는다
GS.VERIFY_GAP = 0.3         -- 확인 하나가 끝난 뒤 다음 확인을 보기까지(초)

--- 경매장에서 무언가 했다(DustFlip 버튼·매물 열기, 기본 창·다른 애드온의 경매장 요청): 매물 확인을 잠깐 쉰다.
--- DustFlip 요청 줄이 보낸 요청(재료·장비 검색, 매물 확인)은 세지 않는다(Queue.sending).
function GS.Touch()
    if ns.Queue and ns.Queue.sending then return end
    GS.userAt = GetTime()
end

-- 기본 창에서 사거나 팔거나 내 경매를 보는 화면(찾아보기 목록 창이 없는 클라이언트에서 본다).
local BUSY_FRAMES = { "ItemBuyFrame", "CommoditiesBuyFrame", "ItemSellFrame", "CommoditiesSellFrame", "AuctionsFrame" }

local function shown(parent, name)
    local fr = rawget(parent, name)
    if type(fr) ~= "table" or type(fr.IsShown) ~= "function" then return nil end
    return fr:IsShown() and true or false
end

--- 기본 경매장 창이 찾아보기 목록을 보이는 중인가(아이템 구매·판매·내 경매 화면이나 다른 애드온의 탭이 아님).
--- 창의 값은 읽기만 한다(rawget, IsShown).
local function browsing()
    local ahf = AuctionHouseFrame
    if type(ahf) ~= "table" then return false end
    local list = shown(ahf, "BrowseResultsFrame")
    if list ~= nil then return list end
    for _, name in ipairs(BUSY_FRAMES) do
        if shown(ahf, name) then return false end
    end
    return true
end

--- 플레이어가 기본 경매장 창을 보고 있는가: 마우스가 기본 창 위에 있거나, 찾아보기 목록을 내려 두었다(위 머리말의
--- "왜(v0.6.13)"). 창의 값은 읽기만 한다(rawget, IsMouseOver, 스크롤 위치). 넘길 만큼 길지 않은 목록은 내린 것으로
--- 보지 않는다.
function GS.Watching()
    local ahf = AuctionHouseFrame
    if type(ahf) ~= "table" then return false end
    if type(ahf.IsMouseOver) == "function" then
        local ok, over = pcall(ahf.IsMouseOver, ahf)
        if ok and over and not ns.Secret(over) then return true end
    end
    local brf = rawget(ahf, "BrowseResultsFrame")
    local list = type(brf) == "table" and rawget(brf, "ItemList") or nil
    local box = type(list) == "table" and rawget(list, "ScrollBox") or nil
    if type(box) ~= "table" or type(box.GetScrollPercentage) ~= "function" then return false end
    if type(box.HasScrollableExtent) == "function" then
        local ok, can = pcall(box.HasScrollableExtent, box)
        if ok and not can then return false end
    end
    local ok, pct = pcall(box.GetScrollPercentage, box)
    return ok and type(pct) == "number" and not ns.Secret(pct) and pct > 0.001
end

--- 요청 줄에 재료 검색 말고는 없는가(확인 검색은 한 번에 하나, 다른 요청이 없을 때만 넣는다).
local function queueFree()
    local Q = ns.Queue
    if Q.hold then return false end
    if Q.busy and Q.busy.kind ~= "commodity" then return false end
    for _, t in ipairs(Q.list) do
        if t.kind ~= "commodity" then return false end
    end
    return true
end

--- 요청 t 가 아직 요청 줄에 있는가(보냈거나 기다림).
local function inQueue(t)
    local Q = ns.Queue
    if Q.busy == t then return true end
    for _, x in ipairs(Q.list) do
        if x == t then return true end
    end
    return false
end

--- 확인할 매물: 목록 맨 위 GS.VERIFY_TOP 개 중 확인하지 않은 첫 매물(위에서부터). 지금 아이템(그 경매 목록은 구매
--- 쪽이 받는다)과, 같은 요약 값으로 답이 GS.VERIFY_TRIES 번 없던 매물은 건너뛴다. 없으면 nil.
function GS.VerifyTarget()
    local deals = GS.Deals()
    local key = ns.Buy.CurrentKey()
    local cur = key and GS.KeyString(key)
    for i = 1, math.min(#deals, GS.VERIFY_TOP) do
        local d = deals[i]
        if not d.checked and d.ks ~= cur then
            local f = GS.vfail[d.ks]
            if not (sameSummary(f, d.r) and f.count >= GS.VERIFY_TRIES) then return d end
        end
    end
    return nil
end

--- 목록 맨 위 GS.VERIFY_TOP 개 중 확인한 매물 수와 그 개수(패널 진행 글).
--- @return number done, number total
function GS.VerifyProgress()
    local deals = GS.Deals()
    local total, done = math.min(#deals, GS.VERIFY_TOP), 0
    for i = 1, total do
        if deals[i].checked then done = done + 1 end
    end
    return done, total
end

--- 지금 확인 검색을 보내도 되는가(위 머리말). 다음 누름(B.Next)은 확인할 매물이 있을 때만 본다(GS.VerifyStep).
local function canVerify()
    if not ns.db.verifyDeals or GS.vtask or GS.state ~= "idle" or not ns.AuctionHouseOpen() then return false end
    if not (ns.db.panel and ns.db.panel.shown) then return false end   -- 매물 목록을 안 쓴다(자동 스캔과 같다)
    if next(ns.session.pending) ~= nil then return false end
    if GS.userAt and GetTime() - GS.userAt < GS.VERIFY_QUIET then return false end
    if GS.lookAt and GetTime() - GS.lookAt < GS.VERIFY_QUIET then return false end   -- 기본 창을 보는 중·막 뗌
    if not browsing() or not queueFree() then return false end
    if GS.oneSlot and ns.Buy.CurrentKey() then return false end
    return true
end

--- 매물 하나의 경매 목록을 요청 줄로 받는다(확인 검색). 답이 오면 GS.FromSearch 가 확인한 값을 적고(입찰만 되는
--- 경매만 있으면 목록에서 빠짐) 곧 다음 매물을 본다. 답이 없으면 그 요약 값으로 실패를 센다.
function GS.Verify(d)
    local B = ns.Buy
    local key, ks, r = d.key, d.ks, d.r
    local cur = B.CurrentKey()
    local had = cur ~= nil and AH.HasSearchResults ~= nil and AH.HasSearchResults(cur) and true or false
    local t = { kind = "item", itemID = key.itemID, itemKey = key, prio = GS.VERIFY_PRIO, waits = GS.VERIFY_WAITS,
        verify = true }
    t.send = function()
        B.MarkAsked(key)                     -- 경매가 하나도 없어도 답으로 알아보게(B.Answered)
        AH.SendSearchQuery(key, ns.Queue.SORTS, true)
    end
    t.check = function() return AH.HasSearchResults and AH.HasSearchResults(key) end
    local function after(ok)
        if GS.vtask == t then GS.vtask = nil end
        -- 결과 이벤트를 다른 곳(답 기록: AH/Buy.lua, 확인한 값: GS.FromSearch)이 다 받은 다음에 본다.
        C_Timer.After(0, function()
            if ok then
                GS.FromSearch(key)       -- 결과 이벤트 없이 끝났을 때(결과는 받아 둠)도 적는다
                if had and not (AH.HasSearchResults and AH.HasSearchResults(cur)) then
                    -- 확인 검색 때문에 지금 아이템의 경매 목록이 사라졌다: 지금 아이템이 있는 동안은 쉬고, 목록을
                    -- 다시 받는다(그 사이 다른 매물로 옮겼으면 그 매물의 검색이 가고 있으니 그대로 둔다).
                    GS.oneSlot = true
                    local now = B.CurrentKey()
                    if now and GS.KeyString(now) == GS.KeyString(cur) then B.Search(cur) end
                end
            else
                local f = GS.vfail[ks]
                if not sameSummary(f, r) then
                    f = { m = r.minPrice, n = r.totalQuantity, count = 0 }
                    GS.vfail[ks] = f
                end
                f.count = f.count + 1
            end
            ns.Fire("DF_DEALS")
            C_Timer.After(GS.VERIFY_GAP, GS.VerifyStep)
        end)
    end
    t.onDone = function() after(true) end
    t.onFail = function() after(false) end
    GS.vtask, GS.verifying = t, true
    ns.Queue.Add(t)
    ns.Fire("DF_DEALS")                      -- 패널 진행 글
end

--- 확인할 매물이 있고 지금 보내도 되면 확인 검색을 넣는다. 경매장이 열린 동안 1초마다, 확인 하나가 끝난 뒤 불린다.
--- 확인을 이어 가는 동안(GS.verifying)은 확인 사이의 짧은 틈에도 패널에 진행 글이 남고, 더 보낼 것이 없거나 쉬게 되면
--- 지운다.
--- @return boolean 확인 검색을 넣었는가
function GS.VerifyStep()
    local t = GS.vtask
    if t and not inQueue(t) then GS.vtask = nil end   -- 요청 줄에서 빠졌다(고른 매물 검색이 앞의 것을 지움, 새 스캔 등)
    if GS.Watching() then
        -- 기본 창을 보는 중: 쉬고, 아직 보내지 않은 확인 검색은 뺀다(이미 보낸 것의 답은 막을 수 없다).
        GS.lookAt = GetTime()
        local v, Q = GS.vtask, ns.Queue
        if v and Q.busy ~= v then
            Q.Cancel(function(x) return x == v and Q.busy ~= x end)
            GS.vtask = nil
        end
    end
    local d = canVerify() and GS.VerifyTarget() or nil
    if d then
        local kind = ns.Buy.Next().kind
        if kind == "load" or (kind == "buy" and GS.userAt and GetTime() - GS.userAt < GS.VERIFY_BUY_IDLE) then
            d = nil
        end
    end
    if d then
        GS.Verify(d)
        return true
    end
    if GS.verifying and not GS.vtask then
        GS.verifying = false
        ns.Fire("DF_DEALS")
    end
    return false
end

ns.On("AUCTION_HOUSE_SHOW", function()
    -- 블리자드 창이 열 때 보내는 검색과 열 때 자동 스캔(GS.AUTO_DELAY)이 먼저 가게 조금 쉬었다가 본다.
    GS.userAt = GetTime()
    if GS.vticker then GS.vticker:Cancel() end
    GS.vticker = C_Timer.NewTicker(1, function() GS.VerifyStep() end)
end)
ns.On("AUCTION_HOUSE_CLOSED", function()
    if GS.vticker then GS.vticker:Cancel() GS.vticker = nil end
    GS.vtask, GS.verifying = nil, false      -- 요청 줄도 닫으면서 비운다(AH/Queue.lua)
end)

-- 기본 창·다른 애드온이 경매장에 보내는 요청: 보내면 매물 확인을 잠깐 쉰다(GS.Touch. DustFlip 요청 줄이 보낸 것은 뺀다).
if hooksecurefunc and AH then
    for _, name in ipairs({ "SendSearchQuery", "SendSellSearchQuery", "SendBrowseQuery", "SearchForFavorites",
        "SearchForItemKeys", "RequestMoreBrowseResults", "RequestMoreItemSearchResults",
        "RequestMoreCommoditySearchResults", "QueryOwnedAuctions", "QueryBids", "PlaceBid", "StartCommoditiesPurchase",
        "ConfirmCommoditiesPurchase", "PostItem", "PostCommodity", "CancelAuction" }) do
        if type(AH[name]) == "function" then hooksecurefunc(AH, name, function() GS.Touch() end) end
    end
end

------------------------------------------------------------------ 이벤트
ns.On("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED", function() GS.OnResults(nil) end)
ns.On("AUCTION_HOUSE_BROWSE_RESULTS_ADDED", function(added) GS.OnResults(type(added) == "table" and added or nil) end)
ns.On("AUCTION_HOUSE_BROWSE_FAILURE", function()
    local t = GS.task
    if GS.state == "browsing" and t and ns.Queue.busy == t then
        -- 경매장이 이 검색을 실패로 알렸다: 읽은 데까지만 쓰고 다음 검색으로.
        ns.Queue.Cancel(function(x) return x == t end)
        nextPass(true)
    end
end)
ns.On("DF_PRICES", function()
    GS.memo = {}
    GS.Dirty()
    if GS.state == "waiting" and not ns.Prices.scanning then
        -- 재료 시세가 다 들어왔다. 경매장을 닫아서 재료 스캔이 끊긴 것이면 장비 검색은 하지 않는다.
        -- 경매장이 재료 검색에 답하지 않아 멈춘 것(Prices.aborted)이어도 하지 않는다(장비 검색도 답이 없을 것이라).
        if ns.AuctionHouseOpen() and not ns.Prices.aborted then
            GS.Begin()
        else
            if ns.Prices.aborted then ns.Print(L.GEAR_PRICES_ABORTED) end
            halt()
            ns.Fire("DF_SCAN")
        end
    end
end)
ns.On("AUCTION_HOUSE_CLOSED", function()
    if GS.state ~= "idle" then
        halt()
        ns.Fire("DF_SCAN")
    end
end)
-- 매물 목록을 다시 만들어야 하는 것: 시세 키(경매장 종류), 등급 칸, 경매장을 열고 닫음, 다른 창의 찾아보기 결과와
-- 그 아이템 정보(스캔한 줄은 등급·종류를 알아서 아이템 정보가 필요 없다).
ns.On("DF_HOUSE", function()
    GS.memo = {}                         -- 기대값은 경매장 종류의 시세로 셌다(매물 목록의 couldPay 도 쓴다)
    GS.Dirty()
end)
ns.On("DF_DEALS", GS.Dirty)
ns.On("AUCTION_HOUSE_SHOW", GS.Dirty)
ns.On("AUCTION_HOUSE_CLOSED", GS.Dirty)

--- 다른 창·애드온의 찾아보기 결과를 기억한다(GS.extra). 그 목록은 다음 찾아보기로 바뀌는데(기본 창의 다른 검색 등),
--- 그때 그 매물이 목록에서 빠지지 않게 한다. 무기·방어구(와 클라이언트 자료에 없는 아이템)만. 새 스캔을 시작하면
--- 지운다(GS.Begin).
--- added = 다음 쪽에서 새로 온 줄(ADDED): 그 줄만 읽는다. 없으면(UPDATED: 새 검색의 첫 쪽, 아이템 검색으로 고친 값)
--- 목록 전체를 읽는다. Auctionator 의 [전체 검색]은 경매장 전체를 쪽마다 받는데, v0.6.13 전에는 쪽이 올 때마다 그때까지
--- 받은 목록 전체(수만 줄)를 다시 읽었다.
local function foreignResults(added)
    if GS.ownBrowse then return end
    local list = type(added) == "table" and added or (AH and AH.GetBrowseResults and AH.GetBrowseResults()) or {}
    GS.stamp = GS.stamp + 1
    for _, r in ipairs(list) do
        local k = type(r) == "table" and r.itemKey
        if k and k.itemID and type(r.minPrice) == "number" and r.minPrice > 0 then
            local c = classOf(k.itemID)
            if c == nil or c == Data.CLASS_ARMOR or c == Data.CLASS_WEAPON then
                GS.extra[GS.KeyString(k)] = { r = r, stamp = GS.stamp }
            end
        end
    end
    GS.Dirty()
end
ns.On("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED", function() foreignResults(nil) end)
ns.On("AUCTION_HOUSE_BROWSE_RESULTS_ADDED", function(added) foreignResults(added) end)
-- 다른 창의 줄은 아이템 정보로 평가한다: DustFlip 이 물은 정보가 오면 다시 만든다(Core/Util.lua "아이템 정보
-- 기다리기". 예전에는 어떤 아이템 정보가 오든 다시 만들었다).
ns.On("DF_ITEM_INFO", function() if next(GS.extra) then GS.Dirty() end end)

ns.On("ITEM_SEARCH_RESULTS_UPDATED", function(itemKey) GS.FromSearch(itemKey) end)
ns.On("ITEM_SEARCH_RESULTS_ADDED", function(itemKey) GS.FromSearch(itemKey) end)
ns.On("DF_BUY", function() if ns.Buy then GS.FromSearch(ns.Buy.CurrentKey()) end end)

-- 다른 창·애드온의 찾아보기: 결과 목록이 그쪽 것으로 바뀐다. 장비 스캔 중이면 멈춘다. 재료 시세를 기다리던 장비
-- 검색도 취소한다(재료가 끝난 뒤 장비 검색이 플레이어가 직접 검색한 목록을 덮어쓰지 않게). 재료 시세 갱신은 그대로.
local function onForeignBrowse()
    if ourSend then return end
    GS.ownBrowse = false
    GS.Dirty()
    if GS.state ~= "idle" then
        halt()
        ns.Print(L.GEAR_FOREIGN)
        ns.Fire("DF_SCAN")
        ns.Fire("DF_DEALS")
    end
end
if hooksecurefunc and AH then
    for _, name in ipairs({ "SendBrowseQuery", "SearchForFavorites", "SearchForItemKeys" }) do
        if type(AH[name]) == "function" then hooksecurefunc(AH, name, onForeignBrowse) end
    end
end
