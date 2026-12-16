-- DustFlip: 분해 기록 창. 분해한 아이템을 날짜별로 묶어(최근 날짜부터) 결과 골드, 구매가, 이익을 보여 준다.
--   날짜 줄: [+]/[-] 날짜(요일) · 개수, 그날의 결과 골드 합, 구매가 합, 순이익. 클릭하면 펼치고 접는다
--            (처음에는 가장 최근 날짜만 펼친다).
--   기록 줄: 시각과 아이템, 결과 골드(분해한 순간의 시세), 구매가(경매장에서 산 것만), 이익. 마우스를 올리면 나온 재료.
--   추정 구매가(v0.6.12, 구매 기록 없이 분해한 거래 가능 아이템)는 "~1.20g"처럼 흐리게, 그 값으로 센 이익과
--   추정이 섞인 날짜 줄·전체 합계의 구매가·순이익도 앞에 ~ 를 붙인다.
--   오른쪽 클릭: 지우기(기록 하나 / 그날 전부, 확인 창을 띄운다), [전체 지우기]. Shift+클릭: 채팅에 링크.
--   날짜 줄과 전체 합계는 100g 이상이면 골드 단위로 줄여 쓰고(ns.GoldSum), 정확한 값은 마우스를 올리면 나온다(v0.6.13).
-- 가방 패널의 [분해 기록] 버튼, /df log(/df 기록)로 연다. 기록은 Disenchant/Log.lua.
local _, ns = ...
local L = ns.L
local W = ns.W

local LF = { open = {} }
ns.LogFrame = LF

local ROWS, ROW_H, WIDTH, HEIGHT = 18, 18, 440, 440
local COLS = { 60, 60, 60 }
local LIST_TOP = 44
local PLUS = "|TInterface\\Buttons\\UI-PlusButton-Up:14:14|t "
local MINUS = "|TInterface\\Buttons\\UI-MinusButton-Up:14:14|t "

------------------------------------------------------------------ 지우기 확인 창
local CONFIRM = "DUSTFLIP_CONFIRM_DELETE"
if StaticPopupDialogs then
    StaticPopupDialogs[CONFIRM] = {
        text = "%s",
        button1 = L.BTN_DELETE,
        button2 = L.BTN_CANCEL,
        OnAccept = function(_, data) if type(data) == "function" then data() end end,
        showAlert = 1,
        timeout = 0,
        whileDead = 1,
        hideOnEscape = 1,
        preferredIndex = 3,
    }
end

--- 확인 창을 띄우고, [지우기]를 누르면 fn 을 부른다.
local function confirm(text, fn)
    if StaticPopup_Show then StaticPopup_Show(CONFIRM, text, nil, fn) end
end

local function deleted(n)
    if n and n > 0 then ns.Print(string.format(L.LOG_DELETED_FMT, n)) end
end

function LF.ConfirmDelete(rec)
    local name = rec.id and (rec.link or ns.ColoredName(rec.id)) or L.LOG_UNKNOWN_ITEM
    confirm(string.format(L.LOG_DELETE_ONE_FMT, date("%Y-%m-%d %H:%M", rec.t or 0), name), function()
        deleted(ns.Log.Delete(rec) and 1 or 0)
    end)
end

function LF.ConfirmDeleteDay(d)
    confirm(string.format(L.LOG_DELETE_DAY_FMT, LF.DayLabel(d), d.count), function()
        deleted(ns.Log.DeleteDay(d.day))
    end)
end

function LF.ConfirmClear()
    local n = #ns.Log.List()
    if n == 0 then return end
    confirm(string.format(L.LOG_DELETE_ALL_FMT, n), function() deleted(ns.Log.Clear()) end)
end

------------------------------------------------------------------ 목록
--- "2026-12-09 (수) · 오늘". bare 면 "오늘·어제" 없이.
function LF.DayLabel(d, bare)
    local w = tonumber(date("%w", d.t or 0)) or 0
    local text = string.format("%s (%s)", d.day, L.LOG_WEEKDAYS[w + 1] or "")
    if bare then return text end
    local now = time()
    if d.day == date("%Y-%m-%d", now) then
        text = text .. " · " .. L.LOG_TODAY
    elseif d.day == date("%Y-%m-%d", now - 86400) then
        text = text .. " · " .. L.LOG_YESTERDAY
    end
    return text
end

--- 날짜가 펼쳐져 있는가(정하지 않았으면 가장 최근 날짜만).
local function isOpen(d, first)
    local v = LF.open[d.day]
    if v == nil then return first end
    return v
end

--- 목록 줄: 날짜 줄({ day = 묶음, open }) 다음에, 펼친 날짜면 그날의 기록({ rec })을 최근 것부터.
function LF.Rows(days)
    days = days or ns.Log.Days()
    local rows = {}
    for i, d in ipairs(days) do
        local open = isOpen(d, i == 1)
        rows[#rows + 1] = { day = d, open = open }
        if open then
            for _, rec in ipairs(d.recs) do rows[#rows + 1] = { rec = rec } end
        end
    end
    return rows
end

local function profitColor(fs, v)
    if v == nil then fs:SetTextColor(0.6, 0.6, 0.6)
    elseif v < 0 then fs:SetTextColor(1, 0.35, 0.35)
    else fs:SetTextColor(0.3, 1, 0.3) end
end

--- 글이 칸보다 긴가(매물 제목 줄과 같은 방법: 잘리기 전 글 폭 > 칸 폭. 잴 수 없으면 아니라고 본다).
local function overflows(fs)
    local measure = fs.GetUnboundedStringWidth or fs.GetStringWidth
    local w, room = measure and measure(fs), fs.GetWidth and fs:GetWidth()
    return type(w) == "number" and type(room) == "number" and room > 0 and w > room
end

local function paintDay(row, d, open)
    row.icon:SetTexture(nil)
    local sign, count = open and MINUS or PLUS, " · " .. string.format(L.LOG_COUNT_FMT, d.count)
    row.name:SetText(sign .. LF.DayLabel(d) .. count)
    -- 칸에 다 안 들어가면(영어 "yesterday", 프랑스어 "aujourd'hui"…) "오늘·어제"를 빼서 개수가 잘리지 않게.
    -- 날짜는 그대로이고, "오늘·어제"는 툴팁 제목에 남는다(2026-12-15 영어 화면에서 "2026-12-14 (Mon) · yester…").
    if overflows(row.name) then row.name:SetText(sign .. LF.DayLabel(d, true) .. count) end
    row.name:SetTextColor(1, 0.82, 0)
    -- 합계는 칸(60)에 들어가게 100g 이상이면 골드 단위로(ns.GoldSum). 정확한 값은 툴팁(LF.SumTooltip).
    row.cols[1]:SetText(ns.GoldSum(d.value) .. (d.missing and "*" or ""))
    row.cols[1]:SetTextColor(1, 1, 1)
    local est = d.est > 0
    row.cols[2]:SetText(d.bought > 0 and ns.GoldSum(d.cost, false, est) or "-")
    row.cols[2]:SetTextColor(0.8, 0.8, 0.8)
    row.cols[3]:SetText(d.profit and ns.GoldSum(d.profit, true, est) or "-")     -- 산 아이템만 센 순이익
    profitColor(row.cols[3], d.profit)
end

local function paintRec(row, rec)
    row.icon:SetTexture(rec.id and ns.ItemIcon(rec.link or rec.id) or W.QUESTION_ICON)
    local name = rec.id and (rec.link or ns.ColoredName(rec.id)) or L.LOG_UNKNOWN_ITEM
    row.name:SetText(date("%H:%M", rec.t or 0) .. "  " .. name)
    row.name:SetTextColor(1, 1, 1)
    local v, missing = ns.Log.Value(rec)
    row.cols[1]:SetText(v and (ns.Gold(v) .. (missing and "*" or "")) or "...")
    row.cols[1]:SetTextColor(1, 1, 1)
    local cost, est = ns.Log.Cost(rec)
    local c = est and ns.BagPanel.EST_COLOR or ns.BagPanel.COST_COLOR
    row.cols[2]:SetText(cost and ns.Gold(cost, false, est) or "-")
    row.cols[2]:SetTextColor(c[1], c[2], c[3])
    local p = ns.Log.Profit(rec)
    -- 구매가가 없으면 이익을 셈하지 않는다(-). 구매가는 있는데 전리품을 못 읽었으면 비운다.
    row.cols[3]:SetText(p and ns.Gold(p, true, est) or (cost and "" or "-"))
    profitColor(row.cols[3], p)
end

local function fillRow(row, it)
    if it.day then paintDay(row, it.day, it.open) else paintRec(row, it.rec) end
end

local function onRowClick(it, button)
    if it.day then
        if button == "RightButton" then LF.ConfirmDeleteDay(it.day) return end
        LF.open[it.day.day] = not it.open
        LF.Refresh()
        return
    end
    local rec = it.rec
    if IsShiftKeyDown() then
        if rec.link then ns.InsertLink(rec.link) end
        return
    end
    if button == "RightButton" then LF.ConfirmDelete(rec) end
end

--- 합계(날짜 묶음이나 전체, Log.NewSum)의 정확한 값: 분해 수, 결과, 산 아이템의 결과·구매가(추정 포함)·순이익,
--- 산 값이 없는 아이템. hint 는 맨 아래 안내 줄(없으면 생략).
function LF.SumTooltip(owner, d, title, hint)
    GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
    GameTooltip:SetText(title, 1, 1, 1)
    GameTooltip:AddDoubleLine(L.ST_DE, tostring(d.count), 1, 0.82, 0, 1, 1, 1)
    GameTooltip:AddDoubleLine(L.BAG_DONE_RESULT, ns.Money(d.value) .. (d.missing and "*" or ""), 1, 0.82, 0, 1, 1, 1)
    if d.profit then
        GameTooltip:AddDoubleLine(L.ST_BOUGHT_ACTUAL, string.format(L.ST_COST_FMT, ns.Money(d.boughtValue), d.bought),
            1, 0.82, 0, 1, 1, 1)
        GameTooltip:AddDoubleLine(L.ST_COST, string.format(L.ST_COST_FMT, ns.Money(d.cost), d.bought), 1, 0.82, 0, 1, 1, 1)
        if d.est > 0 then
            GameTooltip:AddDoubleLine(L.ST_EST, string.format(L.ST_COST_FMT, ns.Money(d.estCost), d.est),
                1, 0.82, 0, 0.7, 0.7, 0.7)
        end
        local bad = d.profit < 0
        GameTooltip:AddDoubleLine(L.ST_NET, ns.Money(d.profit), 1, 0.82, 0, bad and 1 or 0.3, bad and 0.35 or 1,
            bad and 0.35 or 0.3)
    end
    if d.free > 0 then
        GameTooltip:AddDoubleLine(L.ST_FREE, string.format(L.ST_COST_FMT, ns.Money(d.freeValue), d.free),
            1, 0.82, 0, 0.7, 0.7, 0.7)
    end
    if hint then GameTooltip:AddLine(hint, 0.5, 0.8, 1, true) end
    GameTooltip:Show()
end

local function onRowEnter(it, row)
    if it.rec then
        ns.BagPanel.DoneTooltip(row, it.rec, L.LOG_REC_TIP)
        return
    end
    LF.SumTooltip(row, it.day, LF.DayLabel(it.day), L.LOG_DAY_TIP)
end

------------------------------------------------------------------ 창
function LF.Create()
    if LF.frame then return LF.frame end
    local f = W.Window("DustFlipLogFrame", L.LOG_TITLE, WIDTH, HEIGHT, "log", { point = { "CENTER", 0, 40 }, special = true })

    f.head = W.ItemRow(f, 14, COLS)
    f.head:SetPoint("TOPLEFT", 12, -30)
    f.head:SetPoint("RIGHT", f, "RIGHT", -W.LIST_RIGHT, 0)
    f.head:EnableMouse(false)
    f.head.name:SetText(L.LOG_COL_NAME)
    f.head.cols[1]:SetText(L.COL_RESULT)
    f.head.cols[2]:SetText(L.COL_BOUGHT)
    f.head.cols[3]:SetText(L.COL_PROFIT)
    for _, fs in ipairs({ f.head.name, f.head.cols[1], f.head.cols[2], f.head.cols[3] }) do fs:SetTextColor(1, 0.82, 0) end

    f.list = W.List(f, f.head, ROWS, ROW_H, COLS, { fill = fillRow, click = onRowClick, enter = onRowEnter })
    f.empty = W.Text(f, "GameFontDisableSmall", "CENTER")
    f.empty:SetPoint("TOPLEFT", f.head, "BOTTOMLEFT", 0, -60)
    f.empty:SetPoint("RIGHT", f, "RIGHT", -12, 0)
    f.empty:SetText(L.LOG_EMPTY)
    f:EnableMouseWheel(true)
    f:SetScript("OnMouseWheel", function(_, delta) f.list:Scroll(delta) end)

    -- 전체 합계(줄 끝까지, 마우스를 올리면 정확한 값)와 조작 안내. 목록 범위("1-18 / 480")는 안내 줄 오른쪽에 둔다:
    -- 0.6.12 까지는 합계 줄 오른쪽에 두어 합계가 "순이익 ~+…"로 잘렸다(v0.6.13).
    local y = -(LIST_TOP + ROWS * ROW_H + 4)
    f.total = W.Text(f, "GameFontNormalSmall")
    f.total:SetPoint("TOPLEFT", 14, y)
    f.total:SetPoint("RIGHT", f, "RIGHT", -14, 0)
    f.totalHover = W.Hover(f, f.total, function(owner)
        if LF.total and LF.total.count > 0 then LF.SumTooltip(owner, LF.total, L.LOG_TOTAL_TITLE) end
    end)
    y = y - 16
    f.range = W.Text(f, "GameFontDisableSmall", "RIGHT")
    f.range:SetPoint("TOPRIGHT", -14, y)
    f.list.rangeText = f.range
    f.hint = W.Text(f, "GameFontDisableSmall")
    f.hint:SetPoint("TOPLEFT", 14, y)
    f.hint:SetPoint("RIGHT", f.range, "LEFT", -6, 0)
    f.hint:SetText(L.LOG_HINT)

    -- [모두 펼치기]·[모두 접기] … [전체 지우기]
    y = y - 22
    f.expand = W.Button(f, L.BTN_EXPAND_ALL, 96, 22, function() LF.SetAllOpen(true) end)
    f.expand:SetPoint("TOPLEFT", 12, y)
    f.collapse = W.Button(f, L.BTN_COLLAPSE_ALL, 96, 22, function() LF.SetAllOpen(false) end)
    f.collapse:SetPoint("LEFT", f.expand, "RIGHT", 4, 0)
    f.clear = W.Button(f, L.BTN_DELETE_ALL, 96, 22, function() LF.ConfirmClear() end)
    f.clear:SetPoint("TOPRIGHT", -12, y)
    W.Tip(f.clear, L.BTN_DELETE_ALL, L.BTN_DELETE_ALL_TIP)
    for _, b in ipairs({ f.expand, f.collapse, f.clear }) do W.FitButton(b, 96) end   -- 다른 언어로 글이 길면 넓힘

    f:SetScript("OnShow", function() LF.Refresh() end)
    LF.frame = f
    f:Hide()
    return f
end

--- 모든 날짜를 펼치거나 접는다.
function LF.SetAllOpen(v)
    for _, d in ipairs((ns.Log.Days())) do LF.open[d.day] = v end
    LF.Refresh()
end

function LF.Refresh()
    local f = LF.frame
    if not f or not f:IsShown() then return end
    local days, total = ns.Log.Days()
    local rows = LF.Rows(days)
    f.list:SetItems(rows)
    if #rows == 0 then f.empty:Show() else f.empty:Hide() end
    LF.total = total
    local est = total.est > 0
    f.total:SetText(string.format(L.LOG_TOTAL_FMT, total.count, ns.GoldSum(total.value) .. (total.missing and "*" or ""),
        ns.GoldSum(total.cost, false, est), total.profit and ns.GoldSum(total.profit, true, est) or "-"))
    if total.count > 0 then f.clear:Enable() else f.clear:Disable() end
end

--- 창 켜기/끄기. show 가 nil 이면 지금과 반대로.
function LF.Toggle(show)
    local f = LF.Create()
    if show == nil then show = not f:IsShown() end
    if show then
        f:Show()
        LF.Refresh()
    else
        f:Hide()
    end
end

local function soonRefresh()
    if LF.frame and LF.frame:IsShown() then ns.Debounce("log.refresh", 0.25, LF.Refresh) end
end
ns.On("DF_STATS", soonRefresh)          -- 분해·전리품·지우기
ns.On("DF_PRICES", soonRefresh)         -- 그때 시세가 없던 재료의 값
ns.On("DF_ITEM_INFO", soonRefresh)     -- DustFlip 이 물은 아이템 정보가 옴
