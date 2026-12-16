-- DustFlip: 기본 경매장 목록의 줄마다 분해 이익을 적는다.
--
-- 리테일식 경매장(포에버) 목록은 ScrollBox 로 줄을 만든다. 줄이 만들어지거나 다시 채워질 때마다 끼어들어
-- 작은 글자 하나를 붙인다. 줄의 데이터는 BrowseResultsFrame.browseResults 의 번호(index)다.
-- 블리자드 줄 프레임에는 필드를 쓰지 않는다(약한 참조 표에 글자를 따로 기억한다).
-- 창 구조가 예상과 다르면 조용히 꺼지고(사이드 패널·툴팁은 그대로 동작), /df overlay <x> 로 글자 위치를 옮길 수 있다.
local _, ns = ...

local O = { hooked = false }
ns.Overlay = O

local labels = setmetatable({}, { __mode = "k" })

--- 테스트·디버그용: 줄에 붙인 글자.
function O.LabelOf(row) return labels[row] end

local function label(row)
    local fs = labels[row]
    if not fs then
        fs = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        fs:SetJustifyH("RIGHT")
        labels[row] = fs
    end
    fs:ClearAllPoints()
    fs:SetPoint("RIGHT", row, "RIGHT", ns.db.overlay.offset or -150, 0)
    return fs
end

--- 줄 데이터 → 검색 결과 한 건({ itemKey, minPrice, ... }).
function O.ResultOf(data)
    if type(data) == "table" then
        if data.itemKey then return data end
        local i = data.index or data.browseResultIndex
        if type(i) ~= "number" then return nil end
        data = i
    end
    if type(data) ~= "number" then return nil end
    local brf = AuctionHouseFrame and AuctionHouseFrame.BrowseResultsFrame
    local list = brf and brf.browseResults
    if type(list) == "table" and list[data] then return list[data] end
    local all = C_AuctionHouse and C_AuctionHouse.GetBrowseResults and C_AuctionHouse.GetBrowseResults()
    return all and all[data]
end

local function decorate(row, data)
    if data == nil and row.GetElementData then data = row:GetElementData() end
    local fs = label(row)
    local r = ns.db.overlay.enabled and O.ResultOf(data)
    if not r or not r.itemKey or not r.minPrice then fs:SetText("") return end
    local key = r.itemKey
    local ev = ns.Valuation.Evaluate(key.itemID, key.itemLevel)
    if not ev or ev.noDE or not ev.value or ev.value <= 0 then fs:SetText("") return end
    local profit = ev.value - r.minPrice
    if ev.missing then
        fs:SetTextColor(0.6, 0.6, 0.6)
    elseif r.minPrice <= ev.cap then
        fs:SetTextColor(0.3, 1, 0.3)
    elseif profit > 0 then
        fs:SetTextColor(1, 0.85, 0.2)
    else
        fs:SetTextColor(1, 0.35, 0.35)
    end
    fs:SetText(ns.Gold(profit, true) .. (ev.missing and "*" or ""))
end

--- 목록의 ScrollBox 에 연결한다. 성공하면 true.
function O.Hook()
    if O.hooked then return true end
    local ahf = AuctionHouseFrame
    local list = ahf and ahf.BrowseResultsFrame and ahf.BrowseResultsFrame.ItemList
    local box = list and list.ScrollBox
    if not (box and ScrollUtil and ScrollUtil.AddInitializedFrameCallback) then return false end
    -- 콜백 인자는 클라이언트 버전에 따라 (frame, data) 또는 (owner, frame, data) 이므로 둘 다 받는다.
    local function onRow(a, b, c)
        local frame, data
        if type(a) == "table" and a.GetObjectType then frame, data = a, b else frame, data = b, c end
        if type(frame) ~= "table" or not frame.CreateFontString then return end
        local fine, err = pcall(decorate, frame, data)
        if not fine then
            ns.db.overlay.enabled = false   -- 한 번 실패하면 끈다(오류 반복 방지)
            geterrorhandler()(err)
        end
    end
    local ok = pcall(ScrollUtil.AddInitializedFrameCallback, box, onRow, O, true)
    O.hooked = ok and true or false
    O.box = box
    return O.hooked
end

--- 보이는 줄을 다시 칠한다(시세가 바뀌었을 때).
function O.Repaint()
    if not (O.hooked and O.box and O.box.ForEachFrame) then return end
    pcall(O.box.ForEachFrame, O.box, function(frame, data)
        pcall(decorate, frame, data)
    end)
end

ns.On("AUCTION_HOUSE_SHOW", function() C_Timer.After(0, O.Hook) end)
ns.On("DF_PRICES", function() ns.Debounce("overlay", 0.2, O.Repaint) end)
ns.On("DF_OVERLAY", function() ns.Debounce("overlay", 0.05, O.Repaint) end)
-- 정보가 없어 비워 둔 줄: DustFlip 이 물은 아이템 정보가 오면 다시 칠한다(Core/Util.lua "아이템 정보 기다리기")
ns.On("DF_ITEM_INFO", function() ns.Debounce("overlay", 0.2, O.Repaint) end)
