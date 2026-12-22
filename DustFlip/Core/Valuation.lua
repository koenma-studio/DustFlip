-- DustFlip: 분해 기대값, 이익 확률, 매입 상한.
--
-- 기대값(수수료 뗀 뒤) = Σ 확률 × 평균 개수 × 재료 가격 × (1 - 판매 수수료)
-- 비전 수거기 버프가 있으면 녹템의 가루·정수는 최대 개수가 1 늘어(1~2개 → 1~3개, Data.SALVAGER_PLUS) 평균 +0.5개
-- (Data.SALVAGER_BONUS). 결정·결정체에는 없다.
-- 시세가 없는 재료는 합계에서 빼고 missing 을 켠다. 화면은 그 값에 표시를 붙여 실제보다 낮을 수 있음을 알린다.
-- 매물이 없어 지난 시세를 쓴 재료가 있으면 stale 을 켠다(AH/Prices.lua "지난 시세").
-- 급등 상한으로 낮춰 센 재료가 있으면 capped 를 켜고, 그 재료의 낮추기 전 값을 parts[i].raw 에 둔다(v0.6.13).
-- 재료 가격은 가격 기준(최저가·하위 10%·하위 20%), 녹템 보너스는 비전 수거기 설정을 따른다. 경매장·가방 패널·툴팁·
-- 분해 결과가 모두 같은 두 설정을 쓴다.
local _, ns = ...
local Data = ns.Data

local V = {}
ns.Valuation = V

-- 녹템 분해표(Data.GREEN)에서 이 분류가 쓰는 확률 열.
local SIDE = { [Data.CLASS_WEAPON] = "weapon", [Data.CLASS_ARMOR] = "armor" }

--- 분해표(Data.GREEN·BLUE·PURPLE)에서 이 템렙이 든 구간. 표에 없는 템렙이면 nil.
local function rowAt(rows, ilvl)
    for i = 1, #rows do
        local row = rows[i]
        if ilvl >= row.lo and ilvl <= row.hi then return row end
    end
end

--- 분해표에서 이 등급·분류·템렙의 결과(V.Outcomes 의 아이템과 상관없는 부분).
local function outcomes(quality, classID, ilvl)
    local side = SIDE[classID]
    ilvl = tonumber(ilvl)
    if not side or not ilvl then return nil end
    -- 템렙 5~20 파란템은 녹템과 같은 결과(Data.BLUE 의 asGreen, v0.6.21)
    if quality == 3 then
        local blue = rowAt(Data.BLUE, ilvl)
        if blue and blue.asGreen then quality = 2 end
    end
    if quality == 2 then
        local row = rowAt(Data.GREEN, ilvl)
        if not row then return nil end
        local odds, results = row[side], {}
        local function add(kind, id, pct, min, max)
            if id and pct > 0 then
                results[#results + 1] = { id = id, kind = kind, chance = pct / 100, min = min, max = max }
            end
        end
        add("dust", row.dust[1], odds[1], row.dust[2], row.dust[3])
        local essence = (side == "weapon" and row.weaponEssence) or row.essence
        add("essence", essence[1], odds[2], essence[2], essence[3])
        add("shard", row.shard, odds[3], 1, 1)
        return { band = row.hi, results = results, green = true }
    end
    local rows = (quality == 3 and Data.BLUE) or (quality == 4 and Data.PURPLE)
    local row = rows and rowAt(rows, ilvl)
    if not row then return nil end
    -- 템렙 56 이상 보라템: chance 만큼 결정체, 나머지는 alt(눈부신 큰 결정, v0.6.22)
    local chance = row.chance or 1
    local results = { { id = row.shard, kind = "shard", chance = chance, min = row.min or 1, max = row.max or 1 } }
    if row.alt and chance < 1 then
        results[2] = { id = row.alt[1], kind = "shard", chance = 1 - chance, min = row.alt[2], max = row.alt[3] }
    end
    return { band = row.hi, inferred = row.inferred or nil, results = results }
end

--- 분해하면 유연한 자연의 정수가 함께 나오는 아이템인가(v0.6.22): 하이잘 정상·지하굴의 영웅템(Data.NATURE_ITEMS)이거나,
--- 분해 기록에서 그 정수가 나온 아이템(ns.db.natureItems, V.LearnNature).
function V.NatureSource(itemID)
    if not itemID then return false end
    if Data.NATURE_ITEMS[itemID] then return true end
    local learned = ns.db.natureItems
    return type(learned) == "table" and learned[itemID] == true
end

--- 분해해서 유연한 자연의 정수가 나온 아이템을 기억한다(목록에 없던 것만). 기억한 평가 결과를 지워 다음부터 센다.
function V.LearnNature(itemID)
    if not itemID or V.NatureSource(itemID) then return end
    if type(ns.db.natureItems) ~= "table" then ns.db.natureItems = {} end
    ns.db.natureItems[itemID] = true
    ns.Fire("DF_PRICES")
end

--- 아이템을 분해하면 나오는 것.
--- @param itemID number|nil 주면 그 아이템만의 결과도 더한다: 유연한 자연의 정수(V.NatureSource, v0.6.22)
--- @return table|nil { band = 구간의 끝 템렙(맨 위 구간은 999), inferred, green(녹템 분해표를 씀),
---         nature(자연의 정수를 더함), results = { { id, kind, chance(0~1), min, max } } }
---         kind = "dust" | "essence" | "shard" | "nature" (수거기 보너스는 dust·essence 에만 붙는다).
---         결과는 가루·정수·결정 순서, 자연의 정수는 맨 끝.
function V.Outcomes(quality, classID, ilvl, itemID)
    local out = outcomes(quality, classID, ilvl)
    if out and V.NatureSource(itemID) then
        out.results[#out.results + 1] = { id = Data.EXTRA.nature, kind = "nature", chance = Data.NATURE_CHANCE,
            min = 1, max = 1 }
        out.nature = true
    end
    return out
end

--- 기대값 계산에 쓰는 판매 수수료.
function V.Cut()
    return Data.CUT[ns.db.sellHouse] or Data.CUT.faction
end

--- 분해 결과의 기대값(수수료 뗀 뒤, 동).
--- @param priceOf function(id) -> 개당 가격, 출처, 본 시각, 지난 시세인가, 기록, 낮추기 전 값 (기본: ns.Prices.Get)
--- @return number value, boolean missing, table parts, number|nil oldest, table sources, boolean stale, boolean capped
---   parts[i] = { id, kind, chance, min, max, plus(수거기로 늘어난 최대 개수, 없으면 nil), extra(수거기로 더 나오는
---   평균 개수), avg, price, source, seen, stale, raw }
function V.ValueOf(out, salvager, priceOf)
    priceOf = priceOf or ns.Prices.Get
    local gross, missing, parts, oldest, sources, stale, capped = 0, false, {}, nil, {}, false, false
    for _, r in ipairs(out.results) do
        local price, source, seen, old, _, raw = priceOf(r.id)
        local plus = (salvager and Data.SALVAGER_PLUS[r.kind]) or 0
        local extra = (salvager and Data.SALVAGER_BONUS[r.kind]) or 0
        local avg = (r.min + r.max) / 2 + extra
        if price then
            gross = gross + r.chance * avg * price
            if source then sources[source] = true end
            if seen and (not oldest or seen < oldest) then oldest = seen end
            if old then stale = true end
            if raw then capped = true end
        else
            missing = true
        end
        parts[#parts + 1] = { id = r.id, kind = r.kind, chance = r.chance, min = r.min, max = r.max,
            plus = plus > 0 and plus or nil, extra = extra, avg = avg, price = price, source = source, seen = seen,
            stale = (price and old) or nil, raw = (price and raw) or nil }
    end
    return math.floor(gross * (1 - V.Cut())), missing, parts, oldest, sources, stale, capped
end

--- 평가 결과의 기대값을 다른 가격 기준으로 센다(분해 기록이 세 기준의 기대값을 적어 둘 때). 수거기 보너스와 재료별
--- 확률·개수는 ev 의 것을 그대로 쓴다. 시세가 없는 재료는 빼고 센다(ValueOf 와 같다).
function V.ValueForMethod(ev, method)
    local gross = 0
    for _, p in ipairs(ev.parts or {}) do
        local price = ns.Prices.Get(p.id, method)
        if price then gross = gross + p.chance * p.avg * price end
    end
    return math.floor(gross * (1 - V.Cut()))
end

--- 매입 상한(구매 기준): 셋 중 가장 낮은 값. 셋 다 맞아야 [다음 매물 구매]로 산다.
---   기대값 × capRatio(상한 비율) · 기대값 - minProfit(최소 이익) · maxPrice(한 개 최대 가격, 0 = 제한 없음)
--- @return number cap, string by 상한을 정한 기준: "ratio" | "profit" | "max"
function V.CapInfo(value)
    if not value or value <= 0 then return 0, "ratio" end
    local cap, by = math.floor(value * (ns.db.capRatio or ns.DEFAULTS.capRatio)), "ratio"
    local byProfit = value - (ns.db.minProfit or 0)
    if byProfit < cap then cap, by = byProfit, "profit" end
    local maxPrice = ns.db.maxPrice or 0
    if maxPrice > 0 and maxPrice < cap then cap, by = maxPrice, "max" end
    return math.max(0, cap), by
end

--- 이 값의 경매가 구매 기준의 어느 조건에 걸리는가(여럿일 수 있다). V.CapInfo 와 같은 셈이라, 셋 다 false 면 상한
--- 이하다. value 는 기준 열의 기대값(수거기 보너스 포함 설정을 따른 ev.value)이다.
--- @return boolean ratio(상한 비율), boolean profit(최소 이익), boolean max(한 개 최대 가격)
function V.Fails(value, price)
    if not value or value <= 0 then return true, false, false end
    local ratio = price > math.floor(value * (ns.db.capRatio or ns.DEFAULTS.capRatio))
    local profit = price > value - (ns.db.minProfit or 0)
    local maxPrice = ns.db.maxPrice or 0
    return ratio, profit, maxPrice > 0 and price > maxPrice
end

--- 비전 수거기 보너스를 기대값에 넣는가(설정). 경매장 매물 목록의 줄 순서·상한(초록 가격)·[다음 매물 구매]·[넘기기]와
--- 가방 패널·툴팁의 기대값이 모두 이것을 따른다. 경매장·가방 패널의 체크 칸, 이익 열 제목, 설정 창, /df salv 가
--- 이것을 부른다.
function V.SetSalvager(v)
    ns.db.salvager = v and true or false
    ns.Fire("DF_PRICES")
end

--- 매입 상한(동).
function V.Cap(value)
    return (V.CapInfo(value))
end

--- 분류만 보고 분해할 수 있는 장비인가(무기·방어구, 속옷·휘장·낚싯대·장식 제외).
local function classOK(classID, subclassID, equipLoc)
    if classID ~= Data.CLASS_WEAPON and classID ~= Data.CLASS_ARMOR then return false, "class" end
    if equipLoc and Data.NO_DE_EQUIPLOC[equipLoc] then return false, "nodis" end
    if classID == Data.CLASS_WEAPON and subclassID == Data.FISHING_POLE_SUBCLASS then return false, "nodis" end
    if classID == Data.CLASS_ARMOR and subclassID == Data.COSMETIC_SUBCLASS then return false, "nodis" end
    return true, nil
end

--- 이 아이템을 분해할 수 있는가. 아니면 이유를 돌려준다.
--- @return boolean ok, string|nil why ("class" = 무기·방어구가 아님, "nodis" = 게임이 막음)
function V.CanDisenchant(itemID, linkOrID)
    if ns.NoDisenchant and ns.NoDisenchant(itemID) then return false, "nodis" end
    return classOK(ns.ItemClass(linkOrID or itemID))
end

--- 등급·분류·템렙을 아는 장비의 평가 결과를 만든다.
--- value 는 설정(비전 수거기 보너스 포함)을 따른 값, plain 은 수거기 없이, salv 는 수거기 버프가 있을 때의 값.
--- 수거기 보너스는 녹템 분해표 결과(고급, 템렙 5~20 희귀)에만 붙으므로 다른 등급은 셋이 같다.
local function compute(quality, classID, ilvl, itemID)
    local out = V.Outcomes(quality, classID, ilvl, itemID)
    if not out then return nil end
    local useSalv = ns.db.salvager and out.green == true
    local value, missing, parts, oldest, sources, stale, capped = V.ValueOf(out, useSalv)
    local plain, salv = value, value
    if out.green then
        local other = V.ValueOf(out, not useSalv)
        if useSalv then plain = other else salv = other end
    end
    local cap, capBy = V.CapInfo(value)
    return { quality = quality, classID = classID, ilvl = ilvl, band = out.band,
        value = value, plain = plain, salv = salv, cap = cap, capBy = capBy, missing = missing, parts = parts,
        salvager = useSalv, inferred = out.inferred, oldest = oldest, sources = sources, stale = stale,
        capped = capped or nil, nature = out.nature }
end

------------------------------------------------------------------ 기억
-- 평가 결과는 (등급, 분류, 템렙)마다 한 번만 계산하고, 시세나 설정이 바뀌면(DF_PRICES · DF_HOUSE) 지운다.
-- 경매장 매물 목록은 스캔한 줄 수천 개를 평가한다. 줄마다 재료 시세를 새로 찾으면 목록을 한 번 만드는 데
-- 수십~수백 ms가 걸려 경매장 창이 끊겼다(v0.6.1). 같은 (등급, 분류, 템렙)의 아이템은 결과 표를 함께 쓰므로
-- 받은 표를 고치면 안 된다. 설정을 바꾸는 곳은 모두 DF_PRICES 를 알린다(상한·최소 이익·최대 가격·수거기·
-- 가격 기준·판매 수수료).
V.built = {}

--- 기억한 평가 결과를 모두 지운다.
function V.Forget() V.built = {} end

local function build(quality, classID, ilvl, itemID)
    local byQ = V.built[quality]
    if not byQ then byQ = {} V.built[quality] = byQ end
    local byC = byQ[classID or 0]
    if not byC then byC = {} byQ[classID or 0] = byC end
    -- 유연한 자연의 정수가 함께 나오는 아이템은 결과가 달라 따로 기억한다(음수 칸, v0.6.22)
    local nature = V.NatureSource(itemID)
    local key = nature and -ilvl or ilvl
    local hit = byC[key]
    if hit == nil then
        hit = compute(quality, classID, ilvl, nature and itemID or nil) or false
        byC[key] = hit
    end
    return hit or nil
end

ns.On("DF_PRICES", V.Forget)
ns.On("DF_HOUSE", V.Forget)

--- 아이템 하나를 평가한다.
--- @param itemID number
--- @param ilvl number|nil  경매장 아이템 키의 템렙 등(없으면 링크·ID로 찾는다)
--- @param link string|nil
--- @return table|nil  nil = 장비가 아니거나 정보가 아직 없음.
---   { noDE = true } 또는 { quality, classID, ilvl, band, value, plain, salv, cap, capBy, missing, parts,
---     salvager, inferred, oldest(시세를 본 가장 오래된 시각), sources(쓴 시세 출처), stale(지난 시세를 쓴 재료가 있음) }
---   같은 (등급, 분류, 템렙)이면 같은 표를 돌려준다(고치지 말 것).
function V.Evaluate(itemID, ilvl, link)
    if not itemID then return nil end
    local ok, why = V.CanDisenchant(itemID, link)
    if not ok then
        if why == "nodis" then return { noDE = true } end
        return nil
    end
    local quality = ns.ItemQuality(link or itemID)
    if not quality then ns.RequestItem(itemID) return nil end
    if quality < 2 or quality > 4 then return nil end
    if not ilvl or ilvl < 1 then ilvl = ns.ItemLevel(link or itemID) end   -- 아이템 키의 템렙이 0이면 직접 찾는다
    if not ilvl or ilvl < 1 then return nil end
    return build(quality, ns.ItemClass(link or itemID), ilvl, itemID)
end

--- 등급·분류·템렙을 이미 아는 장비(경매장 [스캔]이 읽은 줄)를 평가한다. 서버에 아이템 정보를 묻지 않는다.
--- 분류는 클라이언트 자료(GetItemInfoInstant)에 있으면 그것을 따르고, 착용 부위로 분해 불가도 가린다.
--- 클라이언트 자료에 없는 아이템(포에버 추가 아이템 등)은 검색 조건의 분류를 믿는다.
function V.EvaluateKnown(itemID, quality, classID, ilvl)
    if not itemID or not quality or quality < 2 or quality > 4 then return nil end
    if ns.NoDisenchant and ns.NoDisenchant(itemID) then return { noDE = true } end
    local c, sub, loc = ns.ItemClass(itemID)
    if c ~= nil then
        local ok, why = classOK(c, sub, loc)
        if not ok then return why == "nodis" and { noDE = true } or nil end
        classID = c
    end
    ilvl = tonumber(ilvl) or 0
    if ilvl < 1 then return nil end
    return build(quality, classID, ilvl, itemID)
end

--- 등급 → 설정 키(ns.db.ahQuality, ns.db.fill).
V.QUALITY_KEY = { [2] = "green", [3] = "blue", [4] = "epic" }

--- 경매장 이득 매물·[스캔]·[다음 매물 구매]에 넣는 등급인가(경매장 패널의 고급·희귀·영웅 칸).
function V.Wanted(quality)
    local key = V.QUALITY_KEY[quality]
    local set = ns.db.ahQuality
    return key ~= nil and type(set) == "table" and set[key] == true
end

--- 종류 → 설정 키(ns.db.ahClass, v0.6.25).
V.CLASS_KEY = { [Data.CLASS_ARMOR] = "armor", [Data.CLASS_WEAPON] = "weapon" }

--- 경매장 이득 매물·[매물]·[다음 매물 구매]에 넣는 종류인가(구매 기준 창의 방어구·무기 칸, v0.6.25).
function V.WantedClass(classID)
    local key = V.CLASS_KEY[classID]
    if key == nil then return false end
    local set = ns.db.ahClass
    return type(set) ~= "table" or set[key] ~= false
end

--- 종류 칸을 바꾼다. 매물 목록을 바로 다시 만든다(스캔한 줄은 두므로 다시 켜면 지난 스캔의 줄이 돌아온다).
function V.SetWantedClass(classID, on)
    local key = V.CLASS_KEY[classID]
    if key == nil then return end
    if type(ns.db.ahClass) ~= "table" then ns.db.ahClass = { armor = true, weapon = true } end
    ns.db.ahClass[key] = on and true or false
    ns.Fire("DF_DEALS")
end

--- 매물로 찾는 템렙 범위(구매 기준 창, v0.6.25). @return number lo, number hi (hi 0 = 제한 없음)
function V.LevelRange()
    local lo = math.max(1, math.floor(tonumber(ns.db.ahMinItemLevel) or 1))
    local hi = math.max(0, math.floor(tonumber(ns.db.ahMaxItemLevel) or 0))
    return lo, hi
end

--- 템렙 범위 글자: "20~45", 위가 제한 없으면 "20+"(재료 고르기 창의 템렙 칸과 같은 꼴).
function V.LevelText()
    local lo, hi = V.LevelRange()
    if hi > 0 then return lo .. "~" .. hi end
    return lo .. "+"
end

--- 템렙이 범위 안인가. 템렙을 모르면 거르지 않는다.
function V.WantedLevel(ilvl)
    ilvl = tonumber(ilvl)
    if not ilvl then return true end
    local lo, hi = V.LevelRange()
    return ilvl >= lo and (hi == 0 or ilvl <= hi)
end

--- 매물로 찾고 사는 장비인가(평가 결과 ev): 등급(경매장 패널의 칸)·종류·템렙 범위(구매 기준 창 맨 위).
function V.WantedGear(ev)
    return ev ~= nil and V.Wanted(ev.quality) and V.WantedClass(ev.classID) and V.WantedLevel(ev.ilvl)
end

--- 녹템 구간 이름 "46-50"(템렙)과 대략적인 요구 레벨 "41-45". hi = 구간의 끝 템렙(맨 위 구간은 999 → "61+").
function V.BandLabel(hi)
    for _, row in ipairs(Data.GREEN) do
        if row.hi == hi then
            local reqLo = math.max(1, row.lo - 5)
            if hi >= 999 then return row.lo .. "+", reqLo .. "+" end
            return row.lo .. "-" .. hi, reqLo .. "-" .. (hi - 5)
        end
    end
    return tostring(hi), "?"
end

--- 녹템 구간별 기대값·상한 표(방어구, 무기). from: 이 템렙 구간부터.
--- @return table { { up = 구간의 끝 템렙, armor = {value, cap, missing}, weapon = {...} } }
function V.CapTable(from)
    local rows = {}
    for _, row in ipairs(Data.GREEN) do
        if row.hi >= (from or 1) then
            local entry = { up = row.hi }
            for side, classID in pairs({ armor = Data.CLASS_ARMOR, weapon = Data.CLASS_WEAPON }) do
                local value, missing = V.ValueOf(V.Outcomes(2, classID, row.hi), ns.db.salvager)
                entry[side] = { value = value, cap = V.Cap(value), missing = missing }
            end
            rows[#rows + 1] = entry
        end
    end
    return rows
end
