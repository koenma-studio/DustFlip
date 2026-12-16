-- DustFlip: 분해 기록. 분해할 때마다 무엇을 분해해서 무엇이 나왔는지, 그 순간의 결과 골드와 구매가를 남긴다.
-- 캐릭터마다 저장하고(DustFlipCharDB.log, 오래된 것부터 시간 순) 최근 5000개까지 둔다.
-- 세션 기록(GPH)과 가방 패널의 '분해 완료'는 이 기록 중 지금 세션의 것을 센다. 그래서 기록을 지우면 세션 숫자도
-- 같이 줄어든다. 날짜별로 보고 지우는 창은 UI/LogFrame.lua.
--   기록 하나: { t = 시각, sid = 세션 번호, id, link, guid, ilvl, expected = 기대값, cost = 구매가(경매장에서 산 것만),
--               estCost = 추정 구매가(구매 기록이 없는 거래 가능 아이템, v0.6.12: cost 가 없을 때만),
--               mats = { [재료 id] = 개수 }, value = 결과 골드(전리품을 읽은 순간의 시세, 수수료 뺀 값),
--               missing = 그때 시세가 없던 재료가 있었음,
--               px = { [재료 id] = { min, p10, p20 } } 그 순간의 시세(가격 기준마다), ex = { min, p10, p20 } 기대값 }
-- 결과 골드와 기대값은 지금 가격 기준의 값을 쓴다(v0.6.7: px·ex). 가격 기준을 바꾸면 지난 분해도 그 기준으로 다시
-- 세고, 시세가 나중에 바뀌어도 그대로다. v0.6.6 까지의 기록(px 가 없음)은 그때 기준으로 센 값(value·expected)을 쓴다.
-- 이익은 구매가가 있는 기록만 센다. 직접 얻은 아이템은 구매가를 몰라서, 결과 골드를 모두 이익으로 치면 순이익이
-- 부풀려진다(v0.6.1까지). 그런 기록은 결과 골드(얼마가 나왔는지)만 보여 주고 이익에서는 뺀다.
-- 추정 구매가(v0.6.12): 구매 기록 없이 분해한 거래 가능 아이템은 분해할 때 구매가를 추정해(AH/Bought.lua) estCost 에
-- 적는다. 이익·순이익은 그 값으로 세고, 화면에서는 그 값과 그것이 섞인 합계 앞에 ~ 를 붙인다. 귀속된 아이템(직접 얻은
-- 것)과 0.6.11 까지의 기록은 그대로 구매가가 없다.
local _, ns = ...

local Log = {}
ns.Log = Log

Log.MAX = 5000

--- 저장된 분해 기록(오래된 것부터).
function Log.List()
    local l = rawget(ns.char, "log")
    if type(l) ~= "table" then
        l = {}
        ns.char.log = l
    end
    return l
end

--- 기록 하나를 더한다(MAX 를 넘으면 가장 오래된 것부터 지운다).
function Log.Add(rec)
    local l = Log.List()
    l[#l + 1] = rec
    while #l > Log.MAX do table.remove(l, 1) end
end

--- 재료들의 지금 시세를 가격 기준마다: { [id] = { min = 값, p10 = 값, p20 = 값 } }.
function Log.Snap(mats)
    local px = {}
    for id in pairs(mats) do
        local s = {}
        for _, m in ipairs(ns.Prices.METHODS) do s[m] = ns.Prices.Get(id, m) end
        px[id] = s
    end
    return px
end

--- 전리품을 읽었다: 재료와 그 순간의 시세(가격 기준마다), 그 순간의 결과 골드를 적는다.
function Log.SetMats(rec, mats)
    rec.mats = mats
    -- 유연한 자연의 정수가 나온 아이템은 그 정수가 함께 나오는 아이템으로 기억한다(v0.6.22, Valuation.LearnNature)
    if rec.id and mats[ns.Data.EXTRA.nature] then ns.Valuation.LearnNature(rec.id) end
    rec.px = Log.Snap(mats)
    local v, missing = ns.Stats.MatsValue(mats)
    rec.value, rec.missing = v, missing or nil
end

--- 기록의 재료 1개 값(지금 가격 기준): 분해한 순간의 시세. 그때 시세가 없던 재료는 지금 시세(그래도 없으면 nil).
function Log.MatPrice(rec, id)
    local s = type(rec.px) == "table" and rec.px[id]
    local p = type(s) == "table" and s[ns.Prices.Method()]
    if p then return p end
    return (ns.Prices.Get(id))
end

--- 결과 골드(지금 가격 기준, 판매 수수료 뺀 값). 그때 시세가 없던 재료는 지금 시세로 센다.
--- v0.6.6 까지의 기록(px 가 없음)은 그때 센 값으로 고정하고, 그때 시세가 없던 재료가 있었으면 지금 시세로 다시 센다.
--- @return number|nil value (전리품을 못 읽었으면 nil), boolean missing
function Log.Value(rec)
    if type(rec.mats) ~= "table" then return nil, false end
    if type(rec.px) == "table" then
        local keep, value, missing = 1 - ns.Valuation.Cut(), 0, false
        for id, qty in pairs(rec.mats) do
            local p = Log.MatPrice(rec, id)
            if p then value = value + qty * p * keep else missing = true end
        end
        return math.floor(value), missing
    end
    if rec.value and not rec.missing then return rec.value, false end
    local v, missing = ns.Stats.MatsValue(rec.mats)
    rec.value, rec.missing = v, missing or nil
    return v, missing
end

--- 분해할 때의 기대값(지금 가격 기준). v0.6.6 까지의 기록은 그때 기준의 값. 모르면 nil.
function Log.Expected(rec)
    local ex = type(rec.ex) == "table" and rec.ex[ns.Prices.Method()]
    return ex or rec.expected
end

--- 기록의 구매가: 실제 구매가, 없으면 추정 구매가(estCost). 둘 다 없으면 nil.
--- @return number|nil cost, boolean est(추정 구매가)
function Log.Cost(rec)
    if rec.cost then return rec.cost, false end
    if rec.estCost then return rec.estCost, true end
    return nil, false
end

--- 이익 = 결과 골드 - 구매가(없으면 추정 구매가). 둘 다 없으면(직접 얻은 아이템) nil: 이익을 셈하지 않는다.
--- 전리품을 못 읽었어도 nil.
--- @return number|nil profit, boolean missing, boolean est(추정 구매가로 셈)
function Log.Profit(rec)
    local cost, est = Log.Cost(rec)
    if not cost then return nil, false, false end
    local v, missing = Log.Value(rec)
    if not v then return nil, missing, est end
    return v - cost, missing, est
end

--- 날짜 "2026-12-09"(이 컴퓨터의 시간대).
function Log.DayKey(t) return date("%Y-%m-%d", t or 0) end

--- 빈 합계. 기록을 Log.AddTo 로 더한다.
---   { count, value = 결과 골드 전부, missing, expected = 기대값 합,
---     bought = 산 아이템 수(추정 구매가 포함), boughtValue = 그 결과 골드, cost = 그 구매가(추정 포함),
---     est = 그중 추정 구매가인 아이템 수, estCost = 그 추정 구매가 합,
---     free = 구매가가 없는 아이템 수, freeValue = 그 결과 골드,
---     profit = boughtValue - cost(산 아이템이 없으면 nil) }
function Log.NewSum()
    return { count = 0, value = 0, missing = false, expected = 0, bought = 0, boughtValue = 0, cost = 0,
        est = 0, estCost = 0, free = 0, freeValue = 0, profit = nil }
end

--- 합계에 기록 하나를 더한다.
function Log.AddTo(sum, rec)
    sum.count = sum.count + 1
    sum.expected = sum.expected + (Log.Expected(rec) or 0)
    local v, missing = Log.Value(rec)
    sum.value = sum.value + (v or 0)
    if missing then sum.missing = true end
    local cost, est = Log.Cost(rec)
    if cost then
        sum.bought = sum.bought + 1
        sum.boughtValue = sum.boughtValue + (v or 0)
        sum.cost = sum.cost + cost
        if est then
            sum.est = sum.est + 1
            sum.estCost = sum.estCost + cost
        end
        sum.profit = sum.boughtValue - sum.cost
    else
        sum.free = sum.free + 1
        sum.freeValue = sum.freeValue + (v or 0)
    end
end

--- 날짜별 묶음(최근 날짜부터)과 전체 합계.
--- 묶음: Log.NewSum 의 합계 + { day, t = 그날 마지막 기록 시각, recs = 기록(최근 것부터) }. 합계: Log.NewSum 의 합계.
function Log.Days()
    local l = Log.List()
    local days, byDay, total = {}, {}, Log.NewSum()
    for i = #l, 1, -1 do
        local rec = l[i]
        local key = Log.DayKey(rec.t)
        local d = byDay[key]
        if not d then
            d = Log.NewSum()
            d.day, d.t, d.recs = key, rec.t or 0, {}
            byDay[key] = d
            days[#days + 1] = d
        end
        d.recs[#d.recs + 1] = rec
        Log.AddTo(d, rec)
        Log.AddTo(total, rec)
    end
    table.sort(days, function(a, b) return a.day > b.day end)
    return days, total
end

-- 세션 기록과 가방 패널의 '분해 완료'도 이 기록을 센다.
local function changed() ns.Fire("DF_STATS") end

--- 기록 하나를 지운다. @return boolean
function Log.Delete(rec)
    local l = Log.List()
    for i = #l, 1, -1 do
        if l[i] == rec then
            table.remove(l, i)
            changed()
            return true
        end
    end
    return false
end

--- 그날의 기록을 모두 지운다. @return number 지운 개수
function Log.DeleteDay(day)
    local l, keep = Log.List(), {}
    for _, rec in ipairs(l) do
        if Log.DayKey(rec.t) ~= day then keep[#keep + 1] = rec end
    end
    local n = #l - #keep
    if n > 0 then
        ns.char.log = keep
        changed()
    end
    return n
end

--- 기록을 모두 지운다. @return number 지운 개수
function Log.Clear()
    local n = #Log.List()
    ns.char.log = {}
    if n > 0 then changed() end
    return n
end

------------------------------------------------------------------ 템렙별 구매(재료 고르기 추천, v0.6.13)
--- 이 캐릭터의 분해 기록 중 최근 days 일의 구매(구매가, 없으면 추정 구매가)를 템렙마다 더한다. 구매가를 모르는
--- 기록(직접 얻은 아이템)은 세지 않는다. @return table { [템렙] = 동 }, number 구매 수
function Log.SpendByLevel(days)
    local since, lv, n = time() - days * 86400, {}, 0
    for _, rec in ipairs(Log.List()) do
        local cost = Log.Cost(rec)
        if (rec.t or 0) >= since and type(rec.ilvl) == "number" and type(cost) == "number" and cost > 0 then
            lv[rec.ilvl] = (lv[rec.ilvl] or 0) + cost
            n = n + 1
        end
    end
    return lv, n
end

--- 이 캐릭터의 템렙별 구매를 계정 공통에 적는다(ns.db.deLevels[이름]). 분해는 마부 캐릭터가 하고 경매장은 부캐가 보는
--- 경우가 있어서, 부캐의 재료 고르기 창도 마부의 분해 기록을 보게 한다(AH/Prices.lua P.Recommend). 접속할 때와 나갈 때.
function Log.PublishLevels()
    local me = ns.Bought.Me()
    if not me then return end
    if type(ns.db.deLevels) ~= "table" then ns.db.deLevels = {} end
    local lv, n = Log.SpendByLevel(ns.Prices.REC_DAYS)
    ns.db.deLevels[me] = n > 0 and { at = time(), n = n, lv = lv } or nil
end

ns.On("PLAYER_LOGIN", function() Log.PublishLevels() end)

-- 저장 파일을 작게: GUID 는 분해한 아이템이 가방에서 사라질 때까지만 쓴다(한 시간 지난 기록에서 뺀다).
-- 템렙별 구매도 이때 다시 적는다(이번 접속에 분해한 것까지).
ns.On("PLAYER_LOGOUT", function()
    local old = time() - 3600
    for _, rec in ipairs(Log.List()) do
        if rec.guid and (rec.t or 0) < old then rec.guid = nil end
    end
    Log.PublishLevels()
end)
