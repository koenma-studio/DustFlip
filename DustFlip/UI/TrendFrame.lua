-- DustFlip: 시세 추이 창(v0.6.13). 왼쪽은 재료 시세판, 오른쪽은 고른 재료의 일봉 차트와 견줄 값.
-- 경매장 패널의 [시세](v0.6.14)·시세 줄, 설정 창의 [시세 추이], /df 추이(/df trend)로 연다.
-- 보는 차트(v0.6.14): [2주] [4주](날짜별) 또는 [시간대](고른 하루를 시간대별로, TF.PaintHours: [<] 날짜 [>]로 넘기고,
-- 날짜별 차트의 칸을 누르면 그날). 12주는 뺐다(2026-12-14 "고작 게임인데 12주 추이정도는 필요없을거같아").
-- 값은 고치지 않는다(AH/Trend.lua): 주말처럼 진짜로 오른 시세인지, 사재기로 잠깐 튄 시세인지는 이 창을 보고 사용자가
-- 판단한다. 증권 시세판·차트를 따랐다.
--   시세판: 재료마다 지금 시세(마지막 스캔의 경매장 값), 전일비(지금 / 전날 중앙값), 표시(급등 상한으로 낮춰 세는
--     중이면 "급등": 거래소의 변동성 완화 장치처럼 표시만 한다, 지난 시세면 "지난"). 오름은 빨강, 내림은 파랑(한국
--     증권 시세판).
--   차트: 하루에 봉 하나(시가→종가 몸통, 고가·저가 꼬리, 종가가 시가보다 높으면 빨강), 노란 점 = 7일 중앙값(이동평균선),
--     흰 가로줄 = 지금 시세, 아래 막대 = 매물 수(거래량, 평소의 40% 아래면 주황), 토요일·일요일 칸은 파랑·빨강 배경.
--     사재기로 꼬리가 아주 길면 차트가 납작해지지 않게 위를 자른다(잘린 꼬리 끝에 표시, 값은 칸에 마우스를 올리면).
--   아래 글: 전일비, 지난주 같은 요일 대비, 7일 중앙값, 4주 범위, 매물, 요일 효과(2주쯤 쌓이면), 급등 상한.
local _, ns = ...
local L = ns.L
local W = ns.W

local TF = {}
ns.TrendFrame = TF

TF.WIDTH, TF.HEIGHT = 790, 512
TF.ROW_H = 17
TF.LIST_W = 334
TF.CHART = { x = 352, y = -82, w = 370, h = 206 }     -- 봉을 그리는 칸(창 왼쪽 위에서)
TF.UNITS_GAP, TF.UNITS_H = 4, 34                      -- 매물 막대 칸
TF.PERIODS = { 14, 28 }
TF.CLIP = 2.5               -- 차트 위·아래 끝: 보이는 날 중앙값들의 중앙값의 2.5배·2.5분의 1까지
TF.THIN_SHARE = 0.4         -- 매물 막대: 보이는 날 개수 중앙값의 이만큼 아래면 주황(급등 상한의 P.DEEP_SHARE 와 같은 값)
TF.UP = { 0.93, 0.26, 0.26 }
TF.DOWN = { 0.33, 0.56, 1 }
TF.FLAT = { 0.75, 0.75, 0.75 }
TF.MA_COLOR = { 1, 0.82, 0 }
TF.SAT = { 0.3, 0.5, 1, 0.12 }
TF.SUN = { 1, 0.3, 0.3, 0.12 }
TF.UNITS_COLOR = { 0.55, 0.55, 0.55, 0.9 }
TF.UNITS_THIN = { 1, 0.6, 0.2, 0.9 }
TF.NOW_SHADE = { 1, 0.82, 0, 0.12 }   -- 시간대별(오늘): 지금 시각 칸의 바탕(노랑)
TF.HOUR_LABEL_EVERY = 3     -- 시간대별: 시각 글자는 3시간마다

local function hex(c)
    return string.format("ff%02x%02x%02x", c[1] * 255, c[2] * 255, c[3] * 255)
end

------------------------------------------------------------------ 글자
--- 시세 글자: 1g 이상 "5.40g", 그 아래 "0.062g"(가루처럼 싼 재료도 차이가 보이게 셋째 자리까지), 100g 이상 "123g".
function TF.Price(c)
    if type(c) ~= "number" then return "-" end
    if c >= 1000000 then return string.format("%dg", math.floor(c / 10000 + 0.5)) end
    if c >= 10000 then return string.format("%.2fg", c / 10000) end
    return string.format("%.3fg", c / 10000)
end

--- 비율 글자: 0.12 → "+12%", -0.034 → "-3%", 0 → "0%".
function TF.Pct(x)
    local r = math.floor(x * 100 + 0.5)
    if r == 0 then return "0%" end
    return string.format("%+d%%", r)
end

--- 오름(빨강)·내림(파랑)·그대로(회색). 반올림해 0% 면 그대로.
function TF.ChgColor(x)
    local r = math.floor((x or 0) * 100 + 0.5)
    if r > 0 then return TF.UP end
    if r < 0 then return TF.DOWN end
    return TF.FLAT
end

--- 색을 입힌 비율 글자.
function TF.PctColored(x)
    return "|c" .. hex(TF.ChgColor(x)) .. TF.Pct(x) .. "|r"
end

--- 개수 글자: 1820 → "1,820".
function TF.Count(n)
    local s = tostring(math.floor((n or 0) + 0.5))
    local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
    return (out:gsub("^,", ""))
end

--- 요일 글자(토요일 파랑, 일요일 빨강).
function TF.WeekdayText(wday, plain)
    local s = L.LOG_WEEKDAYS[wday + 1] or ""
    if plain then return s end
    if wday == 6 then return "|c" .. hex(TF.DOWN) .. s .. "|r" end
    if wday == 0 then return "|c" .. hex(TF.UP) .. s .. "|r" end
    return s
end

--- 날 글자: "12/12(토)". 일·월 순서로 적는 언어(L.DAY_FIRST)는 일을 먼저 넣는다("12.12. (Sa)").
function TF.DayText(dk, wday)
    local m, d = math.floor(dk / 100) % 100, dk % 100
    if L.DAY_FIRST == true then m, d = d, m end
    return string.format(L.TREND_DAY_FMT, m, d, TF.WeekdayText(wday, true))
end

------------------------------------------------------------------ 상태
local function opts()
    local t = ns.db.trend
    if type(t) ~= "table" then
        t = { days = 28 }
        ns.db.trend = t
    end
    return t
end

--- 보는 날 수(14·28). 0.6.13 의 12주(84)를 저장해 두었으면 4주.
function TF.Days()
    local d = tonumber(opts().days)
    for _, p in ipairs(TF.PERIODS) do
        if p == d then return d end
    end
    return 28
end

--- 보는 경매장("faction"/"neutral"). 고르지 않았으면 가격을 고르는 경매장(설정 priceHouse, "current" 면 지금 경매장).
function TF.House()
    local h = opts().house
    if h == "faction" or h == "neutral" then return h end
    local want = ns.db.priceHouse
    if want == "faction" or want == "neutral" then return want end
    return ns.House.Kind()
end

function TF.Key()
    return ns.House.Key(TF.House())
end

--- 고른 재료. 고르지 않았거나 모르는 재료면 스캔하는 재료 중 시세가 있는 첫 재료(낮은 템렙부터).
function TF.Selected(quotes)
    local id = opts().sel
    if ns.Data.MATERIAL_BY_ID[id] then return id end
    local first
    for _, m in ipairs(ns.Data.MATERIALS_BY_LEVEL) do
        local q = quotes and quotes[m.id]
        if q and q.cur then
            if ns.Prices.Selected(m.id) then return m.id end
            first = first or m.id
        end
    end
    return first or ns.Data.MATERIALS_BY_LEVEL[1].id
end

function TF.Select(id)
    if not ns.Data.MATERIAL_BY_ID[id] then return end
    opts().sel = id
    TF.Refresh()
end

--- 보는 차트: "day"(날짜별, [2주]·[4주]) 또는 "hour"(시간대별, v0.6.14).
function TF.View()
    return opts().view == "hour" and "hour" or "day"
end

--- [2주]·[4주]: 그 기간의 날짜별 차트로.
function TF.SetDays(d)
    opts().days = d
    opts().view = nil
    TF.Refresh()
end

--- [시간대]: "hour" 면 시간대별(오늘부터: 고른 날을 지운다), 아니면 날짜별.
function TF.SetView(v)
    opts().view = v == "hour" and "hour" or nil
    TF.day = nil
    TF.Refresh()
end

--- 시각 글자: "21시".
function TF.HourText(hr)
    return string.format(L.TREND_HOUR_FMT, hr)
end

--- 보는 경매장을 고른다("faction"/"neutral").
function TF.SetHouse(h)
    if h ~= "faction" and h ~= "neutral" then return end
    opts().house = h
    TF.Refresh()
end

--- 보는 경매장 이름: "진영 경매장"/"중립 경매장".
function TF.HouseName()
    return TF.House() == "neutral" and L.SELL_NEUTRAL or L.SELL_FACTION
end

--- 창 제목줄: "재료 시세 추이 · 중립 경매장".
function TF.WindowTitle()
    return string.format(L.TREND_WINDOW_FMT, L.TREND_TITLE, TF.HouseName())
end

------------------------------------------------------------------ 창
function TF.Create()
    if TF.frame then return TF.frame end
    local f = W.Window("DustFlipTrend", L.TREND_TITLE, TF.WIDTH, TF.HEIGHT, "trend",
        { point = { "CENTER", 0, 40 }, special = true })
    f:SetFrameStrata("DIALOG")      -- 설정 창에서 열어도 그 위에 보이게
    f:Hide()

    -- 맨 위: 경매장 둘, 보는 차트([2주] [4주] [시간대]), 가격 기준, 도움말. 버튼 폭은 글자에 맞춘다(W.FitButton:
    -- 다른 언어도 낼 것이다).
    -- 경매장(v0.6.14): 버튼 둘 중 보는 쪽을 꺼 둔다(흐리게, 기간 버튼과 같음). 0.6.13 은 버튼 하나가 지금 경매장
    -- 이름을 보이고 누르면 바뀌었는데, 이름이 지금 상태인지 누르면 갈 곳인지 헷갈렸다(2026-12-14).
    f.houses = {}
    local prev
    for i, h in ipairs({ "faction", "neutral" }) do
        local b = W.FitButton(W.Button(f, h == "neutral" and L.SELL_NEUTRAL or L.SELL_FACTION, 84, 22,
            function() TF.SetHouse(h) end), 84)
        if prev then b:SetPoint("LEFT", prev, "RIGHT", 2, 0) else b:SetPoint("TOPLEFT", 12, -28) end
        W.Tip(b, L.TREND_HOUSE_TIP_TITLE, L.TREND_HOUSE_TIP)
        b.house = h
        f.houses[i] = b
        prev = b
    end
    f.periods = {}
    for i, d in ipairs(TF.PERIODS) do
        local b = W.FitButton(W.Button(f, string.format(L.TREND_WEEKS_FMT, d / 7), 50, 22, function() TF.SetDays(d) end),
            50)
        b:SetPoint("LEFT", prev, "RIGHT", i == 1 and 10 or 2, 0)
        b.days = d
        f.periods[i] = b
        prev = b
    end
    -- [시간대](v0.6.14): 12주 자리에. 하루 중 몇 시에 싸고 비싼지(AH/Trend.lua T.Hours).
    f.hourBtn = W.FitButton(W.Button(f, L.TREND_BTN_HOURS, 60, 22, function() TF.SetView("hour") end), 60)
    f.hourBtn:SetPoint("LEFT", prev, "RIGHT", 2, 0)
    W.Tip(f.hourBtn, L.TREND_BTN_HOURS, L.TREND_HOURS_TIP)
    -- [<] 날짜 [>](시간대별일 때만): 보는 날, 기록이 있는 앞·다음 날로
    f.prevDay = W.Button(f, "<", 24, 22, function() TF.StepDay(-1) end)
    f.prevDay:SetPoint("LEFT", f.hourBtn, "RIGHT", 10, 0)
    W.Tip(f.prevDay, L.TREND_PREV_DAY)
    f.dayText = W.Text(f, "GameFontHighlight")
    f.dayText:SetPoint("LEFT", f.prevDay, "RIGHT", 6, 0)
    f.nextDay = W.Button(f, ">", 24, 22, function() TF.StepDay(1) end)
    f.nextDay:SetPoint("LEFT", f.dayText, "RIGHT", 6, 0)
    W.Tip(f.nextDay, L.TREND_NEXT_DAY)
    for _, r in ipairs({ f.prevDay, f.dayText, f.nextDay }) do r:Hide() end
    prev = f.nextDay
    f.help = W.Button(f, "?", 24, 22)
    f.help:SetPoint("TOPRIGHT", -12, -28)
    W.Tip(f.help, L.TREND_HELP_TITLE, function()                -- 보는 차트의 도움말
        return TF.View() == "hour" and string.format(L.TREND_HOUR_HELP, ns.Trend.HOUR_HALF) or L.TREND_HELP
    end)
    f.method = W.Text(f, "GameFontHighlightSmall", "RIGHT")
    f.method:SetPoint("RIGHT", f.help, "LEFT", -8, 0)
    f.method:SetPoint("LEFT", prev, "RIGHT", 8, 0)

    -- 왼쪽: 재료 시세판
    f.left = CreateFrame("Frame", nil, f)
    f.left:SetPoint("TOPLEFT", 10, -60)
    f.left:SetSize(TF.LIST_W, 20 + #ns.Data.MATERIALS * TF.ROW_H)
    local top = CreateFrame("Frame", nil, f.left)
    top:SetSize(1, 1)
    top:SetPoint("TOPLEFT", 0, -18)
    f.list = W.List(f.left, top, #ns.Data.MATERIALS, TF.ROW_H, { 54, 46, 30 }, {
        fill = function(row, it) TF.FillRow(row, it) end,
        click = function(it) TF.Select(it.id) end,
        enter = function(it, row) TF.RowTip(row, it) end,
    })
    for _, row in ipairs(f.list.rows) do                -- 고른 재료 줄의 바탕
        row.sel = row:CreateTexture(nil, "BACKGROUND")
        row.sel:SetAllPoints()
        row.sel:SetColorTexture(1, 0.82, 0, 0.14)
        row.sel:Hide()
    end
    local first = f.list.rows[1]
    local function head(text, anchor, point)
        local fs = W.Text(f.left, "GameFontNormalSmall", point == "BOTTOMLEFT" and "LEFT" or "RIGHT")
        fs:SetPoint(point, anchor, point == "BOTTOMLEFT" and "TOPLEFT" or "TOPRIGHT", 0, 3)
        fs:SetText(text)
        return fs
    end
    f.headName = head(L.TREND_HEAD_NAME, first.name, "BOTTOMLEFT")
    f.headPrice = head(L.TREND_HEAD_PRICE, first.cols[1], "BOTTOMRIGHT")
    f.headChg = head(L.TREND_HEAD_CHG, first.cols[2], "BOTTOMRIGHT")

    -- 오른쪽: 고른 재료의 차트
    local c = TF.CHART
    f.title = W.Text(f, "GameFontNormal")
    f.title:SetPoint("TOPLEFT", c.x, -62)
    f.title:SetPoint("RIGHT", f, "RIGHT", -12, 0)
    f.chart = CreateFrame("Frame", nil, f)
    f.chart:SetPoint("TOPLEFT", c.x, c.y)
    f.chart:SetSize(c.w, c.h)
    f.chart.bg = f.chart:CreateTexture(nil, "BACKGROUND")
    f.chart.bg:SetAllPoints()
    f.chart.bg:SetColorTexture(0, 0, 0, 0.3)
    f.units = CreateFrame("Frame", nil, f)
    f.units:SetPoint("TOPLEFT", f.chart, "BOTTOMLEFT", 0, -TF.UNITS_GAP)
    f.units:SetSize(c.w, TF.UNITS_H)
    f.units.bg = f.units:CreateTexture(nil, "BACKGROUND")
    f.units.bg:SetAllPoints()
    f.units.bg:SetColorTexture(0, 0, 0, 0.3)
    f.grid, f.gridText = {}, {}
    for i = 1, 3 do
        local g = f.chart:CreateTexture(nil, "BORDER")
        g:SetColorTexture(1, 1, 1, 0.08)
        f.grid[i] = g
        local t = W.Text(f, "GameFontHighlightSmall")
        t:SetTextColor(0.7, 0.7, 0.7)
        f.gridText[i] = t
    end
    f.unitsText = W.Text(f, "GameFontHighlightSmall")
    f.unitsText:SetPoint("LEFT", f.units, "RIGHT", 4, 0)
    f.unitsText:SetTextColor(0.7, 0.7, 0.7)
    f.cur = f.chart:CreateTexture(nil, "OVERLAY")
    f.cur:SetColorTexture(1, 1, 1, 0.45)
    f.curText = W.Text(f.chart, "GameFontHighlightSmall")
    f.empty = W.Text(f.chart, "GameFontDisable", "CENTER")
    f.empty:SetPoint("CENTER")
    f.empty:SetWidth(c.w - 40)
    f.empty:SetWordWrap(true)
    f.slots = {}
    f.legend = W.Text(f, "GameFontHighlightSmall")
    f.legend:SetPoint("TOPLEFT", f.units, "BOTTOMLEFT", 0, -32)     -- 날짜 두 줄(2주: 날짜와 요일) 아래
    f.legend:SetText(string.format(L.TREND_LEGEND_FMT, hex(TF.UP), hex(TF.DOWN), hex(TF.MA_COLOR)))
    f.stats = W.Text(f, "GameFontHighlightSmall")
    f.stats:SetPoint("TOPLEFT", f.legend, "BOTTOMLEFT", 0, -6)
    f.stats:SetWidth(TF.WIDTH - c.x - 14)
    f.stats:SetWordWrap(true)
    f.stats:SetJustifyV("TOP")
    f.stats:SetSpacing(3)

    f:SetScript("OnShow", function() TF.Refresh() end)
    TF.frame = f
    return f
end

--- 차트 칸 i(왼쪽부터)의 그림들. 처음 쓸 때 만든다.
function TF.Slot(i)
    local f = TF.frame
    local s = f.slots[i]
    if s then return s end
    s = {}
    s.shade = f.chart:CreateTexture(nil, "BACKGROUND", nil, 1)
    s.ushade = f.units:CreateTexture(nil, "BACKGROUND", nil, 1)
    s.wick = f.chart:CreateTexture(nil, "ARTWORK")
    s.body = f.chart:CreateTexture(nil, "ARTWORK", nil, 1)
    s.dot = f.chart:CreateTexture(nil, "OVERLAY", nil, 1)
    s.dot:SetColorTexture(TF.MA_COLOR[1], TF.MA_COLOR[2], TF.MA_COLOR[3], 1)
    s.clip = f.chart:CreateTexture(nil, "OVERLAY", nil, 2)
    s.bar = f.units:CreateTexture(nil, "ARTWORK")
    s.date = W.Text(f, "GameFontHighlightSmall", "CENTER")
    s.wday = W.Text(f, "GameFontHighlightSmall", "CENTER")
    s.hover = CreateFrame("Frame", nil, f.chart)
    s.hover:EnableMouse(true)
    s.hl = s.hover:CreateTexture(nil, "OVERLAY")       -- 마우스를 올린 칸(밝게)
    s.hl:SetAllPoints()
    s.hl:SetColorTexture(1, 1, 1, 0.08)
    s.hl:Hide()
    s.hover:SetScript("OnEnter", function(self)
        s.hl:Show()
        if type(self.hr) == "number" then TF.HourTip(self, self.hr) else TF.DayTip(self, self.entry) end
    end)
    s.hover:SetScript("OnLeave", function()
        s.hl:Hide()
        GameTooltip:Hide()
    end)
    s.hover:SetScript("OnMouseUp", function(self, button)     -- 날짜별 칸을 누르면 그날의 시간대별(v0.6.14)
        if button ~= "RightButton" and type(self.hr) ~= "number" and type(self.entry) == "table" then
            TF.ShowDay(self.entry.dk)
        end
    end)
    f.slots[i] = s
    return s
end

local function hideSlot(s)
    for _, k in ipairs({ "shade", "ushade", "wick", "body", "dot", "clip", "bar", "date", "wday", "hover" }) do
        s[k]:Hide()
    end
end

------------------------------------------------------------------ 시세판
function TF.FillRow(row, it)
    local q = it.q
    if it.id == TF.sel then row.sel:Show() else row.sel:Hide() end
    row.icon:SetTexture(ns.ItemIcon(it.id) or W.QUESTION_ICON)
    row.icon:SetDesaturated(not q.cur)
    row.name:SetText(ns.ItemName(it.id))
    local c = q.cur and 1 or 0.5
    row.name:SetTextColor(c, c, c)
    row.cols[1]:SetText(TF.Price(q.cur))
    row.cols[1]:SetTextColor(c, c, c)
    if q.chg then
        row.cols[2]:SetText(TF.Pct(q.chg))
        local col = TF.ChgColor(q.chg)
        row.cols[2]:SetTextColor(col[1], col[2], col[3])
    else
        row.cols[2]:SetText("-")
        row.cols[2]:SetTextColor(0.5, 0.5, 0.5)
    end
    if q.spike then
        row.cols[3]:SetText(L.TREND_TAG_SPIKE)
        row.cols[3]:SetTextColor(1, 0.45, 0.45)
    elseif q.stale then
        row.cols[3]:SetText(L.TREND_TAG_STALE)
        row.cols[3]:SetTextColor(1, 0.6, 0.25)
    else
        row.cols[3]:SetText("")
    end
end

--- 시세판 줄 툴팁: 재료 이름, 지금 시세와 전일비, 급등 상한.
function TF.RowTip(row, it)
    local q = it.q
    GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
    GameTooltip:SetText(ns.ItemName(it.id), 1, 1, 1)
    if not q.cur then
        GameTooltip:AddLine(L.TREND_NO_PRICE, 0.7, 0.7, 0.7, true)
    else
        GameTooltip:AddLine(TF.NowLine(q), 1, 1, 1, true)
        local spike = TF.SpikeText(it.id, q)
        if spike then GameTooltip:AddLine(spike, 1, 0.45, 0.45, true) end
    end
    GameTooltip:AddLine(L.TREND_ROW_HINT, 0.7, 0.7, 0.7, true)
    GameTooltip:Show()
end

------------------------------------------------------------------ 견줄 값 글
--- "지금 0.290g (3분 전) · 전날 12/12(토) 0.260g보다 +12%". 지난 시세면 " · 지난 시세".
function TF.NowLine(q)
    local text = string.format(L.TREND_NOW_FMT, TF.Price(q.cur), ns.Age(q.t))
    if q.stale then text = text .. L.TREND_STALE end
    if q.prev and q.chg then
        text = text .. string.format(L.TREND_PREV_FMT, TF.DayText(q.prev.dk, q.prev.wday), TF.Price(q.prev.v),
            TF.PctColored(q.chg))
    end
    return text
end

--- 급등 상한으로 낮춰 세고 있으면 그 줄(P.SpikeLine), 아니면 nil.
function TF.SpikeText(id, q)
    if not q.spike then return nil end
    for _, s in ipairs(ns.Prices.Spikes()) do
        if s.id == id then return L.TREND_SPIKE .. ns.Prices.SpikeLine(s) end
    end
    return L.TREND_SPIKE .. string.format(L.TREND_SPIKE_CAP_FMT, TF.Price(q.cur), TF.Price(q.spike))
end

--- 요일 효과 줄: "요일 효과(19일): 월 -3%  화 -3% … 토 +7%  일 +7% · 주말이 평일보다 +10%"(요일 값은 그 주 평균에
--- 견준 것). 모든 요일을 두 번씩(2주쯤) 보기 전에는 모으는 중이라고 적는다.
function TF.WeekText(st)
    if not st.wkReady then
        return string.format(L.TREND_WEEK_WAIT_FMT, st.days or 0, st.wkSeen or 0)
    end
    local parts = {}
    for i = 1, 7 do
        local w = i % 7                                 -- 월요일부터
        parts[#parts + 1] = TF.WeekdayText(w) .. " " .. TF.PctColored(st.wk[w].r)
    end
    local text = string.format(L.TREND_WEEK_FMT, st.wkDays or 0, table.concat(parts, "  "))
    if st.weekend then text = text .. string.format(L.TREND_WEEKEND_FMT, TF.PctColored(st.weekend)) end
    return text
end

--- 차트 아래 글(줄마다 하나).
function TF.StatLines(st)
    local lines = {}
    if not st.cur then
        lines[1] = L.TREND_NO_PRICE
        return lines
    end
    lines[#lines + 1] = TF.NowLine(st)
    local second = {}
    if st.wow then
        second[#second + 1] = string.format(L.TREND_WOW_FMT, TF.DayText(st.week.dk, st.week.wday), TF.PctColored(st.wow))
    end
    if st.ma then
        second[#second + 1] = string.format(L.TREND_MA_FMT, TF.Price(st.ma), TF.PctColored(st.dev or 0))
    end
    if #second > 0 then lines[#lines + 1] = table.concat(second, " · ") end
    if st.lo and st.hi then
        local where
        if st.pos == nil then
            where = L.TREND_POS_FLAT
        elseif st.pos > 1 then
            where = L.TREND_POS_ABOVE
        elseif st.pos < 0 then
            where = L.TREND_POS_BELOW
        else
            where = string.format(L.TREND_POS_FMT, math.floor(st.pos * 100 + 0.5))
        end
        lines[#lines + 1] = string.format(L.TREND_RANGE_FMT, TF.Price(st.lo), TF.Price(st.hi), where)
    end
    if type(st.units) == "number" then
        local text = string.format(L.TREND_UNITS_FMT, TF.Count(st.units))
        if st.usual and st.usual > 0 then
            text = text .. string.format(L.TREND_USUAL_FMT, TF.Count(st.usual),
                math.floor(st.units / st.usual * 100 + 0.5))
        end
        lines[#lines + 1] = text
    end
    lines[#lines + 1] = TF.WeekText(st)
    local spike = TF.SpikeText(st.id, st)
    if spike then lines[#lines + 1] = "|cffff7373" .. spike .. "|r" end
    return lines
end

------------------------------------------------------------------ 차트
--- 툴팁 제목의 날짜: "2026-12-14 (월)".
function TF.TipDate(dk, wday)
    return string.format(L.TREND_TIP_DATE_FMT, math.floor(dk / 10000), math.floor(dk / 100) % 100, dk % 100,
        TF.WeekdayText(wday, true))
end

--- 칸 하나의 툴팁: 날짜, 시가·고가·저가·종가, 중앙값, 7일 중앙값, 매물, 스캔 수와 시각, 누르면 그날 시간대별.
function TF.DayTip(owner, e)
    if not e then return end
    local m = ns.Prices.Method()
    GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
    GameTooltip:SetText(TF.TipDate(e.dk, e.wday), 1, 1, 1)
    local v = e.d and e.d[m]
    if v then
        GameTooltip:AddLine(string.format(L.TREND_TIP_OC_FMT, TF.Price(v.o), TF.Price(v.c)), 1, 1, 1)
        GameTooltip:AddLine(string.format(L.TREND_TIP_HL_FMT, TF.Price(v.h), TF.Price(v.l)), 1, 1, 1)
        GameTooltip:AddLine(string.format(L.TREND_TIP_MED_FMT, TF.Price(v.m)), 1, 0.82, 0)
    else
        GameTooltip:AddLine(L.TREND_TIP_NONE, 0.7, 0.7, 0.7)
    end
    if e.ma then GameTooltip:AddLine(string.format(L.TREND_TIP_MA_FMT, TF.Price(e.ma)), TF.MA_COLOR[1], TF.MA_COLOR[2],
        TF.MA_COLOR[3]) end
    if e.d then
        if e.d.u then GameTooltip:AddLine(string.format(L.TREND_UNITS_FMT, TF.Count(e.d.u)), 0.8, 0.8, 0.8) end
        local function hm(mins) return string.format("%02d:%02d", math.floor(mins / 60), mins % 60) end
        if e.d.f and e.d.e then
            GameTooltip:AddLine(string.format(L.TREND_TIP_SCANS_FMT, e.d.n or 0, hm(e.d.f), hm(e.d.e)), 0.7, 0.7, 0.7)
        end
    end
    GameTooltip:AddLine(L.TREND_DAY_CLICK_HINT, 0.7, 0.7, 0.7)
    GameTooltip:Show()
end

--- 보이는 날의 차트 범위(아래, 위). 꼬리가 아주 길면(사재기 한 번) 날 중앙값들의 중앙값의 TF.CLIP 배에서 자른다.
function TF.Range(series, m, cur)
    local lo, hi, meds = nil, nil, {}
    local function take(v)
        if type(v) ~= "number" then return end
        if not lo or v < lo then lo = v end
        if not hi or v > hi then hi = v end
    end
    for _, e in ipairs(series) do
        local v = e.d and e.d[m]
        if v then
            take(v.l)
            take(v.h)
            meds[#meds + 1] = v.m
        end
        take(e.ma)
    end
    if not lo then return nil end
    take(cur)
    return TF.ClipRange(lo, hi, ns.Trend.Median(meds))
end

--- 범위(lo, hi)를 가운데 값 mid 의 TF.CLIP 배·분의 1에서 자르고 8% 여백(같으면 5%)을 둔다.
function TF.ClipRange(lo, hi, mid)
    if mid and mid > 0 then
        hi = math.min(hi, mid * TF.CLIP)
        lo = math.max(lo, mid / TF.CLIP)
    end
    if hi <= lo then
        local pad = math.max(1, lo * 0.05)
        return lo - pad, hi + pad
    end
    local pad = (hi - lo) * 0.08
    return math.max(0, lo - pad), hi + pad
end

local function setColor(tex, c, a)
    tex:SetColorTexture(c[1], c[2], c[3], a or c[4] or 1)
end

--- 차트를 그린다: series = ns.Trend.Series, st = ns.Trend.Stats.
function TF.PaintChart(series, m, st)
    local f, c = TF.frame, TF.CHART
    local n = #series
    local lo, hi = TF.Range(series, m, st.cur)
    for i = n + 1, #f.slots do hideSlot(f.slots[i]) end
    f.cur:Hide()
    f.curText:Hide()
    for i = 1, 3 do
        f.grid[i]:Hide()
        f.gridText[i]:Hide()
    end
    f.unitsText:SetText("")
    if not lo then
        for i = 1, n do hideSlot(TF.Slot(i)) end
        f.empty:SetText(L.TREND_EMPTY)
        f.empty:Show()
        return
    end
    f.empty:Hide()
    local function y(v)
        local r = (v - lo) / (hi - lo)
        return math.max(0, math.min(c.h, r * c.h))
    end
    for i = 1, 3 do
        local v = lo + (hi - lo) * (i - 1) / 2
        f.grid[i]:ClearAllPoints()
        f.grid[i]:SetPoint("BOTTOMLEFT", f.chart, "BOTTOMLEFT", 0, math.floor(y(v)))
        f.grid[i]:SetSize(c.w, 1)
        f.grid[i]:Show()
        f.gridText[i]:ClearAllPoints()
        f.gridText[i]:SetPoint("LEFT", f.chart, "BOTTOMRIGHT", 4, math.floor(y(v)))
        f.gridText[i]:SetText(TF.Price(v))
        f.gridText[i]:Show()
    end
    if st.cur then
        local cy = math.floor(y(st.cur))
        f.cur:ClearAllPoints()
        f.cur:SetPoint("BOTTOMLEFT", f.chart, "BOTTOMLEFT", 0, cy)
        f.cur:SetSize(c.w, 1)
        f.cur:Show()
        f.curText:ClearAllPoints()
        f.curText:SetPoint("BOTTOMLEFT", f.chart, "BOTTOMLEFT", 3, math.min(c.h - 12, cy + 2))
        f.curText:SetText(string.format(L.TREND_CUR_FMT, TF.Price(st.cur)))
        f.curText:Show()
    end

    -- 매물 막대: 보이는 날의 개수로 높이를, 그 중앙값의 40% 아래면 주황
    local us, umax = {}, 0
    for _, e in ipairs(series) do
        local u = e.d and e.d.u
        if u then
            us[#us + 1] = u
            if u > umax then umax = u end
        end
    end
    local umed = ns.Trend.Median(us)
    if umax > 0 then f.unitsText:SetText(TF.Count(umax)) end

    local sw = c.w / n
    local bw = math.max(1, math.min(14, math.floor(sw * 0.6)))
    local labelAll = n <= 14
    for i, e in ipairs(series) do
        local s = TF.Slot(i)
        local x0 = (i - 1) * sw
        local cx = x0 + sw / 2
        s.now, s.hover.hr = nil, nil                     -- 시간대별 차트가 남긴 것
        -- 주말 배경
        local shade = (e.wday == 6 and TF.SAT) or (e.wday == 0 and TF.SUN) or nil
        if shade then
            for _, t in ipairs({ s.shade, s.ushade }) do
                t:ClearAllPoints()
                t:SetPoint("TOPLEFT", t == s.shade and f.chart or f.units, "TOPLEFT", x0, 0)
                t:SetSize(sw, t == s.shade and c.h or TF.UNITS_H)
                setColor(t, shade)
                t:Show()
            end
        else
            s.shade:Hide()
            s.ushade:Hide()
        end
        s.shadeColor = shade
        local v = e.d and e.d[m]
        if v and v.o and v.c and v.h and v.l then
            local col = (v.c > v.o and TF.UP) or (v.c < v.o and TF.DOWN) or TF.FLAT
            local yl, yh = y(v.l), y(v.h)
            s.wick:ClearAllPoints()
            s.wick:SetPoint("BOTTOMLEFT", f.chart, "BOTTOMLEFT", math.floor(cx), math.floor(yl))
            s.wick:SetSize(1, math.max(1, math.floor(yh - yl + 0.5)))
            setColor(s.wick, col)
            s.wick:Show()
            local yb, yt = y(math.min(v.o, v.c)), y(math.max(v.o, v.c))
            s.body:ClearAllPoints()
            s.body:SetPoint("BOTTOMLEFT", f.chart, "BOTTOMLEFT", math.floor(cx - bw / 2 + 0.5), math.floor(yb))
            s.body:SetSize(bw, math.max(2, math.floor(yt - yb + 0.5)))
            setColor(s.body, col)
            s.body:Show()
            s.color = col
            if v.h > hi then
                s.clip:ClearAllPoints()
                s.clip:SetPoint("TOPLEFT", f.chart, "TOPLEFT", math.floor(cx - 2), 0)
                s.clip:SetSize(5, 2)
                setColor(s.clip, TF.UP)
                s.clip:Show()
            else
                s.clip:Hide()
            end
            s.clipped = v.h > hi
        else
            s.wick:Hide()
            s.body:Hide()
            s.clip:Hide()
            s.color, s.clipped = nil, false
        end
        if e.ma then
            s.dot:ClearAllPoints()
            s.dot:SetPoint("BOTTOMLEFT", f.chart, "BOTTOMLEFT", math.floor(cx - 1), math.floor(y(e.ma) - 1))
            s.dot:SetSize(3, 3)
            s.dot:Show()
        else
            s.dot:Hide()
        end
        local u = e.d and e.d.u
        if u and umax > 0 then
            s.bar:ClearAllPoints()
            s.bar:SetPoint("BOTTOMLEFT", f.units, "BOTTOMLEFT", math.floor(cx - bw / 2 + 0.5), 0)
            s.bar:SetSize(bw, math.max(1, math.floor(TF.UNITS_H * u / umax + 0.5)))
            s.thin = umed ~= nil and u < umed * TF.THIN_SHARE
            setColor(s.bar, s.thin and TF.UNITS_THIN or TF.UNITS_COLOR)
            s.bar:Show()
        else
            s.bar:Hide()
            s.thin = nil
        end
        -- 날짜: 2주면 날마다(날짜와 요일), 그보다 길면 월요일마다 "12/7"
        s.date:ClearAllPoints()
        s.date:SetPoint("TOP", f.units, "BOTTOMLEFT", cx, -3)
        s.wday:ClearAllPoints()
        s.wday:SetPoint("TOP", s.date, "BOTTOM", 0, -1)
        if labelAll then
            s.date:SetText(tostring(e.dk % 100))
            s.wday:SetText(TF.WeekdayText(e.wday))
            s.date:Show()
            s.wday:Show()
        elseif e.wday == 1 then
            s.date:SetText(string.format("%d/%d", math.floor(e.dk / 100) % 100, e.dk % 100))
            s.date:Show()
            s.wday:Hide()
        else
            s.date:Hide()
            s.wday:Hide()
        end
        s.hover:ClearAllPoints()
        s.hover:SetPoint("TOPLEFT", f.chart, "TOPLEFT", x0, 0)
        s.hover:SetSize(math.max(1, sw), c.h + TF.UNITS_GAP + TF.UNITS_H)
        s.hover.entry = e
        s.hover:Show()
    end
end

------------------------------------------------------------------ 시간대별(v0.6.14)
-- 고른 하루를 시간대별로 본다. [시간대]를 누르면 기록이 있는 마지막 날(오늘 기록이 있으면 오늘), 날짜별 차트의 칸을
-- 누르면 그날. 위 줄의 [<] 날짜 [>]로 기록이 있는 앞·다음 날로 넘긴다(2026-12-14 "시간대가 어느 일자인지 적어주고
-- 2주나 4주에서 일자를 선택하면 그 일자의 시간대를 보여주게 … 일자를 넘기거나 뒤로 갈수도"). 첫 판은 최근 4주를 모은
-- 시간대 지수(평소보다 몇 %)만 막대로 그려 어느 날의 시세인지 알 수 없었고, 날짜별 차트와 눈금도 달랐다(같은 날
-- "시간대에서도 골드로 보이게해 통일해서"). 이제 눈금은 날짜별처럼 골드, 4주 지수는 요일 효과처럼 아래 글의
-- "시간대 효과" 줄과 툴팁에 둔다.

--- 시간대별로 보는 날: 고른 날(TF.day), 없으면 기록이 있는 마지막 날, 그것도 없으면 오늘. days = ns.Trend.HourDays.
function TF.HourDay(days, now)
    return TF.day or days[#days] or ns.Trend.Key(now or time())
end

--- 날짜별 차트의 칸을 누르면: 그날의 시간대별로.
function TF.ShowDay(dk)
    if type(dk) ~= "number" then return end
    TF.day = dk
    opts().view = "hour"
    TF.Refresh()
end

--- days(오래된 것부터) 중 cur 의 앞(dir < 0)·다음(dir > 0) 날. 없으면 nil.
function TF.NextDay(days, cur, dir)
    if dir < 0 then
        for i = #days, 1, -1 do
            if days[i] < cur then return days[i] end
        end
    else
        for i = 1, #days do
            if days[i] > cur then return days[i] end
        end
    end
    return nil
end

--- [<]·[>]: 기록이 있는 앞·다음 날로.
function TF.StepDay(dir)
    local now = time()
    local days = ns.Trend.HourDays(TF.Key(), TF.sel, now)
    local target = TF.NextDay(days, TF.HourDay(days, now), dir)
    if target then
        TF.day = target
        TF.Refresh()
    end
end

--- 하루의 시간대별 차트: 칸 24개(0~23시). 날짜별 차트처럼 세로 눈금이 골드다. 봉 몸통 = 앞 시간대 시세 → 이 시간대
--- 시세(오르면 빨강, 내리면 파랑, 같거나 앞 기록이 없으면 회색), 흰 줄 = 지금 시세, 아래 막대 = 매물(보이는 시간대
--- 중앙값의 40% 아래면 주황). 오늘이면 지금 시각 칸이 노란 바탕.
--- dh = ns.Trend.DayHours(+ today), st = ns.Trend.Stats, nowHr = 지금 시(0~23), anyDay = 다른 날에는 시간대별 기록이
--- 있음(빈 차트 안내가 다르다).
function TF.PaintHours(dh, st, nowHr, anyDay)
    local f, c = TF.frame, TF.CHART
    local n = 24
    for i = n + 1, #f.slots do hideSlot(f.slots[i]) end
    f.cur:Hide()
    f.curText:Hide()
    for i = 1, 3 do
        f.grid[i]:Hide()
        f.gridText[i]:Hide()
    end
    f.unitsText:SetText("")
    TF.hourRange = nil
    if dh.hours == 0 then
        for i = 1, n do hideSlot(TF.Slot(i)) end
        f.empty:SetText(anyDay and L.TREND_HOUR_EMPTY_DAY or L.TREND_HOUR_EMPTY)
        f.empty:Show()
        return
    end
    f.empty:Hide()
    -- 세로 범위: 보이는 봉(앞 시간대 값 포함)과 지금 시세, 그날 시간대 값 중앙값의 TF.CLIP 배에서 자름(날짜별과 같음)
    local cur = st and st.cur or nil
    local lo, hi
    local function take(v)
        if type(v) ~= "number" then return end
        if not lo or v < lo then lo = v end
        if not hi or v > hi then hi = v end
    end
    for hr = 0, 23 do
        local e = dh.h[hr]
        if e then
            take(e.p)
            if e.prev then take(e.prev.p) end
        end
    end
    take(cur)
    lo, hi = TF.ClipRange(lo, hi, dh.level)
    TF.hourRange = { lo, hi }
    local function y(v)
        return math.max(0, math.min(c.h, (v - lo) / (hi - lo) * c.h))
    end
    for i = 1, 3 do
        local v = lo + (hi - lo) * (i - 1) / 2
        f.grid[i]:ClearAllPoints()
        f.grid[i]:SetPoint("BOTTOMLEFT", f.chart, "BOTTOMLEFT", 0, math.floor(y(v)))
        f.grid[i]:SetSize(c.w, 1)
        f.grid[i]:Show()
        f.gridText[i]:ClearAllPoints()
        f.gridText[i]:SetPoint("LEFT", f.chart, "BOTTOMRIGHT", 4, math.floor(y(v)))
        f.gridText[i]:SetText(TF.Price(v))
        f.gridText[i]:Show()
    end
    if cur then
        local cy = math.floor(y(cur))
        f.cur:ClearAllPoints()
        f.cur:SetPoint("BOTTOMLEFT", f.chart, "BOTTOMLEFT", 0, cy)
        f.cur:SetSize(c.w, 1)
        f.cur:Show()
        f.curText:ClearAllPoints()
        f.curText:SetPoint("BOTTOMLEFT", f.chart, "BOTTOMLEFT", 3, math.min(c.h - 12, cy + 2))
        f.curText:SetText(string.format(L.TREND_CUR_FMT, TF.Price(cur)))
        f.curText:Show()
    end

    local us, umax = {}, 0
    for hr = 0, 23 do
        local u = dh.h[hr] and dh.h[hr].u
        if u then
            us[#us + 1] = u
            if u > umax then umax = u end
        end
    end
    local umed = ns.Trend.Median(us)
    if umax > 0 then f.unitsText:SetText(TF.Count(umax)) end

    local sw = c.w / n
    local bw = math.max(1, math.min(14, math.floor(sw * 0.6)))
    for hr = 0, 23 do
        local i = hr + 1
        local s = TF.Slot(i)
        local e = dh.h[hr]
        local x0 = (i - 1) * sw
        local cx = x0 + sw / 2
        s.now = dh.today and hr == nowHr or false
        if s.now then
            for _, t in ipairs({ s.shade, s.ushade }) do
                t:ClearAllPoints()
                t:SetPoint("TOPLEFT", t == s.shade and f.chart or f.units, "TOPLEFT", x0, 0)
                t:SetSize(sw, t == s.shade and c.h or TF.UNITS_H)
                setColor(t, TF.NOW_SHADE)
                t:Show()
            end
        else
            s.shade:Hide()
            s.ushade:Hide()
        end
        s.shadeColor = s.now and TF.NOW_SHADE or nil
        s.wick:Hide()
        s.dot:Hide()
        if e then
            local open = e.prev and e.prev.p or e.p
            local col = (e.p > open and TF.UP) or (e.p < open and TF.DOWN) or TF.FLAT
            local yb, yt = y(math.min(open, e.p)), y(math.max(open, e.p))
            s.body:ClearAllPoints()
            s.body:SetPoint("BOTTOMLEFT", f.chart, "BOTTOMLEFT", math.floor(cx - bw / 2 + 0.5), math.floor(yb))
            s.body:SetSize(bw, math.max(2, math.floor(yt - yb + 0.5)))
            setColor(s.body, col)
            s.body:Show()
            s.color = col
            s.clipped = e.p > hi or e.p < lo
            if s.clipped then                           -- 범위 밖(사재기 한 번): 끝에 표시
                local top = e.p > hi
                local edge = top and "TOPLEFT" or "BOTTOMLEFT"
                s.clip:ClearAllPoints()
                s.clip:SetPoint(edge, f.chart, edge, math.floor(cx - 2), 0)
                s.clip:SetSize(5, 2)
                setColor(s.clip, top and TF.UP or TF.DOWN)
                s.clip:Show()
            else
                s.clip:Hide()
            end
        else
            s.body:Hide()
            s.clip:Hide()
            s.color, s.clipped = nil, false
        end
        local u = e and e.u
        if u and umax > 0 then
            s.bar:ClearAllPoints()
            s.bar:SetPoint("BOTTOMLEFT", f.units, "BOTTOMLEFT", math.floor(cx - bw / 2 + 0.5), 0)
            s.bar:SetSize(bw, math.max(1, math.floor(TF.UNITS_H * u / umax + 0.5)))
            s.thin = umed ~= nil and u < umed * TF.THIN_SHARE
            setColor(s.bar, s.thin and TF.UNITS_THIN or TF.UNITS_COLOR)
            s.bar:Show()
        else
            s.bar:Hide()
            s.thin = nil
        end
        s.date:ClearAllPoints()
        s.date:SetPoint("TOP", f.units, "BOTTOMLEFT", cx, -3)
        s.wday:Hide()
        if hr % TF.HOUR_LABEL_EVERY == 0 then
            s.date:SetText(TF.HourText(hr))
            s.date:Show()
        else
            s.date:Hide()
        end
        s.hover:ClearAllPoints()
        s.hover:SetPoint("TOPLEFT", f.chart, "TOPLEFT", x0, 0)
        s.hover:SetSize(math.max(1, sw), c.h + TF.UNITS_GAP + TF.UNITS_H)
        s.hover.entry, s.hover.hr = nil, hr
        s.hover:Show()
    end
end

--- 날·시 글자: "12/14(월) 21시"(sameDay 면 "21시").
function TF.DayHourText(dk, hr, sameDay)
    if sameDay then return TF.HourText(hr) end
    return TF.DayText(dk, ns.Trend.Weekday(ns.Trend.DayNum(dk))) .. " " .. TF.HourText(hr)
end

--- 시간대 칸의 툴팁: "2026-12-14 (월) 21시", 시세와 앞 시간대(다른 날이면 날짜도) 시세보다 몇 %, 매물, 시간대 효과
--- (이틀 이상 기록된 시간대).
function TF.HourTip(owner, hr)
    local dh, hs = TF.dayHours, TF.hours
    if not dh then return end
    local e = dh.h[hr]
    GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
    GameTooltip:SetText(TF.TipDate(dh.dk, dh.wday) .. " " .. TF.HourText(hr), 1, 1, 1)
    if e then
        local text = string.format(L.TREND_HOUR_TIP_PRICE_FMT, TF.Price(e.p))
        if e.prev and e.prev.p > 0 then
            text = text .. string.format(L.TREND_HOUR_TIP_PREV_FMT, TF.DayHourText(e.prev.dk, e.prev.hr,
                e.prev.dk == dh.dk), TF.Price(e.prev.p), TF.PctColored(e.p / e.prev.p - 1))
        end
        GameTooltip:AddLine(text, 1, 1, 1)
        if e.u then GameTooltip:AddLine(string.format(L.TREND_UNITS_FMT, TF.Count(e.u)), 0.8, 0.8, 0.8) end
    else
        GameTooltip:AddLine(L.TREND_HOUR_TIP_NONE, 0.7, 0.7, 0.7)
    end
    local ph = hs and hs.h[hr]
    if ph and ph.r and ph.days >= ns.Trend.HOUR_MIN_DAYS then
        GameTooltip:AddLine(string.format(L.TREND_HOUR_TIP_R_FMT, ph.days, TF.PctColored(ph.r)), 0.8, 0.8, 0.8)
    end
    GameTooltip:Show()
end

--- 시간대별 차트 아래 글(줄마다 하나): 지금 시세(날짜별과 같은 줄), 그날 최저·최고와 그 시각·시간대 수·시세 수,
--- 시간대 효과(요일 효과처럼: 최근 4주로 본 가장 싼·비싼 때, 모이기 전에는 모으는 중).
function TF.HourLines(dh, hs, st)
    local T = ns.Trend
    local lines = {}
    if st and st.cur then lines[#lines + 1] = TF.NowLine(st) end
    if dh.hours > 0 then
        lines[#lines + 1] = string.format(L.TREND_HOUR_DAY_FMT, TF.DayText(dh.dk, dh.wday), TF.Price(dh.lo),
            TF.HourText(dh.loHr), TF.Price(dh.hi), TF.HourText(dh.hiHr), dh.hours, TF.Count(dh.scans))
    end
    if hs.ready then
        lines[#lines + 1] = string.format(L.TREND_HOUR_BEST_FMT, hs.days, TF.HourText(hs.best),
            TF.PctColored(hs.h[hs.best].r), TF.HourText(hs.worst), TF.PctColored(hs.h[hs.worst].r))
    else
        lines[#lines + 1] = string.format(L.TREND_HOUR_WAIT_FMT, hs.days, T.HOUR_MIN_DAYS, hs.good, T.HOUR_MIN_HOURS)
    end
    return lines
end

------------------------------------------------------------------ 다시 그리기
function TF.Refresh()
    local f = TF.frame
    if not (f and f:IsShown()) then return end
    local P, T = ns.Prices, ns.Trend
    local m, key, now = P.Method(), TF.Key(), time()
    local quotes, items = {}, {}
    for _, mat in ipairs(ns.Data.MATERIALS_BY_LEVEL) do
        local q = T.Quote(key, mat.id, m, now)
        quotes[mat.id] = q
        items[#items + 1] = { id = mat.id, q = q }
    end
    TF.sel = TF.Selected(quotes)
    f.list:SetItems(items)

    -- 보는 경매장은 세 곳에: 꺼 둔 버튼, 창 제목줄("재료 시세 추이 · 중립 경매장"), 차트 제목 끝
    local house, houseName = TF.House(), TF.HouseName()
    for _, b in ipairs(f.houses) do
        if b.house == house then b:Disable() else b:Enable() end
    end
    if f.TitleText then f.TitleText:SetText(TF.WindowTitle()) end
    -- 보는 차트: 꺼 둔 버튼이 지금 보는 것([2주]·[4주] 또는 [시간대])
    local view, days = TF.View(), TF.Days()
    for _, b in ipairs(f.periods) do
        if view == "day" and b.days == days then b:Disable() else b:Enable() end
    end
    if view == "hour" then f.hourBtn:Disable() else f.hourBtn:Enable() end
    f.method:SetText(string.format(L.TREND_METHOD_FMT, P.MethodName(m)))

    local id = TF.sel
    local st = T.Stats(key, id, m, now)
    TF.stats = st
    -- 제목 끝에 보는 경매장(v0.6.14): 중립 경매장은 같은 재료도 진영보다 1.5배쯤 비싼데(2026-12-14 상급 영원의 정수
    -- 진영 4.88g · 중립 7.11g), 경매장은 왼쪽 위 버튼에만 적혀 있어 중립 차트를 진영 시세로 읽었다.
    local icon, name = ns.IconTag(id, 16) or "", ns.ItemName(id)
    if view == "hour" then
        -- 보는 날은 위 줄 [<] 날짜 [>]와 차트 제목 끝에
        local hdays = T.HourDays(key, id, now)
        local dk = TF.HourDay(hdays, now)
        local dh = T.DayHours(key, id, dk, m, now)
        dh.today = dk == T.Key(now)
        TF.dayHours = dh
        TF.hours = T.Hours(key, id, m, now)
        TF.series = nil
        local dayText = TF.DayText(dk, dh.wday)
        f.dayText:SetText(dayText)
        if TF.NextDay(hdays, dk, -1) then f.prevDay:Enable() else f.prevDay:Disable() end
        if TF.NextDay(hdays, dk, 1) then f.nextDay:Enable() else f.nextDay:Disable() end
        for _, r in ipairs({ f.prevDay, f.dayText, f.nextDay }) do r:Show() end
        f.title:SetText(string.format(L.TREND_TITLE_HOUR_FMT, icon, name, houseName, dayText))
        f.legend:SetText(string.format(L.TREND_HOUR_LEGEND_FMT, hex(TF.UP), hex(TF.DOWN), hex(TF.NOW_SHADE)))
        TF.PaintHours(dh, st, T.Hour(now), #hdays > 0)
        f.stats:SetText(table.concat(TF.HourLines(dh, TF.hours, st), "\n"))
    else
        for _, r in ipairs({ f.prevDay, f.dayText, f.nextDay }) do r:Hide() end
        f.title:SetText(string.format(L.TREND_TITLE_FMT, icon, name, houseName))
        f.legend:SetText(string.format(L.TREND_LEGEND_FMT, hex(TF.UP), hex(TF.DOWN), hex(TF.MA_COLOR)))
        TF.hours, TF.dayHours = nil, nil
        TF.series = T.Series(key, id, m, days, now)
        TF.PaintChart(TF.series, m, st)
        f.stats:SetText(table.concat(TF.StatLines(st), "\n"))
    end
end

--- 창 여닫기. show 가 nil 이면 지금과 반대로. id 를 주면 그 재료를 고른다.
function TF.Toggle(show, id)
    local f = TF.Create()
    if id and ns.Data.MATERIAL_BY_ID[id] then opts().sel = id end
    if show == nil then show = not f:IsShown() end
    if show then
        if f:IsShown() then
            TF.Refresh()
        else
            TF.day = nil                                -- 다시 열면 시간대별은 마지막 날부터
            f:Show()
        end
        if f.Raise then f:Raise() end
    else
        f:Hide()
    end
    return show
end

-- 시세가 바뀌면(스캔, 가격 기준, 급등 상한) 떠 있을 때만 다시 그린다. 스캔하는 동안은 재료마다 오므로 모아서.
local function soonRefresh()
    if TF.frame and TF.frame:IsShown() then ns.Debounce("trend", 0.5, TF.Refresh) end
end
ns.On("DF_PRICES", soonRefresh)
ns.On("DF_HOUSE", soonRefresh)
