-- DustFlip: 경매장 기본 창 오른쪽에 붙는 사이드 패널.
--
-- 위에서부터: 경매장 종류·수수료 / 시세·스캔 진행 상태 + (도는 고리) / 가격 기준 · 비전 수거기 보너스 /
-- 열 때 자동 스캔 · [재료] [매물] [전체] / 등급(고급·희귀·영웅) / 이득 매물(이익과 비전 수거기가 있을 때의 이익. 기준 열의
-- 지금 이익 순이다. 지금 사는 매물은 연 때의 자리를 지키다가 다음 매물로 넘어가면 지금 이익 자리로 간다. 이익 열
-- 제목을 누르면 그 열이 기준이 된다) /
-- 세션 기록(GPH) / 다음에 누르면 할 일 / 예산 / [다음 매물 구매] [넘기기] [초기화] [구매 기준].
-- 매물 이름은 경매장 아이템 키의 이름이라 무작위 접미사까지 나온다(예: "힘의 신월 도끼"). 아이콘의 숫자는 경매 수.
-- 가격이 초록이면 구매 기준 이하라서 [다음 매물 구매]로 사는 매물이다.
-- 지금 살피는 매물(버튼이 사는 아이템)은 금색 테두리로, 버튼이 다음에 열 매물은 옅은 파랑으로 칠한다.
-- 매물을 누르면 그 아이템의 경매 목록을 받는다(AH/Buy.lua 의 B.Select: 요청 줄로 받고, 기본 창은 건드리지 않는다).
-- 그 매물이 지금 자리가 되어, 다음 매물은 그 아래에서부터 찾는다. 받은 경매는 따로 늘어놓지 않고, 버튼 위 줄이 다음에
-- 살 경매(값 · 살 경매 n건)를 보인다.
-- [다음 매물 구매]가 할 일(사기·불러오기·다음 매물 열기·보기)은 B.Next 가 정하고, 버튼 글자와 그 위 줄이 미리 보여 준다.
-- [구매 기준]은 사는 조건(상한 비율·최소 이익·한 개 최대 가격)을 바꾸는 작은 창을 연다.
-- 패널은 마우스를 받는다(빈 곳을 눌러도 뒤의 미니맵·가방·게임 화면이 눌리지 않게).
-- 스캔은 셋으로 나눈다(v0.6.8, AH/GearScan.lua): [재료] 재료 24종(왼쪽 톱니로 고른 재료) 시세만, [매물] 저장된 시세로 고른 등급의 무기·방어구
-- 경매를 모두 읽어 이득 매물을 찾음(몇 초), [전체] 재료 시세를 받은 다음 매물. 돌고 있는 쪽 버튼은 [중지]가 되고
-- 시세 줄 오른쪽 고리가 돈다. '열 때 자동 스캔'을 켜 두면 경매장을 열 때 매물을 찾고 오래된 재료 시세도 받는다.
-- 기본 창에서 직접 검색한 목록의 이득 매물도 함께 뜬다.
-- 경매장 창(Blizzard_AuctionHouseUI)은 처음 열 때 불러와진다. 그래서 경매장이 열린 다음 프레임에 패널을 만든다.
-- 패널을 닫아도 경매장 창 아래 [DustFlip] 탭(또는 /df ah)으로 다시 켠다.
local _, ns = ...
local L = ns.L
local W = ns.W

local Panel = {}
ns.Panel = Panel

local WIDTH = 390
local ROWS = 12
local ROW_H = 18
local COLS = { 26, 50, 50, 50 }   -- 템렙, 가격, 이익, 비전 수거기가 있을 때의 이익
local LIST_TOP = 156              -- 열 제목 줄의 위치(패널 위에서부터)
local LIST_LEFT = 12              -- 목록 줄의 왼쪽 여백
local TIP_GAP = 6                 -- 매물 툴팁과 패널 사이

------------------------------------------------------------------ 매물 계산
--- 이득 매물(기준 열의 이익 큰 순: GearScan.Deals): [스캔]으로 찾은 매물 + 기본 창에서 직접 검색한 목록.
--- 시세가 빠진 아이템과 고르지 않은 등급은 뺀다.
function Panel.Deals() return ns.GearScan.Deals() end

------------------------------------------------------------------ 화면 만들기
--- 이익 칸 색: 손해는 빨강. 지금 기준(비전 수거기 보너스 포함 칸을 따름)인 칸은 상한 이하면 초록, 넘으면 노랑,
--- 다른 칸은 회색.
local function paintProfit(fs, value, active, underCap)
    fs:SetText(ns.Gold(value, true))
    if value <= 0 then fs:SetTextColor(1, 0.35, 0.35)
    elseif not active then fs:SetTextColor(0.7, 0.7, 0.7)
    elseif underCap then fs:SetTextColor(0.3, 1, 0.3)
    else fs:SetTextColor(1, 0.85, 0.2) end
end

--- 구매 기준 이하인가: [다음 매물 구매]로 사는 매물.
local function buyable(d) return ns.Buy.Buyable(d) end

--- 매물 줄에 더하는 것: 지금 살피는 매물 표시(금색 테두리 + 바탕), 다음에 열 매물 표시(옅은 파랑 바탕),
--- 아이콘 위 경매 수(가방 아이템 개수처럼).
local function decorateRow(row)
    row.cur = row:CreateTexture(nil, "BACKGROUND")
    row.cur:SetAllPoints()
    row.cur:SetColorTexture(1, 0.82, 0, 0.22)
    row.cur:Hide()
    row.outline = W.Outline(row, 2, 1, 0.82, 0, 1)
    row.mark = row:CreateTexture(nil, "BACKGROUND")
    row.mark:SetAllPoints()
    row.mark:SetColorTexture(0.35, 0.65, 1, 0.16)
    row.mark:Hide()
    row.count = W.Text(row, "NumberFontNormalSmall", "RIGHT")
    row.count:SetPoint("BOTTOMRIGHT", row.icon, "BOTTOMRIGHT", 2, -1)
end

local function fillRow(row, d)
    local current = d.ks == Panel.currentKs
    if current then row.cur:Show() else row.cur:Hide() end
    row.outline:SetShown(current)
    if not current and d.ks == Panel.nextKs then row.mark:Show() else row.mark:Hide() end
    row.count:SetText((d.qty or 0) > 1 and tostring(d.qty) or "")
    row.icon:SetTexture(ns.ItemIcon(d.key.itemID) or W.QUESTION_ICON)
    row.name:SetText(ns.ItemKeyName(d.key))
    row.cols[1]:SetText(d.key.itemLevel or d.ev.ilvl or "")
    row.cols[2]:SetText(ns.Gold(d.price))
    local salv, under = ns.db.salvager and true or false, buyable(d)
    if under then row.cols[2]:SetTextColor(0.3, 1, 0.3) else row.cols[2]:SetTextColor(1, 1, 1) end
    paintProfit(row.cols[3], d.plainProfit, not salv, under)
    paintProfit(row.cols[4], d.salvProfit, salv, under)
end

--- 매물 툴팁은 패널 왼쪽(경매장 창 위)에 띄운다. 패널은 화면 오른쪽 끝에 붙어 있어서, 오른쪽에 띄우면 툴팁이
--- 화면 안으로 밀려 들어와 패널 목록을 덮고 글자가 겹쳐 보였다. 툴팁 위쪽은 가리킨 줄에 맞춘다(아래로 넘치면 게임이
--- 화면 안으로 올린다).
--- 비교 툴팁(착용 중인 아이템)은 게임이 본 툴팁의 고정 방식을 보고 붙인다: 왼쪽 계열(ANCHOR_*LEFT)이면 왼쪽에 자리가
--- 있는 한 왼쪽, 고정 방식이 없으면(ANCHOR_NONE) 여유가 큰 쪽. v0.6.1은 ANCHOR_NONE 이라 오른쪽, 곧 패널 위에 붙었다.
--- 그래서 ANCHOR_BOTTOMLEFT(툴팁 오른쪽 위 = 줄 왼쪽 아래)에서 줄 높이만큼 올려 띄운다. 그래도 비교 툴팁이 패널을
--- 덮으면 Panel.KeepCompareLeft 가 본 툴팁 왼쪽으로 옮긴다.
function Panel.TipAnchor(row)
    GameTooltip:SetOwner(row, "ANCHOR_BOTTOMLEFT", -(LIST_LEFT + TIP_GAP), ROW_H)
    Panel.tipRow = row
end

--- 떠 있는 비교 툴팁들(게임 순서: 1, 2).
local function compareTips()
    local list = GameTooltip.shoppingTooltips
    if type(list) ~= "table" then list = { _G.ShoppingTooltip1, _G.ShoppingTooltip2 } end
    local shown = {}
    for i = 1, 2 do
        local t = list[i]
        if t and t.IsShown and t:IsShown() then shown[#shown + 1] = t end
    end
    return shown
end

--- 매물 툴팁의 비교 툴팁이 패널을 덮으면 본 툴팁 왼쪽으로 옮긴다(게임의 왼쪽 배치와 같게: 마지막 것이 본 툴팁 바로
--- 옆, 첫째가 가장 왼쪽). 게임이 비교 툴팁을 늦게 띄우거나 다시 붙일 수 있어서, 매물 툴팁이 떠 있는 동안 계속 본다.
--- @return boolean 옮겼는가
function Panel.KeepCompareLeft()
    local f, row = Panel.frame, Panel.tipRow
    if not (f and row and GameTooltip:IsShown() and GameTooltip:GetOwner() == row) then return false end
    local edge = W.Plain(f:GetLeft())
    if not edge then return false end
    local tips, over = compareTips(), false
    for _, t in ipairs(tips) do
        local r = W.Plain(t:GetRight())      -- 위치가 비밀값이면 못 읽은 것으로(W.Plain)
        if r and r > edge + 1 then over = true end
    end
    if not over then return false end
    for _, t in ipairs(tips) do t:ClearAllPoints() end
    local prev = GameTooltip
    for i = #tips, 1, -1 do
        tips[i]:SetPoint("TOPRIGHT", prev, "TOPLEFT", 0, prev == GameTooltip and -10 or 0)
        prev = tips[i]
    end
    return true
end

-- 매물 툴팁이 떠 있는 동안만 돈다.
local tipGuard = CreateFrame("Frame")
tipGuard:Hide()
tipGuard:SetScript("OnUpdate", function(self)
    local row = Panel.tipRow
    if not (row and GameTooltip:IsShown() and GameTooltip:GetOwner() == row) then
        Panel.tipRow = nil
        self:Hide()
        return
    end
    Panel.KeepCompareLeft()
end)

local function onRowEnter(d, row)
    Panel.TipAnchor(row)
    if GameTooltip.SetItemKey then
        GameTooltip:SetItemKey(d.key.itemID, d.key.itemLevel, d.key.itemSuffix)
    else
        GameTooltip:SetItemByID(d.key.itemID)
    end
    GameTooltip:AddLine(" ")
    GameTooltip:AddDoubleLine(L.DEAL_PRICE, ns.Money(d.price), 1, 0.82, 0, 1, 1, 1)
    GameTooltip:AddDoubleLine(L.DEAL_PROFIT, ns.Money(d.plainProfit), 1, 0.82, 0, 1, 1, 1)
    GameTooltip:AddDoubleLine(ns.Disenchant.SalvagerTag(14) .. L.DEAL_SALV_PROFIT, ns.Money(d.salvProfit),
        1, 0.82, 0, 1, 1, 1)
    if d.ev.quality ~= 2 then GameTooltip:AddLine(L.DEAL_SALV_GREEN_ONLY, 0.6, 0.6, 0.6, true) end
    GameTooltip:AddDoubleLine(L.DEAL_CAP, string.format(L.DEAL_CAP_FMT, ns.Money(d.ev.cap), ns.Buy.CapWhy(d.ev)),
        1, 0.82, 0, 1, 1, 1)
    if (d.qty or 0) > 0 then GameTooltip:AddDoubleLine(L.DEAL_COUNT, tostring(d.qty), 1, 0.82, 0, 1, 1, 1) end
    -- 경매 목록으로 확인하지 않은 값(찾아보기 요약)이면 입찰만 되는 경매일 수 있다고 적는다(v0.6.11).
    if not d.checked then GameTooltip:AddLine(L.DEAL_UNCHECKED, 0.6, 0.6, 0.6, true) end
    if buyable(d) then
        GameTooltip:AddLine(L.DEAL_BUYABLE, 0.3, 1, 0.3, true)
    else
        GameTooltip:AddLine(L.DEAL_OVER_CAP, 1, 0.85, 0.2, true)
    end
    -- 결과 확률은 아이템 툴팁의 DustFlip 줄에 이미 있다(툴팁 정보를 끈 때만 여기 적는다).
    if not ns.db.tooltip.enabled then GameTooltip:AddLine(ns.Stats.OddsText(d.ev), 0.8, 0.8, 0.8, true) end
    GameTooltip:Show()
    Panel.KeepCompareLeft()
    tipGuard:Show()
end

------------------------------------------------------------------ 시세 줄 툴팁
Panel.CHECK = "|TInterface\\RaidFrame\\ReadyCheck-Ready:14:14|t "
Panel.STALE_COLOR = { 1, 0.6, 0.25 }
Panel.SPIKE_COLOR = { 1, 0.45, 0.45 }
Panel.NOTE_COLOR = { 0.6, 0.6, 0.6 }

--- 시세 줄 툴팁(GameTooltip 에 채운다). 표처럼: 묶음마다 색 제목(오른쪽에 짧은 설명), 그 아래 재료 한 줄씩 왼쪽에
--- 아이콘과 값, 오른쪽에 짧은 까닭. 재료 이름은 쓰지 않는다(P.MatTag).
--- v0.6.13: 전에는 재료 이름과 규칙 설명이 문장으로 이어져 글로 빼곡했다(2026-12-13 스크린샷). 규칙의 자세한 말은
--- 설정의 [급등 상한] 툴팁에 있다.
function Panel.PricesTip()
    local P = ns.Prices
    local st, sp, nt = Panel.STALE_COLOR, Panel.SPIKE_COLOR, Panel.NOTE_COLOR
    GameTooltip:SetText(P.StatusText(), 1, 1, 1)
    local stale = P.StaleRows()
    if #stale == 0 then
        GameTooltip:AddLine(Panel.CHECK .. L.PRICES_NO_STALE, 0.55, 0.9, 0.55)
    else
        GameTooltip:AddDoubleLine(L.PRICES_STALE_HEAD, L.PRICES_STALE_NOTE, st[1], st[2], st[3], nt[1], nt[2], nt[3])
        for _, r in ipairs(stale) do GameTooltip:AddDoubleLine(r[1], r[2], 1, 1, 1, st[1], st[2], st[3]) end
    end
    local spikes = P.Spikes()
    if #spikes > 0 then
        GameTooltip:AddDoubleLine(L.PRICES_SPIKE_HEAD, L.PRICES_SPIKE_NOTE, sp[1], sp[2], sp[3], nt[1], nt[2], nt[3])
        for _, s in ipairs(spikes) do
            local left, right = P.SpikeParts(s)
            GameTooltip:AddDoubleLine(left, right, 1, 1, 1, sp[1], sp[2], sp[3])
        end
    end
    local skip = P.SkipText()                               -- 재료 고르기 창에서 뺀 재료(v0.6.13)
    if skip then GameTooltip:AddLine(skip, nt[1], nt[2], nt[3]) end
    GameTooltip:AddLine(L.PRICES_TREND_HINT, 0.4, 0.8, 1)
end

function Panel.Create()
    if Panel.frame then return Panel.frame end
    local parent = AuctionHouseFrame
    if not parent then return nil end
    local f = CreateFrame("Frame", "DustFlipPanel", parent, "BasicFrameTemplateWithInset")
    f:SetWidth(WIDTH)
    f:SetPoint("TOPLEFT", parent, "TOPRIGHT", 2, 0)
    f:SetPoint("BOTTOMLEFT", parent, "BOTTOMRIGHT", 2, 0)
    f:SetFrameStrata(parent:GetFrameStrata())
    f:SetToplevel(true)
    f:EnableMouse(true)          -- 빈 곳을 눌러도 뒤(미니맵·가방·게임 화면)로 클릭이 새지 않게
    if f.TitleText then f.TitleText:SetText(L.PANEL_TITLE) end
    if f.CloseButton then
        f.CloseButton:HookScript("OnClick", function()
            ns.db.panel.shown = false
            ns.Notice(L.PANEL_CLOSED_HINT)
            Panel.PaintTab()
        end)
    end
    f:HookScript("OnShow", function() Panel.PaintTab() end)
    f:HookScript("OnHide", function() Panel.HidePopups() end)   -- 패널 밖(UIParent)에 둔 작은 창도 함께 닫는다
    f:HookScript("OnHide", function() Panel.PaintTab() end)
    -- 사용법 안내(v0.6.16, UI/Guide.lua): 처음 보일 때 한 번 뜨고, 제목 줄의 [?]로 다시 본다. 게임을 다시 시작하지
    -- 않고 /reload 만 했으면 새 파일(Guide.lua)을 아직 읽지 않았을 수 있어 없으면 건너뛴다.
    local G = ns.Guide
    if G then
        f.guideBtn = G.HelpButton(f, "ah")
        f:HookScript("OnShow", function() G.Maybe("ah") end)
        f:HookScript("OnHide", function() G.OnPanelHide("ah") end)
    end

    f.house = W.Text(f, "GameFontNormalSmall")
    f.house:SetPoint("TOPLEFT", 12, -30)
    f.house:SetPoint("RIGHT", f, "RIGHT", -12, 0)

    -- 시세·스캔 진행 상태 줄. 스캔하는 동안 오른쪽 끝 고리가 돈다.
    -- 맨 오른쪽 [시세](v0.6.14): 시세 추이 창(UI/TrendFrame.lua)을 열고 닫는다. 0.6.13 에는 시세 줄을 누르기·/df 추이·
    -- 설정 창 단추뿐이었는데, 시세 줄이 눌린다는 것은 그 툴팁 맨 아래에만 있어 경매장에서 찾기 어려웠다(2026-12-14).
    -- 폭은 글자에 맞춘다(W.FitButton): 첫 판의 "시세 추이"는 44px 버튼 밖으로 삐져나왔고, 다른 언어도 낼 것이다.
    f.trend = W.FitButton(W.Button(f, L.BTN_TREND_PANEL, 40, 20, function() ns.TrendFrame.Toggle() end), 40)
    f.trend:SetPoint("TOPRIGHT", -12, -45)
    W.Tip(f.trend, L.TREND_TITLE, L.BTN_TREND_PANEL_TIP)
    f.spin = W.Spinner(f, 20)
    f.spin:SetPoint("RIGHT", f.trend, "LEFT", -4, 0)
    -- 고리 바로 왼쪽 "경매장 잠깐 느림"(v0.6.17, Panel.PlaceBusy): 고리가 도는 동안만. 경매장은 요청을 하나씩만 받아서
    -- 스캔 중에는 기본 창의 검색·구매가 늦거나 안 되는데, 그 까닭을 알 곳이 없었다(2026-12-15). 첫 판은 기본 경매장
    -- 창 제목 줄에 진행과 [중지]를 띄웠는데, 이 고리와 두 군데에 나와서 고리 옆 한 곳으로 줄였다(사용자).
    f.busy = W.Text(f, nil, "RIGHT")
    f.busy:SetTextColor(1, 0.6, 0.25)
    f.busy:SetPoint("RIGHT", f.spin, "LEFT", -Panel.BUSY_GAP, 0)
    f.busy:Hide()
    f.prices = W.Text(f)
    f.prices:SetPoint("TOPLEFT", 12, -49)
    f.prices:SetPoint("RIGHT", f.spin, "LEFT", -6, 0)

    -- 시세 줄에 마우스를 올리면 지난 시세(매물이 없거나 답이 없던 재료)를 쓰는 재료와, 급등 상한으로 낮춰 센
    -- 재료(v0.6.13)를 보인다(Panel.PricesTip).
    f.pricesHover = W.Hover(f, f.prices, function(owner)
        GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
        Panel.PricesTip()
        GameTooltip:Show()
    end)
    -- 누르면 날짜별 시세 창(v0.6.13): 지금 시세가 요일·추세에 비해 비싼지 보고 판단한다
    f.pricesHover:SetScript("OnMouseUp", function() ns.TrendFrame.Toggle(true) end)
    -- "경매장 잠깐 느림"이나 고리에 마우스: 까닭과 [중지]. 자리가 모자라 글을 뺐어도 고리에는 있다.
    f.busyHover = W.Hover(f, f.busy)
    f.busyHover:Hide()
    for _, x in ipairs({ f.busyHover, f.spin }) do
        x:EnableMouse(true)
        W.Tip(x, function() return L.AH_BUSY_SLOW end, function() return L.AH_BUSY_TIP end)
    end

    -- 계산 기준(가방 패널에도 같은 두 칸): 가격 기준과 비전 수거기 보너스. 이익 열 제목을 눌러도 수거기 칸이 바뀐다.
    f.method, f.salv = W.BasisControls(f, 170)
    f.method:SetPoint("TOPLEFT", 10, -68)
    f.auto = W.Check(f, L.CHK_AUTOSCAN, function() return ns.db.autoScan end,
        function(v) ns.db.autoScan = v ns.Fire("DF_PRICES") end, L.OPT_AUTOSCAN_TIP)
    f.auto:SetPoint("TOPLEFT", 8, -90)

    -- 스캔 버튼 셋(오른쪽부터 [전체] [매물] [재료]). 돌고 있는 쪽은 [중지]가 되고, 누르면 그 부분만 멈춘다.
    local GS = ns.GearScan
    f.scanAll = W.Button(f, L.BTN_SCAN_ALL, 54, 20, function() GS.ToggleAll() end)
    f.scanAll:SetPoint("TOPRIGHT", -12, -92)
    W.Tip(f.scanAll, L.BTN_SCAN_ALL, L.BTN_SCAN_ALL_TIP)
    f.scanGear = W.Button(f, L.BTN_SCAN_GEAR, 54, 20, function() GS.ToggleGear() end)
    f.scanGear:SetPoint("RIGHT", f.scanAll, "LEFT", -4, 0)
    W.Tip(f.scanGear, L.BTN_SCAN_GEAR, L.BTN_SCAN_GEAR_TIP)
    f.scanMats = W.Button(f, L.BTN_SCAN_MATS, 54, 20, function() GS.ToggleMats() end)
    f.scanMats:SetPoint("RIGHT", f.scanGear, "LEFT", -4, 0)
    -- 글은 [중지]로도 바뀐다: 둘 중 긴 글에 폭을 맞춘다(오른쪽에 붙어 있어 왼쪽으로 넓어진다).
    W.FitButtonTexts(f.scanAll, { L.BTN_SCAN_ALL, L.BTN_STOP }, 54)
    W.FitButtonTexts(f.scanGear, { L.BTN_SCAN_GEAR, L.BTN_STOP }, 54)
    W.FitButtonTexts(f.scanMats, { L.BTN_SCAN_MATS, L.BTN_STOP }, 54)
    W.Tip(f.scanMats, L.BTN_SCAN_MATS, function()
        return string.format(L.BTN_SCAN_MATS_TIP_FMT, #ns.Prices.ScanList())
    end)
    -- 그 왼쪽 톱니(v0.6.13): 재료 스캔에서 시세를 받을 재료를 고르는 창(Panel.ToggleMatPicker).
    f.matsBtn = Panel.MatPickerButton(f)
    f.matsBtn:SetPoint("RIGHT", f.scanMats, "LEFT", -4, 0)

    -- 등급: 고급(녹색)·희귀(파랑)·영웅(보라). 게임의 정식 이름과 색으로 적는다.
    f.qualityLabel = W.Text(f, "GameFontNormalSmall")
    f.qualityLabel:SetPoint("TOPLEFT", 14, -118)
    f.qualityLabel:SetText(L.QUALITY_LABEL)
    f.quality = {}
    local prev = f.qualityLabel
    for q = 2, 4 do
        local key = ns.Valuation.QUALITY_KEY[q]
        local c = W.Check(f, ns.QualityName(q, true), function() return ns.db.ahQuality[key] end,
            function(v) ns.db.ahQuality[key] = v ns.Fire("DF_DEALS") end, L.QUALITY_TIP)
        c:SetPoint("LEFT", prev, "RIGHT", q == 2 and 4 or 10, -1)
        prev = c.label
        f.quality[q] = c
    end

    f.dealsTitle = W.Text(f, "GameFontNormal")
    f.dealsTitle:SetPoint("TOPLEFT", 12, -(LIST_TOP - 18))
    f.dealsTitle:SetPoint("RIGHT", f, "RIGHT", -12, 0)
    f.dealsTitle:SetText(L.DEALS_TITLE)

    -- 열 제목(오른쪽은 스크롤 막대 자리만큼 띄워 목록 열과 맞춘다)
    local HEAD_H = 14
    f.head = W.ItemRow(f, HEAD_H, COLS)
    f.head:SetPoint("TOPLEFT", 12, -LIST_TOP)
    f.head:SetPoint("RIGHT", f, "RIGHT", -W.LIST_RIGHT, 0)
    f.head:EnableMouse(false)
    f.head.name:SetText(L.COL_ITEM)
    f.head.cols[1]:SetText(L.COL_ILVL)
    f.head.cols[2]:SetText(L.COL_PRICE)
    f.head.cols[3]:SetText(L.COL_PROFIT)
    f.head.cols[4]:SetText(ns.Disenchant.SalvagerTag(12) .. L.COL_SALV_PROFIT)
    for _, fs in ipairs({ f.head.name, f.head.cols[1], f.head.cols[2], f.head.cols[3], f.head.cols[4] }) do
        fs:SetTextColor(1, 0.82, 0)
    end
    -- 열 제목을 누르면 그 열 순서로, 다시 누르면 반대로(v0.6.13). 화살표(▼ 큰 것부터, ▲ 작은 것부터)가 순서를 정하는
    -- 열과 방향을 보인다. 이익 열 제목(이익 = 수거기 없이, 수거기 = 보너스 포함)은 누르면 그 열이 기준도 된다: 상한(초록
    -- 가격)·[다음 매물 구매]·[넘기기]. 위의 '비전 수거기 보너스 포함' 칸과 같은 설정이다. 기준인 열 제목은 금색, 아니면 회색.
    f.headBtn = {}
    f.sortArrow = W.Text(f.head, "GameFontNormalSmall", "RIGHT")
    for i, h in pairs({ name = { "name" }, [1] = { "ilvl" }, [2] = { "price" }, [3] = { "profit", false },
        [4] = { "profit", true } }) do
        local by, salv = h[1], h[2]
        local fs = i == "name" and f.head.name or f.head.cols[i]
        local b = CreateFrame("Button", nil, f)
        -- 열 글자(줄 가운데)의 양옆 2px, 높이는 제목 줄과 같게: 이웃 열 버튼과 맞닿고 아래 매물 줄은 덮지 않는다.
        b:SetPoint("LEFT", fs, "LEFT", -2, 0)
        b:SetPoint("RIGHT", fs, "RIGHT", 2, 0)
        b:SetHeight(HEAD_H)
        b:SetFrameLevel((f.head:GetFrameLevel() or 0) + 2)
        b:EnableMouse(true)
        b:RegisterForClicks("LeftButtonUp")
        b:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
        b:SetScript("OnClick", function() Panel.SortClick(by, salv) end)
        if by == "profit" then
            W.Tip(b, salv and L.HEAD_SALV_TITLE or L.HEAD_PLAIN_TITLE, function() return Panel.HeadTip(salv) end)
        else
            W.Tip(b, fs:GetText(), L.HEAD_SORT_TIP)
        end
        f.headBtn[i] = b
    end

    f.list = W.List(f, f.head, ROWS, ROW_H, COLS, {
        fill = fillRow, enter = onRowEnter, click = function(d) Panel.Select(d) end,
    })
    for _, row in ipairs(f.list.rows) do decorateRow(row) end
    f:EnableMouseWheel(true)
    f:SetScript("OnMouseWheel", function(_, delta) f.list:Scroll(delta) end)

    f.empty = W.Text(f, "GameFontDisableSmall", "CENTER")
    f.empty:SetPoint("TOPLEFT", f.head, "BOTTOMLEFT", 0, -24)
    f.empty:SetPoint("RIGHT", f, "RIGHT", -12, 0)
    f.empty:SetWordWrap(true)

    f.more = W.Text(f, "GameFontDisableSmall", "RIGHT")
    f.more:SetPoint("TOPRIGHT", f, "TOPRIGHT", -14, -LIST_TOP - 14 - (ROWS * ROW_H) - 2)
    f.list.rangeText = f.more

    -- 구매: 버튼 글자는 다음 누름에 할 일("구매 3.92g", "다음 매물 열기" …), 그 위 줄은 무엇을 살지.
    -- 오른쪽 클릭은 [넘기기]와 같다. 툴팁은 달지 않는다: 버튼 오른쪽 위로 뜨는 툴팁이 패널 목록의 가격·이익 열을
    -- 가렸다(v0.6.10 에서 경매 목록과 설명을 띄웠다가 뺐다).
    f.buy = CreateFrame("Button", "DustFlipBuyButton", f, "UIPanelButtonTemplate")
    f.buy:SetSize(148, 24)
    f.buy:SetPoint("BOTTOMLEFT", 12, 12)
    f.buy:SetText(L.BTN_BUY)
    f.buy:RegisterForClicks("AnyUp")
    f.buy:SetScript("OnClick", function(_, button)
        if button == "RightButton" then ns.Buy.Skip() else ns.Buy.Click() end
    end)

    -- [넘기기]: 지금 매물을 사지 않고 그 아래 매물을 연다(단축키도 있다: DustFlipSkipButton).
    f.skip = CreateFrame("Button", "DustFlipSkipButton", f, "UIPanelButtonTemplate")
    f.skip:SetSize(62, 24)
    f.skip:SetPoint("LEFT", f.buy, "RIGHT", 4, 0)
    f.skip:SetText(L.BTN_BUY_SKIP)
    f.skip:RegisterForClicks("AnyUp")
    f.skip:SetScript("OnClick", function() ns.Buy.Skip() end)
    W.Tip(f.skip, L.BTN_BUY_SKIP, function() return Panel.SkipTip() end)

    f.reset = W.Button(f, L.BTN_RESET, 58, 24, function() ns.Buy.Reset() end)
    f.reset:SetPoint("LEFT", f.skip, "RIGHT", 4, 0)
    W.Tip(f.reset, L.BTN_RESET, L.BUY_RESET_TIP)

    -- [구매 기준]: 사는 조건(상한 비율·최소 이익·한 개 최대 가격)을 바꾸는 창을 여닫는다.
    f.rulesBtn = W.Button(f, L.BTN_RULES, 86, 24, function() Panel.ToggleRules() end)
    f.rulesBtn:SetPoint("LEFT", f.reset, "RIGHT", 4, 0)
    -- [구매] 오른쪽의 세 버튼은 패널 끝까지를 나눠 쓴다(다른 언어로 글이 길면 폭을 나눠 줌).
    W.FitRow({ f.skip, f.reset, f.rulesBtn }, WIDTH - 24 - 148 - 4, 4)
    W.Tip(f.rulesBtn, L.BTN_RULES, function() return ns.Buy.RulesText() .. "\n" .. L.BTN_RULES_TIP end)

    f.budget = W.Text(f, "GameFontNormalSmall")
    f.budget:SetPoint("BOTTOMLEFT", f.buy, "TOPLEFT", 0, 6)
    f.budget:SetPoint("RIGHT", f, "RIGHT", -12, 0)

    f.target = W.Text(f)
    f.target:SetPoint("BOTTOMLEFT", f.budget, "TOPLEFT", 0, 4)
    f.target:SetPoint("RIGHT", f, "RIGHT", -12, 0)
    f.target:SetWordWrap(true)

    -- 세션 기록(GPH). 마우스를 올리면 정확한 값(가방 패널 세션 줄과 같은 툴팁, v0.6.13)
    f.stats = W.Text(f, "GameFontHighlightSmall")
    f.stats:SetPoint("BOTTOMLEFT", f.target, "TOPLEFT", 0, 6)
    f.stats:SetPoint("RIGHT", f, "RIGHT", -12, 0)
    f.statsHover = W.Hover(f, f.stats, function(owner) ns.DEFrame.StatsTooltip(owner) end)

    Panel.frame = f
    return f
end

------------------------------------------------------------------ 갱신
Panel.BUSY_GAP = 4      -- 고리와 "경매장 잠깐 느림" 사이
Panel.TEXT_GAP = 6      -- 진행 글과 그 오른쪽("경매장 잠깐 느림"이나 고리) 사이

--- 글의 실제 폭(잘리기 전). 잴 수 없으면 nil.
local function textWidth(fs)
    local measure = fs.GetUnboundedStringWidth or fs.GetStringWidth
    return measure and W.Plain(measure(fs)) or nil
end

--- 스캔하는 동안(busy) 고리 바로 왼쪽에 "경매장 잠깐 느림"을 두고 진행 글은 그 왼쪽까지. 진행 글과 함께 다 안 들어가면
--- (다른 언어의 긴 장비 진행 글) 진행 글을 살리고 이 글은 뺀다(고리 툴팁에는 늘 있다). 폭은 진행 글의 왼쪽 끝과 고리의
--- 왼쪽 끝으로 잰다: 진행 글의 폭은 오른쪽 끝을 이 글에 붙였다 떼었다 하므로 쓰지 않는다.
function Panel.PlaceBusy(busy)
    local f = Panel.frame
    f.busy:SetText(L.AH_BUSY_SLOW)
    local show = busy and true or false
    if show then
        local left, right = W.Plain(f.prices:GetLeft()), W.Plain(f.spin:GetLeft())
        local w, b = textWidth(f.prices), textWidth(f.busy)
        if left and right and w and b and w + Panel.TEXT_GAP + b + Panel.BUSY_GAP > right - left then show = false end
    end
    f.prices:SetPoint("RIGHT", show and f.busy or f.spin, "LEFT", -Panel.TEXT_GAP, 0)
    if show then
        f.busy:Show()
        f.busyHover:Show()
    else
        f.busy:Hide()
        f.busyHover:Hide()
    end
end

function Panel.RefreshHeader()
    local f = Panel.frame
    if not f or not f:IsShown() then return end
    local kind = ns.House.Kind()
    local houseName = kind == "neutral" and L.HOUSE_NEUTRAL or L.HOUSE_FACTION
    local sell = ns.db.sellHouse == "neutral" and L.SELL_NEUTRAL or L.SELL_FACTION
    f.house:SetText(string.format(L.HOUSE_LINE_FMT, houseName, math.floor(ns.House.CurrentCut() * 100 + 0.5),
        sell, math.floor(ns.Valuation.Cut() * 100 + 0.5)))
    local GS, P = ns.GearScan, ns.Prices
    f.prices:SetText(GS.StatusText() or P.StatusText())
    -- 스캔하는 동안: 고리가 돌고, 돌고 있는 쪽 버튼은 [중지]([전체]는 [전체]로 시작했을 때만)
    f.scanMats:SetText(P.scanning and L.BTN_STOP or L.BTN_SCAN_MATS)
    f.scanGear:SetText(GS.Busy() and L.BTN_STOP or L.BTN_SCAN_GEAR)
    f.scanAll:SetText((GS.Busy() and GS.mode == "all") and L.BTN_STOP or L.BTN_SCAN_ALL)
    local busy = GS.Busy() or P.scanning
    if busy then f.spin:Show() else f.spin:Hide() end
    Panel.PlaceBusy(busy)
    f.method:Sync()
    f.auto:Sync()
    f.salv:Sync()
    for q = 2, 4 do f.quality[q]:Sync() end
    -- 기준인 이익 열 제목은 금색, 아닌 쪽은 회색(목록의 이익 칸 색과 같다)
    local salv = ns.db.salvager and true or false
    for i, on in pairs({ [3] = not salv, [4] = salv }) do
        if on then f.head.cols[i]:SetTextColor(1, 0.82, 0) else f.head.cols[i]:SetTextColor(0.55, 0.55, 0.55) end
    end
    Panel.PaintSort()
end

--- 열 제목 클릭(v0.6.13): 그 열 순서로, 이미 그 열이면 반대로. 이익 열은 기준이 아니면 기준으로 바꾸고 큰 이익부터.
function Panel.SortClick(by, salv)
    local GS = ns.GearScan
    local cur, desc = GS.SortBy()
    if by == "profit" and (ns.db.salvager and true or false) ~= salv then
        ns.Valuation.SetSalvager(salv)
        GS.SetSort("profit", true)
    elseif cur == by then
        GS.SetSort(by, not desc)
    else
        GS.SetSort(by, GS.SORT_FIRST_DESC[by])
    end
end

--- 순서를 정하는 열 제목 옆의 화살표: ▼ 큰 것부터(이름은 가나다 뒤부터), ▲ 작은 것부터. 숫자 열은 글자 왼쪽,
--- 아이템 열은 글자 오른쪽(글자는 그대로라 좁은 템렙 열도 잘리지 않는다).
function Panel.PaintSort()
    local f = Panel.frame
    if not (f and f.sortArrow) then return end
    local by, desc = ns.GearScan.SortBy()
    local fs
    if by == "name" then fs = f.head.name
    elseif by == "ilvl" then fs = f.head.cols[1]
    elseif by == "price" then fs = f.head.cols[2]
    else fs = f.head.cols[ns.db.salvager and 4 or 3] end
    local a, w = f.sortArrow, tonumber(fs:GetStringWidth()) or 0
    a:SetText(desc and L.SORT_DESC or L.SORT_ASC)
    a:ClearAllPoints()
    if by == "name" then a:SetPoint("LEFT", fs, "LEFT", w + 2, 0) else a:SetPoint("RIGHT", fs, "RIGHT", -(w + 1), 0) end
    a.col = by == "profit" and (ns.db.salvager and 4 or 3) or (by == "name" and "name" or (by == "ilvl" and 1 or 2))
end

--- 이익 열 제목 툴팁: 그 열이 무엇인지, 지금 기준인지(아니면 누르면 기준이 된다는 것).
function Panel.HeadTip(salv)
    local what = salv and L.HEAD_SALV_TIP or L.HEAD_PLAIN_TIP
    local active = (ns.db.salvager and true or false) == salv
    return what .. "\n" .. (active and L.HEAD_ACTIVE or L.HEAD_CLICK)
end

--- 매물 목록 제목: 스캔 전에는 "지금 목록의 이득 매물", 스캔 중·뒤에는 개수(그중 상한 이하)와 읽은 경매 수·시각.
--- 고른 등급·종류 중 지난 스캔에 없던 것이 있으면 다시 스캔하라고 덧붙인다. 기준 밖 매물을 숨겼으면 그 수를
--- (hidden, v0.6.25), 입찰만 되는 경매만 있어 뺀 매물이 있으면 그 수를 끝에 붙인다(bidOnly, v0.6.11).
--- n·under 는 숨긴 매물까지 센 수다.
function Panel.DealsTitle(n, under, bidOnly, hidden)
    local GS = ns.GearScan
    under = under or 0
    local text
    if GS.state == "browsing" then
        text = string.format(L.DEALS_SCANNING_FMT, n, under, GS.seen)
    elseif not GS.at then
        text = n > 0 and string.format(L.DEALS_TITLE_FMT, n, under) or L.DEALS_TITLE
    else
        text = string.format(L.DEALS_SCAN_FMT, n, under, GS.seen, ns.Age(GS.at))
        local missing = {}
        for q = 2, 4 do
            if ns.Valuation.Wanted(q) and not (GS.qualities and GS.qualities[q]) then
                missing[#missing + 1] = ns.QualityName(q)
            end
        end
        for _, c in ipairs(GS.CLASSES) do
            if ns.Valuation.WantedClass(c) and not (GS.classes and GS.classes[c]) then
                missing[#missing + 1] = GS.ClassName(c)
            end
        end
        if #missing > 0 then text = text .. " · " .. string.format(L.DEALS_UNSCANNED_FMT, table.concat(missing, "·")) end
    end
    if (hidden or 0) > 0 then text = text .. " · " .. string.format(L.DEALS_HIDDEN_FMT, hidden) end
    if (bidOnly or 0) > 0 then text = text .. " · " .. string.format(L.DEALS_BID_ONLY_FMT, bidOnly) end
    return text
end

function Panel.RefreshDeals()
    local f = Panel.frame
    if not f or not f:IsShown() then return end
    local deals = Panel.Deals()
    local all = deals.all                    -- 기준 밖 매물을 숨겼으면 숨긴 매물까지(제목의 개수)
    local under = 0
    for _, d in ipairs(all) do
        if buyable(d) then under = under + 1 end
    end
    local hidden = #all - #deals
    f.list:SetItems(deals)
    -- 입찰만 되는 매물 수는 제목 줄에 들어갈 때만 붙인다(넘치면 앞의 스캔 시각까지 잘려 보이지 않게).
    local fs = f.dealsTitle
    fs:SetText(Panel.DealsTitle(#all, under, deals.bidOnly, hidden))
    if (deals.bidOnly or 0) > 0 then
        local measure = fs.GetUnboundedStringWidth or fs.GetStringWidth
        local w, room = measure and measure(fs), fs.GetWidth and fs:GetWidth()
        if type(w) == "number" and type(room) == "number" and room > 0 and w > room then
            fs:SetText(Panel.DealsTitle(#all, under, nil, hidden))
        end
    end
    if #deals == 0 then
        local GS = ns.GearScan
        local text
        if GS.Busy() then
            text = L.DEALS_SCANNING
        elseif ns.Prices.scanning then
            text = L.DEALS_MATS_SCANNING        -- [재료]만: 매물은 찾지 않는다
        elseif not ns.Prices.HasPrices() then
            text = L.DEALS_NO_PRICES
        elseif hidden > 0 then
            text = L.DEALS_ALL_HIDDEN           -- 이득 매물은 있는데 모두 기준 밖이라 숨겼다
        elseif not (ns.Valuation.Wanted(2) or ns.Valuation.Wanted(3) or ns.Valuation.Wanted(4)) then
            text = L.GEAR_NO_QUALITY
        elseif not (ns.Valuation.WantedClass(ns.Data.CLASS_ARMOR) or ns.Valuation.WantedClass(ns.Data.CLASS_WEAPON)) then
            text = L.GEAR_NO_CLASS
        elseif GS.at then
            text = L.DEALS_NONE_FOUND
        else
            text = L.DEALS_EMPTY
        end
        f.empty:SetText(text)
        f.empty:Show()
    else
        f.empty:Hide()
    end
end

function Panel.RefreshStats()
    local f = Panel.frame
    if not f or not f:IsShown() then return end
    local s = ns.Stats.Summary()
    if s then
        local est = s.est > 0          -- 추정 구매가가 섞인 순이익·시간당 앞에 ~
        -- 100g 이상이면 골드 단위로(ns.GoldSum, v0.6.13: 가방 패널 세션 줄과 같게). 정확한 값은 툴팁에.
        f.stats:SetText(string.format(L.PANEL_STATS_FMT, s.de, ns.GoldSum(s.actual), ns.GoldSum(s.net, true, est),
            ns.GoldSum(s.gph, true, est)))
    else
        f.stats:SetText(L.ST_NONE_SHORT)
    end
end

--- 다음에 누르면 할 일(B.Next)을 글로: 버튼 글자와 그 위 줄.
--- @return string button, string line
function Panel.NextText(nx)
    local B = ns.Buy
    local button, line
    if nx.kind == "buy" then
        local plan = nx.plan
        -- 이익 이름은 기준 칸과 같게: 비전 수거기 보너스를 넣은 값이면 "수거기", 아니면 "이익"
        local label = plan.ev.salvager and (ns.Disenchant.SalvagerTag(12) .. L.COL_SALV_PROFIT) or L.COL_PROFIT
        line = string.format(plan.pinned and L.BUY_NEXT_PINNED_FMT or L.BUY_NEXT_BUY_FMT, ns.ItemKeyName(plan.itemKey),
            ns.Gold(plan.each), label, ns.Gold(plan.ev.value - plan.each, true), plan.count)
        -- 직접 고른 매물을 구매 기준 밖의 값에 살 때는 그렇다고 적는다.
        if plan.pinned and plan.each > plan.ev.cap then
            line = line .. "\n|cffffd100" .. string.format(L.BUY_PINNED_OVER_FMT, ns.GoldDown(plan.ev.cap), B.CapWhy(plan.ev))
                .. "|r"
        end
        local over = B.OverBudget(plan.total)
        if over then line = line .. "\n|cffff5555" .. over .. "|r" end
        button = string.format(L.BTN_BUY_FMT, ns.Gold(plan.total))
    elseif nx.kind == "load" then
        -- 받는 중이면 기다린 시간, 받는 중인 검색이 없고 알아서 다시 요청하는 것도 끝났으면 [다시 불러오기]
        local w, name = nx.wait or {}, ns.ItemKeyName(nx.key)
        if w.stuck then
            button, line = L.BTN_BUY_RELOAD, string.format(L.BUY_NEXT_STUCK_FMT, name)
        else
            local secs = w.secs or 0
            button = secs >= 1 and string.format(L.BTN_BUY_LOADING_FMT, secs) or L.BTN_BUY_LOADING
            line = string.format(L.BUY_NEXT_LOAD_FMT, name)
            if (w.tries or 0) > 0 then line = line .. " " .. string.format(L.BUY_NEXT_RETRY_FMT, w.tries) end
        end
    elseif nx.kind == "open" or nx.kind == "browse" then
        local d = nx.deal
        local fmt
        if nx.kind == "open" then
            button, fmt = L.BTN_BUY_OPEN, nx.wrapped and L.BUY_NEXT_OPEN_WRAP_FMT or L.BUY_NEXT_OPEN_FMT
        else
            button, fmt = L.BTN_BUY_VIEW, nx.wrapped and L.BUY_NEXT_VIEW_WRAP_FMT or L.BUY_NEXT_VIEW_FMT
        end
        line = string.format(fmt, ns.ItemKeyName(d.key), ns.Gold(d.price))
        -- 버튼이 그 사이의 구매 기준 밖 매물(흰 가격)을 건너뛰면 몇 개인지 적는다.
        if nx.kind == "open" then line = line .. B.SkippedText(nx.skipped) end
        -- 왜 지금 아이템을 안 사는지(아이템이 열려 있을 때)
        local reason = B.Reason(nx)
        if reason then line = reason .. "\n" .. line end
    else
        button, line = L.BTN_BUY_NONE, B.NoneText(nx)
    end
    -- 지금 자리보다 위에 기준 이하 매물이 있으면(스캔 중에 새로 생긴 더 좋은 매물 등) 알려 준다.
    if (nx.above or 0) > 0 then line = line .. "\n" .. string.format(L.BUY_ABOVE_FMT, nx.above) end
    return button, line
end

--- [넘기기] 툴팁: 설명과, 누르면 열 매물.
function Panel.SkipTip()
    local d, wrapped = ns.Buy.SkipTarget()
    local target
    if d then
        target = string.format(wrapped and L.SKIP_TARGET_WRAP_FMT or L.SKIP_TARGET_FMT, ns.ItemKeyName(d.key), ns.Gold(d.price))
    else
        target = L.BUY_SKIP_NONE
    end
    return L.BTN_BUY_SKIP_TIP .. "\n\n" .. target
end

--- 목록에서 이 매물이 보이게 넘긴다(지금 살피는 매물이 바뀌었을 때).
function Panel.ShowRow(ks)
    local list = Panel.frame and Panel.frame.list
    if not list then return end
    for i, d in ipairs(list.items) do
        if d.ks == ks then
            local shown = #list.rows
            if i <= list.offset then
                list.offset = i - 1
            elseif i > list.offset + shown then
                list.offset = i - shown
            end
            return
        end
    end
end

function Panel.RefreshBuy()
    local f = Panel.frame
    if not f or not f:IsShown() then return end
    local nx = ns.Buy.Next()
    local button, line = Panel.NextText(nx)
    f.buy:SetText(button)
    f.target:SetText(line)
    -- 목록 표시: 지금 살피는 매물(금색 테두리)과 버튼이 다음에 열 매물(옅은 파랑). 살피는 매물이 바뀌면 보이게 넘긴다.
    local key = ns.Buy.CurrentKey()
    local cur = key and ns.GearScan.KeyString(key) or nil
    local nxt = (nx.kind == "open" or nx.kind == "browse") and nx.deal.ks or nil
    if cur ~= Panel.currentKs or nxt ~= Panel.nextKs then
        local moved = cur ~= Panel.currentKs
        Panel.currentKs, Panel.nextKs = cur, nxt
        if moved and cur then Panel.ShowRow(cur) end
        f.list:Paint()
    end
    -- 예산: 기본은 보유 골드(경매장을 열 때마다, 골드가 바뀔 때마다 새로), /df budget 300 이면 고정 금액.
    local B = ns.Buy
    if B.FixedBudget() then
        f.budget:SetText(string.format(L.BUY_BUDGET_FIXED_FMT, ns.Gold(ns.db.sessionBudget),
            ns.Gold(ns.session.spent), ns.session.bought))
    else
        f.budget:SetText(string.format(L.BUY_BUDGET_GOLD_FMT, ns.Gold(B.Money() or 0),
            ns.Gold(ns.session.spent), ns.session.bought))
    end
end

function Panel.Refresh()
    Panel.RefreshHeader()
    Panel.RefreshDeals()
    Panel.RefreshBuy()
    Panel.RefreshStats()
    Panel.RefreshRules()
    Panel.RefreshMatPicker()
end

------------------------------------------------------------------ 구매 기준 창
-- [구매 기준] 버튼으로 여닫는 작은 창(패널 아래쪽 위에 뜬다). [다음 매물 구매]가 사는 경매의 조건 셋을 바꾼다.
-- 셋 다 맞아야 산다(V.CapInfo): 상한(기대값의 n%) · 최소 이익 · 한 개 최대 가격. 바꾸면 목록의 초록 가격,
-- 제목의 "(상한 이하 n)", 버튼이 바로 바뀐다. 기준을 넘는 경매는 버튼으로 사지 않는다(넘겨 보기만).
-- 칸마다 [-] [+] 로 바꾸고, Shift 를 누르고 있으면 크게, 마우스 휠도 된다.
-- 상한 비율과 최소 이익은 기준 열(비전 수거기 보너스 포함 칸)의 기대값으로 센다. 칸 이름에 그 열을 적고("상한: 수거기
-- 기대값의", "최소 수거기 이익"), 기준 밖 매물이 어느 조건에 몇 개 걸렸는지 적는다(V.Fails): 버튼이 왜 그 매물들을
-- 건너뛰는지 보이게(v0.6.10. 최소 이익이 수거기 없는 이익으로 세는 것처럼 보였는데, 실제로 막은 것은 상한 비율이었다).
-- 창 맨 위(v0.6.25)에는 찾을 장비 세 줄을 둔다: 종류(방어구·무기), 템렙 범위, 기준 밖 매물 숨기기. 2026-12-22 사용자
-- 요청("구매 기준창에서 템렙 상한 하한과 방어구를 찾을지 무기를 찾을지 선택할수 있게", "구매기준이 아닌애들은 아예
-- 안보이게 … 꺼져있는게 기본으로"). 끈 종류는 [매물]이 검색하지 않고, 범위 밖 템렙은 매물 목록과 버튼에서 뺀다(스캔한
-- 줄은 두므로 범위를 바꾸면 다시 스캔하지 않아도 목록이 바로 바뀐다). [기본값]은 아래 세 기준만 되돌린다.
Panel.RULE_LIMITS = {
    cap = { min = 50, max = 100, step = 1, big = 5 },                 -- 퍼센트
    profit = { min = 0, max = 100000, step = 500, big = 5000 },       -- 동: 0~10g, 0.05g씩(Shift 0.5g)
    price = { min = 10000, max = 5000000, step = 10000, big = 100000 }, -- 동: 1~500g, 1g씩(Shift 10g). 그 위 = 제한 없음
    ilvl = { min = 1, max = 100, step = 1, big = 5 },                 -- 템렙: Shift 5(분해 구간 하나). 위 끝은 100 다음 = 제한 없음
}
Panel.RULES_FIND_TOP = 26   -- 창 위 끝에서 첫 줄(종류 체크 칸) 위 끝까지(제목 줄 아래)
Panel.RULES_FIND_H = 76     -- 찾을 장비 세 줄(체크 24 · 템렙 칸 22 · 체크 24, 사이 2)과 아래 2: 그 아래 0.6.24 의 창을 내린다
Panel.RULES_LEVEL_W = 100   -- 템렙 아래 끝 칸 폭(숫자만). 위 끝 칸은 아래 기준 칸과 같은 140(제한 없음)
Panel.RULE_EXAMPLES = { 10000, 40000, 150000 }   -- 예시 기대값 1g, 4g, 15g

-- 패널에서 여는 작은 창(구매 기준, 재료 고르기)의 층(v0.6.13). 재료 고르기 창은 기본 경매장 창 위에 겹쳐 열린다.
-- 예전에는 경매장 창과 같은 층에서 틀 순서(frame level)만 패널 + 20 으로 올렸는데, 경매장 창을 누르면 그 창이 앞으로
-- 오면서 그 안의 틀들(경매 목록 등)이 이 창보다 높은 순서로 다시 매겨져 창이 목록 뒤로 숨었다(2026-12-13). 층을 하나
-- 위(DIALOG)로 두면 틀 순서와 상관없이 경매장 창과 패널 위에 보인다. 시세 추이 창(UI/TrendFrame.lua)도 DIALOG 다.
-- 처음에는 패널의 자식 창에 DIALOG 를 주었는데, 게임 안에서는 그대로 목록 뒤였다(2026-12-13, 다시 시작한 뒤에도).
-- 부모 창의 층이 바뀌면 자식 창의 층도 따라 바뀐다(LibDBIcon·AceConfigDialog 가 SetFixedFrameStrata 를 쓰는 까닭).
-- 그래서 이제 두 창은 UIParent 에 두고(Panel.SetupPopup), 열 때마다 크기 비율·층을 다시 맞춘다(Panel.LiftPopup).
Panel.POPUP_STRATA = "DIALOG"

--- 작은 창의 층: DIALOG. 경매장 창 안에 DIALOG 이상으로 그려지는 프레임이 있으면 그보다 한 층 위(가장 높아야
--- FULLSCREEN_DIALOG, 툴팁보다는 아래).
function Panel.PopupStrata()
    local ah = AuctionHouseFrame
    if not ah then return Panel.POPUP_STRATA end
    local ok, top = pcall(W.ScanLayers, ah, 4000)
    local s = ok and W.TopStrata(top) or nil
    local base = W.StrataRank(Panel.POPUP_STRATA)
    if not s or W.StrataRank(s) < base then return Panel.POPUP_STRATA end
    return W.STRATA[math.min(W.StrataRank(s) + 1, W.StrataRank("FULLSCREEN_DIALOG"))]
end

--- 패널에서 여는 작은 창 w 를 경매장 창 위에 둔다: UIParent 의 자식이라 경매장 창·패널의 층이 바뀌어도 따라 내려가지
--- 않고, 층을 고정해 둔다(이 클라이언트에 있으면). 열 때마다 Panel.LiftPopup.
function Panel.SetupPopup(w)
    w:SetToplevel(true)
    if w.SetFixedFrameStrata then
        w:SetFrameStrata(Panel.POPUP_STRATA)
        w:SetFixedFrameStrata(true)
    end
    w:HookScript("OnShow", function(self) Panel.LiftPopup(self) end)
end

--- 열 때: 패널(경매장 창)과 같은 크기 비율, 경매장 창보다 위의 층(Panel.PopupStrata), 그 층의 맨 위.
function Panel.LiftPopup(w)
    local f = Panel.frame
    local fs = f and f:GetEffectiveScale()
    local us = UIParent:GetEffectiveScale()
    if type(fs) == "number" and type(us) == "number" and fs > 0 and us > 0 then w:SetScale(fs / us) end
    local want = Panel.PopupStrata()
    if w:GetFrameStrata() ~= want then
        if w.SetFixedFrameStrata then w:SetFixedFrameStrata(false) end
        w:SetFrameStrata(want)
        if w.SetFixedFrameStrata then w:SetFixedFrameStrata(true) end
    end
    w:Raise()
    W.NoteLayer("popup", W.FrameName(w) .. " " .. tostring(w:GetFrameStrata()))
end

--- 패널이 닫히면(경매장을 닫았거나 패널을 껐을 때) 작은 창도 닫는다.
function Panel.HidePopups()
    if Panel.rules then Panel.rules:Hide() end
    if Panel.matPicker then Panel.matPicker:Hide() end
end

function Panel.CreateRules()
    if Panel.rules then return Panel.rules end
    local f = Panel.frame
    if not f then return nil end
    local down = Panel.RULES_FIND_H              -- 찾을 장비 세 줄 아래로 0.6.24 의 창을 내린다
    local r = CreateFrame("Frame", "DustFlipBuyRules", UIParent, "BasicFrameTemplateWithInset")
    r:SetSize(WIDTH - 24, 300 + down)
    r:SetPoint("BOTTOMRIGHT", f.rulesBtn, "TOPRIGHT", 0, 4)
    r:SetFrameStrata(Panel.POPUP_STRATA)  -- 패널의 매물 줄 위에 겹친다(아래 재료 고르기 창과 같은 까닭)
    Panel.SetupPopup(r)
    r:EnableMouse(true)
    if r.TitleText then r.TitleText:SetText(L.RULES_TITLE) end
    if UISpecialFrames then table.insert(UISpecialFrames, "DustFlipBuyRules") end

    local V, LIM = ns.Valuation, Panel.RULE_LIMITS
    local function dealsChanged() ns.Fire("DF_DEALS") end
    -- 찾을 장비 1: 종류. 등급 칸(패널)과 같은 꼴: "종류" 뒤에 체크 칸.
    local findTop = -Panel.RULES_FIND_TOP
    r.classLabel = W.Text(r, "GameFontNormalSmall")
    r.classLabel:SetPoint("TOPLEFT", 14, findTop - 6)
    r.classLabel:SetText(L.RULES_CLASS)
    r.class = {}
    local prev = r.classLabel
    for i, c in ipairs(ns.GearScan.CLASSES) do
        local chk = W.Check(r, c == ns.Data.CLASS_ARMOR and L.RULES_ARMOR or L.RULES_WEAPON,
            function() return V.WantedClass(c) end, function(v) V.SetWantedClass(c, v) end)
        chk:SetPoint("LEFT", prev, "RIGHT", i == 1 and 4 or 10, -1)
        prev = chk.label
        r.class[V.CLASS_KEY[c]] = chk
    end
    -- 찾을 장비 2: 템렙 범위 [-] 아래 끝 [+] ~ [-] 위 끝 [+]. 위 끝은 100 다음이 "제한 없음"(저장값 0). 한쪽을 넘기면
    -- 다른 쪽이 따라간다(아래 끝 ≤ 위 끝).
    local lv = LIM.ilvl
    local noLimit = lv.max + lv.step
    local levelY = findTop - 26
    r.levelLabel = W.Text(r, "GameFontNormalSmall")
    r.levelLabel:SetPoint("TOPLEFT", 14, levelY - 5)
    r.levelLabel:SetText(L.COL_ILVL)
    r.maxLevel = W.Stepper(r, 140, {
        get = function() local _, hi = V.LevelRange() return hi > 0 and hi or noLimit end,
        set = function(v)
            ns.db.ahMaxItemLevel = v >= noLimit and 0 or v
            if v < noLimit and V.LevelRange() > v then ns.db.ahMinItemLevel = v end
        end,
        text = function(v) return v >= noLimit and L.RULES_NO_LIMIT or tostring(v) end,
        min = lv.min, max = noLimit, step = lv.step, big = lv.big, changed = dealsChanged, tip = L.RULES_STEP_TIP,
    })
    r.maxLevel:SetPoint("TOPRIGHT", r, "TOPRIGHT", -14, levelY)
    r.levelTo = W.Text(r, "GameFontHighlight")
    r.levelTo:SetPoint("RIGHT", r.maxLevel, "LEFT", -4, 0)
    r.levelTo:SetText("~")
    r.minLevel = W.Stepper(r, Panel.RULES_LEVEL_W, {
        get = function() return (V.LevelRange()) end,
        set = function(v)
            ns.db.ahMinItemLevel = v
            local _, hi = V.LevelRange()
            if hi > 0 and hi < v then ns.db.ahMaxItemLevel = v end
        end,
        text = tostring,
        min = lv.min, max = lv.max, step = lv.step, big = lv.big, changed = dealsChanged, tip = L.RULES_STEP_TIP,
    })
    r.minLevel:SetPoint("RIGHT", r.levelTo, "LEFT", -4, 0)
    -- 찾을 장비 3: 기준 밖 매물 숨기기(기본 끔). 목록에 초록 가격 매물만 남는다(지금 살피는 매물은 둔다).
    r.hide = W.Check(r, L.RULES_HIDE, function() return ns.db.hideOverCap end,
        function(v) ns.db.hideOverCap = v and true or false ns.Fire("DF_DEALS") end)
    r.hide:SetPoint("TOPLEFT", 8, levelY - 24)

    r.intro = W.Text(r, "GameFontHighlightSmall")
    r.intro:SetPoint("TOPLEFT", 12, -28 - down)
    r.intro:SetPoint("RIGHT", r, "RIGHT", -12, 0)
    r.intro:SetWordWrap(true)
    r.intro:SetText(L.RULES_INTRO)

    r.salv = W.Check(r, ns.Disenchant.SalvagerTag(14) .. L.CHK_SALVAGER, function() return ns.db.salvager end,
        function(v) ns.Valuation.SetSalvager(v) end, L.OPT_SALVAGER_TIP)
    r.salv:SetPoint("TOPLEFT", 8, -60 - down)

    local function changed() ns.Fire("DF_PRICES") end
    local function row(y, label, tip, opts)
        local fs = W.Text(r, "GameFontNormalSmall")
        fs:SetPoint("TOPLEFT", 14, y - 5)
        fs:SetText(label)
        W.Hover(r, fs, function(h)
            GameTooltip:SetOwner(h, "ANCHOR_RIGHT")
            GameTooltip:SetText(fs:GetText() or label, 1, 1, 1)     -- 이름은 기준 열을 따라 바뀐다
            GameTooltip:AddLine(tip, nil, nil, nil, true)
            GameTooltip:Show()
        end)
        opts.changed, opts.tip = changed, L.RULES_STEP_TIP
        local st = W.Stepper(r, 140, opts)
        st:SetPoint("TOPRIGHT", r, "TOPRIGHT", -14, y)
        st.label = fs
        return st
    end
    r.cap = row(-92 - down, L.RULES_CAP, L.RULES_CAP_TIP, {
        get = function() return ns.Buy.CapPercent() end,
        set = function(v) ns.db.capRatio = v / 100 end,
        text = function(v) return string.format("%d%%", v) end,
        min = LIM.cap.min, max = LIM.cap.max, step = LIM.cap.step, big = LIM.cap.big,
    })
    r.profit = row(-118 - down, L.RULES_MIN_PROFIT, L.RULES_MIN_PROFIT_TIP, {
        get = function() return ns.db.minProfit or 0 end,
        set = function(v) ns.db.minProfit = v end,
        text = function(v) return ns.Gold(v) end,
        min = LIM.profit.min, max = LIM.profit.max, step = LIM.profit.step, big = LIM.profit.big,
    })
    -- 한 개 최대 가격: 맨 위(500g) 다음 칸이 "제한 없음"(저장값 0)
    local top = LIM.price.max + LIM.price.step
    r.price = row(-144 - down, L.RULES_MAX_PRICE, L.RULES_MAX_PRICE_TIP, {
        get = function() local m = ns.db.maxPrice or 0 return m > 0 and m or top end,
        set = function(v) ns.db.maxPrice = v >= top and 0 or v end,
        text = function(v) return v >= top and L.RULES_NO_LIMIT or ns.Gold(v) end,
        min = LIM.price.min, max = top, step = LIM.price.step, big = LIM.price.big,
    })

    r.example = W.Text(r, "GameFontHighlightSmall")
    r.example:SetPoint("TOPLEFT", 14, -174 - down)
    r.example:SetPoint("RIGHT", r, "RIGHT", -12, 0)
    r.example:SetWordWrap(true)                              -- 한 줄이면 끝(15g 예)이 잘렸다
    r.count = W.Text(r, "GameFontNormalSmall")
    r.count:SetPoint("TOPLEFT", r.example, "BOTTOMLEFT", 0, -6)
    r.count:SetPoint("RIGHT", r, "RIGHT", -12, 0)
    r.count:SetWordWrap(true)                                -- 숨긴 수(v0.6.25)가 붙으면 긴 언어는 두 줄
    r.blocked = W.Text(r, "GameFontHighlightSmall")
    r.blocked:SetPoint("TOPLEFT", r.count, "BOTTOMLEFT", 0, -4)
    r.blocked:SetPoint("RIGHT", r, "RIGHT", -12, 0)
    r.blocked:SetWordWrap(true)
    r.defaults = W.FitButton(W.Button(r, L.BTN_DEFAULTS, 70, 20, function() Panel.ResetRules() end), 70)
    r.defaults:SetPoint("BOTTOMRIGHT", r, "BOTTOMRIGHT", -10, 10)
    W.Tip(r.defaults, L.BTN_DEFAULTS, function()
        local D = ns.DEFAULTS
        return string.format(L.RULES_SUMMARY_FMT, math.floor(D.capRatio * 100 + 0.5), ns.Gold(D.minProfit),
            D.maxPrice > 0 and ns.Gold(D.maxPrice) or L.RULES_NO_LIMIT)
    end)
    r:Hide()
    Panel.rules = r
    return r
end

--- 구매 기준 창의 값·예시·개수를 다시 그린다(창이 떠 있을 때만).
function Panel.RefreshRules()
    local r = Panel.rules
    if not (r and r:IsShown()) then return end
    for _, c in pairs(r.class) do c:Sync() end
    r.minLevel:Sync()
    r.maxLevel:Sync()
    r.hide:Sync()
    r.salv:Sync()
    r.cap:Sync()
    r.profit:Sync()
    r.price:Sync()
    local salv = ns.db.salvager
    r.cap.label:SetText(salv and L.RULES_CAP_SALV or L.RULES_CAP)
    r.profit.label:SetText(salv and L.RULES_MIN_PROFIT_SALV or L.RULES_MIN_PROFIT)
    local V, parts = ns.Valuation, {}
    for _, value in ipairs(Panel.RULE_EXAMPLES) do
        parts[#parts + 1] = ns.Gold(value)
        parts[#parts + 1] = ns.GoldDown(V.Cap(value))
    end
    r.example:SetText(string.format(L.RULES_EXAMPLE_FMT, unpack(parts)))
    -- 기준 밖 매물(흰 가격)이 걸린 조건별 개수. 한 매물이 여럿에 걸릴 수 있다. 숨긴 매물도 센다.
    local shown = Panel.Deals()
    local deals, under, n = shown.all, 0, { 0, 0, 0 }
    for _, d in ipairs(deals) do
        if buyable(d) then
            under = under + 1
        else
            local ratio, profit, max = V.Fails(d.ev.value, d.price)
            if ratio then n[1] = n[1] + 1 end
            if profit then n[2] = n[2] + 1 end
            if max then n[3] = n[3] + 1 end
        end
    end
    local count = string.format(L.RULES_COUNT_FMT, #deals, under)
    if #deals > #shown then count = count .. " · " .. string.format(L.DEALS_HIDDEN_FMT, #deals - #shown) end
    r.count:SetText(count)
    local why = {}
    for i, fmt in ipairs({ L.RULES_BLOCKED_RATIO_FMT, L.RULES_BLOCKED_PROFIT_FMT, L.RULES_BLOCKED_MAX_FMT }) do
        if n[i] > 0 then why[#why + 1] = string.format(fmt, n[i]) end
    end
    r.blocked:SetText(#why > 0 and string.format(L.RULES_BLOCKED_FMT, table.concat(why, " · ")) or "")
end

--- 구매 기준을 기본값으로(상한 90% · 최소 이익 0.5골드 · 한 개 최대 10골드, v0.6.16).
function Panel.ResetRules()
    local D = ns.DEFAULTS
    ns.db.capRatio, ns.db.minProfit, ns.db.maxPrice = D.capRatio, D.minProfit, D.maxPrice
    ns.Fire("DF_PRICES")
    Panel.RefreshRules()
end

--- 구매 기준 창 여닫기. show 가 nil 이면 지금과 반대로. 경매장 패널이 없으면(경매장 밖) 아무것도 안 한다.
--- 재료 고르기 창과는 하나씩만 띄운다(하나를 열면 다른 하나는 닫는다).
function Panel.ToggleRules(show)
    local r = Panel.CreateRules()
    if not r then return false end
    if show == nil then show = not r:IsShown() end
    if show then
        if Panel.matPicker then Panel.matPicker:Hide() end
        r:Show()
        Panel.RefreshRules()
    else
        r:Hide()
    end
    return true
end

------------------------------------------------------------------ 재료 고르기 창(v0.6.13)
-- [재료] 왼쪽 톱니로 여닫는 창. 재료 스캔([재료]·[전체]·자동 갱신)에서 시세를 받을 재료를 고른다. 재료 하나에
-- 0.5초쯤 걸리므로(요청 기록: 24종에 14초) 사지 않는 낮은 템렙의 재료를 끄면 스캔이 그만큼 빨라진다. 끈 재료는
-- 마지막으로 받은 시세를 그대로 쓴다(AH/Prices.lua "스캔할 재료").
-- 맨 위에 설정 두 줄(급등 재료 낮춰 셈, 낚시 의심이면 판매 잠깐 막기 + 기준 %)과 끌 재료 추천 한 줄(Prices.Recommend:
-- 최근 구매가 거의 없는 템렙의 재료, 영웅을 찾지 않으면 마력의 결정체). 추천한 줄은 주황 바탕으로 칠하고, 추천 글에
-- 마우스를 올리면 까닭과 템렙별 구매 금액이 나온다. 무엇을 끌지 모르는 사람도 [추천대로] 한 번이면 된다.
-- 설명은 툴팁에만 둔다. 2026-12-16 사용자: "앞으로 재료들도 점점 늘어날 예정이니까 지금 쓸모없는 줄들을 좀 절약하고
-- 공간을 확보해봐. 지금도 문장들이 살짝 긴거같아" → 급등 칸 밑 설명, 안내 글, 추천 까닭(모두 4줄)을 툴팁으로 옮겼다.
-- 줄은 낮은 재료부터(Data.MATERIALS_BY_LEVEL): 체크, 아이콘, 이름, 나오는 템렙, 지금 시세. 열 제목(재료·템렙·시세)은
-- 맨 위에 한 번만 적는다. 줄 어디를 눌러도 그 줄만 바뀐다. 위 줄까지 함께 바꾸던 Shift+클릭은 2026-12-16에 뺐다
-- (사용자: "만든 나도 뭔 기능인지 모르겠어, 굳이 싶어").
-- 창은 패널 왼쪽(기본 경매장 창 위)에 패널 위 끝에 맞춰 뜬다. 24줄에 추천 글까지 있어 키가 커서, [재료] 아래에 띄우면
-- 패널 아래로 넘쳤다.
Panel.MATSEL_W = 380
Panel.MATSEL_ROW_H = 15
-- 설정 두 줄(급등 칸, 낚시 칸 + 기준)은 창 맨 위, 제목 줄 바로 아래. 그 아래에 추천 글·재료 줄.
Panel.SPIKE_X = 8           -- 체크 칸 왼쪽(재료 줄의 체크 칸과 같은 줄)
Panel.SPIKE_TOP = 25        -- 창 위 끝에서 첫 체크 칸 위 끝까지(제목 줄 아래)
Panel.SET_ROW = 22          -- 설정 줄 사이: 체크 칸 위 끝에서 다음 체크 칸 위 끝까지(체크 칸 24 - 겹침 2)
Panel.CHECK_SIZE = 24       -- 체크 칸 크기(W.Check, 가로·세로)
Panel.SET_GAP = 2           -- 마지막 체크 칸 아래 끝에서 추천 글 위 끝까지
Panel.REC_X = 12            -- 추천 글 왼쪽
Panel.BAIT_STEP_W = 96      -- 낚시 기준 칸 [-] 50% [+] 폭(설정 창과 같음)
Panel.BAIT_STEP_GAP = 8     -- 낚시 칸 글자 끝에서 기준 칸까지
Panel.BAIT_RIGHT = 10       -- 기준 칸 오른쪽 끝에서 창 오른쪽 끝까지(재료 줄과 같음)
Panel.GEAR_ICON = "Interface\\Icons\\INV_Misc_Gear_01"
Panel.REC_TINT = { 1, 0.5, 0.1, 0.22 }   -- 추천한 줄의 바탕(주황)

--- [재료] 왼쪽 톱니 버튼.
function Panel.MatPickerButton(parent)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(20, 20)
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetAllPoints()
    b.icon:SetTexture(Panel.GEAR_ICON)
    b.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    b:SetScript("OnClick", function() Panel.ToggleMatPicker() end)
    W.Tip(b, L.MATSEL_TITLE, function()
        return string.format(L.MATSEL_BTN_TIP_FMT, #ns.Prices.ScanList(), #ns.Data.MATERIALS)
    end)
    return b
end

--- 템렙 범위 글자: "41~45", 끝이 없으면 "56+". 열 제목("템렙")은 창 맨 위에 한 번만 적는다.
local function rangeText(lo, hi)
    if hi >= 999 then return string.format(L.MATSEL_LEVEL_UP_FMT, lo) end
    return string.format(L.MATSEL_LEVEL_FMT, lo, hi)
end

--- 재료가 나오는 템렙: "41~45", "56+".
function Panel.MatLevelText(id)
    local r = ns.Data.MAT_LEVELS[id]
    if not r then return "" end
    return rangeText(r[1], r[2])
end

--- 재료 한 줄을 누름: 그 줄만 켜고 끈다(Shift 를 눌러도 같다).
function Panel.ClickMat(id)
    local P = ns.Prices
    P.SetSelected(id, not P.Selected(id))
    Panel.RefreshMatPicker()
end

--- 재료 한 줄의 툴팁: 이름, 나오는 템렙, 시세(매물 수·본 때), 추천, 지금 상태와 누르면 할 일.
function Panel.MatTip(row)
    local id, P = row.mat.id, ns.Prices
    GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
    GameTooltip:SetText(ns.IconTag(id) .. ns.ItemName(id), 1, 1, 1)
    -- 유연한 자연의 정수는 템렙이 아니라 정해진 지역의 영웅템에서 나온다(v0.6.22)
    local from = id == ns.Data.EXTRA.nature and L.MATSEL_FROM_NATURE
        or string.format(L.MATSEL_FROM_FMT, Panel.MatLevelText(id))
    GameTooltip:AddLine(from, nil, nil, nil, true)
    local price, _, seen, _, rec = P.Get(id)
    if price then
        local units = rec and type(rec.units) == "number" and string.format(L.MATSEL_UNITS_FMT, rec.units) or ""
        GameTooltip:AddLine(string.format(L.MATSEL_PRICE_FMT, ns.Money(price), units, ns.Age(seen)), 1, 1, 1, true)
    else
        GameTooltip:AddLine(L.MATSEL_NO_PRICE, 1, 0.6, 0.25, true)
    end
    local advice = Panel.matRec
    if advice and advice.off[id] then GameTooltip:AddLine(L.MATSEL_ROW_REC, 1, 0.6, 0.25, true) end
    if P.Selected(id) then
        GameTooltip:AddLine(L.MATSEL_ON_TIP, 0.3, 1, 0.3, true)
    else
        GameTooltip:AddLine(L.MATSEL_OFF_TIP, 0.7, 0.7, 0.7, true)
    end
    GameTooltip:Show()
end

--- 추천 글(금색 한 줄): 몇 종을 끄면 스캔이 몇 초가 되는지. 까닭은 툴팁에 둔다(Panel.RecWhy. 2026-12-16 줄 아끼기:
--- 전에는 회색 까닭이 그 아래 한두 줄을 더 차지했다).
function Panel.RecText(rec)
    if (rec.n or 0) <= 0 then return "|cffffd100" .. L.MATSEL_REC_NONE .. "|r" end
    local secs = math.ceil((#ns.Data.MATERIALS - rec.n) * ns.Prices.SECS_PER_MAT)
    return "|cffffd100" .. string.format(L.MATSEL_REC_FMT, rec.n, secs) .. "|r"
end

--- 추천의 까닭(추천 글 툴팁의 첫 줄들): 어느 템렙까지 끄는지와 그 구매 금액 비율(또는 왜 템렙은 권하지 않는지),
--- 영웅 등급을 찾지 않으면 마력의 결정체.
function Panel.RecWhy(rec)
    local P = ns.Prices
    local why = {}
    if rec.level then
        why[#why + 1] = string.format(L.MATSEL_WHY_LEVEL_FMT, P.REC_DAYS, rec.buys, rec.level, P.PctText(rec.share))
    elseif rec.low then
        why[#why + 1] = string.format(L.MATSEL_WHY_LOW_FMT, P.REC_DAYS, rec.low, P.PctText(rec.lowShare))
    else
        why[#why + 1] = string.format(L.MATSEL_WHY_FEW_FMT, P.REC_DAYS, rec.buys, P.REC_MIN)
    end
    if rec.epic then why[#why + 1] = L.MATSEL_WHY_EPIC end
    return why
end

--- 추천 글 툴팁: 까닭(Panel.RecWhy, 본 구매 수 포함), 템렙 구간마다 구매 금액 비율(추천한 구간은 주황), 추천하는 규칙.
function Panel.RecTip(owner)
    local P = ns.Prices
    local rec = Panel.matRec or P.Recommend()
    GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
    GameTooltip:SetText(L.MATSEL_REC_TIP_TITLE, 1, 1, 1)
    for _, line in ipairs(Panel.RecWhy(rec)) do GameTooltip:AddLine(line, nil, nil, nil, true) end
    if (rec.buys or 0) > 0 then
        for _, b in ipairs(rec.bands or {}) do
            local cut = rec.level ~= nil and b.hi <= rec.level
            GameTooltip:AddLine(string.format(L.MATSEL_REC_BAND_FMT, rangeText(b.lo, b.hi), P.PctText(b.share),
                P.PctText(b.cum)), cut and 1 or 0.85, cut and 0.6 or 0.85, cut and 0.25 or 0.85)
        end
    end
    GameTooltip:AddLine(string.format(L.MATSEL_REC_RULE_FMT, P.PctText(P.REC_SHARE)), 0.7, 0.7, 0.7, true)
    GameTooltip:AddLine(L.MATSEL_REC_REFRESH, 0.7, 0.7, 0.7, true)
    GameTooltip:Show()
end

function Panel.CreateMatPicker()
    if Panel.matPicker then return Panel.matPicker end
    local f = Panel.frame
    if not f then return nil end
    local ROW, mats, MW = Panel.MATSEL_ROW_H, ns.Data.MATERIALS_BY_LEVEL, Panel.MATSEL_W
    local m = CreateFrame("Frame", "DustFlipMatPicker", UIParent, "BasicFrameTemplateWithInset")
    m:SetWidth(MW)
    m:SetPoint("TOPRIGHT", f, "TOPLEFT", -2, 0)
    m:SetFrameStrata(Panel.POPUP_STRATA)
    Panel.SetupPopup(m)
    m:SetClampedToScreen(true)
    m:EnableMouse(true)
    if m.TitleText then m.TitleText:SetText(L.MATSEL_TITLE) end
    if UISpecialFrames then table.insert(UISpecialFrames, "DustFlipMatPicker") end

    -- 급등 재료 낮춰 셈(v0.6.17): 설정 창·/df spike 에만 있던 켜고 끄기를 여기에도 둔다(같은 설정 spikeGuard). 이 창의
    -- 시세 칸도 이 설정을 따른다. 툴팁은 설정 창과 같은 자세한 규칙. 2026-12-15 사용자: 재료 고르기 창에서 켜고 끄게.
    -- 처음엔 재료 줄 아래에 두었더니 "아래 있어서 안 보였어. 맨 위로 올려줘" → 제목 줄 바로 아래. 칸 밑의 회색 설명
    -- ("사재기로 인한 손실을 막는 보정…")은 2026-12-16에 줄을 아끼려고 뺐다(같은 뜻이 툴팁 첫 줄에 있다).
    m.spike = W.Check(m, L.MATSEL_SPIKE, function() return ns.Prices.GuardOn() end,
        function(v) ns.Prices.SetGuard(v) end, L.OPT_SPIKE_TIP)
    m.spike:SetPoint("TOPLEFT", m, "TOPLEFT", Panel.SPIKE_X, -Panel.SPIKE_TOP)
    -- 낚시 의심이면 판매 잠깐 막기(v0.6.24, UI/SellGuard.lua): 설정 창 "재료 판매"와 같은 설정(sellGuard). 2026-12-16
    -- 사용자: 이 창에서도 켜고 끄고 기준을 바꾸게. 칸 글자 오른쪽에 기준 [-] 50% [+](5%씩, 휠도 됨).
    local SG = ns.SellGuard
    m.bait = W.Check(m, L.OPT_BAIT, function() return SG.Enabled() end, function(v) SG.SetEnabled(v) end,
        function() return SG.CheckTip() end)
    m.bait:SetPoint("TOPLEFT", m.spike, "TOPLEFT", 0, -Panel.SET_ROW)
    m.baitDrop = W.Stepper(m, Panel.BAIT_STEP_W, SG.StepperOpts())
    m.baitDrop:SetPoint("LEFT", m.bait.label, "RIGHT", Panel.BAIT_STEP_GAP, -1)

    -- 추천 글: 금색 한 줄, 마우스를 올리면 까닭과 템렙별 금액. 폭을 정해 두어(SetWidth) 긴 언어에서 접혀도 높이를
    -- 바로 안다(RefreshMatPicker 가 창 키를 맞춘다).
    m.rec = W.Text(m, "GameFontHighlightSmall")
    m.rec:SetPoint("TOPLEFT", m.bait, "BOTTOMLEFT", Panel.REC_X - Panel.SPIKE_X, -Panel.SET_GAP)
    m.rec:SetWidth(MW - 24)
    m.rec:SetWordWrap(true)
    m.recHover = W.Hover(m, m.rec, function(h) Panel.RecTip(h) end)

    m.rows = {}
    local prev
    for i, mat in ipairs(mats) do
        local row = W.ItemRow(m, ROW, { 40, 44 })       -- 템렙, 시세
        if prev then
            row:SetPoint("TOPLEFT", prev, "BOTTOMLEFT", 0, 0)
        else
            row:SetPoint("TOPLEFT", m.rec, "BOTTOMLEFT", -2, -20)     -- 사이에 열 제목 줄
        end
        row:SetPoint("RIGHT", m, "RIGHT", -10, 0)
        row:RegisterForClicks("LeftButtonUp")
        row.tint = row:CreateTexture(nil, "BACKGROUND")
        row.tint:SetAllPoints()
        row.tint:SetColorTexture(unpack(Panel.REC_TINT))
        row.tint:Hide()
        -- 체크 칸은 패널의 다른 체크 칸과 같은 그림(UICheckButtonTemplate). 마우스는 줄이 받는다.
        row.box = CreateFrame("CheckButton", nil, row, "UICheckButtonTemplate")
        row.box:SetSize(ROW + 3, ROW + 3)
        row.box:SetPoint("LEFT", -2, 0)
        row.box:EnableMouse(false)
        row.icon:ClearAllPoints()
        row.icon:SetPoint("LEFT", row.box, "RIGHT", 1, 0)
        row.mat = mat
        row:SetScript("OnClick", function() Panel.ClickMat(mat.id) end)
        row:SetScript("OnEnter", function(self) Panel.MatTip(self) end)
        row:SetScript("OnLeave", function() GameTooltip:Hide() end)
        m.rows[i] = row
        prev = row
    end
    -- 열 제목: 맨 위에 한 번(줄마다 "템렙"을 적지 않는다)
    local first = m.rows[1]
    m.headName = W.Text(m, "GameFontNormalSmall")
    m.headName:SetPoint("BOTTOMLEFT", first.name, "TOPLEFT", 0, 4)
    m.headName:SetText(L.MATSEL_HEAD_NAME)
    m.headLevel = W.Text(m, "GameFontNormalSmall", "RIGHT")
    m.headLevel:SetPoint("BOTTOMRIGHT", first.cols[1], "TOPRIGHT", 0, 4)
    m.headLevel:SetText(L.MATSEL_HEAD_LEVEL)
    m.headPrice = W.Text(m, "GameFontNormalSmall", "RIGHT")
    m.headPrice:SetPoint("BOTTOMRIGHT", first.cols[2], "TOPRIGHT", 0, 4)
    m.headPrice:SetText(L.MATSEL_HEAD_PRICE)

    m.all = W.FitButton(W.Button(m, L.MATSEL_ALL, 72, 20, function()
        ns.Prices.SelectAll()
        Panel.RefreshMatPicker()
    end), 72)
    m.all:SetPoint("BOTTOMRIGHT", m, "BOTTOMRIGHT", -10, 10)
    m.recBtn = W.FitButton(W.Button(m, L.MATSEL_RECOMMEND, 72, 20, function()
        ns.Prices.ApplyRecommend()
        Panel.RefreshMatPicker()
    end), 72)
    m.recBtn:SetPoint("RIGHT", m.all, "LEFT", -4, 0)
    W.Tip(m.recBtn, L.MATSEL_RECOMMEND, L.MATSEL_RECOMMEND_TIP)
    m.count = W.Text(m, "GameFontNormalSmall")
    m.count:SetPoint("BOTTOMLEFT", 14, 15)
    m.count:SetPoint("RIGHT", m.recBtn, "LEFT", -6, 0)
    m:SetHeight(560)
    m:Hide()
    Panel.matPicker = m
    return m
end

--- 낚시 칸 글자가 길면(긴 언어) [-] 50% [+]가 창 밖으로 밀리지 않게 글자를 남은 폭으로 자른다(한 줄, "…". 툴팁
--- 제목에는 다 있음). 글 폭을 모르면(게임 밖) 그대로 둔다. 열 때마다 본다(글꼴이 늦게 잡혀 처음엔 0일 수 있음).
-- @return number|nil 자른 폭
function Panel.FitBaitLabel(m)
    local label = m.bait.label
    local w = label.GetStringWidth and tonumber(label:GetStringWidth())
    local avail = Panel.MATSEL_W - Panel.SPIKE_X - Panel.CHECK_SIZE - 1 - Panel.BAIT_STEP_GAP - Panel.BAIT_STEP_W
        - Panel.BAIT_RIGHT
    if not w or w <= avail then return nil end
    label:SetWordWrap(false)
    label:SetWidth(avail)
    return avail
end

--- 글의 높이(접힌 줄까지). 모르면 fallback.
local function textHeight(fs, fallback)
    local h = fs.GetStringHeight and fs:GetStringHeight()
    if type(h) ~= "number" or h <= 0 then return fallback end
    return h
end

--- 재료 고르기 창의 추천·체크·시세·개수를 다시 그린다(창이 떠 있을 때만).
function Panel.RefreshMatPicker()
    local m = Panel.matPicker
    if not (m and m:IsShown()) then return end
    local P, n = ns.Prices, 0
    local rec = P.Recommend()
    Panel.matRec = rec
    m.rec:SetText(Panel.RecText(rec))
    if rec.n > 0 then m.recBtn:Enable() else m.recBtn:Disable() end
    for _, row in ipairs(m.rows) do
        local id = row.mat.id
        local on = P.Selected(id)
        if on then n = n + 1 end
        row.box:SetChecked(on)
        if rec.off[id] then row.tint:Show() else row.tint:Hide() end
        row.icon:SetTexture(ns.ItemIcon(id) or W.QUESTION_ICON)
        row.icon:SetDesaturated(not on)
        row.name:SetText(ns.ItemName(id))
        row.cols[1]:SetText(Panel.MatLevelText(id))
        local price = P.Get(id)
        row.cols[2]:SetText(price and ns.Gold(price) or "-")
        local c = on and 1 or 0.5
        row.name:SetTextColor(c, c, c)
        row.cols[1]:SetTextColor(on and 0.8 or 0.5, on and 0.8 or 0.5, on and 0.8 or 0.5)
        row.cols[2]:SetTextColor(c, c, c)
    end
    m.count:SetText(string.format(L.MATSEL_COUNT_FMT, n, #m.rows, math.ceil(n * P.SECS_PER_MAT)))
    m.spike:Sync()      -- 설정 창·/df spike 로 바꿨을 때도 맞춘다
    m.bait:Sync()       -- 설정 창에서 바꿨을 때도
    m.baitDrop:Sync()
    Panel.FitBaitLabel(m)
    -- 창 키: 설정 두 줄(제목 줄 아래 + 줄 사이 + 체크 칸) + 띄움 + 추천 글 + 열 제목 20 + 줄 + 아래 버튼 줄 40
    m:SetHeight(Panel.SPIKE_TOP + Panel.SET_ROW + Panel.CHECK_SIZE + Panel.SET_GAP + textHeight(m.rec, 12) + 20
        + #m.rows * Panel.MATSEL_ROW_H + 40)
end

--- 재료 고르기 창 여닫기. show 가 nil 이면 지금과 반대로. 경매장 패널이 없으면 아무것도 안 한다.
function Panel.ToggleMatPicker(show)
    local m = Panel.CreateMatPicker()
    if not m then return false end
    if show == nil then show = not m:IsShown() end
    if show then
        if Panel.rules then Panel.rules:Hide() end
        m:Show()
        Panel.RefreshMatPicker()
        C_Timer.After(0, Panel.RefreshMatPicker)     -- 글이 자리를 잡은 뒤 창 키를 다시 맞춘다
    else
        m:Hide()
    end
    return true
end

--- 매물을 고른다: 그 아이템의 경매 목록을 받고(기본 창은 그대로), 구매 대상으로 둔다(B.Pick).
--- 고른 매물이 새 자리가 되어, 다음 매물은 그 아래에서부터 처음부터 따라간다.
function Panel.Select(deal)
    ns.Buy.Pick(deal)
    Panel.RefreshBuy()
end

--- 패널 켜기/끄기. show 가 nil 이면 지금과 반대로.
--- 경매장이 닫혀 있으면 다음에 열 때 패널을 띄울지만 정해 둔다.
function Panel.Toggle(show)
    local f = ns.AuctionHouseOpen() and Panel.Create() or nil
    if show == nil then
        if f then show = not f:IsShown() else show = not ns.db.panel.shown end
    end
    ns.db.panel.shown = show and true or false
    if f then
        if show then f:Show() Panel.Refresh() else f:Hide() end
    else
        ns.Print(show and L.PANEL_NEXT_ON or L.PANEL_NEXT_OFF)
    end
    Panel.PaintTab()
end

------------------------------------------------------------------ 경매장 창 아래 [DustFlip] 탭
-- 다른 애드온의 탭처럼 경매장 창 아래 탭 줄에 붙는다. 다만 화면을 바꾸는 진짜 탭이 아니라 패널을 켜고 끄는 단추라서,
-- 블리자드 탭 목록(AuctionHouseFrame.Tabs)에는 넣지 않는다(넣으면 경매장의 탭 전환에 끼어든다).
-- 자리는 경매장 창을 열 때마다, 창 아래에 매달린 탭들 중 가장 오른쪽 탭 바로 옆으로 다시 잡는다.

--- 경매장 창 아래에 매달린 탭 같은 버튼인가(위 끝이 창 아래 끝 근처, 탭 높이).
local function hangsBelow(fr, ahBottom)
    if not (fr.IsShown and fr:IsShown() and fr.GetTop and fr.GetRight and fr.GetHeight) then return false end
    local top, right, h = W.Plain(fr:GetTop()), W.Plain(fr:GetRight()), W.Plain(fr:GetHeight())   -- 비밀값은 nil
    if not (top and right and h) then return false end
    return top <= ahBottom + 16 and top >= ahBottom - 16 and h >= 12 and h <= 48
end

--- fr 이 target 을 기준점으로 쓰는가(서로 기대면 기준점이 꼬여 오류가 난다).
local function anchoredTo(fr, target)
    local n = fr.GetNumPoints and fr:GetNumPoints()
    if type(n) ~= "number" then return false end
    for i = 1, n do
        local _, rel = fr:GetPoint(i)
        if rel == target then return true end
    end
    return false
end

function Panel.CreateTab()
    if Panel.tab then return Panel.tab end
    local ahf = AuctionHouseFrame
    if not ahf then return nil end
    local ok, tab = pcall(CreateFrame, "Button", "DustFlipAHTab", ahf, "PanelTabButtonTemplate")
    local isTab = ok and tab ~= nil
    if not isTab then
        tab = CreateFrame("Button", "DustFlipAHTabButton", ahf, "UIPanelButtonTemplate")
        tab:SetSize(90, 22)
    end
    tab:SetText(L.PANEL_TITLE)
    if isTab then
        if PanelTemplates_TabResize then pcall(PanelTemplates_TabResize, tab, 0) end
        if PanelTemplates_DeselectTab then pcall(PanelTemplates_DeselectTab, tab) end
    end
    tab:SetScript("OnClick", function()
        Panel.Toggle()
        if PlaySound and SOUNDKIT and SOUNDKIT.IG_CHARACTER_INFO_TAB then pcall(PlaySound, SOUNDKIT.IG_CHARACTER_INFO_TAB) end
    end)
    W.Tip(tab, L.PANEL_TITLE, function()
        return (Panel.frame and Panel.frame:IsShown()) and L.AH_TAB_TIP_ON or L.AH_TAB_TIP_OFF
    end)
    Panel.tab = tab
    return tab
end

--- 탭 자리: 경매장 창 아래에 매달린 탭(블리자드·다른 애드온) 중 가장 오른쪽 탭 옆. 없으면 창 오른쪽 아래.
--- 탭은 경매장 창의 탭 목록(Tabs)과, 창의 자식·손자 버튼에서 찾는다(다른 애드온은 탭을 담는 틀 안에 둘 수 있다).
function Panel.PlaceTab()
    local tab, ahf = Panel.tab, AuctionHouseFrame
    if not (tab and ahf) then return end
    local ahBottom = W.Plain(ahf:GetBottom())
    local best, bestRight
    if ahBottom then
        local function consider(fr)
            if type(fr) ~= "table" or fr == tab or fr == Panel.frame then return end
            if not hangsBelow(fr, ahBottom) or anchoredTo(fr, tab) then return end
            local r = W.Plain(fr:GetRight())
            if r and (not bestRight or r > bestRight) then best, bestRight = fr, r end
        end
        local tabs = ahf.Tabs
        if type(tabs) == "table" then
            for i = 1, #tabs do consider(tabs[i]) end
        end
        local function scan(fr, depth)
            if not fr.GetChildren then return end
            for _, child in ipairs({ fr:GetChildren() }) do
                if child ~= tab and child ~= Panel.frame then
                    if child.GetObjectType and child:GetObjectType() == "Button" then consider(child) end
                    if depth > 1 then scan(child, depth - 1) end
                end
            end
        end
        scan(ahf, 2)
    end
    tab:ClearAllPoints()
    if best then
        tab:SetPoint("TOPLEFT", best, "TOPRIGHT", 3, 0)
    else
        tab:SetPoint("TOPRIGHT", ahf, "BOTTOMRIGHT", -12, 2)
    end
end

--- 탭 모양: 패널이 켜져 있으면 밝게(흰 글자, 강조), 꺼져 있으면 다른 탭과 같게.
function Panel.PaintTab()
    local tab = Panel.tab
    if not tab then return end
    local on = Panel.frame ~= nil and Panel.frame:IsShown()
    if on then tab:LockHighlight() else tab:UnlockHighlight() end
    local font = on and _G.GameFontHighlightSmall or _G.GameFontNormalSmall
    if font and tab.SetNormalFontObject then tab:SetNormalFontObject(font) end
end

--- 경매장이 열렸다: 패널을 (처음이면 만들어서) 설정대로 보이거나 숨기고, 아래 탭을 붙인다.
local function onOpen(tries)
    local f = Panel.Create()
    if not f then
        if (tries or 0) < 10 then C_Timer.After(0.1, function() onOpen((tries or 0) + 1) end) end
        return
    end
    Panel.CreateTab()
    Panel.PlaceTab()
    C_Timer.After(0.5, Panel.PlaceTab)      -- 다른 애드온이 탭을 늦게 붙여도 그 옆으로 옮긴다
    if Panel.rules then Panel.rules:Hide() end     -- 구매 기준 창은 경매장을 열 때마다 닫힌 채로
    if Panel.matPicker then Panel.matPicker:Hide() end  -- 재료 고르기 창도
    Panel.currentKs, Panel.nextKs = nil, nil
    if ns.db.panel.shown then f:Show() Panel.Refresh() else f:Hide() end
    Panel.PaintTab()
    -- 처음 만든 패널은 이미 보이는 채라 OnShow 가 오지 않는다: 사용법 안내는 여기서도 부른다(두 번 불러도 한 번만 뜸).
    if ns.db.panel.shown and ns.Guide then ns.Guide.Maybe("ah") end
end

------------------------------------------------------------------ 이벤트
--- 매물 목록과 그 아래 버튼 줄을 함께 다시 그린다. 매물이 바뀌면 버튼이 할 일도 바뀐다: 기본 창에서 직접 검색한
--- 목록(다른 창의 찾아보기 결과)은 DF_DEALS 없이 오는데, v0.6.7 은 목록만 다시 그려서 목록에 이득 매물이 110개 떠도
--- 버튼은 앞서 그린 "살 매물 없음"·"이득 매물이 없습니다"에 머물렀다.
local function refreshDeals()
    Panel.RefreshDeals()
    Panel.RefreshBuy()
end

local function soon(what)
    if not (Panel.frame and Panel.frame:IsShown()) then return end
    if what == "deals" then ns.Debounce("panel.deals", 0.2, refreshDeals)
    elseif what == "buy" then ns.Debounce("panel.buy", 0.1, Panel.RefreshBuy)
    elseif what == "stats" then ns.Debounce("panel.stats", 0.2, Panel.RefreshStats)
    else ns.Debounce("panel.all", 0.2, Panel.Refresh) end
end

ns.On("AUCTION_HOUSE_SHOW", function() C_Timer.After(0, onOpen) end)
ns.On("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED", function() soon("deals") end)
ns.On("AUCTION_HOUSE_BROWSE_RESULTS_ADDED", function() soon("deals") end)
ns.On("ITEM_SEARCH_RESULTS_UPDATED", function() soon("buy") end)
ns.On("ITEM_SEARCH_RESULTS_ADDED", function() soon("buy") end)
-- DustFlip 이 물은 아이템 정보·아이템 키 이름(접미사가 붙은 매물 이름)이 왔다(Core/Util.lua "아이템 정보 기다리기")
ns.On("DF_ITEM_INFO", function() soon("deals") end)
ns.On("DF_PRICES", function() soon("all") end)
ns.On("DF_HOUSE", function() soon("all") end)
ns.On("DF_SCAN", function() soon("all") end)           -- 스캔 시작·진행·끝
ns.On("DF_DEALS", function() soon("all") end)          -- 매물이 늘거나 바뀜, 등급 칸을 바꿈
ns.On("DF_BUY", function() soon("buy") end)
ns.On("PLAYER_MONEY", function() soon("buy") end)      -- 예산 = 보유 골드
ns.On("DF_STATS", function() soon("stats") end)
