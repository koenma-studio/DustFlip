-- BrowseOverlay 점검(저장소 맨 위에서: lua tests/overlay.lua)
-- 줄 데이터가 검색 결과 번호(index)일 때와 표일 때, 콜백 인자 두 형태를 모두 처리하는지,
-- 그리고 블리자드 줄 프레임에 필드를 쓰지 않는지 본다.
local ns = { db = { overlay = { enabled = true, offset = -150 } } }
local Stub = setmetatable({}, {})
getmetatable(Stub).__index = function() return Stub end
getmetatable(Stub).__call = function() end
local function frame()
    local f = setmetatable({}, { __index = function() return Stub end })
    f.GetObjectType = function() return "Button" end
    f.CreateFontString = function()
        local fs = setmetatable({}, { __index = function() return Stub end })
        fs.SetText = function(self, t) self.text = t end
        return fs
    end
    return f
end
ns.Valuation = { Evaluate = function() return { value = 50000, cap = 42500 } end }
ns.Gold = function(c, s) return string.format("%s%.2fg", (s and c > 0) and "+" or "", c / 10000) end
ns.On = function() end
ns.Debounce = function() end
geterrorhandler = function() return function(e) error(e) end end
local captured
ScrollUtil = { AddInitializedFrameCallback = function(_, cb) captured = cb end }
C_Timer = { After = function() end }
AuctionHouseFrame = { BrowseResultsFrame = { ItemList = { ScrollBox = {} }, browseResults = {
    [1] = { itemKey = { itemID = 1, itemLevel = 50 }, minPrice = 40000 },
    [2] = { itemKey = { itemID = 2, itemLevel = 50 }, minPrice = 60000 },
} } }
assert(loadfile("DustFlip/UI/BrowseOverlay.lua"))("DustFlip", ns)
assert(ns.Overlay.Hook(), "hook")
local f1, f2, f3 = frame(), frame(), frame()
captured(f1, 1)                                                                  -- (frame, index)
captured(ns.Overlay, f2, 2)                                                      -- (owner, frame, index)
captured(f3, { itemKey = { itemID = 1, itemLevel = 50 }, minPrice = 40000 })     -- (frame, table)
assert(ns.Overlay.LabelOf(f1).text == "+1.00g", tostring(ns.Overlay.LabelOf(f1).text))
assert(ns.Overlay.LabelOf(f2).text == "-1.00g", tostring(ns.Overlay.LabelOf(f2).text))
assert(ns.Overlay.LabelOf(f3).text == "+1.00g", tostring(ns.Overlay.LabelOf(f3).text))
for _, f in ipairs({ f1, f2, f3 }) do
    for k in pairs(f) do
        assert(k == "GetObjectType" or k == "CreateFontString", "wrote a field on a Blizzard row: " .. tostring(k))
    end
end
print("overlay callback OK")
