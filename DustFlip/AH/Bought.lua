-- DustFlip: 경매장에서 산 장비의 구매가. 가방 패널의 구매가 칸, 분해 기록의 이익, 세션 순이익·GPH 가 이 값을 쓴다.
--
-- 적는 길은 둘이다.
-- 1. 살 때: 어느 창에서 샀든(DustFlip [다음 매물 구매], 기본 창의 [즉시 구입]) C_AuctionHouse.PlaceBid 를 지켜보다가
--    AUCTION_HOUSE_PURCHASE_COMPLETED 가 오면 적는다. 즉시 구입가보다 낮은 금액(입찰)은 적지 않는다.
--    다른 창에서 산 경매가 무엇인지는 지금 열린 아이템과 최근 검색한 아이템의 검색 결과에서 찾는다.
-- 2. 우편함에서 꺼낼 때: 산 아이템은 "경매 낙찰" 우편으로 온다. 꺼낼 때(TakeInboxItem·AutoLootMailItem 후킹) 그 우편의
--    청구서(GetInboxInvoiceInfo, 종류 "buyer")에서 낸 금액을 읽어 두었다가, 가방에 새로 들어온 그 아이템에 바로 붙인다.
--    1에서 적은 같은 구매(같은 아이템·같은 1개 값, 아직 안 붙음)가 있으면 그것을 붙이고 새로 적지 않는다.
--    그래서 1이 놓친 구매(다른 애드온의 구매 창, 경매장을 닫은 뒤 끝난 구매, 이 기능을 깔기 전에 사서 우편함에 남은 것)도
--    우편함에서 꺼낼 때 잡힌다.
-- 가방 아이템에 붙이기: 산 아이템은 우편으로 와서 경매 번호로는 가방의 어느 아이템인지 알 수 없다. 그래서 아이템 ID 와
-- 이름(접미사까지: "야수의 신월 도끼")이 같은 가방 아이템 중 산 뒤에 가방에 들어온 것에 오래 산 것부터 붙인다(GUID 로
-- 기억). 가방 아이템이 처음 보인 시각은 ns.char.seen 에 둔다. 처음 가방을 읽을 때(이 기능을 처음 켬) 있던 아이템은
-- 시각 0(전부터 있던 것)으로 둔다. 그래야 우편함에 남은 구매가 전부터 있던 같은 아이템에 붙지 않는다.
--   v0.6.2 까지는 산 뒤에 들어왔는지 보지 않아서, 전에 있던 같은 아이템(구매가를 모름)에 붙고 새로 산 것이 "-"로 보였다.
-- 그 아이템을 분해하면 구매가를 분해 기록으로 옮긴다. 분해하지 않은 채 30일이 지난 구매는 지운다.
-- 이 기능을 깔기 전에 사서 이미 가방에 꺼낸 것과 다른 기기에서 산 것은 모른다(아래 추정 구매가).
-- 진단 숫자(ns.db.boughtDiag): 어느 길로 몇 건을 적었는지. 구매가가 빠졌을 때 원인을 볼 때 쓴다.
--
-- 계정 공통(v0.6.12): 구매는 모든 캐릭터가 한 목록(DustFlipDB.bought)에 적는다. 부캐로 사서 우편으로 보낸 아이템도
--   받은 캐릭터에서 구매가가 붙는다. 아이템 GUID 는 우편으로 보내도 그대로라서, 산 캐릭터의 가방에서 붙인 구매(GUID)를
--   받은 캐릭터가 그대로 찾는다(저장값으로 확인: 부캐가 산 110개 중 77개의 GUID 가 마부 캐릭터 가방에서 보였다).
--   짝 없는 구매(아직 GUID 가 없음)도 어느 캐릭터가 샀든 같은 아이템(ID·이름) 중 산 뒤에 들어온 것에 붙는다.
--   0.6.11 까지는 캐릭터마다 따로 적어서(DustFlipCharDB.bought) 다른 캐릭터가 산 아이템은 "-"였다. 캐릭터에 남은 예전
--   목록은 그 캐릭터로 접속할 때 공통 목록으로 옮긴다(Bought.Adopt). 구매마다 산 캐릭터 이름(who)을 적어 툴팁에 보인다.
-- 추정 구매가(v0.6.12): 구매 기록이 없는 아이템 중 귀속되지 않은 것(경매장에서 샀을 수 있는 것)은 구매가를 추정한다
--   (Bought.Estimate). 같은 아이템(ID)을 산 값이 있으면 그중 가장 최근 값, 없으면 지금 기대값 × 최근 산 아이템
--   (분해 기록의 실제 구매가) 200개의 구매가 합 ÷ 기대값 합. 지난 기록으로 견주면 아이템마다 오차가 같은 아이템 값은
--   4%, 비율은 15% 안팎이고, 둘을 이 순서로 쓰면 9%에 합계는 0.3% 차이였다. 화면에는 "~1.20g"처럼 앞에 ~ 를 붙인다.
local _, ns = ...

local Bought = { bids = {}, arrivals = {} }
ns.Bought = Bought

Bought.KEEP_DAYS = 30    -- 분해하지 않은 구매를 이만큼 지나면 지운다
Bought.MAX = 1000        -- 기억하는 구매 수(모든 캐릭터 합. 넘으면 오래된 것부터 지운다)
Bought.EST_N = 200       -- 추정 비율을 셀 최근 분해 기록(실제 구매가가 있는 것) 수
Bought.EST_MIN = 20      -- 그런 기록이 이보다 적으면 비율로 추정하지 않는다
Bought.SLACK = 2         -- 산 시각과 가방에 들어온 시각을 견줄 때 봐주는 시간(초)
Bought.SEEN_DAYS = 3     -- 가방에 없는 아이템이 처음 보인 시각을 기억하는 기간(은행에 넣었다 꺼내도 새로 들어온 것으로 안 봄)
Bought.ARRIVAL_WAIT = 15 -- 우편함에서 꺼낸 낙찰품이 가방에 들어오기를 기다리는 시간(초)
Bought.BID_KEEP = 300    -- 구매 완료를 기다리는 경매(PlaceBid)를 기억하는 시간(초)

--- 진단 숫자 하나를 센다(ns.db.boughtDiag).
local function diag(what)
    local db = ns.db
    if not db then return end
    local d = db.boughtDiag
    if type(d) ~= "table" then d = {} db.boughtDiag = d end
    d[what] = (d[what] or 0) + 1
end
Bought.Diag = diag

--- 저장된 구매(계정 공통, 오래된 것부터). 하나마다 { id, ilvl, name, price = 1개 값, t = 시각,
--- guid = 붙인 가방 아이템, who = 산 캐릭터 이름, mailed = 우편함에서 꺼낼 때 붙임 }.
function Bought.List()
    local l = rawget(ns.db, "bought")
    if type(l) ~= "table" then
        l = {}
        ns.db.bought = l
    end
    return l
end

--- 이 캐릭터의 이름(구매에 적어 두고 툴팁에 보인다). 모르면 nil.
function Bought.Me()
    local name = UnitName and UnitName("player")
    if type(name) == "string" and name ~= "" and not ns.Secret(name) then return name end
    return nil
end

--- 0.6.11 까지 캐릭터마다 적던 구매(DustFlipCharDB.bought)를 계정 공통 목록으로 옮긴다(접속할 때).
--- 옮긴 구매에는 이 캐릭터 이름을 붙이고, 목록을 산 시각 순(같으면 원래 순서)으로 다시 늘어놓는다.
--- @return number 옮긴 개수
function Bought.Adopt()
    local old = rawget(ns.char, "bought")
    if type(old) ~= "table" then return 0 end
    ns.char.bought = nil
    local l, me, n = Bought.List(), Bought.Me(), 0
    for _, r in ipairs(old) do
        if type(r) == "table" then
            r.who = r.who or me
            l[#l + 1] = r
            n = n + 1
        end
    end
    if n == 0 then return 0 end
    local order = {}
    for i, r in ipairs(l) do order[r] = i end
    table.sort(l, function(a, b)
        local ta, tb = a.t or 0, b.t or 0
        if ta ~= tb then return ta < tb end
        return order[a] < order[b]
    end)
    Bought.Prune()
    ns.Fire("DF_BOUGHT")
    return n
end

--- 링크 속 이름(접미사 포함). 이름이 같으면 같은 아이템으로 본다.
local function nameOf(link)
    return type(link) == "string" and link:match("|h%[(.-)%]|h") or nil
end
Bought.NameOf = nameOf

local function fits(r, id, name)
    return r.id == id and (r.name == nil or name == nil or r.name == name)
end

--- 가방 아이템이 처음 보인 시각 [guid] = time().
function Bought.Seen()
    local s = rawget(ns.char, "seen")
    if type(s) ~= "table" then
        s = {}
        ns.char.seen = s
    end
    return s
end

--- 이 가방 아이템이 이 구매 뒤에 들어왔는가. 처음 보인 시각을 모르면(GUID 가 없는 칸 등) 그렇다고 본다.
local function arrivedAfter(guid, r)
    local s = rawget(ns.char, "seen")
    local t = guid and type(s) == "table" and s[guid]
    if not t then return true end
    return t >= (r.t or 0) - Bought.SLACK
end
Bought.ArrivedAfter = arrivedAfter

--- 오래된 구매를 지운다.
function Bought.Prune()
    local l = Bought.List()
    local old = time() - Bought.KEEP_DAYS * 86400
    local keep = {}
    for _, r in ipairs(l) do
        if (r.t or 0) >= old then keep[#keep + 1] = r end
    end
    while #keep > Bought.MAX do table.remove(keep, 1) end
    if #keep ~= #l then ns.db.bought = keep end
end

--- 산 것을 적는다. b = { id, ilvl, link, total = 낸 금액, qty }
function Bought.Add(b)
    local l = Bought.List()
    local qty = math.max(1, tonumber(b.qty) or 1)
    l[#l + 1] = { id = b.id, ilvl = b.ilvl, name = nameOf(b.link), price = math.floor(b.total / qty), t = time(),
        who = Bought.Me() }
    Bought.Prune()
    ns.Fire("DF_BOUGHT")
end

--- 가방 아이템에 구매를 붙인다. index = DEQueue.Index() ([guid] = { guid, bag, slot, id, link }),
--- skip = [guid] = true 인 아이템은 빼고(방금 분해해서 전리품을 챙길 때까지 가방에 남은 것).
--- 이미 붙인 구매는 그대로 두고(다른 캐릭터가 붙여 우편으로 보낸 아이템도 GUID 가 같다), 아직 안 붙인 구매를
--- 오래된 것부터 같은 아이템(ID·이름) 중 산 뒤에 가방에 들어온 것에 가방 칸 순서대로 붙인다.
--- @return table [guid] = 구매가, table [guid] = 그 구매(산 캐릭터 이름 who 를 툴팁에 보인다)
function Bought.Assign(index, skip)
    local l, costs, recs = Bought.List(), {}, {}
    if #l == 0 then return costs, recs end
    skip = skip or {}
    local used = {}
    for _, r in ipairs(l) do
        local at = r.guid and index[r.guid]
        if at and at.id ~= r.id then
            r.guid = nil                       -- 칸 식별자("slot:…")에 다른 아이템이 왔다
        elseif at then
            used[r.guid] = true
            costs[r.guid], recs[r.guid] = r.price, r
        end
    end
    local free
    for _, r in ipairs(l) do
        if not r.guid then
            if not free then
                free = {}
                for guid, at in pairs(index) do
                    if not used[guid] and not skip[guid] then free[#free + 1] = at end
                end
                table.sort(free, function(a, b)
                    if a.bag ~= b.bag then return a.bag < b.bag end
                    return a.slot < b.slot
                end)
            end
            for i, at in ipairs(free) do
                if fits(r, at.id, nameOf(at.link)) and arrivedAfter(at.guid, r) then
                    r.guid = at.guid
                    costs[at.guid], recs[at.guid] = r.price, r
                    table.remove(free, i)
                    break
                end
            end
        end
    end
    return costs, recs
end

--- 분해한 아이템의 구매가를 꺼낸다(목록에서 지운다). 그 GUID 에 붙은 구매가 없으면 같은 아이템(ID·이름)의
--- 아직 안 붙인 구매 중 그 아이템이 가방에 들어오기 전에 산 가장 오래된 것. 산 아이템이 아니면 nil.
function Bought.Take(guid, id, link)
    local l = Bought.List()
    local pick
    if guid then
        for i, r in ipairs(l) do
            if r.guid == guid and (not id or r.id == id) then pick = i break end
        end
    end
    if not pick and id then
        local name = nameOf(link)
        for i, r in ipairs(l) do
            if not r.guid and fits(r, id, name) and arrivedAfter(guid, r) then pick = i break end
        end
    end
    if not pick then return nil end
    local r = table.remove(l, pick)
    ns.Fire("DF_BOUGHT")
    return r.price
end

------------------------------------------------------------------ 추정 구매가
--- 추정 기준. last = 아이템(ID)마다 가장 최근에 산 값(공통 구매 목록과 이 캐릭터 분해 기록의 실제 구매가),
--- ratio = 최근 산 아이템(분해 기록 중 실제 구매가와 기대값이 있는 것) EST_N 개의 구매가 합 ÷ 기대값 합(지금 가격
--- 기준). 그런 기록이 EST_MIN 개보다 적으면 ratio 는 nil. 추정한 구매가(estCost)는 기준에 넣지 않는다.
--- @return table { last = { [id] = { price, t } }, ratio, n = ratio 에 센 기록 수 }
function Bought.Basis()
    local last = {}
    local function note(id, price, t)
        if not id or type(price) ~= "number" or price <= 0 then return end
        local x = last[id]
        if not x or t > x.t then last[id] = { price = price, t = t } end
    end
    for _, r in ipairs(Bought.List()) do note(r.id, r.price, r.t or 0) end
    local cost, ev, n = 0, 0, 0
    local log = ns.Log.List()
    for i = #log, 1, -1 do
        local rec = log[i]
        if rec.id and type(rec.cost) == "number" and rec.cost > 0 then
            note(rec.id, rec.cost, rec.t or 0)
            if n < Bought.EST_N then
                local e = ns.Log.Expected(rec)
                if type(e) == "number" and e > 0 then cost, ev, n = cost + rec.cost, ev + e, n + 1 end
            end
        end
    end
    return { last = last, ratio = (n >= Bought.EST_MIN and ev > 0) and (cost / ev) or nil, n = n }
end

--- 구매 기록이 없는 가방 아이템의 추정 구매가. at = 가방 칸 정보(DEQueue.Index 의 { id, bound, … }),
--- ev = 지금 분해 기대값(동). 귀속된 아이템(경매장에서 산 것일 수 없다: 직접 얻은 것)과 기준이 없으면 nil.
--- @return number|nil 추정 구매가, string|nil 근거("item" = 같은 아이템을 산 값, "ratio" = 기대값 × 비율)
function Bought.Estimate(basis, at, ev)
    if not (basis and at and at.id) or at.bound then return nil end
    local x = basis.last[at.id]
    if x then return x.price, "item" end
    if basis.ratio and type(ev) == "number" and ev > 0 then return math.floor(ev * basis.ratio + 0.5), "ratio" end
    return nil
end

------------------------------------------------------------------ 가방에 새로 들어온 아이템
--- 가방을 새로 읽을 때마다(DEQueue.Index) 부른다: 처음 보는 아이템의 시각을 적고, 우편함에서 꺼낸 낙찰품이
--- 들어왔으면 그 구매를 붙인다. 가방에 없는 지 오래된 시각과 들어오지 않은 낙찰품은 지운다.
function Bought.Note(index)
    local seen, now = Bought.Seen(), time()
    local first = next(seen) == nil          -- 처음 읽는 가방: 지금 있는 것은 모두 전부터 있던 것(시각 0)
    local fresh = {}
    for guid, at in pairs(index) do
        if not seen[guid] and not guid:find("^slot:") then
            if first then
                seen[guid] = 0
            else
                seen[guid] = now
                fresh[#fresh + 1] = at
            end
        end
    end
    local keep = {}
    for _, a in ipairs(Bought.arrivals) do
        if GetTime() - a.at <= Bought.ARRIVAL_WAIT then keep[#keep + 1] = a else diag("mailNoArrival") end
    end
    Bought.arrivals = keep
    if #fresh > 0 and #keep > 0 then Bought.Arrive(fresh) end
    if now - (Bought.seenPruned or 0) >= 3600 then
        Bought.seenPruned = now
        local old = now - Bought.SEEN_DAYS * 86400
        for guid, t in pairs(seen) do
            if t < old and not index[guid] then seen[guid] = nil end
        end
    end
end

--- 우편함에서 꺼낸 낙찰품(Bought.arrivals)이 가방에 들어왔다: 같은 아이템(ID·이름)인 새 가방 아이템에 붙인다.
--- fresh = 이번에 처음 보인 가방 아이템들.
function Bought.Arrive(fresh)
    table.sort(fresh, function(a, b)
        if a.bag ~= b.bag then return a.bag < b.bag end
        return a.slot < b.slot
    end)
    local left = {}
    for _, a in ipairs(Bought.arrivals) do
        local hit
        for i, at in ipairs(fresh) do
            if fits(a, at.id, nameOf(at.link)) then hit = i break end
        end
        if hit then Bought.Settle(a, table.remove(fresh, hit).guid) else left[#left + 1] = a end
    end
    Bought.arrivals = left
end

--- 낙찰품 a = { id, name, price } 가 가방 아이템 guid 로 들어왔다. 살 때 적은 같은 구매(같은 1개 값)가 있으면 그것을
--- 붙이고(아직 안 붙은 것 먼저, 없으면 산 뒤에 들어오지 않은 아이템에 잘못 붙은 것: 예전 버전), 없으면 새로 적는다.
function Bought.Settle(a, guid)
    local l = Bought.List()
    for pass = 1, 2 do
        for _, r in ipairs(l) do
            if fits(r, a.id, a.name) and math.abs((r.price or 0) - a.price) <= 1
                and ((pass == 1 and not r.guid) or (pass == 2 and r.guid and not arrivedAfter(r.guid, r))) then
                r.guid, r.mailed = guid, true
                diag("mailMatched")
                ns.Fire("DF_BOUGHT")
                return r
            end
        end
    end
    local r = { id = a.id, name = a.name, price = a.price, t = time(), guid = guid, mailed = true, who = Bought.Me() }
    l[#l + 1] = r
    diag("mailAdded")
    Bought.Prune()
    ns.Fire("DF_BOUGHT")
    return r
end

------------------------------------------------------------------ 우편함에서 꺼낸 낙찰품
--- 우편 index 의 첨부 attach 를 꺼낸다(후킹: 꺼내는 함수가 불린 직후라 우편은 아직 우편함에 있다).
--- "경매 낙찰" 우편이면 낸 금액과 아이템을 기억해 두고, 가방에 들어오면 붙인다(Bought.Note).
function Bought.OnTake(index, attach)
    if type(index) ~= "number" or not GetInboxInvoiceInfo then return end
    if GetInboxText then pcall(GetInboxText, index) end       -- 청구서는 우편을 연 뒤에 읽힌다
    local ok, kind, itemName, _, bid, buyout, _, _, _, _, _, count = pcall(GetInboxInvoiceInfo, index)
    if not ok or kind ~= "buyer" then return end
    diag("mailTakes")
    local paid = (type(bid) == "number" and not ns.Secret(bid) and bid > 0) and bid or buyout
    if type(paid) ~= "number" or ns.Secret(paid) or paid <= 0 then diag("mailNoPrice") return end
    attach = tonumber(attach) or 1
    local link = GetInboxItemLink and GetInboxItemLink(index, attach)
    local id, qty
    if GetInboxItem then
        local _, itemID, _, n = GetInboxItem(index, attach)
        id, qty = itemID, n
    end
    id = tonumber(id) or ns.ItemIDFromLink(link)
    if not id then diag("mailNoItem") return end
    qty = math.max(1, tonumber(qty) or tonumber(count) or 1)
    Bought.arrivals[#Bought.arrivals + 1] = { id = id, name = nameOf(link) or itemName,
        price = math.floor(paid / qty), at = GetTime() }
end

if hooksecurefunc then
    if TakeInboxItem then pcall(hooksecurefunc, "TakeInboxItem", function(i, a) Bought.OnTake(i, a) end) end
    if AutoLootMailItem then pcall(hooksecurefunc, "AutoLootMailItem", function(i) Bought.OnTake(i, 1) end) end
end

-- 낙찰품을 기다리는 동안 가방이 바뀌면 곧 가방을 다시 읽는다(분해 큐가 먼저 '다시 읽기'로 표시한 다음).
ns.On("BAG_UPDATE_DELAYED", function()
    if #Bought.arrivals > 0 then
        C_Timer.After(0, function() if ns.DEQueue then ns.DEQueue.Index() end end)
    end
end)
-- 접속하면 곧 가방을 한 번 읽어, 그 뒤 산 것이 전에 있던 아이템에 붙지 않게 처음 보인 시각을 적어 둔다.
ns.On("PLAYER_ENTERING_WORLD", function()
    C_Timer.After(3, function() if ns.DEQueue then ns.DEQueue.Index() end end)
end)

------------------------------------------------------------------ 경매장에서 산 것 알아내기
--- 경매 정보(아이템 키·링크·즉시 구입가). 클라이언트가 모르면 지금 열린 아이템, 그다음 최근에 검색한 아이템의
--- 검색 결과에서 찾는다(다른 창에서 산 경매).
local function auctionInfo(auctionID)
    local AH = C_AuctionHouse
    if not AH then return nil end
    if AH.GetAuctionInfoByID then
        local ok, info = pcall(AH.GetAuctionInfoByID, auctionID)
        if ok and type(info) == "table" and type(info.itemKey) == "table" and info.buyoutAmount then return info end
    end
    if not (AH.GetNumItemSearchResults and AH.GetItemSearchResultInfo) then return nil end
    local keys = {}
    local cur = ns.Buy and ns.Buy.CurrentKey()
    if cur then keys[1] = cur end
    for _, k in ipairs((ns.Buy and ns.Buy.recent) or {}) do keys[#keys + 1] = k end
    for _, key in ipairs(keys) do
        local ok, n = pcall(AH.GetNumItemSearchResults, key)
        for i = 1, (ok and tonumber(n) or 0) do
            local r = AH.GetItemSearchResultInfo(key, i)
            if r and r.auctionID == auctionID then
                return { itemKey = type(r.itemKey) == "table" and r.itemKey or key, itemLink = r.itemLink,
                    buyoutAmount = r.buyoutAmount, quantity = r.quantity }
            end
        end
    end
    return nil
end

--- 이 경매의 구매 완료를 기다린다. b = { id, ilvl, link, total, qty }. DustFlip 버튼은 PlaceBid 전에 알려 준다.
--- 오래 기다린 경매(완료가 오지 않음)는 지운다.
function Bought.Expect(auctionID, b)
    local now = GetTime()
    for id, x in pairs(Bought.bids) do
        if now - (x.at or now) > Bought.BID_KEEP then Bought.bids[id] = nil end
    end
    b.at = now
    Bought.bids[auctionID] = b
end

--- C_AuctionHouse.PlaceBid 뒤(후킹): 즉시 구입이면 완료를 기다린다.
function Bought.OnBid(auctionID, amount)
    if type(auctionID) ~= "number" or type(amount) ~= "number" or ns.Secret(auctionID) or ns.Secret(amount) then return end
    if Bought.bids[auctionID] then return end
    local info = auctionInfo(auctionID)
    local buyout = info and info.buyoutAmount
    if type(buyout) ~= "number" or ns.Secret(buyout) then diag("bidNoInfo") return end   -- 우편으로 올 때 잡는다
    if amount < buyout then return end                                                   -- 입찰은 산 것이 아니다
    local key = info.itemKey
    Bought.Expect(auctionID, { id = key.itemID, ilvl = key.itemLevel, link = info.itemLink, total = amount,
        qty = info.quantity })
end

-- 후킹이 막힌 클라이언트에서도 애드온은 돈다(그때는 DustFlip 버튼으로 산 것만 적는다).
if C_AuctionHouse and C_AuctionHouse.PlaceBid and hooksecurefunc then
    pcall(hooksecurefunc, C_AuctionHouse, "PlaceBid", function(auctionID, amount) Bought.OnBid(auctionID, amount) end)
end

-- 구매 완료. 경매장을 닫은 뒤에 와도 적는다(기다리던 경매는 BID_KEEP 초 동안 기억한다).
ns.On("AUCTION_HOUSE_PURCHASE_COMPLETED", function(auctionID)
    local b = auctionID and Bought.bids[auctionID]
    if not b then
        if auctionID then diag("doneUnknown") end
        return
    end
    Bought.bids[auctionID] = nil
    diag("bought")
    Bought.Add(b)
    if ns.Stats then ns.Stats.OnPurchase(b.total) end
end)
-- 접속: 이 캐릭터에 남은 예전 구매(0.6.11 까지)를 공통 목록으로 옮기고, 오래된 구매를 지운다.
ns.On("PLAYER_LOGIN", function()
    Bought.Adopt()
    Bought.Prune()
end)
