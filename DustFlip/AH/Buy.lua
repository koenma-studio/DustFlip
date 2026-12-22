-- DustFlip: 원키 매입([다음 매물 구매]과 [넘기기]).
--
-- 블리자드 규칙상 구매(C_AuctionHouse.PlaceBid)는 클릭·키 입력 안에서만 실행된다. 그래서 완전 자동 구매는 없고,
-- 버튼(또는 단축키) 한 번에 경매 1건을 산다. 누를 때 할 일은 B.Next 가 정하고, 패널은 같은 결과로 버튼 글자
-- ("구매 3.92g")와 아래 줄("다음 구매: …")을 그린다. 그래서 누르기 전에 무엇을 할지 늘 보인다.
--   buy   : 지금 아이템(패널에서 고른 매물, 또는 플레이어가 기본 창에서 직접 연 아이템 중 나중 것)에서 구매 기준 이하 중
--           가장 싼 경매를 산다.
--   load  : 그 아이템의 경매 목록을 아직 못 받았다. 받는 중이면 기다린 시간을 보이고, 답이 없어 받는 중인 검색이
--           없어지면 알아서 B.AUTO_RELOAD 번 다시 요청한다(B.Tick). 그래도 없으면 버튼이 [다시 불러오기]가 된다.
--           (v0.6.2 까지는 받는 중인 검색이 없어도 "불러오는 중…"으로 남아, 몇 분을 기다리다 눌러 봐야 했다.)
--           답은 왔는데 경매가 하나도 없으면(다 팔림) 불러오는 중이 아니라 "남은 경매 없음"으로 본다.
--   open  : 그 아이템에 기준 이하 경매가 없다(다 샀거나 기준을 넘음). 지금 자리 아래의 기준 이하 매물을 연다.
--   browse: 목록에 기준 이하 매물이 없다. 지금 자리 아래의 매물을 열어 보기만 한다(사지 않는다).
--   none  : 목록에 다른 매물이 없다.
-- 지금 자리(B.cursor): 마지막으로 연 매물의 키와 줄 순서 값(rank). 다음 매물은 목록(GearScan.Deals 의 줄 순서)에서
-- 이 자리 아래에서 찾고, 끝까지 가면 맨 위부터 다시 찾는다. 이번에 따라가며 이미 연 매물(B.walked)은 다시 열지 않는다.
-- 목록 순서(GearScan.Deals, v0.6.10): 기준 열(수거기 또는 이익)의 지금 이익이 큰 순이다. 버튼은 구매 기준에 맞는
-- 매물(초록 가격)만 알아서 열고, 그 사이의 흰 매물(기준 밖)은 건너뛴다. 몇 개를 건너뛰는지는 버튼 위 줄과 채팅에
-- 알린다(B.Next 의 skipped, B.SkippedText).
-- 지금 매물(자리의 매물)은 연 때의 값으로 자리를 지키고, 다른 매물로 옮기면 지금 값으로 다시 줄 선다. 그래서 사서 값이
-- 올라 이익이 줄어든 매물은 다음 매물로 넘어갈 때 제자리(아래)로 내려간다(v0.6.6~0.6.9 는 처음 본 값으로 줄 세워서 산
-- 매물이 맨 위에 남았다). 자리는 연 때의 값으로 정한 줄 위치라 다음 매물은 그 자리 바로 아래에서 찾는다.
-- 시세나 수거기 기준이 바뀌어 다시 줄 세우면 자리는 그 매물의 새 순서를 따른다(B.Cursor).
-- 목록에서 매물을 직접 고르면 그 매물이 새 자리가 되고 처음부터 따라간다. 그래서 스캔 중에 더 좋은 매물이
-- 위에 생기면, 그 매물을 누르면 거기서부터 다시 따라간다(패널이 "위에 n개"로 알려 준다).
-- [넘기기](B.Skip, 구매 버튼 오른쪽 클릭, 단축키): 지금 아이템을 사지 않고 자리 아래의 다음 매물을 연다(기준과 상관없이).
-- 버튼으로 산 뒤 그 아이템에 기준 이하 경매가 더 없으면 자리 아래의 다음 매물을 미리 연다. 그래서 계속 누르기만 하면
-- 목록을 따라가며 산다. 목록 끝이라 맨 위로 돌아가야 하면 미리 열지 않는다(누르면 연다).
-- 기본 경매장 창(v0.6.10): 블리자드 경매장 창의 함수(SetDisplayMode · SelectBrowseResult · RefreshSearchResults 등)는
-- 부르지 않는다. 애드온이 부르면 그 창이 쓰는 값(화면 상태 displayMode 등)이 애드온 값이 되고(오염), 그 값을 읽는
-- 블리자드 코드가 모두 오염된다: 경매장을 열 때 가방을 여는 코드(가방 칸 값까지 오염), 경매장이 열린 동안 가방
-- 아이템 오른쪽 클릭. 그래서 귀환석·야영지·침낭처럼 주문을 쓰는 가방 아이템이 "DustFlip이 지원하는 기능이
-- 차단되었습니다"(UseContainerItem)로 막혔다(v0.5~0.6.9: 매물을 고르면 기본 창에서 열었다).
-- 이제 매물을 고르면 그 아이템의 경매 목록은 요청 줄로 받고(C_AuctionHouse), 기본 창은 플레이어가 둔 화면 그대로다.
-- 받은 경매는 따로 늘어놓지 않는다(패널의 버튼 위 줄이 다음에 살 경매를 보인다). 플레이어가 기본 창에서 직접 연
-- 아이템은 블리자드가 그 화면에 아이템을 정할 때(ItemBuyFrame:SetItemKey 뒤에 따라 불리는 hooksecurefunc)를 보고
-- 지금 아이템으로 삼는다.
-- 그 사이 팔린 매물(B.Follow): 따라가며 연 매물의 경매 목록이 왔는데 살 경매가 없으면(다른 사람이 먼저 샀거나 내렸다)
-- 다음 매물을 알아서 연다. 연달아 B.FOLLOW_MAX 개까지, 목록 끝(맨 위로 돌아가야 함)에서는 멈춘다. 구매가 실패하면
-- (그 사이 팔림) 그 아이템의 경매 목록을 다시 받아 남은 것을 본다. 여는 것은 클릭 없이 되지만 사는 것은 늘 버튼으로.
-- 구매 기준(V.CapInfo): 상한 비율(기대값의 n%), 최소 이익, 한 개 최대 가격. 셋 다 맞아야 버튼이 알아서 열고 산다.
-- 패널의 [구매 기준] 창이나 /df cap · minprofit · max 로 바꾼다.
-- 직접 고른 매물(B.pinned, v0.6.8): 목록에서 누른 매물, [넘기기]로 연 매물, 기본 창에서 직접 연 매물은 플레이어가 고른
-- 것이라 구매 기준과 상관없이 지금 기준(비전 수거기 칸을 따른 기대값)보다 싼 경매, 곧 이익이 남는 경매를 산다.
-- 예산·보유 골드는 그대로 지킨다. 버튼이 알아서 연 매물([다음 매물 구매]의 열기·보기, 다 산 뒤 다음 매물, 그 사이 팔린
-- 매물 넘기기)은 구매 기준을 따른다. v0.6.7 까지는 고른 매물도 기준을 넘으면 사지 않고 다음 매물로 넘어가서, 수거기
-- 열로 이익이 남는 매물을 사려 해도 버튼이 다른 매물을 열었다.
-- 처음 값(B.base, v0.6.9): 버튼은 연 매물을 목록에 보인 값(기본 창에서 직접 연 아이템은 처음 산 값)보다 B.STEP(5%)
-- 넘게 비싼 경매에는 사지 않는다. 같은 아이템이라도 값 차이가 커서, 싼 경매를 다 사면 남은 비싼 경매는 사지 않고
-- 다음 매물로 넘어간다(직접 고른 매물이면 이유만 알리고 그 매물에 머문다). 목록에서 다시 누르면 그때 보인 값이 새
-- 처음 값이다. v0.6.8 까지는 싼 경매를 사다 보면 같은 아이템의 비싼 경매(구매 기준 이하, 직접 고른 매물이면 기대값
-- 바로 아래까지)도 버튼으로 사졌다.
-- 사려다 실패한 경매(B.Tried, v0.6.9): 실패했거나 답이 없던 구매의 경매는 그 뒤에 받은 경매 목록에 그대로 있으면 한 번
-- 더 고른다(B.TRIES). v0.6.8 까지는 한 번 보낸 경매를 접속 내내 빼서, 구매 요청이 경매장에 닿지 않았으면 가장 싼 경매를
-- 두고 그다음 경매부터 샀다(목록의 최저가도 그 경매를 빼고 셌다).
-- 경매장이 앞 요청을 처리하는 중(IsThrottledMessageSystemReady 가 아님)이면 구매를 보내지 않는다(v0.6.9). 포에버
-- 경매장은 요청을 한 번에 하나만 받아서(AH/Queue.lua) 그때 보낸 구매는 버려질 수 있다. 요청 줄을 B.HOLD 초 쉬게 하고
-- 다시 누르라고 알린다.
-- 매물 확인(v0.6.11, AH/GearScan.lua): 목록 맨 위 매물의 경매 목록을 알아서 받아 입찰만 되는 매물을 뺀다. 같은 이유로
-- 다음 누름이 구매(B.Next 가 buy)이거나 경매 목록을 받는 중(load)이면 확인 검색을 보내지 않고, 버튼을 누르거나 매물을
-- 열 때마다(B.Click · B.Select) 잠깐 쉬게 한다(GearScan.Touch).
-- 경매장 패널에서 고른 등급(고급·희귀·영웅)의 아이템만 산다.
local _, ns = ...
local AH = C_AuctionHouse
local L = ns.L

local B = { chosen = nil, fromFrame = false, heard = {}, asked = {}, askedN = {}, heardN = {}, askN = 0, recent = {},
    cursor = nil, walked = {}, follow = nil, load = nil, pinned = nil, base = nil }
ns.Buy = B

B.PENDING_WAIT = 10   -- 구매 응답을 기다리는 시간(초)
B.AUTO_RELOAD = 2     -- 지금 아이템의 경매 목록이 안 오면 알아서 다시 요청하는 횟수
B.RELOAD_GAP = 1      -- 받는 중인 검색이 없어진 뒤 다시 요청하기까지 기다리는 시간(초)
B.RECENT = 8          -- 기억하는 최근 검색 아이템 수(다른 창에서 산 경매를 찾을 때: AH/Bought.lua)
B.FOLLOW_MAX = 5      -- 그 사이 팔린 매물을 연달아 몇 개까지 알아서 넘기는가
B.FOLLOW_DELAY = 0.3  -- 경매 목록이 온 뒤 매물 목록이 고쳐지기를 기다리는 시간(초)
B.STEP = 0.05         -- 연 매물은 처음 값(목록에 보인 값, 또는 처음 산 값)보다 이만큼 넘게 비싼 경매를 사지 않는다
B.TRIES = 2           -- 한 경매에 구매를 보내는 최대 횟수(실패했는데 다시 받은 목록에 그대로 있으면 한 번 더)
B.HOLD = 2            -- 경매장이 앞 요청을 처리하는 중에 누르면 요청 줄을 쉬게 하는 시간(초)

--- 지금 아이템: 패널에서 고른 매물(B.Select), 또는 플레이어가 기본 창에서 직접 연 아이템(B.FrameOpened) 중 나중 것.
--- 기본 창은 읽지도 않는다(머리말: 기본 경매장 창).
--- @return table|nil key, boolean fromFrame(기본 창에서 직접 연 아이템인가)
function B.CurrentKey()
    return B.chosen, (B.chosen ~= nil and B.fromFrame) and true or false
end

------------------------------------------------------------------ 경매 목록 받기
-- 매물을 고르면 그 아이템의 경매 검색을 요청 줄로 보낸다(기본 창은 건드리지 않는다: 머리말). 답이 없으면(첫 검색은 자주
-- 답이 없다: AH/Queue.lua) 요청 줄이 다시 보내고, 그래도 없으면 B.Tick 이 알아서 다시 요청한다.

local function keyString(k) return ns.GearScan.KeyString(k) end

local function sameKey(a, b)
    return a ~= nil and b ~= nil and a.itemID == b.itemID and (a.itemLevel or 0) == (b.itemLevel or 0)
        and (a.itemSuffix or 0) == (b.itemSuffix or 0)
end

--- 이 아이템의 경매 목록을 요청했다(요청 줄로 보내거나 블리자드 창이 보낸 검색을 지켜본다). 요청마다 번호를 매긴다
--- (B.askN: 사려다 실패한 경매를 그 뒤에 요청한 목록으로 다시 볼 때 쓴다).
local function asked(key)
    local ks = keyString(key)
    B.askN = B.askN + 1
    B.asked[ks], B.askedN[ks] = GetTime(), B.askN
end

--- 이 아이템의 경매 목록을 요청했다고 적는다(매물 확인 검색: AH/GearScan.lua). 답이 왔는데 경매가 하나도 없을 때도
--- 답으로 알아보려고(B.Answered) 쓴다.
function B.MarkAsked(key) asked(key) end

--- 이 아이템(키 문자열)의 경매 목록을 요청한 뒤 답이 왔는가.
local function answered(ks)
    local a, h = B.asked[ks], B.heard[ks]
    return a ~= nil and h ~= nil and h >= a
end

--- 이 아이템의 경매 목록을 요청한 뒤 답이 왔는가(경매가 하나도 없어도 답은 온다).
function B.Answered(key)
    if type(key) ~= "table" then return false end
    return answered(keyString(key))
end

--- 이 경매를 지금은 고르지 않는가: 구매 응답을 기다리는 경매, 산 경매, 구매를 B.TRIES 번 보낸 경매. 실패했거나 답이
--- 없던 경매는 그 뒤에 요청한 경매 목록이 올 때까지(클라이언트가 들고 있는 목록에는 팔린 경매가 남아 있을 수 있다).
--- 새 목록에 그대로 있으면 구매 요청이 경매장에 닿지 않은 것이라 다시 고른다. 요청·답은 번호로 본다(B.heardN:
--- 답이 왔을 때 그 아이템의 마지막 요청 번호).
function B.Tried(auctionID)
    local a = auctionID and ns.session.attempted[auctionID]
    if not a then return false end
    if type(a) ~= "table" or a.done or ns.session.pending[auctionID] or (a.n or 1) >= B.TRIES then return true end
    return (B.heardN[a.ks] or 0) <= (a.ask or 0)
end

--- 이 아이템의 경매 목록이 있는가(받았거나, 답이 왔는데 비었음).
function B.HasList(key)
    return (AH.HasSearchResults and AH.HasSearchResults(key)) or B.Answered(key)
end

--- 이 아이템의 경매 검색을 요청 줄로 보낸다(C_AuctionHouse.SendSearchQuery, 가격 순).
function B.Search(key)
    asked(key)
    ns.Queue.SearchItem(key, function() ns.Fire("DF_BUY") end)
end

--- 플레이어가 기본 창에서 아이템을 열었다(블리자드 ItemBuyFrame:SetItemKey 뒤에 따라 불린다. DustFlip 은 이 함수를
--- 부르지 않으니 늘 플레이어가 연 것이다). 그 아이템이 지금 아이템이 되고, 직접 고른 매물로 본다(구매 기준 대신
--- 기대값으로 산다). 목록에 있는 매물이면 그 줄이 새 자리가 된다(B.Cursor). 처음 값은 처음 산 값이다(B.Click).
function B.FrameOpened(itemKey)
    if type(itemKey) ~= "table" or not itemKey.itemID then return end
    if not sameKey(B.chosen, itemKey) then B.follow = nil end
    B.chosen, B.fromFrame = itemKey, true
    B.pinned = keyString(itemKey)
    ns.Fire("DF_BUY")
end

--- 기본 창의 아이템 구매 화면을 지켜본다(한 번만). 경매장 UI 는 처음 열 때 불러오므로 경매장을 열 때마다 본다.
--- hooksecurefunc 는 블리자드 함수가 끝난 뒤에 따라 불려서 블리자드 코드를 오염시키지 않는다.
function B.HookFrame()
    local ahf = AuctionHouseFrame
    local ibf = type(ahf) == "table" and rawget(ahf, "ItemBuyFrame") or nil
    if not (hooksecurefunc and type(ibf) == "table" and type(ibf.SetItemKey) == "function") then return false end
    if B.hookedFrame == ibf then return true end
    hooksecurefunc(ibf, "SetItemKey", function(_, itemKey) B.FrameOpened(itemKey) end)
    B.hookedFrame = ibf
    return true
end

--- 아이템 키의 분해 평가. 매물 목록과 같은 값을 쓰도록 [스캔]이 읽은 줄이면 그 등급·종류로 평가한다
--- (아이템 정보를 서버에서 아직 못 받았어도 된다). 아니면 링크로 평가한다.
local function evalKey(itemKey, link)
    local V = ns.Valuation
    local row = ns.GearScan.rows[keyString(itemKey)]
    if row and row.quality then
        local ev = V.EvaluateKnown(itemKey.itemID, row.quality, row.classID, itemKey.itemLevel)
        if ev then return ev end
    end
    return V.Evaluate(itemKey.itemID, itemKey.itemLevel, link)
end

--- 한 개 값이 이 이하면 산다: 구매 기준의 상한, 직접 고른 매물(pinned)이면 기대값보다 1동이라도 싼 값(이익이 남음).
function B.Limit(ev, pinned)
    if pinned then return ev.value - 1 end
    return ev.cap
end

--- 경매 한 건을 버튼이 사는가. maxEach = 처음 값의 1 + B.STEP 배(없으면 nil), memo = 아이템 키별 평가 기억.
--- @return string state "ok"(산다) | "cap"(살 값 B.Limit 를 넘음) | "step"(처음 값보다 B.STEP 넘게 비쌈)
---   | "own"(내 경매) | "tried"(응답을 기다리거나 이미 산 경매: B.Tried) | "bid"(즉시 구매가 없음)
---   | "skip"(분해 평가가 없거나 고르지 않은 등급)
--- @return number|nil each 한 개 값, table|nil ev 평가("ok" · "cap" · "step" 일 때)
local function judge(r, itemKey, pinned, maxEach, memo)
    if not (r and r.auctionID) then return "skip" end
    if not (r.buyoutAmount and r.buyoutAmount > 0) then return "bid" end
    local each = math.floor(r.buyoutAmount / (r.quantity or 1))
    if r.containsOwnerItem then return "own", each end
    if B.Tried(r.auctionID) then return "tried", each end
    local rkey = r.itemKey or itemKey
    local ks = keyString(rkey)
    local ev = memo[ks]
    if ev == nil then
        ev = evalKey(rkey, r.itemLink) or false
        memo[ks] = ev
    end
    if not (ev and ev.value and not ev.noDE and not ev.missing and ns.Valuation.WantedGear(ev)) then
        return "skip", each
    end
    if each > B.Limit(ev, pinned) then return "cap", each, ev end
    if maxEach and each > maxEach then return "step", each, ev end
    return "ok", each, ev
end

--- 클라이언트가 들고 있는 검색 결과에서 살 값(B.Limit) 이하의 가장 싼 경매를 고른다(내 경매, 응답을 기다리거나 이미
--- 산 경매는 뺀다: B.Tried). pinned = 직접 고른 매물(구매 기준 대신 기대값으로 본다). base = 처음 값(B.BaseOf):
--- 주면 그 값의 1 + B.STEP 배보다 비싼 경매는 사지 않는다.
--- @return table|nil plan { auctionID, total, each, qty, ev, link, itemID, itemKey, count(살 경매 수), pinned }
--- @return string|nil why ("notarget" | "nosearch" | "none")
--- @return table|nil info  plan 이 없을 때: { cheapest(살 수 있는 가장 싼 값), ev, listed(살 수 있는 경매 수),
---   base(가장 싼 경매가 살 값 이하인데 처음 값보다 너무 비싸서 안 산다면 그 처음 값) }
function B.Plan(itemKey, pinned, base)
    if not itemKey then return nil, "notarget" end
    if not (AH.HasSearchResults and AH.HasSearchResults(itemKey)) then
        if B.Answered(itemKey) then return nil, "none", { listed = 0 } end   -- 답은 왔는데 경매가 없다(다 팔림)
        return nil, "nosearch"
    end
    local maxEach = base and math.floor(base * (1 + B.STEP))
    local best, cheapest, cheapEv, under, listed, memo = nil, nil, nil, 0, 0, {}
    for i = 1, (AH.GetNumItemSearchResults(itemKey) or 0) do
        local r = AH.GetItemSearchResultInfo(itemKey, i)
        local state, each, ev = judge(r, itemKey, pinned, maxEach, memo)
        if ev then
            listed = listed + 1
            if not cheapest or each < cheapest then cheapest, cheapEv = each, ev end
            if state == "ok" then
                under = under + 1
                if not best or each < best.each then
                    local rkey = r.itemKey or itemKey
                    best = { auctionID = r.auctionID, total = r.buyoutAmount, each = each, qty = r.quantity or 1,
                        ev = ev, link = r.itemLink, itemID = rkey.itemID, itemKey = rkey }
                end
            end
        end
    end
    if not best then
        local stepped = maxEach and cheapest and cheapest > maxEach and cheapest <= B.Limit(cheapEv, pinned)
        return nil, "none", { cheapest = cheapest, ev = cheapEv, listed = listed, base = stepped and base or nil }
    end
    best.count, best.pinned = under, pinned and true or false
    return best
end

--- 구매 기준 이하(목록의 초록 가격)인 매물인가: [다음 매물 구매]로 사는 매물.
function B.Buyable(d) return d.price <= d.ev.cap end

--- 목록 순서(GearScan.Before: 기본은 rank 큰 순, 같으면 키 순. 열 제목으로 템렙·가격·이름 순도)에서 d 가 자리 cur
--- 보다 아래인가. 자리가 없으면 모두 아래다.
local function below(d, cur)
    if not cur then return true end
    return ns.GearScan.Before(cur, d)
end

--- 자리 cur 아래에서 조건(want, 없으면 아무 매물)에 맞는, 이번에 아직 안 연 첫 매물. 아래에 없으면 맨 위부터
--- (wrapped = true, 이미 연 매물도 다시 본다). skip: 지금 아이템의 키 문자열(건너뜀).
--- @return table|nil deal, boolean wrapped
function B.After(deals, cur, skip, want)
    local walked = B.walked
    for _, d in ipairs(deals) do
        if d.ks ~= skip and not walked[d.ks] and below(d, cur) and (not want or want(d)) then return d, false end
    end
    for _, d in ipairs(deals) do
        if d.ks ~= skip and (not want or want(d)) then return d, cur ~= nil end
    end
    return nil, false
end

--- 지금 자리 { ks, rank, price(연 때의 값) }. 지금 아이템이 목록에 있고 자리와 다르면(기본 창에서 직접 열었다)
--- 그 매물이 새 자리가 된다(목록에서 고른 것과 같다: 처음부터 따라간다). 자리의 매물은 연 때의 값으로 줄 선다
--- (GearScan.Deals). 그 매물이 목록에 있으면 지금 줄 순서를 따르고(시세나 수거기 기준이 바뀌어 다시 줄 세웠을 때),
--- 목록에서 빠졌으면(다 팔림) 연 때의 순서 값을 그대로 쓴다.
--- @return table|nil cur, boolean moved(자리를 옮겼다: 앞 매물이 지금 값으로 다시 줄 서므로 목록을 다시 받아야 한다)
function B.Cursor(deals, ks)
    local cur, moved = B.cursor, false
    if ks and (not cur or cur.ks ~= ks) then
        for _, d in ipairs(deals) do
            if d.ks == ks then
                cur = ns.GearScan.Place(d)
                B.cursor, B.walked, moved = cur, { [ks] = true }, true
                ns.Fire("DF_DEALS")
                break
            end
        end
    end
    if cur and not moved then
        for _, d in ipairs(deals) do
            if d.ks == cur.ks then
                cur.rank, cur.at, cur.ilvl, cur.name = d.rank, d.at, d.ilvl, d.name   -- 연 때의 값(price)은 그대로
                break
            end
        end
    end
    return cur, moved
end

--- 자리보다 위에 있는, 아직 안 연 기준 이하 매물 수(스캔 중에 새로 생긴 더 좋은 매물 등). 지금 아이템은 세지 않는다.
local function countAbove(deals, cur, skip)
    if not cur then return 0 end
    local n = 0
    for _, d in ipairs(deals) do
        if d.ks ~= skip and d.ks ~= cur.ks and not B.walked[d.ks] and not below(d, cur) and B.Buyable(d) then
            n = n + 1
        end
    end
    return n
end

--- 자리 cur 아래에서 deal(버튼이 열 매물)까지 사이에 있는, 구매 기준 밖이라 버튼이 건너뛰는 매물 수(목록의 흰 가격).
--- 지금 아이템(skip)은 세지 않는다.
local function countSkipped(deals, cur, deal, skip)
    local n = 0
    for _, d in ipairs(deals) do
        if d == deal then break end
        if d.ks ~= skip and (not cur or d.ks ~= cur.ks) and below(d, cur) and not B.Buyable(d) then n = n + 1 end
    end
    return n
end

--- " (그 사이 구매 기준 밖 n개는 건너뜀)": 버튼이 다음 매물을 열 때 건너뛰는 흰 매물 수. 없으면 빈 글.
function B.SkippedText(n)
    if not n or n <= 0 then return "" end
    return " " .. string.format(L.BUY_SKIPPED_FMT, n)
end

--- 이 아이템이 직접 고른 매물인가(구매 기준 대신 기대값으로 산다).
function B.IsPinned(key)
    return key ~= nil and B.pinned ~= nil and B.pinned == keyString(key)
end

--- 이 아이템의 처음 값(B.base): 연 매물이면 열 때 목록에 보인 값, 기본 창에서 직접 연 아이템이면 처음 산 값. 열 때
--- 한 번 정하고 내리지 않는다(더 싼 경매를 먼저 사도 목록에 보인 값까지는 산다). 버튼은 이 값의 1 + B.STEP 배보다
--- 비싼 경매를 사지 않는다. 다른 아이템이거나 아직 없으면 nil.
function B.BaseOf(key)
    local b = B.base
    if key and b and b.ks == keyString(key) then return b.each end
    return nil
end

--- 다음에 누르면 할 일. 패널(버튼 글자·아래 줄·목록 표시)과 B.Click 이 같은 결과를 쓴다.
--- @return table { kind = "buy"|"load"|"open"|"browse"|"none", key = 지금 아이템 키, plan, deal(열 매물),
---   wrapped(목록 끝이라 맨 위로 돌아감), info(지금 아이템을 안 사는 이유), above(자리 위의 기준 이하 매물 수),
---   skipped(open 일 때 자리와 열 매물 사이의 기준 밖 매물 수: 버튼이 건너뜀, 목록 끝을 넘으면 0),
---   empty(목록이 비었음), wait(load 일 때 B.LoadState), pinned(지금 아이템이 직접 고른 매물) }
function B.Next()
    local key = B.CurrentKey()
    local ks = key and keyString(key)
    local deals = ns.GearScan.Deals()
    local cur, moved = B.Cursor(deals, ks)
    if moved then deals = ns.GearScan.Deals() end
    local above = countAbove(deals, cur, ks)
    local pinned = B.IsPinned(key)
    local info
    if key then
        local plan, why, more = B.Plan(key, pinned, B.BaseOf(key))
        if plan then return { kind = "buy", key = key, plan = plan, above = above, pinned = pinned } end
        if why == "nosearch" then
            return { kind = "load", key = key, above = above, wait = B.LoadState(key), pinned = pinned }
        end
        info = more
    end
    local deal, wrapped = B.After(deals, cur, ks, B.Buyable)
    if deal then
        return { kind = "open", key = key, deal = deal, wrapped = wrapped, info = info, above = above, pinned = pinned,
            skipped = wrapped and 0 or countSkipped(deals, cur, deal, ks) }
    end
    deal, wrapped = B.After(deals, cur, ks)
    if deal then
        return { kind = "browse", key = key, deal = deal, wrapped = wrapped, info = info, above = above, pinned = pinned }
    end
    return { kind = "none", key = key, info = info, above = 0, empty = #deals == 0, pinned = pinned }
end

--- [넘기기]가 열 매물: 지금 자리 아래의 다음 매물(구매 기준과 상관없이). 끝이면 맨 위부터.
--- @return table|nil deal, boolean wrapped
function B.SkipTarget()
    local key = B.CurrentKey()
    local ks = key and keyString(key)
    local deals = ns.GearScan.Deals()
    local cur, moved = B.Cursor(deals, ks)
    if moved then deals = ns.GearScan.Deals() end
    return B.After(deals, cur, ks)
end

--- 매물을 연다: 그 아이템을 구매 대상으로 두고 경매 목록을 요청 줄로 받는다(기본 창은 그대로). 그 매물이 지금 자리가
--- 되고, 앞 매물은 지금 값으로 다시 줄 선다(GearScan.Deals).
--- fresh: 처음부터 따라간다(목록에서 직접 골랐거나, 목록 끝에서 맨 위로 돌아왔다). 이번에 연 매물 기록을 지운다.
--- follow: 숫자면 그 사이 팔렸을 때 다음 매물로 넘어간다(B.Follow, 숫자 = 지금까지 연달아 넘긴 수). nil 이면 그대로 둔다.
--- pin: 플레이어가 고른 매물(목록에서 누름, [넘기기])이라 구매 기준과 상관없이 이익이 남는 경매를 산다. 버튼이 알아서
--- 여는 매물은 pin 없이 연다(앞서 고른 매물 표시도 지운다).
--- 지금 목록에 보이는 값이 처음 값이 된다(B.base: 그보다 B.STEP 넘게 비싼 경매는 사지 않는다).
function B.Select(deal, fresh, follow, pin)
    ns.GearScan.Touch()                  -- 매물을 여는 동안 매물 확인은 쉰다
    if fresh then B.walked = {} end
    B.walked[deal.ks] = true
    B.cursor = ns.GearScan.Place(deal)
    B.base = { ks = deal.ks, each = deal.price }
    B.pinned = pin and deal.ks or nil
    -- 검색의 답이 바로 올 수도 있어서 보내기 전에 정한다.
    B.follow = follow and { ks = deal.ks, chain = follow } or nil
    B.chosen, B.fromFrame = deal.key, false
    B.Search(deal.key)
    ns.Fire("DF_DEALS")
    ns.Fire("DF_BUY")
end

--- 목록에서 매물을 골랐다: 직접 고른 매물이라 구매 기준과 상관없이 이익이 남는 경매를 산다. 그 매물부터 처음부터
--- 따라가고, 그 사이 다 팔렸으면(이익이 남는 경매가 없으면) 다음 매물로 넘어간다.
function B.Pick(deal)
    B.Select(deal, true, 0, true)
end

--- 이 아이템의 검색이 요청 줄에 있는가(보냈거나 기다리는 중).
local function queued(key)
    local Q = ns.Queue
    local function same(t) return t and t.kind == "item" and sameKey(t.itemKey, key) end
    if same(Q.busy) then return true end
    for _, t in ipairs(Q.list) do
        if same(t) then return true end
    end
    return false
end

local loading = queued

--- 경매 목록을 기다리는 지금 아이템의 상태: { secs = 기다린 초, tries = 알아서 다시 요청한 수,
--- stuck = 받는 중인 검색이 없고 더는 알아서 요청하지 않음(누르면 다시 요청) }.
function B.LoadState(key)
    local ld = B.load
    if not (key and ld and ld.ks == keyString(key)) then return { secs = 0, tries = 0, stuck = false } end
    return { secs = math.max(0, math.floor(GetTime() - ld.since)), tries = ld.auto,
        stuck = ld.auto >= B.AUTO_RELOAD and not loading(key) }
end

--- 1초마다(경매장이 열려 있는 동안): 지금 아이템의 경매 목록을 기다리는 중이면 기다린 시간을 고치고,
--- 받는 중인 검색이 없어졌으면(답이 없어 포기, 받은 목록이 지워짐 등) 알아서 다시 요청한다.
function B.Tick()
    if not ns.AuctionHouseOpen() then return end
    local key = B.CurrentKey()
    if not key or B.HasList(key) then
        if B.load then
            B.load = nil
            ns.Fire("DF_BUY")
        end
        return
    end
    local ks, now = keyString(key), GetTime()
    local ld = B.load
    if not (ld and ld.ks == ks) then
        ld = { ks = ks, since = now, auto = 0 }
        B.load = ld
    end
    if loading(key) then
        ld.idle = nil
    else
        ld.idle = ld.idle or now
        if ld.auto < B.AUTO_RELOAD and now - ld.idle >= B.RELOAD_GAP then
            ld.auto, ld.idle = ld.auto + 1, nil
            B.Search(key)
        end
    end
    ns.Fire("DF_BUY")
end

local function pendingCount()
    local n = 0
    for _ in pairs(ns.session.pending) do n = n + 1 end
    return n
end

------------------------------------------------------------------ 예산
-- 기본(gold): 예산 = 가진 골드. 경매장을 열 때마다 새로 보고, 사용 금액도 그때 0부터 센다.
-- 고정(fixed): /df budget 300 처럼 정한 금액. 경매장을 열 때마다 그 금액까지 쓸 수 있다.
-- 어느 쪽이든 가진 골드보다 비싼 매물은 사지 않는다(게임도 막지만, 오류 대신 이유를 알려 준다).

--- 지금 가진 골드(동). 알 수 없으면 nil.
function B.Money()
    local m = GetMoney and GetMoney()
    if type(m) ~= "number" or ns.Secret(m) then return nil end
    return m
end

--- 고정 예산을 쓰는가.
function B.FixedBudget()
    return ns.db.budgetMode == "fixed" and (ns.db.sessionBudget or 0) > 0
end

--- 예산 설명(명령어 응답용): "가진 골드(지금 1234.56g)" 또는 "300.00g".
function B.BudgetText()
    if B.FixedBudget() then return ns.Gold(ns.db.sessionBudget) end
    return string.format(L.BUDGET_GOLD_FMT, ns.Gold(B.Money() or 0))
end

--- 이 금액을 쓰면 예산을 넘는가. 넘으면 알림 글자, 아니면 nil.
function B.OverBudget(amount)
    if B.FixedBudget() and ns.session.spent + amount > ns.db.sessionBudget then
        return L.BUY_BUDGET_REACHED
    end
    local money = B.Money()
    if money and amount > money then return string.format(L.BUY_NO_GOLD_FMT, ns.Money(amount)) end
    return nil
end

--- 상한 비율(%).
function B.CapPercent()
    return math.floor((ns.db.capRatio or ns.DEFAULTS.capRatio) * 100 + 0.5)
end

--- 한 개 최대 가격 글자: "10.00g" 또는 "제한 없음".
function B.MaxPriceText()
    local m = ns.db.maxPrice or 0
    return m > 0 and ns.Gold(m) or L.RULES_NO_LIMIT
end

--- 구매 기준 요약: "상한 기대값의 85% · 최소 이익 0.00g · 한 개 최대 10.00g · 수거기 열 기준". 상한 비율과 최소
--- 이익은 기준 열(비전 수거기 보너스 포함 설정)의 기대값으로 센다. 찾을 장비가 기본과 다르면 다음 줄에 B.FindText.
function B.RulesText()
    local text = string.format(L.RULES_SUMMARY_FMT, B.CapPercent(), ns.Gold(ns.db.minProfit or 0), B.MaxPriceText())
        .. (ns.db.salvager and L.RULES_BASIS_SALV or L.RULES_BASIS_PLAIN)
    local find = B.FindText()
    if find then text = text .. "\n" .. find end
    return text
end

--- 구매 기준 창 맨 위(찾을 장비, v0.6.25)가 기본과 다르면 그 요약: "방어구만 · 템렙 20~45 · 기준 밖 숨김". 기본이면 nil.
function B.FindText()
    local V, Data, parts = ns.Valuation, ns.Data, {}
    local armor, weapon = V.WantedClass(Data.CLASS_ARMOR), V.WantedClass(Data.CLASS_WEAPON)
    if not (armor or weapon) then
        parts[#parts + 1] = L.RULES_NO_CLASS
    elseif not (armor and weapon) then
        parts[#parts + 1] = string.format(L.RULES_ONLY_FMT, armor and L.GEAR_ARMOR or L.GEAR_WEAPON)
    end
    local lo, hi = V.LevelRange()
    if lo > 1 or hi > 0 then parts[#parts + 1] = L.COL_ILVL .. " " .. V.LevelText() end
    if ns.db.hideOverCap then parts[#parts + 1] = L.RULES_HIDDEN end
    if #parts == 0 then return nil end
    return table.concat(parts, " · ")
end

--- 이 평가의 상한을 정한 기준 글자: "기대값의 85%" · "이익 0.50g 이상" · "한 개 최대 10.00g". 수거기 보너스를 넣은
--- 기대값이면(ev.salvager: 설정이 켜져 있고 고급 아이템) "수거기 기대값의 85%" · "수거기 이익 0.50g 이상".
function B.CapWhy(ev)
    local by, salv = ev and ev.capBy, ev and ev.salvager
    if by == "profit" then
        return string.format(salv and L.CAP_BY_PROFIT_SALV_FMT or L.CAP_BY_PROFIT_FMT, ns.Gold(ns.db.minProfit or 0))
    end
    if by == "max" then return string.format(L.CAP_BY_MAX_FMT, B.MaxPriceText()) end
    return string.format(salv and L.CAP_BY_RATIO_SALV_FMT or L.CAP_BY_RATIO_FMT, B.CapPercent())
end

--- 지금 아이템을 왜 안 사는지: "X: 최저 3.92g > 상한 3.40g(기대값의 85%)", 직접 고른 매물이면
--- "X: 최저 4.10g ≥ 기대값 4.00g(이익이 남지 않음)", 처음 값보다 많이 비싸면 "X: 최저 5.00g, 처음 값 4.49g보다
--- 5% 넘게 비쌈(…)", 또는 "X: 남은 경매가 없습니다". 지금 아이템이 없거나 이유를 모르면 nil.
function B.Reason(nx)
    local info = nx.info
    if not (nx.key and info) then return nil end
    local name = ns.ItemKeyName(nx.key)
    if info.cheapest and info.base then
        return string.format(L.BUY_REASON_STEP_FMT, name, ns.Gold(info.cheapest), ns.Gold(info.base),
            math.floor(B.STEP * 100 + 0.5))
    end
    if info.cheapest and info.ev then
        if nx.pinned then
            return string.format(L.BUY_REASON_LOSS_FMT, name, ns.Gold(info.cheapest), ns.Gold(info.ev.value))
        end
        return string.format(L.BUY_REASON_OVER_FMT, name, ns.Gold(info.cheapest), ns.GoldDown(info.ev.cap),
            B.CapWhy(info.ev))
    end
    return string.format(L.BUY_REASON_EMPTY_FMT, name)
end

--- 목록에 다른 매물이 없을 때의 설명.
function B.NoneText(nx)
    if nx.empty then return L.BUY_NONE_EMPTY end
    local reason = B.Reason(nx)
    return reason and (reason .. "\n" .. L.BUY_NONE_LAST) or L.BUY_NONE_LAST
end

--- 경매장이 요청을 받을 수 있는가(앞 요청의 답을 기다리는 중이 아님). '준비 안 됨'이 Queue.READY_MAX 초 넘게
--- 이어지면 준비 알림을 놓친 것으로 보고 보낸다(요청 줄과 같다).
function B.CanSend()
    if not AH.IsThrottledMessageSystemReady or AH.IsThrottledMessageSystemReady() then
        B.unready = nil
        return true
    end
    local now = GetTime()
    B.unready = B.unready or now
    return now - B.unready >= ns.Queue.READY_MAX
end

--- 버튼 클릭(하드웨어 입력) 안에서 불린다. B.Next 가 정한 일을 한다: 1건 사기, 목록 다시 받기, 다음 매물 열기.
function B.Click()
    if not ns.AuctionHouseOpen() then ns.Print(L.MSG_AH_CLOSED) return end
    ns.GearScan.Touch()                  -- 버튼을 누르는 동안 매물 확인은 쉰다
    if pendingCount() > 0 then ns.Notice(L.BUY_PENDING) return end
    local nx = B.Next()
    if nx.kind == "load" then
        if loading(nx.key) then
            ns.Notice(string.format(L.BUY_SEARCHING_FMT, nx.wait and nx.wait.secs or 0))
        else
            -- 받는 중인 검색이 없다: 다시 요청하고, 또 안 오면 다시 알아서 요청하게 센 것을 지운다.
            B.Search(nx.key)
            B.load = { ks = keyString(nx.key), since = GetTime(), auto = 0 }
            ns.Notice(L.BUY_RELOADING)
        end
    elseif nx.kind == "open" or nx.kind == "browse" then
        B.Select(nx.deal, nx.wrapped, nx.kind == "open" and 0 or nil)
        local fmt = nx.kind == "browse" and L.BUY_VIEWING_FMT or L.BUY_OPENING_FMT
        ns.Print(string.format(fmt, ns.ItemKeyName(nx.deal.key), ns.Gold(nx.deal.price)))
    elseif nx.kind == "none" then
        ns.Notice(B.NoneText(nx))
    else
        local plan = nx.plan
        local over = B.OverBudget(plan.total)
        if over then
            ns.Print(over)
            return
        end
        if not B.CanSend() then
            -- 앞 요청(검색)의 답을 기다리는 중이라 지금 보내면 버려질 수 있다. 요청 줄을 쉬게 해 다음 누름이 가게 한다.
            ns.Queue.Hold(B.HOLD)
            ns.Notice(L.BUY_BUSY)
            return
        end
        local ks = keyString(nx.key)
        local a = ns.session.attempted[plan.auctionID]
        ns.session.attempted[plan.auctionID] = { ks = ks, ask = B.askN, total = plan.total,
            n = (type(a) == "table" and a.n or 0) + 1 }
        ns.session.pending[plan.auctionID] = plan.total
        B.boughtKs = ks                      -- 산 뒤 다음 매물로 넘어갈지는 이 아이템에 그대로 있을 때만 본다
        -- 처음 값이 없으면(기본 창에서 직접 연 아이템) 처음 산 값: 이어 살 때 이 값보다 B.STEP 넘게 비싼 경매는 사지 않는다.
        if not (B.base and B.base.ks == ks) then B.base = { ks = ks, each = plan.each } end
        -- 구매가 기록(AH/Bought.lua)에 무엇을 사는지 미리 알린다(기본 창에서 산 것은 PlaceBid 후킹으로 안다).
        ns.Bought.Expect(plan.auctionID, { id = plan.itemID, ilvl = plan.itemKey and plan.itemKey.itemLevel,
            link = plan.link, total = plan.total, qty = plan.qty })
        AH.PlaceBid(plan.auctionID, plan.total)
        ns.Print(string.format(L.BUY_SENT_FMT, plan.link or ns.ItemName(plan.itemID), ns.Money(plan.total)))
        local id = plan.auctionID
        C_Timer.After(B.PENDING_WAIT, function()
            -- 응답이 없다: 기다림을 풀고, 그 사이 팔렸을 수 있으니 경매 목록을 다시 받는다.
            if ns.session.pending[id] then
                ns.session.pending[id] = nil
                B.Recheck()
                ns.Fire("DF_BUY")
            end
        end)
    end
    ns.Fire("DF_BUY")
end

--- [넘기기]: 지금 아이템을 사지 않고 지금 자리 아래의 다음 매물을 연다(구매 기준과 상관없이). 끝이면 맨 위부터.
--- 넘겨서 연 매물은 플레이어가 고른 것으로 본다(직접 고른 매물): [다음 매물 구매]를 누르면 이익이 남는 경매를 산다.
--- 구매 버튼 오른쪽 클릭과 단축키(DustFlipSkipButton)도 같다.
function B.Skip()
    if not ns.AuctionHouseOpen() then ns.Print(L.MSG_AH_CLOSED) return end
    local d, wrapped = B.SkipTarget()
    if not d then
        ns.Notice(L.BUY_SKIP_NONE)
        return
    end
    B.Select(d, wrapped, nil, true)
    ns.Print(string.format(wrapped and L.BUY_SKIP_WRAP_FMT or L.BUY_SKIP_FMT, ns.ItemKeyName(d.key), ns.Gold(d.price)))
end

--- 버튼으로 산 뒤(또는 사려던 경매가 실패한 뒤): 지금 아이템에 기준 이하 경매가 더 없으면 자리 아래의 다음 매물을
--- 미리 열어 둔다. 다음 누름에 바로 사게 하려는 것이다(검색은 클릭 없이 보낼 수 있다). 다음 매물이 목록 끝 너머(맨 위로
--- 돌아감)면 열지 않는다: 버튼이 "목록 끝"을 보이고, 누르면 연다(v0.6.9 까지는 맨 위 매물로 알아서 옮겼다).
--- 그 사이에 [넘기기]나 목록에서 다른 매물로 옮겼으면 그대로 둔다.
function B.AfterBuy()
    if not ns.AuctionHouseOpen() or pendingCount() > 0 then return end
    local key = B.CurrentKey()
    if B.boughtKs and not (key and keyString(key) == B.boughtKs) then return end
    local nx = B.Next()
    if nx.kind ~= "open" or nx.wrapped then return end
    -- 왜 이 아이템을 그만 사는지(남은 경매 없음, 상한을 넘음, 처음 값보다 많이 비쌈)도 함께 알린다.
    local why = B.Reason(nx) or (key and ns.ItemKeyName(key)) or ""
    B.Select(nx.deal, nx.wrapped, 0)
    ns.Print(string.format(L.BUY_NEXT_OPENED_FMT, why, ns.ItemKeyName(nx.deal.key), ns.Gold(nx.deal.price))
        .. B.SkippedText(nx.skipped))
end

-- 버튼으로 산 경매의 결과가 오면 잠깐 뒤(검색 결과·매물 목록이 고쳐진 다음) 다음 매물로 넘어갈지 본다.
local function afterBuySoon()
    C_Timer.After(0.3, B.AfterBuy)
end

--- 그 사이 팔린 매물: 따라가며 연 매물(B.follow)의 경매 목록이 왔을 때 불린다. 살 경매가 없으면(다른 사람이 먼저
--- 샀거나, 내렸거나, 남은 경매가 구매 기준을 넘음) 지금 자리 아래의 다음 기준 이하 매물을 연다.
--- 연달아 B.FOLLOW_MAX 개를 넘기면, 또는 다음 매물이 목록 끝 너머(맨 위로 돌아감)면 멈추고 알린다
--- (버튼은 잠기지 않는다: 누르면 B.Next 대로 한다).
function B.Follow()
    local f = B.follow
    if not f or not ns.AuctionHouseOpen() or pendingCount() > 0 then return end
    local key = B.CurrentKey()
    if not (key and keyString(key) == f.ks) then B.follow = nil return end   -- 그 사이 다른 아이템으로 옮겼다
    local nx = B.Next()
    if nx.kind == "buy" or nx.kind == "load" then return end    -- 살 경매가 있다(또는 아직 목록을 받는 중)
    B.follow = nil
    local why = B.Reason(nx) or ns.ItemKeyName(key)
    if nx.pinned and nx.info and nx.info.base then
        -- 직접 고른 매물인데 남은 경매가 고를 때 본 값보다 많이 비싸다: 다른 매물로 옮기지 않고 이유만 알린다
        -- (목록에서 다시 누르면 지금 값으로 산다).
        ns.Print(why)
        return
    end
    if nx.kind ~= "open" or nx.wrapped then
        ns.Print(string.format(L.BUY_GONE_FMT, why))
    elseif f.chain >= B.FOLLOW_MAX then
        ns.Print(string.format(L.BUY_GONE_FMT, why))
        ns.Print(string.format(L.BUY_GONE_LIMIT_FMT, f.chain + 1))
    else
        B.Select(nx.deal, false, f.chain + 1)
        ns.Print(string.format(L.BUY_GONE_NEXT_FMT, why, ns.ItemKeyName(nx.deal.key), ns.Gold(nx.deal.price)))
    end
end

--- 버튼으로 사려던 경매가 실패했거나 답이 없다(그 사이 팔렸을 수 있다): 지금 아이템의 경매 목록을 다시 받는다.
--- 받은 목록에 살 경매가 없으면 다음 매물로 넘어간다(B.Follow). 그 사이 다른 매물로 옮겼으면 그대로 둔다.
--- 실패한 경매는 다시 받은 목록에 그대로 있을 때만 한 번 더 고른다(B.Tried).
function B.Recheck()
    if not ns.AuctionHouseOpen() or pendingCount() > 0 then return end
    local key = B.CurrentKey()
    if not key then return end
    local ks = keyString(key)
    if B.boughtKs and ks ~= B.boughtKs then return end
    B.follow = { ks = ks, chain = 0 }
    -- 앞서 받은 결과는 구매 전의 목록이라 다시 보낸다(요청 줄에 이미 있으면 그 답을 기다린다).
    if not queued(key) then B.Search(key) end
end

ns.On("AUCTION_HOUSE_PURCHASE_COMPLETED", function(auctionID)
    local a = auctionID and ns.session.attempted[auctionID]
    -- 응답을 기다리던 구매. 기다림(B.PENDING_WAIT)이 끝난 뒤에 온 응답이어도 버튼으로 보낸 구매면 센다.
    local total = auctionID and (ns.session.pending[auctionID] or (type(a) == "table" and not a.done and a.total))
    if type(a) == "table" then a.done = true end
    if total then
        ns.session.pending[auctionID] = nil
        ns.session.spent = ns.session.spent + total     -- 예산(세션 기록과 구매가는 AH/Bought.lua 가 적는다)
        ns.session.bought = ns.session.bought + 1
        ns.Print(string.format(L.BUY_DONE_FMT, ns.Money(total)))
        afterBuySoon()
    end
    ns.Fire("DF_BUY")
end)

-- 구매 실패(그 사이 팔림, 골드 부족 등). 기다리던 구매를 풀고, 사용 금액에는 넣지 않는다.
-- 시도한 경매는 목록을 다시 받을 때까지 고르지 않는다(B.Tried). 클라이언트가 들고 있는 경매 목록에는 그 사이 팔린
-- 다른 경매도 남아 있을 수 있어서, 잠깐 뒤 목록을 다시 받아 남은 것을 본다(B.Recheck → B.Follow).
ns.On("AUCTION_HOUSE_SHOW_ERROR", function()
    if pendingCount() == 0 then return end
    ns.session.pending = {}
    ns.Print(L.BUY_FAILED)
    C_Timer.After(0.3, B.Recheck)
    ns.Fire("DF_BUY")
end)

-- 경매장을 열 때마다 예산을 새로 잡는다: 사용 금액과 구매 건수를 0부터 다시 센다. 자리도 맨 위부터.
ns.On("AUCTION_HOUSE_SHOW", function()
    ns.session.spent, ns.session.bought = 0, 0
    B.cursor, B.boughtKs, B.walked, B.follow, B.load = nil, nil, {}, nil, nil
    B.pinned, B.base, B.unready = nil, nil, nil
    ns.GearScan.Dirty()                  -- 자리가 바뀌면 목록 순서도 바뀐다(지금 매물은 연 때의 값으로 줄 선다)
    if B.ticker then B.ticker:Cancel() end
    B.ticker = C_Timer.NewTicker(1, B.Tick)
    -- 경매장 UI 는 처음 열 때 불러온다: 기본 창의 구매 화면은 지금 있거나 다음 틱에 생긴다.
    if not B.HookFrame() then C_Timer.After(0, B.HookFrame) end
    ns.Fire("DF_BUY")
end)

-- 새 [스캔]을 시작하면 자리를 지운다: 새 목록의 맨 위부터 따라간다.
local scanning = false
ns.On("DF_SCAN", function()
    local busy = ns.GearScan.Busy()
    if busy and not scanning then
        B.cursor, B.walked, B.follow = nil, {}, nil
        ns.GearScan.Dirty()
    end
    scanning = busy
end)

ns.On("AUCTION_HOUSE_CLOSED", function()
    B.chosen, B.fromFrame, B.cursor, B.boughtKs, B.follow, B.load = nil, false, nil, nil, nil, nil
    B.walked, B.pinned, B.base = {}, nil, nil
    B.heard, B.asked, B.askedN, B.heardN, B.recent = {}, {}, {}, {}, {}
    ns.GearScan.Dirty()
    ns.session.pending = {}
    if B.ticker then B.ticker:Cancel() B.ticker = nil end
end)

--- 최근 검색 결과가 온 아이템 키(새것부터 B.RECENT 개). 다른 창에서 산 경매가 무엇인지 찾을 때 쓴다(AH/Bought.lua).
local function remember(itemKey)
    local ks, list = keyString(itemKey), B.recent
    for i = #list, 1, -1 do
        if keyString(list[i]) == ks then table.remove(list, i) end
    end
    table.insert(list, 1, itemKey)
    while #list > B.RECENT do table.remove(list) end
end

-- 아이템 검색 결과가 왔다(누가 보냈든): 매물을 연 뒤 답이 왔는지 본다. 따라가며 연 매물이면 잠깐 뒤(매물 목록이
-- 고쳐진 다음) 그 사이 팔렸는지 본다. 인자가 아이템 키가 아니라 아이템 ID 면 그 아이템으로 요청한 키 모두에 적는다.
local function heard(arg)
    local now, hit = GetTime(), {}
    if type(arg) == "table" and arg.itemID then
        hit[1] = keyString(arg)
        remember(arg)
    elseif type(arg) == "number" then
        local prefix = tostring(arg) .. ":"
        for ks in pairs(B.asked) do
            if ks:sub(1, #prefix) == prefix then hit[#hit + 1] = ks end
        end
    end
    for _, ks in ipairs(hit) do
        B.heard[ks], B.heardN[ks] = now, B.askedN[ks]
        if B.follow and B.follow.ks == ks then C_Timer.After(B.FOLLOW_DELAY, B.Follow) end
    end
end
ns.On("ITEM_SEARCH_RESULTS_UPDATED", heard)
ns.On("ITEM_SEARCH_RESULTS_ADDED", heard)

-- 누가 보냈든(기본 창에서 직접 연 아이템 등) 아이템 검색을 보내면 요청 번호를 올린다: 사려다 실패한 경매를 그 뒤에
-- 받은 목록으로 다시 볼 수 있게(B.Tried). 요청 시각(B.asked)은 건드리지 않는다(불러오는 중 판단은 그대로).
if hooksecurefunc and AH and type(AH.SendSearchQuery) == "function" then
    hooksecurefunc(AH, "SendSearchQuery", function(itemKey)
        if type(itemKey) == "table" and itemKey.itemID then
            B.askN = B.askN + 1
            B.askedN[keyString(itemKey)] = B.askN
        end
    end)
end

-- 경매장이 다시 요청을 받을 수 있다: '준비 안 됨'이 시작된 시각을 지운다(B.CanSend).
ns.On("AUCTION_HOUSE_THROTTLED_SYSTEM_READY", function() B.unready = nil end)

--- 사용 금액 초기화(시도한 경매와 지금 자리, 직접 고른 매물 표시, 처음 값도 지운다).
function B.Reset()
    ns.session.spent, ns.session.bought = 0, 0
    ns.session.attempted, ns.session.pending = {}, {}
    B.cursor, B.walked, B.follow, B.pinned, B.base = nil, {}, nil, nil, nil
    ns.Fire("DF_DEALS")
    ns.Fire("DF_BUY")
end
