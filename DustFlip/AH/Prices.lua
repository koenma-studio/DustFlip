-- DustFlip: 재료 시세 — 자체 스캔, 경매장을 열 때 자동 갱신.
--
-- 자체 스캔: 재료 24종(고른 재료만: 아래 "스캔할 재료")을 하나씩 검색해, 내 매물을 뺀 매물에서 세 가지 값을 한꺼번에 저장한다(v0.6.7).
--   최저가, 하위 10%, 하위 20%: 올라온 개수 중 가장 싼 10%·20%의 평균. 어떤 값을 쓸지는 설정(priceMethod)으로
--   고르고, 기준을 바꿔도 다시 스캔할 필요가 없다. 평균을 쓰면 미끼 매물 한두 개에 속지 않는다.
--   하위 n%는 물량에 맞춰 보는 개수가 바뀐다: 매물이 2000개면 싼 200개, 30개면 싼 3개(적어도 1개).
--   v0.6.6 까지는 개수로 정했다(가장 싼 20·50·100개 평균). 물량이 적은 재료는 100개 평균이 매물 전부의 평균이 됐다.
--   평균을 내는 매물 중 가장 비싼 값이 가장 싼 값의 1.5배를 넘으면(매물이 얇음) 개수 가중 중앙값을 쓴다.
-- 모든 계산이 이 한 기준과 비전 수거기 보너스 설정을 쓴다: 경매장 매물의 이익·상한, 가방 패널·툴팁의 기대값,
--   분해 결과 골드·순이익(분해 기록은 그 순간의 시세를 세 기준 모두 적어 둔다: Disenchant/Log.lua).
-- 지난 시세(v0.6.7): 스캔에서 매물이 하나도 없거나(사재기 등) 답이 없던 재료는 앞서 저장한 시세를 그대로 쓴다.
--   스캔을 마칠 때 그 기록에 stale(그 시각)과 empty(매물 없음이면)를 적고, 화면은 "지난 시세"로 알린다(패널 시세 줄,
--   [가격 기준] 툴팁, 아이템 툴팁, 스캔을 마친 알림). 다음 스캔에서 매물이 보이면 새 기록으로 바뀐다.
--   한 번도 본 적 없는 재료는 여전히 시세 없음(missing)이다.
-- 급등 상한(v0.6.13): 스캔할 때마다 시세를 이력에 남기고, 지금 시세가 평소보다 크게 높으면(사재기 뒤 비싸게 다시
--   올림) 평소 값 쪽으로 낮춰 센다. 매물이 평소만큼 있으면 진짜로 오른 것으로 보고 평소의 2배까지 그대로 센다.
--   아래 "시세 이력과 급등 상한".
-- 시세는 이 스캔 값만 쓴다(다른 애드온의 시세는 읽지 않는다). 패널의 [재료]가 이 스캔이고, [전체]는 이 스캔 다음에
-- 장비 스캔을 잇는다(AH/GearScan.lua).
-- 스캔할 재료(v0.6.13): [재료] 왼쪽 톱니로 고른다(ns.db.skipMats 에 뺀 재료). 재료 하나에 0.5초쯤 걸리므로(요청 기록:
--   24종에 14초) 사지 않는 낮은 템렙의 재료를 빼면 그만큼 빨라진다. 뺀 재료는 마지막으로 받은 시세를 그대로 쓰고,
--   지난 시세로 알리지 않으며(고른 일이다) 시세 줄의 개수(n/m)에도 넣지 않는다. 한 번도 받지 못한 재료는 시세 없음.
-- 자동 갱신(autoScan): 경매장을 열 때 마지막 스캔이 autoScanMinutes(기본 10분)보다 오래됐으면 받는다(GearScan.AutoScan).
-- 재료는 하나씩 검색한다(경매장은 요청을 한 번에 하나만 받는다: AH/Queue.lua). 직접 누른 스캔은 걸린 시간을 알린다.
-- 첫 요청은 짧게(PROBE_WAIT, v0.6.8): 요청 기록(ns.db.reqLog)을 보면 한동안 검색하지 않은 재료는 첫 요청에 답이 없고
--   다시 보내면 0.1초 만에 답이 왔다(2026-12-10 18:08: 24종 모두 첫 요청 무응답 → 1.5초 기다린 뒤 다시 보냄 → 49초).
--   답이 오면 0.2초 안에 오므로, 첫 요청은 0.5초만 기다리고 다음 재료로 넘어간다. 답이 없던 재료는 나머지를 다 보낸
--   뒤 다시 묻고(그때는 1.5·3·4.5초씩 기다린다), 그 사이 늦게 온 답은 그대로 쓴다.
local _, ns = ...
local AH = C_AuctionHouse
local Data = ns.Data
local L = ns.L

local P = { scanning = false, done = 0, total = 0, found = 0, auto = false }
ns.Prices = P

P.THIN_SPAN = 1.5
P.METHODS = { "min", "p10", "p20" }     -- 최저가, 하위 10%, 하위 20%(버튼을 누를 때마다 이 순서로)
P.PCT = { p10 = 10, p20 = 20 }
P.DEFAULT = "p10"

--- 지금 가격 기준(모르는 값이면 기본).
function P.Method()
    local m = ns.db.priceMethod
    if m == "min" or P.PCT[m] then return m end
    return P.DEFAULT
end

--- 하위 pct% 에 드는 개수(올림, 적어도 1개). 정수로 센다: 2326개의 10% = 233개.
function P.PctUnits(total, pct)
    return math.max(1, math.floor((total * pct + 99) / 100))
end

--- 싼 순서로 놓인 매물 rows = { { 개당 가격, 개수 }, ... } 중 가장 싼 units 개의 가격 → 가격, 매물이 얇았는가.
--- 보통은 그 units 개의 평균(개수 가중)이다. 그 안에서 가장 비싼 값이 가장 싼 값의 THIN_SPAN 배를 넘으면 매물이 얇아
--- 튀는 값이 섞인 것으로 보고, 평균 대신 가운데(싼 쪽부터 세어 절반째, 올림) 개수가 걸린 가격을 쓴다.
function P.PriceOfCheapest(rows, units)
    local n, total, low, high = 0, 0, nil, nil
    for _, r in ipairs(rows) do
        if n >= units then break end
        local take = math.min(r[2], units - n)
        if take > 0 then
            n, total = n + take, total + take * r[1]
            low, high = low or r[1], r[1]
        end
    end
    if n == 0 then return nil, false end
    if high <= P.THIN_SPAN * low then return math.floor(total / n + 0.5), false end
    local middle, counted = math.ceil(n / 2), 0
    for _, r in ipairs(rows) do
        counted = counted + r[2]
        if counted >= middle then return r[1], true end
    end
end

--- 클라이언트가 들고 있는 묶음 거래(재료) 검색 결과를 시세 기록 하나로 만든다. 매물이 없으면 nil.
function P.ReadCommodity(itemID)
    local rows, listed, mine = {}, 0, 0
    for i = 1, AH.GetNumCommoditySearchResults(itemID) or 0 do
        local r = AH.GetCommoditySearchResultInfo(itemID, i)
        local price, qty = r and r.unitPrice, (r and r.quantity) or 0
        if price and price > 0 then
            local own = math.min(qty, r.numOwnerItems or 0)       -- 내 매물은 사지 않으니 뺀다
            listed, mine = listed + qty, mine + own
            if qty > own then rows[#rows + 1] = { price, qty - own } end
        end
    end
    if #rows == 0 then return nil end
    table.sort(rows, function(a, b) return a[1] < b[1] end)
    -- 하위 n% 의 기준 개수 = 내 매물을 뺀 개수. 경매장이 줄을 다 보내지 않았으면(쪽이 남음) 전체 개수
    -- (GetCommoditySearchResultsQuantity)에서 받은 줄의 내 매물을 뺀 값이 더 크다. 받은 줄이 그만큼에 못 미치면
    -- 받은 줄만으로 평균을 낸다(받은 줄은 가장 싼 쪽이라 실제보다 조금 낮게 나온다: 덜 사는 쪽이라 안전하다).
    local avail = listed - mine
    local base = avail
    if AH.GetCommoditySearchResultsQuantity then
        local ok, all = pcall(AH.GetCommoditySearchResultsQuantity, itemID)
        if ok and type(all) == "number" and not ns.Secret(all) and all - mine > base then base = all - mine end
    end
    local rec = { lo = rows[1][1], pct = {}, thin = {}, units = avail, listed = listed, base = base, t = time() }
    for _, pct in pairs(P.PCT) do
        local price, thin = P.PriceOfCheapest(rows, P.PctUnits(base, pct))
        rec.pct[pct] = price
        rec.thin[pct] = thin or nil
    end
    return rec
end

--- 저장된 기록에서 이 기준(없으면 지금 기준)의 가격. v0.6.6 까지의 기록(하위 n% 가 없고 개수 평균 a 만 있음)은
--- 최저가를 쓴다. 다음 시세 갱신(경매장을 열 때)에 새 기록으로 바뀐다.
function P.PriceOfRec(rec, method)
    if not rec then return nil end
    local pct = P.PCT[method or P.Method()]
    if pct and type(rec.pct) == "table" and rec.pct[pct] then return rec.pct[pct] end
    return rec.lo or (type(rec.p) == "number" and rec.p) or nil
end

--- 이 기록이 지난 시세인가: 마지막으로 마친 스캔에서 매물이 없거나 답이 없어 새로 받지 못했다.
function P.Stale(rec)
    return type(rec) == "table" and rec.stale ~= nil and rec.stale >= (rec.t or 0)
end

local function book(key)
    local prices = ns.db.prices
    if not prices[key] then prices[key] = {} end
    return prices[key]
end

--- 자체 스캔 기록(가격을 고를 경매장 순서대로 찾는다).
--- @return table|nil rec, string|nil key
function P.Raw(itemID)
    local prices = ns.db and ns.db.prices
    if not prices then return nil end
    local want = ns.db.priceHouse
    if want == "current" or (want ~= "faction" and want ~= "neutral") then want = ns.House.Kind() end
    local other = want == "faction" and "neutral" or "faction"
    for _, key in ipairs({ ns.House.Key(want), ns.House.Key(other) }) do
        local rec = prices[key] and prices[key][itemID]
        if rec and P.PriceOfRec(rec) then return rec, key end
    end
    return nil
end

------------------------------------------------------------------ 시세 이력과 급등 상한(v0.6.13)
-- 0.6.12 까지는 재료마다 마지막 스캔 값 하나만 썼다. 시장이 작은 재료는 누가 싼 매물을 다 사고 비싸게 다시 올리면
-- 그 값이 그대로 최저가·하위 n% 가 되어, 그 재료가 나오는 장비를 손해 보는 값에 샀다. 2026-12-11 18:46~19:01 에
-- 상급 신비의 정수를 3.01g 로 세고 그 정수가 나오는 장비 129개를 샀는데, 19:08 스캔은 0.65g 였다(그 값이면 48개가
-- 손해). 같은 날 찬란하게 빛나는 작은 결정도 평소 0.80g 이던 것이 매물 8개, 1.45g 가 됐다.
-- 그래서 스캔할 때마다 재료 시세를 이력(ns.db.priceHist)에 남기고, 지금 시세가 평소보다 크게 높으면 평소 값 쪽으로
-- 낮춰 센다. 내려간 시세는 바로 쓴다. 높은 시세가 이어지면 평소 값이 그쪽으로 옮겨 가서 저절로 풀린다.
--   평소 값: 이력 중 가장 최근 P.SPAN(24시간)만큼을, 시세가 머문 시간으로 가중한 중앙값. 시세 하나는 다음 시세를 볼
--     때까지(마지막 것은 지금까지) 머물렀다고 보고, 최대 P.HOLD(6시간)만 센다. 스캔을 자주 하든 드물게 하든, 새 값은
--     12시간 넘게 이어져야 평소 값이 된다.
--   매물이 얇을 때(내 매물을 뺀 개수가 P.THIN_UNITS 개 미만) 본 시세는, 얇지 않을 때 본 시세가 P.MIN_DEEP 넘게 있으면
--     평소 값에 넣지 않는다. 사재기로 매물이 몇 개 안 남은 값은 하루 넘게 이어져야 평소 값이 된다.
--   상한 = 평소 값 × 비율. 비율은 지금 매물 수로 고른다(사재기는 싼 매물을 사 가서 매물이 확 준다):
--     매물이 평소만큼(평소 개수의 P.DEEP_SHARE(40%) 이상) 있으면 진짜로 오른 것으로 보고 P.DEEP_RATIO(2)배.
--     그보다 줄었으면 설정 spikeRatio(기본 1.25)배. 지금 매물이 얇으면(P.THIN_UNITS 개 미만) 평소 값 그대로(× 1).
--     설정 비율이 P.DEEP_RATIO 보다 크면 매물이 평소만큼일 때도 설정 비율을 쓴다.
--   평소 개수(P.UsualUnits): 지금 기록을 보기 전 P.UNITS_SPAN(3일) 동안의 이력에서 개수를 아는 시세를, 머문 시간으로
--     가중한 개수 중앙값. 개수를 아는 시세가 P.UNITS_MIN(1시간)보다 적으면 모른다(그때는 spikeRatio배).
--     예(2026-12-12~13 이력): 환상 가루가 21:47 부터 0.06g → 0.11g 가 되어 6시간 넘게 이어졌는데, 매물은 1,822~3,254개로
--     평소(2,600~2,900개)만큼이었고 중립 경매장(0.12g)보다 쌌다. 처음 규칙(매물과 상관없이 1.25배)은 이것을 12시간 동안
--     0.08g 로 셌다. 사재기로 보인 급등은 매물이 줄었고 한 시간 안에 내려왔다: 찬란하게 빛나는 작은 결정 3.56g 때 59개
--     (그 뒤 200~400개), 상급 영원의 정수 7.20g 때 182개(평소 800개쯤), 눈부신 큰 결정 3.98g 때 74개(평소 800개쯤).
--     그 이틀의 스캔을 두 규칙으로 다시 세어 뒤 1~12시간 시세와 견주면(어느 규칙이든 낮춰 센 스캔 121번), 10% 넘게
--     낮게 센 스캔이 21번 → 8번, 평균 오차가 15.8% → 11.8%. 높게 센 스캔(34번)은 그대로다.
--   진영 경매장 시세는 하루 안에 본 중립 경매장 시세(매물이 얇지 않은 것)의 P.CROSS_RATIO(1.5)배도 넘지 않는다. 중립은
--     수수료가 15%라 보통 진영보다 비싸다(2026-12-11 스캔: 사재기된 재료 둘 말고는 진영이 중립의 1.22배 이하).
--   P.Get 의 여섯째 값이 낮추기 전의 값이다. 낮춘 재료는 패널 시세 줄("· 급등 n종", 마우스를 올리면 재료별),
--     [가격 기준] 툴팁, 아이템 툴팁(Shift 면 재료 값 옆에 경매장 값), 직접 누른 스캔의 끝 알림에 보인다.
--     설정 창이나 /df spike off 로 끄고, /df spike 1.3 으로 비율을 바꾼다.
-- 분해 기록은 그 순간 센 값(낮춘 값)을 적는다. 그래서 결과 골드·순이익도 부풀지 않는다.
-- 날마다 요약(시세 추이 창, v0.6.13): 이력은 7일까지라, 시세를 넣을 때마다 그날의 시가·고가·저가·종가·중앙값을
--   따로 90일 남긴다(AH/Trend.lua). 값을 고치지 않고 보여만 준다.
-- 이력은 경매장·재료마다 20분 칸에 하나(같은 칸이면 나중 것), 7일, 150개까지. 처음에는 저장된 시세와 이 캐릭터의
-- 분해 기록에 적힌 그 순간의 시세(px)로 채운다(P.SeedHistory: 0.6.12 까지 남은 지난 시세는 분해 기록뿐이다).
-- 분해 기록의 시세는 개수를 몰라서, 같은 칸에 스캔 기록이 있으면 넣지 않는다.
P.HIST_SLOT = 20 * 60
P.HIST_KEEP = 7 * 86400
P.HIST_MAX = 150
P.HOLD = 6 * 3600
P.SPAN = 24 * 3600
P.MIN_DEEP = 3600           -- 얇지 않을 때 본 시세가 이만큼은 있어야 그것만으로 평소 값을 낸다
P.THIN_UNITS = 20
P.SPIKE_RATIO = 1.25        -- 설정(spikeRatio)이 없거나 범위(1~3) 밖일 때
P.DEEP_SHARE = 0.4          -- 지금 개수가 평소 개수의 이만큼 이상이면 매물이 평소만큼 있다(사재기 흔적 없음)
P.DEEP_RATIO = 2            -- 그때 평소 값의 몇 배까지 세는가(설정 비율이 더 크면 설정 비율)
P.UNITS_SPAN = 3 * 86400    -- 평소 개수를 낼 이력의 길이
P.UNITS_MIN = 3600          -- 개수를 아는 시세가 이만큼은 있어야 평소 개수를 낸다
P.CROSS_RATIO = 1.5
P.CROSS_FRESH = 24 * 3600
P.GUARD_TTL = 60            -- 상한을 다시 세는 간격(초). 이력이나 기록이 바뀌면 바로 다시 센다
P.histVer = 0

--- 급등 상한을 쓰는가(설정, 기본 켬).
function P.GuardOn()
    return ns.db.spikeGuard ~= false
end

--- 평소 값의 몇 배까지 세는가(1~3, 기본 1.25). 지금 매물이 얇으면 이 값 대신 1배, 매물이 평소만큼 있으면
--- 이 값과 P.DEEP_RATIO 중 큰 값(P.Guard).
function P.SpikeRatio()
    local r = tonumber(ns.db.spikeRatio)
    if not r or r < 1 or r > 3 then return P.SPIKE_RATIO end
    return r
end

--- 비율 글자: 1.25 → "1.25", 1.5 → "1.5", 1 → "1".
function P.RatioText(r)
    return (string.format("%.2f", r):gsub("%.?0+$", ""))
end

--- 급등 상한을 켜고 끈다. 모든 기대값·이익을 다시 센다.
function P.SetGuard(on)
    ns.db.spikeGuard = on and true or false
    P.histVer = P.histVer + 1
    ns.Fire("DF_PRICES")
end

--- 비율을 바꾼다(1~3). @return boolean 바꿨는가
function P.SetSpikeRatio(r)
    r = tonumber(r)
    if not r or r < 1 or r > 3 then return false end
    ns.db.spikeRatio = r
    P.histVer = P.histVer + 1
    ns.Fire("DF_PRICES")
    return true
end

local function histAll()
    local all = rawget(ns.db, "priceHist")
    if type(all) ~= "table" then
        all = {}
        ns.db.priceHist = all
    end
    return all
end

--- 시세 이력(오래된 것부터): { { 시각, 최저가, 하위 10%, 하위 20%, 개수(내 매물 뺀 것) }, ... }. 없으면 nil.
function P.History(key, itemID)
    local b = histAll()[key]
    return type(b) == "table" and b[itemID] or nil
end

local function prune(h, now)
    local cut, drop = now - P.HIST_KEEP, 0
    while drop < #h and (h[drop + 1][1] < cut or #h - drop > P.HIST_MAX) do drop = drop + 1 end
    for _ = 1, drop do table.remove(h, 1) end
end

--- 시세 하나를 이력에 넣는다(시각 순서 자리에). 같은 20분 칸에 이미 있으면 나중 것을 남긴다.
--- weak(분해 기록에서 옮긴 시세: 개수를 모름)는 그 칸이 비어 있을 때만 넣는다(스캔 기록을 덮지 않는다).
--- @return boolean 넣었는가
function P.AddSample(key, itemID, t, lo, p10, p20, units, weak)
    if type(key) ~= "string" or type(itemID) ~= "number" or type(t) ~= "number"
        or type(lo) ~= "number" or lo <= 0 then
        return false
    end
    local all = histAll()
    local b = all[key]
    if type(b) ~= "table" then
        b = {}
        all[key] = b
    end
    local h = b[itemID]
    if type(h) ~= "table" then
        h = {}
        b[itemID] = h
    end
    local s = { t, lo, tonumber(p10), tonumber(p20), tonumber(units) }
    local slot, i = math.floor(t / P.HIST_SLOT), #h
    while i >= 1 and h[i][1] > t do i = i - 1 end
    if i >= 1 and math.floor(h[i][1] / P.HIST_SLOT) == slot then
        if weak then return false end
        h[i] = s                                        -- 같은 칸: 나중(같은 시각) 것
    elseif h[i + 1] and math.floor(h[i + 1][1] / P.HIST_SLOT) == slot then
        return false                                    -- 같은 칸에 더 나중 것이 있다
    else
        table.insert(h, i + 1, s)
    end
    prune(h, time())
    P.histVer = P.histVer + 1
    if ns.Trend and not P.seeding then ns.Trend.Update(key, itemID, t) end     -- 그날 요약(시세 추이)
    return true
end

--- 스캔 기록 하나를 이력에 넣는다.
function P.AddRec(key, itemID, rec)
    if type(rec) ~= "table" then return false end
    local pct = type(rec.pct) == "table" and rec.pct or {}
    return P.AddSample(key, itemID, rec.t, rec.lo, pct[10], pct[20], rec.units)
end

--- 이력을 채운다(접속할 때): 저장된 시세(경매장마다)와, 이 캐릭터의 분해 기록에 적힌 그 순간의 시세(캐릭터마다 한
--- 번). 분해 기록의 시세는 가격을 고르는 경매장(설정 priceHouse)의 것으로 본다.
--- 그다음 이력으로 날마다 요약(시세 추이: AH/Trend.lua)을 채운다. 시세를 하나씩 넣을 때마다 그날을 다시 세지 않고
--- 끝에 한 번에 센다(P.seeding).
function P.SeedHistory()
    P.seeding = true
    local ok, err = pcall(function()
        local prices = rawget(ns.db, "prices")
        if type(prices) == "table" then
            for key, b in pairs(prices) do
                if type(b) == "table" then
                    for id, rec in pairs(b) do P.AddRec(key, id, rec) end
                end
            end
        end
        if rawget(ns.char, "histSeeded") or not ns.Log then return end
        ns.char.histSeeded = true
        local key = ns.House.Key(ns.db.priceHouse == "neutral" and "neutral" or "faction")
        for _, rec in ipairs(ns.Log.List()) do
            if type(rec) == "table" and type(rec.t) == "number" and type(rec.px) == "table" then
                for id, s in pairs(rec.px) do
                    if type(s) == "table" then P.AddSample(key, id, rec.t, s.min, s.p10, s.p20, nil, true) end
                end
            end
        end
    end)
    P.seeding = false
    if ns.Trend then ns.Trend.Build() end
    if not ok then error(err, 0) end
end

local function thinUnits(u)
    return type(u) == "number" and u < P.THIN_UNITS
end

local function samplePrice(s, method)
    if method == "p10" then return s[3] or s[2] end
    if method == "p20" then return s[4] or s[3] or s[2] end
    return s[2]
end
P.SamplePrice = samplePrice     -- 시세 추이(AH/Trend.lua)도 쓴다

-- { { 값, 무게 }, ... } 의 무게 중앙값(값이 작은 쪽부터 무게를 더해 절반에 닿는 값).
local function weightedMedian(list, total)
    table.sort(list, function(a, b) return a[1] < b[1] end)
    local half, acc = total / 2, 0
    for _, e in ipairs(list) do
        acc = acc + e[2]
        if acc >= half then return e[1] end
    end
    return list[#list] and list[#list][1]
end
P.WeightedMedian = weightedMedian

--- 이력의 평소 값(가격 기준마다): 가장 최근 P.SPAN 만큼을 시세가 머문 시간으로 가중한 중앙값. 매물이 얇을 때 본
--- 시세는 얇지 않을 때 본 시세가 P.MIN_DEEP 넘게 있으면 뺀다.
--- @return table|nil { min, p10, p20 }, number 센 시간(초)
function P.Baseline(h, now)
    now = now or time()
    local spans, held, deep, nextT = {}, 0, 0, now
    for i = #h, 1, -1 do
        local s = h[i]
        local w = math.min(math.max(nextT - s[1], 0), P.HOLD, P.SPAN - held)
        nextT = s[1]
        if w > 0 then
            spans[#spans + 1] = { s, w }
            held = held + w
            if not thinUnits(s[5]) then deep = deep + w end
        end
        if held >= P.SPAN then break end
    end
    if held <= 0 then return nil, 0 end
    local onlyDeep = deep >= P.MIN_DEEP
    local base = {}
    for _, m in ipairs(P.METHODS) do
        local list = {}
        for _, e in ipairs(spans) do
            if not (onlyDeep and thinUnits(e[1][5])) then list[#list + 1] = { samplePrice(e[1], m), e[2] } end
        end
        base[m] = weightedMedian(list, onlyDeep and deep or held)
    end
    return base, held
end

--- 평소 개수: 시각 t(지금 기록을 본 때) 앞 P.UNITS_SPAN 동안의 이력에서, 개수를 아는 시세를 머문 시간(하나에
--- P.HOLD 까지)으로 가중한 개수 중앙값. t 이후의 시세(지금 기록)는 넣지 않는다: 지금 개수와 견줄 값이다.
--- 개수를 아는 시세가 P.UNITS_MIN 보다 적으면 nil(분해 기록에서 옮긴 시세는 개수를 모른다).
function P.UsualUnits(h, t)
    local list, total, held, nextT = {}, 0, 0, t
    for i = #h, 1, -1 do
        local s = h[i]
        if s[1] < t then
            local w = math.min(math.max(nextT - s[1], 0), P.HOLD, P.UNITS_SPAN - held)
            nextT = s[1]
            if w > 0 then
                held = held + w
                if type(s[5]) == "number" then
                    list[#list + 1] = { s[5], w }
                    total = total + w
                end
            end
            if held >= P.UNITS_SPAN then break end
        end
    end
    if total < P.UNITS_MIN then return nil end
    return weightedMedian(list, total)
end

-- 진영 경매장 기록을 견줄 중립 경매장 기록: 하루 안에 본 것, 지난 시세가 아니고 매물이 얇지 않은 것.
local function crossRec(key, itemID, now)
    local nkey = ns.House.Key("neutral")
    if key == nkey then return nil end
    local b = ns.db.prices and ns.db.prices[nkey]
    local n = b and b[itemID]
    if type(n) ~= "table" or type(n.t) ~= "number" or now - n.t > P.CROSS_FRESH then return nil end
    if P.Stale(n) or type(n.units) ~= "number" or thinUnits(n.units) then return nil end
    return n
end

local guards = {}       -- [경매장 키][재료] = 센 상한(P.GUARD_TTL 초 동안, 이력이나 기록이 바뀌면 다시 센다)

--- 이 기록(경매장 키의 재료)의 급등 상한: { caps = { [기준] = 상한 }, by = { [기준] = "hist"|"thin"|"cross" },
---   base = 평소 값 { [기준] }, held = 평소 값을 낸 시간(초), thin = 지금 매물이 얇음, usual = 평소 개수(모르면 nil),
---   deep = 매물이 평소만큼 있음(평소 개수의 P.DEEP_SHARE 이상), ratio, cross = 견준 중립 기록 }.
function P.Guard(key, itemID, rec)
    local now = time()
    local cross = crossRec(key, itemID, now)
    local byKey = guards[key]
    if not byKey then
        byKey = {}
        guards[key] = byKey
    end
    local g = byKey[itemID]
    if g and g.rec == rec and g.u == rec.units and g.cross == cross and g.ver == P.histVer
        and now - g.at < P.GUARD_TTL then
        return g
    end
    local h = P.History(key, itemID)
    local base, held, usual
    if h and #h > 0 then
        base, held = P.Baseline(h, now)
        usual = P.UsualUnits(h, tonumber(rec.t) or now)
    end
    local thin = thinUnits(rec.units)
    local deep = not thin and usual ~= nil and type(rec.units) == "number" and rec.units >= usual * P.DEEP_SHARE
    local ratio = P.SpikeRatio()
    if thin then ratio = 1 elseif deep then ratio = math.max(P.DEEP_RATIO, ratio) end
    g = { at = now, rec = rec, u = rec.units, cross = cross, ver = P.histVer, base = base, held = held or 0,
        thin = thin, deep = deep, usual = usual, ratio = ratio, caps = {}, by = {} }
    for _, m in ipairs(P.METHODS) do
        local cap, by
        if base and base[m] then cap, by = math.floor(base[m] * ratio + 0.5), thin and "thin" or "hist" end
        local ref = cross and P.PriceOfRec(cross, m)
        if ref then
            local c = math.floor(ref * P.CROSS_RATIO + 0.5)
            if not cap or c < cap then cap, by = c, "cross" end
        end
        g.caps[m], g.by[m] = cap, by
    end
    byKey[itemID] = g
    return g
end

------------------------------------------------------------------ 스캔할 재료(v0.6.13)
--- 재료 스캔([재료]·[전체]·자동 갱신)에서 이 재료의 시세를 받는가(재료 고르기 창에서 끄지 않았다).
function P.Selected(id)
    local skip = ns.db.skipMats
    return not (type(skip) == "table" and skip[id])
end

--- 스캔할 재료(Data.MATERIALS 순서).
function P.ScanList()
    local out = {}
    for _, m in ipairs(Data.MATERIALS) do
        if P.Selected(m.id) then out[#out + 1] = m end
    end
    return out
end

--- 재료를 스캔에 넣거나(on) 뺀다. 돌고 있는 스캔은 시작할 때 고른 재료대로 끝까지 간다.
function P.SetSelected(id, on)
    if not Data.MATERIAL_BY_ID[id] then return end
    if type(ns.db.skipMats) ~= "table" then ns.db.skipMats = {} end
    ns.db.skipMats[id] = (not on) or nil
    ns.Fire("DF_PRICES")
end

--- 모든 재료를 다시 스캔에 넣는다(재료 고르기 창의 [모두 켜기]).
function P.SelectAll()
    ns.db.skipMats = {}
    ns.Fire("DF_PRICES")
end

--- 비율 글자(소수 첫째 자리까지): 0.0079 → "0.8%", 0.01 → "1%", 0.99999999 → "100%".
function P.PctText(x)
    local t = math.floor((x or 0) * 1000 + 0.5) / 10
    if t == math.floor(t) then return string.format("%d%%", t) end
    return string.format("%.1f%%", t)
end

-- 끌 재료 추천(재료 고르기 창): 사지 않는 템렙의 재료는 시세가 조금 오래돼도 손해가 작다. 최근 P.REC_DAYS 일의 구매를
-- 템렙마다 더해(이 캐릭터의 분해 기록, 다른 캐릭터가 적어 둔 분해 기록 요약 ns.db.deLevels, 아직 분해하지 않은 구매),
-- 낮은 템렙부터 쌓은 구매 금액이 P.REC_SHARE 미만인 템렙에서만 나오는 재료를 권한다. 구매가 P.REC_MIN 개보다 적으면
-- 템렙으로는 권하지 않는다. 영웅 등급을 찾지 않으면 마력의 결정체(영웅 장비에서만 나옴)도 권한다.
--   예(2026-12-12, 마부 분해 기록 1,908개 + 부캐 구매 309개): 템렙 35 이하가 금액의 0.8%, 40 이하는 3.7% → 템렙
--   35 이하 재료 10종 + 마력의 결정체. 금액이 아니라 결과 골드로 세면 40 이하가 9.7%(상급 신비의 정수)다.
P.REC_DAYS = 30
P.REC_SHARE = 0.01
P.REC_MIN = 50

--- 최근 P.REC_DAYS 일의 구매 금액을 템렙마다: { [템렙] = 동 }, 구매 수,
--- 출처 { log = 이 캐릭터의 분해 기록, alts = 다른 캐릭터의 분해 기록, pending = 아직 분해하지 않은 구매 }.
function P.SpendByLevel()
    local since = time() - P.REC_DAYS * 86400
    local lv, n = ns.Log.SpendByLevel(P.REC_DAYS)
    local src = { log = n, alts = 0, pending = 0 }
    local me = ns.Bought.Me()
    local pub = type(ns.db.deLevels) == "table" and ns.db.deLevels or {}
    for who, s in pairs(pub) do
        if who ~= me and type(s) == "table" and type(s.lv) == "table" and (tonumber(s.at) or 0) >= since then
            for ilvl, c in pairs(s.lv) do
                if type(ilvl) == "number" and type(c) == "number" then lv[ilvl] = (lv[ilvl] or 0) + c end
            end
            src.alts = src.alts + (tonumber(s.n) or 0)
        end
    end
    for _, b in ipairs(type(ns.db.bought) == "table" and ns.db.bought or {}) do
        if type(b) == "table" and (b.t or 0) >= since and type(b.ilvl) == "number" and type(b.price) == "number"
            and b.price > 0 then
            lv[b.ilvl] = (lv[b.ilvl] or 0) + b.price
            src.pending = src.pending + 1
        end
    end
    return lv, src.log + src.alts + src.pending, src
end

--- 템렙 구간(재료가 나오는 가장 높은 템렙으로 나눔: ~15, 16~25, …, 51~55, 56+)마다 최근 구매 금액의 비율:
--- { { lo, hi(999 = 끝), share, cum = 그 구간까지 쌓은 비율 }, ... }, 구매 수, 출처(P.SpendByLevel).
function P.SpendBands()
    local lv, buys, src = P.SpendByLevel()
    local total = 0
    for _, c in pairs(lv) do total = total + c end
    local bands, lo, cum, seen = {}, 1, 0, {}
    for _, m in ipairs(Data.MATERIALS_BY_LEVEL) do
        local hi = Data.MAT_LEVELS[m.id][2]
        if not seen[hi] then
            seen[hi] = true
            local s = 0
            for ilvl, c in pairs(lv) do
                if ilvl >= lo and ilvl <= hi then s = s + c end
            end
            local share = total > 0 and s / total or 0
            cum = cum + share
            bands[#bands + 1] = { lo = lo, hi = hi, share = share, cum = cum }
            lo = hi + 1
        end
    end
    return bands, buys, src
end

--- 끌 재료 추천: { off = { [itemID] = true }, n = 끌 재료 수, level = 이 템렙 이하에서만 나오는 재료를 끔(없으면 nil),
---   levelN = 그 재료 수, share = 그 템렙까지 쌓은 구매 금액 비율, low·lowShare = 템렙으로 권하지 않은 까닭(가장 낮은
---   구간이 이미 P.REC_SHARE 이상), buys = 본 구매 수, src, bands = P.SpendBands, epic = 마력의 결정체를 권함 }
function P.Recommend()
    local bands, buys, src = P.SpendBands()
    local rec = { off = {}, n = 0, levelN = 0, buys = buys, src = src, bands = bands }
    if buys >= P.REC_MIN then
        local cut
        for _, b in ipairs(bands) do
            if b.hi >= 999 or b.cum >= P.REC_SHARE then break end
            cut = b
        end
        if cut then
            rec.level, rec.share = cut.hi, cut.cum
            for _, m in ipairs(Data.MATERIALS_BY_LEVEL) do
                if Data.MAT_LEVELS[m.id][2] <= cut.hi then
                    rec.off[m.id] = true
                    rec.levelN = rec.levelN + 1
                end
            end
        elseif bands[1] then
            rec.low, rec.lowShare = bands[1].hi, bands[1].cum
        end
    end
    local q = ns.db.ahQuality
    if not (type(q) == "table" and q.epic) then
        rec.off[Data.SHARD.nexus], rec.epic = true, true
    end
    for _ in pairs(rec.off) do rec.n = rec.n + 1 end
    return rec
end

--- [추천대로]: 추천한 재료만 끄고 나머지는 모두 켠다. @return table 추천(P.Recommend)
function P.ApplyRecommend()
    local rec = P.Recommend()
    local skip = {}
    for id in pairs(rec.off) do skip[id] = true end
    ns.db.skipMats = skip
    ns.Fire("DF_PRICES")
    return rec
end

--- 시세가 있는 재료가 하나라도 있는가(스캔에서 뺀 재료도 센다). 없으면 매물 값을 셀 수 없어 재료부터 받는다.
function P.HasPrices()
    for _, m in ipairs(Data.MATERIALS) do
        if P.Get(m.id) then return true end
    end
    return false
end

------------------------------------------------------------------ 가격 고르기
-- 값, 출처, 본 시각, 지난 시세인가, 기록, 급등 상한으로 낮췄으면 낮추기 전의 값.
local function pick(itemID, method)
    local own, key = P.Raw(itemID)
    if not own then return nil end
    method = method or P.Method()
    local price, raw = P.PriceOfRec(own, method), nil
    if price and P.GuardOn() then
        local cap = P.Guard(key, itemID, own).caps[method]
        if cap and price > cap then price, raw = cap, price end
    end
    return price, "own", own.t, P.Stale(own), own, raw
end

--- 재료 1개 가격(동), 출처("own" = 자체 스캔), 시세를 본 시각, 지난 시세인가(P.Stale), 그 기록,
--- 급등 상한으로 낮췄으면 낮추기 전의 값(경매장 값, 아니면 nil).
--- method 를 주면 그 가격 기준으로(분해 기록이 세 기준의 값을 모두 적을 때), 없으면 지금 기준으로.
--- 하급/상급 정수는 한쪽이 없으면 다른 쪽으로 채운다(3:1).
function P.Get(itemID, method)
    local price, source, seen, stale, rec, raw = pick(itemID, method)
    if price then return price, source, seen, stale, rec, raw end
    local pair = Data.ESSENCE_PAIR[itemID]
    if pair then
        local p2, s2, t2, st2, r2, raw2 = pick(pair.other, method)
        if p2 then
            return math.floor(p2 * pair.factor + 0.5), s2, t2, st2, r2, raw2 and math.floor(raw2 * pair.factor + 0.5)
        end
    end
    return nil
end

--- 급등 상한으로 낮춰 센 재료(지금 가격 기준): { { id, raw = 경매장 값, price = 센 값, by, base = 평소 값,
---   ratio, units = 지금 개수, usual = 평소 개수, deep, ref = 견준 중립 경매장 값 }, ... }. 꺼져 있으면 빈 표.
function P.Spikes()
    local out = {}
    if not P.GuardOn() then return out end
    local m = P.Method()
    for _, mat in ipairs(Data.MATERIALS) do
        local price, _, _, _, own, raw = pick(mat.id, m)
        if raw then
            local _, key = P.Raw(mat.id)
            local g = P.Guard(key, mat.id, own)
            out[#out + 1] = { id = mat.id, raw = raw, price = price, by = g.by[m], base = g.base and g.base[m],
                ratio = g.ratio, units = own.units, usual = g.usual, deep = g.deep,
                ref = g.cross and P.PriceOfRec(g.cross, m) }
        end
    end
    return out
end

P.ICON = 16     -- 툴팁 줄의 재료 아이콘 크기

--- 재료를 글자 앞에 넣을 때: 아이콘("|T…|t "). 재료 이름은 길어서 쓰지 않는다(v0.6.13: 시세 줄 툴팁이 글로 빼곡했다).
--- 아이콘을 모르면 이름(무슨 재료인지는 알아야 하니).
function P.MatTag(id)
    local tag = ns.IconTag(id, P.ICON)
    if tag ~= "" then return tag end
    return ns.ItemName(id) .. " "
end

--- 급등 상한으로 낮춘 재료 하나(P.Spikes 의 한 칸)를 두 칸으로: 왼쪽 "[아이콘] 1g80s00c → 1g50s00c"(경매장 값 → 센
--- 값), 오른쪽 짧은 까닭 "매물 800→200개". 매물이 평소보다 줄어 낮췄으면 그 개수(사재기 흔적)를 적는다.
function P.SpikeParts(s)
    local why
    if s.by == "cross" then
        why = string.format(L.SPIKE_CROSS_FMT, ns.Money(s.ref), P.RatioText(P.CROSS_RATIO))
    elseif s.by == "thin" then
        why = string.format(L.SPIKE_THIN_FMT, s.units or 0)
    elseif s.usual and not s.deep and type(s.units) == "number" then
        why = string.format(L.SPIKE_SHALLOW_FMT, math.floor(s.usual + 0.5), s.units)
    else
        why = string.format(L.SPIKE_HIST_FMT, ns.Money(s.base), P.RatioText(s.ratio))
    end
    return string.format(L.SPIKE_PRICE_FMT, P.MatTag(s.id), ns.Money(s.raw), ns.Money(s.price)), why
end

--- 한 줄로(채팅·[가격 기준] 툴팁·시세 추이 창): "[아이콘] 1g80s00c → 1g50s00c (매물 800→200개)".
function P.SpikeLine(s)
    return string.format(L.PRICES_ROW_FMT, P.SpikeParts(s))
end

--- 급등 상한으로 낮춘 재료를 한 줄씩(P.SpikeLine). 없으면 빈 표.
function P.SpikeLines()
    local lines = {}
    for _, s in ipairs(P.Spikes()) do lines[#lines + 1] = P.SpikeLine(s) end
    return lines
end

--- 시세 요약(스캔하는 재료만: P.Selected): 값이 있는 재료 수, 스캔하는 재료 수, 가장 오래된 시각,
--- 지난 시세를 쓰는 재료 { { id, price, t = 그 시세를 본 시각, empty = 마지막 스캔에서 매물이 없었음 }, ... },
--- 스캔에서 뺀 재료 수. 시세가 하나라도 있는지는 P.HasPrices(뺀 재료도 센다).
function P.Summary()
    local count, total, oldest, stale, skipped = 0, 0, nil, {}, 0
    for _, m in ipairs(Data.MATERIALS) do
        if P.Selected(m.id) then
            total = total + 1
            local price, _, seen, old, rec = P.Get(m.id)
            if price then
                count = count + 1
                if seen and (not oldest or seen < oldest) then oldest = seen end
                if old then stale[#stale + 1] = { id = m.id, price = price, t = seen, empty = rec and rec.empty or nil } end
            end
        else
            skipped = skipped + 1
        end
    end
    return count, total, oldest, stale, skipped
end

--- 지금 경매장에서 마지막으로 재료 스캔을 끝낸 시각.
function P.LastScan()
    return ns.db.scans and ns.db.scans[ns.House.Key()]
end

--- 가격 기준 이름(화면용): "최저가", "하위 10%".
function P.MethodName(method)
    local pct = P.PCT[method or P.Method()]
    if pct then return string.format(L.METHOD_PCT_FMT, pct) end
    return L.METHOD_MIN
end

--- 가격 기준을 바꾼다. 모든 기대값·이익(경매장 매물, 가방 패널, 툴팁, 분해 결과 골드·순이익)을 새 기준으로 다시 센다.
--- @return boolean 아는 기준이라 바꿨는가
function P.SetMethod(m)
    if m ~= "min" and not P.PCT[m] then return false end
    ns.db.priceMethod = m
    ns.Fire("DF_PRICES")
    return true
end

--- 다음 가격 기준으로 바꾼다(버튼을 누를 때마다 최저가 → 하위 10% → 하위 20% → 최저가).
function P.CycleMethod()
    local cur, nextM = P.Method(), P.METHODS[1]
    for i, m in ipairs(P.METHODS) do
        if m == cur then nextM = P.METHODS[i % #P.METHODS + 1] end
    end
    P.SetMethod(nextM)
    return nextM
end

--- 패널용 한 줄: "재료 시세 23/24 · 갱신 3분 전", 지난 시세를 쓰는 재료가 있으면 " · 지난 시세 1종".
--- 개수는 스캔하는 재료만 센다(뺀 재료는 P.SkipText).
function P.StatusText()
    if P.scanning then return string.format(L.SCANNING_FMT, P.done, P.total) end
    local count, total, oldest, stale = P.Summary()
    if total == 0 then return L.PRICES_NONE_SELECTED end
    local age = count > 0 and string.format(L.SRC_OWN_FMT, ns.Age(P.LastScan() or oldest)) or L.AGE_NEVER
    local text = string.format(L.PRICES_FMT, count, total, age)
    if #stale > 0 then text = text .. string.format(L.PRICES_STALE_FMT, #stale) end
    local spikes = #P.Spikes()
    if spikes > 0 then text = text .. string.format(L.PRICES_SPIKE_FMT, spikes) end
    return text
end

--- 지난 시세를 쓰는 재료를 두 칸씩: { { "[아이콘] 0g24s00c", "1시간 전 · 매물 없음" }, ... }. 없으면 빈 표.
function P.StaleRows()
    local _, _, _, stale = P.Summary()
    local rows = {}
    for _, s in ipairs(stale) do
        rows[#rows + 1] = { P.MatTag(s.id) .. ns.Money(s.price),
            string.format(s.empty and L.STALE_EMPTY_FMT or L.STALE_NOANSWER_FMT, ns.Age(s.t)) }
    end
    return rows
end

--- 한 줄씩: "[아이콘] 0g24s00c (1시간 전 · 매물 없음)". 없으면 빈 표.
function P.StaleLines()
    local lines = {}
    for _, r in ipairs(P.StaleRows()) do lines[#lines + 1] = string.format(L.PRICES_ROW_FMT, r[1], r[2]) end
    return lines
end

--- 스캔에서 뺀 재료가 있으면 한 줄: "스캔에서 뺀 재료 11종: 지난 시세". 없으면 nil.
function P.SkipText()
    local _, _, _, _, skipped = P.Summary()
    if skipped == 0 then return nil end
    return string.format(L.PRICES_SKIPPED_FMT, skipped)
end

--- [가격 기준] 버튼 툴팁: 기준 설명, 지금 시세 상태, 지난 시세를 쓰는 재료, 급등 상한으로 낮춘 재료(한 줄씩이라 묶음마다
--- 색 제목을 단다: 시세 줄 툴팁과 같은 말), 뺀 재료.
P.STALE_HEX, P.SPIKE_HEX = "ff9940", "ff7373"
function P.MethodTip()
    local lines = { L.OPT_METHOD_TIP, " ", P.StatusText() }
    local stale, spikes = P.StaleLines(), P.SpikeLines()
    if #stale > 0 then lines[#lines + 1] = "|cff" .. P.STALE_HEX .. L.PRICES_STALE_HEAD .. "|r" end
    for _, line in ipairs(stale) do lines[#lines + 1] = line end
    if #spikes > 0 then lines[#lines + 1] = "|cff" .. P.SPIKE_HEX .. L.PRICES_SPIKE_HEAD .. "|r" end
    for _, line in ipairs(spikes) do lines[#lines + 1] = line end
    lines[#lines + 1] = P.SkipText()
    return table.concat(lines, "\n")
end

--- 툴팁용: "자체 스캔 · 3분 전". 시세를 하나도 못 썼으면 nil.
function P.SourceText(sources, oldest)
    if not (sources and sources.own) then return nil end
    return L.SRC_OWN .. " · " .. ns.Age(oldest)
end

------------------------------------------------------------------ 스캔
P.MISS_MAX = 3   -- 재료 검색이 연달아 이만큼 답이 없으면 멈춘다

--- 스캔을 마쳤다: 이번에 새로 받지 못한 재료(매물이 없거나 답이 없음)의 기록에 그 시각(stale)과, 답은 왔는데 매물이
--- 없었으면 empty 를 적는다. 값은 그대로 쓴다(지난 시세). list = 이번 스캔의 재료(없으면 전부): 스캔에서 뺀 재료는
--- 묻지 않았으니 적지 않는다. @return number 지난 시세를 쓰는 재료 수(기록이 있는 것만)
function P.MarkStale(key, list)
    local now, n, b = time(), 0, book(key)
    for _, m in ipairs(list or Data.MATERIALS) do
        local rec = b[m.id]
        if rec and (rec.t or 0) < (P.startT or now) then
            rec.stale, rec.empty = now, (P.empty and P.empty[m.id]) or nil
            n = n + 1
        end
    end
    return n
end

--- 재료 하나가 끝났다(answered = 답이 왔음). 연달아 P.MISS_MAX 번 답이 없으면 경매장이 답하지 않는 중이라고 보고
--- 남은 재료는 보내지 않고 멈춘다(P.aborted). v0.6.2 는 경매장이 3분 반 동안 답하지 않을 때 재료마다 9초씩
--- 24종을 끝까지 기다렸다. 멈춘 스캔은 마지막 스캔 시각을 바꾸지 않는다(다음에 경매장을 열면 다시 받는다).
local function step(answered)
    if not P.scanning then return end
    P.done = P.done + 1
    P.misses = answered and 0 or (P.misses or 0) + 1
    if P.misses >= P.MISS_MAX and P.done < P.total then
        ns.Queue.Cancel(function(t) return t.kind == "commodity" end)
        P.scanning, P.aborted = false, true
        ns.Print(string.format(L.SCAN_NO_ANSWER_FMT, P.misses, P.found, P.total))
        ns.Fire("DF_PRICES")
        return
    end
    if P.done >= P.total then
        P.scanning = false
        ns.db.scans[P.key] = time()
        local stale = P.MarkStale(P.key, P.list)
        if not P.auto then
            local msg = string.format(L.SCAN_DONE_FMT, P.found, P.total, ns.Clock(GetTime() - (P.startedAt or GetTime())))
            if stale > 0 then msg = msg .. string.format(L.SCAN_STALE_FMT, stale) end
            local spikes = #P.Spikes()
            if spikes > 0 then msg = msg .. string.format(L.SCAN_SPIKE_FMT, spikes) end
            ns.Print(msg)
        end
    end
    ns.Fire("DF_PRICES")
end

P.PROBE_WAIT = 0.5   -- 재료마다 첫 요청을 기다리는 시간(초). 답이 없으면 나머지 재료를 다 보낸 뒤 다시 묻는다
P.SECS_PER_MAT = 0.6 -- 재료 하나에 드는 시간(초, 어림): 요청 기록에서 24종에 14초. 재료 고르기 창의 "스캔 약 n초"

--- 재료 하나의 답(클라이언트가 받은 검색 결과)을 읽어 저장한다. 이번 스캔에서 아직 답을 못 받은 재료만.
local function take(id)
    if not (P.scanning and P.pending and P.pending[id]) then return end
    P.pending[id] = nil
    local rec = P.ReadCommodity(id)
    if rec then
        book(P.key)[id] = rec
        P.AddRec(P.key, id, rec)
        P.found = P.found + 1
    else
        P.empty[id] = true      -- 답은 왔는데 (내 매물 말고) 매물이 없다: 앞서 저장한 시세를 그대로 쓴다
    end
    step(true)
end

--- 고른 재료(P.ScanList)를 검색해 시세를 갱신한다(경매장이 열려 있어야 함). auto = 자동 갱신(채팅 알림 없음).
--- 재료마다 첫 요청은 P.PROBE_WAIT 초만 기다린다. 답이 없으면 줄 맨 뒤에 다시 넣어(그때는 기본 기다림) 나머지 재료를
--- 먼저 보낸다. 다시 묻기 전에 늦은 답이 오면 그것을 쓴다(아래 COMMODITY_SEARCH_RESULTS_UPDATED).
--- 고른 재료가 없으면 시작하지 않는다. @return boolean started
function P.Scan(auto)
    if P.scanning then return false end
    if not ns.AuctionHouseOpen() then
        if not auto then ns.Print(L.MSG_AH_CLOSED) end
        return false
    end
    local list = P.ScanList()
    if #list == 0 then
        if not auto then ns.Print(L.SCAN_NONE_SELECTED) end
        return false
    end
    P.scanning, P.done, P.found, P.total, P.auto = true, 0, 0, #list, auto and true or false
    P.list = list
    P.misses, P.aborted, P.asked = 0, false, 0
    P.startedAt, P.startT, P.empty, P.pending = GetTime(), time(), {}, {}
    P.key = ns.House.Key()
    P.seq = (P.seq or 0) + 1
    local seq = P.seq
    for _, m in ipairs(list) do
        local id = m.id
        P.pending[id] = true
        local function done() if P.seq == seq then take(id) end end
        ns.Queue.SearchCommodity(id, done, function()
            if P.seq ~= seq or not P.scanning or not P.pending[id] then return end
            P.asked = P.asked + 1       -- 첫 요청에 답이 없었다: 나머지를 다 보낸 뒤 다시 묻는다
            ns.Queue.SearchCommodity(id, done, function()
                if P.seq ~= seq or not (P.scanning and P.pending[id]) then return end
                P.pending[id] = nil
                step(false)
            end)
        end, { P.PROBE_WAIT })
    end
    ns.Fire("DF_PRICES")
    return true
end

-- 첫 요청에 답이 없어 넘어간 재료의 늦은 답: 요청 줄은 지금 보낸 요청의 답만 보므로 여기서 받는다. 아직 다시 묻지
-- 않았으면 다시 물을 요청은 뺀다. 지금 보낸 요청의 답이면 요청 줄이 받는다(그 콜백이 take 를 부른다).
ns.On("COMMODITY_SEARCH_RESULTS_UPDATED", function(arg)
    local id = type(arg) == "table" and arg.itemID or arg
    if type(id) ~= "number" or not (P.scanning and P.pending and P.pending[id]) then return end
    local busy = ns.Queue.busy
    if busy and busy.kind == "commodity" and busy.itemID == id then return end
    ns.Queue.Cancel(function(t) return t.kind == "commodity" and t.itemID == id end)
    take(id)
end)

--- 재료 스캔을 멈춘다(남은 검색은 보내지 않는다). 이미 받은 시세는 그대로 둔다.
function P.Stop()
    if not P.scanning then return end
    ns.Queue.Cancel(function(t) return t.kind == "commodity" end)
    P.scanning = false
    ns.Fire("DF_PRICES")
end

--- 지금 경매장의 재료 시세가 아직 새것인가(마지막 스캔이 자동 갱신 간격 안). 간격이 0 이면 늘 새것이 아니다.
function P.Fresh()
    local mins = ns.db.autoScanMinutes or 10
    local last = P.LastScan()
    return mins > 0 and last ~= nil and (time() - last) < mins * 60
end

--- 자동 갱신이 필요한가(켜져 있고, 고른 재료가 있고, 마지막 스캔이 충분히 오래됨). 경매장을 열 때 GearScan.AutoScan 이 본다.
function P.NeedsAutoScan()
    if not ns.db.autoScan or #P.ScanList() == 0 then return false end
    local last = P.LastScan()
    return not last or (time() - last) >= (ns.db.autoScanMinutes or 10) * 60
end

ns.On("AUCTION_HOUSE_CLOSED", function()
    if P.scanning then P.scanning = false ns.Fire("DF_PRICES") end
end)

-- 접속: 시세 이력을 채운다(저장된 시세, 이 캐릭터의 분해 기록에 적힌 시세는 한 번).
ns.On("PLAYER_LOGIN", function() P.SeedHistory() end)
