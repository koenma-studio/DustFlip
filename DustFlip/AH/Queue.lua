-- DustFlip: 경매장 요청 줄.
--
-- 포에버 경매장은 모든 애드온을 통틀어 요청을 한 번에 하나만 받는다. 여러 개를 한꺼번에 보내도
-- 나머지는 버려질 뿐(AUCTION_HOUSE_THROTTLED_MESSAGE_DROPPED) 빨라지지 않는다. 그래서 검색은 줄을 세워 하나씩 보낸다.
-- 답이 없으면 다시 보낸다(첫 시도는 자주 답이 없다: 아래 요청 기록). 기다리는 시간은 시도마다 늘린다(WAITS: 1.5·3·4.5초).
--   v0.6.2 까지는 매번 3초를 기다렸다. 저장된 재료 시세의 시각을 보면 재료 하나에 4초쯤 걸렸고(24종에 82초),
--   대부분 첫 시도에 답이 없어 3초를 다 기다린 뒤 다시 보낸 것이었다. 답은 1초 안에 오므로 첫 기다림을 줄였다.
-- 경매장이 '준비 안 됨'(IsThrottledMessageSystemReady)이면 준비 알림(AUCTION_HOUSE_THROTTLED_SYSTEM_READY)을
-- 기다린다. 알림을 놓쳐도 줄이 멈추지 않게 READY_POLL 초마다 다시 보고, READY_MAX 초가 지나면 그냥 보낸다.
-- 요청 기록(Q.stats, 저장: ns.db.reqLog 최근 LOG_MAX 개): 몇 번 보냈는지, 답까지 걸린 시간, 버려졌다는 알림 수(d),
-- 결과 이벤트 없이 기다림이 끝났을 때 결과가 이미 와 있었는지(c), 짧게 기다린 재료 첫 요청인지(p), 매물 확인
-- 검색인지(v, v0.6.11). 속도를 맞출 때 본다.
-- 구매(PlaceBid)는 클릭 안에서 바로 불러야 하므로 이 줄을 거치지 않는다. 그래서 구매 버튼은 경매장이 '준비 안 됨'이면
-- 구매를 보내지 않고 이 줄을 잠깐 쉬게 한다(Q.Hold, v0.6.9: 다음 누름의 구매가 줄의 검색과 부딪혀 버려지지 않게).
-- 우선순위(prio): 재료 검색 0 < 매물 확인 0.5 < 장비 찾아보기 쪽 1 < 플레이어가 고른 아이템 검색 2. 같은 순위끼리는
--   들어온 순서. 장비 찾아보기는 쪽을 이어서 읽어야 해서(사이에 다른 검색이 끼면 쪽이 빠질 수 있다) 재료
--   검색보다 먼저 간다. 매물 확인(v0.6.11, AH/GearScan.lua)은 목록 맨 위 매물의 경매 목록을 알아서 받는 검색이다.
-- 보내는 동안 Q.sending 이 참이다(v0.6.11): 경매장 함수를 후킹한 쪽이 DustFlip 요청 줄이 보낸 요청인지, 기본 창·다른
--   애드온이 보낸 요청인지 가린다(GearScan.Touch).
local _, ns = ...
local AH = C_AuctionHouse

local Q = { list = {}, busy = nil, stats = { sent = 0, ok = 0, fail = 0, first = 0, dropped = 0 } }
ns.Queue = Q

Q.WAITS = { 1.5, 3, 4.5 } -- 시도마다 답을 기다리는 시간(초). 다 기다려도 답이 없으면 실패. 요청마다 waits 로 바꾼다
Q.WAIT = Q.WAITS[1]       -- 블리자드 창이 보낸 검색의 답을 기다리는 시간(AH/Buy.lua)
Q.READY_POLL = 0.5        -- '준비 안 됨'일 때 다시 보는 간격(초)
Q.READY_MAX = 10          -- '준비 안 됨'이 이만큼 이어지면 그냥 보낸다(초)
Q.LOG_MAX = 100           -- 저장해 두는 요청 기록 수
Q.PRIO_USER = 2           -- 플레이어가 고른 아이템 검색

local PRICE_ORDER = (Enum and Enum.AuctionHouseSortOrder and Enum.AuctionHouseSortOrder.Price) or 0
local SORTS = { { sortOrder = PRICE_ORDER, reverseSort = false } }
Q.SORTS = SORTS

local function ready()
    return AH and AH.IsThrottledMessageSystemReady and AH.IsThrottledMessageSystemReady()
end

local send

--- 요청 1건의 결과를 센다(Q.stats)와 저장 기록(ns.db.reqLog)에 남긴다.
local function note(t, ok)
    local s = Q.stats
    if ok then
        s.ok = s.ok + 1
        if (t.tries or 1) <= 1 then s.first = s.first + 1 end
    else
        s.fail = s.fail + 1
    end
    local db = ns.db
    if not db then return end
    local log = db.reqLog
    if type(log) ~= "table" then log = {} db.reqLog = log end
    local function r1(x) return math.floor((x or 0) * 10 + 0.5) / 10 end
    log[#log + 1] = { k = t.kind, n = t.tries or 0, s = r1(GetTime() - (t.firstAt or GetTime())),
        w = r1(t.readyWait), ok = ok and 1 or 0, at = time(), d = t.drops, c = t.byCheck and 1 or nil,
        p = t.probe and 1 or nil, v = t.verify and 1 or nil }
    while #log > Q.LOG_MAX do table.remove(log, 1) end
end

local function finish(ok)
    local t = Q.busy
    Q.busy = nil
    if t then
        note(t, ok)
        if t.timer then t.timer:Cancel() end
        local cb = ok and t.onDone or t.onFail
        if cb then
            local fine, err = pcall(cb, t)
            if not fine then geterrorhandler()(err) end
        end
    end
    C_Timer.After(0.05, function() Q.Pump() end)
end

--- 이 요청이 보낼 수 있는 횟수.
local function maxTries(t) return #(t.waits or Q.WAITS) end

send = function(t)
    t.tries = (t.tries or 0) + 1
    t.firstAt = t.firstAt or GetTime()
    Q.stats.sent = Q.stats.sent + 1
    Q.sending = true
    local ok = pcall(t.send)
    Q.sending = false
    if not ok then return finish(false) end
    if t.timer then t.timer:Cancel() end
    local waits = t.waits or Q.WAITS
    t.timer = C_Timer.NewTimer(waits[math.min(t.tries, #waits)], function()
        if Q.busy ~= t then return end
        if t.check and t.check() then                              -- 결과는 이미 받아 둠
            t.byCheck = true
            return finish(true)
        end
        if t.tries < maxTries(t) then send(t) else finish(false) end
    end)
end

local polling = false
--- 잠깐 뒤 줄을 다시 본다(준비 알림을 놓쳐도 멈추지 않게).
local function pollSoon()
    if polling then return end
    polling = true
    C_Timer.After(Q.READY_POLL, function()
        polling = false
        Q.Pump()
    end)
end

function Q.Pump()
    if Q.busy or #Q.list == 0 then Q.blocked = nil return end
    if not ns.AuctionHouseOpen() then Q.list, Q.blocked = {}, nil return end
    if Q.hold then return end    -- 쉬는 중(Q.Hold 의 타이머가 끝나면 다시 부른다)
    if not ready() then
        local now = GetTime()
        Q.blocked = Q.blocked or now
        if now - Q.blocked < Q.READY_MAX then
            pollSoon()   -- AUCTION_HOUSE_THROTTLED_SYSTEM_READY 에서도 다시 부른다
            return
        end
        -- 오래 '준비 안 됨'이다(알림을 놓쳤거나, 답을 못 받은 요청이 남은 듯하다): 그냥 보낸다. 버려지면 다시 보낸다.
    end
    local t = table.remove(Q.list, 1)
    t.readyWait = Q.blocked and (GetTime() - Q.blocked) or 0
    Q.blocked = nil
    Q.busy = t
    send(t)
end

--- 줄을 seconds 초 쉰다: 이미 보낸 요청은 그대로 답을 기다리고, 다음 요청은 쉬는 동안 보내지 않는다.
--- 구매 버튼이 부른다(경매장이 앞 요청을 처리하는 중에 눌렀을 때). 다시 부르면 그때부터 다시 센다.
function Q.Hold(seconds)
    local token = {}
    Q.hold = token
    C_Timer.After(seconds, function()
        if Q.hold ~= token then return end
        Q.hold = nil
        Q.Pump()
    end)
end

--- 요청을 줄에 넣는다. 우선순위(t.prio)가 높으면 낮은 요청들 앞에 선다.
function Q.Add(t)
    local prio, at = t.prio or 0, #Q.list + 1
    for i, other in ipairs(Q.list) do
        if (other.prio or 0) < prio then at = i break end
    end
    table.insert(Q.list, at, t)
    Q.Pump()
end

--- 지금 보낸 요청이 t 이면 답을 받은 것으로 끝낸다(답을 직접 읽는 쪽에서 부른다).
function Q.Answer(t)
    if t and Q.busy == t then finish(true) end
end

--- fn(t) 가 참인 요청을 줄에서 뺀다. 이미 보낸 요청이면 그 답은 버린다(콜백을 부르지 않음).
function Q.Cancel(fn)
    local kept = {}
    for _, t in ipairs(Q.list) do
        if not fn(t) then kept[#kept + 1] = t end
    end
    Q.list = kept
    local b = Q.busy
    if b and fn(b) then
        if b.timer then b.timer:Cancel() end
        Q.busy = nil
        C_Timer.After(0.05, function() Q.Pump() end)
    end
end

function Q.Clear()
    Q.list, Q.hold = {}, nil
    if Q.busy and Q.busy.timer then Q.busy.timer:Cancel() end
    Q.busy = nil
end

function Q.Pending()
    return #Q.list + (Q.busy and 1 or 0)
end

--- 검색 결과 이벤트의 인자에서 아이템 ID(숫자 또는 아이템 키). 모르면 nil.
local function idOf(x)
    if type(x) == "number" then return x end
    if type(x) == "table" then return x.itemID end
    return nil
end

--- 검색 결과가 왔다. 지금 보낸 요청의 답이면 끝낸다. 인자가 없으면(클라이언트가 안 줌) 그 결과가 들어왔는지 본다.
local function answered(kind, arg)
    local t = Q.busy
    if not (t and t.kind == kind) then return end
    local id = idOf(arg)
    if id == t.itemID or (id == nil and t.check and t.check()) then finish(true) end
end

ns.On("COMMODITY_SEARCH_RESULTS_UPDATED", function(arg) answered("commodity", arg) end)
ns.On("COMMODITY_SEARCH_RESULTS_ADDED", function(arg) answered("commodity", arg) end)
ns.On("ITEM_SEARCH_RESULTS_UPDATED", function(arg) answered("item", arg) end)
ns.On("ITEM_SEARCH_RESULTS_ADDED", function(arg) answered("item", arg) end)
ns.On("AUCTION_HOUSE_THROTTLED_SYSTEM_READY", function() Q.Pump() end)
ns.On("AUCTION_HOUSE_THROTTLED_MESSAGE_DROPPED", function()
    -- 누구의 요청이 버려졌는지는 알 수 없다. 방금 보낸 우리 요청이면 조금 뒤 다시 보낸다.
    local t = Q.busy
    Q.stats.dropped = Q.stats.dropped + 1
    if t then t.drops = (t.drops or 0) + 1 end
    if t and (t.tries or 0) < maxTries(t) then
        C_Timer.After(0.5, function() if Q.busy == t then send(t) end end)
    end
end)
ns.On("AUCTION_HOUSE_CLOSED", function() Q.Clear() end)

--- 재료(묶음 거래 아이템) 검색. waits 를 주면 그 기다림으로(AH/Prices.lua 의 짧은 첫 요청: { 0.5 }).
function Q.SearchCommodity(itemID, onDone, onFail, waits)
    Q.Add({
        kind = "commodity", itemID = itemID, waits = waits, probe = waits ~= nil or nil,
        send = function() AH.SendSearchQuery(AH.MakeItemKey(itemID, 0, 0, 0), SORTS, true) end,
        check = function() return (AH.GetNumCommoditySearchResults(itemID) or 0) > 0 end,
        onDone = onDone, onFail = onFail,
    })
end

--- 장비(개별 경매) 검색. 플레이어가 고른 아이템이라 다른 검색보다 먼저 간다.
--- 아직 보내지 않은 이전 아이템 검색은 뺀다(매물을 여러 개 빠르게 눌러도 마지막 것만 기다린다). 매물 확인 검색
--- (AH/GearScan.lua)은 이미 보냈어도 그 답을 기다리지 않는다(v0.6.11: 답이 늦으면 고른 매물이 몇 초씩 밀리지 않게.
--- 경매장이 아직 그 검색을 처리하는 중이면 '준비 안 됨'이 풀릴 때 보낸다).
--- sendFn 을 주면 그 함수로 보낸다(기본 경매장 창의 [새로고침]과 같은 검색 등).
function Q.SearchItem(itemKey, onDone, onFail, sendFn)
    Q.Cancel(function(t) return t.kind == "item" and (t ~= Q.busy or t.verify == true) end)
    Q.Add({
        kind = "item", itemID = itemKey.itemID, itemKey = itemKey, prio = Q.PRIO_USER,
        send = sendFn or function() AH.SendSearchQuery(itemKey, SORTS, true) end,
        check = function() return AH.HasSearchResults and AH.HasSearchResults(itemKey) end,
        onDone = onDone, onFail = onFail,
    })
end
