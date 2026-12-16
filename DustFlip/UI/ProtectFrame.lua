-- DustFlip: 분해 금지 목록 창.
--
-- 아이템을 위쪽 칸에 끌어 놓으면 목록에 들어가고, 줄을 오른쪽 클릭하면 빠진다.
-- 가방 패널에서 오른쪽 클릭, 큐 창에서 Ctrl+클릭, /df protect [아이템 링크] 로도 넣을 수 있다.
local _, ns = ...
local L = ns.L
local W = ns.W

local PF = {}
ns.ProtectFrame = PF

local ROWS, ROW_H = 12, 20

--- 커서에 든 아이템을 목록에 넣는다.
local function takeCursor()
    if not GetCursorInfo then return false end
    local kind, id = GetCursorInfo()
    if kind == "item" and id then
        ns.Protect.Set(id, true)
        if ClearCursor then ClearCursor() end
        return true
    end
    return false
end
PF.TakeCursor = takeCursor

local function fillRow(row, id)
    ns.RequestItem(id)
    row.icon:SetTexture(ns.ItemIcon(id) or W.QUESTION_ICON)
    row.name:SetText(ns.ColoredName(id))
    row.cols[1]:SetText(ns.db.learnedNoDE[id] and L.PROT_LEARNED or "")
end

local function onClick(id, button)
    if IsShiftKeyDown() then
        local _, link = ns.GetItemInfo(id)
        ns.InsertLink(link)
        return
    end
    if button == "RightButton" then ns.Protect.Set(id, false) end
end

local function onEnter(id, row)
    local _, link = ns.GetItemInfo(id)
    W.ItemTooltip(row, nil, nil, link or ("item:" .. id), L.PROT_ROW_TIP)
end

function PF.Create()
    if PF.frame then return PF.frame end
    local f = W.Window("DustFlipProtectFrame", L.PROT_TITLE, 300, 410, "protect", {
        point = { "CENTER", -260, 0 }, special = true,
    })

    local drop = CreateFrame("Button", nil, f)
    drop:SetPoint("TOPLEFT", 12, -30)
    drop:SetPoint("RIGHT", f, "RIGHT", -12, 0)
    drop:SetHeight(44)
    drop.bg = drop:CreateTexture(nil, "BACKGROUND")
    drop.bg:SetAllPoints()
    drop.bg:SetColorTexture(1, 1, 1, 0.06)
    drop.text = W.Text(drop, "GameFontNormal", "CENTER")
    drop.text:SetPoint("CENTER")
    drop.text:SetText(L.PROT_DROP)
    drop:SetScript("OnReceiveDrag", takeCursor)
    drop:SetScript("OnClick", takeCursor)
    f.drop = drop
    f:SetScript("OnReceiveDrag", takeCursor)

    f.count = W.Text(f, "GameFontNormalSmall")
    f.count:SetPoint("TOPLEFT", drop, "BOTTOMLEFT", 2, -8)
    f.range = W.Text(f, "GameFontDisableSmall", "RIGHT")
    f.range:SetPoint("TOPRIGHT", drop, "BOTTOMRIGHT", -2, -8)
    f.listTop = CreateFrame("Frame", nil, f)
    f.listTop:SetHeight(1)
    f.listTop:SetPoint("TOPLEFT", 12, -100)
    f.listTop:SetPoint("RIGHT", f, "RIGHT", -12, 0)
    f.list = W.List(f, f.listTop, ROWS, ROW_H, { 60 }, { fill = fillRow, click = onClick, enter = onEnter })
    f.list.rangeText = f.range
    f.empty = W.Text(f, "GameFontDisableSmall", "CENTER")
    f.empty:SetPoint("TOPLEFT", f.listTop, "BOTTOMLEFT", 0, -40)
    f.empty:SetPoint("RIGHT", f, "RIGHT", -12, 0)
    f.empty:SetText(L.PROT_EMPTY)
    f:EnableMouseWheel(true)
    f:SetScript("OnMouseWheel", function(_, delta) f.list:Scroll(delta) end)

    f.hint = W.Text(f, "GameFontDisableSmall")
    f.hint:SetPoint("BOTTOMLEFT", 14, 14)
    f.hint:SetPoint("RIGHT", f, "RIGHT", -14, 0)
    f.hint:SetWordWrap(true)
    f.hint:SetText(L.PROT_HINT)

    f:SetScript("OnShow", function() PF.Refresh() end)
    f:Hide()
    PF.frame = f
    return f
end

function PF.Refresh()
    local f = PF.frame
    if not f or not f:IsShown() then return end
    local ids = ns.Protect.List()
    f.list:SetItems(ids)
    f.count:SetText(string.format(L.PROT_COUNT_FMT, #ids))
    if #ids == 0 then f.empty:Show() else f.empty:Hide() end
end

function PF.Toggle(show)
    local f = PF.Create()
    if show == nil then show = not f:IsShown() end
    if show then f:Show() else f:Hide() end
end

local function soon() if PF.frame and PF.frame:IsShown() then ns.Debounce("protect.refresh", 0.2, PF.Refresh) end end
ns.On("DF_PROTECT", soon)
ns.On("DF_ITEM_INFO", soon)            -- DustFlip 이 물은 아이템 정보가 옴
