-- DustFlip: 세션 기록 — 분해 개수, 실제로 나온 재료와 그 값, 구매가 대비 순이익, 시간당 순이익(GPH).
--
-- 분해 한 번마다 분해 기록을 하나 남기고(Disenchant/Log.lua, 날짜별로 계속 쌓인다), 세션은 그중 지금 세션의
-- 기록을 센다. 세션은 첫 분해(또는 경매장 구매) 때 시작하고, 30분 넘게 쉬었다가 다시 하면 새로 시작한다.
-- [초기화]로 직접 끊을 수도 있다(분해 기록은 남는다).
--   결과 골드 = 분해 전리품 중 재료(가루·정수·결정)의 개수 × 그 순간의 시세 × (1 - 판매 수수료). 시세는 세 가격
--               기준 모두 적어 두고 지금 기준의 값을 쓴다(v0.6.7, Disenchant/Log.lua). 그래서 가격 기준을 바꾸면
--               결과 골드·순이익·GPH 도 그 기준으로 바뀐다. 시세가 나중에 바뀌어도 그대로다.
--   구매가    = 분해한 아이템 중 경매장에서 산 것의 구매가(AH/Bought.lua). 구매 기록이 없는 거래 가능 아이템은
--               추정 구매가(v0.6.12, 분해 기록의 estCost)로 센다
--   순이익    = 산 아이템에서 나온 결과 골드 - 그 구매가. 구매가가 없는 아이템(귀속된 것: 직접 얻은 것)은 순이익에서
--               빼고 결과 골드만 센다(그 값을 모두 이익으로 치면 순이익이 부풀려진다). 산 아이템을 분해하지 않았으면
--               순이익 없음. 추정 구매가가 섞이면 화면에서 순이익·GPH 앞에 ~ 를 붙인다
--   시간      = 세션 시작부터 마지막 활동까지(쉬는 동안 GPH 가 떨어지지 않게)
--   GPH       = 순이익 ÷ 시간 (재료 시간당 = 결과 골드 전부 ÷ 시간)
--   기대값    = 분해한 아이템들의 분해 기대값 합(분해하는 순간의 시세로 계산, 지금 가격 기준의 값)
--   경매장 구매 = 이 세션에 경매장에서 산 금액 전부(아직 분해하지 않은 것도)
-- 전리품은 마력 추출이 끝난 직후 열리는 전리품 창(LOOT_READY)에서 읽는다. 채팅 문구를 해석하지 않아 언어와 상관없다.
local _, ns = ...
local Data = ns.Data

local S = {}
ns.Stats = S

S.IDLE_RESET = 30 * 60   -- 이만큼 쉬었다가 다시 하면 새 세션
S.PACE = 5               -- 분해 한 번에 걸리는 시간(초) 기본값: 시전 3초 + 전리품·버튼
S.LOOT_WAIT = 10         -- 분해가 끝난 뒤 이 시간 안에 열린 전리품 창을 분해 결과로 본다
S.EARLY_LOOT = 2         -- 분해 완료 신호보다 먼저 온 전리품도 이 시간 안이면 분해 결과로 본다(시전 3초보다 짧게)
S.DONE_KEEP = 100        -- 가방 패널의 '분해 완료'에 보이는 이번 세션 기록 수(최근 것만)

--- 새 세션. 세션 번호(id)는 캐릭터마다 1씩 늘고, 분해 기록마다 그 번호(sid)를 적는다.
local function new(now)
    local seq = (tonumber(rawget(ns.char, "sessionSeq")) or 0) + 1
    ns.char.sessionSeq = seq
    return { id = seq, start = now, last = now, spent = 0, bought = 0 }
end

--- 지금 세션(없거나 오래 쉬었으면 새로 만든다).
local function touch()
    local now = time()
    local s = ns.char.stats
    if type(s) ~= "table" or not s.start or not s.id or (s.last and now - s.last > S.IDLE_RESET) then
        s = new(now)
        ns.char.stats = s
    end
    s.last = now
    return s
end

--- 이번 세션의 분해 기록을 최근 것부터 fn(rec) 으로. fn 이 true 를 돌려주면 멈춘다.
--- 세션의 기록은 분해 기록 끝에 이어져 있다(번호가 다른 기록이 나오면 끝).
local function eachSession(fn)
    local s = ns.char.stats
    if type(s) ~= "table" or not s.id then return end
    local l = ns.Log.List()
    for i = #l, 1, -1 do
        local rec = l[i]
        if rec.sid ~= s.id or fn(rec) then return end
    end
end

--- 재료 { [id] = 개수 } 의 값(지금 시세, 판매 수수료 뺀 값). 시세가 빠진 재료가 있으면 missing.
--- @return number|nil value, boolean missing
function S.MatsValue(mats)
    if type(mats) ~= "table" then return nil, false end
    local keep, value, missing = 1 - ns.Valuation.Cut(), 0, false
    for id, qty in pairs(mats) do
        local p = ns.Prices.Get(id)
        if p then value = value + qty * p * keep else missing = true end
    end
    return math.floor(value), missing
end

--- 이번 세션에 분해한 기록(오래된 것부터, 최근 DONE_KEEP 개). 기록의 모양은 Disenchant/Log.lua.
--- mats 가 없으면 아직 전리품을 못 읽었다.
function S.Done()
    local out = {}
    eachSession(function(rec)
        out[#out + 1] = rec
        return #out >= S.DONE_KEEP
    end)
    local n = #out
    for i = 1, math.floor(n / 2) do out[i], out[n - i + 1] = out[n - i + 1], out[i] end
    return out
end

--- 전리품 창의 재료 → { [id] = 개수 }. 재료가 없으면 nil.
local function lootMats()
    if not (GetNumLootItems and GetLootSlotLink and GetLootSlotInfo) then return nil end
    local mats, got = {}, false
    for i = 1, (GetNumLootItems() or 0) do
        local id = ns.ItemIDFromLink(GetLootSlotLink(i))
        if id and Data.MATERIAL_BY_ID[id] then
            local _, _, qty = GetLootSlotInfo(i)
            mats[id] = (mats[id] or 0) + (tonumber(qty) or 1)
            got = true
        end
    end
    return got and mats or nil
end

--- 분해 1번이 끝났다(id/link/guid 는 모를 수도 있다). 경매장에서 산 아이템이면 그 구매가를 기록에 옮긴다.
--- 구매 기록이 없으면 가방 패널이 보이던 추정 구매가를 estCost 에 남긴다(귀속된 아이템과 가방 칸을 모르면 없음).
--- @return table 이 분해의 기록
function S.OnDisenchant(itemID, link, guid)
    local s = touch()
    local rec = { id = itemID, link = link, guid = guid, t = time(), sid = s.id }
    if itemID then
        local ev = ns.Valuation.Evaluate(itemID, nil, link)
        if ev and ev.value then
            rec.expected, rec.ilvl = ev.value, ev.ilvl
            -- 가격 기준마다의 기대값(지금 기준을 바꿔도 결과 골드와 같은 기준으로 견준다: Log.Expected)
            rec.ex = {}
            for _, m in ipairs(ns.Prices.METHODS) do rec.ex[m] = ns.Valuation.ValueForMethod(ev, m) end
        end
        local B = ns.Bought
        if B then
            rec.cost = B.Take(guid, itemID, link)
            if not rec.cost then
                -- 분해한 아이템은 전리품을 챙길 때까지 가방에 남아 있어 귀속 여부를 읽을 수 있다.
                local at = guid and ns.DEQueue.Index()[guid]
                rec.estCost = B.Estimate(B.Basis(), at, ev and ev.value)
            end
        end
    end
    ns.Log.Add(rec)
    local early = S.earlyLoot
    S.earlyLoot = nil
    if early and GetTime() - early.at <= S.EARLY_LOOT then
        ns.Log.SetMats(rec, early.mats)   -- 전리품 창이 먼저 열렸다
    else
        S.awaitLoot, S.awaitRec = GetTime(), rec
    end
    ns.Fire("DF_STATS")
    return rec
end

--- 경매장에서 1건 샀다(어느 창에서 샀든: AH/Bought.lua).
function S.OnPurchase(total)
    local s = touch()
    s.spent = (s.spent or 0) + (total or 0)
    s.bought = (s.bought or 0) + 1
    ns.Fire("DF_STATS")
end

--- 분해 직후 열린 전리품 창에서 재료를 센다.
--- 분해 완료 신호(UNIT_SPELLCAST_SUCCEEDED)보다 전리품 창이 먼저 오면, 재료를 잠깐 기억해 두었다가
--- 신호가 오면 그때 기록에 붙인다(S.OnDisenchant). 시전에 3초가 걸리므로 그 전에 연 다른 전리품은 섞이지 않는다.
function S.OnLoot()
    local now = GetTime()
    local mats = lootMats()
    if S.awaitLoot and now - S.awaitLoot <= S.LOOT_WAIT then
        local rec = S.awaitRec
        S.awaitLoot, S.awaitRec = nil, nil
        if mats then
            if rec then ns.Log.SetMats(rec, mats) end
            touch()
            ns.Fire("DF_STATS")
        end
        return
    end
    S.earlyLoot = mats and { at = now, mats = mats } or nil
end

ns.On("LOOT_READY", function() S.OnLoot() end)

--- 세션 요약. 세션이 없으면 nil.
--- @return table|nil { de, expected, actual, missing, cost, costCount, boughtActual, est, estCost, free, freeActual,
---                     net, gph, grossGph, spent, bought, seconds, pace, mats }
---   actual = 결과 골드 전부, costCount = 분해한 아이템 중 산 것의 수, boughtActual = 그 결과 골드, cost = 그 구매가,
---   est/estCost = 그중 추정 구매가로 센 아이템 수와 그 추정 구매가 합(cost 에 들어 있다),
---   free/freeActual = 구매가가 없는 아이템의 수와 결과 골드(순이익에서 뺀다),
---   net = boughtActual - cost, gph = 시간당 순이익(산 아이템이 없으면 둘 다 nil), grossGph = 시간당 결과 골드 전부,
---   spent/bought = 이 세션의 경매장 구매 전부(아직 분해하지 않은 것도)
function S.Summary()
    local s = ns.char.stats
    if type(s) ~= "table" or not s.start then return nil end
    local sum, mats = ns.Log.NewSum(), {}
    eachSession(function(rec)
        ns.Log.AddTo(sum, rec)
        if type(rec.mats) == "table" then
            for id, qty in pairs(rec.mats) do mats[id] = (mats[id] or 0) + qty end
        end
    end)
    local out = { de = sum.count, expected = sum.expected, actual = sum.value, missing = sum.missing,
        cost = sum.cost, costCount = sum.bought, boughtActual = sum.boughtValue, est = sum.est, estCost = sum.estCost,
        free = sum.free,
        freeActual = sum.freeValue, net = sum.profit, mats = mats, spent = s.spent or 0, bought = s.bought or 0 }
    local active = math.max(0, (s.last or s.start) - s.start)
    out.seconds = math.max(60, active + S.PACE)
    out.gph = out.net and math.floor(out.net * 3600 / out.seconds) or nil
    out.grossGph = math.floor(out.actual * 3600 / out.seconds)
    out.pace = (out.de >= 3 and active > 0) and (active / out.de) or nil
    return out
end

--- 세션을 끊는다(다음 분해부터 새 세션). 분해 기록은 남는다.
function S.Reset()
    ns.char.stats = nil
    S.awaitLoot, S.awaitRec, S.earlyLoot = nil, nil, nil
    ns.Fire("DF_STATS")
end

--- 큐를 다 분해하면: 예상 값, 걸릴 시간(초), 재료별 예상 개수, 결과 종류별 평균 확률.
--- @return table { count, value, seconds, missing, mats = { [id] = 예상 개수 }, odds = { dust, essence, shard } }
function S.Forecast()
    local idx = ns.DEQueue.Index()
    local out = { count = 0, value = 0, missing = false, mats = {}, odds = { dust = 0, essence = 0, shard = 0 } }
    for _, e in ipairs(ns.DEQueue.List()) do
        local at = idx[e.guid]
        local ev = at and ns.Valuation.Evaluate(e.id, nil, at.link or e.link)
        if ev and ev.parts then
            out.count = out.count + 1
            out.value = out.value + (ev.value or 0)
            if ev.missing then out.missing = true end
            for _, p in ipairs(ev.parts) do
                out.mats[p.id] = (out.mats[p.id] or 0) + p.chance * p.avg
                out.odds[p.kind] = (out.odds[p.kind] or 0) + p.chance
            end
        end
    end
    if out.count > 0 then
        for k, v in pairs(out.odds) do out.odds[k] = v / out.count end
    end
    local sum = S.Summary()
    out.seconds = out.count * ((sum and sum.pace) or S.PACE)
    return out
end

S.PLUS_COLOR = "|cff4dff4d"     -- 수거기로 늘어난 최대 개수(가방 패널의 수거기 버프 줄과 같은 초록)

--- 결과 하나의 개수 "1~2". 수거기 보너스가 붙는 결과(p.plus: 설정 [비전 수거기 보너스 포함]과 녹템의 가루·정수)는
--- 늘어난 최대 개수를 초록으로 "1~3"처럼(v0.6.13). 최소와 최대가 같으면 "1".
function S.QtyText(p)
    local plus = p.plus or 0
    local hi = p.max + plus
    local hiText = plus > 0 and (S.PLUS_COLOR .. hi .. "|r") or tostring(hi)
    if p.min == hi then return hiText end
    return p.min .. "~" .. hiText
end

--- 확률(0~1)을 % 앞의 숫자로: 0.05 → "5", 0.025 → "2.5"(소수 한 자리까지, ".0"은 뺀다). v0.6.15 전에는 정수로
--- 반올림해서, 템렙 56 이상 녹템의 결정 2.5%·가루 77.5%가 3%·78%로 보였을 것이다.
function S.PctText(chance)
    local tenths = math.floor((chance or 0) * 1000 + 0.5)
    if tenths % 10 == 0 then return tostring(tenths / 10) end
    return string.format("%.1f", tenths / 10)
end

--- 아이템 하나의 결과 확률을 "가루 75% (1~2) · 정수 20% (1) · 결정 5% (1)"처럼. 결과마다 앞에 그 재료의 아이콘을
--- 붙인다(어떤 가루·정수·결정인지. 재료 이름은 길어서 쓰지 않는다, v0.6.13). 아이콘을 모르면 글자만.
--- 개수는 S.QtyText(수거기 보너스면 최대 개수가 늘어 초록), 확률은 S.PctText.
function S.OddsText(ev)
    if not ev or not ev.parts then return "" end
    local L, bits = ns.L, {}
    for _, p in ipairs(ev.parts) do
        local name = (p.kind == "dust" and L.KIND_DUST)
            or ((p.kind == "essence" or p.kind == "nature") and L.KIND_ESSENCE) or L.KIND_SHARD
        bits[#bits + 1] = ns.IconTag(p.id)
            .. string.format("%s %s%% (%s)", name, S.PctText(p.chance), S.QtyText(p))
    end
    return table.concat(bits, " · ")
end
