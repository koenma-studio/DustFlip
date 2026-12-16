-- DustFlip: 기본 가방 창 옆에 붙는 패널. 분해 큐는 이 창 하나로 고르고, 큐에 넣고, 순서를 바꾸고, 바로 분해한다
-- (분해 큐 창은 따로 없다).
--
-- 맨 위: 계산 기준(경매장 패널과 같은 두 칸, v0.6.7). [가격 기준: …]과 [비전 수거기 보너스 포함]. 아래 목록의 분해
--   기대값, 분해 완료의 결과 골드·순이익, 세션 기록이 모두 이 기준을 따른다(UI/Widgets.lua W.BasisControls).
-- 위쪽 목록은 한 번에 세 묶음을 보여 준다(큐나 분해 기록이 없으면 가방 묶음만, 제목 줄 없이):
--   분해 큐   큐 순서대로(판정 칸 "큐1", "큐2" …). 묶음 제목에 개수, 예상 값, 걸릴 시간(마우스를 올리면 예상 재료).
--   분해 완료 이번 세션에 분해한 아이템(최근 것부터). 흐린 체크 표시, 분해 칸에 실제로 나온 재료 값(결과 골드),
--             구매가 칸에 경매장에서 산 값(결과 골드가 구매가보다 적으면 빨강).
--   가방      나머지 분해 가능한 장비(분해 기대값 순), 구매가(경매장에서 산 것: AH/Bought.lua), 판정(분해 / 판매 / 금지).
--             판정의 "판매"는 상점 판매가가 분해 기대값 이상이라는 뜻이다(상점가는 칸에 보이지 않고 아이템 툴팁에 있다).
--   구매가 칸(v0.6.12): 구매 기록이 없는 거래 가능 아이템은 추정 구매가를 "~1.20g"처럼 흐리게 보인다(글자는 ~ 하나만
--   늘려 칸 폭을 그대로 쓴다). 근거(같은 아이템을 산 값 / 최근 구매가 비율)는 툴팁에 있다. 귀속된 아이템은 "-".
--   추정 구매가로 센 이익과 그것이 섞인 합계(분해 완료 제목, 합계 줄, 세션 줄)도 앞에 ~ 를 붙인다.
--   왼쪽 클릭 = 분해 큐에 넣기/빼기, Ctrl+클릭 = 다음 차례로(큐 맨 앞), 오른쪽 클릭 = 분해 금지 넣기/빼기,
--   Shift+클릭 = 채팅에 링크
-- 아래쪽: 추천 대상(고급·희귀·영웅·귀속만), [추천 넣기]·[큐 비우기]·[금지 목록]·[분해 기록](한 줄), 비전 수거기 상태와
--   버프 잠금, 다음 분해 대상과 [미루기], [분해] 버튼(왼쪽 아이콘 둘을 끌어 행동 단축바에 놓으면 위 화살표 상자 =
--   [추천 넣기] 매크로, 마력 추출 = [분해] 매크로, v0.6.13), 방금 분해한 아이템과 결과 골드,
--   세션 기록(순이익·GPH)과 [초기화]. 두 매크로를 단축바에 두면 패널을 열지 않고 큐에 넣고 분해한다.
-- 규칙
--   패널은 보안 프레임이 아니어서 가방 창 옆에 붙인다. 전투 중에도 가방을 따라 열리고 닫힌다.
--   [분해] 버튼(DustFlipDEButton, UI/DEFrame.lua)은 보안 버튼이라 패널의 자식으로 두거나 패널에 기준점을 걸지 않는다.
--   그러면 패널과 가방 창까지 전투 중에 움직이거나 닫을 수 없게 잠긴다. 그래서 UIParent 에 따로 두고, 전투 밖에서만
--   패널의 빈 자리(deSlot) 위로 화면 좌표를 맞춰 올린다. 전투가 시작되면(PLAYER_REGEN_DISABLED, 아직 잠기기 전)
--   숨기고, 끝나면 다시 올린다. 숨어 있어도 단축키와 /click 으로는 눌린다.
--   패널을 끄면 가방 창 왼쪽 위에 [DustFlip] 버튼이 생겨 다시 켤 수 있다(/df, /df bag 도 같다). 그 가방 창이 경매장
--   창 뒤면 버튼도 감춘다(v0.6.23, BP.OpenerBehindAH).
-- Baganator·BetterBags 같은 가방 애드온은 기본 가방 창을 쓰지 않으므로 /df bag 으로 따로 띄운다.
-- 가방 칸 표시: 기본 가방 창에서 분해 큐에 든 아이템 칸에 분해 아이콘과 큐 순서를 붙인다(아래 '가방 칸 표시').
local _, ns = ...
local L = ns.L
local W = ns.W

local BP = { floating = false }
ns.BagPanel = BP

local ROWS, ROW_H, WIDTH, HEIGHT = 11, 18, 360, 516
local COLS = { 26, 50, 50, 44 }
local BASIS_TOP = 30           -- 계산 기준 줄(30~50)
local HEAD_TOP = 54            -- 열 제목 줄(54~68)
local LIST_TOP = 68            -- 열 제목 아래 목록이 시작하는 높이
local CHECK = "|TInterface\\RaidFrame\\ReadyCheck-Ready:12:12|t "   -- 분해 완료 표시
local COST_COLOR = { 0.8, 0.8, 0.8 }     -- 구매가 칸: 경매장에서 산 값
local EST_COLOR = { 0.55, 0.55, 0.55 }   -- 추정 구매가(앞에 ~): 실제 구매가보다 흐리게
BP.COST_COLOR, BP.EST_COLOR = COST_COLOR, EST_COLOR

--- 방금 분해해서 전리품을 챙길 때까지 가방에 남아 있는 아이템인가(분해 기록의 GUID).
--- GUID 를 못 얻어 칸으로 대신한 식별자("slot:…")는 같은 칸에 새 아이템이 올 수 있어서, 잠겨 있을 때만 그렇게 본다.
local function doneGuids()
    local set = {}
    for _, rec in ipairs(ns.Stats.Done()) do
        if rec.guid then set[rec.guid] = true end
    end
    return set
end

--- 가방의 분해 가능한 장비(분해 기대값 큰 순). 방금 분해한 아이템은 뺀다.
--- 경매장에서 산 아이템은 cost(구매가)와 buyer(산 캐릭터 이름)가 붙는다. 구매 기록이 없는 거래 가능 아이템은
--- est(추정 구매가)와 estBy(근거: "item" / "ratio")가 붙는다(AH/Bought.lua Bought.Estimate).
function BP.Items()
    local items = {}
    local done = doneGuids()
    local index = ns.DEQueue.Index()
    local costs, recs = ns.Bought.Assign(index, done)
    local basis = ns.Bought.Basis()
    BP.basis = basis                  -- 툴팁이 추정 근거(비율과 센 기록 수)를 보인다
    for guid, at in pairs(index) do
        local q = at.quality
        local gone = done[guid] and (at.locked or not guid:find("^slot:"))
        if not gone and q and q >= 2 and q <= 4 and ns.Valuation.CanDisenchant(at.id, at.link) then
            local sell = ns.SellPrice(at.link or at.id)
            local ev = ns.Valuation.Evaluate(at.id, nil, at.link)
            local cost, est, estBy = costs[guid], nil, nil
            if not cost then est, estBy = ns.Bought.Estimate(basis, at, ev and ev.value) end
            items[#items + 1] = { guid = guid, bag = at.bag, slot = at.slot, id = at.id, link = at.link,
                quality = q, bound = at.bound, ev = ev,
                vendor = sell and sell * (at.count or 1) or nil, cost = cost, est = est, estBy = estBy,
                buyer = recs[guid] and recs[guid].who, protected = ns.Protect.Is(at.id), queued = ns.DEQueue.Pos(guid) }
        end
    end
    table.sort(items, function(a, b)
        local av, bv = a.ev and a.ev.value or -1, b.ev and b.ev.value or -1
        if av ~= bv then return av > bv end
        if a.bag ~= b.bag then return a.bag < b.bag end
        return a.slot < b.slot
    end)
    return items
end

--- 판정: 글자, 색. 분해 기대값이 상점가보다 크면 "분해", 아니면 "판매".
function BP.Verdict(it)
    if it.protected then return L.VERDICT_PROT, 0.6, 0.6, 0.6 end
    if it.queued then return string.format(L.VERDICT_QUEUED_FMT, it.queued), 0.4, 0.75, 1 end
    local ev = it.ev
    if not ev or not ev.value or ev.value <= 0 then return "?", 0.6, 0.6, 0.6 end
    if it.vendor and it.vendor >= ev.value then
        if ev.missing then return "?", 0.6, 0.6, 0.6 end
        return L.VERDICT_SELL, 1, 0.82, 0.2
    end
    return L.VERDICT_DE, 0.3, 1, 0.3
end

--- [추천 넣기](분해 추천 모두 큐에) 대상인가: 분해 기대값이 상점 판매가보다 크고(시세가 다 있을 때),
--- 패널의 추천 대상(등급·귀속)과 템렙 범위에도 맞는 것.
function BP.IsWinner(it)
    local ev = it.ev
    if it.protected or it.queued then return false end
    if not (ev and ev.value and ev.value > 0) or ev.missing then return false end
    if it.vendor and ev.value <= it.vendor then return false end
    return ns.Disenchant.FillMatch({ itemID = it.id, quality = it.quality, bound = it.bound,
        ilvl = ns.ItemLevel(it.link or it.id) })
end

--- 분해가 판매보다 나은 아이템을 모두 큐에 넣는다.
function BP.QueueWinners()
    local n = 0
    for _, it in ipairs(BP.Items()) do
        if BP.IsWinner(it) and ns.DEQueue.Add(it.bag, it.slot, true) then n = n + 1 end
    end
    ns.Print(n > 0 and string.format(L.FILL_DONE_FMT, n) or L.FILL_NONE)
end

--- 행동 단축바 [추천 넣기] 매크로가 누르는 버튼(v0.6.13, /click DustFlipAddButton: UI/DEFrame.lua F.ADD_CLICK).
--- 숨은 보통 버튼이라 패널을 열지 않아도, 전투 중에도 눌린다. 누르면 [추천 넣기]와 같다. 접속할 때 만든다.
function BP.CreateAddButton()
    if BP.addButton then return BP.addButton end
    local b = CreateFrame("Button", ns.DEFrame.ADD_BUTTON, UIParent)
    b:Hide()
    b:SetScript("OnClick", function() BP.QueueWinners() end)
    BP.addButton = b
    return b
end

ns.On("PLAYER_LOGIN", function() BP.CreateAddButton() end)

--- 이 아이템을 다음 차례로: 큐에 없으면 넣고 맨 앞으로 옮긴다.
function BP.DoNext(it)
    local DQ = ns.DEQueue
    if not DQ.Pos(it.guid) and not DQ.Add(it.bag, it.slot) then return end
    DQ.MoveToFront(it.guid)
end

--- 패널이 화면에 있는가.
function BP.IsShown() return BP.frame ~= nil and BP.frame:IsShown() end

--- 분해 기록의 결과 골드 글자: "+0.91g"(시세 빠진 재료가 있으면 *), 전리품을 아직 못 읽었으면 nil.
function BP.ResultText(rec)
    local value, missing = ns.Log.Value(rec)
    if not value then return nil end
    return ns.Gold(value, true) .. (missing and "*" or "")
end

--- 목록 줄: 큐(순서대로) → 분해 완료(최근 것부터) → 가방의 나머지. 묶음마다 제목 줄({ header, text })이 붙는다.
--- 큐도 분해 기록도 없으면 가방 목록(BP.Items)만, 제목 줄 없이.
function BP.Rows(items)
    items = items or BP.Items()
    local queued, rest = {}, {}
    for _, it in ipairs(items) do
        if it.queued then queued[#queued + 1] = it else rest[#rest + 1] = it end
    end
    table.sort(queued, function(a, b) return a.queued < b.queued end)
    local done, sum = {}, ns.Log.NewSum()
    local list = ns.Stats.Done()
    for i = #list, 1, -1 do
        local rec = list[i]
        if rec.id then
            done[#done + 1] = { done = rec }
            ns.Log.AddTo(sum, rec)
        end
    end
    if #queued == 0 and #done == 0 then return items end
    local rows = {}
    local function add(t) rows[#rows + 1] = t end
    if #queued > 0 then
        local fc = ns.Stats.Forecast()
        add({ header = "queue", text = string.format(L.BAG_HEAD_QUEUE_FMT, #queued,
            ns.GoldSum(fc.value) .. (fc.missing and "*" or ""), ns.Clock(fc.seconds)) })
        for _, it in ipairs(queued) do add(it) end
    end
    if #done > 0 then
        -- 산 아이템이 있으면 순이익(산 아이템의 결과 - 구매가, 직접 얻은 아이템은 빼고), 아니면 기대값과 비교.
        -- 결과는 나온 재료 전부. 추정 구매가가 섞인 순이익은 앞에 ~.
        -- 합계는 100g 이상이면 골드 단위로(ns.GoldSum, v0.6.13).
        local text = sum.profit and string.format(L.BAG_HEAD_DONE_NET_FMT, #done, ns.GoldSum(sum.value),
            ns.GoldSum(sum.profit, true, sum.est > 0)) or string.format(L.BAG_HEAD_DONE_FMT, #done,
            ns.GoldSum(sum.value), ns.GoldSum(sum.expected))
        add({ header = "done", text = text })
        for _, d in ipairs(done) do add(d) end
    end
    if #rest > 0 then
        add({ header = "bag", text = string.format(L.BAG_HEAD_BAG_FMT, #rest) })
        for _, it in ipairs(rest) do add(it) end
    end
    return rows
end

-- 줄 프레임은 다시 쓰이므로 칠할 때마다 색·흐림·이름 칸 폭을 처음부터 정한다.
local function paintHeader(row, h)
    row.icon:SetTexture(nil)
    W.WideName(row, true)            -- 제목은 열 자리까지 써서 잘리지 않게
    row.name:SetText(h.text)
    row.name:SetTextColor(1, 0.82, 0)
    for i = 1, #row.cols do row.cols[i]:SetText("") end
end

local function paintDone(row, rec)
    row.icon:SetTexture(ns.ItemIcon(rec.link or rec.id) or W.QUESTION_ICON)
    if row.icon.SetDesaturated then row.icon:SetDesaturated(true) end
    W.WideName(row, false)
    row.name:SetText(CHECK .. ns.ItemName(rec.id))
    row.name:SetTextColor(0.6, 0.6, 0.6)
    row.cols[1]:SetText(rec.ilvl or "")
    local result = BP.ResultText(rec)
    local profit = ns.Log.Profit(rec)
    row.cols[2]:SetText(result or "...")
    if not result then row.cols[2]:SetTextColor(0.6, 0.6, 0.6)
    elseif profit and profit < 0 then row.cols[2]:SetTextColor(1, 0.35, 0.35)     -- 구매가보다 적게 나옴
    else row.cols[2]:SetTextColor(0.3, 1, 0.3) end
    local cost, est = ns.Log.Cost(rec)
    local c = est and EST_COLOR or COST_COLOR
    row.cols[3]:SetText(cost and ns.Gold(cost, false, est) or "")
    row.cols[3]:SetTextColor(c[1], c[2], c[3])
    row.cols[4]:SetText(L.VERDICT_DONE)
    row.cols[4]:SetTextColor(0.3, 1, 0.3)
end

local function paintItem(row, it)
    row.icon:SetTexture(ns.ItemIcon(it.link or it.id) or W.QUESTION_ICON)
    if row.icon.SetDesaturated then row.icon:SetDesaturated(false) end
    W.WideName(row, false)
    row.name:SetText(it.link or ns.ColoredName(it.id))
    row.name:SetTextColor(1, 1, 1)
    local ev = it.ev
    row.cols[1]:SetText(ev and ev.ilvl or "")
    row.cols[2]:SetText(ev and ev.value and ev.value > 0 and (ns.Gold(ev.value) .. (ev.missing and "*" or "")) or "?")
    row.cols[2]:SetTextColor(1, 1, 1)
    -- 구매가: 경매장에서 산 값, 기록이 없으면 추정 구매가("~1.20g", 흐리게). 분해 기대값보다 비싸면 빨강
    local cost = it.cost or it.est
    row.cols[3]:SetText(cost and ns.Gold(cost, false, not it.cost) or "-")
    local c = (not it.cost and it.est) and EST_COLOR or COST_COLOR
    if cost and ev and ev.value and ev.value < cost then row.cols[3]:SetTextColor(1, 0.35, 0.35)
    else row.cols[3]:SetTextColor(c[1], c[2], c[3]) end
    local text, r, g, b = BP.Verdict(it)
    row.cols[4]:SetText(text)
    row.cols[4]:SetTextColor(r, g, b)
end

local function fillRow(row, it)
    if it.header then paintHeader(row, it)
    elseif it.done then paintDone(row, it.done)
    else paintItem(row, it) end
end

--- 분해 기록 툴팁: 아이템, 언제, 나온 재료와 값, 결과 골드, 구매가와 이익, 기대값. 분해 기록 창도 쓴다.
function BP.DoneTooltip(owner, rec, hint)
    GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
    GameTooltip:SetText(rec.id and ns.ColoredName(rec.id, rec.link) or L.LOG_UNKNOWN_ITEM, 1, 1, 1)
    local when = rec.t and (date("%Y-%m-%d %H:%M", rec.t) .. " (" .. ns.Age(rec.t) .. ")") or "?"
    GameTooltip:AddLine(string.format(L.BAG_DONE_TIP_FMT, when), 0.3, 1, 0.3)
    if rec.mats then
        local keep, ids = 1 - ns.Valuation.Cut(), {}
        for id in pairs(rec.mats) do ids[#ids + 1] = id end
        table.sort(ids)
        for _, id in ipairs(ids) do
            local qty, price = rec.mats[id], ns.Log.MatPrice(rec, id)    -- 결과 골드와 같은 값(분해한 순간의 시세)
            GameTooltip:AddDoubleLine(ns.Prices.MatTag(id) .. string.format("× %d", qty),     -- 이름 대신 아이콘
                price and ns.Money(qty * price * keep) or "?", 0.85, 0.85, 0.85, 1, 1, 1)
        end
        local value, missing = ns.Log.Value(rec)
        GameTooltip:AddDoubleLine(L.BAG_DONE_RESULT, ns.Money(value) .. (missing and "*" or ""), 1, 0.82, 0, 0.3, 1, 0.3)
        local cost, est = ns.Log.Cost(rec)
        if cost then
            local profit = value - cost
            GameTooltip:AddDoubleLine(est and L.BAG_DONE_EST_COST or L.BAG_DONE_COST, ns.Money(cost), 1, 0.82, 0, 1, 1, 1)
            GameTooltip:AddDoubleLine(est and L.BAG_DONE_EST_PROFIT or L.BAG_DONE_PROFIT, ns.Money(profit), 1, 0.82, 0,
                profit < 0 and 1 or 0.3, profit < 0 and 0.35 or 1, profit < 0 and 0.35 or 0.3)
        else
            GameTooltip:AddLine(L.BAG_DONE_NO_COST, 0.6, 0.6, 0.6, true)
        end
        if missing then GameTooltip:AddLine(L.TT_MISSING, 1, 0.35, 0.35, true) end
    else
        GameTooltip:AddLine(L.BAG_DONE_WAIT, 0.6, 0.6, 0.6)
        local cost, est = ns.Log.Cost(rec)
        if cost then
            GameTooltip:AddDoubleLine(est and L.BAG_DONE_EST_COST or L.BAG_DONE_COST, ns.Money(cost), 1, 0.82, 0, 1, 1, 1)
        end
    end
    local expected = ns.Log.Expected(rec)
    if expected then GameTooltip:AddDoubleLine(L.ST_EXPECTED, ns.Money(expected), 1, 0.82, 0, 1, 1, 1) end
    if hint then GameTooltip:AddLine(hint, 0.5, 0.8, 1, true) end
    GameTooltip:Show()
end

local function onRowClick(it, button)
    if it.header then return end
    if it.done then
        if IsShiftKeyDown() then ns.InsertLink(it.done.link) end
        return
    end
    if IsShiftKeyDown() then ns.InsertLink(it.link) return end
    if button == "RightButton" then ns.Protect.Toggle(it.id) return end
    if IsControlKeyDown() then BP.DoNext(it) return end
    ns.DEQueue.Toggle(it.bag, it.slot)
end

local function onRowEnter(it, row)
    if it.header == "queue" then ns.DEFrame.ForecastTooltip(row) return end
    if it.header then return end
    if it.done then BP.DoneTooltip(row, it.done) return end
    W.ItemTooltip(row, it.bag, it.slot, it.link, L.BAG_ROW_TIP)
    if it.cost then
        GameTooltip:AddDoubleLine(L.BAG_COST_TIP, ns.Money(it.cost), 1, 0.82, 0, 1, 1, 1)
        -- 다른 캐릭터가 사서 우편으로 보낸 아이템(구매 기록은 계정 공통)
        if it.buyer and it.buyer ~= ns.Bought.Me() then
            GameTooltip:AddLine(string.format(L.BAG_COST_WHO_FMT, it.buyer), 0.6, 0.6, 0.6)
        end
        GameTooltip:Show()
    elseif it.est then
        GameTooltip:AddDoubleLine(L.BAG_EST_TIP, ns.Money(it.est), 1, 0.82, 0, 0.7, 0.7, 0.7)
        local b = BP.basis
        local why = (it.estBy == "ratio" and b and b.ratio)
            and string.format(L.BAG_EST_RATIO_FMT, math.floor(b.ratio * 100 + 0.5), b.n) or L.BAG_EST_ITEM
        GameTooltip:AddLine(why, 0.6, 0.6, 0.6, true)
        GameTooltip:Show()
    end
end

--- [추천 대상] 줄을 패널 안에 넣는다(v0.6.18, W.FitChecks): 왼쪽 14 부터 아래 버튼 줄의 오른쪽 끝(WIDTH - 12)까지.
--- 등급 이름과 [귀속만] 글이 긴 언어에서만 칸 사이를 좁히고(4 → 0), 그래도 넘치면 마지막 칸 글을 자른다.
function BP.FitFillRow(f)
    local c = f.fillChecks
    return W.FitChecks(f.fillLabel, { c.green, c.blue, c.epic, c.boundOnly }, WIDTH - 14 - 12, 4, 0, 0)
end

function BP.Create()
    if BP.frame then return BP.frame end
    local f = W.Window("DustFlipBagPanel", L.BAG_TITLE, WIDTH, HEIGHT, "bag", {
        point = { "CENTER", -320, 0 },
        canMove = function() return BP.floating end,
        onClose = function()
            ns.db.bagPanel.shown = false
            BP.floating = false
            ns.Notice(L.BAG_CLOSED_HINT)
            ns.Debounce("bag.dock", 0, BP.Dock)     -- 가방 창 옆에 다시 켜는 버튼을 띄운다
        end,
    })
    -- 가방 창처럼 toplevel(v0.6.13 넷째 판): 게임이 보일 때·누를 때 패널을 그 strata 맨 앞으로 올린다. 경매장 같은
    -- toplevel 창은 그렇게 올린 층(frame level 과 따로, GetRaisedFrameLevel)으로 그려져서, 패널 level 을 아무리 높여도
    -- 그 뒤였다(2026-12-13 층 기록: 패널 501, 경매장 창 1 인데 경매장 뒤). 전에는 toplevel 을 껐다: 누르면 패널이
    -- 따로 떠 있는 [분해] 버튼 위로 올라와 버튼을 가렸다. 이제 패널을 올린 뒤 버튼도 다시 올린다(BP.BringToFront).
    f:SetToplevel(true)

    -- 계산 기준: 아래 목록의 분해 기대값과 결과 골드·순이익이 이 기준을 따른다(경매장 패널과 같은 두 칸).
    f.method, f.salv = W.BasisControls(f, 150)
    f.method:SetPoint("TOPLEFT", 12, -BASIS_TOP)

    -- 열 제목(오른쪽은 스크롤 막대 자리만큼 띄워 목록 열과 맞춘다)
    f.head = W.ItemRow(f, 14, COLS)
    f.head:SetPoint("TOPLEFT", 12, -HEAD_TOP)
    f.head:SetPoint("RIGHT", f, "RIGHT", -W.LIST_RIGHT, 0)
    f.head:EnableMouse(false)
    f.head.name:SetText(L.COL_ITEM)
    f.head.cols[1]:SetText(L.COL_ILVL)
    f.head.cols[2]:SetText(L.COL_DE)
    f.head.cols[3]:SetText(L.COL_BOUGHT)
    f.head.cols[4]:SetText(L.COL_VERDICT)
    for _, fs in ipairs({ f.head.name, f.head.cols[1], f.head.cols[2], f.head.cols[3], f.head.cols[4] }) do
        fs:SetTextColor(1, 0.82, 0)
    end

    f.list = W.List(f, f.head, ROWS, ROW_H, COLS, { fill = fillRow, click = onRowClick, enter = onRowEnter })
    f.empty = W.Text(f, "GameFontDisableSmall", "CENTER")
    f.empty:SetPoint("TOPLEFT", f.head, "BOTTOMLEFT", 0, -40)
    f.empty:SetPoint("RIGHT", f, "RIGHT", -12, 0)
    f.empty:SetText(L.BAG_EMPTY)
    f:EnableMouseWheel(true)
    f:SetScript("OnMouseWheel", function(_, delta) f.list:Scroll(delta) end)

    -- 합계와 조작 안내
    local y = -(LIST_TOP + ROWS * ROW_H + 4)
    f.range = W.Text(f, "GameFontDisableSmall", "RIGHT")
    f.range:SetPoint("TOPRIGHT", -14, y)
    f.list.rangeText = f.range
    f.total = W.Text(f, "GameFontNormalSmall")
    f.total:SetPoint("TOPLEFT", 14, y)
    f.total:SetPoint("RIGHT", f.range, "LEFT", -6, 0)
    y = y - 16
    f.hint = W.Text(f, "GameFontDisableSmall")
    f.hint:SetPoint("TOPLEFT", 14, y)
    f.hint:SetPoint("RIGHT", f, "RIGHT", -14, 0)
    f.hint:SetText(L.BAG_HINT)

    -- 추천 대상: [추천 넣기]와 /df add 가 넣는 것(등급은 게임의 정식 이름과 색으로)
    y = y - 16
    f.fillLabel = W.Text(f, "GameFontNormalSmall")
    f.fillLabel:SetPoint("TOPLEFT", 14, y - 5)
    f.fillLabel:SetText(L.FILL_LABEL)
    f.fillChecks = {}
    local prev = f.fillLabel
    local quality = { green = 2, blue = 3, epic = 4 }
    for _, key in ipairs({ "green", "blue", "epic", "boundOnly" }) do
        local label = quality[key] and ns.QualityName(quality[key], true) or L.FILL_BOUNDONLY
        local c = W.Check(f, label, function() return ns.db.fill[key] end,
            function(v) ns.db.fill[key] = v ns.Fire("DF_FILL") end,
            key == "boundOnly" and L.FILL_BOUNDONLY_TIP or L.FILL_TIP)
        c:SetPoint("LEFT", prev, "RIGHT", 4, 0)
        prev = c.label
        f.fillChecks[key] = c
    end
    BP.FitFillRow(f)

    -- [추천 넣기]·[큐 비우기]·[금지 목록]·[분해 기록]: 같은 폭으로 한 줄에
    y = y - 26
    local bw = math.floor((WIDTH - 24 - 3 * 4) / 4)
    f.addWin = W.Button(f, L.BTN_ADD_WINNERS, bw, 22, function() BP.QueueWinners() end)
    f.addWin:SetPoint("TOPLEFT", 12, y)
    W.Tip(f.addWin, L.BTN_ADD_WINNERS_TITLE, L.BTN_ADD_WINNERS_TIP)
    f.clear = W.Button(f, L.BTN_CLEAR_QUEUE, bw, 22, function() ns.DEQueue.Clear() end)
    f.clear:SetPoint("LEFT", f.addWin, "RIGHT", 4, 0)
    f.protBtn = W.Button(f, L.BTN_PROTECT_LIST, bw, 22, function() ns.ProtectFrame.Toggle() end)
    f.protBtn:SetPoint("LEFT", f.clear, "RIGHT", 4, 0)
    f.logBtn = W.Button(f, L.BTN_LOG, bw, 22, function() ns.LogFrame.Toggle() end)
    f.logBtn:SetPoint("LEFT", f.protBtn, "RIGHT", 4, 0)
    W.Tip(f.logBtn, L.LOG_TITLE, L.BTN_LOG_TIP)
    W.FitRow({ f.addWin, f.clear, f.protBtn, f.logBtn }, WIDTH - 24, 4)    -- 다른 언어로 글이 길면 폭을 나눠 줌

    -- 비전 수거기(아이콘 + 버프 + 설치 쿨다운)와 버프 잠금
    y = y - 30
    ns.DEFrame.SalvagerRow(f, y)
    y = y - 18
    f.requireBuff = W.Check(f, L.CHK_REQUIRE_BUFF, function() return ns.db.deRequireBuff end,
        function(v) ns.db.deRequireBuff = v ns.DEFrame.Aim() end, L.CHK_REQUIRE_BUFF_TIP)
    f.requireBuff:SetPoint("TOPLEFT", 10, y)

    -- 다음 분해 대상과 [미루기], 결과 확률(결과마다 앞에 그 재료의 아이콘: ns.Stats.OddsText)
    y = y - 28
    f.skip = W.FitButton(W.Button(f, L.BTN_SKIP, 56, 18, function() ns.DEQueue.Skip() end), 56)
    f.skip:SetPoint("TOPRIGHT", -12, y + 1)
    W.Tip(f.skip, L.BTN_SKIP, L.BTN_SKIP_TIP)
    f.nextIcon = f:CreateTexture(nil, "ARTWORK")
    f.nextIcon:SetSize(16, 16)
    f.nextIcon:SetPoint("TOPLEFT", 14, y)
    f.nextName = W.Text(f, "GameFontHighlightSmall")
    f.nextName:SetPoint("LEFT", f.nextIcon, "RIGHT", 4, 0)
    f.nextName:SetPoint("RIGHT", f.skip, "LEFT", -4, 0)
    y = y - 18
    f.nextOdds = W.Text(f, "GameFontDisableSmall")
    f.nextOdds:SetPoint("TOPLEFT", 14, y)
    f.nextOdds:SetPoint("RIGHT", f, "RIGHT", -14, 0)

    -- [분해] 버튼 자리. 보안 버튼은 UIParent 에 따로 있고, 전투 밖에서 이 자리 위로 올라온다(BP.PlaceButton).
    -- 그 왼쪽 아이콘 둘(v0.6.13)은 끌어서 행동 단축바에 놓는 매크로다(BP.MacroIcon): 위 화살표 상자 = [추천 넣기],
    -- 마력 추출 = [분해]. 넣고 분해하는 차례대로 놓아, [분해] 아이콘이 [분해] 버튼 바로 옆에 온다.
    y = y - 16
    f.addMacro = BP.MacroIcon(f, "add")
    f.addMacro:SetPoint("TOPLEFT", 12, y)
    f.deMacro = BP.MacroIcon(f)
    f.deMacro:SetPoint("TOPLEFT", f.addMacro, "TOPRIGHT", 4, 0)
    f.deSlot = CreateFrame("Frame", nil, f)
    f.deSlot:SetPoint("TOPLEFT", f.deMacro, "TOPRIGHT", 4, 0)
    f.deSlot:SetPoint("RIGHT", f, "RIGHT", -12, 0)
    f.deSlot:SetHeight(32)
    f.deSlot.text = W.Text(f.deSlot, "GameFontDisableSmall", "CENTER")
    f.deSlot.text:SetAllPoints()
    f.deSlot.text:SetWordWrap(true)

    -- 방금 분해한 아이템과 결과 골드(마우스를 올리면 나온 재료)
    y = y - 38
    f.last = W.Text(f, "GameFontHighlightSmall")
    f.last:SetPoint("TOPLEFT", 14, y)
    f.last:SetPoint("RIGHT", f, "RIGHT", -14, 0)
    W.Hover(f, f.last, function(owner)
        local list = ns.Stats.Done()
        local rec = list[#list]
        if rec and rec.id then BP.DoneTooltip(owner, rec) end
    end)

    -- 세션 기록(GPH)과 [초기화]
    y = y - 18
    f.statsReset = W.FitButton(W.Button(f, L.BTN_RESET, 54, 18, function() ns.Stats.Reset() end), 54)
    f.statsReset:SetPoint("TOPRIGHT", -12, y + 3)
    W.Tip(f.statsReset, L.BTN_RESET, L.ST_RESET_TIP)
    f.stats = W.Text(f, "GameFontHighlightSmall")
    f.stats:SetPoint("TOPLEFT", 14, y)
    f.stats:SetPoint("RIGHT", f.statsReset, "LEFT", -6, 0)
    W.Hover(f, f.stats, ns.DEFrame.StatsTooltip)

    -- 사용법 안내(v0.6.16, UI/Guide.lua): 처음 보일 때 한 번 뜨고, 제목 줄의 [?]로 다시 본다(/reload 만 했으면 없을 수 있다).
    local G = ns.Guide
    if G then f.guideBtn = G.HelpButton(f, "bag") end
    f:SetScript("OnShow", function()
        BP.Refresh()
        BP.PlaceButton()
        if G then G.Maybe("bag") end
    end)
    f:SetScript("OnHide", function()
        BP.PlaceButton()
        if G then G.OnPanelHide("bag") end
    end)
    -- 패널이 움직이면(가방 창이 다시 배치되거나, 따로 띄운 패널을 끌어 옮김) [분해] 버튼도 따라간다.
    -- 가방 창을 끌어 옮겨 붙일 창이 바뀌어도 다시 붙인다(BP.Watch).
    f:SetScript("OnUpdate", function(_, elapsed)
        BP.PlaceButton()
        BP.Watch(elapsed)
    end)
    C_Timer.NewTicker(1, function() if f:IsShown() then BP.RefreshStatus() end end)
    BP.frame = f
    f:Hide()
    return f
end

------------------------------------------------------------------ 갱신
function BP.RefreshDE()
    local f = BP.frame
    if not f or not f:IsShown() then return end
    local F = ns.DEFrame
    local a = F.aimed
    if a then
        local ev = ns.Valuation.Evaluate(a.id, nil, a.link)
        f.nextIcon:SetTexture(ns.ItemIcon(a.link or a.id) or W.QUESTION_ICON)
        f.nextIcon:Show()
        local text = string.format(L.BAG_NEXT_FMT, a.link or ns.ColoredName(a.id))
        if ev and ev.value and ev.value > 0 then
            text = text .. " · " .. string.format(L.DE_VALUE_FMT, ns.Gold(ev.value)) .. (ev.missing and "*" or "")
        end
        f.nextName:SetText(text)
        f.nextOdds:SetText(ns.Stats.OddsText(ev))
    else
        f.nextIcon:Hide()
        f.nextName:SetText(F.WhyText())
        f.nextOdds:SetText("")
    end
    -- 마력 추출 그림은 패널을 만들 때 아직 못 읽었을 수 있다(그때는 대신 그림).
    BP.PaintMacroIcon(f.deMacro)
    -- 미루기는 큐에 둘 이상 있을 때만 뜻이 있다.
    if ns.DEQueue.Count() >= 2 then f.skip:Enable() else f.skip:Disable() end
    f.requireBuff:Sync()
    if F.InCombat() then f.deSlot.text:SetText(L.BAG_DE_COMBAT) end
end

function BP.RefreshStatus()
    local f = BP.frame
    if not f or not f:IsShown() then return end
    ns.DEFrame.PaintSalvagerRow(f)
end

function BP.RefreshStats()
    local f = BP.frame
    if not f or not f:IsShown() then return end
    f.stats:SetText(ns.DEFrame.StatsLine())
end

--- "방금 분해: [아이템] → +0.91g (기대 0.75g)". 이번 세션에 분해한 것이 없으면 비운다.
function BP.LastText()
    local list = ns.Stats.Done()
    local rec = list[#list]
    if not rec or not rec.id then return "" end
    local result = BP.ResultText(rec)
    local profit, _, est = ns.Log.Profit(rec)
    if result and profit then
        result = result .. " " .. string.format(L.BAG_LAST_PROFIT_FMT, ns.Gold(profit, true, est))
    elseif result and ns.Log.Expected(rec) then
        result = result .. " " .. string.format(L.BAG_LAST_EXPECTED_FMT, ns.Gold(ns.Log.Expected(rec)))
    end
    return string.format(L.BAG_LAST_FMT, rec.link or ns.ColoredName(rec.id), result or L.BAG_DONE_WAIT)
end

function BP.Refresh()
    local f = BP.frame
    if not f or not f:IsShown() then return end
    local items = BP.Items()
    local rows = BP.Rows(items)
    f.list:SetItems(rows)
    if #rows == 0 then f.empty:Show() else f.empty:Hide() end
    f.last:SetText(BP.LastText())
    local de, cost, winners, est = 0, 0, 0, false
    for _, it in ipairs(items) do
        if not it.protected then
            de = de + (it.ev and it.ev.value or 0)
            cost = cost + (it.cost or it.est or 0)
            if not it.cost and it.est then est = true end
            if BP.IsWinner(it) then winners = winners + 1 end
        end
    end
    -- 합계 줄은 오른쪽에 목록 범위가 있어 좁다: 100g 이상이면 골드 단위로(ns.GoldSum, v0.6.13)
    f.total:SetText(string.format(L.BAG_TOTAL_FMT, #items, ns.GoldSum(de), ns.GoldSum(cost, false, est), winners))
    f.method:Sync()
    f.salv:Sync()
    for _, c in pairs(f.fillChecks) do c:Sync() end
    BP.RefreshDE()
    BP.RefreshStatus()
    BP.RefreshStats()
end

------------------------------------------------------------------ [분해] 버튼(보안 버튼, 따로 떠 있음)
--- 끌어서 행동 단축바에 놓는 매크로 아이콘(v0.6.13). kind = "de"(기본: [분해] 버튼 왼쪽, [분해] 매크로) 또는
--- "add"([분해] 아이콘 왼쪽의 위 화살표 상자, [추천 넣기] 매크로). DEFrame.PickupMacro 가 매크로를 찾거나 만들어 커서에 올린다.
--- 보통 버튼이라(보안 버튼이 아니다) 패널의 자식으로 둔다. 클릭은 아무것도 하지 않는다: 커서에 매크로를 든 채
--- [분해]를 누르는 일이 없게, 끌 때만 커서에 올린다.
function BP.MacroIcon(parent, kind)
    kind = kind == "add" and "add" or "de"
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(32, 32)
    b.kind = kind
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetAllPoints()
    BP.PaintMacroIcon(b)
    b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    b:RegisterForDrag("LeftButton")
    b:SetScript("OnDragStart", function() ns.DEFrame.PickupMacro(kind) end)
    W.Tip(b, L.DE_MACRO_TITLE, kind == "add" and L.ADD_MACRO_TIP or L.DE_MACRO_TIP)
    return b
end

--- 아이콘에 그림을 칠한다(바뀌었을 때만): [분해]는 마력 추출 주문 그림, [추천 넣기]는 DEFrame.ADD_ICON.
function BP.PaintMacroIcon(b)
    if not b then return end
    local tex = b.kind == "add" and ns.DEFrame.ADD_ICON or ns.Disenchant.SpellIcon()
    if b.tex == tex then return end
    b.tex = tex
    b.icon:SetTexture(tex)
    b.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)     -- 테두리를 덜어 낸 그림(행동 단축바 아이콘처럼)
end

--- [분해] 버튼(UI/DEFrame.lua 의 DustFlipDEButton). 전투 중이라 아직 없으면 nil.
function BP.CreateButton()
    if not BP.deButton then BP.deButton = ns.DEFrame.Create() end
    return BP.deButton
end

local placed = {}   -- 마지막으로 맞춘 자리: 패널이 움직였을 때만 다시 맞춘다

--- 셈할 수 있는 양수면 그대로, 아니면(아직 배치 전, 비밀값 등) 기본값.
local function num(v, default)
    v = W.Plain(v)
    if v and v > 0 then return v end
    return default
end

--- [분해] 버튼을 패널의 빈 자리 위로 올리거나(패널이 보일 때), 숨긴다. 전투 중에는 아무것도 바꾸지 않는다.
function BP.PlaceButton()
    local b, f = BP.deButton, BP.frame
    if not b then return end
    if ns.DEFrame.InCombat() then
        if f then f.deSlot.text:SetText(L.BAG_DE_COMBAT) end
        return
    end
    local slot = f and f:IsShown() and f.deSlot or nil
    local left, bottom
    if slot then left, bottom = W.Plain(slot:GetLeft()), W.Plain(slot:GetBottom()) end
    if not (left and bottom) then     -- 패널이 없거나 아직 화면 배치 전(비밀값도 못 읽은 것으로)
        if b:IsShown() then b:Hide() end
        placed.left = nil
        return
    end
    local w, h = num(slot:GetWidth(), 0), num(slot:GetHeight(), 0)
    -- 자리가 같아도 패널 층이 바뀌었으면(가방 창 층을 따름) 버튼을 다시 패널 위로 올린다.
    local strata, level = f:GetFrameStrata(), f:GetFrameLevel()
    if b:IsShown() and placed.left == left and placed.bottom == bottom and placed.w == w and placed.h == h
        and placed.strata == strata and placed.level == level then return end
    -- 패널 좌표(패널 크기 비율)를 UIParent 좌표로 바꿔 같은 자리에 놓는다.
    local s = num(slot:GetEffectiveScale(), 1) / num(UIParent:GetEffectiveScale(), 1)
    b:ClearAllPoints()
    b:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", left * s, bottom * s)
    if w > 0 and h > 0 then b:SetSize(w * s, h * s) end
    if type(strata) == "string" then b:SetFrameStrata(strata) end
    if type(level) == "number" then b:SetFrameLevel(math.min(level + 20, 9000)) end
    placed.left, placed.bottom, placed.w, placed.h, placed.strata, placed.level = left, bottom, w, h, strata, level
    f.deSlot.text:SetText("")
    b:Show()
    b:Raise()       -- 패널(toplevel, 게임이 맨 앞으로 올림) 위로. 층을 다시 정해 올린 것이 풀렸을 수도 있다
end

--- [분해] 버튼을 맨 앞으로(패널을 올린 다음에). 전투 중에는 보안 버튼을 바꿀 수 없어 그대로 둔다(그때는 숨어 있다).
function BP.RaiseButton()
    local b = BP.deButton
    if b and b:IsShown() and not ns.DEFrame.InCombat() then b:Raise() end
end

------------------------------------------------------------------ 패널을 끈 뒤 다시 켜는 버튼
function BP.CreateOpener()
    if BP.opener then return BP.opener end
    local o = W.FitButton(W.Button(UIParent, L.PANEL_TITLE, 76, 20, function() BP.Toggle(true) end), 76)
    o:SetFrameStrata("MEDIUM")
    o:SetToplevel(true)                -- 가방 창처럼 보일 때·누를 때 맨 앞으로(패널과 같다)
    W.Tip(o, L.BAG_OPENER_TITLE, L.BAG_OPENER_TIP)
    o:SetScript("OnUpdate", function(_, elapsed) BP.Watch(elapsed) end)    -- 가방 창을 옮기면 따라간다
    o:Hide()
    BP.opener = o
    return o
end

------------------------------------------------------------------ 가방 창 옆에 붙이기
local function bagFrames()
    local list = {}
    if _G.ContainerFrameCombinedBags then list[#list + 1] = _G.ContainerFrameCombinedBags end
    for i = 1, 13 do
        local fr = _G["ContainerFrame" .. i]
        if fr then list[#list + 1] = fr end
    end
    return list
end
BP.BagFrames = bagFrames        -- 층 기록(W.SnapLayers)이 열린 가방 창을 적는다

--- 화면 좌표: 프레임 좌표 × 그 프레임의 실제 크기 비율. 블리자드는 화면이 모자라면 가방 창만 줄이므로(CONTAINER_SCALE)
--- 창끼리 견줄 때는 화면 좌표로 본다. 읽을 수 없으면(비밀값 포함, W.Plain) nil.
local function onScreen(fr, v)
    v = W.Plain(v)
    if not v then return nil end
    local s = W.Plain(fr:GetEffectiveScale())
    if not s or s <= 0 then s = 1 end
    return v * s
end

--- a 가 b 보다 아래에 있는가(아래 끝을 모르는 창은 위로 본다).
local function lower(a, b)
    if not a.bottom then return false end
    return not b.bottom or a.bottom < b.bottom
end

BP.COLUMN_SLACK = 2   -- 왼쪽 끝(화면 좌표)이 이만큼 안에서 같으면 같은 줄(세로로 쌓인 가방 창)로 본다

--- 패널을 붙일 가방 창: 열린 기본 가방 창 중 가장 왼쪽 줄의 맨 아래 창(없으면 nil).
--- 블리자드는 가방 창을 화면 오른쪽 아래부터 위로 쌓고, 높이가 모자라면 왼쪽에 새 줄을 시작한다. 줄마다 맨 아래 창의
--- 아래 끝이 같은 높이다(UpdateContainerFrameAnchors). 그래서 가장 왼쪽 줄의 맨 아래 창에 붙이면 패널 아래 끝이
--- 가방 창들의 아래 끝과 맞는다. 0.6.12 까지는 가장 왼쪽 창 아무거나(같은 줄에 여럿이면 번호가 빠른 창)에 붙였다.
local function dockTarget()
    local open, minLeft = {}, nil
    for _, fr in ipairs(bagFrames()) do
        if fr:IsShown() then
            local left = onScreen(fr, fr:GetLeft())
            if left then
                open[#open + 1] = { fr = fr, left = left, bottom = onScreen(fr, fr:GetBottom()) }
                if not minLeft or left < minLeft then minLeft = left end
            end
        end
    end
    local best
    for _, e in ipairs(open) do
        if e.left <= minLeft + BP.COLUMN_SLACK and (not best or lower(e, best)) then best = e end
    end
    return best and best.fr
end

BP.MAX_LEVEL = 8000   -- 패널 층의 상한: 그 위에 패널 안 프레임과 [분해] 버튼(패널 + 20)이 올라갈 자리를 남긴다

--- 패널(또는 [DustFlip] 버튼)을 가방 창과 같은 층에 둔다: 붙인 창의 strata 에서, 열린 가방 창 가운데 가장 높은
--- level(가장 위에 그려지는 창). 가방 창은 열릴 때 그 strata 의 맨 위로 올라와(ContainerFrame_GenerateFrame → Raise)
--- 행동 단축바(클래식 원본은 같은 MEDIUM)보다 위에 그려진다. 패널도 같은 층이라 단축바와 겹쳐도 단축바 뒤로 가지 않는다.
--- [분해] 버튼은 BP.PlaceButton 이 패널보다 위에 둔다. 가방 창을 눌러 맨 위로 올리는 것(toplevel)은 level 로 따라가지
--- 않는다: 가방 창은 그때마다 [분해] 버튼보다 위로 올라오므로, 따라가면 층이 끝없이 오른다. 맨 앞으로는
--- BP.BringToFront 가 게임의 Raise 로 올린다.
--- 같은 strata 에서는 층을 내리지 않는다(v0.6.13): 눌러서 경매장 위로 올린 패널이 가방 창 하나를 닫을 때 다시 경매장
--- 뒤로 숨지 않게. 0.6.12 까지는 남은 가방 창의 층으로 내려갔다.
local function matchLayer(f, anchor)
    local strata, level = W.Plain(anchor:GetFrameStrata(), "string"), W.Plain(anchor:GetFrameLevel())
    for _, fr in ipairs(bagFrames()) do
        if strata and fr ~= anchor and fr:IsShown() and W.Plain(fr:GetFrameStrata(), "string") == strata then
            local l = W.Plain(fr:GetFrameLevel())
            if l and (not level or l > level) then level = l end
        end
    end
    local same = strata ~= nil and strata == f:GetFrameStrata()
    if strata and not same then f:SetFrameStrata(strata) end
    if level then
        level = math.min(level, BP.MAX_LEVEL)
        local cur = f:GetFrameLevel()
        if same and type(cur) == "number" and cur > level then return end
        if level ~= cur then f:SetFrameLevel(level) end
    end
end

------------------------------------------------------------------ 앞으로 올리기(v0.6.13, 가방 창처럼)
-- 블리자드 창(경매장·가방 창 등)은 누르면 그 strata 의 맨 위로 올라온다(toplevel). 경매장을 누른 뒤 가방 창을 누르면
-- 가방 창은 경매장 위로 올라오는데, 패널은 경매장 뒤에 남아 위쪽이 가려졌다(2026-12-13 스크린샷: 가방 창은 경매장 위,
-- 패널은 아래쪽 버튼 줄만 보임). 이제 패널·[분해] 버튼·가방 창을 누르거나, 패널을 켜거나, 가방 창이 새로 열리면 패널을
-- 게임의 '맨 앞으로'(Raise)로 올리고 [분해] 버튼을 그 위로 다시 올린다. 다른 창을 누르면 그 창이 위로 오는 것은
-- 그대로다(가방 창과 같다). level 은 덮은 프레임이 있을 때만 높인다: 누를 때마다 높이면 끝없이 오른다.

--- 화면 좌표의 사각형(왼, 오, 위, 아래). 모르면 nil, 비밀값이라 못 읽었으면 nil, true.
local function screenRect(fr)
    local l, r, t, b = fr:GetLeft(), fr:GetRight(), fr:GetTop(), fr:GetBottom()
    if ns.Secret(l) or ns.Secret(r) or ns.Secret(t) or ns.Secret(b) then return nil, true end
    if type(l) ~= "number" or type(r) ~= "number" or type(t) ~= "number" or type(b) ~= "number" then return nil end
    local s = W.Plain(fr:GetEffectiveScale())
    if not s or s <= 0 then s = 1 end
    return l * s, r * s, t * s, b * s
end

BP.COVER_SCAN = 6000   -- 덮었는지 볼 때 살펴보는 프레임 수 상한(창 안의 프레임까지)

--- 다른 창이 fr(패널 또는 [DustFlip] 버튼)을 덮고 있는가: 같은 strata 에서 fr 보다 level 이 높은 보이는 프레임이
--- fr 과 겹치면 true, 그 가운데 가장 높은 level, 그 프레임. UIParent 의 자식 창 가운데 fr 과 겹치는 창(경매장·상점·
--- 우편함 등)과 그 안의 프레임을 본다(경매장 목록 줄처럼 창 안의 프레임이 창보다 높이 그려진다). 가방 창, 패널,
--- [분해] 버튼, [DustFlip] 버튼은 서로 붙은 짝이라 뺀다.
--- 경매장 창을 먼저 본다(v0.6.13): 가장 흔히 덮는 창이다. 다른 애드온 창의 프레임이 많아 살펴볼 수(BP.COVER_SCAN)가
--- 먼저 차도 경매장은 놓치지 않는다.
--- 위치·층이 비밀값인 프레임은 건너뛰고(그 안의 프레임은 본다), 창 하나를 읽다 오류가 나면 그 창만 건너뛴다. 처음 판은
--- 비밀값 하나에 매번 통째로 멈췄다(W.Plain). 넷째 값: { unread = 비밀값이라 못 읽은 수, first = 그 첫 프레임,
--- bad = 오류로 건너뛴 창 수 }(층 기록).
function BP.Covered(fr)
    local strata, level = W.Plain(fr:GetFrameStrata(), "string"), W.Plain(fr:GetFrameLevel())
    if not (strata and level) then return false end
    local l, r, t, b = screenRect(fr)
    if not l then return false end
    local skip = {}
    if BP.frame then skip[BP.frame] = true end
    if BP.deButton then skip[BP.deButton] = true end
    if BP.opener then skip[BP.opener] = true end
    for _, bag in ipairs(bagFrames()) do skip[bag] = true end
    local seen, best, by = 0, nil, nil
    local info = { unread = 0, bad = 0 }
    local usable = W.Usable                 -- 애드온이 못 만지는 창은 읽지 않는다
    local function unread(x)
        info.unread = info.unread + 1
        info.first = info.first or x
    end
    local function overlaps(x)
        local x1, x2, y1, y2 = screenRect(x)
        if not x1 then
            if x2 == true then unread(x) end
            return false
        end
        return x1 < r and x2 > l and y1 > b and y2 < t
    end
    local function visit(x)                 -- x 와 그 안의 보이는 프레임 가운데 fr 위에 그려지며 겹치는 가장 높은 것
        seen = seen + 1
        if seen > BP.COVER_SCAN then return end
        local xl = x:GetFrameLevel()
        if ns.Secret(xl) then
            unread(x)
        elseif type(xl) == "number" and xl > level and (best == nil or xl > best)
            and W.Plain(x:GetFrameStrata(), "string") == strata and overlaps(x) then
            best, by = xl, x
        end
        for _, c in ipairs({ x:GetChildren() }) do
            if usable(c) and c:IsShown() then visit(c) end
        end
    end
    local function root(w)
        if w:IsShown() and overlaps(w) then visit(w) end
    end
    local roots, done = { UIParent:GetChildren() }, {}
    if _G.AuctionHouseFrame then table.insert(roots, 1, _G.AuctionHouseFrame) end
    for _, w in ipairs(roots) do
        if not done[w] and not skip[w] and usable(w) then
            done[w] = true
            if not pcall(root, w) then info.bad = info.bad + 1 end
        end
    end
    return best ~= nil, best, by, info
end

------------------------------------------------------------------ 경매장 뒤의 [DustFlip] 버튼(v0.6.23)
-- 2026-12-16 스크린샷: 패널을 꺼 두고 경매장을 연 뒤 결합된 배낭을 누르자, 경매장 뒤에 깔린 왼쪽 가방 창(버튼을 붙인
-- 창)은 그대로인데 버튼만 경매장 목록 한가운데로 떠올랐다. 어느 가방 창을 누르든 버튼을 맨 앞으로 올렸기 때문이다.
-- 이제 붙인 가방 창이 경매장 창(또는 그 옆 DustFlip 패널) 뒤면 버튼도 함께 감춘다.
-- 어느 창이 위인가: 게임은 toplevel 창(경매장·가방 창)을 보일 때·누를 때 그 strata 맨 위로 올리고, 올린 차례대로
-- 그린다(level 과 따로다: 경매장 level 1 이 패널 level 501 위). 그 차례를 GetRaisedFrameLevel(10.2.5)로 읽는다. 올릴
-- 때마다 커지는 수이고 올린 적 없으면 0 이다(게임 안 층 기록: 가방 패널 16 → 경매장 18 → [분해] 버튼 19). 못 읽거나
-- 같으면 직접 센 차례로 본다: 가방 창·경매장 창·DustFlip 패널이 보이거나 그 안을 누를 때마다 번호를 매긴다.
local raiseSeq = 0
local seenAt = setmetatable({}, { __mode = "k" })

local function noteRaised(fr)
    raiseSeq = raiseSeq + 1
    seenAt[fr] = raiseSeq
end

--- 게임이 올린 차례(GetRaisedFrameLevel). 못 읽으면(없는 클라이언트, 비밀값, 오류) nil.
local function raisedLevel(fr)
    if not fr.GetRaisedFrameLevel then return nil end
    local ok, v = pcall(fr.GetRaisedFrameLevel, fr)
    if not ok then return nil end
    return W.Plain(v)
end

--- 경매장 창은 처음 열 때 불러와진다(Blizzard_AuctionHouseUI). 있으면 한 번만 보일 때를 걸어 둔다.
local ahHooked = false
local function hookAH()
    local ah = _G.AuctionHouseFrame
    if ahHooked or not (W.Usable(ah) and ah.HookScript) then return end
    ahHooked = true
    ah:HookScript("OnShow", function(self) noteRaised(self) end)
end

--- 누른 곳을 품은 창: 가방 창, 경매장 옆 DustFlip 패널(경매장 창의 자식이지만 따로 올라오는 toplevel), 경매장 창.
--- 게임이 그 창을 맨 앞으로 올린다. 없으면 nil.
local function clickedWindow()
    local fr = (GetMouseFoci and (GetMouseFoci() or {})[1]) or (GetMouseFocus and GetMouseFocus())
    local ah, pane = _G.AuctionHouseFrame, _G.DustFlipPanel
    local bags = {}
    for _, bag in ipairs(bagFrames()) do bags[bag] = true end
    for _ = 1, 40 do
        if not W.Usable(fr) then return nil end
        if bags[fr] or fr == ah or fr == pane then return fr end
        fr = fr.GetParent and fr:GetParent() or nil
    end
    return nil
end

--- [DustFlip] 버튼 자리(붙인 가방 창의 왼쪽 위)가 경매장 창이나 그 옆 DustFlip 패널에 덮였는가: 경매장 창이 보이고,
--- 그 자리가 그 창 안이며, 그 창이 가방 창보다 위면(다른 strata 면 높은 쪽, 같으면 나중에 올린 쪽) 덮였다. 위치를
--- 못 읽으면(비밀값 포함) 덮이지 않은 것으로 본다(전처럼 보인다). 덮였으면 true, 덮은 창, 무엇으로 보았는지(기록용).
function BP.OpenerBehindAH(anchor)
    anchor = anchor or BP.dockedTo
    local ah = _G.AuctionHouseFrame
    if not (W.Usable(anchor) and W.Usable(ah) and ah:IsShown()) then return false end
    local x, y = onScreen(anchor, anchor:GetLeft()), onScreen(anchor, anchor:GetTop())
    if not (x and y) then return false end
    local strata = W.Plain(anchor:GetFrameStrata(), "string")
    local mine, myTurn = raisedLevel(anchor), seenAt[anchor] or 0
    for _, w in ipairs({ ah, _G.DustFlipPanel }) do
        if W.Usable(w) and w:IsShown() then
            local l, r, t, b = screenRect(w)
            if l and x >= l and x <= r and y >= b and y <= t then
                local s = W.Plain(w:GetFrameStrata(), "string")
                if s and strata and s ~= strata then
                    if W.StrataRank(s) > W.StrataRank(strata) then return true, w, "strata " .. s end
                else
                    local theirs = raisedLevel(w)
                    if mine and theirs and mine ~= theirs then
                        if theirs > mine then return true, w, "raised " .. mine .. "<" .. theirs end
                    else
                        -- DustFlip 패널은 경매장 창의 자식이라 경매장 창이 보이거나 올라올 때 함께 올라온다
                        local turn = math.max(seenAt[w] or 0, seenAt[ah] or 0)
                        if turn > myTurn then return true, w, "seen " .. myTurn .. "<" .. turn end
                    end
                end
            end
        end
    end
    return false
end

--- [DustFlip] 버튼을 붙인 가방 창이 경매장 뒤면 버튼도 감춘다(투명, 클릭은 뒤로 감). 숨기지(Hide) 않는 것은 화면
--- 갱신(BP.Watch)이 계속 돌아 경매장을 닫거나 그 가방 창을 누르면 바로 다시 보이게 하려는 것이다. 감췄으면 true.
local function coverOpener(o)
    local behind, by, how = BP.OpenerBehindAH()
    behind = behind == true
    if behind ~= (o.behindAH == true) then
        o.behindAH = behind
        o:SetAlpha(behind and 0 or 1)
        o:EnableMouse(not behind)
        W.NoteLayer("opener", behind and ("behind " .. W.FrameName(by) .. " " .. how) or "shown")
    end
    return behind
end

--- 패널(꺼 두었으면 [DustFlip] 버튼)을 맨 앞으로: 게임의 '맨 앞으로'(Raise, 가방 창과 같다)로 올리고, [분해] 버튼을
--- 그 위로 다시 올린다(BP.RaiseButton). 그 전에, 덮은 프레임이 있으면 level 도 그 가운데 가장 높은 것 + 1 로 둔다
--- (상한 BP.MAX_LEVEL): 행동 단축바처럼 게임이 올리지 않는 프레임에는 level 이 그리는 차례다.
--- why(누름·켬·붙임·가방)를 주면 층 기록(W.NoteLayer)에 남긴다.
--- 판 바뀜(v0.6.13): 첫 판은 Raise, 둘째 판은 level 만 직접 정했다. 둘 다 덮었는지 보기(BP.Covered)를 거쳐야 올렸는데,
--- 둘째 판 층 기록에서 그것이 비밀값에 매번 멈췄다(첫 판도 그랬을 것). 셋째 판은 돌았지만(층 기록: 패널 level 501)
--- 경매장 창(level 1)이 그대로 위였다: 경매장 같은
--- toplevel 창은 보일 때·누를 때 게임이 올린 층(GetRaisedFrameLevel)으로 그려진다. 넷째 판은 패널도 toplevel 로 두고
--- 게임의 Raise 를 쓴다.
function BP.BringToFront(why)
    local fr = BP.frame
    if not (fr and fr:IsShown()) then
        fr = BP.opener
        if not (fr and fr:IsShown()) then return false end
        -- [DustFlip] 버튼은 붙인 가방 창과 함께만 올린다(v0.6.23): 그 창이 경매장 뒤면 다른 가방 창을 눌러도 그대로 뒤.
        if coverOpener(fr) then
            if why then W.NoteLayer("front", why .. " opener behind-ah") end
            return false
        end
    end
    local before = fr:GetFrameLevel()
    local ok, covered, top, by, info = pcall(BP.Covered, fr)   -- 다른 애드온의 창을 읽다 오류가 나도 누르기는 그대로
    if ok and covered and type(top) == "number" then
        local level = math.min(top + 1, BP.MAX_LEVEL)
        if type(before) ~= "number" or level > before then fr:SetFrameLevel(level) end
    end
    fr:Raise()
    if fr == BP.frame then BP.RaiseButton() end
    if why then
        local extra = ""
        if ok and type(info) == "table" then
            if info.unread > 0 then extra = string.format(" unread=%d:%s", info.unread, W.FrameName(info.first)) end
            if info.bad > 0 then extra = extra .. " bad=" .. info.bad end
        end
        local function lv(x) return (W.Usable(x) and x:IsShown()) and W.LevelText(x) or "-" end
        W.NoteLayer("front", string.format("%s %s covered=%s top=%s by=%s %s>%s%s | now %s de %s ah %s", why,
            fr == BP.frame and "pane" or "opener", ok and tostring(covered) or ("error " .. tostring(covered)),
            tostring(top), (ok and by) and W.FrameName(by) or "-", tostring(before), tostring(fr:GetFrameLevel()),
            extra, lv(fr), lv(BP.deButton), lv(_G.AuctionHouseFrame)))
    end
    return true
end

--- 누른 곳이 패널·[분해] 버튼·[DustFlip] 버튼·기본 가방 창(그 안의 칸 포함)인가: 마우스 아래 가장 위 프레임에서
--- 부모를 따라 올라가며 본다. 다른 창이 덮은 자리를 누르면 그 창이 잡히므로 아니다.
function BP.ClickedOurs()
    local fr = (GetMouseFoci and (GetMouseFoci() or {})[1]) or (GetMouseFocus and GetMouseFocus())
    local bags = {}
    for _, bag in ipairs(bagFrames()) do bags[bag] = true end
    for _ = 1, 40 do
        if type(fr) ~= "table" then return false end
        if fr == BP.frame or fr == BP.deButton or fr == BP.opener or bags[fr] then return true end
        fr = fr.GetParent and fr:GetParent() or nil
    end
    return false
end

--- 다음 화면에서 앞으로(BP.BringToFront). 게임이 누른 창이나 새로 보인 창(toplevel)을 올린 다음이어야, 패널을 올린
--- 뒤 [분해] 버튼이 그 위에 남는다.
local function frontSoon(why)
    C_Timer.After(0, function() BP.BringToFront(why or "dock") end)
end

-- 가방 창이 새로 열렸다(v0.6.13 넷째 판): 게임은 열린 가방 창을 맨 앞으로 올린다. 다음에 붙일 때 이미 보이던 패널도
-- 앞으로 올린다(가방 창과 같이). 가방 창 하나를 닫을 때는 올리지 않는다(경매장을 눌러 올렸으면 그대로).
local bagOpened = false

--- 패널을 가방 창 옆(dockTarget 의 왼쪽)에 붙이고, 패널 아래 끝을 늘 그 창 아래 끝에 맞춘다.
--- v0.6.13: 0.6.12 까지는 가방 창이 화면 위쪽 반에 있으면 위 끝을 맞췄다. 짧은 재료 가방이 가장 왼쪽 줄이면(배낭은 오른쪽
--- 줄) 그 창 가운데가 위쪽 반이라 위 끝을 맞춰, 패널 아래 끝이 가방 창들보다 한참 아래로 내려가 행동 단축바 쪽으로 겹쳤다.
--- 재료 가방을 열고 닫거나 배낭을 옮길 때마다 붙는 창이 바뀌어 맞았다 어긋났다 했다(2026-12-12 스크린샷). 아래 끝을 맞춘
--- 패널이 화면 위로 넘치면 화면 안으로 밀린다(W.Window 의 SetClampedToScreen).
function BP.Dock()
    local anchor = dockTarget()
    BP.dockedTo = anchor
    local opened = bagOpened
    bagOpened = false
    if not anchor then
        if BP.frame and not BP.floating then BP.frame:Hide() end
        if BP.opener then BP.opener:Hide() end
        return
    end
    if not ns.db.bagPanel.shown then
        -- 패널은 꺼 두었다: 가방 창 왼쪽 위에 다시 켜는 버튼만 둔다.
        if BP.frame and not BP.floating then BP.frame:Hide() end
        local o = BP.CreateOpener()
        local was = o:IsShown()
        o:ClearAllPoints()
        o:SetPoint("TOPRIGHT", anchor, "TOPLEFT", -2, -2)
        matchLayer(o, anchor)         -- 가방 창과 같은 층(v0.6.13: 전에는 기본 층이라 경매장 창 뒤로 숨었다)
        o:Show()                      -- 새로 보이면 게임이 맨 앞으로 올리므로(toplevel), 붙인 창이 경매장 뒤면 바로 감춘다
        coverOpener(o)
        if opened or not was then frontSoon() end
        return
    end
    if BP.opener then BP.opener:Hide() end
    local f = BP.Create()
    local was = f:IsShown()
    f:ClearAllPoints()
    f:SetPoint("BOTTOMRIGHT", anchor, "BOTTOMLEFT", -6, 0)
    matchLayer(f, anchor)
    BP.floating = false
    f:Show()
    BP.Refresh()
    BP.PlaceButton()
    if opened or not was then frontSoon() end
end

BP.WATCH_SECS = 0.2
local watchWait = 0

--- 패널(또는 다시 켜는 버튼)이 가방 창에 붙어 있는 동안, 붙일 창이 바뀌었는지 WATCH_SECS 마다 본다(화면 갱신 때 부름).
--- 가방 창을 끌어 옮기면(BlizzMove 등) 열고 닫는 알림 없이 가장 왼쪽 줄이 바뀔 수 있다. 붙인 창이 그대로면 SetPoint 가
--- 그 창을 따라가므로 할 일이 없다.
function BP.Watch(elapsed)
    watchWait = watchWait - (type(elapsed) == "number" and elapsed or 0)
    if watchWait > 0 then return end
    watchWait = BP.WATCH_SECS
    if BP.floating or not BP.dockedTo then return end
    if dockTarget() ~= BP.dockedTo then BP.Dock() end
    -- 패널을 꺼 두었으면: 경매장을 누르거나 닫았을 때 [DustFlip] 버튼을 감추거나 다시 보인다(v0.6.23)
    local o = BP.opener
    if o and o:IsShown() and not (BP.frame and BP.frame:IsShown()) then coverOpener(o) end
end

--- 가방 없이 따로 띄운다(가방 애드온을 쓸 때).
function BP.Float()
    local f = BP.Create()
    BP.floating = true
    W.PlaceSaved(f, "bag", { "CENTER", -320, 0 })
    f:Show()
    BP.Refresh()
    BP.PlaceButton()
end

--- 패널 켜기/끄기. show 가 nil 이면 지금과 반대로. 가방이 열려 있으면 옆에 붙이고, 아니면 따로 띄운다.
function BP.Toggle(show)
    if show == nil then show = not BP.IsShown() end
    ns.db.bagPanel.shown = show and true or false
    if not show then
        if BP.frame then BP.frame:Hide() end
        BP.floating = false
        BP.Dock()                 -- 가방이 열려 있으면 다시 켜는 버튼을 띄운다
        return
    end
    if dockTarget() then BP.Dock() else BP.Float() end
    frontSoon("toggle")           -- 켤 때는 앞으로(v0.6.13): 경매장 같은 창이 덮고 있어도 그 위로
end

--- 설정 창의 "가방을 열면 옆에 패널" 칸: 가방이 열려 있으면 바로 반영한다.
function BP.SetEnabled(v)
    ns.db.bagPanel.shown = v and true or false
    if not v and BP.frame then
        BP.frame:Hide()
        BP.floating = false
    end
    BP.Dock()
end

------------------------------------------------------------------ 가방 칸 표시(분해 큐)
-- 기본 가방 창에서 분해 큐에 든 아이템 칸에 표시를 붙인다(v0.6.5): 오른쪽 위에 마력 추출 주문 아이콘, 왼쪽 아래에
-- 큐 순서(패널 판정 칸의 "큐1"과 같은 번호·색). 아이콘은 게임이 그 주문에 쓰는 그림이다(Disenchant.SpellIcon, v0.6.10:
-- 그 전에는 리테일 그림인 분홍 가루를 박아 써서 주문 아이콘과 달랐고 작은 칸에서 잘 보이지 않았다).
-- 다음 [분해] 한 번에 갈릴 아이템(DEQueue.Next)은 칸 둘레를 금색으로 두르고 번호도 금색으로 쓴다.
-- 오염을 막는 규칙(가방 아이템을 쓸 때 "DustFlip이 … 차단되었습니다" 창이 뜨지 않게):
--   블리자드 칸 버튼과 가방 창에는 아무 값도 쓰지 않는다. 표시는 marks[버튼] 에 따로 둔다(블리자드도 칸 버튼의
--   bagID 를 속성으로 옮겨, 아이템 사용이 오염되지 않게 해 두었다).
--   부르면 값을 새로 써 넣는 블리자드 함수는 부르지 않는다. 가방 창의 EnumerateValidItems 는 처음 부를 때 창의
--   size 를 써 넣으므로(GetBagSize) 쓰지 않고, 창이 가진 칸 목록(Items)과 버튼의 칸 번호(GetBagID, GetID)만 읽는다.
--   표시 프레임은 칸 버튼의 자식이라 버튼과 함께 보이고 숨는다. 마우스를 받지 않아 클릭은 그대로 칸 버튼에 간다.
-- 칸 버튼은 블리자드가 돌려 쓴다(가방을 열 때마다 다른 칸을 맡을 수 있음). 그래서 칠할 때마다 버튼의 지금 칸 번호를
-- 읽는다. 블리자드는 칸을 정한 다음에 가방 창을 보이므로, 창이 열릴 때(OnShow) 바로 칠하면 맞다.
-- 기본 가방 창만 지원한다(Baganator 같은 가방 애드온의 칸에는 붙지 않는다).
local MARK_BLUE = { 0.4, 0.75, 1 }     -- 판정 칸 "큐n" 과 같은 색
local MARK_GOLD = { 1, 0.82, 0 }       -- 다음 차례
local marks = setmetatable({}, { __mode = "k" })   -- [블리자드 칸 버튼] = 표시 프레임

--- 칸 버튼에 붙은 표시(없으면 nil).
function BP.MarkOf(button) return marks[button] end

local function makeMark(button)
    local m = CreateFrame("Frame", nil, button)
    m:SetAllPoints(button)
    m:EnableMouse(false)
    m.bg = m:CreateTexture(nil, "OVERLAY", nil, 1)
    m.bg:SetColorTexture(0, 0, 0, 0.85)
    m.bg:SetSize(17, 17)
    m.bg:SetPoint("TOPRIGHT", m, "TOPRIGHT", -1, -1)
    m.icon = m:CreateTexture(nil, "OVERLAY", nil, 2)       -- 그림은 칠할 때 넣는다(BP.PaintMarks)
    m.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    m.icon:SetPoint("TOPLEFT", m.bg, "TOPLEFT", 1, -1)
    m.icon:SetPoint("BOTTOMRIGHT", m.bg, "BOTTOMRIGHT", -1, 1)
    m.num = W.Text(m, "NumberFontNormal")
    m.num:SetPoint("BOTTOMLEFT", m, "BOTTOMLEFT", 3, 2)
    m.edge = W.Outline(m, 2, MARK_GOLD[1], MARK_GOLD[2], MARK_GOLD[3], 1)
    marks[button] = m
    return m
end

--- 칸 버튼이 지금 맡은 가방·칸 번호. 숨은 버튼(블리자드가 돌려받은 것)이나 읽을 수 없으면 nil.
local function slotOf(b)
    if type(b) ~= "table" or type(b.IsShown) ~= "function" or not b:IsShown() then return nil end
    local okBag, bag = pcall(b.GetBagID, b)
    local okSlot, slot = pcall(b.GetID, b)
    if not (okBag and okSlot) or ns.Secret(bag) or ns.Secret(slot) then return nil end
    if type(bag) ~= "number" or type(slot) ~= "number" then return nil end
    return bag, slot
end

--- 열린 기본 가방 창의 칸마다 표시를 맞춘다: 큐에 든 칸만 보이고 나머지는 숨긴다.
function BP.PaintMarks()
    local DQ = ns.DEQueue
    local where, nextKey = {}, nil          -- ["가방:칸"] = 큐 순서
    if ns.db.bagMarks and DQ.Count() > 0 then
        local idx = DQ.Index()
        for i, e in ipairs(DQ.List()) do
            local at = idx[e.guid]
            if at then where[at.bag .. ":" .. at.slot] = i end
        end
        local _, at = DQ.Next()
        if at then nextKey = at.bag .. ":" .. at.slot end
    end
    local used = {}
    if next(where) then
        local icon = ns.Disenchant.SpellIcon()
        for _, fr in ipairs(bagFrames()) do
            local items = fr:IsShown() and fr.Items
            if type(items) == "table" then
                for _, b in ipairs(items) do
                    local bag, slot = slotOf(b)
                    local key = bag and (bag .. ":" .. slot)
                    local pos = key and where[key]
                    if pos then
                        local m = marks[b] or makeMark(b)
                        local level = W.Plain(b:GetFrameLevel())
                        if level then m:SetFrameLevel(level + 4) end   -- 쿨다운 그림 위
                        local c = key == nextKey and MARK_GOLD or MARK_BLUE
                        if m.iconTex ~= icon then
                            m.icon:SetTexture(icon)
                            m.iconTex = icon
                        end
                        m.num:SetText(tostring(pos))
                        m.num:SetTextColor(c[1], c[2], c[3])
                        m.edge:SetShown(key == nextKey)
                        m:Show()
                        used[m] = true
                    end
                end
            end
        end
    end
    for _, m in pairs(marks) do
        if not used[m] then m:Hide() end
    end
end

local function paintMarksNow()
    local ok, err = pcall(BP.PaintMarks)
    if not ok then geterrorhandler()(err) end
end
local function soonMarks() ns.Debounce("bag.marks", 0.05, BP.PaintMarks) end

--- 설정: 가방 칸 표시 켜기/끄기.
function BP.SetMarks(v)
    ns.db.bagMarks = v and true or false
    BP.PaintMarks()
end

------------------------------------------------------------------ 이벤트
-- 가방 창은 열리거나 닫힌 뒤에도 자리를 다시 잡을 수 있다(창 크기를 정한 뒤 다시 배치, 재료 가방을 열고 닫을 때
-- 다른 창이 옆 칸으로 옮겨 감). 한 번 더 붙여서 고른 가방 창(가장 왼쪽)과 [분해] 버튼 자리(화면 좌표)를 맞춘다.
local function soonDock()
    ns.Debounce("bag.dock", 0, BP.Dock)
    ns.Debounce("bag.dock.late", 0.3, BP.Dock)
end
local function soonRefresh()
    if BP.IsShown() then ns.Debounce("bag.refresh", 0.25, BP.Refresh) end
end

ns.On("PLAYER_LOGIN", function()
    BP.CreateButton()
    -- 가방 창은 열릴 때 UpdateContainerFrameAnchors 로 다시 배치된다. 그 다음 프레임에 붙인다.
    if EventRegistry and EventRegistry.RegisterCallback then
        for _, event in ipairs({ "ContainerFrame.OpenBag", "ContainerFrame.CloseBag",
            "ContainerFrame.OpenAllBags", "ContainerFrame.CloseAllBags" }) do
            pcall(EventRegistry.RegisterCallback, EventRegistry, event, soonDock, BP)
        end
    end
    hookAH()
    for _, fr in ipairs(bagFrames()) do
        if fr.HookScript then
            fr:HookScript("OnShow", function(self) noteRaised(self) end)   -- 올린 차례(v0.6.23)
            fr:HookScript("OnShow", function() bagOpened = true end)   -- 게임이 이 창을 맨 앞으로: 패널도
            fr:HookScript("OnShow", soonDock)
            fr:HookScript("OnHide", soonDock)
            fr:HookScript("OnShow", paintMarksNow)     -- 블리자드가 칸을 정한 뒤라 바로 칠한다
            fr:HookScript("OnHide", paintMarksNow)
        end
    end
end)
-- 패널·[분해] 버튼·가방 창을 누르면 앞으로(v0.6.13, BP.BringToFront). 다음 화면에서: 게임이 누른 창(toplevel)을
-- 올린 다음에 패널과 [분해] 버튼을 올려야 버튼이 패널 위에 남는다.
-- 경매장 창이 불러와지면 보일 때를 걸어 둔다(올린 차례). 처음 열 때는 불러온 직후(ADDON_LOADED) 그다음에 보인다.
ns.On("ADDON_LOADED", hookAH)
ns.On("AUCTION_HOUSE_SHOW", hookAH)
ns.On("GLOBAL_MOUSE_DOWN", function()
    local okWin, win = pcall(clickedWindow)                 -- 누른 창(가방·경매장·DustFlip 패널)은 게임이 맨 앞으로
    if okWin and win then noteRaised(win) end
    local shown = (BP.frame and BP.frame:IsShown()) or (BP.opener and BP.opener:IsShown())
    if not shown then return end
    local ok, ours = pcall(BP.ClickedOurs)
    if ok and ours then frontSoon("click") end
end)
-- 전투 시작 이벤트 안에서는 아직 보안 버튼을 숨길 수 있다(DEFrame 이 버튼을 비운 다음에 온다).
ns.On("PLAYER_REGEN_DISABLED", function()
    if BP.deButton then BP.deButton:Hide() end
    if BP.frame then BP.frame.deSlot.text:SetText(L.BAG_DE_COMBAT) end
end)
ns.On("PLAYER_REGEN_ENABLED", function()
    BP.CreateButton()
    BP.PlaceButton()
    if BP.IsShown() then ns.Debounce("bag.de", 0.05, BP.RefreshDE) end
end)
ns.On("DF_AIM", function() if BP.IsShown() then ns.Debounce("bag.de", 0.05, BP.RefreshDE) end end)
ns.On("DF_STATS", soonRefresh)   -- 분해 완료·전리품·분해 기록 지우기: 목록의 '분해 완료' 묶음과 결과 골드
ns.On("DF_BOUGHT", soonRefresh)  -- 경매장에서 샀거나 구매가를 분해 기록으로 옮김: 구매가 칸
ns.On("DF_FILL", soonRefresh)
ns.On("BAG_UPDATE_DELAYED", soonRefresh)
-- 가방 칸 표시: 큐가 바뀌거나, 아이템이 다른 칸으로 옮겨졌거나, [분해] 버튼이 다음 아이템을 겨눴을 때
for _, event in ipairs({ "DF_QUEUE", "DF_AIM", "BAG_UPDATE_DELAYED", "BAG_CONTAINER_UPDATE" }) do
    ns.On(event, soonMarks)
end
ns.On("DF_QUEUE", function(what)
    soonRefresh()
    -- 큐에 아이템이 들어왔는데 패널이 닫혀 있으면 연다(설정: 큐에 아이템이 들어오면 가방 패널 열기).
    if what == "add" and ns.db.autoOpenQueue and not BP.IsShown() then BP.Toggle(true) end
end)
ns.On("DF_PROTECT", soonRefresh)
ns.On("DF_PRICES", soonRefresh)
ns.On("DF_ITEM_INFO", soonRefresh)      -- DustFlip 이 물은 아이템 정보가 옴
