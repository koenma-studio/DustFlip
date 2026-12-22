-- DustFlip 테스트: 게임 밖에서 Lua 5.1 로 돌린다(가짜 WoW API).
--   lua tests/run.lua        (저장소 맨 위 폴더에서)
-- 계산(기대값·이익 확률·상한·가격 기준), 흐름(경매장 열 때 자동 갱신, [스캔]: 재료 + 무기·방어구 전체, 매물,
-- 구매, 분해 큐·금지 목록, 보안 버튼 겨누기·전투·바쁨·분해 결과, 세션 GPH, 가방 패널의 큐·분해 완료·결과 골드),
-- 슬래시 명령어, 언어 파일의 빠진 키를 확인한다. 화면 배치·실제 경매장·실제 분해는 게임 안에서 확인해야 한다.

local ROOT = (arg and arg[0] and arg[0]:match("^(.*)tests[/\\]run%.lua$")) or "./"
local ADDON_DIR = ROOT .. "DustFlip/"

------------------------------------------------------------------ 가짜 게임 환경
local now = 1000
function GetTime() return now end
function time(t)
    if t then return os.time(t) end                 -- 게임의 time 도 표를 주면 os.time 과 같다
    return 1700000000 + now
end
date = os.date                                       -- 게임의 date 는 os.date 와 같다
local function advance(seconds) now = now + seconds end

local function noop() end
-- 무엇이든 받아 주는 가짜 값: 어떤 키를 읽어도 자기 자신, 부르면 nil.
local Stub = setmetatable({}, {})
getmetatable(Stub).__index = function() return Stub end
getmetatable(Stub).__call = function() return nil end

local Frame = {}
Frame.__index = function(t, k)
    local v = rawget(Frame, k)
    if v ~= nil then return v end
    return Stub
end
local function newFrame(kind, name, parent, template)
    local f = setmetatable({ kind = kind, shown = true, scripts = {}, attrs = {}, events = {}, checked = false,
        parent = parent, template = template }, Frame)
    if type(template) == "string" and template:find("SecureActionButtonTemplate") then f.secure = true end
    if name then _G[name] = f end
    return f
end
function Frame:SetScript(event, fn) self.scripts[event] = fn end
function Frame:GetScript(event) return self.scripts[event] end
function Frame:HookScript(event, fn)
    local old = self.scripts[event]
    if old then self.scripts[event] = function(...) old(...) return fn(...) end else self.scripts[event] = fn end
end
function Frame:RegisterEvent(event) self.events[event] = true end
function Frame:IsShown() return self.shown end
function Frame:Show()
    local was = self.shown
    self.shown = true
    if not was and rawget(self, "toplevel") then self:Raise() end    -- toplevel 은 보일 때 게임이 맨 앞으로
    if not was and self.scripts.OnShow then self.scripts.OnShow(self) end
end
function Frame:Hide()
    local was = self.shown
    self.shown = false
    if was and self.scripts.OnHide then self.scripts.OnHide(self) end
end
function Frame:CreateFontString() local fs = newFrame("FontString") fs.text = "" return fs end
function Frame:CreateTexture() return newFrame("Texture") end
function Frame:SetText(t) self.text = t end
function Frame:SetTextColor(r, g, b) self.color = { r, g, b } end
function Frame:GetText() return self.text end
function Frame:SetTexture(t) self.texture = t end
function Frame:SetAtlas(a) self.atlas = a end
function Frame:SetDesaturated(v) self.desaturated = v and true or false end
function Frame:SetColorTexture(r, g, b, a) rawset(self, "rgba", { r, g, b, a }) end   -- 색 칸(차트·배경)
function Frame:Enable() rawset(self, "disabled", false) end
function Frame:Disable() rawset(self, "disabled", true) end
function Frame:IsEnabled() return rawget(self, "disabled") ~= true end
-- 애니메이션: 반복·회전 설정과 재생 상태만 적어 둔다.
function Frame:CreateAnimationGroup()
    local g = { playing = false, anims = {} }
    function g:SetLooping(v) self.looping = v end
    function g:CreateAnimation(kind)
        local a = { kind = kind }
        function a:SetDegrees(d) self.degrees = d end
        function a:SetDuration(s) self.duration = s end
        self.anims[#self.anims + 1] = a
        return a
    end
    function g:Play() self.playing = true end
    function g:Stop() self.playing = false end
    return g
end
function Frame:SetAttribute(k, v) self.attrs[k] = v end
function Frame:GetAttribute(k) return self.attrs[k] end
function Frame:GetChecked() return self.checked end
function Frame:SetChecked(v) self.checked = v and true or false end
function Frame:GetFrameStrata() return rawget(self, "strata") or "MEDIUM" end
function Frame:SetFrameStrata(s) rawset(self, "strata", s) end
function Frame:SetFixedFrameStrata(v) rawset(self, "fixedStrata", v and true or false) end   -- 부모를 따라 바뀌지 않음
function Frame:IsFixedFrameStrata() return rawget(self, "fixedStrata") == true end
function Frame:SetScale(v) rawset(self, "scale", v) end
function Frame:SetToplevel(v) rawset(self, "toplevel", v and true or false) end
function Frame:IsToplevel() return rawget(self, "toplevel") == true end
-- 맨 앞으로(Raise): 게임은 frame level 과 따로 올린 층을 둔다(10.2.5 GetRaisedFrameLevel). 게임 안에서 경매장 창은
-- level 1 인데 level 501 인 패널 위에 그려졌다. 여기서는 올린 차례만 적는다(RAISES, 뒤일수록 위).
RAISES = {}
function Frame:Raise()
    RAISES[#RAISES + 1] = self
    rawset(self, "raisedLevel", 20000 + #RAISES)
end
function Frame:GetRaisedFrameLevel() return rawget(self, "raisedLevel") or rawget(self, "frameLevel") end
--- 마지막으로 올린 차례(올린 적 없으면 0).
function raisedAt(f)
    for i = #RAISES, 1, -1 do
        if RAISES[i] == f then return i end
    end
    return 0
end
function Frame:GetFrameLevel() return rawget(self, "frameLevel") end     -- 정하지 않았으면 nil(모름)
function Frame:SetFrameLevel(l) rawset(self, "frameLevel", l) end
function Frame:GetPoint() return "CENTER", nil, "CENTER", 0, 0 end
function Frame:SetPoint(...)
    local pts = rawget(self, "points")              -- 없는 키는 Stub 이 대신 돌려주므로 rawget
    if not pts then pts = {} rawset(self, "points", pts) end
    pts[#pts + 1] = { ... }
end
function Frame:SetSize(w, h) self.width, self.height = w, h end
function Frame:SetClampedToScreen(v) rawset(self, "clamped", v and true or false) end   -- 화면 밖으로 나가지 않는가
function Frame:EnableMouse(v) rawset(self, "mouse", v and true or false) end   -- 클릭을 받는가(뒤로 새지 않는가)
function Frame:RegisterForDrag(...) rawset(self, "drag", { ... }) end
function Frame:SetTexCoord(...) rawset(self, "texCoord", { ... }) end
function Frame:IsMouseEnabled() return rawget(self, "mouse") == true end
function Frame:SetAlpha(a) rawset(self, "alpha", a) end                    -- 투명도(0 = 보이지 않음)
function Frame:GetAlpha() return rawget(self, "alpha") or 1 end
function Frame:GetLeft() return self.left end
function Frame:GetRight() return self.right end
function Frame:GetBottom() return self.bottom end
function Frame:GetParent() return self.parent end
-- 보안 버튼 클릭 흉내: PreClick → (보안 동작: 그 순간의 버튼 설정으로 시전) → PostClick
SECURE_CASTS = {}
function Frame:Click(button, down)
    button = button or "LeftButton"
    if self.scripts.PreClick then self.scripts.PreClick(self, button, down) end
    if self.scripts.OnClick then self.scripts.OnClick(self, button, down) end
    if self.secure and not down and self.attrs.type == "spell" then
        SECURE_CASTS[#SECURE_CASTS + 1] = { spell = self.attrs.spell, bag = self.attrs["target-bag"], slot = self.attrs["target-slot"] }
    end
    if self.scripts.PostClick then self.scripts.PostClick(self, button, down) end
end
function CreateFrame(kind, name, parent, template) return newFrame(kind, name, parent, template) end

UIParent = newFrame("Frame")
DEFAULT_CHAT_FRAME = { lines = {}, AddMessage = function(self, m) self.lines[#self.lines + 1] = m end }
local function chatHas(text)
    for _, l in ipairs(DEFAULT_CHAT_FRAME.lines) do
        if l:find(text, 1, true) then return true end
    end
    return false
end
GameTooltip = newFrame("GameTooltip")
GameTooltip.lines = {}
function GameTooltip:AddLine(t) self.lines[#self.lines + 1] = tostring(t) end
function GameTooltip:AddDoubleLine(a, b) self.lines[#self.lines + 1] = tostring(a) .. " | " .. tostring(b) end
function GameTooltip:GetItem() return nil, nil end
function GameTooltip:SetOwner(owner, anchor, x, y) self.owner, self.anchor, self.ofsX, self.ofsY = owner, anchor, x, y end
function GameTooltip:GetOwner() return self.owner end

C_Timer = {
    queue = {}, timers = {},
    After = function(_, fn) C_Timer.queue[#C_Timer.queue + 1] = fn end,
    NewTimer = function(delay, fn)
        local t = { fn = fn, delay = delay, Cancel = function(self) self.cancelled = true end }
        C_Timer.timers[#C_Timer.timers + 1] = t
        return t
    end,
    NewTicker = function() return { Cancel = noop } end,
}
local function runTimers()
    for _ = 1, 50 do
        local q = C_Timer.queue
        if #q == 0 then return end
        C_Timer.queue = {}
        for _, fn in ipairs(q) do fn() end
    end
end
function geterrorhandler() return function(err) error(err, 0) end end
function GetLocale() return "koKR" end
function GetRealmName() return "" end                -- 포에버: 서버 이름이 비어 있다
function GetCurrentRegionName() return "KR" end
Enum = {
    AuctionHouseSortOrder = { Price = 0 }, TooltipDataType = { Item = 0 },
    GameRule = { HardcoreRuleset = 1, PvPRuleset = 2, RPRuleset = 3 },
    AuctionHouseFilter = { UncommonQuality = 11, RareQuality = 12, EpicQuality = 13 },
}
-- 경매장 로딩 그림(도는 고리)이 있는 클라이언트
C_Texture = { GetAtlasInfo = function(name)
    if name == "auctionhouse-ui-loadingspinner" then return { width = 64, height = 64 } end
end }
C_GameRules = { IsGameRuleActive = function(rule) return rule == Enum.GameRule.PvPRuleset end }
function UnitFactionGroup(unit) if unit == "player" then return "Alliance" end return NPC_FACTION end
PLAYER_NAME = "가죽마부"                              -- 구매를 적은 캐릭터(계정 공통 구매 기록, v0.6.12)
function UnitName(unit) if unit == "player" then return PLAYER_NAME end end
function UnitExists() return true end
COMBAT = false
function InCombatLockdown() return COMBAT end
MOD = {}
function IsShiftKeyDown() return MOD.shift == true end
function IsAltKeyDown() return MOD.alt == true end
function IsControlKeyDown() return MOD.ctrl == true end
-- 전역 GetCoinTextureString 은 일부러 없다(포에버에 없음).
C_CurrencyInfo = { GetCoinTextureString = function(c)
    return string.format("%dg%02ds%02dc", math.floor(c / 10000), math.floor(c / 100) % 100, c % 100)
end }
-- 비밀값: 숫자와 크기를 비교하면 Lua 오류가 난다(게임과 같다).
SECRET = setmetatable({}, { __tostring = function() return "<secret>" end })
-- 비밀 숫자(다른 창의 위치·층 등): 게임처럼 type 은 "number" 인데, 셈·비교하면 오류가 난다. type 만 보는 코드는 그대로
-- 지나가 셈하다 멈춘다(2026-12-13 층 기록: "attempt to perform arithmetic on local 'l' (a secret number value …)").
local function secretMath() error("attempt to perform arithmetic on a secret number value", 2) end
SECRET_NUM = setmetatable({}, { __tostring = function() return "<secret number>" end, __add = secretMath,
    __sub = secretMath, __mul = secretMath, __div = secretMath, __mod = secretMath, __pow = secretMath,
    __unm = secretMath, __concat = secretMath, __lt = secretMath, __le = secretMath })
local rawType = type
function type(v)
    if rawequal(v, SECRET_NUM) then return "number" end
    return rawType(v)
end
function issecretvalue(v) return rawequal(v, SECRET) or rawequal(v, SECRET_NUM) end
ITEM_QUALITY_COLORS = { [2] = { hex = "|cff1eff00" }, [3] = { hex = "|cff0070dd" }, [4] = { hex = "|cffa335ee" } }
NUM_BAG_SLOTS = 0
SlashCmdList = {}
UISpecialFrames = {}
-- 확인 창: 띄운 것만 적어 두고, 테스트가 [지우기](OnAccept)를 직접 누른다.
StaticPopupDialogs = {}
function StaticPopup_Show(which, text, text2, data) POPUP = { which = which, text = text, text2 = text2, data = data } return {} end
local function acceptPopup()
    local p = POPUP
    POPUP = nil
    StaticPopupDialogs[p.which].OnAccept({}, p.data)
end
C_AddOns = { GetAddOnMetadata = function() return "0.6.10" end }
MONEY = 10000000                                       -- 보유 골드 1000g
function GetMoney() return MONEY end
-- 비전 수거기 아이콘: 테스트 아이템 DB 에는 그 아이템이 없어서 버프 주문 아이콘으로 넘어간다.
-- 마력 추출(13262)의 아이콘 번호는 테스트용 값이다.
C_Spell = {
    GetSpellTexture = function(id)
        if id == 1283701 then return 4620670 end
        if id == 13262 then return 900013262 end
    end,
    GetSpellName = function(id) if id == 13262 then return "마력 추출" end end,
}
SPELL_FAILED_CANT_BE_DISENCHANTED = "Item cannot be disenchanted"
SPELL_FAILED_CANT_BE_DISENCHANTED_SKILL = "Your enchanting skill is not high enough"
ERR_INV_FULL = "Inventory is full."
function UnitCastingInfo() return CASTING end
function UnitChannelInfo() return nil end
LootFrame = newFrame("Frame")
LootFrame.shown = false
function SpellIsTargeting() return false end
SpellStopTargeting = noop
LOOT = {}
function GetNumLootItems() return #LOOT end
function GetLootSlotLink(i) return LOOT[i] and LOOT[i].link end
function GetLootSlotInfo(i) return nil, nil, LOOT[i] and LOOT[i].qty end
function GetCursorInfo()
    if CURSOR then return "item", CURSOR, "|Hitem:" .. CURSOR .. "|h[x]|h" end
    if CURSOR_MACRO then return "macro", CURSOR_MACRO end
end
function ClearCursor() CURSOR, CURSOR_MACRO = nil, nil end
-- 가짜 매크로: MACROS[번호] = { name, icon, body, perChar }. 공용 칸 1~120, 캐릭터 칸 121~138(게임과 같다).
-- 칸이 가득 차면 CreateMacro 가 오류를 낸다. 전투 중에는 막힌다(게임: ADDON_ACTION_BLOCKED).
MAX_ACCOUNT_MACROS, MAX_CHARACTER_MACROS = 120, 18
MACROS = {}
function GetNumMacros()
    local general, perChar = 0, 0
    for i in pairs(MACROS) do
        if i <= MAX_ACCOUNT_MACROS then general = general + 1 else perChar = perChar + 1 end
    end
    return general, perChar
end
function GetMacroInfo(i) local m = MACROS[i] if m then return m.name, m.icon, m.body end end
function CreateMacro(name, icon, body, perChar)
    if COMBAT then error("blocked in combat") end
    local from, to = 1, MAX_ACCOUNT_MACROS
    if perChar then from, to = MAX_ACCOUNT_MACROS + 1, MAX_ACCOUNT_MACROS + MAX_CHARACTER_MACROS end
    for i = from, to do
        if not MACROS[i] then
            MACROS[i] = { name = name, icon = icon, body = body, perChar = perChar and true or false }
            return i
        end
    end
    error("too many macros")
end
function EditMacro(i, name, icon, body)
    if COMBAT then error("blocked in combat") end
    local m = MACROS[i]
    if not m then error("no such macro") end
    m.name, m.icon, m.body = name or m.name, icon or m.icon, body or m.body
    return i
end
function PickupMacro(i) CURSOR, CURSOR_MACRO = nil, i end
function HandleModifiedItemClick() return false end
function hooksecurefunc(a, b, c)
    if type(a) == "string" then
        local orig = _G[a]
        _G[a] = function(...) local r = orig(...) b(...) return r end
    else
        local orig = a[b]
        a[b] = function(...) local r = orig(...) c(...) return r end
    end
end
-- 가짜 우편함: MAIL[번호] = { kind = "buyer"(경매 낙찰)/"seller", itemName, bid, id, link, qty }.
-- 꺼내기(TakeInboxItem·AutoLootMailItem)는 꺼낸 우편 번호만 적는다(가방에 넣는 것은 테스트가 한다).
MAIL, MAIL_TAKEN = {}, {}
function GetInboxInvoiceInfo(i)
    local m = MAIL[i]
    if not m then return nil end
    return m.kind, m.itemName, "판매자", m.bid, m.bid, 0, 0, nil, nil, nil, m.qty or 1
end
function GetInboxText() end
function GetInboxItem(i) local m = MAIL[i] if m then return m.itemName, m.id, 134400, m.qty or 1, 2, true end end
function GetInboxItemLink(i) return MAIL[i] and MAIL[i].link end
function TakeInboxItem(i) MAIL_TAKEN[#MAIL_TAKEN + 1] = i end
function AutoLootMailItem(i) MAIL_TAKEN[#MAIL_TAKEN + 1] = i end
EventRegistry = { RegisterCallback = noop }
TooltipDataProcessor = { AddTooltipPostCall = function(_, fn) TT_CALLBACK = fn end }
ContainerFrame1 = newFrame("Frame")
ContainerFrame1.shown = false
ContainerFrame1.left = 900
for i = 2, 3 do                                          -- 재료 가방·작은 가방(가방 창이 여러 줄일 때)
    newFrame("Frame", "ContainerFrame" .. i).shown = false
end

-- 아이템 DB: id = { 이름, 등급, 템렙, classID, subclassID, 착용 부위, 상점 판매가 }
local ITEMS = {
    [13856] = { "룬매듭 허리띠", 2, 51, 4, 1, "INVTYPE_WAIST", 1500 },
    [7944] = { "눈부신 미스릴 레이피어", 2, 48, 2, 7, "INVTYPE_WEAPON", 4000 },
    [15325] = { "명사수 화승총", 2, 60, 2, 3, "INVTYPE_RANGED", 200000 },
    [16685] = { "원소술사 허리띠", 3, 58, 4, 1, "INVTYPE_WAIST", 8000 },
    [4614] = { "분해 불가 템", 2, 40, 4, 1, "INVTYPE_WAIST", 100 },
    [6125] = { "속옷", 2, 10, 4, 0, "INVTYPE_BODY", 10 },
}
local function idOf(x) return type(x) == "number" and x or tonumber(tostring(x):match("item:(%d+)")) end
local function linkOf(id) return "|cff1eff00|Hitem:" .. id .. "::::|h[" .. ITEMS[id][1] .. "]|h|r" end
BAGS = {}
EQUIPPED = {}       -- 착용 칸 번호 → { guid }
-- 아이템 ID → true: 클라이언트에 정보가 없다(받지 않았거나 버림). 등급·이름·템렙은 못 읽고, 분류·부위·아이콘은
-- 클라이언트 자료(GetItemInfoInstant)라 읽힌다.
UNCACHED = {}
C_Item = {
    GetItemInfo = function(x)
        local id = idOf(x)
        local i = id and not UNCACHED[id] and ITEMS[id]
        if not i then return nil end
        return i[1], linkOf(id), i[2], i[3], 1, "Armor", "Misc", 1, i[6], 134400, i[7]
    end,
    GetItemInfoInstant = function(x)
        local id = idOf(x)
        local i = id and ITEMS[id]
        if not i then return nil end
        return id, nil, nil, i[6], nil, i[4], i[5]
    end,
    GetItemQualityByID = function(x)
        local id = idOf(x)
        if UNCACHED[id] then return nil end
        return ITEMS[id] and ITEMS[id][2]
    end,
    GetDetailedItemLevelInfo = function(x) local id = idOf(x) return ITEMS[id] and ITEMS[id][3] end,
    GetItemNameByID = function(id) return ITEMS[id] and ITEMS[id][1] end,
    RequestLoadItemDataByID = noop,
    DoesItemExist = function(loc)
        if loc.equipSlot then return EQUIPPED[loc.equipSlot] ~= nil end
        return BAGS[loc.slot] ~= nil
    end,
    GetItemGUID = function(loc)
        if loc.equipSlot then return EQUIPPED[loc.equipSlot] and EQUIPPED[loc.equipSlot].guid end
        return BAGS[loc.slot] and BAGS[loc.slot].guid
    end,
}
ItemLocation = {}
ItemLocation.__index = ItemLocation
function ItemLocation:CreateFromBagAndSlot(bag, slot) return setmetatable({ bag = bag, slot = slot }, ItemLocation) end
function ItemLocation:IsBagAndSlot() return self.bag ~= nil end
function ItemLocation:GetBagAndSlot() return self.bag, self.slot end
function ItemLocation:CreateFromEquipmentSlot(slot) return setmetatable({ equipSlot = slot }, ItemLocation) end
function ItemLocation:IsEquipmentSlot() return self.equipSlot ~= nil end

-- 가짜 경매장. 찾아보기(SendBrowseQuery)는 보낸 검색만 적어 두고, 답(쪽)은 테스트가 이벤트로 보낸다.
local AH = { commodity = {}, browse = {}, items = {}, bids = {}, ready = true, browseQueries = 0, moreRequests = 0,
    full = true, keyInfo = {}, byKey = {} }
-- 아이템 검색 결과: AH.byKey["아이템ID:템렙:접미사"]가 있으면 그것, 없으면 AH.items[아이템ID](템렙·접미사 무시).
local function itemResults(key)
    local list = AH.byKey[key.itemID .. ":" .. (key.itemLevel or 0) .. ":" .. (key.itemSuffix or 0)]
    if list ~= nil then return list end
    return AH.items[key.itemID]
end
C_AuctionHouse = {
    IsThrottledMessageSystemReady = function() return AH.ready end,
    MakeItemKey = function(id, l, s, p) return { itemID = id, itemLevel = l or 0, itemSuffix = s or 0, battlePetSpeciesID = p or 0 } end,
    SendSearchQuery = function(key) AH.lastSearch = key.itemID end,
    GetNumCommoditySearchResults = function(id) return #(AH.commodity[id] or {}) end,
    GetCommoditySearchResultInfo = function(id, i) return AH.commodity[id][i] end,
    GetBrowseResults = function() return AH.browse end,
    SendBrowseQuery = function(query) AH.lastBrowse, AH.full = query, false AH.browseQueries = AH.browseQueries + 1 end,
    RequestMoreBrowseResults = function() AH.moreRequests = AH.moreRequests + 1 end,
    HasFullBrowseResults = function() return AH.full end,
    SearchForFavorites = function() end,
    HasSearchResults = function(key) return itemResults(key) ~= nil end,
    GetNumItemSearchResults = function(key) return #(itemResults(key) or {}) end,
    GetItemSearchResultInfo = function(key, i) return itemResults(key)[i] end,
    PlaceBid = function(id, amount) AH.bids[#AH.bids + 1] = { id = id, amount = amount } end,
    -- 경매 번호로 경매 정보(기본 창의 [즉시 구입]으로 살 때 DustFlip 이 무엇을 샀는지 알아내는 데 쓴다)
    GetAuctionInfoByID = function(id) return AH.auctionInfo and AH.auctionInfo[id] end,
    -- 아이템 키 정보(접미사가 붙은 이름): AH.keyInfo["아이템ID:접미사"]. 없으면 아직 못 받은 것(nil)
    GetItemKeyInfo = function(key) return AH.keyInfo[key.itemID .. ":" .. (key.itemSuffix or 0)] end,
}
C_Container = {
    GetContainerNumSlots = function(bag) return bag == 0 and 8 or 0 end,
    GetContainerItemInfo = function(_, slot) return BAGS[slot] end,
    GetContainerItemID = function(_, slot) return BAGS[slot] and BAGS[slot].itemID end,
    GetItemCooldown = function() return 0, 0 end,
    GetContainerItemEquipmentSetInfo = function(_, slot) return BAGS[slot] and BAGS[slot].inSet or false end,
}
AURAS = {}
C_UnitAuras = {
    GetPlayerAuraBySpellID = function(id)
        for _, a in ipairs(AURAS) do if a.spellId == id then return a end end
        return nil
    end,
    GetAuraDataByIndex = function(_, i) return AURAS[i] end,
}
------------------------------------------------------------------ 애드온 불러오기
local ns = {}
local function load(path)
    local chunk, err = loadfile(ADDON_DIR .. path)
    if not chunk then error(err) end
    chunk("DustFlip", ns)
end
for line in io.lines(ADDON_DIR .. "DustFlip.toc") do
    local file = line:match("^([%w\\/_]+%.lua)%s*$")
    if file then load((file:gsub("\\", "/"))) end
end

-- 이벤트 보내기: ns.On 은 게임 이벤트와 내부 이벤트를 같은 표로 돌리므로 ns.Fire 로 흉내 낸다.
local function fire(event, ...) ns.Fire(event, ...) end

------------------------------------------------------------------ 검사 도구
local passed, failed = 0, 0
local function check(name, cond, detail)
    if cond then passed = passed + 1 else failed = failed + 1 print("FAIL " .. name .. (detail and (": " .. tostring(detail)) or "")) end
end
local function near(a, b, tol) return a ~= nil and b ~= nil and math.abs(a - b) <= (tol or 1) end

------------------------------------------------------------------ 1. 시작
fire("ADDON_LOADED", "DustFlip")
fire("PLAYER_LOGIN")
fire("PLAYER_ENTERING_WORLD")
runTimers()
check("db 초기화", ns.db and ns.db.capRatio == 0.90 and DustFlipDB == ns.db)
check("캐릭터 db", type(ns.char.queue) == "table" and DustFlipCharDB == ns.char)
check("한국어 문자열", ns.L.BAG_TITLE == "DustFlip 가방")
check("단축키 이름", _G["BINDING_NAME_CLICK DustFlipDEButton:LeftButton"] == "분해 큐: 다음 아이템 분해")
check("보안 버튼이 접속 때 생김", _G.DustFlipDEButton ~= nil and _G.DustFlipDEButton.secure == true)
check("/df 등록", SLASH_DUSTFLIPSHORT1 == "/df" and SlashCmdList.DUSTFLIPSHORT ~= nil)
check("/dflip 등록", SLASH_DUSTFLIP2 == "/dflip")
check("돈 표시(C_CurrencyInfo)", ns.Money(12345) == "1g23s45c", ns.Money(12345))
-- 상한처럼 '이 값 이하'인 값은 실버 아래를 버린다: 반올림하면 상한 6g48s80c 가 6.49g 로 보여 6.49g 경매가 상한
-- 이하처럼 보였다(v0.6.9).
check("상한 표시는 실버 아래를 버림(6g48s80c → 6.48g, 짧은 표기는 6.49g)", ns.GoldDown(64880) == "6.48g"
    and ns.Gold(64880) == "6.49g" and ns.GoldDown(64899) == "6.48g" and ns.GoldDown(65000) == "6.50g"
    and ns.GoldDown(99) == "0.00g" and ns.GoldDown(nil) == "-", ns.GoldDown(64880))
check("로드 메시지", chatHas("DustFlip 0.6.10") and chatHas("가방 패널(분해 큐): /df"))
check("설정 창 생성", ns.Options.panel ~= nil)
check("기본값: 경매장 등급 고급·희귀 켬(영웅 끔), 예산 = 보유 골드, 가격 기준 하위 10%", ns.db.ahQuality.green == true
    and ns.db.ahQuality.blue == true and ns.db.ahQuality.epic == false and ns.db.fill.blue == true
    and ns.db.budgetMode == "gold" and ns.db.version == 8 and ns.db.priceMethod == "p10")
-- 0.6.16: 구매 기준을 분해 기록으로 다시 정했다(상한 85% → 90%, 최소 이익 0 → 0.5골드, 한 개 최대 10골드는 그대로).
-- 경매장을 열 때 자동 스캔은 기본 끔. 사용법 안내는 아직 안 봄(빈 표).
check("기본값(v0.6.16): 상한 90% · 최소 이익 0.5골드 · 한 개 최대 10골드, 자동 스캔 끔, 안내는 안 봄",
    ns.db.capRatio == 0.90 and ns.db.minProfit == 5000 and ns.db.maxPrice == 100000 and ns.db.autoScan == false
    and type(ns.db.guide) == "table" and next(ns.db.guide) == nil and ns.DEFAULTS.guide ~= ns.db.guide)
check("0.3 설정(파란템 포함 · 시세 출처)은 없음", ns.db.includeBlue == nil and ns.db.priceSource == nil and ns.db.freshHours == nil)
check("[분해] 버튼은 하나: UIParent 에 숨어 있는 DustFlipDEButton(가방 패널이 이 버튼을 올림)",
    _G.DustFlipDEButton.parent == UIParent and not _G.DustFlipDEButton:IsShown()
    and ns.BagPanel.deButton == _G.DustFlipDEButton and _G.DustFlipBagDEButton == nil and #ns.DEFrame.buttons == 1)
check("분해 큐 창은 없음", _G.DustFlipDEFrame == nil and ns.DEFrame.Toggle == nil)
-- 0.2 에서 쓰던 저장 설정(파란템 끔)은 0.3 기본값(켬)으로, 0.3 의 "파란템 포함"은 0.4 의 희귀 칸으로 옮긴다.
-- 다른 설정은 그대로(여기서는 한 개 최대 가격으로 본다. 상한 비율은 0.6.16 옮기기가 새 기본값으로 맞춘다).
do
    local current = DustFlipDB
    DustFlipDB = { version = 2, includeBlue = false, maxPrice = 70000, fill = { green = true, blue = false } }
    ns.InitDB()
    check("저장 설정 옮기기(v2 → v8)", ns.db.ahQuality.blue == true and ns.db.includeBlue == nil
        and ns.db.fill.blue == true and ns.db.budgetMode == "gold" and ns.db.version == 8 and ns.db.maxPrice == 70000)
    DustFlipDB = { version = 3, includeBlue = false, priceSource = "own", freshHours = 24, maxPrice = 75000 }
    ns.InitDB()
    check("저장 설정 옮기기(v3 → v8): 파란템 끔 → 희귀 끔, 시세 출처 설정 지움", ns.db.ahQuality.blue == false
        and ns.db.ahQuality.green == true and ns.db.ahQuality.epic == false and ns.db.includeBlue == nil
        and ns.db.priceSource == nil and ns.db.freshHours == nil and ns.db.version == 8 and ns.db.maxPrice == 75000)
    DustFlipDB = { version = 4, deFrame = { shown = true }, frames = { queue = { "CENTER", "CENTER", 1, 2 },
        bag = { "CENTER", "CENTER", 3, 4 } }, autoOpenQueue = false }
    ns.InitDB()
    check("저장 설정 옮기기(v4 → v8): 분해 큐 창 설정·위치를 지움, 다른 값은 그대로", ns.db.deFrame == nil
        and ns.db.frames.queue == nil and ns.db.frames.bag[3] == 3 and ns.db.autoOpenQueue == false
        and ns.db.version == 8)
    -- 0.6.7: 가격 기준이 개수 평균(20·50·100개)에서 하위 10%·20%로. 최저가는 그대로.
    for old, new in pairs({ avg20 = "p10", avg50 = "p20", avg100 = "p20", min = "min", p20 = "p20" }) do
        DustFlipDB = { version = 5, priceMethod = old, maxPrice = 80000 }
        ns.InitDB()
        check("저장 설정 옮기기(v5 → v8): 가격 기준 " .. old .. " → " .. new, ns.db.priceMethod == new
            and ns.db.version == 8 and ns.db.maxPrice == 80000, ns.db.priceMethod)
    end
    -- 0.6.8: 비전 수거기 기대값(수거기 열)을 기본 기준으로. 꺼 둔 설정도 한 번 다시 켠다(그 뒤로는 고른 대로).
    DustFlipDB = { version = 6, salvager = false, maxPrice = 90000 }
    ns.InitDB()
    check("저장 설정 옮기기(v6 → v8): 비전 수거기 보너스 포함을 다시 켬", ns.db.salvager == true and ns.db.version == 8
        and ns.db.maxPrice == 90000)
    ns.db.salvager = false
    ns.InitDB()
    check("옮긴 뒤에 끈 설정은 그대로", ns.db.salvager == false and ns.db.version == 8)
    -- 0.6.16: 구매 기준의 상한 비율·최소 이익을 새 기본값(90% · 0.5골드)으로, 자동 스캔은 끔으로 한 번 맞춘다(만든 사람의
    -- 0.6.15 설정은 94% · 0 · 자동 스캔 끔이었다). 한 개 최대 가격과 다른 설정은 그대로. 사용법 안내는 한 번 뜬다.
    DustFlipDB = { version = 7, capRatio = 0.94, minProfit = 0, autoScan = true, maxPrice = 120000, salvager = false,
        deRequireBuff = true }
    ns.InitDB()
    check("저장 설정 옮기기(v7 → v8): 상한 94% → 90%, 최소 이익 0 → 0.5골드, 자동 스캔 끔, 다른 값은 그대로",
        ns.db.version == 8 and ns.db.capRatio == 0.90 and ns.db.minProfit == 5000 and ns.db.autoScan == false
        and ns.db.maxPrice == 120000 and ns.db.salvager == false and ns.db.deRequireBuff == true
        and type(ns.db.guide) == "table" and next(ns.db.guide) == nil)
    ns.db.capRatio, ns.db.minProfit, ns.db.autoScan = 0.94, 2000, true
    ns.InitDB()
    check("옮긴 뒤에 바꾼 구매 기준·자동 스캔은 그대로", ns.db.capRatio == 0.94 and ns.db.minProfit == 2000
        and ns.db.autoScan == true and ns.db.version == 8)
    DustFlipDB = current
    ns.InitDB()
    check("저장 설정 되돌림", ns.db == current and ns.db.capRatio == 0.90)
end
-- 아래 테스트는 0.6.15 까지의 기본값(상한 85% · 최소 이익 0 · 열 때 자동 스캔 켬)으로 쓰였다: 그 값으로 맞춰 둔다.
-- 사용법 안내(UI/Guide.lua)는 본 것으로 적어 두어 다른 테스트에 끼어들지 않게 한다(안내는 '사용법 안내'에서 따로 본다).
ns.db.capRatio, ns.db.minProfit, ns.db.autoScan = 0.85, 0, true
ns.db.guide = { ah = true, bag = true }
-- 0.5 의 세션(분해 기록 done 이 세션 안에 있었다)은 분해 기록(log)으로 옮기고, 세션은 번호로 그 기록을 센다.
do
    local currentChar = DustFlipCharDB
    DustFlipCharDB = { version = 1, queue = {}, stats = { start = time() - 100, last = time() - 50, spent = 5000,
        bought = 1, de = 2, expected = 30000, mats = { [11176] = 3 }, done = {
            { id = 13856, link = linkOf(13856), t = time() - 90, expected = 14000, mats = { [11176] = 1 } },
            { id = 7944, link = linkOf(7944), t = time() - 60, expected = 16000, mats = { [11176] = 2 } } } } }
    ns.InitDB()
    local s = ns.Stats.Summary()
    check("캐릭터 저장 데이터 옮기기(v1 → v2): 0.5 세션의 분해 기록을 분해 기록으로", ns.char.version == 2
        and #ns.char.log == 2 and ns.char.log[2].id == 7944 and ns.char.stats.done == nil and ns.char.stats.id == 1
        and s.de == 2 and s.expected == 30000 and s.spent == 5000 and s.mats[11176] == 3 and #ns.Stats.Done() == 2)
    DustFlipCharDB = currentChar
    ns.InitDB()
    check("캐릭터 저장 데이터 되돌림", ns.char == currentChar and ns.char.version == 2 and #ns.char.log == 0
        and type(ns.db.bought) == "table")
end
-- 등급 이름: 게임의 정식 이름(ITEM_QUALITY3_DESC 등)이 먼저, 없으면 언어 파일.
check("등급 이름(언어 파일): 고급·희귀·영웅", ns.QualityName(2) == "고급" and ns.QualityName(3) == "희귀"
    and ns.QualityName(4) == "영웅")
ITEM_QUALITY3_DESC = "희귀(게임)"
check("등급 이름: 게임 문자열을 먼저, 등급 색", ns.QualityName(3) == "희귀(게임)"
    and ns.QualityName(3, true) == "|cff0070dd희귀(게임)|r")
ITEM_QUALITY3_DESC = nil

------------------------------------------------------------------ 2. 시세 계산
check("평균", ns.Prices.PriceOfCheapest({ { 100, 10 }, { 110, 10 } }, 20) == 105)
local p, thin = ns.Prices.PriceOfCheapest({ { 100, 1 }, { 200, 19 } }, 20)
check("얇은 매물 → 중앙값", p == 200 and thin == true)
check("가장 싼 units 개만: 15개 = 100×10 + 110×5", ns.Prices.PriceOfCheapest({ { 100, 10 }, { 110, 10 }, { 500, 5 } }, 15)
    == 103)
p, thin = ns.Prices.PriceOfCheapest({ { 100, 2 }, { 300, 10 } }, 5)
check("자른 매물의 중앙값: 5개 중 3번째(100×2, 300×3)", p == 300 and thin == true)
check("매물 없음", ns.Prices.PriceOfCheapest({}, 5) == nil)

------------------------------------------------------------------ 3. 시세 키(서버 이름이 빈 포에버)
check("시세 키 = 지역 규칙|진영", ns.House.Key("faction") == "KR PvP|Alliance", ns.House.Key("faction"))
check("중립 시세 키", ns.House.Key("neutral") == "KR PvP|Neutral")

------------------------------------------------------------------ 4. 경매장을 열면 자동 갱신
AuctionHouseFrame = newFrame("Frame")
NPC_FACTION = "Alliance"
-- KR PvP 얼라 2026-12-09 오전 최저가(동). 환상 가루(11137, Vision) 12s20c, 환영 가루(16204, Illusion) 23s40c.
local KR = {
    [11083] = 640, [11137] = 1220, [11176] = 2400, [16204] = 2340,
    [10938] = 329, [10939] = 490, [10998] = 1093, [11082] = 3800, [11134] = 1095, [11135] = 3300,
    [11174] = 10220, [11175] = 32490, [16202] = 19500, [16203] = 50984,
    [10978] = 800, [11084] = 7999, [11138] = 1290, [11139] = 4831, [11177] = 8899, [11178] = 11986,
    [14343] = 9580, [14344] = 23244,
}
for id, price in pairs(KR) do
    AH.commodity[id] = { { unitPrice = price, quantity = 50, numOwnerItems = 0 } }
end
-- 이상한 가루: 가격 기준별 값 시험용. 맨 앞 10개는 내 매물이라 빠져야 한다.
AH.commodity[10940] = {
    { unitPrice = 150, quantity = 10, numOwnerItems = 10 },
    { unitPrice = 199, quantity = 5, numOwnerItems = 0 },
    { unitPrice = 210, quantity = 30, numOwnerItems = 0 },
    { unitPrice = 400, quantity = 200, numOwnerItems = 0 },
}
-- 요청 줄의 요청에 모두 답한다: 재료 검색은 그 재료의 결과, 장비 찾아보기(경매장을 열 때 자동 매물 스캔)는 빈 쪽.
local function answerAll()
    for _ = 1, 200 do
        runTimers()
        local t = ns.Queue.busy
        if not t then break end
        if t.kind == "browse" or t.kind == "more" then
            AH.browse, AH.full = {}, true
            fire("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
        else
            fire("COMMODITY_SEARCH_RESULTS_UPDATED", t.itemID)
        end
    end
    runTimers()
end
fire("AUCTION_HOUSE_SHOW")
runTimers()
check("경매장 열면 자동 갱신 시작", ns.Prices.scanning and ns.Prices.auto)
answerAll()
local count, total = ns.Prices.Summary()
check("재료 23종 시세 저장", count == 23, count .. "/" .. total)
check("자동 갱신은 채팅 알림 없음", not chatHas("재료 시세 갱신"))
check("마지막 갱신 시각", ns.Prices.LastScan() == time())
check("꿈가루 가격", ns.Prices.Get(11176) == 2400)
check("진영 경매장 판정", ns.House.Kind() == "faction")
check("경매장 패널 생성", _G.DustFlipPanel ~= nil and _G.DustFlipPanel:IsShown())
-- 경매장 창 아래 [DustFlip] 탭: 패널을 끄고 켠다(경매장 자체 탭 목록에는 넣지 않는다).
local ahTab = _G.DustFlipAHTab
check("경매장 아래 [DustFlip] 탭", ahTab ~= nil and ahTab.parent == AuctionHouseFrame and ahTab.text == "DustFlip")
ahTab.scripts.OnClick(ahTab)
check("탭 클릭: 패널 끄기", not _G.DustFlipPanel:IsShown() and ns.db.panel.shown == false)
ahTab.scripts.OnClick(ahTab)
runTimers()
check("탭 클릭: 패널 다시 켜기", _G.DustFlipPanel:IsShown() and ns.db.panel.shown == true)
-- 탭 자리: 경매장 창 아래에 매달린 탭들(블리자드·Auctionator) 중 가장 오른쪽 탭 옆
do
    local function fakeTab(right, top)
        local t = newFrame("Button")
        t.GetTop = function() return top end
        t.GetRight = function() return right end
        t.GetHeight = function() return 32 end
        t.GetNumPoints = function() return 0 end
        return t
    end
    AuctionHouseFrame.bottom = 100
    AuctionHouseFrame.Tabs = { fakeTab(300, 102), fakeTab(600, 102), fakeTab(450, 102), fakeTab(900, 300) }
    ahTab.SetPoint = function(self, ...) self.lastPoint = { ... } end
    ns.Panel.PlaceTab()
    check("탭은 아래 탭 줄의 가장 오른쪽 탭 옆(창 안 버튼은 무시)", ahTab.lastPoint and ahTab.lastPoint[1] == "TOPLEFT"
        and ahTab.lastPoint[2] == AuctionHouseFrame.Tabs[2])
    AuctionHouseFrame.Tabs = { fakeTab(300, 102), fakeTab(SECRET_NUM, 102) }   -- 위치가 비밀값인 탭(다른 애드온)
    local okTab, errTab = pcall(ns.Panel.PlaceTab)
    check("위치가 비밀값인 탭은 건너뜀(셈하다 멈추지 않음)", okTab and ahTab.lastPoint[2] == AuctionHouseFrame.Tabs[1],
        errTab)
    AuctionHouseFrame.Tabs = {}
    ns.Panel.PlaceTab()
    check("탭이 없으면 창 오른쪽 아래", ahTab.lastPoint[1] == "TOPRIGHT" and ahTab.lastPoint[2] == AuctionHouseFrame)
    AuctionHouseFrame.Tabs, AuctionHouseFrame.bottom, ahTab.SetPoint = nil, nil, nil
end

------------------------------------------------------------------ 5. 자동 갱신 조건과 켜고 끄기
fire("AUCTION_HOUSE_CLOSED")
advance(60)
fire("AUCTION_HOUSE_SHOW")
runTimers()
check("10분 안에 다시 열면 건너뜀", not ns.Prices.scanning)
fire("AUCTION_HOUSE_CLOSED")
advance(700)
ns.RunCommand("auto off")
check("/df auto off", ns.db.autoScan == false)
fire("AUCTION_HOUSE_SHOW")
runTimers()
check("끄면 자동 갱신 안 함", not ns.Prices.scanning)
fire("AUCTION_HOUSE_CLOSED")
ns.RunCommand("auto on")
fire("AUCTION_HOUSE_SHOW")
runTimers()
check("켜면 다시 자동 갱신", ns.Prices.scanning)
answerAll()
ns.Prices.Scan()
answerAll()
check("직접 스캔하면 채팅 알림", chatHas("재료 시세 완료: 23/25"))

------------------------------------------------------------------ 6. 가격 기준(최저가 / 하위 10% / 하위 20%)
local P = ns.Prices
ns.db.priceMethod = "min"
check("최저가(내 매물 제외)", P.Get(10940) == 199, P.Get(10940))
-- 이상한 가루: 내 매물을 뺀 235개(199 × 5, 210 × 30, 400 × 200). 하위 10% = 싼 24개(199 × 5, 210 × 19)의 평균,
-- 하위 20% = 싼 47개(400 이 12개 섞여 가장 비싼 값이 가장 싼 값의 1.5배를 넘음 → 개수 가중 중앙값 210).
ns.db.priceMethod = "p10"
check("하위 10%: 싼 24개 평균", P.Get(10940) == 208, P.Get(10940))
ns.db.priceMethod = "p20"
check("하위 20%: 얇은 매물 → 중앙값", P.Get(10940) == 210, P.Get(10940))
check("하위 n% 개수: 올림, 적어도 1개", P.PctUnits(235, 10) == 24 and P.PctUnits(235, 20) == 47
    and P.PctUnits(2326, 10) == 233 and P.PctUnits(2000, 10) == 200 and P.PctUnits(31, 10) == 4
    and P.PctUnits(3, 10) == 1)
check("기준을 주면 그 기준의 값(분해 기록이 세 기준을 모두 적을 때)", P.Get(10940, "min") == 199
    and P.Get(10940, "p10") == 208 and P.Get(10940, "p20") == 210)
ns.db.priceMethod = "p10"
check("기준 바꾸기 순환", P.CycleMethod() == "p20" and P.CycleMethod() == "min" and P.CycleMethod() == "p10")
check("가격 기준 이름", P.MethodName() == "하위 10%" and P.MethodName("min") == "최저가"
    and P.MethodName("p20") == "하위 20%")
ns.db.priceMethod = "avg50"
check("모르는 기준(예전 값)은 하위 10%로 셈", P.Method() == "p10" and P.MethodName() == "하위 10%")
ns.db.priceMethod = "p10"
check("모르는 기준으로는 바꾸지 않음", P.SetMethod("avg100") == false and ns.db.priceMethod == "p10")
-- 경매장이 줄을 다 보내지 않았으면 전체 개수(GetCommoditySearchResultsQuantity)로 하위 n% 를 센다:
-- 1000개 - 내 매물 10개 = 990 → 하위 10% = 99개(199 × 5, 210 × 30, 400 × 64: 얇음 → 중앙값 400).
C_AuctionHouse.GetCommoditySearchResultsQuantity = function() return 1000 end
local partial = P.ReadCommodity(10940)
C_AuctionHouse.GetCommoditySearchResultsQuantity = nil
check("받은 줄이 일부면 전체 개수로 하위 n%", partial.base == 990 and partial.pct[10] == 400 and partial.units == 235
    and partial.listed == 245 and partial.thin[10] == true, partial.base)
-- 내 매물은 하위 n% 의 개수에서도 뺀다: 200개 중 내 매물 100개를 빼면 100개 → 하위 10% = 싼 10개, 20% = 싼 20개.
AH.commodity[99001] = { { unitPrice = 100, quantity = 10, numOwnerItems = 0 },
    { unitPrice = 120, quantity = 100, numOwnerItems = 100 }, { unitPrice = 140, quantity = 90, numOwnerItems = 0 } }
local ownOut = P.ReadCommodity(99001)
AH.commodity[99001] = nil
check("하위 n% 개수는 내 매물을 뺀 개수로", ownOut.base == 100 and ownOut.lo == 100 and ownOut.pct[10] == 100
    and ownOut.pct[20] == 120 and not ownOut.thin[20], ownOut.pct[20])
-- 하급/상급 정수: 한쪽 시세가 없으면 다른 쪽으로(3:1). 기준을 주면 그 기준의 값으로.
do
    local b = ns.db.prices[ns.House.Key()]
    local l0, g0 = b[10938], b[10939]
    b[10938], b[10939] = nil, { lo = 300, pct = { [10] = 330, [20] = 360 }, t = time() }
    check("정수 짝: 다른 쪽 시세로, 기준마다", P.Get(10938, "min") == 100 and P.Get(10938, "p10") == 110
        and P.Get(10938, "p20") == 120, P.Get(10938, "p20"))
    b[10938], b[10939] = l0, g0
end
check("v0.6.6 까지의 기록(개수 평균만)은 다음 갱신까지 최저가", P.PriceOfRec({ lo = 500, a = { [20] = 520 } }, "p10") == 500
    and P.PriceOfRec({ lo = 500, a = { [20] = 520 } }, "min") == 500 and P.PriceOfRec({ p = 300 }, "p20") == 300)

------------------------------------------------------------------ 6-1. 매물이 없으면 지난 시세(v0.6.7)
-- 누가 사재기해서 경매장에 매물이 하나도 없으면, 앞서 저장한 시세를 그대로 쓰고 "지난 시세"로 알린다.
do
    local key = ns.House.Key()
    local saved = AH.commodity[11176]
    local rec0 = ns.db.prices[key][11176]                                     -- 꿈가루 24s00c
    local seen0 = rec0.t
    advance(3600)
    AH.commodity[11176] = { { unitPrice = 2000, quantity = 5, numOwnerItems = 5 } }   -- 내 매물만 남음
    P.Scan()
    answerAll()
    local price, _, seen, stale = P.Get(11176)
    check("매물이 없으면 앞서 저장한 시세를 그대로 씀(지난 시세)", ns.db.prices[key][11176] == rec0 and price == 2400
        and seen == seen0 and stale == true and rec0.empty == true and rec0.stale == time())
    check("스캔을 마친 알림: 지난 시세를 쓰는 재료 수", chatHas("못 받은 1종: 지난 시세"))
    check("시세 줄: 지난 시세 n종", P.StatusText():find("지난 시세 1종", 1, true) ~= nil, P.StatusText())
    local lines = P.StaleLines()
    check("어느 재료인지(아이콘을 모르면 이름), 언제 본 시세인지", #lines == 1
        and lines[1] == "꿈가루 0g24s00c (1시간 전 · 매물 없음)", lines[1])
    check("[가격 기준] 툴팁에도(색 제목 아래)", P.MethodTip():find("지난 시세|r\n" .. lines[1], 1, true) ~= nil,
        P.MethodTip())
    local hover = ns.Panel.frame and ns.Panel.frame.pricesHover
    GameTooltip.lines, GameTooltip.text = {}, nil
    if hover then hover.scripts.OnEnter(hover) end
    check("경매장 패널 시세 줄에 마우스: 지난 시세 묶음(제목 | 설명), 그 아래 재료(값 | 까닭)", hover
        and GameTooltip.text == P.StatusText() and GameTooltip.lines[1] == "지난 시세 | 마지막 스캔에 못 받음"
        and GameTooltip.lines[2] == "꿈가루 0g24s00c | 1시간 전 · 매물 없음", GameTooltip.lines[2])
    local _, _, parts, _, _, old = ns.Valuation.ValueOf(ns.Valuation.Outcomes(2, 2, 50), true)
    local dream
    for _, part in ipairs(parts) do if part.id == 11176 then dream = part end end
    check("기대값: 지난 시세를 쓴 재료 표시", old == true and dream and dream.stale == true and dream.price == 2400)
    GameTooltip.lines = {}
    TT_CALLBACK(GameTooltip, { hyperlink = linkOf(7944) })
    check("아이템 툴팁: 지난 시세로 센 재료가 있음", table.concat(GameTooltip.lines, "\n"):find(
        "지난 시세로 센 재료 있음 (Shift: 내역)", 1, true) ~= nil)
    MOD.shift = true
    GameTooltip.lines = {}
    TT_CALLBACK(GameTooltip, { hyperlink = linkOf(7944) })
    MOD.shift = false
    check("Shift: 그 재료의 값에 언제 본 시세인지", table.concat(GameTooltip.lines, "\n"):find(
        "0g24s00c (1시간 전 시세)", 1, true) ~= nil, table.concat(GameTooltip.lines, "\n"))
    -- 답이 없던 재료도 지난 시세다(매물이 없는지는 모른다).
    AH.commodity[11176] = nil
    advance(700)
    P.Scan()
    for _ = 1, 80 do
        runTimers()
        local t = ns.Queue.busy
        if not t then break end
        if t.itemID == 11176 then
            for _ = 1, 3 do if ns.Queue.busy == t then t.timer.fn() end end
        else
            fire("COMMODITY_SEARCH_RESULTS_UPDATED", t.itemID)
        end
    end
    runTimers()
    lines = P.StaleLines()
    check("답이 없던 재료: 지난 시세(답이 없어 못 받음)", select(4, P.Get(11176)) == true and rec0.empty == nil
        and #lines == 1 and lines[1] == "꿈가루 0g24s00c (1시간 전 · 답 없음)", lines[1])
    -- 다음 스캔에서 매물이 보이면 새 시세
    AH.commodity[11176] = saved
    advance(700)
    P.Scan()
    answerAll()
    check("매물이 다시 보이면 새 시세(지난 시세 아님)", select(4, P.Get(11176)) == false
        and ns.db.prices[key][11176] ~= rec0 and P.StatusText():find("지난 시세", 1, true) == nil
        and #P.StaleLines() == 0, P.StatusText())
    GameTooltip.lines = {}
    if hover then hover.scripts.OnEnter(hover) end
    check("지난 시세가 없으면 모두 새로 받았다고(체크 아이콘)", GameTooltip.lines[1] == ns.Panel.CHECK .. "모두 마지막 스캔의 시세"
        and not table.concat(GameTooltip.lines, "\n"):find("지난 시세", 1, true), GameTooltip.lines[1])
end

------------------------------------------------------------------ 6-2. 분해 결과도 지금 가격 기준(v0.6.7)
-- 분해 기록은 그 순간의 시세를 세 기준 모두 적어 둔다. 결과 골드·기대값은 지금 기준의 값을 쓴다.
do
    local Log = ns.Log
    local rec = { t = time(), id = 7944, link = linkOf(7944) }
    P.SetMethod("min")
    Log.SetMats(rec, { [10940] = 10 })               -- 이상한 가루 10개: 최저 199, 하위 10% 208, 하위 20% 210
    check("분해 기록: 그 순간의 시세를 세 기준 모두", rec.px[10940].min == 199 and rec.px[10940].p10 == 208
        and rec.px[10940].p20 == 210)
    check("결과 골드 = 지금 기준(최저가)", Log.Value(rec) == math.floor(10 * 199 * 0.95), Log.Value(rec))
    P.SetMethod("p20")
    check("가격 기준을 바꾸면 결과 골드도 그 기준으로", Log.Value(rec) == math.floor(10 * 210 * 0.95), Log.Value(rec))
    check("결과 툴팁의 재료 값도 같은 시세", Log.MatPrice(rec, 10940) == 210)
    local key = ns.House.Key()
    local r0 = ns.db.prices[key][10940]
    ns.db.prices[key][10940] = { lo = 999, pct = { [10] = 999, [20] = 999 }, t = time() }
    check("시세가 나중에 바뀌어도 결과 골드는 그대로(분해한 순간의 시세)", Log.Value(rec) == math.floor(10 * 210 * 0.95))
    ns.db.prices[key][10940] = r0
    rec.px[10940].p20 = nil
    check("그때 시세가 없던 기준은 지금 시세로", Log.MatPrice(rec, 10940) == 210)
    rec.px[10940].p20 = 210
    ns.db.prices[key][10940] = { lo = 999, pct = { [10] = 999, [20] = 999 }, t = time() }
    GameTooltip.lines = {}
    ns.BagPanel.DoneTooltip(UIParent, rec)
    ns.db.prices[key][10940] = r0
    local doneTip = table.concat(GameTooltip.lines, "\n")
    local keep = 1 - ns.Valuation.Cut()
    check("분해 결과 툴팁: 재료 값도 분해한 순간의 시세(지금 기준)", doneTip:find(string.format("%s × 10 | %s",
        ns.ItemName(10940), ns.Money(10 * 210 * keep)), 1, true) ~= nil
        and doneTip:find(ns.Money(10 * 999 * keep), 1, true) == nil, doneTip)
    local synth = { parts = { { id = 10940, chance = 1, avg = 10 }, { id = 99002, chance = 1, avg = 3 } } }
    check("다른 기준의 기대값: 그 기준의 시세로(시세 없는 재료는 빼고)",
        ns.Valuation.ValueForMethod(synth, "min") == math.floor(10 * 199 * keep)
        and ns.Valuation.ValueForMethod(synth, "p20") == math.floor(10 * 210 * keep))
    local ex = { expected = 100, ex = { min = 1, p10 = 2, p20 = 3 } }
    check("분해할 때의 기대값도 지금 기준", Log.Expected(ex) == 3 and Log.Expected({ expected = 100 }) == 100)
    P.SetMethod("p10")
    check("기준을 바꾸면 기대값도", Log.Expected(ex) == 2)
    local sum = Log.NewSum()
    Log.AddTo(sum, { mats = { [10940] = 10 }, px = rec.px, ex = ex.ex, expected = 100, cost = 1000 })
    check("합계(세션·날짜별)도 지금 기준의 기대값·결과 골드·순이익", sum.expected == 2
        and sum.value == math.floor(10 * 208 * keep) and sum.profit == sum.value - 1000, sum.value)
    local noPrice = { mats = { [10940] = 10, [99003] = 2 }, px = { [10940] = { min = 199, p10 = 208, p20 = 210 } } }
    local pv, pmiss = Log.Value(noPrice)
    check("그때도 지금도 시세가 없는 재료는 빼고 세고 표시(*)", pv == math.floor(10 * 208 * keep) and pmiss == true, pv)
    local legacy = { mats = { [10940] = 10 }, value = 1500 }
    check("v0.6.6 까지의 기록(시세를 안 적음)은 그때 센 값 그대로", Log.Value(legacy) == 1500)
    local ev = ns.Valuation.Evaluate(7944, nil, linkOf(7944))
    check("평가 결과의 기대값을 다른 기준으로(지금 기준이면 같은 값)", ns.Valuation.ValueForMethod(ev, "p10") == ev.value)
end

------------------------------------------------------------------ 6-3. 급등 상한(v0.6.13)
-- 사재기 뒤 비싸게 다시 올린 재료는 그 값으로 세지 않는다. 평소 값 = 시세 이력 중 최근 24시간을, 시세가 머문
-- 시간(하나에 6시간까지)으로 가중한 중앙값. 상한 = 평소 값 × 1.25, 지금 매물이 얇으면(20개 미만) 평소 값 그대로.
-- 진영 시세는 하루 안에 본 중립 시세(얇지 않은 것)의 1.5배까지. 내려간 시세는 바로 쓴다.
do
    local key, nkey = ns.House.Key("faction"), ns.House.Key("neutral")
    local H, T = 3600, time()
    local b = ns.db.prices[key]
    check("앞의 스캔이 시세 이력을 남김", ns.db.priceHist[key] ~= nil and #(P.History(key, 11176) or {}) >= 1)
    if not ns.db.priceHist[key] then ns.db.priceHist[key] = {} end
    local hist = ns.db.priceHist[key]
    local IDS = { 11135, 11177, 11178 }
    local savedRec, savedHist = {}, {}
    for _, id in ipairs(IDS) do savedRec[id], savedHist[id] = b[id], hist[id] end
    local savedN, savedHouse = ns.db.prices[nkey], ns.db.priceHouse
    ns.db.prices[nkey] = {}
    P.SetMethod("min")
    local function rec(lo, units, t, p10, p20)
        return { lo = lo, pct = { [10] = p10 or lo, [20] = p20 or lo }, units = units, listed = units, base = units, t = t }
    end
    -- 이력을 새로: { { 몇 시간 전, 값, 개수 }, ... }
    local function seed(id, list)
        hist[id] = nil
        for _, s in ipairs(list) do P.AddSample(key, id, T - s[1] * H, s[2], s[2], s[2], s[3]) end
    end

    -- 이력 넣기: 20분 칸에 하나(같은 칸이면 나중 것), 시각 순서, 7일·150개까지
    local s0 = math.floor(T / P.HIST_SLOT) * P.HIST_SLOT - 10 * P.HIST_SLOT
    P.AddSample(key, 99005, s0 + 60, 100)
    P.AddSample(key, 99005, s0 + 600, 120)
    check("같은 칸에서 더 이른 시세는 넣지 않음", P.AddSample(key, 99005, s0 + 30, 90) == false)
    P.AddSample(key, 99005, s0 - 600, 80)
    local hx = P.History(key, 99005)
    check("이력: 20분 칸에 하나(나중 것), 시각 순서", #hx == 2 and hx[1][2] == 80 and hx[2][2] == 120
        and hx[2][1] == s0 + 600, #hx)
    P.AddSample(key, 99005, T - 8 * 86400, 70)
    check("7일 넘은 시세는 지움", #P.History(key, 99005) == 2)
    for i = 1, 160 do P.AddSample(key, 99005, T - i * P.HIST_SLOT, 100 + i) end
    hx = P.History(key, 99005)
    check("재료마다 150개까지(오래된 것부터 지움)", #hx == P.HIST_MAX and hx[#hx][1] == T - P.HIST_SLOT, #hx)
    check("값이 없으면 넣지 않음", P.AddSample(key, 99005, T, nil) == false and P.AddSample(key, 99005, T, 0) == false)
    hist[99005] = nil
    check("머문 시간이 없으면 평소 값 없음", P.Baseline({ { T, 100 } }, T) == nil)

    -- 찬란하게 빛나는 작은 결정(2026-12-11): 평소 0.80g 이던 것이 매물 8개, 1.45g
    seed(11177, { { 30, 8900 }, { 20, 8000 }, { 3, 8000, 500 } })
    b[11177] = rec(14500, 8, T - H, 14600, 14700)
    P.AddRec(key, 11177, b[11177])
    local h = P.History(key, 11177)
    check("스캔 기록도 이력에(개수까지)", #h == 4 and h[4][1] == T - H and h[4][2] == 14500 and h[4][3] == 14600
        and h[4][5] == 8, #h)
    -- 머문 시간: 1.45g 1시간(얇아서 뺌), 0.80g 2+6시간, 0.89g 6시간(다음 시세까지 10시간이지만 6시간만)
    local base, held = P.Baseline(h)
    check("평소 값: 머문 시간으로 가중한 중앙값, 얇을 때 본 시세는 뺌", base.min == 8000 and base.p10 == 8000
        and held == 15 * H, tostring(base.min) .. " " .. tostring(held))
    local price, _, _, _, _, raw = P.Get(11177)
    check("지금 매물이 얇으면(8개) 평소 값 그대로", price == 8000 and raw == 14500, price)
    price, _, _, _, _, raw = P.Get(11177, "p10")
    check("가격 기준마다 따로(하위 10%)", price == 8000 and raw == 14600, price)
    -- 매물 수로 사재기를 가린다(v0.6.13): 평소 개수 = 지금 기록 앞 3일 동안 개수를 아는 시세를 머문 시간으로 가중한
    -- 중앙값(지금 기록은 뺌). 3시간 전 500개가 지금 기록(1시간 전)까지 2시간 머묾 → 500. 개수를 모르는 시세는 뺀다.
    check("평소 개수: 지금 기록 앞의 이력에서, 개수를 아는 시세만", P.UsualUnits(h, T - H) == 500
        and P.UsualUnits(h, T - 2 * H - 1800) == nil, tostring(P.UsualUnits(h, T - H)))
    b[11177] = rec(14500, 181, T - H, 14600, 14700)
    price, _, _, _, _, raw = P.Get(11177)
    check("매물이 평소(500개)의 40% 밑으로 줄었으면(181개) 평소 값의 1.25배까지", price == 10000 and raw == 14500, price)
    b[11177] = rec(14500, 300, T - H, 14600, 14700)
    price, _, _, _, _, raw = P.Get(11177)
    local gd = P.Guard(key, 11177, b[11177])
    check("매물이 평소만큼(300개 ≥ 40%) 있으면 진짜로 오른 것: 평소 값의 2배까지 그대로", price == 14500 and raw == nil
        and gd.deep == true and gd.usual == 500 and gd.ratio == 2, price)
    b[11177] = rec(20000, 300, T - H, 20000, 20000)
    price, _, _, _, _, raw = P.Get(11177)
    check("매물이 평소만큼이어도 평소 값의 2배는 넘지 않음", price == 16000 and raw == 20000, price)
    P.SetSpikeRatio(2.5)
    check("설정 비율이 2보다 크면 매물이 평소만큼일 때도 그 비율", P.Get(11177) == 20000
        and select(6, P.Get(11177)) == nil)
    P.SetSpikeRatio(1.25)
    b[11177] = rec(14500, 181, T - H, 14600, 14700)
    P.SetSpikeRatio(1.5)
    check("비율 1.5: 평소 값의 1.5배까지", P.Get(11177) == 12000 and P.SpikeRatio() == 1.5)
    check("범위(1~3) 밖 비율은 받지 않음", P.SetSpikeRatio(0.9) == false and P.SetSpikeRatio(3.5) == false
        and P.SetSpikeRatio("x") == false and P.SpikeRatio() == 1.5)
    P.SetSpikeRatio(1.25)
    P.SetGuard(false)
    check("끄면 경매장 값 그대로", P.Get(11177) == 14500 and select(6, P.Get(11177)) == nil and #P.Spikes() == 0)
    P.SetGuard(true)
    b[11177] = rec(7000, 50, T, 7100, 7200)
    price, _, _, _, _, raw = P.Get(11177)
    check("내려간 시세는 바로", price == 7000 and raw == nil and P.Get(11177, "p20") == 7200)
    b[11177] = rec(14500, 8, T - H, 14600, 14700)

    -- 높은 시세가 이어지면 평소 값이 그쪽으로 옮겨 가 저절로 풀린다(12시간 넘게). 매물이 평소(800개)보다 줄어
    -- 200개로 오른 시세는 사재기일 수 있어 그동안 1.25배까지, 평소만큼(700개)이면 바로 그대로(2배까지).
    local function rise(hours, units)
        local list = {}
        for i = 0, 4 do list[#list + 1] = { hours + 30 - 6 * i, 12000, 800 } end
        for i = 1, hours / 2 do list[#list + 1] = { hours + 2 - 2 * i, 18000, units } end   -- hours 시간 전부터 1.80g
        return list
    end
    local rise10 = rise(10, 200)
    seed(11178, rise(14, 200))
    b[11178] = rec(18000, 200, T)
    P.AddRec(key, 11178, b[11178])
    price, _, _, _, _, raw = P.Get(11178)
    check("높은 시세가 12시간 넘게 이어지면 새 평소 값(낮추지 않음)", price == 18000 and raw == nil, price)
    seed(11178, rise10)
    P.AddRec(key, 11178, b[11178])
    price, _, _, _, _, raw = P.Get(11178)
    check("매물이 줄어 오른 시세는 10시간째에도 평소 값(1.20g)의 1.25배까지", price == 15000 and raw == 18000
        and P.Guard(key, 11178, b[11178]).usual == 800, price)
    seed(11178, rise(10, 700))
    b[11178] = rec(18000, 700, T)
    P.AddRec(key, 11178, b[11178])
    price, _, _, _, _, raw = P.Get(11178)
    check("매물이 평소만큼이면 오른 첫날부터 그대로(평소 값의 2배까지)", price == 18000 and raw == nil, price)
    seed(11178, rise10)
    b[11178] = rec(18000, 200, T)
    P.AddRec(key, 11178, b[11178])

    -- 매물이 얇은 채로 오른 시세는 하루가 넘어야 평소 값이 된다
    local thin14, thin26 = { { 40, 6500, 181 }, { 34, 6500, 181 }, { 28, 6500, 181 }, { 22, 6500, 181 } },
        { { 40, 6500, 181 }, { 34, 6500, 181 } }
    for i = 1, 7 do thin14[#thin14 + 1] = { 16 - 2 * i, 30100, 8 } end
    for i = 1, 13 do thin26[#thin26 + 1] = { 28 - 2 * i, 30100, 8 } end
    seed(11135, thin14)
    b[11135] = rec(30100, 8, T)
    price, _, _, _, _, raw = P.Get(11135)
    check("매물이 얇은 높은 시세는 14시간이 지나도 평소 값 그대로", price == 6500 and raw == 30100, price)
    seed(11135, thin26)
    price, _, _, _, _, raw = P.Get(11135)
    check("24시간 넘게 얇은 채로 이어지면 그 값이 평소 값", price == 30100 and raw == nil, price)

    -- 진영 시세는 하루 안에 본 중립 시세의 1.5배까지(상급 신비의 정수 2026-12-11: 진영 3.01g, 중립 0.68g)
    hist[11135] = nil
    b[11135] = rec(30100, 181, T)
    P.AddRec(key, 11135, b[11135])
    check("이력이 없고 중립 시세도 없으면 그대로", P.Get(11135) == 30100)
    ns.db.prices[nkey][11135] = rec(6800, 34, T - 2 * H)
    price, _, _, _, _, raw = P.Get(11135)
    check("진영 시세 ≤ 중립 시세 × 1.5", price == 10200 and raw == 30100, price)
    ns.db.prices[nkey][11135] = rec(6800, 5, T - 2 * H)
    check("중립 매물이 얇으면 견주지 않음", P.Get(11135) == 30100)
    ns.db.prices[nkey][11135] = rec(6800, 34, T - 25 * H)
    check("하루 넘은 중립 시세와는 견주지 않음", P.Get(11135) == 30100)
    local staleN = rec(6800, 34, T - 2 * H)
    staleN.stale = T
    ns.db.prices[nkey][11135] = staleN
    check("지난 시세인 중립 시세와는 견주지 않음", P.Get(11135) == 30100)
    ns.db.prices[nkey][11135] = rec(6800, 34, T - 2 * H)
    ns.db.priceHouse = "neutral"
    check("중립 시세로 셀 때는 진영과 견주지 않음", P.Get(11135) == 6800 and select(6, P.Get(11135)) == nil)
    ns.db.priceHouse = savedHouse

    -- 보이는 곳: 시세 줄, 재료별 줄, [가격 기준] 툴팁, 시세 줄 툴팁, 아이템 툴팁, 분해 기록
    seed(11178, rise10)
    P.AddRec(key, 11178, b[11178])
    local spikes = P.Spikes()
    check("급등 재료 목록(재료 순서)", #spikes == 3 and spikes[1].id == 11135 and spikes[1].by == "cross"
        and spikes[2].id == 11177 and spikes[2].by == "thin" and spikes[3].id == 11178 and spikes[3].by == "hist", #spikes)
    check("시세 줄: 급등 n종", P.StatusText():find("급등 3종", 1, true) ~= nil, P.StatusText())
    local lines = P.SpikeLines()
    check("급등 줄: 중립과 견줌", lines[1] == "상급 신비의 정수 3g01s00c → 1g02s00c (중립 0g68s00c의 1.5배)", lines[1])
    check("급등 줄: 매물이 얇음", lines[2] == "찬란하게 빛나는 작은 결정 1g45s00c → 0g80s00c (매물 8개뿐)", lines[2])
    check("급등 줄: 매물이 평소보다 줄었으면 그 개수(사재기 흔적)", lines[3]
        == "찬란하게 빛나는 큰 결정 1g80s00c → 1g50s00c (매물 800→200개)", lines[3])
    local spikes2 = P.Spikes()
    spikes2[3].usual, spikes2[3].deep = nil, nil
    local P0 = P.Spikes
    P.Spikes = function() return spikes2 end
    check("평소 개수를 모르면 평소 값과 비율만", P.SpikeLines()[3]
        == "찬란하게 빛나는 큰 결정 1g80s00c → 1g50s00c (평소 1g20s00c의 1.25배)", P.SpikeLines()[3])
    P.Spikes = P0
    check("[가격 기준] 툴팁에도(색 제목 아래)", P.MethodTip():find("급등 · 낮춰 셈|r\n" .. lines[1] .. "\n" .. lines[2], 1,
        true) ~= nil, P.MethodTip())
    -- 시세 줄 툴팁(v0.6.13, 2026-12-13 "설명이 글로 빼곡하다"): 표처럼, 재료는 이름 대신 아이콘, 긴 설명 문단 없음
    local itemIcon0 = ns.ItemIcon
    ns.ItemIcon = function(x)
        local id = tonumber(x)
        if id and ns.Data.MATERIAL_BY_ID[id] then return 900000 + id end
        return itemIcon0(x)
    end
    check("아이콘을 알면 이름 대신 아이콘", P.SpikeLines()[3] == "|T911178:16:16|t 1g80s00c → 1g50s00c (매물 800→200개)",
        P.SpikeLines()[3])
    local hover = ns.Panel.frame and ns.Panel.frame.pricesHover
    GameTooltip.lines, GameTooltip.text = {}, nil
    if hover then hover.scripts.OnEnter(hover) end
    ns.ItemIcon = itemIcon0
    local hoverText = table.concat(GameTooltip.lines, "\n")
    local at
    for i, line in ipairs(GameTooltip.lines) do if line == "급등 · 낮춰 셈 | 12시간~하루 이어지면 풀림" then at = i end end
    check("경매장 패널 시세 줄에 마우스: 급등 묶음 제목(오른쪽에 풀리는 때), 그 아래 재료 한 줄씩(값 | 까닭)", hover and at
        and GameTooltip.lines[at + 1] == "|T911135:16:16|t 3g01s00c → 1g02s00c | 중립 0g68s00c의 1.5배"
        and GameTooltip.lines[at + 2] == "|T911177:16:16|t 1g45s00c → 0g80s00c | 매물 8개뿐"
        and GameTooltip.lines[at + 3] == "|T911178:16:16|t 1g80s00c → 1g50s00c | 매물 800→200개", hoverText)
    local function shown(line)                      -- 화면에 보이는 글자 수(아이콘은 한 칸, 색 코드는 뺌)
        line = line:gsub("|T.-|t", "@"):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
        local n = 0
        for _ in line:gmatch("[^\128-\191]") do n = n + 1 end
        return n
    end
    local longest = 0
    for _, line in ipairs(GameTooltip.lines) do longest = math.max(longest, shown(line)) end
    check("재료 이름도, 긴 설명 문단도 없음(줄마다 45자 이하, 전에는 150자 넘는 문단)", hover and longest <= 45
        and not hoverText:find("찬란하게", 1, true) and not hoverText:find("상급 신비", 1, true)
        and not hoverText:find("중앙값", 1, true), longest .. "\n" .. hoverText)
    ns.Valuation.Forget()
    local ev = ns.Valuation.Evaluate(7944, nil, linkOf(7944))
    local lrad
    for _, part in ipairs(ev.parts) do if part.id == 11178 then lrad = part end end
    check("기대값: 낮춰 센 재료 표시", ev.capped == true and lrad and lrad.price == 15000 and lrad.raw == 18000)
    GameTooltip.lines = {}
    TT_CALLBACK(GameTooltip, { hyperlink = linkOf(7944) })
    check("아이템 툴팁: 낮춰 센 재료가 있음", table.concat(GameTooltip.lines, "\n"):find(
        "급등 재료는 낮춰 셈 (Shift: 내역)", 1, true) ~= nil)
    MOD.shift = true
    GameTooltip.lines = {}
    TT_CALLBACK(GameTooltip, { hyperlink = linkOf(7944) })
    MOD.shift = false
    check("Shift: 그 재료의 값 옆에 경매장 값", table.concat(GameTooltip.lines, "\n"):find(
        "1g50s00c (경매장 1g80s00c)", 1, true) ~= nil, table.concat(GameTooltip.lines, "\n"))
    local px = ns.Log.Snap({ [11178] = 1 })
    check("분해 기록은 그 순간 센 값(낮춘 값)을 적음", px[11178].min == 15000 and px[11178].p10 == 15000)

    -- /df spike (/df 급등)
    ns.RunCommand("spike off")
    check("/df spike off", P.GuardOn() == false and #P.Spikes() == 0)
    ns.RunCommand("급등 1.3")
    check("/df 급등 1.3: 켜고 비율 1.3", P.GuardOn() and P.SpikeRatio() == 1.3 and chatHas("평소의 1.3배까지"))
    ns.RunCommand("spike 5")
    check("/df spike 5: 범위 밖", P.SpikeRatio() == 1.3 and chatHas("비율은 1~3 사이 숫자("))
    ns.RunCommand("spike 1.25")

    -- 스캔: 재료마다 이력에 남고, 낮춰 센 재료 수를 알린다
    for _, id in ipairs({ 11135, 11178 }) do b[id], hist[id] = savedRec[id], savedHist[id] end
    ns.db.prices[nkey] = savedN
    local savedAH = AH.commodity[11177]
    AH.commodity[11177] = { { unitPrice = 14500, quantity = 8, numOwnerItems = 0 } }
    local n11176 = #(P.History(key, 11176) or {})
    advance(P.HIST_SLOT)
    P.Scan()
    answerAll()
    h = P.History(key, 11177)
    check("스캔한 재료는 이력에(개수까지)", h[#h][1] == time() and h[#h][2] == 14500 and h[#h][5] == 8
        and #P.History(key, 11176) == n11176 + 1, #P.History(key, 11176))
    check("스캔을 마친 알림: 낮춰 센 재료 수", chatHas("급등 1종: 낮춰 셈"))
    AH.commodity[11177] = savedAH
    b[11177], hist[11177] = savedRec[11177], savedHist[11177]

    -- 처음 채우기: 저장된 시세(경매장마다)와 이 캐릭터의 분해 기록에 적힌 시세(캐릭터마다 한 번)
    local allHist, savedLog, seeded = ns.db.priceHist, rawget(ns.char, "log"), rawget(ns.char, "histSeeded")
    ns.db.priceHist, ns.char.histSeeded = {}, nil
    local t0 = math.floor((time() - 5 * H) / P.HIST_SLOT) * P.HIST_SLOT
    local recT = b[11177].t
    ns.char.log = {
        { t = t0, px = { [11177] = { min = 8900, p10 = 8900, p20 = 8900 } } },
        { t = t0 + H, px = { [11177] = { min = 8000, p10 = 8100, p20 = 8200 } } },
        { t = t0 + H + 60, px = { [11177] = { min = 7900, p10 = 7900, p20 = 7900 } } },
        { t = t0 + 2 * H },
        { t = recT, px = { [11177] = { min = 1, p10 = 1, p20 = 1 } } },    -- 스캔 기록과 같은 칸
    }
    P.SeedHistory()
    h = P.History(key, 11177)
    check("처음 채우기: 분해 기록의 시세(칸이 비어 있을 때만)와 저장된 시세", h and #h == 3 and h[1][2] == 8900
        and h[2][2] == 8000 and h[2][1] == t0 + H and h[3][1] == recT and h[3][2] == b[11177].lo
        and h[3][5] == b[11177].units, h and #h)
    check("다른 재료도 저장된 시세로", P.History(key, 11176) and #P.History(key, 11176) == 1
        and ns.char.histSeeded == true)
    ns.char.log[#ns.char.log + 1] = { t = t0 + 3 * H, px = { [11177] = { min = 1, p10 = 1, p20 = 1 } } }
    P.SeedHistory()
    check("다음 접속에서는 분해 기록을 다시 읽지 않음", #P.History(key, 11177) == 3)
    ns.db.priceHist, ns.char.log, ns.char.histSeeded = allHist, savedLog, seeded
    P.SetMethod("p10")
    ns.Valuation.Forget()
end

------------------------------------------------------------------ 7. 기대값(수거기: 가루·정수 최대 +1개 = 평균 +0.5개, 수수료 5%)
local V = ns.Valuation
local function ev(quality, classID, up)
    local out = V.Outcomes(quality, classID, up)
    return (V.ValueOf(out, quality == 2 and ns.db.salvager))
end
check("수거기 보너스: 가루·정수 최대 +1개, 평균 +0.5개(분해 1,772회 기록, v0.6.13. 전에는 정수 +0.33)",
    ns.Data.SALVAGER_PLUS.dust == 1 and ns.Data.SALVAGER_PLUS.essence == 1
    and ns.Data.SALVAGER_BONUS.dust == 0.5 and ns.Data.SALVAGER_BONUS.essence == 0.5
    and ns.Data.SALVAGER_PLUS.shard == nil and ns.Data.SALVAGER_BONUS.shard == nil)
-- 템렙 46-50(요구 ≈41-45) 무기 = 0.95 × (0.2 × 2.0 × 꿈가루 + 0.75 × 2.0 × 상급 황천 + 0.05 × 큰 찬란)
local w50 = math.floor((0.2 * 2 * 2400 + 0.75 * 2 * 32490 + 0.05 * 11986) * 0.95)
check("무기 템렙 46-50", near(ev(2, 2, 50), w50, 1), ev(2, 2, 50) .. " vs " .. w50)
check("무기 템렙 46-50 ≈ 4.78g", near(ev(2, 2, 50), 47779, 5), ev(2, 2, 50))
check("방어구 템렙 41-45 ≈ 0.78g", near(ev(2, 4, 45), 7783, 5), ev(2, 4, 45))
check("방어구 템렙 51-55 ≈ 1.47g", near(ev(2, 4, 55), 14705, 5), ev(2, 4, 55))
-- 템렙 56 이상은 결정 2.5%, 빈 몫은 가루로(v0.6.15, 분해 1,707회 기록). 무기 = 0.95 × (0.225 × 2.0 × 환영 가루
-- + 0.75 × 2.0 × 상급 영원 + 0.025 × 큰 눈부신), 방어구 = 0.95 × (0.775 × 2.0 × 환영 가루 + 0.2 × 2.0 × 상급 영원 + 0.025 × 큰 눈부신)
do
    local w60 = math.floor((0.225 * 2 * 2340 + 0.75 * 2 * 50984 + 0.025 * 23244) * 0.95)
    local a60 = math.floor((0.775 * 2 * 2340 + 0.2 * 2 * 50984 + 0.025 * 23244) * 0.95)
    check("무기 템렙 56-60(결정 2.5%·가루 22.5%)", near(ev(2, 2, 60), w60, 1), ev(2, 2, 60) .. " vs " .. w60)
    check("방어구 템렙 56-60(결정 2.5%·가루 77.5%)", near(ev(2, 4, 60), a60, 1), ev(2, 4, 60) .. " vs " .. a60)
end
check("무기 템렙 56-60 ≈ 7.42g(0.6.14까지 결정 5%로 7.46g)", near(ev(2, 2, 60), 74204, 5), ev(2, 2, 60))
check("무기 템렙 61+ ≈ 11.15g (상급 영원의 정수 2~3개)", near(ev(2, 2, 999), 111531, 5), ev(2, 2, 999))
check("파란템은 결정 1개(보너스 없음)", ev(3, 4, 58) == math.floor(23244 * 0.95))
-- 결과 확률(v0.6.15): 템렙 56 이상은 무기·방어구 모두 결정의 빈 몫이 가루로 간다. 분해표는 무기·방어구의 확률을
-- 따로 적는다(Data.GREEN 의 armor·weapon). 55 이하는 클래식 자료 그대로(51~55 무기는 가루 22%·결정 3%, v0.6.19).
do
    local function odds(classID, ilvl)
        local c = {}
        for _, r in ipairs(V.Outcomes(2, classID, ilvl).results) do c[r.kind] = r.chance end
        return c
    end
    local function oddsAre(c, dust, essence, shard)
        return near(c.dust, dust, 1e-9) and near(c.essence, essence, 1e-9) and near(c.shard, shard, 1e-9)
    end
    check("템렙 56 이상 방어구: 가루 77.5% · 정수 20% · 결정 2.5%", oddsAre(odds(4, 56), 0.775, 0.2, 0.025)
        and oddsAre(odds(4, 62), 0.775, 0.2, 0.025))
    check("템렙 56 이상 무기: 가루 22.5% · 정수 75% · 결정 2.5%(빈 몫은 정수가 아니라 가루로)",
        oddsAre(odds(2, 56), 0.225, 0.75, 0.025) and oddsAre(odds(2, 65), 0.225, 0.75, 0.025))
    check("템렙 50 이하: 무기 가루 20% · 정수 75% · 결정 5%, 방어구는 가루·정수가 뒤바뀜(21~25는 15·75·10%)",
        oddsAre(odds(2, 50), 0.2, 0.75, 0.05) and oddsAre(odds(4, 50), 0.75, 0.2, 0.05)
        and oddsAre(odds(2, 25), 0.15, 0.75, 0.1) and oddsAre(odds(4, 25), 0.75, 0.15, 0.1))
    check("템렙 51~55 무기: 클래식 자료대로 가루 22% · 정수 75% · 결정 3%(v0.6.19), 방어구는 75·20·5%",
        oddsAre(odds(2, 51), 0.22, 0.75, 0.03) and oddsAre(odds(2, 55), 0.22, 0.75, 0.03)
        and oddsAre(odds(4, 55), 0.75, 0.2, 0.05))
    local sumsOK = true
    for _, row in ipairs(ns.Data.GREEN) do
        for _, classID in ipairs({ 2, 4 }) do
            local sum = 0
            for _, r in ipairs(V.Outcomes(2, classID, row.hi).results) do sum = sum + r.chance end
            if not near(sum, 1, 1e-9) then sumsOK = false end
        end
    end
    check("녹템 결과 확률 합 = 1(모든 구간, 무기·방어구)", sumsOK)
    -- 분해표(v0.6.19): 구간 경계는 게임 데이터(ItemDisenchantLoot), 재료는 클래식 자료(템렙 21~30 무기 정수만 분해 기록, v0.6.20).
    local D = ns.Data
    local function essenceOf(classID, ilvl)
        for _, r in ipairs(V.Outcomes(2, classID, ilvl).results) do
            if r.kind == "essence" then return r.id end
        end
    end
    check("템렙 21~30 녹색 무기는 상급 마법의 정수, 방어구는 별의 정수(v0.6.20, 분해 기록)",
        essenceOf(2, 21) == D.ESS.gmagic and essenceOf(2, 25) == D.ESS.gmagic and essenceOf(2, 26) == D.ESS.gmagic
        and essenceOf(2, 30) == D.ESS.gmagic and essenceOf(4, 22) == D.ESS.lastral and essenceOf(4, 26) == D.ESS.gastral
        and essenceOf(4, 30) == D.ESS.gastral and essenceOf(2, 20) == D.ESS.gmagic and essenceOf(2, 31) == D.ESS.lmystic)
    local function essenceRow(classID, ilvl)
        for _, r in ipairs(V.Outcomes(2, classID, ilvl).results) do
            if r.kind == "essence" then return r end
        end
    end
    local we = essenceRow(2, 28)
    check("템렙 26~30 무기의 정수: 상급 마법의 정수 1~2개 75%(확률은 무기 열 그대로)",
        we.id == D.ESS.gmagic and we.min == 1 and we.max == 2 and near(we.chance, 0.75, 1e-9)
        and near(essenceRow(4, 28).chance, 0.2, 1e-9))
    local joined = true
    for _, rows in ipairs({ D.GREEN, D.BLUE, D.PURPLE }) do
        for i = 2, #rows do if rows[i].lo ~= rows[i - 1].hi + 1 then joined = false end end
        if rows[#rows].hi ~= 999 then joined = false end
    end
    check("구간이 빈틈없이 이어지고 맨 위는 열림: 녹색·파랑 5부터, 영웅 40부터",
        joined and D.GREEN[1].lo == 5 and D.BLUE[1].lo == 5 and D.PURPLE[1].lo == 40 and #D.GREEN == 11)
    check("게임 구간표에 없는 템렙은 결과 없음(고급·희귀 4, 영웅 39)", V.Outcomes(2, 4, 4) == nil
        and V.Outcomes(3, 2, 4) == nil and V.Outcomes(4, 4, 39) == nil and V.Outcomes(2, 4, 5) ~= nil
        and V.Outcomes(3, 4, 5).results[1].id == D.DUST.strange and V.Outcomes(4, 2, 40).results[1].id == D.SHARD.srad)
    -- 템렙 5~20 파란템은 녹템과 같은 결과(v0.6.21, 와우헤드 포에버 자료), 21 이상은 결정 1개
    local function same(a, b)
        if #a.results ~= #b.results then return false end
        for i, r in ipairs(a.results) do
            local s = b.results[i]
            if r.id ~= s.id or r.kind ~= s.kind or r.min ~= s.min or r.max ~= s.max or not near(r.chance, s.chance, 1e-9) then
                return false
            end
        end
        return true
    end
    local blueSame = true
    for _, il in ipairs({ 5, 10, 15, 16, 18, 20 }) do
        for _, classID in ipairs({ 2, 4 }) do
            local b = V.Outcomes(3, classID, il)
            if not (b and b.green and same(b, V.Outcomes(2, classID, il))) then blueSame = false end
        end
    end
    local b21 = V.Outcomes(3, 2, 21).results
    check("템렙 5~20 파란템은 녹템과 같은 결과(가루·정수), 21 이상은 작은 희미 결정 1개(v0.6.21)", blueSame
        and V.Outcomes(3, 2, 18).results[2].id == D.ESS.gmagic and #b21 == 1 and b21[1].id == D.SHARD.sglim
        and b21[1].chance == 1 and not V.Outcomes(3, 2, 21).green and V.Outcomes(3, 4, 15).results[2].id == D.ESS.lmagic)
    -- 템렙 56 이상 보라템은 마력의 결정체가 늘 나오지 않고 나머지는 눈부신 큰 결정 2~4개(v0.6.22, 와우헤드 포에버 자료)
    local p58, p70 = V.Outcomes(4, 4, 58).results, V.Outcomes(4, 2, 70).results
    check("영웅 56~60: 결정체 1개 80% · 큰 눈부신 결정 2~4개 20%", #p58 == 2 and p58[1].id == D.SHARD.nexus
        and near(p58[1].chance, 0.8, 1e-9) and p58[1].min == 1 and p58[1].max == 1 and p58[2].id == D.SHARD.lbril
        and near(p58[2].chance, 0.2, 1e-9) and p58[2].min == 2 and p58[2].max == 4 and V.Outcomes(4, 4, 58).inferred)
    check("영웅 61+: 결정체 1~2개 75% · 큰 눈부신 결정 2~4개 25%, 55 이하는 결정 하나뿐", #p70 == 2
        and near(p70[1].chance, 0.75, 1e-9) and p70[1].max == 2 and near(p70[2].chance, 0.25, 1e-9)
        and #V.Outcomes(4, 4, 55).results == 1 and V.Outcomes(4, 4, 55).results[1].chance == 1)
    local fakePx = { [D.SHARD.nexus] = 500000, [D.SHARD.lbril] = 20000, [D.EXTRA.nature] = 300000 }
    local function fakePrice(id) return fakePx[id], "own", 1 end
    check("영웅 61+ 기대값 = (0.75 × 1.5 × 결정체 + 0.25 × 3 × 큰 결정) × 0.95",
        V.ValueOf(V.Outcomes(4, 4, 65), false, fakePrice) == math.floor((0.75 * 1.5 * 500000 + 0.25 * 3 * 20000) * 0.95))
    -- 유연한 자연의 정수(v0.6.22): 하이잘 정상·지하굴의 영웅템은 원래 결과에 더해 1개(95%)
    local n65 = V.Outcomes(4, 4, 65, 278656)
    local last = n65 and n65.results[#n65.results]
    check("하이잘 정상·지하굴 영웅템: 결정체·큰 결정에 더해 유연한 자연의 정수 1개 95%(맨 끝)",
        V.NatureSource(278656) and V.NatureSource(279511) and not V.NatureSource(17074) and not V.NatureSource(nil)
        and n65.nature and #n65.results == 3 and last.id == D.EXTRA.nature and last.kind == "nature"
        and near(last.chance, 0.95, 1e-9) and last.min == 1 and last.max == 1
        and #V.Outcomes(4, 4, 65, 17074).results == 2 and not V.Outcomes(4, 4, 65, 17074).nature
        and #V.Outcomes(4, 4, 65).results == 2)
    check("그 기대값 = 영웅 61+ 값 + 0.95 × 자연의 정수 × 0.95(수거기 보너스 없음)",
        V.ValueOf(n65, true, fakePrice) == math.floor((0.75 * 1.5 * 500000 + 0.25 * 3 * 20000 + 0.95 * 300000) * 0.95))
    local nLine = ns.Stats.OddsText({ parts = select(3, V.ValueOf(n65, false, fakePrice)) })
    check("결과 확률 줄: 결정 75% (1~2) · 결정 25% (2~4) · 정수 95% (1)", nLine:find("결정 75% (1~2)", 1, true)
        and nLine:find("결정 25% (2~4)", 1, true) and nLine:find("정수 95% (1)", 1, true), nLine)
    check("목록: 212종, 템렙 62 이상, 재료 표에 있음(로그·시세)", (function()
        local n = 0
        for _ in pairs(D.NATURE_ITEMS) do n = n + 1 end
        return n == 212
    end)() and D.NATURE_LEVEL == 62 and D.MATERIAL_BY_ID[D.EXTRA.nature] ~= nil
        and D.MATERIAL_BY_ID[D.EXTRA.nature].ko == "유연한 자연의 정수")
    -- 같은 등급·분류·템렙이어도 자연의 정수가 나오는 아이템은 따로 평가하고 기억한다
    local plainEv, natureEv = V.EvaluateKnown(990001, 4, 4, 65), V.EvaluateKnown(278656, 4, 4, 65)
    check("평가: 자연의 정수 아이템은 따로(결과 3개), 다른 아이템은 2개 그대로", plainEv and natureEv
        and #plainEv.parts == 2 and #natureEv.parts == 3 and natureEv.nature and not plainEv.nature
        and V.EvaluateKnown(990002, 4, 4, 65) == plainEv and V.EvaluateKnown(278657, 4, 4, 65) == natureEv)
    -- 목록에 없는 아이템도 분해해서 그 정수가 나오면 기억한다(계정 공통 ns.db.natureItems)
    local learned0 = ns.db.natureItems
    ns.db.natureItems = {}
    local beforeEv = V.EvaluateKnown(990003, 4, 4, 65)
    ns.Log.SetMats({ id = 990003 }, { [D.SHARD.nexus] = 1, [D.EXTRA.nature] = 1 })
    local afterEv = V.EvaluateKnown(990003, 4, 4, 65)
    ns.Log.SetMats({ id = 990004 }, { [D.SHARD.nexus] = 1 })
    ns.Log.SetMats({ id = 278656 }, { [D.EXTRA.nature] = 1 })
    check("분해 기록에서 배움: 그 정수가 나온 아이템만 기억하고 바로 다시 평가(목록에 있던 것은 적지 않음)",
        #beforeEv.parts == 2 and V.NatureSource(990003) and ns.db.natureItems[990003] == true and #afterEv.parts == 3
        and not V.NatureSource(990004) and ns.db.natureItems[278656] == nil)
    ns.db.natureItems = learned0
    ns.Fire("DF_PRICES")
    check("구간 이름: 첫 구간 5-15, 맨 위 61+", V.BandLabel(15) == "5-15" and select(2, V.BandLabel(15)) == "1-10"
        and V.BandLabel(999) == "61+" and select(2, V.BandLabel(999)) == "56+" and V.BandLabel(50) == "46-50")
    check("분해 불가 목록: 게임 데이터에서 만든 것(포에버 표 + 클래식 표에만 있는 것)", ns.NoDisenchant(4614)
        and ns.NoDisenchant(266151) and ns.NoDisenchant(16404) and not ns.NoDisenchant(15224)
        and not ns.NoDisenchant(10940))
    check("확률 글자는 소수 한 자리까지(2.5%가 3%로 보이지 않게)", ns.Stats.PctText(0.025) == "2.5"
        and ns.Stats.PctText(0.775) == "77.5" and ns.Stats.PctText(0.05) == "5" and ns.Stats.PctText(0.75) == "75"
        and ns.Stats.PctText(1) == "100" and ns.Stats.PctText(0) == "0" and ns.Stats.PctText(0.4749) == "47.5")
    local _, _, parts = V.ValueOf(V.Outcomes(2, 2, 60), true)
    local line = ns.Stats.OddsText({ parts = parts })
    check("결과 확률 줄: 템렙 56 이상 무기는 가루 22.5% · 정수 75% · 결정 2.5%", line:find("가루 22.5% (1~", 1, true)
        and line:find("정수 75% (1~", 1, true) and line:find("결정 2.5% (1)", 1, true), line)
end
ns.db.salvager = false
check("수거기 없음: 무기 46-50", near(ev(2, 2, 50), math.floor((0.2 * 1.5 * 2400 + 0.75 * 1.5 * 32490 + 0.05 * 11986) * 0.95), 1))
ns.db.salvager = true
check("상한 85%", V.Cap(10000) == 8500)
ns.db.sellHouse = "neutral"
check("중립 수수료 15%", near(ev(2, 2, 50), math.floor(w50 / 0.95 * 0.85), 2))
ns.db.sellHouse = "faction"
local e = V.Evaluate(13856, nil, linkOf(13856))
check("룬매듭 허리띠 평가", e and near(e.value, 14705, 5) and e.cap == math.floor(e.value * 0.85))
check("시세 출처와 시각", e and e.sources.own and e.oldest ~= nil)
check("분해 불가 목록", V.Evaluate(4614).noDE == true)
check("속옷은 분해 불가", V.Evaluate(6125).noDE == true)
-- 결과 개수: 수거기 보너스가 붙는 결과(녹템의 가루·정수)는 최대 개수가 1 늘어 초록으로(v0.6.13).
do
    local parts = select(3, V.ValueOf(V.Outcomes(2, 2, 50), true))
    local G = ns.Stats.PLUS_COLOR
    check("수거기: 가루·정수는 최대 개수 +1(초록), 결정은 그대로", parts[1].plus == 1 and parts[2].plus == 1
        and parts[3].plus == nil and ns.Stats.QtyText(parts[1]) == "1~" .. G .. "3|r"
        and ns.Stats.QtyText(parts[2]) == "1~" .. G .. "3|r" and ns.Stats.QtyText(parts[3]) == "1"
        and parts[2].avg == 2, ns.Stats.QtyText(parts[1]))
    local big = select(3, V.ValueOf(V.Outcomes(2, 2, 999), true))
    check("수거기: 2~5개는 2~6개, 2~3개는 2~4개", ns.Stats.QtyText(big[1]) == "2~" .. G .. "6|r"
        and ns.Stats.QtyText(big[2]) == "2~" .. G .. "4|r", ns.Stats.QtyText(big[1]) .. " " .. ns.Stats.QtyText(big[2]))
    local plain = select(3, V.ValueOf(V.Outcomes(2, 2, 50), false))
    check("수거기 보너스를 안 넣으면 원래 개수(색 없음)", plain[1].plus == nil and ns.Stats.QtyText(plain[1]) == "1~2"
        and ns.Stats.QtyText(plain[2]) == "1~2" and plain[2].avg == 1.5)
    local epic = select(3, V.ValueOf(V.Outcomes(4, 4, 45), true))
    check("영웅: 결정 2~4개(수거기 보너스 없음)", epic[1].plus == nil and ns.Stats.QtyText(epic[1]) == "2~4")
end

-- 이 뒤의 흐름 검사(매물·구매·가방 패널·분해 기록)는 가짜 매물 값을 v0.6.12까지의 수거기 정수 보너스(평균 +0.33개)로
-- 센 기대값에 맞춰 짰다(어느 매물이 상한을 넘는가 등). 흐름은 보너스 값과 상관이 없으므로 그 값으로 고정해 둔다.
-- 실제 값(+0.5개)은 위에서 확인했다.
ns.Data.SALVAGER_BONUS.essence = 0.33
ns.Fire("DF_PRICES")

------------------------------------------------------------------ 8. 비전 수거기가 있을 때의 기대값
-- value = 설정(비전 수거기 보너스 포함)을 따른 값, plain = 수거기 없이, salv = 수거기 버프가 있을 때.
-- 평가 결과는 시세·설정이 바뀔 때(DF_PRICES)까지 기억한다. 설정을 바꾸는 곳은 모두 DF_PRICES 를 알린다.
local salvWas = ns.db.salvager
local function setSalv(v) ns.db.salvager = v ns.Fire("DF_PRICES") end
setSalv(true)
local greenEv = V.Evaluate(7944, nil, linkOf(7944))
check("고급: 수거기 있을 때 > 없을 때, 보너스 포함이면 기대값 = 수거기 값", greenEv.salv > greenEv.plain
    and greenEv.value == greenEv.salv, greenEv.salv .. " " .. greenEv.plain)
setSalv(false)
local greenOff = V.Evaluate(7944, nil, linkOf(7944))
check("보너스 끔: 기대값 = 없을 때, 수거기 값은 그대로", greenOff.value == greenOff.plain
    and greenOff.salv == greenEv.salv and greenOff.plain == greenEv.plain)
check("설정을 바꾸기 전까지는 같은 평가를 다시 계산하지 않음", V.Evaluate(7944, nil, linkOf(7944)) == greenOff)
setSalv(true)
local blueEv = V.Evaluate(16685, nil, linkOf(16685))
check("희귀: 수거기 보너스 없음(세 값이 같음)", blueEv.salv == blueEv.plain and blueEv.value == blueEv.plain)
check("이익 확률 계산은 없앰", V.ProfitChance == nil)
-- 구매 기준(상한 비율·최소 이익)도 기준 열의 기대값으로 센다: 보너스 포함이면 수거기 기대값에서 최소 이익을 뺀다.
-- (v0.6.10: 게임에서 "최소 이익을 수거기 없는 이익으로 세는 것 아니냐"는 물음이 있어 못 박아 둔다.)
do
    local mpWas, crWas = ns.db.minProfit, ns.db.capRatio
    ns.db.minProfit, ns.db.capRatio = 3000, 1
    setSalv(true)
    local on = V.Evaluate(7944, nil, linkOf(7944))
    setSalv(false)
    local off = V.Evaluate(7944, nil, linkOf(7944))
    check("최소 이익은 기준 열로 셈: 보너스 포함이면 수거기 기대값 - 최소 이익, 끄면 이익 열 기대값 - 최소 이익",
        on.capBy == "profit" and on.cap == on.salv - 3000 and off.capBy == "profit" and off.cap == off.plain - 3000
        and on.cap > off.cap, on.cap .. " " .. off.cap)
    ns.db.capRatio = 0.9
    setSalv(true)
    on = V.Evaluate(7944, nil, linkOf(7944))
    check("상한 비율도 기준 열로 셈(보너스 포함이면 수거기 기대값의 n%)", on.capBy == "ratio"
        and on.cap == math.floor(on.salv * 0.9))
    -- 어느 조건에 걸리는가(구매 기준 창의 "기준 밖 매물이 걸린 조건"): 상한과 같은 셈
    local r1, p1, m1 = V.Fails(on.salv, on.cap)
    local r2, p2 = V.Fails(on.salv, on.cap + 1)
    ns.db.maxPrice = on.cap - 1
    local _, _, m3 = V.Fails(on.salv, on.cap)
    check("V.Fails: 상한 이하면 어느 조건에도 안 걸림, 1동 넘으면 상한 비율, 한 개 최대를 넘으면 그것도",
        not r1 and not p1 and not m1 and r2 and not p2 and m3)
    ns.db.minProfit, ns.db.capRatio, ns.db.maxPrice = mpWas, crWas, 100000
end
setSalv(salvWas)

------------------------------------------------------------------ 9. 사이드 패널 매물(이익, 수거기가 있을 때의 이익)
-- 경매장을 열 때 자동 매물 스캔(위 4)이 보낸 찾아보기 다음에, 플레이어가 기본 창에서 직접 검색했다.
C_AuctionHouse.SendBrowseQuery({ searchString = "", sorts = {}, filters = {} })
runTimers()
local buyBefore = _G.DustFlipPanel.buy.text
AH.browse = {
    { itemKey = { itemID = 7944, itemLevel = 48 }, minPrice = 38500, totalQuantity = 11 },   -- 이익 5344
    { itemKey = { itemID = 15325, itemLevel = 60 }, minPrice = 64000, totalQuantity = 21 },  -- 이익 4029
    { itemKey = { itemID = 13856, itemLevel = 51 }, minPrice = 20000, totalQuantity = 5 },   -- 손해
    { itemKey = { itemID = 16685, itemLevel = 58 }, minPrice = 21790, totalQuantity = 28 },  -- 파란템: 이익 291
}
fire("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
local deals = ns.Panel.Deals()
check("매물 3개(파란템 포함이 기본)", #deals == 3 and deals[3] and deals[3].key.itemID == 16685, #deals)
runTimers()
-- v0.6.7: 기본 창의 찾아보기 결과로 매물이 생겨도 목록만 다시 그려서, 구매 버튼은 "살 매물 없음"·"이득 매물이
-- 없습니다"에 머물렀다(목록에는 수거기 이익이 뜨는데 버튼은 살 것이 없다고 함).
check("기본 창 검색으로 매물이 생기면 구매 버튼도 다시 그림", buyBefore == "살 매물 없음"
    and _G.DustFlipPanel.buy.text ~= "살 매물 없음"
    and _G.DustFlipPanel.target.text:find("이득 매물이 없습니다", 1, true) == nil,
    buyBefore .. " → " .. _G.DustFlipPanel.buy.text)
check("이익 큰 순", deals[1] and deals[1].key.itemID == 7944)
check("매물: 이익(수거기 없이)·수거기 있을 때 이익, 기준 이익 = 보너스 포함 설정", deals[1].salvProfit > deals[1].plainProfit
    and deals[1].profit == deals[1].salvProfit and deals[1].chance == nil)
check("파란템 매물: 두 이익이 같음", deals[3].plainProfit == deals[3].salvProfit and deals[3].profit == deals[3].plainProfit)
check("매물 목록은 바뀔 때까지 다시 만들지 않음", ns.Panel.Deals() == deals)
setSalv(false)
check("보너스를 끄면 기준 이익 = 수거기 없는 이익(0 이하는 빠짐)", (function()
    local list = ns.Panel.Deals()
    for _, d in ipairs(list) do
        if d.profit ~= d.plainProfit or d.plainProfit <= 0 then return false end
    end
    return #list >= 1
end)())
setSalv(true)
ns.RunCommand("blue off")
check("/df blue off → 파란템 빼기", #ns.Panel.Deals() == 2)
ns.RunCommand("blue on")

------------------------------------------------------------------ 9-2. 매물을 누르면 경매 목록을 요청 줄로 받음(기본 창은 그대로)
-- v0.6.10: 블리자드 경매장 창의 함수(SetDisplayMode · SelectBrowseResult · RefreshSearchResults)를 부르지 않는다.
-- 애드온이 부르면 그 창의 값이 오염되어, 경매장이 가방을 열 때와 가방 아이템 오른쪽 클릭이 오염되고 귀환석·야영지 같은
-- 가방 아이템 사용이 "DustFlip이 지원하는 기능이 차단되었습니다"로 막혔다. 흉내 낸 함수가 불리면 실패한다.
do
    local ahf = AuctionHouseFrame
    local ibf = newFrame("Frame")
    ibf.shown = false
    function ibf:SetItemKey(k) self.itemKey = k end              -- 플레이어가 기본 창에서 아이템을 열 때 블리자드가 부름
    ahf.ItemBuyFrame = ibf
    local touched = {}
    for _, name in ipairs({ "SetDisplayMode", "SelectBrowseResult", "RefreshSearchResults", "QueryItem" }) do
        ahf[name] = function() touched[#touched + 1] = name end
    end
    local B = ns.Buy
    check("기본 창의 구매 화면을 지켜봄(hooksecurefunc)", B.HookFrame() == true and B.hookedFrame == ibf)
    local function deal(id)
        for _, d in ipairs(ns.Panel.Deals()) do if d.key.itemID == id then return d end end
    end
    -- 연 매물의 경매 목록(답): 목록에 보인 값의 경매 하나씩. 답이 왔는데 경매가 없으면 다 팔린 것으로 보고
    -- 목록에서 빼므로(v0.6.9: 다른 창의 찾아보기 줄도 확인한다) 경매를 둔다.
    AH.items[7944] = { { auctionID = 9001, buyoutAmount = 38500, quantity = 1, itemLink = linkOf(7944) } }
    AH.items[15325] = { { auctionID = 9002, buyoutAmount = 64000, quantity = 1, itemLink = linkOf(15325) } }
    AH.items[16685] = { { auctionID = 9003, buyoutAmount = 21790, quantity = 1, itemLink = linkOf(16685) } }

    -- 매물을 누르면 그 아이템의 경매 검색을 요청 줄로 보낸다. 아이템 정보가 아직 없어도 기다리지 않는다.
    AH.lastSearch = nil
    ns.Panel.Select(deal(7944))
    local key, fromFrame = B.CurrentKey()
    check("매물을 누르면 요청 줄로 검색(기본 창 함수는 부르지 않음)", #touched == 0 and AH.lastSearch == 7944
        and ns.Queue.busy and ns.Queue.busy.kind == "item" and ns.Queue.busy.itemID == 7944
        and key.itemID == 7944 and fromFrame == false and not ibf:IsShown(), table.concat(touched, ","))
    fire("ITEM_SEARCH_RESULTS_UPDATED", { itemID = 7944, itemLevel = 48, itemSuffix = 0 })
    runTimers()
    check("답이 오면 요청 줄이 빔, 다시 보내지 않음", ns.Queue.Pending() == 0 and AH.lastSearch == 7944)
    ns.Panel.Select(deal(15325))
    check("다른 매물도 요청 줄로 바로 검색", #touched == 0 and AH.lastSearch == 15325 and ns.Queue.busy.itemID == 15325)
    fire("ITEM_SEARCH_RESULTS_UPDATED", { itemID = 15325, itemLevel = 60, itemSuffix = 0 })
    runTimers()
    ns.Panel.Select(deal(16685))
    check("아이템 정보가 없어도 기다리지 않고 검색", #touched == 0 and AH.lastSearch == 16685)
    fire("ITEM_SEARCH_RESULTS_UPDATED", { itemID = 16685, itemLevel = 58, itemSuffix = 0 })
    runTimers()
    check("빠르게 여러 매물을 눌러도 마지막 검색만 남음", (function()
        ns.Buy.Search({ itemID = 1, itemLevel = 1 })          -- 보냄(답을 기다리는 중)
        ns.Buy.Search({ itemID = 2, itemLevel = 1 })          -- 줄에서 기다림
        ns.Buy.Search({ itemID = 3, itemLevel = 1 })          -- 2 를 밀어냄
        local ok = ns.Queue.busy.itemID == 1 and #ns.Queue.list == 1 and ns.Queue.list[1].itemID == 3
        ns.Queue.Clear()
        return ok
    end)())

    -- 목록에서 누른 매물은 직접 고른 매물(구매 기준 대신 기대값으로 삼). 기본 창에서 플레이어가 직접 연 아이템도 그렇다.
    ns.Panel.Select(deal(7944))
    check("목록에서 누른 매물은 직접 고른 매물", B.pinned == "7944:48:0" and B.Next().pinned)
    ibf:SetItemKey({ itemID = 15325, itemLevel = 60, itemSuffix = 0 })   -- 플레이어가 기본 창에서 다른 아이템을 엶
    key, fromFrame = B.CurrentKey()
    local nx = B.Next()
    check("기본 창에서 직접 연 아이템이 지금 아이템, 직접 고른 매물, 그 줄이 자리", key.itemID == 15325 and fromFrame
        and nx.pinned and B.pinned == "15325:60:0" and B.cursor.ks == "15325:60:0" and #touched == 0)
    ns.Panel.Select(deal(7944))
    key, fromFrame = B.CurrentKey()
    check("그 뒤 목록에서 누르면 그 매물이 지금 아이템(기본 창에 다른 아이템이 남아 있어도)", key.itemID == 7944
        and not fromFrame and B.pinned == "7944:48:0" and ibf.itemKey.itemID == 15325)
    check("기본 창을 다시 지켜봐도 한 번만 따라감", (function()
        local n, orig = 0, B.FrameOpened
        B.FrameOpened = function(k) n = n + 1 return orig(k) end
        B.HookFrame()
        ibf:SetItemKey({ itemID = 16685, itemLevel = 58, itemSuffix = 0 })
        B.FrameOpened = orig
        return n == 1 and B.CurrentKey().itemID == 16685
    end)())
    ns.RunCommand("reset")
    check("[초기화]는 직접 고른 표시도 지움", B.pinned == nil)
    check("이 절 내내 기본 창 함수를 부르지 않음", #touched == 0, table.concat(touched, ","))

    -- 정리: 블리자드 창 흉내를 걷는다(뒤 절은 패널에서 고른 매물로 산다).
    for _, name in ipairs({ "ItemBuyFrame", "SetDisplayMode", "SelectBrowseResult", "RefreshSearchResults", "QueryItem" }) do
        rawset(ahf, name, nil)
    end
    B.hookedFrame = nil
    AH.lastSearch = nil
    AH.items[7944], AH.items[15325], AH.items[16685] = nil, nil, nil
    B.chosen, B.fromFrame = nil, false
    ns.Queue.Clear()
    runTimers()
end

------------------------------------------------------------------ 10. 구매(상한 이하에서 가장 싼 것, 내 매물 제외, 실패 처리)
local key = { itemID = 7944, itemLevel = 48 }
ns.Buy.chosen = key
ns.Buy.heard, ns.Buy.asked = {}, {}
check("검색 결과 없으면 nosearch", select(2, ns.Buy.Plan(key)) == "nosearch")
ns.Buy.asked["7944:48:0"], ns.Buy.heard["7944:48:0"] = GetTime(), GetTime()
check("요청한 뒤 답은 왔는데 경매가 하나도 없으면(다 팔림) 불러오는 중이 아니라 남은 경매 없음",
    select(2, ns.Buy.Plan(key)) == "none" and select(3, ns.Buy.Plan(key)).listed == 0)
ns.Buy.heard, ns.Buy.asked = {}, {}
AH.items[7944] = {
    { auctionID = 1, buyoutAmount = 30000, quantity = 1, itemLink = linkOf(7944), containsOwnerItem = true },  -- 내 매물
    { auctionID = 2, buyoutAmount = 40000, quantity = 1, itemLink = linkOf(7944) },   -- 상한(≈3.73g) 초과
    { auctionID = 3, buyoutAmount = 36000, quantity = 1, itemLink = linkOf(7944) },
    { auctionID = 5, buyoutAmount = 36500, quantity = 1, itemLink = linkOf(7944) },
}
local plan = ns.Buy.Plan(key)
check("내 매물 빼고 상한 이하에서 가장 싼 것", plan and plan.auctionID == 3)
ns.Buy.Click()
check("PlaceBid 호출", AH.bids[1] and AH.bids[1].id == 3 and AH.bids[1].amount == 36000)
check("응답 전에는 다시 못 삼", (function() ns.Buy.Click() return #AH.bids == 1 end)())
fire("AUCTION_HOUSE_SHOW_ERROR", 0)
check("구매 실패 → 기다림 풀림, 사용 금액 그대로", next(ns.session.pending) == nil and ns.session.spent == 0)
ns.Buy.Click()
check("실패한 경매는 건너뛰고 다음 것", AH.bids[2] and AH.bids[2].id == 5)
fire("AUCTION_HOUSE_PURCHASE_COMPLETED", 5)
check("구매 완료 → 사용 금액", ns.session.spent == 36500 and ns.session.bought == 1)
check("세션 기록에 구매", ns.char.stats and ns.char.stats.spent == 36500)
check("구매가 기록: 산 아이템(이름 포함)과 값", #ns.db.bought == 1 and ns.db.bought[1].id == 7944
    and ns.db.bought[1].price == 36500 and ns.db.bought[1].name == "눈부신 미스릴 레이피어")
check("다 시도했으면 없음", ns.Buy.Plan(key) == nil)
-- 예산: 고정 금액(이번 방문에 쓴 돈 + 이번 매물 > 예산이면 안 삼)
ns.RunCommand("budget 4")
check("/df budget 4 → 4골드 고정", ns.db.budgetMode == "fixed" and ns.db.sessionBudget == 40000)
AH.items[7944][5] = { auctionID = 6, buyoutAmount = 30000, quantity = 1, itemLink = linkOf(7944) }
ns.Buy.Click()
check("고정 예산을 넘으면 안 삼", #AH.bids == 2 and chatHas("예산 다 씀"))
-- 예산: 보유 골드(기본). 가진 골드보다 비싸면 안 삼.
ns.RunCommand("예산 gold")
check("/df 예산 gold → 보유 골드", ns.db.budgetMode == "gold")
MONEY = 20000
ns.Buy.Click()
check("보유 골드보다 비싸면 안 삼", #AH.bids == 2 and chatHas("골드 부족(필요"))
MONEY = 5000000
runTimers()
check("패널 예산 줄 = 보유 골드", _G.DustFlipPanel.budget.text:find("보유 골드 500.00g", 1, true) ~= nil,
    _G.DustFlipPanel.budget.text)
fire("AUCTION_HOUSE_CLOSED")
fire("AUCTION_HOUSE_SHOW")
runTimers()
check("경매장을 다시 열면 사용 금액을 0부터", ns.session.spent == 0 and ns.session.bought == 0)
ns.RunCommand("budget 0")
check("/df budget 0 → 보유 골드", ns.db.budgetMode == "gold")
-- 구매도 경매장 패널에서 고른 등급만
check("구매 대상(고급 칸 켬)", ns.Buy.Plan(key) ~= nil)
ns.db.ahQuality.green = false
check("고급 칸을 끄면 녹템은 안 삼", select(2, ns.Buy.Plan(key)) == "none")
ns.db.ahQuality.green = true
-- 기본 창의 [즉시 구입]으로 산 것도 적는다: 확인 창이 부르는 PlaceBid 를 지켜보고, 경매 정보로 무엇인지 안다.
AH.auctionInfo = {
    [77] = { itemKey = { itemID = 13856, itemLevel = 51, itemSuffix = 0 }, itemLink = linkOf(13856), buyoutAmount = 12000 },
    [78] = { itemKey = { itemID = 13856, itemLevel = 51, itemSuffix = 0 }, itemLink = linkOf(13856), buyoutAmount = 20000 },
}
C_AuctionHouse.PlaceBid(77, 12000)
fire("AUCTION_HOUSE_PURCHASE_COMPLETED", 77)
check("기본 창에서 산 것도 구매가와 세션 구매에", #ns.db.bought == 2 and ns.db.bought[2].id == 13856
    and ns.db.bought[2].price == 12000 and ns.char.stats.spent == 36500 + 12000 and ns.char.stats.bought == 2)
C_AuctionHouse.PlaceBid(78, 15000)                  -- 즉시 구입가보다 낮은 금액: 입찰
fire("AUCTION_HOUSE_PURCHASE_COMPLETED", 78)
check("입찰은 산 것으로 적지 않음", #ns.db.bought == 2 and ns.char.stats.spent == 48500)
AH.auctionInfo = nil

------------------------------------------------------------------ 10-2. 스캔: [재료] 재료 시세 · [매물] 고른 등급의 무기·방어구 전체 · [전체] 둘 다
local GS = ns.GearScan
local panel = _G.DustFlipPanel
-- 장비 경매 흉내: GEAR[등급][classID] = { 1쪽, 2쪽, ... }. 보낸 찾아보기 검색의 등급·종류에 맞는 쪽을 차례로 준다.
local FILTER_Q = { [Enum.AuctionHouseFilter.UncommonQuality] = 2, [Enum.AuctionHouseFilter.RareQuality] = 3,
    [Enum.AuctionHouseFilter.EpicQuality] = 4 }
local function row(id, ilvl, price, qty)
    return { itemKey = { itemID = id, itemLevel = ilvl, itemSuffix = 0 }, minPrice = price, totalQuantity = qty or 1 }
end
local GEAR = {
    [2] = {
        [4] = {
            {
                row(13856, 51, 9000, 2),    -- 기대값 1.41g: 이익 0.51g
                row(13856, 55, 50000),      -- 기대값의 2배보다 비쌈: 기억하지 않음
                row(4614, 40, 100),         -- 분해 불가 목록
                row(6125, 10, 5),           -- 속옷: 분해 불가
                row(99001, 45, 5000, 3),    -- 클라이언트 자료에 없는 아이템: 검색 조건(고급 방어구)을 믿음. 이익 0.25g
            },
            { row(13856, 52, 12000) },      -- 2쪽: 이익 0.21g
        },
        [2] = { { row(7944, 48, 38500, 11), row(15325, 60, 64000, 21) } },   -- 이익 0.53g, 0.45g
    },
    [3] = {
        [4] = { { row(16685, 58, 21790, 28) } },                              -- 이익 0.03g
        [2] = { {} },                                                         -- 매물 없음
    },
}
local function gearPages()
    local q = AH.lastBrowse
    local quality = q and FILTER_Q[q.filters[1]]
    local classID = q and q.itemClassFilters[1].classID
    return (GEAR[quality] or {})[classID] or {}
end
--- 요청 줄의 요청에 차례로 답한다(재료 검색, 장비 찾아보기, 다음 쪽, 아이템 검색). untilFn 이 참이 되면 멈춘다.
local function answerGear(untilFn)
    for _ = 1, 500 do
        runTimers()
        if untilFn and untilFn() then return end
        local t = ns.Queue.busy
        if not t then break end
        if t.kind == "commodity" then
            fire("COMMODITY_SEARCH_RESULTS_UPDATED", t.itemID)
        elseif t.kind == "browse" then
            local pages = gearPages()
            AH.page, AH.browse = 1, {}
            for _, r in ipairs(pages[1] or {}) do AH.browse[#AH.browse + 1] = r end
            AH.full = #pages <= 1
            fire("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
        elseif t.kind == "more" then
            local pages = gearPages()
            AH.page = AH.page + 1
            local added = pages[AH.page] or {}
            for _, r in ipairs(added) do AH.browse[#AH.browse + 1] = r end
            AH.full = AH.page >= #pages
            fire("AUCTION_HOUSE_BROWSE_RESULTS_ADDED", added)
        elseif t.kind == "item" then
            fire("ITEM_SEARCH_RESULTS_UPDATED", t.itemKey)
        else
            break
        end
    end
    runTimers()
end
local function dealOf(id, ilvl)
    for _, d in ipairs(ns.Panel.Deals()) do
        if d.key.itemID == id and (not ilvl or d.key.itemLevel == ilvl) then return d end
    end
end

-- 10절에서 아이템 검색으로 확인한 값은 지운다: 이 절은 처음 보는 경매장 목록으로 본다(v0.6.11 부터 확인한 값은 새
-- 스캔 뒤에도 요약 값이 같으면 남는다: 10-8절).
GS.checked = {}
GS.Dirty()
answerAll()     -- 경매장을 다시 열 때(10) 알아서 시작한 매물 스캔·재료 갱신을 끝낸다
runTimers()
check("스캔 버튼 셋: [재료] [매물] [전체]", panel.scanMats.text == "재료" and panel.scanGear.text == "매물"
    and panel.scanAll.text == "전체", panel.scanMats.text .. " " .. panel.scanGear.text .. " " .. panel.scanAll.text)
check("등급 칸: 정식 이름(고급·희귀·영웅)과 등급 색", panel.quality[2].label.text == "|cff1eff00고급|r"
    and panel.quality[3].label.text == "|cff0070dd희귀|r" and panel.quality[4].label.text == "|cffa335ee영웅|r")
check("등급 칸 기본: 고급·희귀 켬, 영웅 끔", panel.quality[2].checked and panel.quality[3].checked
    and not panel.quality[4].checked)
check("도는 고리: 경매장 로딩 그림, 1초에 한 바퀴 반복", panel.spin.tex.atlas == "auctionhouse-ui-loadingspinner"
    and panel.spin.anim.looping == "REPEAT" and panel.spin.anim.anims[1].kind == "Rotation"
    and panel.spin.anim.anims[1].degrees == -360 and panel.spin.anim.anims[1].duration == 1)
check("스캔 전: 고리 숨김", not panel.spin:IsShown() and not panel.spin.anim.playing)
do
    local saved = C_Texture
    C_Texture = nil
    local sp = ns.W.Spinner(UIParent, 16)
    check("로딩 그림이 없는 클라이언트: 새로고침 화살표", sp.tex.texture == "Interface\\Buttons\\UI-RefreshButton"
        and not sp:IsShown())
    C_Texture = saved
end

local q0, m0 = AH.browseQueries, AH.moreRequests
check("[전체] 시작: 재료 시세부터", GS.ScanAll() == true and GS.state == "waiting" and GS.mode == "all"
    and ns.Prices.scanning)
runTimers()
check("재료 스캔 중 진행 글", panel.prices.text:find("재료 시세 갱신 중", 1, true) ~= nil, panel.prices.text)
check("[전체] 중: 세 버튼 모두 [중지](매물은 재료를 기다림), 고리가 돎", panel.scanAll.text == "중지"
    and panel.scanGear.text == "중지" and panel.scanMats.text == "중지" and panel.spin:IsShown()
    and panel.spin.anim.playing)
-- 고리 바로 왼쪽 "경매장 잠깐 느림"(v0.6.17): 경매장은 요청을 하나씩만 받아서 스캔 중에는 기본 창이 먹통처럼 보인다.
-- 첫 판은 기본 창 제목 줄에도 띄웠는데 두 군데에 나와서 고리 옆 한 곳만 둔다.
do
    local function anchoredTo(x) local pts = rawget(x, "points") return pts and pts[#pts] and pts[#pts][2] end
    check("스캔 중: 고리 바로 왼쪽에 \"경매장 잠깐 느림\", 진행 글은 그 왼쪽까지", panel.busy:IsShown()
        and panel.busy.text == "경매장 잠깐 느림" and panel.busyHover:IsShown() and anchoredTo(panel.busy) == panel.spin
        and anchoredTo(panel.prices) == panel.busy, panel.busy.text)
    check("기본 경매장 창에는 알리지 않음(두 군데에 나오지 않게)", _G.DustFlipAHNotice == nil and ns.AHNotice == nil)
    GameTooltip.lines, GameTooltip.text = {}, nil
    panel.busyHover.scripts.OnEnter(panel.busyHover)
    check("그 글에 마우스: 까닭과 [중지]", GameTooltip.text == "경매장 잠깐 느림"
        and (GameTooltip.lines[1] or ""):find("요청을 하나씩만", 1, true) ~= nil
        and (GameTooltip.lines[1] or ""):find("[중지]", 1, true) ~= nil, GameTooltip.text)
    GameTooltip.lines, GameTooltip.text = {}, nil
    panel.spin.scripts.OnEnter(panel.spin)
    check("고리에 마우스: 같은 툴팁(글을 뺐을 때도)", GameTooltip.text == "경매장 잠깐 느림")
    -- 폭: 진행 글 왼쪽 끝 12, 고리 왼쪽 끝 308 → 296px. 진행 글 200 + 6 + 이 글 90 + 4 = 300 이면 넘침.
    local stubs = { { panel.prices, "GetLeft", 12 }, { panel.spin, "GetLeft", 308 },
        { panel.prices, "GetUnboundedStringWidth", 200 }, { panel.busy, "GetUnboundedStringWidth", 90 } }
    for _, s in ipairs(stubs) do rawset(s[1], s[2], function() return s[3] end) end
    ns.Panel.PlaceBusy(true)
    check("진행 글과 함께 다 안 들어가면 진행 글을 살리고 \"경매장 잠깐 느림\"은 뺌", not panel.busy:IsShown()
        and not panel.busyHover:IsShown() and anchoredTo(panel.prices) == panel.spin)
    rawset(panel.prices, "GetUnboundedStringWidth", function() return 150 end)
    ns.Panel.PlaceBusy(true)
    check("들어가면 다시 보임", panel.busy:IsShown() and anchoredTo(panel.prices) == panel.busy)
    for _, s in ipairs(stubs) do rawset(s[1], s[2], nil) end
end
GS.ScanAll()
check("스캔 중에 또 시작하면 알림만", chatHas("이미 스캔 중"))
answerGear(function() return GS.state == "browsing" end)
check("재료 시세가 다 들어오면 장비 검색 시작", not ns.Prices.scanning and GS.index == 1 and #GS.passes == 4)
local q1 = AH.lastBrowse
check("찾아보기 검색: 이름 없이 고급 방어구", q1 and q1.searchString == ""
    and q1.filters[1] == Enum.AuctionHouseFilter.UncommonQuality and q1.itemClassFilters[1].classID == 4)
runTimers()
check("장비 검색 진행 글", panel.prices.text == "고급 방어구 검색 중 · 1쪽 · 1/4", panel.prices.text)
answerGear()
check("스캔 끝", GS.state == "idle" and ns.Queue.Pending() == 0)
check("검색 4번(등급 2 × 무기·방어구) + 다음 쪽 1번", AH.browseQueries == q0 + 4 and AH.moreRequests == m0 + 1,
    (AH.browseQueries - q0) .. " " .. (AH.moreRequests - m0))
check("마지막 검색: 희귀 무기", AH.lastBrowse.filters[1] == Enum.AuctionHouseFilter.RareQuality
    and AH.lastBrowse.itemClassFilters[1].classID == 2)
local found = ns.Panel.Deals()
check("이득 매물 6개", #found == 6, #found)
-- 줄 순서는 기준 열(기본: 수거기)의 지금 이익 큰 순. 구매 기준에 맞는지(초록 가격)는 순서에 넣지 않는다(v0.6.10:
-- 처음에는 초록 매물을 위로 모았는데, 기준 열로 더 이익인 매물이 아래에 있어 헷갈려서 뺐다).
check("기준 열의 이익 큰 순(구매 기준에 맞는지와 상관없이)", found[1] and found[1].ks == "7944:48:0"
    and found[2].ks == "13856:51:0" and found[3].ks == "15325:60:0" and found[4].ks == "99001:45:0"
    and found[5].ks == "13856:52:0" and found[6] and found[6].key.itemID == 16685
    and found[1].rank > found[2].rank and found[2].rank > found[3].rank
    and not ns.Buy.Buyable(found[1]) and ns.Buy.Buyable(found[2]) and found[1].group == nil and found[1].edge == nil)
check("2쪽 매물도", dealOf(13856, 52) ~= nil and near(dealOf(13856, 52).profit, 14075 - 12000, 5))
check("클라이언트 자료에 없는 아이템도(검색 조건을 믿음)", dealOf(99001) ~= nil and near(dealOf(99001).profit, 7453 - 5000, 5))
check("분해 불가·속옷은 빠짐", dealOf(4614) == nil and dealOf(6125) == nil)
check("기대값의 2배보다 비싼 줄은 기억하지 않음", GS.rows["13856:55:0"] == nil and GS.rows["13856:51:0"] ~= nil)
check("완료 알림", chatHas("매물 스캔 완료: 경매 9건 · 이득 매물 6개 (0:00)"))
runTimers()
check("끝나면 버튼은 [재료]·[매물]·[전체], 고리 멈춤", panel.scanMats.text == "재료" and panel.scanGear.text == "매물"
    and panel.scanAll.text == "전체" and not panel.spin:IsShown() and not panel.spin.anim.playing)
check("끝나면 \"경매장 잠깐 느림\"도 사라지고 진행 글은 고리 왼쪽까지", not panel.busy:IsShown()
    and not panel.busyHover:IsShown()
    and (function(pts) return pts[#pts][2] end)(rawget(panel.prices, "points")) == panel.spin)
check("매물 제목: 개수(그중 상한 이하)·읽은 경매 수·시각", panel.dealsTitle.text == "이득 매물 6개(상한 이하 2) · 경매 9건 · 방금",
    panel.dealsTitle.text)
check("패널 목록도 같은 순서(초록 매물도 이익 자리에), 경계선 없음", panel.list.rows[1].item
    and panel.list.rows[1].item.ks == "7944:48:0" and panel.list.rows[2].item.ks == "13856:51:0"
    and panel.list.rows[4].item.ks == "99001:45:0" and rawget(panel.list.rows[1], "edge") == nil)
-- 매물 이름: 경매장 아이템 키의 이름(무작위 접미사 포함). 정보가 오면 다시 그린다.
check("매물 이름: 아이템 키 정보가 아직 없으면 기본 이름", panel.list.rows[1].name.text == "|cff1eff00눈부신 미스릴 레이피어|r",
    panel.list.rows[1].name.text)
AH.keyInfo["7944:0"] = { itemName = "힘의 눈부신 미스릴 레이피어", quality = 2 }
fire("ITEM_KEY_ITEM_INFO_RECEIVED", 7944)
runTimers()
check("매물 이름: 접미사가 붙은 이름", panel.list.rows[1].name.text == "|cff1eff00힘의 눈부신 미스릴 레이피어|r",
    panel.list.rows[1].name.text)
AH.keyInfo = {}
do
    local top = panel.list.rows[1]                -- 7944: 상한을 넘는 매물
    local d = top.item
    check("열: 이익(수거기 없이)과 수거기가 있을 때 이익, 확률 열 없음", top.cols[3].text == ns.Gold(d.plainProfit, true)
        and top.cols[4].text == ns.Gold(d.salvProfit, true) and d.salvProfit > d.plainProfit
        and panel.head.cols[3].text == "이익" and panel.head.cols[4].text:find("수거기", 1, true) ~= nil,
        top.cols[3].text .. " " .. top.cols[4].text)
    -- 보너스 포함(기본)이면 수거기 칸이 기준: 상한(≈3.73g)을 넘는 가격이라 노랑, 이익 칸은 회색(손해면 빨강)
    local c3, c4 = top.cols[3].color, top.cols[4].color
    check("기준 칸 색(상한 넘음: 노랑), 다른 칸은 회색·빨강", c4[1] == 1 and c4[2] == 0.85
        and (d.plainProfit > 0 and c3[1] == 0.7 or c3[1] == 1 and c3[2] == 0.35))
end

-- 등급 칸: 끄면 그 등급 매물이 빠지고, 지난 스캔에 없던 등급을 켜면 다시 스캔하라고 알린다.
ns.RunCommand("blue off")
runTimers()
check("/df blue off → 희귀 매물 빠짐", #ns.Panel.Deals() == 5 and dealOf(16685) == nil and not panel.quality[3].checked)
local blueBox = panel.quality[3]
blueBox:SetChecked(true)
blueBox.scripts.OnClick(blueBox)
runTimers()
check("패널의 희귀 칸을 누르면 다시 켜짐", ns.db.ahQuality.blue == true and #ns.Panel.Deals() == 6)
ns.RunCommand("영웅 on")
runTimers()
check("/df 영웅 on", ns.db.ahQuality.epic == true and chatHas("영웅: 켬") and panel.quality[4].checked)
check("스캔 안 한 등급을 켜면 제목에 알림", panel.dealsTitle.text:find("영웅 스캔 안 함", 1, true) ~= nil,
    panel.dealsTitle.text)
local sentBefore = AH.browseQueries
GS.ScanAll()
answerGear()
runTimers()
check("영웅까지: 검색 6번", #GS.passes == 6 and AH.browseQueries == sentBefore + 6 and GS.qualities[4] == true)
check("영웅까지 스캔하면 제목 알림 없어짐", panel.dealsTitle.text:find("스캔 안 함", 1, true) == nil,
    panel.dealsTitle.text)
ns.RunCommand("epic off")

-- 찾을 장비(v0.6.25, 구매 기준 창 맨 위): 종류(방어구·무기)와 템렙 범위. 끈 종류는 [매물]이 검색하지 않고, 범위 밖
-- 템렙은 목록과 버튼에서 뺀다. 스캔한 줄은 두므로 바꾸면 다시 스캔하지 않아도 목록이 바로 바뀐다.
do
    local V, B, D, L = ns.Valuation, ns.Buy, ns.Data, ns.L
    local auto0 = ns.db.autoScan
    ns.db.autoScan = true
    runTimers()
    check("찾을 장비 기본: 방어구·무기 · 템렙 1~제한 없음 · 숨기지 않음(요약 줄 없음)", V.WantedClass(D.CLASS_ARMOR)
        and V.WantedClass(D.CLASS_WEAPON) and V.LevelText() == "1+" and ns.db.hideOverCap == false
        and B.FindText() == nil and B.RulesText():find("\n", 1, true) == nil and #ns.Panel.Deals() == 6)
    V.SetWantedClass(D.CLASS_WEAPON, false)
    runTimers()
    check("무기를 끄면 무기 매물이 바로 빠짐(스캔한 줄은 둠), 요약 둘째 줄 '방어구만'", #ns.Panel.Deals() == 4
        and dealOf(7944) == nil and dealOf(15325) == nil and GS.rows["7944:48:0"] ~= nil and B.FindText() == "방어구만"
        and B.RulesText():find("\n방어구만$") ~= nil, B.RulesText())
    local sent = AH.browseQueries
    check("[매물]: 방어구만 검색(고급·희귀 2번)", GS.ScanGear() == true and #GS.passes == 2
        and GS.passes[1].classID == 4 and GS.passes[2].classID == 4)
    answerGear()
    check("방어구만 읽음: 무기 줄 없음, 완료 알림의 매물 수", GS.state == "idle" and AH.browseQueries == sent + 2
        and GS.rows["7944:48:0"] == nil and GS.classes[4] and not GS.classes[2] and #ns.Panel.Deals() == 4
        and chatHas("매물 스캔 완료: 경매 7건 · 이득 매물 4개"))
    V.SetWantedClass(D.CLASS_WEAPON, true)
    runTimers()
    check("스캔 안 한 종류를 켜면 제목에 알림, 자동 스캔도 다시", panel.dealsTitle.text:find("무기 스캔 안 함", 1, true) ~= nil
        and GS.NeedsAutoScan() and #ns.Panel.Deals() == 4, panel.dealsTitle.text)
    -- 한 종류만 찾으면 검색이 번갈아 가지 않아 늦은 쪽을 종류로 가려낼 수 없다: 포기한 검색 다음은 더 오래 쉰다.
    V.SetWantedClass(D.CLASS_WEAPON, false)
    GS.ScanGear()
    answerGear(function() return GS.state == "browsing" and ns.Queue.busy ~= nil and ns.Queue.busy == GS.task end)
    local delays, after0 = {}, C_Timer.After
    C_Timer.After = function(d, fn) delays[#delays + 1] = d return after0(d, fn) end
    local t = ns.Queue.busy
    t.timer.fn() t.timer.fn() t.timer.fn()
    C_Timer.After = after0
    local quiet = {}
    for _, d in ipairs(delays) do quiet[d] = true end
    check("같은 종류가 이어지면 포기한 뒤 QUIET_SAME 초를 쉼", GS.task == nil and GS.pass.quality == 2
        and quiet[GS.QUIET_SAME] and not quiet[GS.QUIET] and GS.QUIET_SAME > GS.QUIET, table.concat(delays, ","))
    answerGear()
    check("쉬었다가 다음 검색(희귀 방어구)까지", GS.state == "idle" and dealOf(16685) ~= nil)
    V.SetWantedClass(D.CLASS_WEAPON, true)
    GS.ScanAll()
    answerGear()
    runTimers()
    check("둘 다 켜고 다시 스캔: 6개, 제목 알림·자동 스캔 없음", #ns.Panel.Deals() == 6 and #GS.passes == 4
        and panel.dealsTitle.text:find("스캔 안 함", 1, true) == nil and not GS.NeedsAutoScan(), panel.dealsTitle.text)

    -- 템렙 범위: 목록과 버튼(B.Plan)에서 뺀다.
    ns.db.ahMinItemLevel = 50
    ns.Fire("DF_DEALS")
    runTimers()
    check("템렙 50 이상: 45·48 매물이 바로 빠짐", #ns.Panel.Deals() == 4 and dealOf(99001) == nil and dealOf(7944) == nil
        and dealOf(13856, 51) ~= nil and B.FindText() == "템렙 50+", B.FindText())
    ns.db.ahMaxItemLevel = 55
    ns.Fire("DF_DEALS")
    runTimers()
    check("템렙 50~55: 58·60 도 빠짐", #ns.Panel.Deals() == 2 and dealOf(15325) == nil and dealOf(16685) == nil
        and B.FindText() == "템렙 50~55", B.FindText())
    local k60 = { itemID = 15325, itemLevel = 60, itemSuffix = 0 }
    AH.byKey["15325:60:0"] = { { auctionID = 951, buyoutAmount = 20000, quantity = 1, itemLink = linkOf(15325) } }
    check("범위 밖 템렙은 [다음 매물 구매]도 안 삼", B.Plan(k60) == nil and select(3, B.Plan(k60)).listed == 0)
    ns.db.ahMinItemLevel, ns.db.ahMaxItemLevel = 1, 0
    ns.Fire("DF_DEALS")
    runTimers()
    check("범위를 풀면 그 경매를 삼, 목록도 6개", B.Plan(k60) ~= nil and B.Plan(k60).auctionID == 951
        and #ns.Panel.Deals() == 6)
    AH.byKey["15325:60:0"] = nil

    -- 기준 밖 매물 숨기기: 이득 매물이 모두 기준 밖이면 목록이 비고 그렇다고 적는다.
    local mp = ns.db.maxPrice
    ns.db.maxPrice, ns.db.hideOverCap = 1000, true
    ns.Fire("DF_PRICES")
    runTimers()
    check("모두 기준 밖이면 빈 목록에 '기준 밖 매물은 숨김', 제목에 숨긴 수", #ns.Panel.Deals() == 0
        and #ns.Panel.Deals().all == 6 and panel.empty:IsShown() and panel.empty.text == L.DEALS_ALL_HIDDEN
        and panel.dealsTitle.text:find(" · 기준 밖 6개 숨김", 1, true) ~= nil, panel.dealsTitle.text)
    ns.db.maxPrice, ns.db.hideOverCap = mp, false
    ns.Fire("DF_PRICES")
    runTimers()

    -- 종류를 다 끄면: 목록이 비고, [매물]도 시작하지 않는다.
    V.SetWantedClass(D.CLASS_ARMOR, false)
    V.SetWantedClass(D.CLASS_WEAPON, false)
    runTimers()
    check("종류를 다 끄면 빈 목록에 [구매 기준]에서 고르라고", #ns.Panel.Deals() == 0 and panel.empty:IsShown()
        and panel.empty.text == L.GEAR_NO_CLASS and B.FindText() == "찾을 종류 없음" and not GS.NeedsAutoScan())
    check("[매물]도 시작하지 않고 알림", GS.ScanGear() == false and GS.state == "idle"
        and chatHas("종류(방어구·무기)를 하나 이상"))
    V.SetWantedClass(D.CLASS_ARMOR, true)
    V.SetWantedClass(D.CLASS_WEAPON, true)
    runTimers()
    check("다시 켜면 6개", #ns.Panel.Deals() == 6 and not panel.empty:IsShown())
    ns.db.autoScan = auto0
end

-- 고른 아이템의 경매를 검색하면 그 결과로 최저가를 고친다(내 경매·이미 시도한 경매 빼고). 다 팔렸으면 뺀다.
fire("ITEM_SEARCH_RESULTS_UPDATED", { itemID = 7944, itemLevel = 48, itemSuffix = 0 })
runTimers()
check("아이템 검색 결과로 최저가·개수 고침", dealOf(7944) and dealOf(7944).price == 30000 and dealOf(7944).qty == 2,
    dealOf(7944) and dealOf(7944).price)
AH.items[99001] = {}
AuctionHouseFrame.SearchBar = { GetLevelFilterRange = function() return 40, 50 end }
fire("ITEM_SEARCH_RESULTS_UPDATED", { itemID = 99001, itemLevel = 45, itemSuffix = 0 })
runTimers()
check("기본 창의 레벨 필터가 켜져 있으면 결과가 비어도 빼지 않음", dealOf(99001) ~= nil)
AuctionHouseFrame.SearchBar = nil
fire("ITEM_SEARCH_RESULTS_UPDATED", { itemID = 99001, itemLevel = 45, itemSuffix = 0 })
runTimers()
check("다 팔렸으면 목록에서 뺌(스캔한 줄은 두고, 확인한 값이 '없음')", dealOf(99001) == nil
    and GS.rows["99001:45:0"] ~= nil and GS.checked["99001:45:0"].lo == nil)
-- 산 직후 결과가 잠깐 비어 보였다가 다시 경매가 보이면 되살린다.
AH.items[99001] = { { auctionID = 91, buyoutAmount = 5200, quantity = 1, itemLink = "|cff1eff00|Hitem:99001::::|h[x]|h|r" } }
fire("ITEM_SEARCH_RESULTS_UPDATED", { itemID = 99001, itemLevel = 45, itemSuffix = 0 })
runTimers()
check("뺀 매물도 다시 검색해서 경매가 보이면 되살림", dealOf(99001) ~= nil and dealOf(99001).price == 5200
    and GS.checked["99001:45:0"].lo == 5200)
AH.items[99001] = {}
fire("ITEM_SEARCH_RESULTS_UPDATED", { itemID = 99001, itemLevel = 45, itemSuffix = 0 })
runTimers()
check("다시 비면 다시 뺌", dealOf(99001) == nil)
AH.items[99001] = nil

-- [중지]: 스캔 중에 그 버튼을 다시 누르면 멈춘다. 그때까지 찾은 매물은 둔다.
GS.ScanAll()
answerGear(function() return GS.state == "browsing" and GS.index == 2 end)
runTimers()
check("진행 글: 등급·종류·쪽·검색 순서", panel.prices.text == "고급 무기 검색 중 · 1쪽 · 2/4", panel.prices.text)
check("스캔 중 매물 제목", panel.dealsTitle.text == "이득 매물 3개(상한 이하 2) · 경매 6건 읽는 중", panel.dealsTitle.text)
check("[전체]로 시작한 매물 검색: [전체]·[매물]이 [중지], 재료는 끝나서 [재료]", panel.scanAll.text == "중지"
    and panel.scanGear.text == "중지" and panel.scanMats.text == "재료")
panel.scanAll.scripts.OnClick(panel.scanAll)
runTimers()
check("[중지] → 멈춤, 남은 검색 안 보냄", GS.state == "idle" and ns.Queue.Pending() == 0 and chatHas("스캔 멈춤"))
check("멈춰도 찾은 매물은 남음", dealOf(13856, 51) ~= nil and dealOf(7944) == nil)
check("멈추면 버튼은 [매물]·[전체]·고리 멈춤", panel.scanAll.text == "전체" and panel.scanGear.text == "매물"
    and not panel.spin:IsShown())
ns.RunCommand("scan all")
check("/df scan all → [전체](재료부터)", GS.state == "waiting" and GS.mode == "all" and ns.Prices.scanning)
ns.RunCommand("스캔 중지")
check("/df 스캔 중지 → 재료 스캔도 멈춤", GS.state == "idle" and not ns.Prices.scanning and ns.Queue.Pending() == 0)
runTimers()
ns.RunCommand("scan full")
check("/df scan full(예전 명령)도 [전체]", GS.state == "waiting" and GS.mode == "all" and ns.Prices.scanning)
ns.RunCommand("scan stop")
runTimers()

-- 늦게 온 이전 검색의 쪽은 버리고, 답이 없는 검색은 다시 보내다가 건너뛴다.
GS.ScanAll()
answerGear(function() return GS.state == "browsing" and GS.index == 2 end)
local weaponTask = ns.Queue.busy
AH.browse = { row(13856, 53, 9000), row(99001, 44, 100) }   -- 방어구 줄: 앞 검색(고급 방어구)의 늦은 쪽
fire("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
check("다른 종류가 대부분인 쪽은 버림(앞 검색의 늦은 쪽)", ns.Queue.busy == weaponTask and GS.pass.pages == 0
    and GS.rows["13856:53:0"] == nil)
local sent = AH.browseQueries
weaponTask.timer.fn()
check("답이 없으면 같은 검색을 다시 보냄", ns.Queue.busy == weaponTask and AH.browseQueries == sent + 1)
weaponTask.timer.fn()
weaponTask.timer.fn()
AH.browse = { row(7944, 48, 38500) }
fire("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")                -- 포기한 뒤 쉬는 동안 온 쪽
check("포기한 검색의 늦은 쪽은 쓰지 않음", GS.task == nil and GS.rows["7944:48:0"] == nil)
runTimers()
check("잠깐 쉬었다가 다음 검색(희귀 방어구)", GS.index == 3 and GS.pass.quality == 3 and GS.pass.classID == 4
    and ns.Queue.busy ~= nil and ns.Queue.busy.kind == "browse")
answerGear()
check("건너뛴 검색이 있어도 끝까지", GS.state == "idle" and #ns.Panel.Deals() == 4, #ns.Panel.Deals())

-- 다른 창(기본 경매장 검색 등)이 찾아보기를 보내면 장비 스캔을 멈추고, 그 목록의 매물도 함께 보여 준다.
GS.ScanAll()
answerGear(function() return GS.state == "browsing" and GS.index == 2 end)
C_AuctionHouse.SendBrowseQuery({ searchString = "화승총", sorts = {}, filters = {} })
check("다른 창의 찾아보기 → 매물 스캔 멈춤", GS.state == "idle" and ns.Queue.busy == nil
    and chatHas("다른 경매장 검색으로 매물 스캔 멈춤"))
AH.browse = { row(15325, 60, 60000) }
fire("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
runTimers()
check("직접 검색한 목록의 매물도 함께", dealOf(15325) ~= nil and dealOf(15325).price == 60000
    and dealOf(13856, 51) ~= nil)
-- 스캔으로 이미 본 아이템(13856:51, 스캔 때 0.90g)도 값과 줄 순서는 새 목록의 것(v0.6.10: 지금 이익으로 줄 선다).
AH.browse = { row(15325, 60, 60000), row(13856, 51, 11000) }
fire("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
runTimers()
local d51, d60 = dealOf(13856, 51), dealOf(15325)
check("다른 창 목록의 아는 매물: 값도 줄 순서도 새 목록의 값(지금 이익)", GS.rows["13856:51:0"].r.minPrice == 9000
    and d51.price == 11000 and d51.profit == d51.ev.value - 11000 and d51.rank == d51.profit
    and d60.rank == d60.profit, d51 and d51.rank)
AH.browse = { row(15325, 60, 60000) }
fire("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
runTimers()

-- 경매장을 닫으면 멈춘다. 재료 스캔 중에 닫았으면 장비 검색을 시작하지 않는다(찾은 매물도 그대로).
local function rowCount() local n = 0 for _ in pairs(GS.rows) do n = n + 1 end return n end
local kept = rowCount()
GS.ScanAll()
runTimers()
fire("AUCTION_HOUSE_CLOSED")
check("재료 스캔 중에 닫으면 장비 검색은 안 함", GS.state == "idle" and not ns.Prices.scanning and rowCount() == kept
    and kept > 0)
fire("AUCTION_HOUSE_SHOW")
runTimers()
GS.ScanAll()
answerGear(function() return GS.state == "browsing" end)
fire("AUCTION_HOUSE_CLOSED")
check("장비 검색 중에 닫으면 멈춤", GS.state == "idle" and ns.Queue.busy == nil)
fire("AUCTION_HOUSE_SHOW")
runTimers()
ns.db.ahQuality.green, ns.db.ahQuality.blue = false, false
check("등급을 하나도 안 고르면 스캔 안 함", GS.ScanAll() == false and GS.state == "idle"
    and chatHas("등급을 하나 이상 체크하세요"))
ns.db.ahQuality.green, ns.db.ahQuality.blue = true, true
runTimers()
-- [매물]: 저장된 재료 시세로 매물만 찾는다(재료를 다시 받지 않는다). [재료]: 재료 시세만. 둘이 함께 돌면 매물
-- 검색이 먼저 간다(요청 줄 우선순위). 버튼마다 돌고 있으면 [중지]가 되고, 누르면 그 부분만 멈춘다.
do
    local Q, P = ns.Queue, ns.Prices
    local key = ns.House.Key()
    ns.db.scans[key] = time() - 60 * 60                 -- 재료 시세가 오래됐어도 [매물]은 다시 받지 않는다
    local sent = AH.browseQueries
    panel.scanGear.scripts.OnClick(panel.scanGear)
    runTimers()
    check("[매물]: 재료를 다시 받지 않고 바로 매물 검색", GS.state == "browsing" and GS.mode == "gear"
        and not P.scanning and AH.browseQueries == sent + 1)
    check("[매물] 중: [매물]만 [중지]", panel.scanGear.text == "중지" and panel.scanAll.text == "전체"
        and panel.scanMats.text == "재료" and panel.spin:IsShown())
    panel.scanMats.scripts.OnClick(panel.scanMats)
    runTimers()
    check("[매물] 중에 [재료]: 재료는 줄 뒤에서 기다리고 매물 검색이 먼저", P.scanning and GS.state == "browsing"
        and Q.busy and Q.busy.kind == "browse" and Q.list[1] and Q.list[1].kind == "commodity"
        and panel.scanMats.text == "중지" and panel.scanGear.text == "중지")
    answerGear(function() return GS.state == "idle" end)
    check("매물 검색이 끝날 때까지 재료 검색은 끼어들지 않음", P.scanning and P.done == 0
        and chatHas("매물 스캔 완료"), P.done)
    panel.scanMats.scripts.OnClick(panel.scanMats)
    runTimers()
    check("[재료] 중지 → 재료 시세 갱신만 멈춤", not P.scanning and Q.Pending() == 0 and GS.state == "idle"
        and chatHas("재료 시세 갱신 멈춤") and panel.scanMats.text == "재료")
    GS.ScanGear()
    P.Scan()
    runTimers()
    panel.scanGear.scripts.OnClick(panel.scanGear)
    runTimers()
    check("[매물] 중지 → 매물 검색만 멈추고 재료는 계속", GS.state == "idle" and P.scanning
        and Q.busy and Q.busy.kind == "commodity" and panel.scanGear.text == "매물" and panel.scanMats.text == "중지")
    GS.ScanMats()
    check("재료 갱신 중에 [재료]를 또 시작하면 알림만", chatHas("이미 재료 시세 받는 중"))
    ns.RunCommand("scan stop")
    runTimers()
    ns.RunCommand("scan")
    check("/df scan = [매물]", GS.state == "browsing" and GS.mode == "gear" and not P.scanning)
    ns.RunCommand("스캔 재료")
    check("/df 스캔 재료 = [재료]", P.scanning and GS.state == "browsing")
    ns.RunCommand("scan stop")
    runTimers()
    check("/df scan stop: 모두 멈춤", not P.scanning and GS.state == "idle" and Q.Pending() == 0)
    ns.RunCommand("scan mats")
    check("/df scan mats = [재료]", P.scanning and GS.state == "idle")
    GS.Stop()
    runTimers()

    -- 재료 시세가 하나도 없으면(처음) [매물]도 재료부터 받는다. 기다리는 중에 다른 창에서 찾아보기를 하면 매물 검색은
    -- 취소한다(재료는 계속): 플레이어가 직접 검색한 목록을 나중에 덮어쓰지 않게.
    local book0 = ns.db.prices[key]
    ns.db.prices[key] = {}
    check("시세가 하나도 없으면 [매물]도 재료부터", GS.ScanGear() == true and GS.state == "waiting" and GS.mode == "gear"
        and P.scanning and chatHas("재료 시세 없음: 재료 먼저 받고 매물 찾기"))
    runTimers()
    check("재료를 기다리는 [매물]: [매물]·[재료]는 [중지], [전체]는 그대로", panel.scanGear.text == "중지"
        and panel.scanMats.text == "중지" and panel.scanAll.text == "전체")
    C_AuctionHouse.SendBrowseQuery({ searchString = "도끼", sorts = {}, filters = {} })
    check("기다리던 매물 검색은 다른 창의 찾아보기로 취소(재료는 계속)", GS.state == "idle" and P.scanning)
    GS.ScanGear()
    answerGear(function() return GS.state == "browsing" end)
    check("재료 시세가 들어오면 매물 검색", not P.scanning and GS.state == "browsing" and GS.mode == "gear")
    GS.Stop()
    runTimers()
    ns.db.prices[key] = book0
    ns.Fire("DF_PRICES")
    runTimers()

    check("재료 스캔을 직접 누르면 걸린 시간도 알림", (function()
        GS.ScanMats()
        answerGear()
        for _, l in ipairs(DEFAULT_CHAT_FRAME.lines) do
            if l:find("재료 시세 완료: %d+/25종 %(%d+:%d%d%)") then return true end
        end
        return false
    end)())
    answerGear()
end

-- 경매장을 열 때 자동 스캔(v0.6.8): 마지막 매물 스캔이 갱신 간격(10분)보다 오래됐으면 매물을 찾고(먼저), 재료 시세가
-- 그보다 오래됐으면 재료도 받는다. 채팅 알림은 없다. 패널을 꺼 두었으면 매물은 찾지 않는다.
do
    local Q, P = ns.Queue, ns.Prices
    local function chatSince(n)
        local out = {}
        for i = n + 1, #DEFAULT_CHAT_FRAME.lines do out[#out + 1] = DEFAULT_CHAT_FRAME.lines[i] end
        return table.concat(out, "\n")
    end
    fire("AUCTION_HOUSE_CLOSED")
    advance(11 * 60)
    local lines = #DEFAULT_CHAT_FRAME.lines
    fire("AUCTION_HOUSE_SHOW")
    runTimers()
    check("열 때 자동: 매물 검색이 먼저, 오래된 재료 시세도 받음", GS.state == "browsing" and GS.mode == "gear"
        and GS.auto and P.scanning and P.auto and Q.busy and Q.busy.kind == "browse")
    answerGear()
    local said = chatSince(lines)
    check("자동 스캔은 채팅 알림 없음, 매물은 목록에", GS.state == "idle" and not P.scanning
        and said:find("스캔 완료", 1, true) == nil and said:find("재료 시세 갱신", 1, true) == nil
        and #ns.Panel.Deals() == 6, said)
    fire("AUCTION_HOUSE_CLOSED")
    advance(60)
    fire("AUCTION_HOUSE_SHOW")
    runTimers()
    check("10분 안에 다시 열면 자동 스캔 안 함", GS.state == "idle" and not P.scanning and Q.Pending() == 0)
    fire("AUCTION_HOUSE_CLOSED")
    ns.db.ahQuality.epic = true
    fire("AUCTION_HOUSE_SHOW")
    runTimers()
    check("지난 매물 스캔에 없던 등급을 켰으면 열 때 매물만 다시", GS.state == "browsing" and #GS.passes == 6
        and not P.scanning)
    GS.Stop()
    ns.db.ahQuality.epic = false
    fire("AUCTION_HOUSE_CLOSED")
    advance(11 * 60)
    ns.db.autoScan = false
    fire("AUCTION_HOUSE_SHOW")
    runTimers()
    check("자동 스캔을 끄면 열어도 아무것도 안 함", GS.state == "idle" and not P.scanning)
    fire("AUCTION_HOUSE_CLOSED")
    ns.db.autoScan, ns.db.panel.shown = true, false
    fire("AUCTION_HOUSE_SHOW")
    runTimers()
    check("패널을 꺼 두었으면 매물은 찾지 않고 재료 시세만", GS.state == "idle" and P.scanning)
    answerGear()
    fire("AUCTION_HOUSE_CLOSED")
    ns.db.panel.shown = true
    fire("AUCTION_HOUSE_SHOW")
    runTimers()
    check("패널을 다시 켜고 열면 매물만(재료는 방금 받음)", GS.state == "browsing" and not P.scanning)
    answerGear()
    runTimers()
end

------------------------------------------------------------------ 10-3. [다음 매물 구매]: 할 일을 미리 보여 주고, 목록을 따라가며 산다
-- 버튼 글자와 그 위 줄(B.Next)이 다음 누름에 할 일을 보여 준다. 상한 이하 경매를 다 사면 지금 자리 아래의 다음 매물
-- (초록 가격)을 연다. [다음 매물 보기]는 사지 않고 보기만, [구매 기준] 창은 버튼이 알아서 사는 조건을 바꾼다.
-- 직접 고른 매물(목록에서 누름, [넘기기]로 엶: v0.6.8)은 구매 기준과 상관없이 이익이 남는 경매를 산다.
do
    local B = ns.Buy
    local onPurchase, items7944, bids0 = ns.Stats.OnPurchase, AH.items[7944], #AH.bids
    ns.Stats.OnPurchase = function() end         -- 12절의 세션 숫자(앞 절의 구매)를 건드리지 않게
    local bought0 = ns.db.bought
    ns.db.bought = {}                          -- 이 절에서 산 것의 구매가는 따로 보고 버린다
    GS.checked = {}                              -- 10-2절에서 확인한 값은 지운다(이 절은 경매 목록을 새로 받는다)
    GS.ScanAll()
    answerGear()
    runTimers()
    local k51 = { itemID = 13856, itemLevel = 51, itemSuffix = 0 }
    local k99 = { itemID = 99001, itemLevel = 45, itemSuffix = 0 }
    local k7944 = { itemID = 7944, itemLevel = 48, itemSuffix = 0 }
    local k52 = { itemID = 13856, itemLevel = 52, itemSuffix = 0 }
    -- 누르기만 한다(가짜 타이머는 시간과 상관없이 돌아서, 여기서 돌리면 구매 응답 대기 10초가 바로 끝난다).
    local function press() panel.buy.scripts.OnClick(panel.buy) end
    local function rowOf(id, ilvl)
        for _, r in ipairs(panel.list.rows) do
            local d = r.item
            if d and d.key.itemID == id and (not ilvl or d.key.itemLevel == ilvl) then return r end
        end
    end
    check("경매장 패널이 마우스를 받음(빈 곳을 눌러도 뒤의 창·미니맵이 눌리지 않음)", rawget(panel, "mouse") == true)
    check("매물 제목에 상한 이하 개수", panel.dealsTitle.text == "이득 매물 6개(상한 이하 2) · 경매 9건 · 방금", panel.dealsTitle.text)
    check("가격: 상한 이하(버튼으로 삼)는 초록, 넘으면 흰색", rowOf(13856, 51).cols[2].color[1] == 0.3
        and rowOf(13856, 51).cols[2].color[2] == 1 and rowOf(7944).cols[2].color[1] == 1
        and rowOf(7944).cols[2].color[2] == 1)
    check("아이콘의 숫자 = 경매 수(1건이면 안 적음)", rowOf(7944).count.text == "11" and rowOf(13856, 52).count.text == "")
    check("버튼 줄: [다음 매물 구매] [넘기기] [초기화] [구매 기준], 넘기기 단축키", panel.skip.text == "넘기기"
        and panel.rulesBtn.text == "구매 기준" and DustFlipSkipButton == panel.skip and DustFlipBuyButton == panel.buy
        and _G["BINDING_NAME_CLICK DustFlipSkipButton:LeftButton"] == "경매장: 다음 매물로 넘기기")

    -- 아무것도 안 열었으면: 상한 이하인 첫 매물을 연다고 미리 보여 준다(이익 1위 7944 는 상한을 넘어 건너뜀). 버튼이
    -- 건너뛰는 기준 밖 매물 수도 적는다(v0.6.10).
    local nx = B.Next()
    check("열린 아이템이 없으면 [다음 매물 열기]와 열 매물(건너뛰는 기준 밖 매물 수)", nx.kind == "open"
        and nx.deal.ks == "13856:51:0" and nx.skipped == 1 and panel.buy.text == "다음 매물 열기"
        and panel.target.text == "누르면 다음 매물 열기: " .. ns.ItemKeyName(k51) .. " " .. ns.Gold(9000)
            .. " (그 사이 기준 밖 1개는 건너뜀)", panel.target.text)
    check("다음에 열 매물 줄은 옅은 파랑(살피는 매물이 없으면 테두리 없음)", rowOf(13856, 51).mark:IsShown()
        and not rowOf(7944).mark:IsShown() and not rowOf(13856, 51).outline:IsShown())

    -- 누르면 그 매물을 연다(기본 창이 없으면 검색만). 목록을 받는 동안은 다시 눌러도 검색을 또 보내지 않는다.
    press()
    ns.Panel.RefreshBuy()                       -- 타이머를 돌리면 요청 줄의 기다림도 끝나므로 직접 그린다
    check("누르면 다음 매물을 엶 → 불러오는 중", B.chosen and B.chosen.itemID == 13856 and B.Next().kind == "load"
        and panel.buy.text == "불러오는 중…" and chatHas("다음 매물 열기: "), panel.buy.text)
    check("지금 살피는 매물 줄: 금색 테두리와 바탕", rowOf(13856, 51).outline:IsShown() and rowOf(13856, 51).cur:IsShown()
        and not rowOf(13856, 51).mark:IsShown() and not rowOf(7944).outline:IsShown())
    local pending = ns.Queue.Pending()
    press()
    check("불러오는 중에 또 눌러도 검색을 더 보내지 않고 사지도 않음", pending == 1 and ns.Queue.Pending() == 1
        and #AH.bids == bids0)

    -- 목록이 오면: 상한 이하 중 가장 싼 것을 산다고 보여 준다(값·이익·상한 이하 개수).
    AH.items[13856] = {
        { auctionID = 101, buyoutAmount = 8800, quantity = 1, itemLink = linkOf(13856) },
        { auctionID = 102, buyoutAmount = 9000, quantity = 1, itemLink = linkOf(13856) },
        { auctionID = 103, buyoutAmount = 13000, quantity = 1, itemLink = linkOf(13856) },   -- 상한(≈1.20g) 초과
    }
    fire("ITEM_SEARCH_RESULTS_UPDATED", k51)
    runTimers()
    nx = B.Next()
    check("목록이 오면 [구매 값]과 '다음 구매' 줄", nx.kind == "buy" and nx.plan.auctionID == 101 and nx.plan.count == 2
        and panel.buy.text == "구매 " .. ns.Gold(8800)
        and panel.target.text == string.format("다음 구매: %s %s · %s %s · 살 경매 2건", ns.ItemKeyName(k51),
            ns.Gold(8800), ns.Disenchant.SalvagerTag(12) .. "수거기", ns.Gold(nx.plan.ev.value - 8800, true)),
        panel.target.text)

    -- 목록에서 상한을 넘는 매물(이익 1위)을 고르면 그 매물이 지금 자리가 된다. 직접 고른 매물이라 구매 기준과 상관없이
    -- 이익이 남는 경매(기준 열의 기대값보다 싼 경매)를 산다. 기준을 넘는 값이라는 것도 적는다.
    -- (v0.6.7 까지는 사지 않고 그 아래 매물을 열려고 해서, 수거기 열로 이익이 남아도 살 수 없었다.)
    AH.items[7944] = {
        { auctionID = 301, buyoutAmount = 38500, quantity = 1, itemLink = linkOf(7944) },
        { auctionID = 302, buyoutAmount = 39000, quantity = 1, itemLink = linkOf(7944) },
    }
    ns.Panel.Select(dealOf(7944))
    fire("ITEM_SEARCH_RESULTS_UPDATED", k7944)
    runTimers()
    local cap7944 = dealOf(7944).ev.cap
    nx = B.Next()
    local salvLabel = ns.Disenchant.SalvagerTag(12) .. "수거기"
    -- 상한은 실버 아래를 버려 보인다(3g 72s 67c → 3.72g): 반올림하면 상한 이하처럼 보였다(v0.6.10).
    check("상한을 넘는 매물도 직접 고르면 이익이 남는 경매를 삼(기준을 넘는다고 적음)", nx.kind == "buy" and nx.pinned
        and nx.plan.auctionID == 301 and nx.plan.count == 2 and cap7944 < 38500 and B.cursor.ks == "7944:48:0"
        and panel.buy.text == "구매 " .. ns.Gold(38500) and ns.GoldDown(cap7944) == "3.72g"
        and panel.target.text == string.format("직접 고른 매물: %s %s · %s %s · 살 경매 2건\n"
            .. "|cffffd100기준 밖(상한 %s, 수거기 기대값의 85%%)이지만 직접 고른 매물이라 구매|r", ns.ItemKeyName(k7944),
            ns.Gold(38500), salvLabel, ns.Gold(nx.plan.ev.value - 38500, true), ns.GoldDown(cap7944)), panel.target.text)
    check("고른 매물로 금색 테두리가 옮겨 감(살 것이 있으니 다음에 열 매물 표시는 없음)", rowOf(7944).outline:IsShown()
        and not rowOf(13856, 51).outline:IsShown() and not rowOf(13856, 51).mark:IsShown())
    check("목록의 가격 색은 그대로 구매 기준(상한을 넘으면 흰색)", not B.Buyable(dealOf(7944))
        and rowOf(7944).cols[2].color[1] == 1 and rowOf(7944).cols[2].color[2] == 1)

    -- [구매 기준] 창: 상한(기대값의 n%) · 최소 이익 · 한 개 최대 가격. 셋 다 맞아야 버튼으로 산다.
    GameTooltip.lines = {}
    panel.rulesBtn.scripts.OnEnter(panel.rulesBtn)
    local rulesTip = table.concat(GameTooltip.lines, "\n")
    check("[구매 기준] 툴팁: 지금 기준(어느 열 기준인지도)", rulesTip:find(string.format(
        "상한 기대값의 85%% · 최소 이익 %s · 한 개 최대 %s · 수거기 열 기준", ns.Gold(0), ns.Gold(100000)), 1, true) ~= nil,
        rulesTip)
    panel.rulesBtn.scripts.OnClick(panel.rulesBtn)
    local rules = ns.Panel.rules
    check("누르면 구매 기준 창(지금 값)", rules ~= nil and rules:IsShown() and rules.cap.value.text == "85%"
        and rules.profit.value.text == ns.Gold(0) and rules.price.value.text == ns.Gold(100000))
    check("구매 기준 창은 패널보다 한 층 위(DIALOG: 매물 줄 뒤로 숨지 않음, v0.6.13)",
        rules:GetFrameStrata() == "DIALOG" and panel:GetFrameStrata() ~= "DIALOG")
    check("예시 상한과 기준에 맞는 매물 수", rules.example.text == string.format(
        "예) 기대값 %s면 %s 이하 · %s면 %s 이하 · %s면 %s 이하에 삼", ns.Gold(10000), ns.Gold(8500),
        ns.Gold(40000), ns.Gold(34000), ns.Gold(150000), ns.Gold(100000))
        and rules.count.text == "지금 목록: 이득 매물 6개 · 기준 안 2개(초록 가격)",
        rules.example.text .. " / " .. rules.count.text)
    -- 상한 비율과 최소 이익은 기준 열의 기대값으로 센다: 칸 이름에 그 열을 적는다. 기준 밖 매물이 어느 조건에
    -- 걸렸는지도 적는다(버튼이 왜 그 매물들을 건너뛰는지).
    check("칸 이름에 기준 열(수거기), 기준 밖 매물이 걸린 조건", rules.cap.label.text == "상한: 수거기 기대값의"
        and rules.profit.label.text == "최소 수거기 이익" and rules.price.label.text == "한 개 최대 가격"
        and rules.blocked.text == "기준 밖 매물이 걸린 조건: 상한 비율 4개", rules.blocked.text)

    -- 창 맨 위(v0.6.25): 찾을 장비 세 줄(종류 · 템렙 범위 · 기준 밖 매물 숨기기). 0.6.24 의 창은 그만큼 아래로.
    local function y(f)                       -- 첫 SetPoint 의 y: ("TOPLEFT", x, y) 또는 ("TOPRIGHT", rel, "TOPRIGHT", x, y)
        local p = rawget(f, "points")[1]
        if type(p[2]) == "number" then return p[3] end
        return p[5]
    end
    check("맨 위 세 줄: 종류(방어구·무기 켬) · 템렙 1 ~ 제한 없음 · 기준 밖 숨기기(끔), 그 아래 안내 글",
        rules.classLabel.text == "종류" and rules.class.armor.label.text == "방어구"
        and rules.class.weapon.label.text == "무기" and rules.class.armor.checked and rules.class.weapon.checked
        and rules.levelLabel.text == "템렙" and rules.minLevel.value.text == "1" and rules.levelTo.text == "~"
        and rules.maxLevel.value.text == "제한 없음" and rules.hide.label.text == "기준 밖 매물 숨기기"
        and not rules.hide.checked and y(rules.classLabel) > y(rules.maxLevel) and y(rules.maxLevel) > y(rules.hide)
        and y(rules.hide) > y(rules.intro) and rules.height == 300 + ns.Panel.RULES_FIND_H,
        table.concat({ tostring(rules.minLevel.value.text), tostring(rules.maxLevel.value.text),
            tostring(y(rules.classLabel)), tostring(y(rules.maxLevel)), tostring(y(rules.hide)), tostring(y(rules.intro)),
            tostring(rules.height) }, " "))
    -- 템렙 칸: [+]·휠 1씩, Shift 5씩(다른 칸과 같다). 위 끝은 100 다음이 제한 없음. 한쪽을 넘기면 다른 쪽이 따라간다.
    rules.minLevel.plus.scripts.OnClick(rules.minLevel.plus)
    rules.minLevel.scripts.OnMouseWheel(rules.minLevel, 1)
    MOD.shift = true
    rules.minLevel.plus.scripts.OnClick(rules.minLevel.plus)
    MOD.shift = false
    rules.maxLevel.minus.scripts.OnClick(rules.maxLevel.minus)
    runTimers()
    check("아래 끝 [+]·휠·Shift+[+] → 8, 위 끝 제한 없음에서 [-] → 100", ns.db.ahMinItemLevel == 8
        and ns.db.ahMaxItemLevel == 100 and rules.minLevel.value.text == "8" and rules.maxLevel.value.text == "100"
        and B.RulesText():find("\n템렙 8~100$") ~= nil, B.RulesText())
    ns.db.ahMaxItemLevel = 9
    rules.maxLevel.minus.scripts.OnClick(rules.maxLevel.minus)
    rules.maxLevel.minus.scripts.OnClick(rules.maxLevel.minus)
    runTimers()
    check("위 끝을 아래 끝 밑으로 → 아래 끝도 따라 내려감(7 ~ 7)", ns.db.ahMaxItemLevel == 7 and ns.db.ahMinItemLevel == 7
        and rules.minLevel.value.text == "7" and rules.maxLevel.value.text == "7" and #ns.Panel.Deals() == 0)
    rules.minLevel.plus.scripts.OnClick(rules.minLevel.plus)
    runTimers()
    check("아래 끝을 위 끝 위로 → 위 끝도 따라 올라감(8 ~ 8)", ns.db.ahMinItemLevel == 8 and ns.db.ahMaxItemLevel == 8
        and rules.maxLevel.value.text == "8")
    ns.db.ahMinItemLevel, ns.db.ahMaxItemLevel = 1, 100
    rules.maxLevel.plus.scripts.OnClick(rules.maxLevel.plus)
    runTimers()
    check("위 끝 100에서 [+] → 제한 없음(0), 목록 6개로", ns.db.ahMaxItemLevel == 0 and rules.maxLevel.value.text == "제한 없음"
        and #ns.Panel.Deals() == 6 and B.FindText() == nil)
    -- 종류 칸: 끄면 그 종류 매물이 바로 빠진다(지금 살피는 7944 도 무기라 빠짐).
    rules.class.weapon:SetChecked(false)
    rules.class.weapon.scripts.OnClick(rules.class.weapon)
    runTimers()
    check("무기 칸을 끄면 무기 매물 빠짐, 요약에 '방어구만'", ns.db.ahClass.weapon == false and dealOf(7944) == nil
        and #ns.Panel.Deals() == 4 and B.RulesText():find("\n방어구만$") ~= nil)
    rules.class.weapon:SetChecked(true)
    rules.class.weapon.scripts.OnClick(rules.class.weapon)
    runTimers()
    -- 기준 밖 매물 숨기기: 목록엔 기준 안(초록) 매물만. 지금 살피는 매물(7944, 기준 밖)은 둔다. 제목과 이 창의 개수는
    -- 숨긴 매물까지 세고 숨긴 수를 적는다.
    rules.hide:SetChecked(true)
    rules.hide.scripts.OnClick(rules.hide)
    runTimers()
    local shown = ns.Panel.Deals()
    local whiteShown = 0
    for _, d in ipairs(shown) do if not B.Buyable(d) then whiteShown = whiteShown + 1 end end
    check("숨기기 켬: 초록 2개 + 지금 매물(7944)만 보임, 제목·창에 숨긴 3개", ns.db.hideOverCap == true and #shown == 3
        and #shown.all == 6 and whiteShown == 1 and dealOf(7944) ~= nil and dealOf(15325) == nil
        and rowOf(15325) == nil and rowOf(7944) ~= nil
        and panel.dealsTitle.text:find("^이득 매물 6개%(상한 이하 2%) · .* · 기준 밖 3개 숨김$") ~= nil
        and rules.count.text == "지금 목록: 이득 매물 6개 · 기준 안 2개(초록 가격) · 기준 밖 3개 숨김"
        and rules.blocked.text == "기준 밖 매물이 걸린 조건: 상한 비율 4개" and B.RulesText():find("\n기준 밖 숨김$") ~= nil,
        panel.dealsTitle.text .. " / " .. rules.count.text)
    check("숨겨도 지금 매물은 그대로 삼(직접 고른 매물)", B.Next().kind == "buy" and B.Next().plan.auctionID == 301)
    rules.hide:SetChecked(false)
    rules.hide.scripts.OnClick(rules.hide)
    runTimers()
    check("숨기기 끔: 다시 6개", ns.db.hideOverCap == false and #ns.Panel.Deals() == 6 and rowOf(15325) ~= nil
        and rules.count.text == "지금 목록: 이득 매물 6개 · 기준 안 2개(초록 가격)")
    ns.Valuation.SetSalvager(false)
    runTimers()
    check("수거기 보너스를 끄면 칸 이름도 이익 열", rules.cap.label.text == "상한: 기대값의"
        and rules.profit.label.text == "최소 이익" and ns.Buy.RulesText():find(" · 이익 열 기준$") ~= nil
        and not rules.salv.checked)
    ns.Valuation.SetSalvager(true)
    runTimers()
    MOD.shift = true
    rules.cap.plus.scripts.OnClick(rules.cap.plus)         -- Shift: 5%씩
    MOD.shift = false
    runTimers()
    nx = B.Next()
    check("상한 Shift+[+] → 90%: 고른 매물도 기준 안(기준을 넘는다는 줄이 없어짐)", ns.db.capRatio == 0.90
        and rules.cap.value.text == "90%" and B.Buyable(dealOf(7944)) and nx.kind == "buy" and nx.plan.auctionID == 301
        and panel.buy.text == "구매 " .. ns.Gold(38500) and panel.target.text:find("기준 밖(상한", 1, true) == nil
        and rules.count.text == "지금 목록: 이득 매물 6개 · 기준 안 4개(초록 가격)", rules.count.text)
    rules.cap.scripts.OnMouseWheel(rules.cap, -1)           -- 89%
    MOD.shift = true
    rules.cap.minus.scripts.OnClick(rules.cap.minus)       -- 84%
    MOD.shift = false
    rules.cap.plus.scripts.OnClick(rules.cap.plus)         -- 85%
    runTimers()
    check("휠 · Shift+[-] · [+] → 85%: 다시 기준 밖(직접 고른 매물이라 그래도 삼)", ns.db.capRatio == 0.85
        and rules.cap.value.text == "85%" and not B.Buyable(dealOf(7944)) and B.Next().kind == "buy"
        and panel.target.text:find("기준 밖(상한", 1, true) ~= nil)
    ns.db.capRatio = 0.98
    MOD.shift = true
    rules.cap.plus.scripts.OnClick(rules.cap.plus)
    MOD.shift = false
    check("상한은 100%까지", ns.db.capRatio == 1 and rules.cap.value.text == "100%")
    for _ = 1, 5 do rules.profit.plus.scripts.OnClick(rules.profit.plus) end   -- 0.05g씩
    runTimers()
    local d99 = dealOf(99001)
    check("최소 이익 [+] 5번 → 0.25g: 이익이 그보다 적으면 기준 밖(이유: 최소 이익)", ns.db.minProfit == 2500
        and rules.profit.value.text == ns.Gold(2500) and d99.ev.capBy == "profit" and d99.ev.cap == d99.ev.value - 2500
        and not B.Buyable(d99) and B.CapWhy(d99.ev) == "수거기 이익 " .. ns.Gold(2500) .. " 이상"
        and rules.blocked.text == "기준 밖 매물이 걸린 조건: 최소 이익 3개", rules.blocked.text)
    ns.db.maxPrice = 30000
    ns.Fire("DF_PRICES")
    runTimers()
    local d79 = dealOf(7944)
    check("한 개 최대 3g: 더 비싼 매물은 기준 밖(이유: 한 개 최대)", d79.ev.cap == 30000 and d79.ev.capBy == "max"
        and B.CapWhy(d79.ev) == "한 개 최대 " .. ns.Gold(30000) and rules.price.value.text == ns.Gold(30000)
        and rules.blocked.text == "기준 밖 매물이 걸린 조건: 최소 이익 3개 · 한 개 최대 2개", rules.blocked.text)
    ns.db.maxPrice = 5000000
    rules.price.plus.scripts.OnClick(rules.price.plus)
    check("한 개 최대 500g 다음은 제한 없음(0)", ns.db.maxPrice == 0 and rules.price.value.text == "제한 없음")
    rules.price.minus.scripts.OnClick(rules.price.minus)
    check("제한 없음에서 [-] → 500g", ns.db.maxPrice == 5000000 and rules.price.value.text == ns.Gold(5000000))
    ns.db.ahMinItemLevel = 2                  -- [기본값]은 아래 세 기준만: 맨 위 찾을 장비는 그대로(아래에서 확인)
    rules.defaults.scripts.OnClick(rules.defaults)
    runTimers()
    -- 7944 는 상한 90% 면 기준 안이다(위 'Shift+[+] → 90%'와 같다). 아래에서 85% 로 되돌리면 다시 기준 밖.
    check("[기본값] → 90% · 0.5g · 10g(v0.6.16)", ns.db.capRatio == 0.90 and ns.db.minProfit == 5000
        and ns.db.maxPrice == 100000 and rules.cap.value.text == "90%" and rules.profit.value.text == ns.Gold(5000)
        and rules.price.value.text == ns.Gold(100000) and B.Buyable(dealOf(7944)),
        table.concat({ tostring(ns.db.capRatio), tostring(ns.db.minProfit), tostring(rules.cap.value.text),
            tostring(rules.profit.value.text), tostring(B.Buyable(dealOf(7944))) }, " "))
    check("[기본값]은 찾을 장비(템렙 범위 등)는 그대로 둠", ns.db.ahMinItemLevel == 2 and rules.minLevel.value.text == "2")
    ns.db.ahMinItemLevel = 1
    ns.Fire("DF_DEALS")
    runTimers()
    panel.rulesBtn.scripts.OnClick(panel.rulesBtn)
    check("[구매 기준]을 다시 누르면 닫힘", not rules:IsShown())
    ns.RunCommand("기준")
    check("/df 기준(rules): 경매장에서는 구매 기준 창도 엶", rules:IsShown()
        and chatHas(string.format("상한 기대값의 90%% · 최소 이익 %s · 한 개 최대 %s", ns.Gold(5000), ns.Gold(100000))))
    -- 아래 테스트는 0.6.15 까지의 기본값(85% · 0)으로 쓰였다: 되돌린다.
    ns.db.capRatio, ns.db.minProfit = 0.85, 0
    ns.Fire("DF_PRICES")                                -- 매물의 상한을 다시 셈([기본값]·[+]·[-]와 같다)
    runTimers()
    check("85% · 0 으로 되돌리면 7944 는 다시 기준 밖", not B.Buyable(dealOf(7944)))
    fire("AUCTION_HOUSE_SHOW")
    runTimers()
    check("경매장을 다시 열면 구매 기준 창은 닫힌 채로", not rules:IsShown())

    -- 경매장을 다시 열면 직접 고른 표시는 지운다: 7944 는 이제 기준대로 보고(상한을 넘어 사지 않음), 누르면 지금
    -- 자리(7944) 아래의 다음 매물(13856:51)을 연다. 받아 둔 목록이 있으면 바로 살 수 있다.
    check("경매장을 다시 열면 직접 고른 표시를 지움", B.pinned == nil and not B.Next().pinned
        and B.Next().kind == "open")
    -- 7944 바로 아래 줄(13856:51)이 초록이라 건너뛰는 매물이 없다: 건너뛴 수를 적지 않는다.
    ns.Panel.RefreshBuy()
    check("바로 아래 줄을 열면 건너뛴 수를 적지 않음", B.Next().deal.ks == "13856:51:0" and B.Next().skipped == 0
        and B.SkippedText(0) == "" and panel.target.text:find("\n누르면 다음 매물 열기: " .. ns.ItemKeyName(k51), 1, true)
        and panel.target.text:find("건너뜀", 1, true) == nil, panel.target.text)
    press()
    check("다음 매물을 열면 받아 둔 목록으로 바로 살 준비", B.chosen.itemID == 13856 and B.Next().kind == "buy"
        and ns.Queue.Pending() == 1)
    local function order()
        local t = {}
        for _, d in ipairs(ns.Panel.Deals()) do t[#t + 1] = d.ks end
        return table.concat(t, ",")
    end
    local order0 = order()
    fire("ITEM_SEARCH_RESULTS_UPDATED", k51)
    runTimers()
    -- 한 번에 1건. 산 뒤에도 그 아이템에 상한 이하 경매가 남으면 그대로 그 아이템을 산다.
    press()
    check("1건 구매", #AH.bids == bids0 + 1 and AH.bids[#AH.bids].id == 101 and AH.bids[#AH.bids].amount == 8800)
    fire("AUCTION_HOUSE_PURCHASE_COMPLETED", 101)
    runTimers()
    nx = B.Next()
    -- 사는 동안은 연 때의 값(0.88g)으로 자리를 지킨다: 값이 올라도 맨 위 그대로(금색 테두리가 오가지 않게).
    check("상한 이하 경매가 남으면 그 아이템에 머묾(사는 동안 목록 자리도 그대로)", nx.kind == "buy"
        and nx.plan.auctionID == 102 and nx.plan.count == 1 and B.chosen.itemID == 13856 and dealOf(13856, 51) ~= nil
        and dealOf(13856, 51).price == 9000 and order() == order0, order())
    press()
    fire("AUCTION_HOUSE_PURCHASE_COMPLETED", 102)
    runTimers()
    -- 다음 초록 매물은 99001 이고, 그 사이의 15325(기준 밖)는 건너뛴다고 함께 알린다.
    check("그 아이템을 다 샀으면 그 아래의 다음 매물을 알아서 엶(그만 사는 이유: 남은 경매가 상한을 넘음)",
        #AH.bids == bids0 + 2 and B.chosen.itemID == 99001
        and chatHas("이 아이템 구매 끝 · " .. ns.ItemKeyName(k51) .. ": 최저 " .. ns.Gold(13000)
            .. " > 상한 ") and chatHas(" · 다음 매물: " .. ns.ItemKeyName(k99) .. " " .. ns.Gold(5000)
            .. " (그 사이 기준 밖 1개는 건너뜀)"))
    -- 다음 매물(99001)로 넘어가면, 다 산 매물은 지금 값(1.30g)으로 다시 줄 선다: 이익 1위 다음 자리에서 아래로
    -- 내려간다(v0.6.10. v0.6.6~0.6.9 는 처음 본 값으로 줄 세워서 그 자리에 남았다).
    check("다 산 매물은 다음 매물로 넘어가면 지금 이익 자리로 내려감", order0 == "7944:48:0,13856:51:0,15325:60:0,"
        .. "99001:45:0,13856:52:0,16685:58:0" and order() == "7944:48:0,15325:60:0,99001:45:0,13856:52:0,13856:51:0,"
        .. "16685:58:0" and dealOf(13856, 51).price == 13000
        and dealOf(13856, 51).rank == dealOf(13856, 51).profit, order0 .. " → " .. order())
    check("버튼으로 산 것의 구매가", #ns.db.bought == 2 and ns.db.bought[1].price == 8800
        and ns.db.bought[2].price == 9000 and ns.db.bought[2].name == "룬매듭 허리띠")

    -- 클라이언트 자료에 없는 아이템(99001)도 목록과 같은 값(검색 조건의 등급·종류)으로 산다. 내 경매는 뺀다.
    local link99 = "|cff1eff00|Hitem:99001::::|h[포에버 장비]|h|r"
    AH.items[99001] = {
        { auctionID = 202, buyoutAmount = 4700, quantity = 1, itemLink = link99, containsOwnerItem = true },
        { auctionID = 201, buyoutAmount = 4800, quantity = 1, itemLink = link99 },
    }
    fire("ITEM_SEARCH_RESULTS_UPDATED", k99)
    runTimers()
    nx = B.Next()
    check("자료에 없는 아이템도 목록과 같은 값으로 삼(내 경매 빼고)", nx.kind == "buy" and nx.plan.auctionID == 201, nx.kind)

    -- [넘기기]: 버튼이 "구매 0.48g"이어도 사지 않고, 지금 자리 바로 아래 줄의 매물을 연다(기준 밖이어도).
    -- 넘겨서 연 매물은 직접 고른 매물이라 이익이 남는 경매를 산다. 구매 버튼 오른쪽 클릭도 같다.
    -- (목록: 7944 · 15325 · 99001(지금, 초록) · 13856:52 · 13856:51(다 삼) · 16685)
    -- [다음 매물 구매]에는 툴팁이 없다: 버튼 오른쪽 위로 뜨는 툴팁이 패널 목록의 가격·이익 열을 가렸다(v0.6.10).
    check("[다음 매물 구매]에는 툴팁이 없음(패널 목록을 가리지 않게)", panel.buy.scripts.OnEnter == nil
        and panel.buy.scripts.OnLeave == nil)
    local nb = #AH.bids
    panel.buy.scripts.OnClick(panel.buy, "RightButton")
    fire("ITEM_SEARCH_RESULTS_UPDATED", k52)
    runTimers()
    check("구매 버튼 오른쪽 클릭 = [넘기기]: 사지 않고 바로 아래 줄을 엶(기준 밖이어도)", #AH.bids == nb
        and B.chosen.itemID == 13856 and B.chosen.itemLevel == 52 and B.cursor.ks == "13856:52:0"
        and B.pinned == "13856:52:0" and chatHas("넘김 · 다음 매물: " .. ns.ItemKeyName(k52)))
    nx = B.Next()
    local cap52 = dealOf(13856, 52).ev.cap
    -- 넘길 때 목록에는 1.20g(스캔했을 때 값)였는데 남은 경매는 1.30g: 처음 값보다 5% 넘게 비싸서 사지 않고 이유를
    -- 보인다(v0.6.9). 목록의 값은 받은 경매 목록대로 1.30g 가 되어, 다시 고르면 그 값에 산다.
    -- (v0.6.8 까지는 직접 고른 매물이면 기대값 바로 아래까지 버튼으로 샀다.)
    check("넘긴 매물도 넘길 때 본 값보다 5% 넘게 비싼 경매는 사지 않고 이유를 보임", nx.kind ~= "buy" and nx.pinned
        and nx.info and nx.info.base == 12000 and nx.info.cheapest == 13000 and cap52 < 13000
        and dealOf(13856, 52).price == 13000 and panel.buy.text ~= "구매 " .. ns.Gold(13000)
        and panel.target.text:find(string.format("%s: 최저 %s, 처음 %s보다 5%% 넘게 비쌈 · 사려면 목록에서 클릭", ns.ItemKeyName(k52), ns.Gold(13000), ns.Gold(12000)), 1, true) == 1, panel.target.text)
    ns.Panel.Select(dealOf(99001))
    fire("ITEM_SEARCH_RESULTS_UPDATED", k99)
    runTimers()
    nx = B.Next()
    check("목록에서 누르면 그 매물로 돌아와 다시 삼", B.chosen.itemID == 99001 and nx.kind == "buy"
        and nx.plan.auctionID == 201)

    -- 산 다음 응답을 기다리는 사이에 넘겼으면, 응답이 와도 넘긴 매물에 그대로 있다.
    -- ([넘기기]는 목록에서 바로 아래 줄: 포에버 장비 아래는 13856:51. 13856:52 도 지금 값이 1.30g 라 이익이 같아져
    -- 키 순으로 13856:51 이 먼저다.) 넘겨서 연 13856:51 의 처음 값은 1.30g 이고, 그 5% 안인 경매 둘을 둔다.
    press()
    check("1건 구매(포에버 장비)", #AH.bids == nb + 1 and AH.bids[#AH.bids].id == 201)
    AH.byKey["13856:51:0"] = {
        { auctionID = 103, buyoutAmount = 13000, quantity = 1, itemLink = linkOf(13856) },
        { auctionID = 104, buyoutAmount = 13300, quantity = 1, itemLink = linkOf(13856) },
    }
    panel.skip.scripts.OnClick(panel.skip)
    local lines0 = #DEFAULT_CHAT_FRAME.lines
    fire("ITEM_SEARCH_RESULTS_UPDATED", k51)
    fire("AUCTION_HOUSE_PURCHASE_COMPLETED", 201)
    runTimers()
    local moved = false
    for i = lines0 + 1, #DEFAULT_CHAT_FRAME.lines do
        if DEFAULT_CHAT_FRAME.lines[i]:find("다음 매물을 엽니다", 1, true) then moved = true end
    end
    check("산 뒤라도 그 사이 [넘기기]로 옮긴 매물(바로 아래 줄)에 그대로 머묾", B.chosen.itemID == 13856
        and B.chosen.itemLevel == 51 and B.cursor.ks == "13856:51:0" and B.pinned == "13856:51:0" and not moved)

    -- 넘겨서 연 매물(직접 고른 매물)은 상한을 넘어도 누르면 산다(처음 값의 5% 안에서).
    fire("ITEM_SEARCH_RESULTS_UPDATED", k99)      -- 산 경매가 빠진 결과(남은 건 내 경매뿐) → 목록에서 빠짐
    runTimers()
    press()
    local cap51 = dealOf(13856, 51).ev.cap
    check("직접 고른 매물은 상한을 넘어도 이익이 남으면 삼", #AH.bids == nb + 2 and AH.bids[#AH.bids].id == 103
        and AH.bids[#AH.bids].amount == 13000 and AH.bids[#AH.bids].amount > cap51)
    fire("AUCTION_HOUSE_PURCHASE_COMPLETED", 103)
    runTimers()
    press()
    check("남은 경매도 처음 값의 5% 안이라 이어서 삼", #AH.bids == nb + 3 and AH.bids[#AH.bids].id == 104)
    fire("AUCTION_HOUSE_PURCHASE_COMPLETED", 104)
    fire("ITEM_SEARCH_RESULTS_UPDATED", k51)
    runTimers()

    -- 기준에 맞는 매물이 더 없으면 [다음 매물 보기]: 아래 매물을 열어 보기만 한다(사지 않음). 버튼이 잠기지 않는다.
    -- (다 산 13856:51 은 목록에서 빠졌고, 자리는 13856:51 을 연 때의 줄 위치: 그 아래 첫 매물은 이익이 같고 키가 뒤인
    -- 13856:52)
    nx = B.Next()
    local d52 = dealOf(13856, 52)
    check("기준에 맞는 매물이 없으면 [다음 매물 보기](잠기지 않음)", dealOf(99001) == nil and dealOf(13856, 51) == nil
        and nx.kind == "browse" and nx.deal.ks == "13856:52:0" and panel.buy.text == "다음 매물 보기"
        and panel.target.text == string.format(
            "%s: 남은 경매 없음\n기준 안 매물 없음 · 누르면 다음 매물 보기만: %s %s",
            ns.ItemKeyName(k51), ns.ItemKeyName(d52.key), ns.Gold(d52.price)),
        panel.target.text)
    -- 보기만 할 매물의 경매 목록은 새로 받는다(앞서 받은 목록은 치우고 시간을 1초 보낸다).
    AH.items[13856] = nil
    advance(1)
    local n = #AH.bids
    press()
    ns.Panel.RefreshBuy()
    check("[다음 매물 보기]: 열어 보기만 하고 사지 않음(경매 목록을 받는 중), 직접 고른 매물이 아님", #AH.bids == n
        and B.chosen.itemID == 13856 and B.chosen.itemLevel == 52 and B.Next().kind == "load" and not B.Next().pinned
        and panel.buy.text == "불러오는 중…"
        and chatHas("다음 매물 보기(기준 밖이라 버튼으로는 안 삼, 사려면 목록에서 클릭): "))
    -- 직접 고른 매물이라도 손해 보는 값(기대값 이상)에는 사지 않는다: 이유는 "이익이 남지 않음".
    local d16 = dealOf(16685)
    do
        AH.byKey["16685:58:0"] = { { auctionID = 501, buyoutAmount = 30000, quantity = 1, itemLink = linkOf(16685) } }
        local plan, why, info = B.Plan(d16.key, true)
        local reason = B.Reason({ key = d16.key, info = info, pinned = true })
        check("직접 고른 매물도 기대값 이상이면 사지 않음(이유: 이익이 남지 않음)", plan == nil and why == "none"
            and info.cheapest == 30000 and info.ev.value < 30000 and reason == string.format(
                "%s: 최저 %s, 기대값 %s(이익 없음)", ns.ItemKeyName(d16.key), ns.Gold(30000), ns.Gold(info.ev.value)),
            reason)
        AH.byKey["16685:58:0"] = { { auctionID = 501, buyoutAmount = info.ev.value, quantity = 1, itemLink = linkOf(16685) } }
        check("기대값과 같은 값도 사지 않음(1동이라도 싸야 삼)", B.Plan(d16.key, true) == nil)
        AH.byKey["16685:58:0"][1].buyoutAmount = info.ev.value - 1
        check("기대값보다 1동 싸면 삼", B.Plan(d16.key, true) ~= nil and B.Plan(d16.key) == nil)
        AH.byKey["16685:58:0"] = nil
    end
    -- (목록: 7944 · 15325 · 13856:52(지금) · 16685, 모두 기준 밖)
    panel.skip.scripts.OnClick(panel.skip)
    check("경매 목록을 받는 중에도 넘길 수 있음(목록 끝 매물까지)", B.chosen.itemID == 16685
        and B.cursor.ks == "16685:58:0" and #AH.bids == n)
    panel.skip.scripts.OnClick(panel.skip)
    local d79 = dealOf(7944)
    check("목록 끝에서 [넘기기] → 맨 위로", B.chosen.itemID == 7944 and B.cursor.ks == "7944:48:0"
        and chatHas("목록 끝이라 맨 위로: " .. ns.ItemKeyName(d79.key)) and #AH.bids == n)

    -- 지금 자리보다 위에 기준에 맞는 매물이 있으면(스캔 중에 새로 생긴 더 좋은 매물 등) 알려 준다.
    -- 목록에서 누르면 그 매물이 새 자리가 된다(맨 아래 매물을 골라 본다).
    ns.db.capRatio = 1
    ns.Fire("DF_PRICES")
    runTimers()
    ns.Panel.Select(dealOf(16685))
    ns.Panel.RefreshBuy()
    nx = B.Next()
    -- (상한 100%: 모두 초록. 16685 위에 7944 · 15325 · 13856:52)
    check("자리 위의 기준에 맞는 매물 수를 알려 줌", nx.above == 3 and B.cursor.ks == "16685:58:0"
        and panel.target.text:find("위쪽에 기준 안 매물 3개 · 목록에서 누르면 거기서부터 삼", 1, true) ~= nil,
        panel.target.text)
    ns.db.capRatio = 0.85
    ns.Fire("DF_PRICES")
    runTimers()

    -- 이익 열 제목을 누르면 그 열이 기준이 된다(위의 '비전 수거기 보너스 포함' 칸과 같은 설정): 줄 순서·상한·버튼.
    -- 줄 순서: 기준 열의 지금 이익(지금 살피는 매물은 연 때의 값) 큰 순.
    local function sortedBy(salv)
        local prev
        for _, d in ipairs(ns.Panel.Deals()) do
            local value = salv and d.ev.salv or d.ev.plain
            local at = (B.cursor and B.cursor.ks == d.ks and B.cursor.price) or d.price
            if d.ev.value ~= value or d.rank ~= value - at then return false end
            if prev and d.rank > prev then return false end
            prev = d.rank
        end
        return true
    end
    local function below(ks)                     -- 지금 목록에서 이 매물 바로 아래 줄(끝이면 맨 위)
        local list = ns.Panel.Deals()
        for i, d in ipairs(list) do
            if d.ks == ks then return (list[i + 1] or list[1]).ks end
        end
    end
    local function tipOf(b)
        GameTooltip.lines = {}
        b.scripts.OnEnter(b)
        return table.concat(GameTooltip.lines, "\n")
    end
    local plainBtn, salvBtn = panel.headBtn[3], panel.headBtn[4]
    check("경매장 패널: 계산 기준 두 칸(가격 기준 버튼 오른쪽에 수거기 칸)", panel.method.text == "가격 기준: 하위 10%"
        and panel.salv.checked == true)
    check("기본: 수거기 열이 기준(제목 금색, 이익 열 제목은 회색)", ns.db.salvager == true and sortedBy(true)
        and panel.head.cols[4].color[1] == 1 and panel.head.cols[3].color[1] == 0.55
        and tipOf(salvBtn):find("기준 열:", 1, true) ~= nil
        and tipOf(plainBtn):find("클릭: 이 열을 기준으로", 1, true) ~= nil)
    -- 두 기준에서 순서가 갈리게 세 매물을 싸게 둔다. 수거기: 15325 > 7944 > 16685(희귀) > …,
    -- 수거기 없이: 16685 > 15325 > 7944(고급은 보너스가 빠져 내려가고, 13856 들은 손해라 빠짐).
    -- 15325 는 4.95g: 템렙 56 이상 결정이 2.5%가 되어(v0.6.15) 수거기 없는 기대값이 5.63g → 5.58g, 5.00g이면 7944 보다
    -- 이익이 작아 두 기준의 순서가 같아진다.
    local saved = {}
    for ks, price in pairs({ ["7944:48:0"] = 30000, ["15325:60:0"] = 49500, ["16685:58:0"] = 14000 }) do
        local row = GS.rows[ks]
        saved[ks] = row.r
        row.r = { itemKey = row.r.itemKey, minPrice = price, totalQuantity = row.r.totalQuantity }
    end
    GS.Dirty()
    ns.Panel.Select(dealOf(15325))
    check("수거기 기준: 15325 가 맨 위, [넘기기]는 바로 아래 줄(7944)", ns.Panel.Deals()[1].ks == "15325:60:0"
        and below("15325:60:0") == "7944:48:0" and B.SkipTarget().ks == "7944:48:0")
    plainBtn.scripts.OnClick(plainBtn)
    runTimers()
    check("이익 열 제목을 누르면 수거기 없이가 기준: 그 값으로 다시 줄 세움, 체크 칸도 꺼짐", ns.db.salvager == false
        and sortedBy(false) and #ns.Panel.Deals() == 3 and ns.Panel.Deals()[1].ks == "16685:58:0"
        and panel.salv.checked == false and panel.head.cols[3].color[1] == 1 and panel.head.cols[4].color[1] == 0.55
        and tipOf(plainBtn):find("기준 열:", 1, true) ~= nil)
    check("기준을 바꾸면 자리는 그 매물의 새 순서를 따름([넘기기]는 새 순서의 바로 아래 줄)", B.cursor.ks == "15325:60:0"
        and below("15325:60:0") == "7944:48:0" and B.SkipTarget().ks == "7944:48:0")
    salvBtn.scripts.OnClick(salvBtn)
    runTimers()
    check("수거기 열 제목을 누르면 다시 수거기가 기준", ns.db.salvager == true and sortedBy(true) and panel.salv.checked
        and ns.Panel.Deals()[1].ks == "15325:60:0" and B.SkipTarget().ks == "7944:48:0")

    -- 열 제목을 누르면 그 열 순서로, 다시 누르면 반대로(v0.6.13). 화살표(▼ 큰 것부터, ▲ 작은 것부터)가 순서를 정하는
    -- 열과 방향을 보인다. [넘기기]·[다음 매물 구매]도 보이는 순서를 따른다.
    -- 2026-12-13 "상단에 다 화살표 넣고 내림차순인지 오름차순인지… 가끔은 템렙으로도 보고싶거든"
    local function ordered(before)              -- 목록에서 뒤 줄이 앞 줄보다 before 로 앞서는 곳이 없는가
        local list = ns.Panel.Deals()
        for i = 2, #list do
            if before(list[i], list[i - 1]) then return false end
        end
        return #list >= 3
    end
    local function lastAt(fr) local pts = rawget(fr, "points") return pts and pts[#pts] or {} end
    local arrow, ilvlBtn, priceBtn, nameBtn = panel.sortArrow, panel.headBtn[1], panel.headBtn[2], panel.headBtn.name
    check("기본 순서: 기준 이익(수거기) 큰 순, 화살표 ▼ 는 수거기 열 글자 왼쪽", ns.DEFAULTS.dealSortBy == "profit"
        and ns.db.dealSortBy == "profit" and ns.db.dealSortDesc == true and arrow.text == "▼" and arrow.col == 4
        and lastAt(arrow)[1] == "RIGHT" and lastAt(arrow)[2] == panel.head.cols[4])
    local ilvlTip = tipOf(ilvlBtn)
    local ilvlTitle = GameTooltip.text
    check("템렙·가격·아이템 열 제목 툴팁: 누르면 그 열 순서, 다시 누르면 반대로", ilvlTitle == "템렙"
        and ilvlTip:find("클릭: 정렬 · 다시 클릭: 반대로", 1, true) ~= nil
        and tipOf(priceBtn):find("[다음 매물 구매]도 이 순서", 1, true) ~= nil and GameTooltip.text == "가격"
        and tipOf(nameBtn) ~= "" and GameTooltip.text == "아이템", ilvlTip)
    ilvlBtn.scripts.OnClick(ilvlBtn)
    runTimers()
    check("템렙 열 제목: 높은 템렙부터, 같으면 이익 큰 순(▼ 템렙 열)", ns.db.dealSortBy == "ilvl"
        and ns.db.dealSortDesc == true and ordered(function(a, b)
            if a.ilvl ~= b.ilvl then return a.ilvl > b.ilvl end
            return a.rank > b.rank
        end) and ns.Panel.Deals()[1].ilvl >= 60 and arrow.text == "▼" and arrow.col == 1 and ns.db.salvager == true)
    check("[넘기기]도 보이는 순서(자리 15325 의 바로 아래 줄)", B.SkipTarget().ks == below("15325:60:0"),
        B.SkipTarget().ks)
    ilvlBtn.scripts.OnClick(ilvlBtn)
    runTimers()
    check("다시 누르면 반대로: 낮은 템렙부터(▲)", ns.db.dealSortDesc == false
        and ordered(function(a, b) return a.ilvl < b.ilvl end) and arrow.text == "▲" and arrow.col == 1
        and B.SkipTarget().ks == below("15325:60:0"))
    priceBtn.scripts.OnClick(priceBtn)
    runTimers()
    check("가격 열 제목: 처음엔 싼 것부터(▲ 가격 열)", ns.db.dealSortBy == "price" and ns.db.dealSortDesc == false
        and ordered(function(a, b) return a.price < b.price end) and arrow.text == "▲" and arrow.col == 2)
    local function posOf(ks)
        for i, d in ipairs(ns.Panel.Deals()) do if d.ks == ks then return i end end
    end
    local pos15325, r15325 = posOf("15325:60:0"), GS.rows["15325:60:0"].r
    GS.rows["15325:60:0"].r = { itemKey = r15325.itemKey, minPrice = 5000, totalQuantity = r15325.totalQuantity }
    GS.Dirty()
    check("지금 살피는 매물은 연 때의 값으로 줄 섬(값이 바뀌어도 자리 그대로)", B.cursor.ks == "15325:60:0"
        and posOf("15325:60:0") == pos15325 and dealOf(15325).price == 5000, posOf("15325:60:0"))
    GS.rows["15325:60:0"].r = r15325
    GS.Dirty()
    priceBtn.scripts.OnClick(priceBtn)
    runTimers()
    check("다시 누르면 비싼 것부터(▼)", ns.db.dealSortDesc == true
        and ordered(function(a, b) return a.price > b.price end) and arrow.text == "▼")
    nameBtn.scripts.OnClick(nameBtn)
    runTimers()
    check("아이템 열 제목: 이름 가나다순(▲, 글자 오른쪽)", ns.db.dealSortBy == "name" and ns.db.dealSortDesc == false
        and ordered(function(a, b) return GS.SortName(a.key) < GS.SortName(b.key) end) and arrow.text == "▲"
        and arrow.col == "name" and lastAt(arrow)[1] == "LEFT" and lastAt(arrow)[2] == panel.head.name
        and B.SkipTarget().ks == below("15325:60:0"))
    local k16685 = dealOf(16685).key
    check("이름 순서는 색 코드를 빼고 본다(등급 색이 달라도 이름으로)", ns.ItemKeyName(k16685):find("|c", 1, true) == 1
        and GS.SortName(k16685):find("|", 1, true) == nil and GS.SortName(k16685) ~= "", GS.SortName(k16685))
    ns.db.dealSortBy, ns.db.dealSortDesc = "ilvl", true
    local lowProfit, highProfit = { ks = "1:50:0", ilvl = 50, rank = 100 }, { ks = "2:50:0", ilvl = 50, rank = 300 }
    check("같은 템렙이면 이익 큰 순(키 순이 아님)", GS.Before(highProfit, lowProfit) and not GS.Before(lowProfit, highProfit))
    ns.db.dealSortBy, ns.db.dealSortDesc = "name", false
    salvBtn.scripts.OnClick(salvBtn)
    runTimers()
    check("기준 이익 열(수거기)을 누르면 다시 이익 큰 순(기준은 그대로, ▼ 수거기 열)", ns.db.dealSortBy == "profit"
        and ns.db.dealSortDesc == true and ns.db.salvager == true and sortedBy(true) and arrow.col == 4
        and arrow.text == "▼")
    salvBtn.scripts.OnClick(salvBtn)
    runTimers()
    check("한 번 더 누르면 이익 작은 순(▲)", ns.db.dealSortDesc == false and ns.db.salvager == true
        and ordered(function(a, b) return a.rank < b.rank end) and arrow.text == "▲" and arrow.col == 4
        and tipOf(salvBtn):find("다시 클릭: 반대로", 1, true) ~= nil)
    plainBtn.scripts.OnClick(plainBtn)
    runTimers()
    check("기준이 아닌 이익 열을 누르면 그 열이 기준이 되고 큰 이익부터(▼ 이익 열)", ns.db.salvager == false
        and ns.db.dealSortBy == "profit" and ns.db.dealSortDesc == true and sortedBy(false) and arrow.col == 3
        and arrow.text == "▼" and lastAt(arrow)[2] == panel.head.cols[3])
    ilvlBtn.scripts.OnClick(ilvlBtn)
    panel.salv:SetChecked(true)                     -- 위의 수거기 칸으로 기준을 바꿈(게임은 누르면 칸이 먼저 바뀐다)
    panel.salv.scripts.OnClick(panel.salv)
    runTimers()
    check("기준 칸을 바꿔도 템렙 순서는 그대로", ns.db.salvager == true and ns.db.dealSortBy == "ilvl" and arrow.col == 1)
    salvBtn.scripts.OnClick(salvBtn)
    runTimers()
    check("수거기 열을 누르면 다시 기본(수거기 기준, 이익 큰 순)", ns.db.salvager == true and ns.db.dealSortBy == "profit"
        and ns.db.dealSortDesc == true and sortedBy(true) and ns.Panel.Deals()[1].ks == "15325:60:0")
    for ks, r in pairs(saved) do GS.rows[ks].r = r end
    ns.Fire("DF_DEALS")
    runTimers()
    GS.state = "browsing"
    fire("DF_SCAN")
    GS.state = "idle"
    fire("DF_SCAN")
    check("새 [스캔]을 시작하면 자리를 지움(새 목록의 맨 위부터)", B.cursor == nil)

    -- 매물 툴팁: 패널 왼쪽(경매장 창 위)에 띄운다. 매입 상한과 어느 기준인지, 버튼으로 사는 매물인지.
    GameTooltip.lines = {}
    rowOf(7944).scripts.OnEnter(rowOf(7944))
    local tip = table.concat(GameTooltip.lines, "\n")
    -- 툴팁 오른쪽 위를 줄 왼쪽 위(조금 더 왼쪽)에: 줄 왼쪽 아래에 고정하고 줄 높이(18)만큼 올린다. 왼쪽 계열 고정이라
    -- 게임도 비교 툴팁을 왼쪽에 붙인다.
    check("매물 툴팁은 패널 왼쪽에(패널 목록을 덮지 않게, 왼쪽 계열 고정)", GameTooltip.owner == rowOf(7944)
        and GameTooltip.anchor == "ANCHOR_BOTTOMLEFT" and GameTooltip.ofsX < -12 and GameTooltip.ofsY == 18,
        tostring(GameTooltip.anchor))
    -- 게임이 그래도 비교 툴팁(착용 중)을 오른쪽, 곧 패널 위에 붙이면 본 툴팁 왼쪽으로 옮긴다.
    local s1, s2 = newFrame("GameTooltip", "ShoppingTooltip1"), newFrame("GameTooltip", "ShoppingTooltip2")
    GameTooltip.shoppingTooltips = { s1, s2 }
    GameTooltip.left, GameTooltip.right, panel.left = 517, 830, 838
    s1.left, s1.right, s2.left, s2.right = 830, 1075, 1075, 1320
    local function lastPoint(f) local p = rawget(f, "points") return p and p[#p] end
    check("비교 툴팁이 패널을 덮으면 본 툴팁 왼쪽으로(둘째가 바로 옆, 첫째가 그 왼쪽)", ns.Panel.KeepCompareLeft()
        and lastPoint(s2)[1] == "TOPRIGHT" and lastPoint(s2)[2] == GameTooltip and lastPoint(s2)[3] == "TOPLEFT"
        and lastPoint(s1)[1] == "TOPRIGHT" and lastPoint(s1)[2] == s2 and lastPoint(s1)[3] == "TOPLEFT")
    s1.left, s1.right, s2.left, s2.right = 27, 272, 272, 517
    check("비교 툴팁이 이미 왼쪽이면 그대로", not ns.Panel.KeepCompareLeft())
    s2:Hide()
    s1.left, s1.right = 830, 1075
    check("비교 툴팁 하나: 본 툴팁 바로 왼쪽", ns.Panel.KeepCompareLeft() and lastPoint(s1)[2] == GameTooltip)
    s1.right = SECRET_NUM
    local okCmp, moved = pcall(ns.Panel.KeepCompareLeft)
    check("비교 툴팁 위치가 비밀값이면 옮기지 않음(셈하다 멈추지 않음)", okCmp and moved == false, moved)
    GameTooltip.owner = UIParent
    s1.left, s1.right = 830, 1075
    check("다른 툴팁의 비교 툴팁은 건드리지 않음", not ns.Panel.KeepCompareLeft())
    GameTooltip.shoppingTooltips, GameTooltip.left, GameTooltip.right, panel.left = nil, nil, nil, nil
    s1:Hide()
    _G.ShoppingTooltip1, _G.ShoppingTooltip2 = nil, nil
    check("매물 툴팁: 매입 상한과 기준, 버튼으로 사지 않는 이유",
        tip:find("매입 상한 | " .. ns.Money(cap7944) .. " (수거기 기대값의 85%)", 1, true) ~= nil
        and tip:find("기준 밖: 직접 누르면 이익 남는 경매만 삼", 1, true) ~= nil, tip)
    check("결과 확률은 아이템 툴팁의 DustFlip 줄에 있으니 다시 적지 않음",
        not tip:find(ns.Stats.OddsText(dealOf(7944).ev), 1, true))
    ns.db.tooltip.enabled = false
    GameTooltip.lines = {}
    rowOf(7944).scripts.OnEnter(rowOf(7944))
    check("툴팁 정보를 끄면 결과 확률을 매물 툴팁에 적음",
        table.concat(GameTooltip.lines, "\n"):find(ns.Stats.OddsText(dealOf(7944).ev), 1, true) ~= nil)
    ns.db.tooltip.enabled = true

    ns.Stats.OnPurchase = onPurchase
    ns.db.bought = bought0
    AH.items[7944], AH.items[13856], AH.items[99001] = items7944, nil, nil
    B.chosen, B.cursor, B.walked, B.follow = nil, nil, {}, nil
    ns.Queue.Clear()
    runTimers()
end

------------------------------------------------------------------ 10-4. 그 사이 팔린 매물: 따라가며 연 매물이 팔렸으면 다음 매물을 연다
-- 연 매물의 경매 목록이 왔는데 살 경매가 없으면(다른 사람이 먼저 샀거나, 남은 경매가 기준을 넘음) 다음 기준 이하
-- 매물을 알아서 연다(사지는 않음). 구매가 실패하면 그 아이템의 경매 목록을 다시 받아 본다. 연달아 넘기는 수에
-- 한도가 있고, 목록 끝(맨 위로 돌아가야 함)에서는 멈춘다. [넘기기]·기준을 넘는 매물 고르기는 따라가지 않는다.
do
    local B = ns.Buy
    local onPurchase, bought0 = ns.Stats.OnPurchase, ns.db.bought
    ns.Stats.OnPurchase = function() end
    ns.db.bought = {}
    local rows0, extra0, checked0, own0 = GS.rows, GS.extra, GS.checked, GS.ownBrowse
    local ev = ns.Valuation.EvaluateKnown(99001, 2, 4, 45)
    local keys, price = {}, {}
    GS.rows, GS.extra, GS.checked, GS.ownBrowse = {}, {}, {}, true
    for i = 1, 8 do                                  -- 모두 기준(기대값의 85%) 이하, 이익 큰 순 = 1 → 8
        keys[i] = { itemID = 99001, itemLevel = 45, itemSuffix = i }
        price[i] = math.floor(ev.value * (0.40 + 0.05 * i))
        GS.rows[GS.KeyString(keys[i])] = { r = { itemKey = keys[i], minPrice = price[i], totalQuantity = 1 },
            quality = 2, classID = 4 }
    end
    GS.Dirty()
    B.chosen, B.cursor, B.walked, B.follow = nil, nil, {}, nil
    local link = "|cff1eff00|Hitem:99001::::|h[포에버 장비]|h|r"
    local function ksOf(i) return GS.KeyString(keys[i]) end
    local function name(i) return ns.ItemKeyName(keys[i]) end
    local function auction(id, amount) return { auctionID = id, buyoutAmount = amount, quantity = 1, itemLink = link } end
    local function answer(i, list)                   -- i 번 매물의 경매 목록이 온다
        AH.byKey[ksOf(i)] = list
        fire("ITEM_SEARCH_RESULTS_UPDATED", keys[i])
        runTimers()
    end
    local function at(i) return B.chosen ~= nil and GS.KeyString(B.chosen) == ksOf(i) end
    local function listed(i)
        for _, d in ipairs(ns.Panel.Deals()) do if d.ks == ksOf(i) then return d end end
    end
    local function gone(i, why, nextI)
        local s = string.format("그 사이 팔렸거나 내려감 · %s: %s", name(i), why)
        if nextI then s = s .. string.format(" · 다음 매물: %s %s", name(nextI), ns.Gold(price[nextI])) end
        return s
    end
    local function press() panel.buy.scripts.OnClick(panel.buy) end
    local bids0 = #AH.bids

    local nx = B.Next()
    check("따라가기 시작: 1번을 열 차례", nx.kind == "open" and nx.deal.ks == ksOf(1))
    press()
    check("누르면 1번을 엶(그 사이 팔렸는지 볼 매물)", at(1) and B.follow ~= nil and B.follow.ks == ksOf(1))
    answer(1, {})
    check("경매가 없으면(그 사이 팔림) 다음 매물을 알아서 엶(사지 않음)", at(2) and #AH.bids == bids0
        and not listed(1) and chatHas(gone(1, "남은 경매 없음", 2)))
    answer(2, { auction(402, ev.value) })
    check("남은 경매가 기준을 넘어도(싼 것이 팔림) 다음 매물로", at(3) and B.follow.chain == 2
        and chatHas(gone(2, string.format("최저 %s > 상한 %s(수거기 기대값의 85%%)", ns.Gold(ev.value), ns.Gold(ev.cap)), 3)))
    answer(3, { auction(403, price[3]) })
    nx = B.Next()
    check("살 경매가 있으면 그 매물에 머묾", at(3) and nx.kind == "buy" and nx.plan.auctionID == 403)

    -- 구매 실패(그 사이 팔림): 그 아이템의 경매 목록을 다시 받아, 남은 것이 없으면 다음 매물로.
    press()
    check("1건 구매 요청", #AH.bids == bids0 + 1 and AH.bids[#AH.bids].id == 403)
    AH.lastSearch = nil
    fire("AUCTION_HOUSE_SHOW_ERROR", 4)
    runTimers()
    check("구매 실패 → 알리고, 그 아이템의 경매 목록을 다시 받음", chatHas("구매 실패(그 사이 팔림 또는 골드 부족)")
        and AH.lastSearch == 99001 and at(3) and next(ns.session.pending) == nil)
    answer(3, {})
    check("다시 받은 목록이 비었으면 다음 매물을 엶", at(4) and chatHas(gone(3, "남은 경매 없음", 4)))
    answer(4, { auction(404, price[4]), auction(405, price[4] + 10) })
    press()
    fire("AUCTION_HOUSE_SHOW_ERROR", 4)
    runTimers()
    answer(4, { auction(405, price[4] + 10) })
    nx = B.Next()
    check("다시 받은 목록에 살 경매가 남았으면 그 아이템에 머묾", at(4) and nx.kind == "buy" and nx.plan.auctionID == 405
        and #AH.bids == bids0 + 2)

    -- 목록에서 고른 매물(기준 이하)도 따라간다. 다음 매물이 목록 끝 너머(맨 위로 돌아감)면 멈추고 알린다.
    ns.Panel.Select(listed(8))
    check("기준 이하 매물을 고르면 그 사이 팔렸는지 봄", at(8) and B.follow ~= nil and B.follow.ks == ksOf(8))
    answer(8, {})
    nx = B.Next()
    check("목록 끝이면 알아서 맨 위로 가지 않고 멈춤(버튼은 위에서부터 다시)", at(8) and B.follow == nil
        and chatHas(gone(8, "남은 경매 없음")) and nx.kind == "open" and nx.wrapped and nx.deal.ks == ksOf(4)
        and panel.buy.text == "다음 매물 열기")

    -- 연달아 넘기는 수에 한도(여기서는 1개): 넘으면 멈추고 알린다. 다음 매물은 버튼으로.
    B.FOLLOW_MAX = 1
    press()
    answer(4, { auction(405, price[4] + 10) })
    press()
    check("4번 남은 경매 구매", #AH.bids == bids0 + 3 and AH.bids[#AH.bids].id == 405)
    fire("AUCTION_HOUSE_PURCHASE_COMPLETED", 405)
    runTimers()
    check("다 산 뒤 다음 매물(5번)을 엶", at(5) and B.follow ~= nil and B.follow.chain == 0)
    answer(5, {})
    check("팔린 5번 → 6번", at(6) and B.follow.chain == 1)
    answer(6, {})
    nx = B.Next()
    check("한도를 넘으면 멈추고 알림(누르면 계속)", at(6) and B.follow == nil
        and chatHas("2개 연속 이미 팔림") and nx.kind == "open" and not nx.wrapped
        and nx.deal.ks == ksOf(7))
    B.FOLLOW_MAX = 5

    -- [넘기기]로 연 매물은 따라가지 않는다(보려고 연 것).
    local said = 0
    for _, l in ipairs(DEFAULT_CHAT_FRAME.lines) do if l:find("그 사이 팔렸거나", 1, true) then said = said + 1 end end
    panel.skip.scripts.OnClick(panel.skip)
    answer(7, {})
    local said2 = 0
    for _, l in ipairs(DEFAULT_CHAT_FRAME.lines) do if l:find("그 사이 팔렸거나", 1, true) then said2 = said2 + 1 end end
    check("[넘기기]로 연 매물은 팔려도 그대로", at(7) and B.follow == nil and said2 == said and #AH.bids == bids0 + 3)

    ns.Stats.OnPurchase = onPurchase
    ns.db.bought = bought0
    GS.rows, GS.extra, GS.checked, GS.ownBrowse = rows0, extra0, checked0, own0
    GS.Dirty()
    AH.byKey = {}
    B.chosen, B.cursor, B.walked, B.follow, B.boughtKs = nil, nil, {}, nil, nil
    ns.Queue.Clear()
    runTimers()
end

------------------------------------------------------------------ 10-4b. 같은 아이템의 값 차이 · 실패한 경매 · 바쁠 때 · 다른 창의 찾아보기(v0.6.9)
-- v0.6.8 에서 겪은 것: 싼 경매를 사다 보면 같은 아이템의 비싼 경매도 버튼으로 사졌고, 구매 요청이 경매장에 닿지 않으면
-- 가장 싼 경매를 빼고 그다음 경매부터 샀다. 기본 창에서 무기·방어구를 검색할 때마다 매물이 사라졌다 나타나기를
-- 되풀이했다.
do
    local B, Q = ns.Buy, ns.Queue
    local onPurchase, bought0, browse0 = ns.Stats.OnPurchase, ns.db.bought, AH.browse
    ns.Stats.OnPurchase = function() end
    ns.db.bought = {}
    local rows0, extra0, checked0, own0 = GS.rows, GS.extra, GS.checked, GS.ownBrowse
    GS.rows, GS.extra, GS.checked, GS.ownBrowse = {}, {}, {}, true
    local ev = ns.Valuation.EvaluateKnown(99001, 2, 4, 45)
    local link = "|cff1eff00|Hitem:99001::::|h[포에버 장비]|h|r"
    local keys, ksOf, listPrice = {}, {}, {}
    for i = 1, 3 do                                  -- 모두 구매 기준(기대값의 85%) 이하, 이익 큰 순 = 1 → 3
        keys[i] = { itemID = 99001, itemLevel = 45, itemSuffix = 20 + i }
        ksOf[i] = GS.KeyString(keys[i])
        listPrice[i] = math.floor(ev.value * (0.35 + 0.1 * i))
        GS.rows[ksOf[i]] = { r = { itemKey = keys[i], minPrice = listPrice[i], totalQuantity = 1 }, quality = 2,
            classID = 4 }
    end
    GS.Dirty()
    B.chosen, B.cursor, B.walked, B.follow, B.boughtKs, B.base, B.pinned = nil, nil, {}, nil, nil, nil, nil
    local function auction(id, amount, own)
        return { auctionID = id, buyoutAmount = amount, quantity = 1, itemLink = link, containsOwnerItem = own }
    end
    local function answer(i, list)                   -- i 번 매물의 경매 목록이 온다
        AH.byKey[ksOf[i]] = list
        fire("ITEM_SEARCH_RESULTS_UPDATED", keys[i])
        runTimers()
    end
    local function at(i) return B.chosen ~= nil and GS.KeyString(B.chosen) == ksOf[i] end
    local function listed(i)
        for _, d in ipairs(ns.Panel.Deals()) do if d.ks == ksOf[i] then return d end end
    end
    local function press() panel.buy.scripts.OnClick(panel.buy) end
    local function lastBid() return AH.bids[#AH.bids] end
    local bids0 = #AH.bids

    -- 1) 처음 값: 연 매물은 목록에 보인 값보다 5% 넘게 비싼 경매를 사지 않는다. 1번은 목록 값의 경매와 그보다 3%
    --    비싼 경매(싼 것 둘), 20% 비싼 경매 둘(구매 기준 이하). 싼 둘만 사고 다음 매물로 넘어간다.
    local p1 = listPrice[1]
    local cheap2, dear = math.floor(p1 * 1.03), math.floor(p1 * 1.2)
    check("(준비) 비싼 경매도 구매 기준 이하", dear + 5 <= ev.cap)
    press()
    answer(1, { auction(601, p1), auction(602, cheap2), auction(603, dear), auction(604, dear + 5) })
    local nx = B.Next()
    check("처음 값(목록에 보인 값)의 5% 안의 경매만 살 경매로 셈", at(1) and B.BaseOf(keys[1]) == p1 and nx.kind == "buy"
        and nx.plan.auctionID == 601 and nx.plan.count == 2
        and panel.target.text:find("살 경매 2건", 1, true) ~= nil, panel.target.text)
    press()
    fire("AUCTION_HOUSE_PURCHASE_COMPLETED", 601)
    runTimers()
    nx = B.Next()
    check("다음은 3% 비싼 경매", at(1) and nx.kind == "buy" and nx.plan.auctionID == 602)
    press()
    fire("AUCTION_HOUSE_PURCHASE_COMPLETED", 602)
    runTimers()
    check("싼 경매를 다 사면 같은 아이템의 비싼 경매(기준 이하)는 사지 않고 다음 매물로, 이유를 알림",
        at(2) and #AH.bids == bids0 + 2 and chatHas(string.format(
            "이 아이템 구매 끝 · %s: 최저 %s, 처음 %s보다 5%% 넘게 비쌈", ns.ItemKeyName(keys[1]),
            ns.Gold(dear), ns.Gold(p1))))
    -- 다음 매물로 넘어갔으니 지금 값으로 다시 줄 선다(v0.6.10).
    check("그 매물은 목록에 남고 값은 남은 경매의 최저가(지금 값으로 줄 섬)", listed(1) ~= nil and listed(1).price == dear
        and listed(1).rank == ev.value - dear)
    -- 목록에서 다시 누르면 그때 보인 값이 처음 값: 이제 그 값에 산다.
    ns.Panel.Select(listed(1))
    runTimers()
    nx = B.Next()
    check("다시 누르면 지금 값(남은 최저가)에 삼", at(1) and B.BaseOf(keys[1]) == dear and nx.kind == "buy"
        and nx.plan.auctionID == 603 and nx.plan.count == 2)
    -- 더 싼 경매가 새로 올라와 먼저 사도 처음 값(목록에 보인 값)은 내려가지 않는다: 그 값의 경매도 이어서 산다.
    answer(1, { auction(605, p1), auction(603, dear), auction(604, dear + 5) })
    press()
    fire("AUCTION_HOUSE_PURCHASE_COMPLETED", 605)
    runTimers()
    nx = B.Next()
    check("더 싼 경매를 먼저 사도 처음 값은 그대로(목록에 보인 값의 경매도 이어서 삼)", lastBid().id == 605 and at(1)
        and B.BaseOf(keys[1]) == dear and nx.kind == "buy" and nx.plan.auctionID == 603)

    -- 2) 기본 창에서 직접 연 아이템(목록에서 열지 않음)은 처음 산 값이 처음 값이다.
    B.chosen, B.base, B.pinned = keys[3], nil, nil
    answer(3, { auction(631, listPrice[3]), auction(632, math.floor(listPrice[3] * 1.3)) })
    nx = B.Next()
    check("(준비) 처음 산 값이 없으면 가장 싼 경매", B.BaseOf(keys[3]) == nil and nx.kind == "buy"
        and nx.plan.auctionID == 631)
    press()
    fire("AUCTION_HOUSE_PURCHASE_COMPLETED", 631)
    runTimers()
    -- 3번은 목록 끝이라 다음 매물은 맨 위로 돌아가야 한다: 미리 열지 않고 버튼이 "목록 끝"과 이유를 보인다(v0.6.10).
    nx = B.Next()
    check("기본 창에서 연 아이템도 처음 산 값보다 5% 넘게 비싼 경매는 사지 않음(목록 끝: 다음 매물은 누를 때 엶)", at(3)
        and #AH.bids == bids0 + 4 and lastBid().id == 631 and nx.kind == "open" and nx.wrapped
        and panel.target.text:find(string.format("%s: 최저 %s, 처음 %s보다 5%% 넘게 비쌈", ns.ItemKeyName(keys[3]),
            ns.Gold(math.floor(listPrice[3] * 1.3)), ns.Gold(listPrice[3])), 1, true) == 1
        and panel.target.text:find("목록 끝 · 누르면 맨 위부터 다시", 1, true) ~= nil, panel.target.text)

    -- 3) 사려다 실패한 경매: 답이 없던 구매의 경매는 다시 받은 목록에 그대로 있으면 다시 산다(두 번까지).
    ns.Panel.Select(listed(2))
    answer(2, { auction(611, listPrice[2]), auction(612, listPrice[2] + 10) })
    press()
    check("2번 가장 싼 경매에 구매 요청", lastBid().id == 611 and ns.session.attempted[611].n == 1)
    nx = B.Next()
    check("응답을 기다리는 경매는 고르지 않음", B.Tried(611) and nx.kind == "buy" and nx.plan.auctionID == 612)
    runTimers()                                      -- 응답 없이 기다림(10초)이 끝남 → 목록을 다시 요청
    check("답이 없으면 기다림을 풀고 목록을 다시 요청", next(ns.session.pending) == nil and Q.busy ~= nil
        and Q.busy.kind == "item" and B.Tried(611))
    answer(2, { auction(611, listPrice[2]), auction(612, listPrice[2] + 10) })
    nx = B.Next()
    check("다시 받은 목록에 그대로 있으면 그 경매를 다시 고름(목록의 값도 그 경매로)", not B.Tried(611)
        and nx.kind == "buy" and nx.plan.auctionID == 611 and listed(2).price == listPrice[2])
    press()
    check("다시 구매 요청", lastBid().id == 611 and ns.session.attempted[611].n == 2)
    fire("AUCTION_HOUSE_SHOW_ERROR", 4)
    runTimers()
    answer(2, { auction(611, listPrice[2]), auction(612, listPrice[2] + 10) })
    nx = B.Next()
    check("두 번 보낸 경매는 다시 고르지 않음", B.Tried(611) and nx.kind == "buy" and nx.plan.auctionID == 612)
    -- 기다림이 끝난 뒤에 온 구매 완료도 사용 금액에 넣는다.
    local spent0 = ns.session.spent
    press()
    runTimers()                                      -- 기다림이 끝남(그 사이 응답 없음)
    fire("AUCTION_HOUSE_PURCHASE_COMPLETED", 612)
    check("기다림이 끝난 뒤에 온 구매 완료도 사용 금액에 넣고, 그 경매는 다시 고르지 않음",
        ns.session.spent == spent0 + listPrice[2] + 10 and ns.session.attempted[612].done and B.Tried(612))
    Q.Clear()
    runTimers()

    -- 4) 경매장이 앞 요청을 처리하는 중이면 구매를 보내지 않는다(버려질 수 있다). 요청 줄을 잠깐 쉬게 한다.
    ns.Panel.Select(listed(1))
    answer(1, { auction(621, dear), auction(622, dear + 5) })
    Q.Clear()
    AH.ready = false
    local n = #AH.bids
    press()
    check("경매장이 바쁘면 구매를 보내지 않고 알림, 요청 줄은 쉼", #AH.bids == n and not B.Tried(621) and Q.hold ~= nil
        and chatHas("경매장이 앞 요청 처리 중"))
    B.Search(keys[2])
    check("쉬는 동안 요청 줄은 보내지 않음", Q.busy == nil and #Q.list == 1)
    AH.ready = true
    runTimers()                                      -- 쉬는 시간이 끝남
    check("쉬는 시간이 끝나면 다시 보냄", Q.hold == nil and Q.busy ~= nil)
    Q.Clear()
    press()
    check("경매장이 받을 수 있으면 구매를 보냄", #AH.bids == n + 1 and lastBid().id == 621)
    fire("AUCTION_HOUSE_PURCHASE_COMPLETED", 621)
    runTimers()
    Q.Clear()
    AH.ready = false
    press()
    check("(준비) 다시 바쁨", #AH.bids == n + 1)
    advance(Q.READY_MAX + 1)
    press()
    check("'준비 안 됨'이 너무 오래가면(준비 알림을 놓침) 그냥 보냄", #AH.bids == n + 2 and lastBid().id == 622)
    AH.ready = true
    fire("AUCTION_HOUSE_PURCHASE_COMPLETED", 622)
    Q.Clear()
    runTimers()

    -- 5) 기본 창에서 직접 연 아이템의 검색도 '다시 받은 목록'이다(기본 창이 보낸 검색: SendSearchQuery 후킹).
    local a0 = B.askedN[ksOf[3]] or 0
    C_AuctionHouse.SendSearchQuery(keys[3], {}, true)
    check("기본 창이 보낸 아이템 검색도 요청으로 셈", (B.askedN[ksOf[3]] or 0) > a0)
    Q.Clear()
    runTimers()

    -- 6) 목록에서 고른 매물의 경매 목록이 와 보니 이미 고를 때 본 값보다 5% 넘게 비싸다(그 사이 싼 경매가 팔림):
    --    다른 매물로 옮기지 않고 이유만 알린다. 다시 고르면 그 값에 산다.
    local p3 = listed(3) and listed(3).price
    local hi3 = p3 and math.floor(p3 * 1.1)
    check("(준비) 3번은 목록에 남은 값(1.3배)으로 보이고, 그 10% 위도 이익이 남음", p3 == math.floor(listPrice[3] * 1.3)
        and hi3 < ev.value)
    ns.Panel.Select(listed(3))
    runTimers()
    answer(3, { auction(633, hi3) })
    nx = B.Next()
    check("목록에서 고른 매물이 고를 때 본 값보다 5% 넘게 비싸져 있으면 옮기지 않고 이유만 알림", at(3) and nx.pinned
        and nx.kind ~= "buy" and nx.info and nx.info.base == p3 and B.follow == nil and chatHas(string.format(
            "%s: 최저 %s, 처음 %s보다 5%% 넘게 비쌈 · 사려면 목록에서 클릭", ns.ItemKeyName(keys[3]),
            ns.Gold(hi3), ns.Gold(p3))))
    ns.Panel.Select(listed(3))
    runTimers()
    nx = B.Next()
    check("다시 고르면 그 값에 삼", at(3) and listed(3).price == hi3 and B.BaseOf(keys[3]) == hi3 and nx.kind == "buy"
        and nx.plan.auctionID == 633)
    Q.Clear()
    runTimers()

    -- 7) 다른 창의 찾아보기 줄은 기억한다: 그 목록이 다른 검색으로 바뀌어도 매물이 빠지지 않는다(v0.6.8 까지는
    --    빠졌다가 기본 창에서 무기·방어구를 다시 검색하면 나타났다).
    local fk = { itemID = 15325, itemLevel = 60, itemSuffix = 0 }
    C_AuctionHouse.SendBrowseQuery({ searchString = "", sorts = {}, filters = {} })
    AH.browse = { row(15325, 60, 50000) }
    fire("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
    check("다른 창의 찾아보기 줄이 매물로", not GS.ownBrowse and dealOf(15325) ~= nil and dealOf(15325).price == 50000)
    C_AuctionHouse.SearchForFavorites()
    AH.browse = {}
    fire("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
    check("그 목록이 다른 찾아보기로 바뀌어도 매물은 남음", dealOf(15325) ~= nil and dealOf(15325).price == 50000)
    -- 열어 보니 요약 값(50000)은 내 경매였고 살 수 있는 건 56000: 목록은 56000.
    AH.byKey["15325:60:0"] = { { auctionID = 641, buyoutAmount = 50000, quantity = 1, itemLink = linkOf(15325),
        containsOwnerItem = true }, { auctionID = 642, buyoutAmount = 56000, quantity = 1, itemLink = linkOf(15325) } }
    fire("ITEM_SEARCH_RESULTS_UPDATED", fk)
    runTimers()
    check("열어 본 값(살 수 있는 경매의 최저가)으로 고침", dealOf(15325) ~= nil and dealOf(15325).price == 56000)
    -- 기본 창에서 무기를 다시 검색해도 요약 값이 그대로면 확인한 값을 쓴다(v0.6.8 까지는 요약 값으로 되돌아갔다).
    C_AuctionHouse.SendBrowseQuery({ searchString = "", sorts = {}, filters = {} })
    AH.browse = { row(15325, 60, 50000) }
    fire("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
    check("요약 값이 그대로면 확인한 값을 그대로(오가지 않음)", dealOf(15325).price == 56000)
    -- 요약 값이 바뀌면(새 경매가 올라옴) 요약 줄을 쓴다.
    AH.browse = { row(15325, 60, 48000) }
    fire("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
    check("요약 값이 바뀌면 새 요약 값", dealOf(15325).price == 48000)
    -- 열어 보니 살 경매가 없으면(내 경매뿐) 빠지고, 같은 요약 값으로 다시 검색해도 다시 나타나지 않는다.
    AH.byKey["15325:60:0"] = { { auctionID = 643, buyoutAmount = 48000, quantity = 1, itemLink = linkOf(15325),
        containsOwnerItem = true } }
    fire("ITEM_SEARCH_RESULTS_UPDATED", fk)
    runTimers()
    check("살 경매가 없으면 목록에서 뺌", dealOf(15325) == nil)
    C_AuctionHouse.SendBrowseQuery({ searchString = "", sorts = {}, filters = {} })
    AH.browse = { row(15325, 60, 48000) }
    fire("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
    check("같은 요약 값으로 다시 검색해도 다시 나타나지 않음", dealOf(15325) == nil)

    ns.Stats.OnPurchase = onPurchase
    ns.db.bought = bought0
    GS.rows, GS.extra, GS.checked, GS.ownBrowse = rows0, extra0, checked0, own0
    GS.Dirty()
    AH.byKey, AH.browse = {}, browse0
    B.chosen, B.cursor, B.walked, B.follow, B.boughtKs, B.base, B.pinned = nil, nil, {}, nil, nil, nil, nil
    ns.Queue.Clear()
    runTimers()
end

------------------------------------------------------------------ 10-4c. 다른 애드온의 전체 검색(v0.6.13)
-- Auctionator 의 [전체 검색](기본 설정)은 빈 찾아보기로 경매장 전체를 쪽마다 받는다. DustFlip 은 그
-- 무기·방어구 줄을 다른 창의 찾아보기 줄로 매물 목록에 두고 등급을 아이템 정보로 알았는데, 아이템 수천 개의 정보가
-- 한꺼번에 들어오면 클라이언트가 먼저 받은 정보를 버려서 매물이 빠졌다 들어오기를 되풀이했다(2026-12-13: 이득 매물
-- 1608 ↔ 1647개). 쪽이 올 때마다 그때까지 받은 목록 전체(수만 줄)를 다시 읽기도 했다.
do
    local saved = { rows = GS.rows, extra = GS.extra, checked = GS.checked, own = GS.ownBrowse, browse = AH.browse,
        req = C_Item.RequestLoadItemDataByID, results = C_AuctionHouse.GetBrowseResults }
    GS.rows, GS.extra, GS.checked = {}, {}, {}
    local reqs, reads = {}, 0
    C_Item.RequestLoadItemDataByID = function(id) reqs[id] = (reqs[id] or 0) + 1 end
    C_AuctionHouse.GetBrowseResults = function() reads = reads + 1 return AH.browse end
    -- 시험 장비(방어구, 템렙 45): 분류는 클라이언트 자료에 있고, 등급은 정보를 받아야 안다.
    local IDS = { 88201, 88202, 88203, 88204 }
    for i, id in ipairs(IDS) do
        ITEMS[id] = { "전체 검색 장비 " .. i, 2, 45, 4, 1, "INVTYPE_WAIST", 100 }
        UNCACHED[id] = true
    end
    local V = ns.Valuation
    local green = V.EvaluateKnown(88201, 2, 4, 45).value
    local best = math.max(green, (V.EvaluateKnown(88201, 3, 4, 45) or {}).value or 0)   -- 고른 등급: 고급·희귀
    local epic = (V.EvaluateKnown(88201, 4, 4, 45) or {}).value or 0                    -- 고르지 않은 영웅
    local function row(id, price)
        return { itemKey = { itemID = id, itemLevel = 45, itemSuffix = 0, battlePetSpeciesID = 0 }, minPrice = price,
            totalQuantity = 1 }
    end
    local function count()
        GS.Dirty()
        return #GS.Deals()
    end
    -- 빈 찾아보기(다른 애드온) → 첫 쪽(UPDATED) → 다음 쪽(ADDED). 88203 은 고른 등급의 어느 기대값보다도 비싸고,
    -- 88204 는 고른 등급보다 비싸지만 고르지 않은 영웅의 기대값보다는 싸다(영웅을 고르지 않았으니 이득일 수 없다).
    C_AuctionHouse.SendBrowseQuery({ searchString = "", sorts = {}, filters = {}, itemClassFilters = {} })
    AH.browse = { row(88201, math.floor(green * 0.5)) }
    fire("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
    local page = { row(88202, math.floor(green * 0.6)), row(88203, best * 3),
        row(88204, math.floor((best + epic) / 2)) }
    for _, r in ipairs(page) do AH.browse[#AH.browse + 1] = r end
    reads = 0
    fire("AUCTION_HOUSE_BROWSE_RESULTS_ADDED", page)
    check("다음 쪽은 새로 온 줄만 읽음(목록 전체를 다시 읽지 않음)", reads == 0 and GS.extra["88202:45:0"] ~= nil
        and GS.extra["88203:45:0"] ~= nil, reads)
    check("등급을 모르는 줄: 이득일 수 있는 줄만 정보를 물음(고른 등급의 기대값보다 비싼 줄은 묻지 않음)",
        epic > best and count() == 0 and reqs[88201] == 1 and reqs[88202] == 1 and reqs[88203] == nil
        and reqs[88204] == nil, string.format("%s %s", best, epic))
    UNCACHED[88201], UNCACHED[88202] = nil, nil
    fire("GET_ITEM_INFO_RECEIVED", 88201, true)
    fire("GET_ITEM_INFO_RECEIVED", 88202, true)
    runTimers()
    check("정보가 오면 매물로", count() == 2)
    -- 다른 애드온이 아이템 수천 개의 정보를 받아 클라이언트가 이 둘의 정보를 버림: 다시 물을 때(ITEM_RETRY)를 넘겨도
    -- 매물 수가 그대로이고 다시 묻지 않는다.
    UNCACHED[88201], UNCACHED[88202] = true, true
    local seen = {}
    for i = 1, 4 do
        seen[i] = count()
        advance(ns.ITEM_RETRY / 2 + 1)
    end
    check("정보가 빠져도 매물 수가 그대로(오가지 않음), 다시 묻지 않음", table.concat(seen, ",") == "2,2,2,2"
        and reqs[88201] == 1 and reqs[88202] == 1, table.concat(seen, ","))
    -- 경매장 종류가 바뀌면 기대값 기억을 지운다(매물 목록이 그 값으로 거른다).
    GS.memo[2] = { [4] = { [45] = 1 } }
    fire("DF_HOUSE")
    check("경매장 종류가 바뀌면 기대값 기억을 지움", next(GS.memo) == nil)

    for _, id in ipairs(IDS) do ITEMS[id], UNCACHED[id] = nil, nil end
    C_Item.RequestLoadItemDataByID, C_AuctionHouse.GetBrowseResults = saved.req, saved.results
    GS.rows, GS.extra, GS.checked, GS.ownBrowse = saved.rows, saved.extra, saved.checked, saved.own
    AH.browse = saved.browse
    GS.Dirty()
    runTimers()
end

------------------------------------------------------------------ 10-5. 요청 줄: 기다리는 시간을 늘려 가며 다시 보내고, 멈추지 않는다
-- 첫 시도는 자주 답이 없어(포에버) 첫 기다림은 짧게(1.5초), 다시 보낼 때마다 길게(3초, 4.5초). 결과 이벤트의 인자가
-- 아이템 ID 가 아니어도 답으로 본다. 경매장이 '준비 안 됨' 알림을 안 보내도 줄이 멈추지 않는다. 요청 기록을 저장한다.
do
    local Q = ns.Queue
    Q.Clear()
    runTimers()
    local log0 = ns.db.reqLog
    ns.db.reqLog = {}
    local sends, done, failed = 0, 0, 0
    local function add(id)
        Q.Add({ kind = "commodity", itemID = id, send = function() sends = sends + 1 end,
            check = function() return AH.commodity[id] ~= nil end,
            onDone = function() done = done + 1 end, onFail = function() failed = failed + 1 end })
    end
    add(5001)
    local t = Q.busy
    check("요청 줄: 첫 기다림 1.5초", t and t.timer and t.timer.delay == 1.5 and sends == 1)
    t.timer.fn()
    check("답이 없으면 다시 보내고 3초 기다림", sends == 2 and t.timer.delay == 3)
    t.timer.fn()
    check("또 없으면 다시 보내고 4.5초", sends == 3 and t.timer.delay == 4.5)
    t.timer.fn()
    runTimers()
    check("세 번 다 답이 없으면 실패(9초: 예전 3초 × 3번과 같음)", failed == 1 and Q.busy == nil and sends == 3)
    add(5002)
    fire("COMMODITY_SEARCH_RESULTS_UPDATED", { itemID = 5002 })
    check("결과 이벤트의 인자가 아이템 키여도 답으로 봄", done == 1 and Q.busy == nil)
    runTimers()
    add(5003)
    AH.commodity[5003] = { { unitPrice = 10, quantity = 1 } }
    fire("COMMODITY_SEARCH_RESULTS_UPDATED")
    check("인자가 없으면 그 결과가 들어왔는지 봄", done == 2 and Q.busy == nil)
    AH.commodity[5003] = nil
    runTimers()
    add(5004)
    fire("COMMODITY_SEARCH_RESULTS_UPDATED", 9999)
    check("다른 아이템의 결과는 답이 아님", done == 2 and Q.busy ~= nil)
    Q.Clear()
    -- 경매장이 '준비 안 됨'이면 기다린다. 준비 알림이 안 와도 다시 보고, 너무 오래가면 그냥 보낸다.
    AH.ready = false
    local n = sends
    add(5005)
    check("준비 안 됨: 보내지 않고 기다림", sends == n and Q.busy == nil and #Q.list == 1)
    AH.ready = true
    runTimers()
    check("준비 알림이 없어도 다시 보고 보냄", sends == n + 1 and Q.busy ~= nil)
    Q.Clear()
    AH.ready = false
    add(5006)
    advance(Q.READY_MAX + 1)
    runTimers()
    check("'준비 안 됨'이 너무 오래가면 그냥 보냄", sends == n + 2 and Q.busy ~= nil and Q.busy.readyWait >= Q.READY_MAX)
    AH.ready = true
    fire("COMMODITY_SEARCH_RESULTS_UPDATED", 5006)
    runTimers()
    local log = ns.db.reqLog
    check("요청 기록: 종류·보낸 수·걸린 시간·결과", #log == 4 and log[1].k == "commodity" and log[1].n == 3
        and log[1].ok == 0 and log[4].n == 1 and log[4].ok == 1 and log[4].w >= Q.READY_MAX, #log)
    -- 버려졌다는 알림 수(d), 결과 이벤트 없이 기다림이 끝났을 때 결과가 이미 와 있었는지(c)
    local dropped0 = Q.stats.dropped
    add(5007)
    fire("AUCTION_HOUSE_THROTTLED_MESSAGE_DROPPED")
    runTimers()
    AH.commodity[5007] = { { unitPrice = 10, quantity = 1 } }
    Q.busy.timer.fn()
    runTimers()
    local e = log[#log]
    check("요청 기록: 버려진 수와 늦게 확인한 결과", #log == 5 and e.d == 1 and e.c == 1 and e.n == 2 and e.ok == 1
        and Q.stats.dropped == dropped0 + 1)
    AH.commodity[5007] = nil
    ns.db.reqLog = log0
    Q.Clear()
    runTimers()
end

------------------------------------------------------------------ 10-6. 경매 목록을 기다릴 때: 기다린 시간, 알아서 다시 요청, [다시 불러오기]
-- v0.6.2 까지는 답이 없어 받는 중인 검색이 없어져도 "불러오는 중…"으로 남아, 몇 분을 기다리다 눌러 봐야 목록이 왔다.
do
    local B, Q = ns.Buy, ns.Queue
    Q.Clear()
    runTimers()
    B.heard, B.asked, B.load, B.follow = {}, {}, nil, nil
    local key = { itemID = 99002, itemLevel = 45, itemSuffix = 0 }
    local ks = GS.KeyString(key)
    B.chosen = key
    local function tick() B.Tick() runTimers() end
    local function giveUp()                          -- 요청 줄의 검색이 세 번 다 답이 없다
        local t = Q.busy
        if not t then return end
        for _ = 1, 3 do if Q.busy == t then t.timer.fn() end end
        runTimers()
    end
    B.Search(key)
    tick()
    check("받는 중: 버튼 '불러오는 중…'", panel.buy.text == "불러오는 중…", panel.buy.text)
    advance(5)
    tick()
    check("기다린 시간을 버튼에 보임", panel.buy.text == "불러오는 중 5초", panel.buy.text)
    giveUp()
    tick()
    check("검색을 포기해도 곧바로는 다시 요청하지 않음", Q.busy == nil and B.load.auto == 0)
    advance(B.RELOAD_GAP)
    tick()
    check("잠깐 뒤 알아서 다시 요청(1번째)", Q.busy ~= nil and B.load.auto == 1
        and panel.target.text:find("(답이 없어 다시 요청 1번)", 1, true) ~= nil, panel.target.text)
    giveUp()
    tick()
    advance(B.RELOAD_GAP)
    tick()
    check("또 없으면 다시 요청(2번째)", Q.busy ~= nil and B.load.auto == 2)
    giveUp()
    tick()
    advance(B.RELOAD_GAP)
    tick()
    check("알아서 요청하는 것도 끝나면 [다시 불러오기]와 이유", Q.busy == nil and panel.buy.text == "다시 불러오기"
        and panel.target.text:find("경매 목록 안 옴", 1, true) ~= nil, panel.buy.text)
    panel.buy.scripts.OnClick(panel.buy)
    runTimers()
    check("누르면 다시 요청", Q.busy ~= nil and Q.busy.itemID == 99002 and chatHas("경매 목록 다시 요청함")
        and B.load.auto == 0 and panel.buy.text == "불러오는 중…", panel.buy.text)
    panel.buy.scripts.OnClick(panel.buy)
    check("받는 중에 또 누르면 기다린 시간만 알림(검색을 더 보내지 않음)", #Q.list == 0
        and chatHas("경매 목록 받는 중(0초)"))
    -- 답은 왔는데 경매가 하나도 없음(다 팔림): 불러오는 중이 아니다.
    fire("ITEM_SEARCH_RESULTS_UPDATED", key)
    tick()
    local nx = B.Next()
    check("답이 왔는데 비었으면 불러오는 중이 아님", nx.kind ~= "load" and B.load == nil and Q.busy == nil
        and B.Reason(nx) == ns.ItemKeyName(key) .. ": 남은 경매 없음", nx.kind)
    -- 이벤트 인자가 아이템 ID(숫자)여도 그 아이템으로 요청한 키에 답이 온 것으로 본다.
    B.heard = {}
    B.asked[ks] = GetTime() - 1
    fire("ITEM_SEARCH_RESULTS_UPDATED", 99002)
    check("결과 이벤트의 인자가 아이템 ID 여도 답으로 봄", B.Answered(key))
    B.chosen, B.load, B.heard, B.asked = nil, nil, {}, {}
    Q.Clear()
    runTimers()
end

------------------------------------------------------------------ 10-7. 경매장이 재료 검색에 답하지 않으면 멈춘다
-- v0.6.2: 경매장이 3분 반 동안 재료 검색에 답하지 않았는데(저장된 시세 시각: 23:45~23:49), 재료마다 9초(3초 × 3번)씩
-- 24종을 끝까지 기다렸다. 이제 연달아 3번 답이 없으면 남은 검색은 보내지 않고 멈추고 알린다.
-- v0.6.8: 재료마다 첫 요청은 0.5초만 기다리고, 답이 없으면 나머지 재료를 다 보낸 뒤 다시 묻는다(요청 기록을 보면
-- 한동안 검색하지 않은 재료는 첫 요청에 답이 없고 다시 보내면 바로 답이 왔다). 첫 요청의 무응답은 세지 않는다.
do
    local Q, P = ns.Queue, ns.Prices
    local M = ns.Data.MATERIALS
    Q.Clear()
    runTimers()
    local key = ns.House.Key()
    local scan0, commodity0, rec1 = ns.db.scans[key], AH.commodity, ns.db.prices[key][M[1].id]
    AH.commodity = {}                                -- 경매장이 아무 결과도 보내지 않는다
    local function noAnswer()                        -- 지금 보낸 재료 검색이 끝까지 답이 없다
        local t = Q.busy
        if not t then return end
        for _ = 1, 3 do if Q.busy == t then t.timer.fn() end end
        runTimers()
    end
    check("재료 스캔 시작", P.Scan() == true and P.scanning and P.misses == 0 and not P.aborted)
    local first = Q.busy
    check("첫 요청은 짧게 기다림(0.5초 한 번)", first and first.itemID == M[1].id and first.waits
        and #first.waits == 1 and first.waits[1] == 0.5)
    noAnswer()
    local last = Q.list[#Q.list]
    check("첫 요청에 답이 없으면 다음 재료로, 그 재료는 줄 맨 뒤에서 다시 물음(기본 기다림)", Q.busy
        and Q.busy.itemID == M[2].id and last and last.itemID == M[1].id and last.waits == nil and P.done == 0
        and P.misses == 0 and P.asked == 1)
    local log = ns.db.reqLog[#ns.db.reqLog]
    check("짧은 첫 요청도 요청 기록에(p)", log.p == 1 and log.ok == 0 and log.n == 1)
    -- 넘어간 재료의 답이 늦게 오면 그것을 쓰고, 다시 물을 요청은 뺀다.
    local pending = Q.Pending()
    AH.commodity[M[1].id] = { { unitPrice = 1234, quantity = 5, numOwnerItems = 0 } }
    fire("COMMODITY_SEARCH_RESULTS_UPDATED", M[1].id)
    runTimers()
    check("늦게 온 답을 씀: 다시 묻지 않음", P.done == 1 and P.found == 1 and Q.Pending() == pending - 1
        and Q.busy.itemID == M[2].id and ns.db.prices[key][M[1].id].lo == 1234, ns.db.prices[key][M[1].id].lo)
    AH.commodity[M[1].id] = nil
    fire("COMMODITY_SEARCH_RESULTS_UPDATED", M[1].id)        -- 같은 답이 또 와도 두 번 세지 않음
    fire("COMMODITY_SEARCH_RESULTS_UPDATED", Q.busy.itemID)  -- 둘째 재료는 첫 요청에 답이 옴
    runTimers()
    check("첫 요청에 답이 오면 바로 다음 재료", P.done == 2 and Q.busy.itemID == M[3].id)
    for _ = 3, #M do noAnswer() end                          -- 나머지 첫 요청은 모두 답이 없다
    check("첫 요청은 답이 없어도 멈추지 않음(연달아 세지 않음)", P.scanning and P.misses == 0 and P.done == 2
        and Q.Pending() == #M - 2 and Q.busy.itemID == M[3].id and Q.busy.waits == nil)
    noAnswer()
    noAnswer()
    check("다시 물어도 답이 없으면 셈: 연달아 두 번까지는 계속", P.scanning and P.misses == 2 and P.done == 4)
    noAnswer()
    check("연달아 세 번 답이 없으면 멈추고 남은 재료는 보내지 않음", not P.scanning and P.aborted and Q.Pending() == 0
        and P.done == 5 and chatHas("경매장 응답 없음(연속 3번): 시세 갱신 멈춤"))
    check("멈춘 스캔은 마지막 스캔 시각을 바꾸지 않음(다음에 경매장을 열면 다시 받음)", ns.db.scans[key] == scan0)
    -- [전체]가 재료를 기다리던 중이면 매물 검색도 하지 않는다
    check("[전체]: 재료부터", GS.ScanAll() == true and GS.state == "waiting" and P.scanning and not P.aborted)
    for _ = 1, #M do noAnswer() end
    noAnswer()
    noAnswer()
    noAnswer()
    check("재료가 멈추면 [전체]도 매물 검색 없이 멈추고 알림", GS.state == "idle" and not P.scanning and Q.Pending() == 0
        and chatHas("재료 시세를 못 받아 장비 검색 안 함"))
    check("다시 누르면 새로 시작", GS.ScanAll() == true and P.scanning and not P.aborted and P.misses == 0)
    GS.Stop()
    ns.db.scans[key], AH.commodity, ns.db.prices[key][M[1].id] = scan0, commodity0, rec1
    ns.Fire("DF_PRICES")
    Q.Clear()
    runTimers()
end

------------------------------------------------------------------ 10-7b. 재료 고르기(v0.6.13)
-- [재료] 왼쪽 톱니로 스캔할 재료를 고른다. 재료 하나에 0.5초쯤 걸리므로(요청 기록: 24종에 14초) 사지 않는 낮은 템렙의
-- 재료를 빼면 스캔이 그만큼 빨라진다. 뺀 재료는 마지막으로 받은 시세를 그대로 쓰고, 지난 시세로 알리지 않으며, 시세
-- 줄의 개수(n/m)에 넣지 않는다. 다 빼면 [재료]는 알리고 시작하지 않고, [전체]는 매물만 찾는다.
do
    local Q, P, D = ns.Queue, ns.Prices, ns.Data
    local M, LV, BL = D.MATERIALS, D.MAT_LEVELS, D.MATERIALS_BY_LEVEL
    local E, S, U = D.ESS, D.SHARD, D.DUST
    Q.Clear()
    runTimers()
    local key = ns.House.Key()
    local skip0, auto0, scans0 = ns.db.skipMats, ns.db.autoScan, ns.db.scans[key]
    ns.db.skipMats = {}

    local covered = true
    for _, m in ipairs(M) do if not LV[m.id] then covered = false end end
    check("재료 25종 모두 나오는 템렙 범위가 있음", covered and #BL == #M)
    check("템렙 범위: 상급 마법 16~30(21~30 무기), 작은 희미 16~25(파랑 5~20은 녹템 결과), 작은 찬란 41~45(영웅으로 넓히지 않음), "
        .. "결정체 56+", LV[E.gmagic][1] == 16 and LV[E.gmagic][2] == 30 and LV[S.sglim][1] == 16
        and LV[S.sglim][2] == 25 and LV[S.srad][1] == 41 and LV[S.srad][2] == 45 and LV[S.nexus][1] == 56
        and LV[S.nexus][2] == 999 and LV[U.strange][2] == 25 and LV[U.illusion][1] == 56)
    local ordered = true
    for i = 2, #BL do if LV[BL[i - 1].id][2] > LV[BL[i].id][2] then ordered = false end end
    check("낮은 재료부터: 맨 위 하급 마법, 맨 아래 유연한 자연의 정수(62+), 그 위 결정체", ordered
        and BL[1].id == E.lmagic and BL[#BL].id == D.EXTRA.nature and BL[#BL - 1].id == S.nexus)
    check("템렙 글자(열 제목이 '템렙'이라 숫자만)", ns.Panel.MatLevelText(S.srad) == "41~45"
        and ns.Panel.MatLevelText(S.nexus) == "56+" and ns.Panel.MatLevelText(D.EXTRA.nature) == "62+")

    -- 끄고 스캔: 뺀 재료는 검색하지 않고 마지막 시세를 그대로 쓴다
    check("처음에는 모두 스캔", #P.ScanList() == #M and P.Selected(U.strange))
    local strange0 = ns.db.prices[key][U.strange]
    local t0, stale0 = strange0 and strange0.t, strange0 and strange0.stale
    P.SetSelected(U.strange, false)
    P.SetSelected(E.lmagic, false)
    check("끄면 스캔 목록에서 빠짐", not P.Selected(U.strange) and ns.db.skipMats[U.strange] == true
        and #P.ScanList() == #M - 2)
    advance(60)
    check("[재료]: 고른 22종만 검색", P.Scan() == true and P.total == #M - 2)
    local asked = {}
    for _, t in ipairs(Q.list) do asked[t.itemID] = true end
    if Q.busy then asked[Q.busy.itemID] = true end
    check("뺀 재료는 검색을 보내지 않음", not asked[U.strange] and not asked[E.lmagic] and asked[U.soul] == true)
    answerAll()
    local rec = ns.db.prices[key][U.strange]
    check("뺀 재료는 마지막 시세 그대로(지난 시세로 적지 않음)", strange0 ~= nil and rec == strange0 and rec.t == t0
        and rec.stale == stale0 and P.Get(U.strange) ~= nil)
    local count, total, _, _, skipped = P.Summary()
    check("시세 요약은 고른 재료만 셈", not P.scanning and total == #M - 2 and skipped == 2 and count <= total,
        count .. "/" .. total .. " skip " .. skipped)
    check("시세 줄 'n/22'", P.StatusText():find("/" .. (#M - 2) .. " ", 1, true) ~= nil, P.StatusText())
    check("뺀 재료 안내", P.SkipText() == "스캔에서 뺀 재료 2종: 지난 시세", P.SkipText())
    check("시세가 있는가는 뺀 재료도 셈", P.HasPrices())

    P.SelectAll()
    check("[모두 켜기]", next(ns.db.skipMats) == nil and #P.ScanList() == #M and P.SkipText() == nil)
    check("위 줄까지 함께 바꾸던 함수는 없음(Shift+클릭을 뺌, 2026-12-16)", P.SetSelectedUpTo == nil)

    -- 다 빼면
    for _, m in ipairs(M) do P.SetSelected(m.id, false) end
    check("다 빼면 [재료]는 알리고 시작하지 않음", P.Scan() == false and not P.scanning
        and chatHas("고른 재료 없음 · [재료] 왼쪽 톱니에서 고르세요."))
    check("시세 줄", P.StatusText() == "재료 시세: 고른 재료 없음(톱니)", P.StatusText())
    ns.db.autoScan, ns.db.scans[key] = true, nil
    check("자동 갱신도 하지 않음", not P.NeedsAutoScan())
    P.SetSelected(U.soul, true)
    check("하나라도 고르면 자동 갱신", P.NeedsAutoScan())
    P.SetSelected(U.soul, false)
    ns.db.autoScan, ns.db.scans[key] = auto0, scans0
    check("[전체]는 매물만 찾음([전체]가 [중지])", GS.ScanAll() == true and not P.scanning and GS.Busy()
        and GS.mode == "all")
    runTimers()
    check("버튼: [전체]·[매물]이 [중지], [재료]는 그대로", panel.scanAll.text == "중지" and panel.scanGear.text == "중지"
        and panel.scanMats.text == "재료")
    GS.Stop()
    Q.Clear()
    runTimers()

    -- 패널: [재료] 왼쪽 톱니 → 재료 고르기 창
    P.SelectAll()
    local pt = panel.matsBtn and panel.matsBtn.points and panel.matsBtn.points[1]
    check("톱니가 [재료] 왼쪽", pt ~= nil and pt[1] == "RIGHT" and pt[2] == panel.scanMats and pt[3] == "LEFT")
    GameTooltip.lines = {}
    panel.matsBtn.scripts.OnEnter(panel.matsBtn)
    local tip = table.concat(GameTooltip.lines, "\n")
    check("톱니 툴팁: 지금 고른 수", tip:find("(지금 25/25종)", 1, true) ~= nil, tip)
    GameTooltip.lines = {}
    panel.scanMats.scripts.OnEnter(panel.scanMats)
    tip = table.concat(GameTooltip.lines, "\n")
    check("[재료] 툴팁: 고른 재료 수", tip:find("고른 재료 25종의 시세 받기", 1, true) ~= nil, tip)
    panel.matsBtn.scripts.OnClick(panel.matsBtn)
    local pick = ns.Panel.matPicker
    check("재료 고르기 창은 경매장 창보다 한 층 위(DIALOG: 경매장 창을 눌러도 목록 뒤로 숨지 않음, v0.6.13)",
        pick ~= nil and pick:GetFrameStrata() == "DIALOG" and AuctionHouseFrame:GetFrameStrata() ~= "DIALOG")
    check("재료 고르기·구매 기준 창은 UIParent 에 두고 층을 고정(부모 창의 층을 따라 내려가지 않음)",
        pick ~= nil and pick.parent == UIParent and pick.fixedStrata == true and ns.Panel.rules.parent == UIParent
        and ns.Panel.rules.fixedStrata == true)
    check("누르면 재료 고르기 창: 25줄, 낮은 재료부터", pick ~= nil and pick:IsShown() and #pick.rows == #M
        and pick.rows[1].mat.id == E.lmagic and pick.rows[1].cols[1].text == "5~15"
        and pick.rows[1].box:GetChecked() and pick.count.text == "고른 재료 25/25종 · 스캔 약 15초",
        pick and pick.count.text)
    local soulRow
    for _, r in ipairs(pick.rows) do if r.mat.id == U.soul then soulRow = r end end
    check("줄: 이름·템렙·지금 시세", soulRow.name.text == "영혼 가루" and soulRow.cols[1].text == "26~35"
        and soulRow.cols[2].text == ns.Gold((P.Get(U.soul))), soulRow.name.text .. " " .. soulRow.cols[2].text)
    -- 급등 재료 낮춰 셈(v0.6.17): 설정 창·/df spike 에만 있던 켜고 끄기를 재료 고르기 창에도 둔다. 칸 밑의 회색 설명과
    -- 안내 글("끈 재료: 지난 시세 씀 · Shift+클릭…")은 2026-12-16에 뺐다(사용자: 재료가 늘어날 테니 쓸모없는 줄을 아끼고
    -- 문장은 짧게). 같은 뜻은 툴팁에 있다.
    check("재료 고르기 창: \"급등 재료 낮춰 셈\"(켜짐), 그 밑 설명 줄·안내 줄은 없음", pick.spike:GetChecked() == true
        and pick.spike.label.text == "급등 재료 낮춰 셈" and rawget(pick, "spikeNote") == nil
        and rawget(pick, "intro") == nil)
    local sp, bp, rp = rawget(pick.spike, "points"), rawget(pick.bait, "points"), rawget(pick.rec, "points")
    sp, bp, rp = sp and sp[1], bp and bp[1], rp and rp[1]
    check("맨 위(제목 줄 바로 아래)에 급등 칸, 바로 밑에 낚시 칸, 그 밑에 추천 글(사용자: 아래 있어서 안 보였어)",
        sp ~= nil and sp[1] == "TOPLEFT" and sp[2] == pick and sp[3] == "TOPLEFT" and sp[5] == -ns.Panel.SPIKE_TOP
        and bp ~= nil and bp[1] == "TOPLEFT" and bp[2] == pick.spike and bp[3] == "TOPLEFT"
        and bp[5] == -ns.Panel.SET_ROW and rp ~= nil and rp[1] == "TOPLEFT" and rp[2] == pick.bait
        and rp[3] == "BOTTOMLEFT")
    local height
    rawset(pick, "SetHeight", function(_, v) height = v end)     -- 창 키를 받아 둔다(게임 밖 프레임은 키를 안 적음)
    ns.Panel.RefreshMatPicker()
    rawset(pick, "SetHeight", nil)
    local top = height and height - #pick.rows * ns.Panel.MATSEL_ROW_H - 40
    check("창 위쪽(제목 줄~열 제목)은 105px: 낚시 줄을 넣고도 전(140px)보다 짧음", top == 105, top)
    GameTooltip.lines, GameTooltip.text = {}, nil
    pick.spike.scripts.OnEnter(pick.spike)
    check("그 칸 툴팁: 설정 창과 같은 자세한 규칙", GameTooltip.text == "급등 재료 낮춰 셈"
        and (GameTooltip.lines[1] or ""):find("사재기로 튄 재료 값을", 1, true) ~= nil, GameTooltip.lines[1])
    pick.spike:SetChecked(false)
    pick.spike.scripts.OnClick(pick.spike)
    check("끄면 설정 창·/df spike 와 같은 설정이 꺼짐", P.GuardOn() == false and ns.db.spikeGuard == false)
    P.SetGuard(true)
    runTimers()
    check("다른 곳에서 켜면 창의 칸도 따라 켜짐", pick.spike:GetChecked() == true and P.GuardOn())
    -- 낚시 의심이면 판매 잠깐 막기(v0.6.24): 2026-12-16 사용자가 이 창에서도 켜고 끄고 기준을 바꾸고 싶어 했다(설정 창과
    -- 같은 설정 sellGuard). 칸 글자 오른쪽에 기준 [-] 50% [+].
    local SG, L = ns.SellGuard, ns.L
    local dp = rawget(pick.baitDrop, "points")
    dp = dp and dp[1]
    check("낚시 칸(켜짐) 글자 오른쪽에 기준 [-] 50% [+]", pick.bait:GetChecked() == true
        and pick.bait.label.text == L.OPT_BAIT and pick.baitDrop.value.text == "50%" and dp ~= nil and dp[1] == "LEFT"
        and dp[2] == pick.bait.label and dp[3] == "RIGHT", pick.baitDrop.value.text)
    GameTooltip.lines, GameTooltip.text = {}, nil
    pick.bait.scripts.OnEnter(pick.bait)
    check("낚시 칸 툴팁: 지금 기준(50%)으로 무엇을 막는지", GameTooltip.text == L.OPT_BAIT
        and table.concat(GameTooltip.lines, "\n") == string.format(L.OPT_BAIT_TIP_FMT, 50), GameTooltip.lines[1])
    GameTooltip.lines, GameTooltip.text = {}, nil
    pick.baitDrop.plus.scripts.OnEnter(pick.baitDrop.plus)
    local stepTip = table.concat(GameTooltip.lines, "\n")
    check("[+] 툴팁: 무엇을 바꾸는지와 5%씩(Shift 안내 없음)", stepTip == string.format(L.BAIT_STEP_TIP_FMT, 5)
        and stepTip:find("Shift", 1, true) == nil, stepTip)
    pick.baitDrop.plus.scripts.OnClick(pick.baitDrop.plus)
    check("[+]: 5% 올림(설정 창과 같은 설정)", SG.DropPercent() == 55 and ns.db.sellGuard.drop == 55
        and pick.baitDrop.value.text == "55%", pick.baitDrop.value.text)
    GameTooltip.lines, GameTooltip.text = {}, nil
    pick.bait.scripts.OnEnter(pick.bait)
    check("칸 툴팁은 바꾼 기준(55%)을 따름", table.concat(GameTooltip.lines, "\n")
        == string.format(L.OPT_BAIT_TIP_FMT, 55), GameTooltip.lines[1])
    MOD.shift = true
    pick.baitDrop.minus.scripts.OnClick(pick.baitDrop.minus)
    MOD.shift = false
    check("Shift 를 눌러도 5%씩(크게 바꾸던 Shift 는 뺌)", SG.DropPercent() == 50 and pick.baitDrop.value.text == "50%")
    pick.baitDrop.scripts.OnMouseWheel(pick.baitDrop, -1)
    check("휠도 됨", SG.DropPercent() == 45 and pick.baitDrop.value.text == "45%")
    SG.SetDropPercent(50)
    pick.bait:SetChecked(false)                     -- 게임은 누르면 칸이 먼저 바뀐다
    pick.bait.scripts.OnClick(pick.bait)
    check("칸을 끄면 꺼짐(설정 창과 같은 설정)", not SG.Enabled() and ns.db.sellGuard.enabled == false)
    SG.SetEnabled(true)
    ns.Panel.RefreshMatPicker()
    check("다른 곳(설정 창)에서 켜고 기준을 바꾸면 창의 칸도 따라감", pick.bait:GetChecked() == true
        and pick.baitDrop.value.text == "50%", pick.baitDrop.value.text)
    local Pn0, cutW, wrap = ns.Panel, nil, nil
    rawset(pick.bait.label, "SetWidth", function(_, w) cutW = w end)
    rawset(pick.bait.label, "SetWordWrap", function(_, v) wrap = v end)
    rawset(pick.bait.label, "GetStringWidth", function() return 150 end)     -- 한국어 길이
    Pn0.RefreshMatPicker()
    check("낚시 칸 글자가 들어가면 그대로", cutW == nil and wrap == nil)
    rawset(pick.bait.label, "GetStringWidth", function() return 400 end)     -- 아주 긴 언어
    Pn0.RefreshMatPicker()
    check("낚시 칸 글자가 길면(긴 언어) [-] 50% [+]가 창 밖으로 밀리지 않게 글자를 한 줄로 자름", cutW == 233
        and cutW == Pn0.MATSEL_W - Pn0.SPIKE_X - Pn0.CHECK_SIZE - 1 - Pn0.BAIT_STEP_GAP - Pn0.BAIT_STEP_W
        - Pn0.BAIT_RIGHT and wrap == false, tostring(cutW))
    for _, k in ipairs({ "GetStringWidth", "SetWidth", "SetWordWrap" }) do rawset(pick.bait.label, k, nil) end
    pick.rows[2].scripts.OnClick(pick.rows[2])
    check("줄을 누르면 꺼짐(체크 없음, 흐리게)", not P.Selected(pick.rows[2].mat.id) and not pick.rows[2].box:GetChecked()
        and pick.rows[2].icon.desaturated and pick.rows[2].name.color[1] == 0.5
        and pick.count.text == "고른 재료 24/25종 · 스캔 약 15초", pick.count.text)
    GameTooltip.lines = {}
    pick.rows[2].scripts.OnEnter(pick.rows[2])
    tip = table.concat(GameTooltip.lines, "\n")
    check("줄 툴팁: 나오는 템렙, 지금 상태(Shift 안내는 뺌)", tip:find("템렙 5~25 장비에서 나옴", 1, true) ~= nil
        and tip:find("뺌(지난 시세 씀) · 클릭: 넣기", 1, true) ~= nil and tip:find("Shift", 1, true) == nil, tip)
    local natureRow = pick.rows[#pick.rows]
    GameTooltip.lines = {}
    natureRow.scripts.OnEnter(natureRow)
    tip = table.concat(GameTooltip.lines, "\n")
    check("유연한 자연의 정수 줄(맨 아래, 템렙 62+): 툴팁은 템렙 대신 나오는 곳", natureRow.mat.id == D.EXTRA.nature
        and natureRow.cols[1].text == "62+" and tip:find("하이잘 정상·지하굴의 영웅템에서만 나옴", 1, true) ~= nil
        and tip:find("템렙 62+ 장비", 1, true) == nil, tip)
    MOD.shift = true
    pick.rows[12].scripts.OnClick(pick.rows[12])     -- 붉게 빛나는 큰 결정(템렙 36~40)
    MOD.shift = false
    check("Shift+클릭도 그 줄만 바뀜(위 줄까지 함께 바꾸던 기능은 뺌, 2026-12-16)", pick.rows[12].mat.id == S.lglow
        and #P.ScanList() == #M - 2 and not pick.rows[12].box:GetChecked() and pick.rows[1].box:GetChecked()
        and pick.rows[11].box:GetChecked() and pick.count.text == "고른 재료 23/25종 · 스캔 약 14초", pick.count.text)
    GameTooltip.lines = {}
    panel.pricesHover.scripts.OnEnter(panel.pricesHover)
    tip = table.concat(GameTooltip.lines, "\n")
    check("시세 줄 툴팁에 뺀 재료 안내", tip:find("스캔에서 뺀 재료 2종", 1, true) ~= nil, tip)
    pick.all.scripts.OnClick(pick.all)
    check("[모두 켜기]", #P.ScanList() == #M and pick.rows[1].box:GetChecked()
        and pick.count.text == "고른 재료 25/25종 · 스캔 약 15초")
    panel.rulesBtn.scripts.OnClick(panel.rulesBtn)
    check("구매 기준 창을 열면 재료 고르기 창은 닫힘(자리가 겹침)", ns.Panel.rules:IsShown() and not pick:IsShown())
    panel.matsBtn.scripts.OnClick(panel.matsBtn)
    check("재료 고르기 창을 열면 구매 기준 창은 닫힘", pick:IsShown() and not ns.Panel.rules:IsShown())
    panel.matsBtn.scripts.OnClick(panel.matsBtn)
    check("톱니를 다시 누르면 닫힘", not pick:IsShown())

    -- 열 때마다 패널과 같은 크기 비율, 경매장 창보다 위의 층(v0.6.13)
    local function reopen()
        if pick:IsShown() then panel.matsBtn.scripts.OnClick(panel.matsBtn) end
        panel.matsBtn.scripts.OnClick(panel.matsBtn)
    end
    panel.GetEffectiveScale = function() return 0.8 end
    UIParent.GetEffectiveScale = function() return 1.25 end
    local deep = CreateFrame("Frame", nil, AuctionHouseFrame)   -- 경매장 창 안에서 DIALOG 로 그려지는 프레임
    rawset(deep, "strata", "DIALOG")
    rawset(deep, "frameLevel", 50)
    AuctionHouseFrame.GetChildren = function() return deep end
    reopen()
    check("열 때 패널(경매장 창)과 같은 크기 비율(0.8 / 1.25)", near(rawget(pick, "scale"), 0.64, 1e-9),
        rawget(pick, "scale"))
    check("경매장 창 안에 DIALOG 프레임이 있으면 한 층 위(FULLSCREEN), 층은 고정",
        pick:GetFrameStrata() == "FULLSCREEN" and pick.fixedStrata == true, pick:GetFrameStrata())
    rawset(deep, "strata", "FULLSCREEN_DIALOG")
    reopen()
    check("가장 높아야 FULLSCREEN_DIALOG(툴팁보다 아래)", pick:GetFrameStrata() == "FULLSCREEN_DIALOG",
        pick:GetFrameStrata())
    deep.shown = false
    reopen()
    check("숨은 프레임은 보지 않음(다시 DIALOG)", pick:GetFrameStrata() == "DIALOG", pick:GetFrameStrata())
    AuctionHouseFrame.GetChildren, panel.GetEffectiveScale, UIParent.GetEffectiveScale = nil, nil, nil
    panel:Hide()                                    -- 경매장을 닫음: 이제 패널의 자식 창이 아니라 따로 닫는다
    check("패널이 닫히면 재료 고르기 창도 닫힘", not pick:IsShown())
    panel:Show()
    check("패널을 다시 열어도 저절로 열리지 않음", not pick:IsShown() and not ns.Panel.rules:IsShown())

    ns.db.skipMats = skip0
    ns.Fire("DF_PRICES")
    Q.Clear()
    runTimers()
end

------------------------------------------------------------------ 10-7c. 끌 재료 추천(v0.6.13)
-- 무엇을 끌지 모르는 사람을 위해 재료 고르기 창 맨 위에 권한다: 최근 30일 구매를 템렙마다 더해, 낮은 템렙부터 쌓은
-- 구매 금액이 1% 미만인 템렙에서만 나오는 재료(그런 장비는 거의 사지 않으니 시세가 조금 오래돼도 손해가 작다)와,
-- 영웅 등급을 찾지 않으면 마력의 결정체. 분해 기록은 캐릭터마다 있어서, 캐릭터가 접속·종료할 때 템렙별 구매를 계정
-- 공통(deLevels)에 적어 두고 다른 캐릭터(경매장을 보는 부캐)가 그것을 센다.
do
    local P, D, Log, Pn = ns.Prices, ns.Data, ns.Log, ns.Panel
    local S, U, E = D.SHARD, D.DUST, D.ESS
    local log0, bought0, pub0, epic0, skip0 = ns.char.log, ns.db.bought, ns.db.deLevels, ns.db.ahQuality.epic,
        ns.db.skipMats
    local nowT = time()
    ns.char.log, ns.db.bought, ns.db.deLevels, ns.db.skipMats = {}, {}, {}, {}
    ns.db.ahQuality.epic = false

    local rec = P.Recommend()
    local text, why = Pn.RecText(rec), table.concat(Pn.RecWhy(rec), "\n")
    check("기록이 없으면 템렙으로는 권하지 않고, 영웅을 찾지 않으면 마력의 결정체만", rec.n == 1 and rec.off[S.nexus]
        and rec.epic and rec.level == nil and rec.buys == 0)
    check("추천 글은 금색 한 줄(몇 종 끄면 몇 초), 까닭은 툴팁 줄(2026-12-16 줄 아끼기)",
        text == "|cffffd100추천: 주황 줄 1종 끄기 · 스캔 약 15초|r"
        and why == "구매 기록 부족(최근 30일 0개, 50개부터 추천)\n마력의 결정체: 영웅은 찾지 않음",
        text .. " / " .. why)

    local function buy(ilvl, price, ago)
        ns.db.bought[#ns.db.bought + 1] = { id = 1, ilvl = ilvl, price = price, t = nowT - (ago or 60) }
    end
    for _ = 1, 2 do buy(28, 500) end
    for _ = 1, 58 do buy(48, 2000) end
    buy(10, 99999, 31 * 86400)                     -- 30일보다 오래된 구매는 세지 않음
    rec = P.Recommend()
    text, why = Pn.RecText(rec), table.concat(Pn.RecWhy(rec), "\n")
    check("아직 분해하지 않은 구매 60개: 템렙 45 이하는 금액의 0.9% → 템렙 45 이하 재료 15종 + 마력의 결정체",
        rec.buys == 60 and rec.src.pending == 60 and rec.level == 45 and rec.levelN == 15 and rec.n == 16
        and rec.off[S.srad] and rec.off[U.vision] and not rec.off[E.gnether] and not rec.off[U.dream],
        tostring(rec.level) .. " " .. rec.n)
    check("추천 글과 까닭", text:find("추천: 주황 줄 16종 끄기 · 스캔 약 6초", 1, true) ~= nil
        and why:find("최근 30일 구매 60개 · 템렙 45 이하: 금액의 0.9%", 1, true) == 1
        and why:find("마력의 결정체: 영웅은 찾지 않음", 1, true) ~= nil, text .. " / " .. why)

    -- 다른 캐릭터(마부)가 적어 둔 분해 기록: 템렙 36~40 장비를 많이 샀다
    ns.db.deLevels["다른캐릭"] = { at = nowT - 3600, n = 100, lv = { [38] = 50000 } }
    ns.db.deLevels[PLAYER_NAME] = { at = nowT, n = 999, lv = { [12] = 9999999 } }       -- 이 캐릭터는 지금 기록을 씀
    ns.db.deLevels["옛캐릭"] = { at = nowT - 31 * 86400, n = 5, lv = { [12] = 9999999 } }  -- 30일 넘게 안 들어옴
    rec = P.Recommend()
    check("다른 캐릭터의 분해 기록도 셈: 템렙 35 이하 10종 + 결정체(상급 신비의 정수는 켜 둠)", rec.buys == 160
        and rec.src.alts == 100 and rec.level == 35 and rec.levelN == 10 and rec.n == 11 and rec.off[S.sglow]
        and not rec.off[E.gmystic] and not rec.off[U.vision], tostring(rec.level) .. " " .. rec.buys)
    ns.db.ahQuality.epic = true
    rec = P.Recommend()
    text, why = Pn.RecText(rec), table.concat(Pn.RecWhy(rec), "\n")
    check("영웅을 찾으면 마력의 결정체는 권하지 않음", rec.n == 10 and not rec.off[S.nexus] and not rec.epic
        and text:find("추천: 주황 줄 10종 끄기 · 스캔 약 9초", 1, true) ~= nil
        and why:find("템렙 35 이하", 1, true) ~= nil and why:find("영웅", 1, true) == nil, text .. " / " .. why)
    buy(33, 1000)
    rec = P.Recommend()
    check("구간마다가 아니라 쌓은 금액으로: 31~35를 더하면 1%를 넘어 템렙 30 이하 7종만", rec.level == 30
        and rec.levelN == 7 and rec.n == 7 and rec.off[S.lglim] and not rec.off[S.sglow] and not rec.off[U.soul],
        tostring(rec.level))
    table.remove(ns.db.bought)
    buy(12, 5000)
    rec = P.Recommend()
    text, why = Pn.RecText(rec), table.concat(Pn.RecWhy(rec), "\n")
    check("낮은 템렙도 1% 넘게 샀으면 템렙으로는 권하지 않음", rec.level == nil and rec.low == 15 and rec.n == 0
        and text == "|cffffd100추천: 끌 재료 없음|r"
        and why == "최근 30일: 템렙 15 이하가 금액의 2.9%(템렙 추천 안 함)", text .. " / " .. why)
    table.remove(ns.db.bought)

    -- 이 캐릭터의 템렙별 구매를 계정 공통에 적는다(접속·종료할 때)
    ns.char.log = {
        { t = nowT - 100, ilvl = 52, cost = 3000 },
        { t = nowT - 200, ilvl = 52, estCost = 1000 },             -- 추정 구매가도 셈
        { t = nowT - 300, ilvl = 30 },                              -- 구매가를 모름(직접 얻음): 세지 않음
        { t = nowT - 40 * 86400, ilvl = 20, cost = 500 },           -- 30일보다 오래됨
    }
    Log.PublishLevels()
    local mine = ns.db.deLevels[PLAYER_NAME]
    check("템렙별 구매를 계정 공통에 적음(구매가·추정 구매가, 최근 30일)", mine ~= nil and mine.n == 2
        and mine.lv[52] == 4000 and mine.lv[30] == nil and mine.lv[20] == nil and mine.at == time())
    rec = P.Recommend()
    check("이 캐릭터는 적어 둔 요약이 아니라 지금 기록을 셈", rec.src.log == 2 and rec.src.alts == 100
        and rec.src.pending == 60 and rec.buys == 162)
    ns.db.deLevels[PLAYER_NAME] = nil
    fire("PLAYER_LOGOUT")
    check("나갈 때도 적음", ns.db.deLevels[PLAYER_NAME] ~= nil and ns.db.deLevels[PLAYER_NAME].n == 2)

    -- 창: 맨 위 추천 글과 주황 줄, [추천대로]
    ns.db.ahQuality.epic = false
    P.SetSelected(E.gnether, false)                -- 추천에 없는 재료를 꺼 두었어도 [추천대로]는 켠다
    if ns.Panel.matPicker then ns.Panel.matPicker:Hide() end
    panel.matsBtn.scripts.OnClick(panel.matsBtn)
    runTimers()
    local pick = ns.Panel.matPicker
    rec = ns.Panel.matRec
    local pp = pick.points and pick.points[1]
    check("창은 패널 왼쪽(기본 창 위), 위 끝에 맞춤", pp ~= nil and pp[1] == "TOPRIGHT" and pp[2] == panel
        and pp[3] == "TOPLEFT")
    check("열 제목은 맨 위에 한 번", pick.headName.text == "재료" and pick.headLevel.text == "템렙"
        and pick.headPrice.text == "시세" and pick.rows[1].cols[1].text == "5~15")
    check("열면 추천 글과 주황 줄", pick:IsShown() and rec ~= nil and rec.n == 11
        and pick.rec.text:find("추천: 주황 줄 11종 끄기 · 스캔 약 9초", 1, true)
        and pick.rows[1].tint:IsShown() and pick.rows[10].tint:IsShown() and not pick.rows[11].tint:IsShown()
        and pick.rows[24].tint:IsShown() and pick.rows[24].mat.id == S.nexus, pick.rec.text)
    GameTooltip.lines = {}
    pick.rows[1].scripts.OnEnter(pick.rows[1])
    check("주황 줄 툴팁에 추천", table.concat(GameTooltip.lines, "\n"):find("추천: 끄기(주황 줄)", 1, true) ~= nil)
    GameTooltip.lines = {}
    pick.rows[11].scripts.OnEnter(pick.rows[11])
    check("다른 줄 툴팁에는 없음", table.concat(GameTooltip.lines, "\n"):find("추천: 끄기", 1, true) == nil)
    GameTooltip.lines = {}
    pick.recHover.scripts.OnEnter(pick.recHover)
    local tip = table.concat(GameTooltip.lines, "\n")
    check("추천 글 툴팁: 까닭(본 구매 수·마력의 결정체)과 템렙별 금액",
        tip:find("최근 30일 구매 162개 · 템렙 35 이하: 금액의", 1, true) == 1
        and tip:find("마력의 결정체: 영웅은 찾지 않음", 1, true) ~= nil
        and tip:find("템렙 26~30: 금액의 0.6% (누적 0.6%)", 1, true) ~= nil
        and tip:find("템렙 56+: 금액의 0% (누적 100%)", 1, true) ~= nil
        and tip:find("누적 1% 미만 템렙: 꺼도 손해 작음", 1, true) ~= nil
        and tip:find("다른 캐릭터", 1, true) == nil and tip:find("아직 분해하지 않은", 1, true) == nil,
        tip)
    pick.recBtn.scripts.OnClick(pick.recBtn)
    check("[추천대로]: 주황 줄만 끄고 나머지는 켬", #D.MATERIALS - #P.ScanList() == 11 and P.Selected(E.gnether)
        and not P.Selected(S.nexus) and not P.Selected(U.strange) and P.Selected(E.gmystic)
        and not pick.rows[1].box:GetChecked() and pick.rows[11].box:GetChecked()
        and pick.count.text == "고른 재료 14/25종 · 스캔 약 9초", pick.count.text)
    pick:Hide()

    ns.char.log, ns.db.bought, ns.db.deLevels, ns.db.skipMats = log0, bought0, pub0, skip0
    ns.db.ahQuality.epic = epic0
    ns.Fire("DF_PRICES")
    runTimers()
end

------------------------------------------------------------------ 10-7d. 아이템 정보 기다리기(v0.6.13)
-- 아이템 정보·아이템 키 이름 이벤트는 기본 창·툴팁·다른 애드온이 정보를 받을 때에도 온다. 예전에는 그때마다 매물
-- 목록을 새로 만들고 패널들을 다시 그리며 정보가 없는 아이템을 또 물어, 답이 끝내 없는 아이템이 있으면 0.2초마다
-- 그치지 않았다(렉, 경매장 응답 지연, 기본 창 툴팁 깜빡임). 이제는 DustFlip 이 물은 아이템의 답에만, 아이템마다
-- ITEM_RETRY 초에 한 번만.
do
    local GS, Pn = ns.GearScan, ns.Panel
    local realReq, realKey = C_Item.RequestLoadItemDataByID, C_AuctionHouse.GetItemKeyInfo
    local reqs, keyCalls, fired = {}, 0, 0
    C_Item.RequestLoadItemDataByID = function(id) reqs[id] = (reqs[id] or 0) + 1 end
    C_AuctionHouse.GetItemKeyInfo = function(key) keyCalls = keyCalls + 1 return realKey(key) end
    ns.On("DF_ITEM_INFO", function() fired = fired + 1 end)

    -- 다른 곳이 받은 정보: 아무것도 하지 않는다
    local deals = GS.Deals()
    local redraw, realRedraw = 0, Pn.RefreshDeals
    Pn.RefreshDeals = function(...) redraw = redraw + 1 return realRedraw(...) end
    for i = 1, 20 do
        fire("GET_ITEM_INFO_RECEIVED", 50000 + i, true)
        fire("ITEM_KEY_ITEM_INFO_RECEIVED", 50000 + i)
    end
    runTimers()
    check("다른 곳이 받은 아이템 정보로는 매물 목록을 새로 만들지도 패널을 다시 그리지도 않음", fired == 0 and redraw == 0
        and GS.Deals() == deals, redraw)

    -- 정보가 없는 아이템: 한 번 묻고, 답을 기다리는 동안은 읽지도 묻지도 않는다
    check("없는 아이템: 대신 이름, 한 번 물음", ns.ItemName(88001) == "item:88001" and reqs[88001] == 1
        and ns.ItemPending(88001))
    for _ = 1, 5 do
        ns.ItemName(88001)
        ns.ItemQuality(88001)
        ns.RequestItem(88001)
    end
    check("답을 기다리는 동안 다시 묻지 않음", reqs[88001] == 1)
    ITEMS[88001] = { "새 허리띠", 2, 30, 4, 1, "INVTYPE_WAIST", 100 }
    fire("GET_ITEM_INFO_RECEIVED", 88001, true)
    fire("GET_ITEM_INFO_RECEIVED", 88001, true)    -- 같은 답이 또 와도
    runTimers()
    check("물은 아이템의 답: 한 번 다시 그리고 이름을 읽음", fired == 1 and redraw == 1 and not ns.ItemPending(88001)
        and ns.ItemName(88001) == "새 허리띠", fired .. " " .. redraw)
    ITEMS[88001] = nil

    -- 답은 왔는데 정보가 끝내 없음: 한 번 더 읽고 ITEM_RETRY 까지 쉰다
    ns.ItemName(88002)
    fire("GET_ITEM_INFO_RECEIVED", 88002, true)
    runTimers()
    for _ = 1, 5 do ns.ItemName(88002) end
    fire("GET_ITEM_INFO_RECEIVED", 88002, true)
    runTimers()
    check("답이 와도 없으면 쉰다(다시 묻지도 그리지도 않음)", reqs[88002] == 1 and fired == 2 and ns.ItemPending(88002))
    ns.ItemQuality(88003)
    fire("GET_ITEM_INFO_RECEIVED", 88003, false)
    runTimers()
    check("없는 아이템이라는 답: 다시 그리지 않고 쉰다", reqs[88003] == 1 and fired == 2 and ns.ItemPending(88003))
    advance(ns.ITEM_RETRY + 1)
    ns.ItemName(88002)
    check("ITEM_RETRY 가 지나면 한 번 더 묻는다", reqs[88002] == 2)
    ns.RequestItem(7944)
    check("이미 있는 아이템은 묻지 않음", reqs[7944] == nil and not ns.ItemPending(7944) and ns.ItemQuality(7944) == 2)
    -- 묻던 아이템이 이벤트 없이 들어옴(가방에 들어온 아이템 등): 캐시를 보기만 하는 함수로 알아챈다
    C_Item.IsItemDataCachedByID = function(id) return ITEMS[id] ~= nil end
    ns.ItemName(88005)
    check("묻던 아이템: 기다리는 중", ns.ItemPending(88005) and reqs[88005] == 1)
    ITEMS[88005] = { "주운 허리띠", 2, 30, 4, 1, "INVTYPE_WAIST", 100 }
    check("이벤트 없이 정보가 들어오면 바로 읽음", not ns.ItemPending(88005) and ns.ItemName(88005) == "주운 허리띠"
        and reqs[88005] == 1)
    ITEMS[88005] = nil
    C_Item.IsItemDataCachedByID = nil

    -- 서버가 매번 답은 주지만 정보가 끝내 없는 아이템을, 답이 올 때마다 다시 그리며 또 읽는 화면: 예전에는 그치지
    -- 않았다(테스트의 타이머는 50번에서 멈춘다)
    C_Item.RequestLoadItemDataByID = function(id)
        reqs[id] = (reqs[id] or 0) + 1
        C_Timer.After(0.05, function() fire("GET_ITEM_INFO_RECEIVED", id, true) end)
    end
    local views, watching = 0, true
    ns.On("DF_ITEM_INFO", function()
        if not watching then return end
        views = views + 1
        ns.ItemName(88004)
    end)
    ns.ItemName(88004)
    runTimers()
    check("끝내 정보가 없는 아이템: 한 번 묻고 한 번 다시 그린 뒤 쉰다(묻기·다시 그리기가 되풀이되지 않음)",
        reqs[88004] == 1 and views == 1, tostring(reqs[88004]) .. " " .. views)
    watching = false

    -- 경매장 아이템 키 이름: 답을 기다리는 동안 다시 묻지 않고, 받은 이름은 기억한다
    local K = { itemID = 15325, itemLevel = 61, itemSuffix = 7 }
    AH.keyInfo = {}
    keyCalls = 0
    check("키 이름이 없으면 기본 이름", ns.ItemKeyName(K) == "|cff1eff00명사수 화승총|r" and keyCalls == 1)
    ns.ItemKeyName(K)
    ns.ItemKeyName(K)
    fire("ITEM_KEY_ITEM_INFO_RECEIVED", 16685)        -- 묻지 않은 아이템
    runTimers()
    check("키 이름: 답을 기다리는 동안 다시 묻지 않음", keyCalls == 1)
    local f0 = fired
    AH.keyInfo["15325:7"] = { itemName = "원숭이의 명사수 화승총", quality = 2 }
    fire("ITEM_KEY_ITEM_INFO_RECEIVED", 15325)
    runTimers()
    check("키 이름: 답이 오면 다시 그리고 접미사 이름", fired == f0 + 1
        and ns.ItemKeyName(K) == "|cff1eff00원숭이의 명사수 화승총|r" and keyCalls == 2, keyCalls)
    AH.keyInfo = {}
    check("키 이름: 받은 이름은 기억(다시 묻지 않음)", ns.ItemKeyName(K) == "|cff1eff00원숭이의 명사수 화승총|r"
        and keyCalls == 2)

    Pn.RefreshDeals = realRedraw
    C_Item.RequestLoadItemDataByID, C_AuctionHouse.GetItemKeyInfo = realReq, realKey
    runTimers()
end

-- /df trace: 렉·깜빡임 점검. 세는 것 말고는 바꾸지 않고, 끝나면 감쌌던 함수를 되돌린다.
do
    local GS = ns.GearScan
    local deals0 = GS.Deals
    ns.RunCommand("trace 10")
    check("점검 시작 알림", chatHas("점검 10초: 아이템 정보·다시 그리기 횟수를 셉니다."))
    ns.RunCommand("점검")
    check("점검 중에 또 하면 알림만", chatHas("점검 중 · 끝나면 결과 표시"))
    fire("GET_ITEM_INFO_RECEIVED", 12345, true)
    fire("GET_ITEM_INFO_RECEIVED", 12346, true)
    C_Item.RequestLoadItemDataByID(12347)
    GS.Dirty()
    GS.Deals()
    GS.Deals()                                   -- 두 번째는 만들어 둔 것: 세지 않음
    runTimers()                                  -- 테스트 타이머는 시간을 기다리지 않아 바로 끝난다
    local tr = ns.db.trace
    check("점검 결과: 채팅과 저장", chatHas("점검 10초 · 게임 전체: 아이템 정보 이벤트 2, 요청 1,")
        and chatHas("매물 목록 1회") and chatHas("/reload 하면 DustFlip.lua에 저장")
        and tr ~= nil and tr.secs == 10 and tr.counts.GET_ITEM_INFO_RECEIVED.n == 2
        and tr.counts.RequestLoadItemDataByID.n == 1 and tr.counts.deals.n == 1)
    check("끝나면 감쌌던 함수를 되돌림", GS.Deals == deals0)
    fire("GET_ITEM_INFO_RECEIVED", 12348, true)
    check("끝난 뒤에는 세지 않음", ns.db.trace.counts.GET_ITEM_INFO_RECEIVED.n == 2)
    ns.db.trace = nil
end

------------------------------------------------------------------ 10-8. 입찰만 되는 매물 빼기 · 매물 확인(v0.6.11)
-- 찾아보기의 요약 최저가에는 입찰만 되는 경매(즉시 구입가 없음)의 입찰가도 들어간다. 그래서 그런 매물이 이익이 커 보여
-- 목록 맨 위에 섰다가, 열면(경매 목록을 받으면) 빠졌다(v0.6.10 에서 겪음: 현재 입찰가 1g, 즉시 구입가 없음). 이제
-- 경매 목록으로 입찰만 되는 매물을 알아보고 뺀 수를 제목에 적는다. 목록 맨 위 매물은 알아서 하나씩 확인하고(매물 확인),
-- 확인한 값은 새 스캔 뒤에도 요약 값이 같으면 남는다. 확인 검색은 플레이어를 막지 않는다.
do
    local B, Q, L = ns.Buy, ns.Queue, ns.L
    Q.Clear()
    runTimers()
    check("10-8 준비: 경매장 열림, 스캔 안 함", ns.AuctionHouseOpen() and GS.state == "idle" and not ns.Prices.scanning)
    local saved = { rows = GS.rows, extra = GS.extra, checked = GS.checked, own = GS.ownBrowse, at = GS.at,
        done = GS.done, seen = GS.seen, qualities = GS.qualities, classes = GS.classes, startedAt = GS.startedAt,
        house = GS.house }
    local verify0, log0, items99 = ns.db.verifyDeals, ns.db.reqLog, AH.items[99001]
    ns.db.reqLog = {}
    AH.items[99001] = nil
    B.chosen, B.fromFrame, B.cursor, B.walked, B.follow, B.pinned, B.base = nil, false, nil, {}, nil, nil, nil
    local link = "|cff1eff00|Hitem:99001::::|h[포에버 장비]|h|r"
    local function buyout(id, amount) return { auctionID = id, buyoutAmount = amount, quantity = 1, itemLink = link } end
    local function bidOnly(id, bid, zero)            -- 즉시 구입가 없음(클라이언트에 따라 nil 또는 0)
        return { auctionID = id, bidAmount = bid, minBid = bid, buyoutAmount = zero and 0 or nil, quantity = 1,
            itemLink = link }
    end
    local function search(key, list)                 -- 그 아이템의 경매 목록이 온다
        AH.byKey[GS.KeyString(key)] = list
        fire("ITEM_SEARCH_RESULTS_UPDATED", key)
        runTimers()
    end

    -- 1) 새 스캔 뒤: 즉시 구입 최저가와 '입찰만 있음'은 요약 값이 같으면 남고, 살 경매가 없던 값은 지운다(10-2절 장비).
    ns.db.verifyDeals = false
    GS.checked = {}
    check("[매물] 스캔", GS.ScanGear() == true)
    answerGear()
    runTimers()
    local k51 = { itemID = 13856, itemLevel = 51, itemSuffix = 0 }
    local k99 = { itemID = 99001, itemLevel = 45, itemSuffix = 0 }
    local k7944 = { itemID = 7944, itemLevel = 48, itemSuffix = 0 }
    search(k51, { bidOnly(701, 100) })
    search(k99, {})
    search(k7944, { buyout(703, 40000), buyout(704, 41000) })
    check("입찰만 되는 매물·다 팔린 매물은 빠지고, 확인한 매물은 즉시 구입 최저가로", dealOf(13856, 51) == nil
        and dealOf(99001) == nil and dealOf(7944).price == 40000 and dealOf(7944).qty == 2 and dealOf(7944).checked)
    GS.ScanGear()
    answerGear()
    runTimers()
    check("새 스캔 뒤(요약 값 같음): 입찰만 되는 매물은 계속 빠지고, 확인한 최저가도 그대로", dealOf(13856, 51) == nil
        and dealOf(7944).price == 40000 and dealOf(7944).checked and ns.Panel.Deals().bidOnly == 1)
    check("새 스캔 뒤: 살 경매가 없던 매물은 다시 나옴(산 직후처럼 잠깐 비어 보였을 수 있다)", dealOf(99001) ~= nil
        and not dealOf(99001).checked and GS.checked["99001:45:0"] == nil)
    GS.rows["7944:48:0"].r.totalQuantity = 12                  -- 경매가 하나 더 올라옴(최저가는 그대로)
    GS.Dirty()
    check("요약 값(개수)이 바뀌면 확인한 값을 쓰지 않음", dealOf(7944).price == 38500 and not dealOf(7944).checked)
    GS.rows["7944:48:0"].r.totalQuantity = 11                  -- 장비 흉내(GEAR)의 줄이라 되돌린다
    for _, k in ipairs({ k51, k99, k7944 }) do AH.byKey[GS.KeyString(k)] = nil end

    -- 2) 입찰만 되는 경매뿐인 매물: 목록 맨 위에 섰다가 경매 목록을 받으면 빠진다. 섞여 있으면 즉시 구입 최저가로.
    local ev = ns.Valuation.EvaluateKnown(99001, 2, 4, 45)
    local keys, price = {}, {}
    GS.rows, GS.extra, GS.checked, GS.vfail, GS.oneSlot = {}, {}, {}, {}, false
    for i = 1, 8 do                                  -- 이익 큰 순 = 1 → 8. 1번은 입찰가 때문에 아주 싸 보인다
        keys[i] = { itemID = 99001, itemLevel = 45, itemSuffix = i }
        price[i] = i == 1 and 10 or math.floor(ev.value * (0.40 + 0.04 * i))
        GS.rows[GS.KeyString(keys[i])] = { r = { itemKey = keys[i], minPrice = price[i], totalQuantity = 2 },
            quality = 2, classID = 4 }
    end
    GS.Dirty()
    fire("DF_DEALS")
    runTimers()
    local function ksOf(i) return GS.KeyString(keys[i]) end
    local function listed(i)
        for _, d in ipairs(GS.Deals()) do if d.ks == ksOf(i) then return d end end
    end
    local function answer(i, list) search(keys[i], list) end
    local function busyFor(i)
        return Q.busy ~= nil and Q.busy.itemKey ~= nil and GS.KeyString(Q.busy.itemKey) == ksOf(i)
    end
    local function rowOf(i)
        for _, r in ipairs(panel.list.rows) do if r.item and r.item.ks == ksOf(i) then return r end end
    end
    check("입찰가 때문에 싸 보이는 매물이 맨 위(아직 확인 안 함)", GS.Deals()[1].ks == ksOf(1) and not GS.Deals()[1].checked)
    GameTooltip.lines = {}
    rowOf(1).scripts.OnEnter(rowOf(1))
    check("확인 안 한 매물 툴팁: 입찰만 되는 경매일 수 있다고 적음",
        table.concat(GameTooltip.lines, "\n"):find(L.DEAL_UNCHECKED, 1, true) ~= nil)
    answer(1, { bidOnly(801, 10), bidOnly(802, 20, true) })
    local deals = GS.Deals()
    check("경매 목록에 입찰만 되는 경매뿐이면 뺌(즉시 구입가 nil·0)", listed(1) == nil and deals.bidOnly == 1
        and GS.checked[ksOf(1)].bid == true and GS.checked[ksOf(1)].lo == nil, deals.bidOnly)
    check("매물 제목에 뺀 수", panel.dealsTitle.text:find("입찰만 1개 뺌", 1, true) ~= nil, panel.dealsTitle.text)
    local title = panel.dealsTitle
    title.GetUnboundedStringWidth = function() return 500 end
    title.GetWidth = function() return 366 end
    ns.Panel.RefreshDeals()
    check("제목 줄에 안 들어가면 뺀 수는 붙이지 않음(스캔 시각이 잘리지 않게)", title.text:find("입찰만", 1, true) == nil
        and title.text:find("이득 매물 7개", 1, true) ~= nil, title.text)
    rawset(title, "GetUnboundedStringWidth", nil)
    rawset(title, "GetWidth", nil)
    ns.Panel.RefreshDeals()
    check("들어가면 붙임", title.text:find("입찰만 1개 뺌", 1, true) ~= nil, title.text)
    answer(2, { bidOnly(811, 5), buyout(812, price[2] + 100), buyout(813, price[2] + 200) })
    local d2 = listed(2)
    check("입찰만 되는 경매가 섞여 있으면 즉시 구입 최저가로(개수는 살 수 있는 것만), 뺀 수에는 안 셈",
        d2 and d2.price == price[2] + 100 and d2.qty == 2 and d2.checked and GS.checked[ksOf(2)].bid == nil
        and GS.Deals().bidOnly == 1)
    AuctionHouseFrame.SearchBar = { GetLevelFilterRange = function() return 40, 50 end }
    answer(3, { bidOnly(821, 7) })
    check("기본 창의 레벨 필터가 켜져 있어도 입찰만 되는 경매가 보였으면 뺌", listed(3) == nil and GS.Deals().bidOnly == 2)
    AuctionHouseFrame.SearchBar = nil
    GS.rows[ksOf(1)].r.totalQuantity = 3             -- 경매가 새로 올라옴: 요약 값이 바뀜
    GS.Dirty()
    check("요약 값이 바뀌면 다시 나옴(확인 안 한 값으로)", listed(1) ~= nil and not listed(1).checked
        and GS.Deals().bidOnly == 1)
    GS.rows[ksOf(1)].r.totalQuantity = 2
    GS.Dirty()

    -- 3) 매물 확인: 목록 맨 위의 확인 안 한 매물부터 경매 목록을 알아서 하나씩 받는다.
    ns.db.verifyDeals = true
    GS.userAt = GetTime()
    check("방금 경매장에서 무언가 했으면 쉼", GS.VerifyStep() == false and Q.busy == nil)
    advance(GS.VERIFY_QUIET)
    local quietAt = GS.userAt
    check("조용해지면 맨 위의 확인 안 한 매물부터 확인 검색(우선순위 0.5)", GS.VerifyStep() == true and busyFor(4)
        and Q.busy.verify == true and Q.busy.prio == GS.VERIFY_PRIO and GS.vtask == Q.busy)
    check("확인 검색은 '방금 무언가 함'으로 세지 않음(경매장 함수 후킹)", GS.userAt == quietAt)
    check("확인은 한 번에 하나", GS.VerifyStep() == false and Q.Pending() == 1)
    runTimers()
    check("패널 진행 글: 확인한 수/맨 위 매물 수 · 뺀 수", panel.prices.text
        == string.format(L.VERIFY_FMT, 1, 6) .. " · " .. string.format(L.DEALS_BID_ONLY_FMT, 2), panel.prices.text)
    answer(4, { bidOnly(841, 30) })
    check("답이 오면 적고(입찰만 → 뺌) 곧 다음 매물을 확인", listed(4) == nil and busyFor(5) and Q.busy.verify
        and GS.Deals().bidOnly == 3)
    local log = ns.db.reqLog[#ns.db.reqLog]
    check("요청 기록에 확인 검색 표시(v)", log ~= nil and log.v == 1 and log.ok == 1 and log.k == "item")
    -- 답이 없으면 요청 줄이 한 번 더 보내고(1.5초 → 3초), 그래도 없으면 실패로 센다. 같은 요약 값으로 두 번이면 건너뜀.
    Q.busy.timer.fn()
    check("답이 없으면 한 번 더 보냄(3초 기다림)", busyFor(5) and Q.busy.tries == 2 and Q.busy.timer.delay == 3)
    Q.busy.timer.fn()
    runTimers()
    check("그래도 없으면 실패로 세고 다시 확인", GS.vfail[ksOf(5)] ~= nil and GS.vfail[ksOf(5)].count == 1
        and busyFor(5))
    Q.busy.timer.fn()
    Q.busy.timer.fn()
    runTimers()
    check("같은 요약 값으로 두 번 실패한 매물은 건너뜀", GS.vfail[ksOf(5)].count == 2 and busyFor(6))

    -- 4) 매물을 고르면 확인 검색은 비켜 준다(이미 보냈어도 답을 기다리지 않음). 다음 누름이 구매면 쉰다.
    ns.Panel.Select(listed(2))
    check("매물을 고르면 확인 검색을 빼고 고른 매물의 검색을 바로 보냄", busyFor(2) and not Q.busy.verify
        and Q.busy.prio == Q.PRIO_USER and Q.Pending() == 1 and GS.userAt == GetTime())
    GS.VerifyStep()
    check("빠진 확인 검색은 잊고, 방금 골랐으니 쉼", GS.vtask == nil and Q.Pending() == 1)
    answer(2, { bidOnly(811, 5), buyout(812, price[2] + 100), buyout(813, price[2] + 200) })
    check("고른 매물의 목록이 옴: 다음 누름은 구매", B.Next().kind == "buy" and Q.busy == nil)
    advance(GS.VERIFY_QUIET)
    check("다음 누름이 구매면 확인하지 않음(그때 경매장이 바쁘면 구매가 버려질 수 있다)", GS.VerifyStep() == false
        and Q.busy == nil)
    advance(GS.VERIFY_BUY_IDLE)
    check("한동안 누르지 않았으면 확인(지금 매물은 건너뜀)", GS.VerifyStep() == true and busyFor(6))

    -- 5) 확인 검색 때문에 지금 아이템의 경매 목록이 사라지는 클라이언트: 그 목록을 다시 받고, 그 뒤로는 지금 아이템이
    --    있는 동안 확인하지 않는다.
    local list2 = AH.byKey[ksOf(2)]
    AH.byKey[ksOf(2)] = nil                          -- 확인 검색의 답이 지금 아이템의 목록을 밀어냄
    answer(6, { buyout(861, price[6]) })
    check("지금 아이템의 목록이 사라졌으면 다시 받음", GS.oneSlot == true and busyFor(2) and not Q.busy.verify
        and listed(6) and listed(6).checked)
    answer(2, list2)
    GS.vfail = {}                                    -- 5번을 다시 확인할 차례로
    advance(GS.VERIFY_BUY_IDLE + 1)
    check("그 뒤로는 지금 아이템이 있는 동안 확인하지 않음", GS.VerifyStep() == false and Q.busy == nil)
    B.chosen = nil
    check("지금 아이템이 없으면 다시 확인", GS.VerifyStep() == true and busyFor(5))
    answer(5, { buyout(851, price[5]) })
    check("이어서 다음 매물", busyFor(7))
    answer(7, { buyout(871, price[7]) })
    answer(8, { bidOnly(881, 40) })
    local done, total = GS.VerifyProgress()
    check("맨 위 매물을 다 확인하면 멈추고 진행 글을 지움", Q.busy == nil and GS.vtask == nil and not GS.verifying
        and done == total and total == 4 and GS.StatusText() == nil and listed(8) == nil and GS.Deals().bidOnly == 4,
        done .. "/" .. total)

    -- 6) 이럴 때도 쉰다: 기본 창의 구매 화면·다른 탭, 구매 응답 대기, 장비 스캔 중, 요청 줄이 쉬거나 다른 검색이 있음, 끔.
    GS.rows[ksOf(5)].r.totalQuantity = 3             -- 경매가 새로 올라옴: 다시 확인할 차례
    GS.Dirty()
    advance(GS.VERIFY_QUIET)
    local function blocked(why)
        check("쉼: " .. why, GS.VerifyStep() == false and GS.vtask == nil)
    end
    local ahf = AuctionHouseFrame
    -- 기본 창을 보는 동안(v0.6.13): 확인 검색의 답이 오면 게임이 찾아보기 결과를 고쳐 다시 보내고, 기본 창은 목록 줄을
    -- 모두 다시 만들어 맨 위로 올린다(가리킨 줄의 툴팁이 깜빡임). 마우스가 기본 창 위에 있거나 목록을 내려 두었으면 쉰다.
    check("기본 창을 안 보면(마우스가 밖, 목록 맨 위) 보는 중이 아님", GS.Watching() == false)
    ahf.IsMouseOver = function() return true end
    check("마우스가 기본 창 위 → 보는 중", GS.Watching() == true)
    blocked("기본 창 위에 마우스(가리킨 줄의 툴팁이 깜빡이지 않게)")
    rawset(ahf, "IsMouseOver", nil)
    advance(GS.VERIFY_QUIET - 0.5)
    blocked("기본 창에서 마우스를 뗀 뒤 잠깐 더 쉼")
    advance(0.5)
    local box = { pct = 0.4 }
    function box:GetScrollPercentage() return self.pct end
    ahf.BrowseResultsFrame = { IsShown = function() return true end, ItemList = { ScrollBox = box } }
    check("찾아보기 목록을 내려 둠 → 보는 중", GS.Watching() == true)
    blocked("목록을 내려 둠(맨 위로 돌아가지 않게)")
    box.HasScrollableExtent = function() return false end
    check("넘길 만큼 길지 않은 목록은 내린 것으로 보지 않음", GS.Watching() == false)
    box.HasScrollableExtent, box.pct = nil, 0
    check("목록 맨 위면 보는 중이 아님", GS.Watching() == false)
    rawset(ahf, "BrowseResultsFrame", nil)
    advance(GS.VERIFY_QUIET)                         -- 아래 '쉼'이 위의 쉼 때문에 맞지 않게
    ahf.ItemBuyFrame = { IsShown = function() return true end }
    blocked("기본 창의 아이템 구매 화면")
    rawset(ahf, "ItemBuyFrame", nil)
    ahf.BrowseResultsFrame = { IsShown = function() return false end }
    blocked("찾아보기 목록이 안 보임(다른 애드온의 탭 등)")
    rawset(ahf, "BrowseResultsFrame", nil)
    ns.session.pending[4242] = 1
    blocked("구매 응답을 기다림")
    ns.session.pending = {}
    GS.state = "browsing"
    blocked("장비 스캔 중")
    GS.state = "idle"
    Q.Hold(2)
    blocked("요청 줄이 쉬는 중(바쁠 때 누른 구매)")
    Q.hold = nil
    ns.db.verifyDeals = false
    blocked("끔(/df verify off)")
    ns.db.verifyDeals = true
    ns.db.panel.shown = false
    blocked("경매장 패널을 꺼 둠(매물 목록을 안 씀)")
    ns.db.panel.shown = true
    Q.Add({ kind = "browse", prio = 1, send = function() end })
    blocked("요청 줄에 다른 검색이 있음")
    Q.Clear()
    Q.Add({ kind = "commodity", itemID = 5009, send = function() end })
    check("재료 검색만 있으면 확인(줄에서 재료 검색보다 먼저)", GS.VerifyStep() == true and Q.busy.kind == "commodity"
        and Q.list[1] == GS.vtask and busyFor(5) == false)
    local waiting = GS.vtask
    ahf.IsMouseOver = function() return true end
    check("기본 창을 보기 시작하면 아직 보내지 않은 확인 검색은 뺌(보낸 재료 검색은 그대로)",
        waiting ~= nil and GS.VerifyStep() == false and GS.vtask == nil and #Q.list == 0 and Q.busy ~= nil
        and Q.busy.kind == "commodity" and not GS.verifying)
    rawset(ahf, "IsMouseOver", nil)
    Q.Clear()
    GS.vtask = nil
    advance(GS.VERIFY_QUIET)
    check("다 괜찮으면 확인", GS.VerifyStep() == true and busyFor(5))
    answer(5, { buyout(852, price[5]) })

    -- 7) 기본 창·다른 애드온이 경매장에 요청을 보내면 잠깐 쉰다(경매장 함수 후킹).
    advance(GS.VERIFY_QUIET)
    C_AuctionHouse.SendSearchQuery(keys[7], Q.SORTS, true)
    check("다른 창의 경매장 요청 → 잠깐 쉼", GS.userAt == GetTime())

    -- 8) /df verify on|off (/df 확인)
    ns.RunCommand("verify off")
    check("/df verify off", ns.db.verifyDeals == false and chatHas(L.OPT_VERIFY .. ": 끔"))
    ns.RunCommand("확인 on")
    check("/df 확인 on", ns.db.verifyDeals == true and chatHas(L.OPT_VERIFY .. ": 켬"))

    Q.Clear()
    runTimers()
    GS.rows, GS.extra, GS.checked, GS.ownBrowse = saved.rows, saved.extra, saved.checked, saved.own
    GS.at, GS.done, GS.seen, GS.qualities, GS.classes = saved.at, saved.done, saved.seen, saved.qualities, saved.classes
    GS.startedAt, GS.house = saved.startedAt, saved.house
    GS.vfail, GS.vtask, GS.verifying, GS.oneSlot, GS.userAt, GS.lookAt = {}, nil, false, false, nil, nil
    GS.Dirty()
    for i = 1, 8 do AH.byKey[ksOf(i)] = nil end
    ns.db.verifyDeals, ns.db.reqLog, AH.items[99001] = verify0, log0, items99
    B.chosen, B.fromFrame, B.cursor, B.walked, B.follow, B.pinned, B.base = nil, false, nil, {}, nil, nil, nil
    ns.Fire("DF_DEALS")
    runTimers()
end

------------------------------------------------------------------ 11. 분해 큐
-- 이 절은 녹색만 채우는 흐름을 본다(파랑 칸은 기본으로 켜져 있어 여기서 끈다. 17절에서 다시 켠다).
ns.db.fill.blue = false
local function item(slot, id, guid, extra)
    local t = { itemID = id, hyperlink = linkOf(id), quality = ITEMS[id][2], guid = guid, stackCount = 1 }
    for k, v in pairs(extra or {}) do t[k] = v end
    BAGS[slot] = t
end
-- 접속 때 가방을 이미 읽었다: 처음 읽은 가방에 있던 아이템은 전부터 있던 것(시각 0)으로 본다(AH/Bought.lua).
-- 아래 G1~G6 은 그 뒤에, 10절에서 산 뒤에 가방에 들어온 것이다.
item(1, 4614, "G0")
ns.DEQueue.Invalidate()
ns.DEQueue.Index()
check("처음 읽은 가방에 있던 아이템은 전부터 있던 것(시각 0)", ns.char.seen.G0 == 0)
item(1, 16685, "G1")                                  -- 파란템: 기본 채우기에서 빠짐
item(2, 4614, "G2")                                   -- 게임이 분해를 막음
item(3, 13856, "G3", { isBound = true })              -- 대상(귀속)
item(4, 7944, "G4")                                   -- 대상(거래 가능)
item(5, 6125, "G5")                                   -- 속옷
item(6, 15325, "G6", { inSet = true, isBound = true }) -- 장비 구성: 빠짐
fire("BAG_UPDATE_DELAYED")
runTimers()
local DQ, DEF = ns.DEQueue, ns.DEFrame
local b = DEF.button
check("가방에서 채우기: 2개", DQ.Fill() == 2 and DQ.Count() == 2)
runTimers()
check("큐에 넣으면 가방 패널이 열림(가방이 닫혀 있으면 따로)", ns.BagPanel.IsShown() and ns.BagPanel.floating == true)
check("버튼이 큐 맨 앞(칸 3)을 겨눔", b.attrs.type == "spell" and b.attrs.spell == 13262 and b.attrs["target-slot"] == 3)
DQ.MoveToFront("G4")
runTimers()
check("순서를 바꾸면 버튼도 따라감(칸 4)", b.attrs["target-slot"] == 4)
DQ.Skip()
runTimers()
check("미루기: 지금 차례를 맨 뒤로(빠지지 않고)", DQ.List()[1].guid == "G3" and DQ.List()[2].guid == "G4"
    and DQ.Count() == 2 and b.attrs["target-slot"] == 3)
DQ.Clear()
ns.db.fill.boundOnly = true
check("귀속만 채우기", DQ.Fill() == 1 and DQ.List()[1].guid == "G3")
ns.db.fill.boundOnly = false
DQ.Clear()
DQ.Fill()
runTimers()

-- 분해 금지
ns.Protect.Set(7944, true)
runTimers()
check("금지하면 큐에서 빠짐", DQ.Count() == 1 and DQ.Pos("G4") == nil)
check("금지 아이템은 넣을 수 없음", select(2, ns.Disenchant.Check(0, 4)) == "protected")
check("금지 아이템은 채우기에서 빠짐", DQ.Fill() == 0)
check("금지 목록", #ns.Protect.List() == 1 and ns.Protect.List()[1] == 7944)
ns.Protect.Set(7944, false)
CURSOR = 15325
check("끌어 놓으면 금지 목록에", ns.ProtectFrame.TakeCursor() and ns.Protect.Is(15325) and CURSOR == nil)
ns.Protect.Set(15325, false)

-- 가방에서 Alt+클릭
MOD.alt = true
HandleModifiedItemClick(linkOf(7944), ItemLocation:CreateFromBagAndSlot(0, 4))
check("Alt+클릭: 큐에 넣기", DQ.Pos("G4") == 2)
HandleModifiedItemClick(linkOf(7944), ItemLocation:CreateFromBagAndSlot(0, 4))
check("Alt+클릭: 다시 누르면 빼기", DQ.Pos("G4") == nil)
HandleModifiedItemClick(linkOf(4614), ItemLocation:CreateFromBagAndSlot(0, 2))
check("Alt+클릭: 분해 불가는 이유를 알림", chatHas("큐에 넣을 수 없음") and DQ.Count() == 1)
MOD.alt = false
HandleModifiedItemClick(linkOf(7944), ItemLocation:CreateFromBagAndSlot(0, 4))
check("Alt 없이는 아무것도 안 함", DQ.Pos("G4") == nil)
MOD.alt = true
HandleModifiedItemClick(linkOf(7944), ItemLocation:CreateFromBagAndSlot(0, 4))
MOD.alt = false
runTimers()

-- 다른 주문이 대상을 기다리는 중(모닥불 설치 등): 이번 클릭은 분해하지 않고 알린다. 대상 지정 취소(SpellStopTargeting)는
-- 블리자드 전용이라 부르지 않는다(v0.6.3 까지 불러서 게임이 막고 "DustFlip이 … 차단되었습니다" 창이 떴다).
do
    local isT, stopT = SpellIsTargeting, SpellStopTargeting
    local stops = 0
    SpellIsTargeting = function() return true end
    SpellStopTargeting = function() stops = stops + 1 end
    b:Click("LeftButton", false)
    check("대상 지정 중: 분해하지 않고 알림, 블리자드 전용 함수는 부르지 않음", #SECURE_CASTS == 0 and stops == 0
        and chatHas("다른 주문이 대상을 기다리는 중"))
    SpellIsTargeting, SpellStopTargeting = isT, stopT
    runTimers()
    check("그 뒤 버튼은 다시 큐 맨 앞을 겨눔", b.attrs.type == "spell" and b.attrs.spell == 13262 and b.attrs["target-slot"] == 3)
end

-- 가방 정리로 G3 이 칸 3 → 칸 7 로 옮겨졌는데, 가방 이벤트가 오기 전에 버튼을 눌렀다.
BAGS[7], BAGS[3] = BAGS[3], nil
b:Click("LeftButton", true)
check("누를 때(down)는 시전하지 않음", #SECURE_CASTS == 0)
b:Click("LeftButton", false)
check("누르기 직전 다시 확인: 옮겨진 칸으로", #SECURE_CASTS == 1 and SECURE_CASTS[1].slot == 7 and SECURE_CASTS[1].spell == 13262)

-- 분해 완료 → 큐에서 빠지고 다음 아이템, 전리품 기록
BAGS[7].isLocked = true
fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast-1", 13262)
check("분해 끝 → 큐에서 빠짐", DQ.Pos("G3") == nil and DQ.Count() == 1)
check("세션 기록: 분해 1", ns.Stats.Summary().de == 1)
LOOT = { { link = "|Hitem:11176::::|h[꿈가루]|h", qty = 3 }, { link = linkOf(13856), qty = 1 } }
fire("LOOT_READY")
check("전리품: 재료만 셈", ns.Stats.Summary().mats[11176] == 3 and ns.Stats.Summary().mats[13856] == nil)
check("기본 창에서 산 아이템을 분해 → 구매가를 분해 기록으로", ns.Stats.Done()[1].cost == 12000
    and #ns.db.bought == 1 and ns.db.bought[1].id == 7944)
local rec1 = ns.Stats.Done()[1]
check("분해 기록: 무엇을(GUID)·템렙·기대값", #ns.Stats.Done() == 1 and rec1.id == 13856 and rec1.guid == "G3"
    and rec1.ilvl == 51 and near(rec1.expected, 14075, 5))
check("분해 기록: 나온 재료와 결과 골드(수수료 뺀 값)", rec1.mats and rec1.mats[11176] == 3
    and ns.Stats.MatsValue(rec1.mats) == math.floor(3 * 2400 * 0.95))
check("분해 기록: 그 순간의 시세와 기대값을 가격 기준마다", rec1.px and rec1.px[11176].min == 2400
    and rec1.px[11176].p10 == 2400 and rec1.px[11176].p20 == 2400 and rec1.ex and rec1.ex.p10 == rec1.expected
    and rec1.ex.min ~= nil and rec1.ex.p20 ~= nil)
LOOT = {}
BAGS[7] = nil
fire("LOOT_CLOSED")
fire("BAG_UPDATE_DELAYED")
runTimers()
check("다음 아이템(칸 4)을 겨눔", b.attrs.type == "spell" and b.attrs["target-slot"] == 4)

-- 전투
COMBAT = true
fire("PLAYER_REGEN_DISABLED")
check("전투 시작 → 버튼 비움", b.attrs.type == nil and b.attrs["target-slot"] == nil)
DEF.Aim()
check("전투 중에는 다시 겨누지 않음", b.attrs.type == nil)
local casts = #SECURE_CASTS
b:Click("LeftButton", false)
check("전투 중 클릭은 아무것도 안 함", #SECURE_CASTS == casts and chatHas("전투 중 분해 멈춤"))
COMBAT = false
fire("PLAYER_REGEN_ENABLED")
runTimers()
check("전투 끝 → 다시 겨눔", b.attrs.type == "spell" and b.attrs["target-slot"] == 4)

-- 바쁠 때(시전 중, 전리품 창)
CASTING = "Hearthstone"
b:Click("LeftButton", false)
check("시전 중 클릭은 건너뜀", #SECURE_CASTS == casts)
CASTING = nil
runTimers()
check("다시 겨눔", b.attrs.type == "spell")
LootFrame.shown = true
b:Click("LeftButton", false)
check("전리품 창이 열려 있으면 건너뜀", #SECURE_CASTS == casts and chatHas("전리품을 먼저"))
LootFrame.shown = false
runTimers()

-- 게임이 분해를 거부
b:Click("LeftButton", false)
check("칸 4 분해 시도", #SECURE_CASTS == casts + 1 and SECURE_CASTS[#SECURE_CASTS].slot == 4)
fire("UI_ERROR_MESSAGE", 50, SPELL_FAILED_CANT_BE_DISENCHANTED)
check("게임이 거부 → 큐에서 빼고 기억", DQ.Pos("G4") == nil and ns.db.learnedNoDE[7944] == true)
check("기억한 아이템은 분해 불가로", ns.Valuation.CanDisenchant(7944) == false)
ns.db.learnedNoDE[7944] = nil
DQ.Add(0, 4)
runTimers()
b:Click("LeftButton", false)
fire("UI_ERROR_MESSAGE", 51, SPELL_FAILED_CANT_BE_DISENCHANTED_SKILL)
check("숙련도 부족 → 빼고 이번 접속 동안 채우기에서 제외", DQ.Pos("G4") == nil and DQ.skillSkip[7944] and DQ.Fill() == 0)
DQ.skillSkip[7944] = nil

-- 비전 수거기: 이름과 아이콘
check("비전 수거기 아이콘(버프 주문 아이콘으로 대체)", ns.Disenchant.SalvagerIcon() == 4620670
    and ns.Disenchant.SalvagerTag(14) == "|T4620670:14:14|t ")
local bpf = ns.BagPanel.frame
check("가방 패널에 비전 수거기 아이콘", bpf.salvIcon and bpf.salvIcon.texture == 4620670)
AURAS = {}
DEF.PaintSalvagerRow(bpf)
check("버프 없음: '비전 수거기' 이름으로", bpf.buff.text == "비전 수거기 버프 없음", bpf.buff.text)

-- 비전 수거기 버프와 비밀값
AURAS = { { spellId = 1283701, expirationTime = SECRET } }
check("남은 시간이 비밀값이면 nil(오류 없음)", ns.Disenchant.SalvagerAura() ~= nil and ns.Disenchant.SalvagerLeft() == nil)
AURAS = { { spellId = SECRET, name = SECRET } }
check("비밀값 오라는 건너뜀", ns.Disenchant.SalvagerAura() == nil)
AURAS = { { spellId = 1283701, name = "Boosted Disenchanting", expirationTime = now + 600 } }
check("버프 남은 시간", near(ns.Disenchant.SalvagerLeft(), 600, 0.01))
ns.db.deRequireBuff = true
AURAS = {}
DQ.Add(0, 4)
runTimers()
check("버프 없으면 잠김", b.attrs.type == nil)
AURAS = { { spellId = 1283701, expirationTime = now + 600 } }
DEF.Aim()
check("버프 있으면 풀림", b.attrs.type == "spell")
ns.db.deRequireBuff = false

-- 가방에서 없어진 아이템
BAGS[4] = nil
fire("BAG_UPDATE_DELAYED")
runTimers()
check("가방에서 없어진 아이템은 큐에서 빠짐", DQ.Count() == 0)
check("큐가 비면 버튼 비움", b.attrs.type == nil)

-- 착용 중인 아이템은 어떤 경우에도 분해하지 않는다(v0.6.8). 막 착용해서 가방 이벤트가 오기 전처럼 같은 아이템이 가방
-- 칸 기록과 착용 칸에 함께 보이는 순간에도, 큐에 있던 아이템을 착용했을 때도. 보안 버튼은 가방 번호 없이 칸 번호만
-- 있으면 착용 칸을 겨누므로, 늘 둘을 함께 두고 누르기 직전에 다시 본다.
do
    item(3, 13856, "G7")
    item(4, 7944, "G8")
    fire("BAG_UPDATE_DELAYED")
    runTimers()
    check("가방 칸만 분해 대상(착용 칸·은행·없는 칸은 아님)", ns.IsBagSlot(0, 3) and not ns.IsBagSlot(0, 9)
        and not ns.IsBagSlot(-1, 3) and not ns.IsBagSlot(nil, 16) and not ns.IsBagSlot(0, 2.5)
        and select(2, ns.Disenchant.Check(-1, 3)) == "notbag" and select(2, ns.Disenchant.Check(nil, 16)) == "notbag")
    DQ.Add(0, 3)
    DQ.Add(0, 4)
    runTimers()
    check("겨눌 때는 늘 가방 번호와 칸을 함께", b.attrs.type == "spell" and b.attrs["target-bag"] == 0
        and b.attrs["target-slot"] == 3)
    -- 큐에 있던 아이템(G7)을 착용했다: 큐에서 빼고 알린다. 버튼은 다음 아이템으로.
    EQUIPPED[16] = { guid = "G7" }
    fire("PLAYER_EQUIPMENT_CHANGED", 16, false)
    runTimers()
    check("큐에 있던 아이템을 착용하면 큐에서 빼고 알림", DQ.Pos("G7") == nil and DQ.Pos("G8") == 1
        and chatHas("착용해서 큐에서 뺌") and b.attrs["target-bag"] == 0
        and b.attrs["target-slot"] == 4)
    local ok, why = DQ.Add(0, 3)
    check("착용 중인 아이템은 큐에 넣을 수 없음", not ok and why == "equipped" and DQ.Pos("G7") == nil
        and chatHas("(착용 중인 아이템)"))
    check("가방 채우기에서도 빠짐", (function()
        DQ.Fill()
        return DQ.Pos("G7") == nil
    end)())
    -- 착용 알림을 놓쳤어도 겨누기 전에 본다.
    EQUIPPED[11] = { guid = "G8" }
    ns.ForgetEquipped()
    DEF.Aim()
    check("착용 중인 아이템은 겨누지 않음(알림이 없어도)", b.attrs.type == nil and b.attrs["target-slot"] == nil
        and b.attrs["target-bag"] == nil)
    local casts0 = #SECURE_CASTS
    b:Click("LeftButton", false)
    check("눌러도 분해하지 않음", #SECURE_CASTS == casts0)
    -- 겨눈 뒤에 착용했다(알림 전): 누르기 직전 확인에서 버튼을 비운다.
    EQUIPPED[11] = nil
    ns.ForgetEquipped()
    DEF.Aim()
    check("다시 겨눔(칸 4)", b.attrs.type == "spell" and b.attrs["target-slot"] == 4)
    EQUIPPED[11] = { guid = "G8" }
    ns.ForgetEquipped()
    b:Click("LeftButton", false)
    runTimers()
    check("누르기 직전에 착용 중이면 분해하지 않고 버튼을 비움", #SECURE_CASTS == casts0 and b.attrs.type == nil)
    -- Alt+클릭: 캐릭터 창의 착용 칸은 무시한다. 마우스 아래 칸으로 찾을 때는 그 칸의 아이템이 누른 아이템일 때만.
    EQUIPPED = {}
    ns.ForgetEquipped()
    DQ.Clear()
    MOD.alt = true
    HandleModifiedItemClick(linkOf(13856), ItemLocation:CreateFromEquipmentSlot(16))
    check("Alt+클릭: 착용 칸의 아이템은 무시", DQ.Count() == 0)
    local foci = GetMouseFoci
    local slotUnder = 3
    GetMouseFoci = function()
        return { { GetBagID = function() return 0 end, GetID = function() return slotUnder end } }
    end
    HandleModifiedItemClick(linkOf(7944), nil)          -- 마우스 아래 칸(3)에는 다른 아이템(13856)
    check("Alt+클릭: 마우스 아래 칸의 아이템이 누른 아이템과 다르면 무시", DQ.Count() == 0)
    HandleModifiedItemClick(linkOf(13856), nil)
    check("Alt+클릭: 마우스 아래 가방 칸의 아이템이 맞으면 큐에", DQ.Pos("G7") == 1)
    slotUnder = 16
    HandleModifiedItemClick(linkOf(13856), nil)
    check("Alt+클릭: 가방에 없는 칸 번호(착용 칸 번호)는 무시", DQ.Count() == 1)
    GetMouseFoci = foci
    MOD.alt = false
    DQ.Clear()
    BAGS[3], BAGS[4] = nil, nil
    fire("BAG_UPDATE_DELAYED")
    runTimers()
end

------------------------------------------------------------------ 12. 세션 기록(GPH)과 큐 예상
local s = ns.Stats.Summary()
local mats = math.floor(3 * 2400 * 0.95)
check("세션: 실제 재료 값", s and s.actual == mats, s and s.actual)
check("세션: 기대값", s and near(s.expected, 14075, 5), s and s.expected)
-- 순이익은 분해한 아이템의 구매가만 뺀다(산 레이피어 3.65g 은 아직 분해하지 않아 빼지 않음).
check("세션: 구매가 = 분해한 아이템 중 경매장에서 산 것", s and s.cost == 12000 and s.costCount == 1, s and s.cost)
check("세션: 순이익 = 재료 - 구매가", s and s.net == mats - 12000, s and s.net)
check("세션: GPH = 순이익 ÷ 시간", s and s.seconds >= 60 and s.gph == math.floor((mats - 12000) * 3600 / s.seconds)
    and s.grossGph == math.floor(mats * 3600 / s.seconds), s and s.gph)
check("세션: 경매장 구매는 아직 분해 안 한 것까지 따로", s and s.spent == 48500 and s.bought == 2)
check("세션 한 줄: 순이익과 시간당", ns.DEFrame.StatsLine() == string.format("세션 1개 · 순이익 %s · 시간당 %s",
    ns.Gold(mats - 12000, true), ns.Gold(s.gph, true)), ns.DEFrame.StatsLine())
GameTooltip.lines = {}
ns.DEFrame.StatsTooltip(UIParent)
local stip = table.concat(GameTooltip.lines, "\n")
check("세션 툴팁: 구매가·순이익·시간당 순이익·재료 시간당·경매장 구매", stip:find("분해한 아이템 구매가 | 1g20s00c (1개)", 1, true)
    and stip:find("시간당 순이익(GPH) | ", 1, true) and stip:find("재료 시간당(구매가 빼기 전) | ", 1, true)
    and stip:find("이번 세션 경매장 구매 | 4g85s00c (2건)", 1, true), stip)
-- 방금 분해한 아이템(G3)은 가방에서 사라지기 전까지 다시 큐에 들어오지 않는다.
item(3, 13856, "G3", { isBound = true })
fire("BAG_UPDATE_DELAYED")
check("방금 분해한 아이템은 다시 안 들어옴", DQ.Fill() == 0)
-- 새로 얻은 같은 아이템은 GUID 가 다르다.
item(3, 13856, "G7", { isBound = true })
item(4, 7944, "G4")
fire("BAG_UPDATE_DELAYED")
DQ.Fill()
runTimers()
local fc = ns.Stats.Forecast()
check("큐 예상: 2개와 값", fc.count == 2 and near(fc.value, 14075 + 43844, 10), fc.value)
check("큐 예상: 결과 확률 합 = 1", near(fc.odds.dust + fc.odds.essence + fc.odds.shard, 1, 1e-9))
check("큐 예상: 시간", fc.seconds == 2 * ns.Stats.PACE)
do
    GameTooltip.lines = {}
    ns.DEFrame.ForecastTooltip(UIParent)
    local fctip = table.concat(GameTooltip.lines, "\n")
    -- 방어구(가루 75%)와 무기(가루 20%)의 평균: 정수로 반올림하면 48% · 48% · 5%로 합이 101%였다(v0.6.15부터 소수 한 자리)
    check("큐 예상 툴팁: 결과 확률 평균을 소수 한 자리까지", fctip:find("가루 47.5% · 정수 47.5% · 결정 5%", 1, true) ~= nil,
        fctip)
end
ns.RunCommand("stats")
check("/df stats", chatHas("세션: 분해 1개"))
ns.RunCommand("stats reset")
check("/df stats reset", ns.char.stats == nil and ns.Stats.Summary() == nil)
-- 전리품 창이 분해 완료 신호보다 먼저 와도 센다(클라이언트가 어느 순서로 보낼지 모르므로).
LOOT = { { link = "|Hitem:16204::::|h[환영 가루]|h", qty = 2 } }
fire("LOOT_READY")
LOOT = {}
advance(0.3)
ns.Stats.OnDisenchant(13856, linkOf(13856))
check("전리품이 먼저 와도 셈", ns.Stats.Summary().mats[16204] == 2 and ns.Stats.awaitLoot == nil)
check("먼저 온 전리품도 분해 기록에", ns.Stats.Done()[1].mats and ns.Stats.Done()[1].mats[16204] == 2)
-- 분해 전에 열었던 다른 전리품(시전 3초보다 앞)은 섞이지 않는다.
LOOT = { { link = "|Hitem:16204::::|h[환영 가루]|h", qty = 5 } }
fire("LOOT_READY")
LOOT = {}
advance(3.5)
ns.Stats.OnDisenchant(13856, linkOf(13856))
check("시전 전에 연 전리품은 안 셈", ns.Stats.Summary().mats[16204] == 2)
check("시전 전에 연 전리품은 분해 기록에도 안 붙음", ns.Stats.Done()[2].mats == nil)
LOOT = { { link = "|Hitem:11176::::|h[꿈가루]|h", qty = 1 } }
fire("LOOT_READY")
LOOT = {}
check("분해 뒤에 열린 전리품은 그 분해의 기록에", ns.Stats.Done()[2].mats and ns.Stats.Done()[2].mats[11176] == 1)
for _ = 1, 105 do ns.Stats.OnDisenchant(13856, linkOf(13856)) end
check("가방 패널의 분해 완료는 이번 세션의 최근 100개만", #ns.Stats.Done() == 100 and ns.Stats.Summary().de == 107)
local logged = #ns.Log.List()
ns.Stats.Reset()
check("[초기화]: 세션의 분해 완료는 비우고 분해 기록은 남김", #ns.Stats.Done() == 0 and #ns.Log.List() == logged
    and logged >= 108)

------------------------------------------------------------------ 12-2. 구매가를 가방 아이템에 붙이기
-- 산 아이템은 우편으로 와서 경매 번호로는 어느 아이템인지 모른다: 같은 아이템(ID·이름)에 오래 산 것부터 붙인다.
do
    local Bo = ns.Bought
    local saved = ns.db.bought
    ns.db.bought = {}
    local beast = "|cff1eff00|Hitem:7944::::|h[야수의 레이피어]|h|r"       -- 접미사가 다른 같은 ID
    Bo.Add({ id = 13856, link = linkOf(13856), total = 9000 })
    Bo.Add({ id = 13856, link = linkOf(13856), total = 9500 })
    Bo.Add({ id = 7944, link = beast, total = 30000 })
    local index = {
        A = { guid = "A", bag = 0, slot = 2, id = 13856, link = linkOf(13856) },
        B = { guid = "B", bag = 0, slot = 1, id = 13856, link = linkOf(13856) },
        C = { guid = "C", bag = 0, slot = 3, id = 7944, link = linkOf(7944) },
        D = { guid = "D", bag = 0, slot = 0, id = 13856, link = linkOf(13856) },     -- 방금 분해해서 남아 있음
    }
    local costs = Bo.Assign(index, { D = true })
    check("구매가 붙이기: 오래 산 것부터 가방 칸 순서대로, 이름(접미사)이 다르면 안 붙임, 방금 분해한 것은 건너뜀",
        costs.B == 9000 and costs.A == 9500 and costs.C == nil and costs.D == nil)
    check("한 번 붙인 구매는 그대로(GUID)", Bo.Assign(index).B == 9000 and Bo.Assign(index).A == 9500)
    index.B.id = 16685                                  -- 칸 식별자에 다른 아이템이 왔다
    check("붙인 자리에 다른 아이템이 오면 떼어 냄", Bo.Assign(index, { D = true }).B == nil
        and ns.db.bought[1].guid == nil)
    check("떼어 낸 구매는 같은 아이템이 오면 다시 붙음", Bo.Assign(index).D == 9000 and ns.db.bought[1].guid == "D")
    ns.db.bought[1].guid = nil
    index.B.id = 13856
    check("분해하면 그 아이템의 구매가를 꺼냄", Bo.Take("A", 13856, linkOf(13856)) == 9500 and #ns.db.bought == 2)
    check("GUID 를 모르면 같은 아이템(ID·이름)의 안 붙은 구매", Bo.Take(nil, 7944, beast) == 30000)
    check("산 아이템이 아니면 구매가 없음", Bo.Take("Z", 16685, linkOf(16685)) == nil and #ns.db.bought == 1)
    ns.db.bought[#ns.db.bought + 1] = { id = 15325, price = 1, t = time() - 31 * 86400 }
    Bo.Prune()
    check("분해하지 않은 채 30일이 지난 구매는 지움", #ns.db.bought == 1 and ns.db.bought[1].id == 13856)
    ns.db.bought = saved
end

------------------------------------------------------------------ 12-3. 산 뒤에 가방에 들어온 아이템에만, 우편함에서 꺼낸 낙찰품
-- v0.6.2: 구매가를 같은 아이템(ID·이름)이면 전에 있던 것에도 붙여서, 새로 산 것이 "-"로 보였다. 이제 산 뒤에 가방에
-- 들어온 아이템에만 붙인다. 그리고 우편함에서 "경매 낙찰" 우편을 꺼낼 때 청구서의 낸 금액을 읽어, 살 때 못 적은
-- 구매(다른 창·애드온, 경매장을 닫은 뒤 끝난 구매, 기능을 깔기 전에 사서 우편함에 남은 것)도 적는다.
do
    local Bo, DQ = ns.Bought, ns.DEQueue
    local bought0, seen0, bags0, diag0 = ns.db.bought, ns.char.seen, BAGS, ns.db.boughtDiag
    ns.db.bought, ns.char.seen, BAGS, ns.db.boughtDiag = {}, {}, {}, {}
    local beast = "|cff1eff00|Hitem:7944::::|h[야수의 레이피어]|h|r"
    local function put(slot, id, guid, link)
        BAGS[slot] = { itemID = id, hyperlink = link or linkOf(id), quality = 2, guid = guid, stackCount = 1 }
        DQ.Invalidate()
        return DQ.Index()
    end
    local function costs() return Bo.Assign(DQ.Index(), {}) end
    -- 0) 업그레이드: 예전 버전이 적은, 아직 우편함에 있는 구매. 처음 읽은 가방의 같은 아이템은 전부터 있던 것이라 붙지 않는다.
    ns.db.bought[1] = { id = 13856, name = "룬매듭 허리띠", price = 8000, t = time() - 100 }
    put(1, 13856, "OLD")                                    -- 전부터 있던 룬매듭 허리띠(구매가 모름)
    check("처음 읽은 가방(업그레이드 직후)의 아이템에는 예전에 적은 구매를 붙이지 않음",
        ns.char.seen.OLD == 0 and costs().OLD == nil and ns.db.bought[1].guid == nil)
    check("그 아이템을 분해해도 그 구매를 꺼내지 않음", Bo.Take("OLD", 13856, linkOf(13856)) == nil and #ns.db.bought == 1)
    ns.db.bought = {}
    -- 1) 산 뒤에 들어온 아이템에만 붙인다
    advance(60)
    Bo.Add({ id = 13856, link = linkOf(13856), total = 9000 })
    check("전부터 있던 같은 아이템에는 붙이지 않음", costs().OLD == nil and ns.db.bought[1].guid == nil)
    check("전부터 있던 것을 분해해도 산 것(아직 우편함)의 구매가를 꺼내지 않음",
        Bo.Take("OLD", 13856, linkOf(13856)) == nil and #ns.db.bought == 1)
    advance(30)
    put(2, 13856, "NEW")                                    -- 산 것이 우편으로 와서 가방에 들어옴
    local c = costs()
    check("산 뒤에 들어온 아이템에 붙임", c.NEW == 9000 and c.OLD == nil and ns.db.bought[1].guid == "NEW")
    check("전부터 있던 것을 분해하면 그 구매를 꺼내지 않음", Bo.Take("OLD", 13856, linkOf(13856)) == nil
        and #ns.db.bought == 1)
    check("산 것을 분해하면 꺼냄", Bo.Take("NEW", 13856, linkOf(13856)) == 9000 and #ns.db.bought == 0)
    BAGS = {}
    DQ.Invalidate()
    DQ.Index()

    -- 2) 우편함에서 꺼낸 낙찰품: 살 때 적은 구매가 있으면 그것을 붙이고, 없으면 청구서로 새로 적는다
    advance(10)
    Bo.Add({ id = 7944, link = beast, total = 30000 })      -- 살 때 적은 구매
    MAIL[1] = { kind = "buyer", itemName = "야수의 레이피어", bid = 30000, id = 7944, link = beast }
    MAIL[2] = { kind = "buyer", itemName = "원소술사 허리띠", bid = 21000, id = 16685, link = linkOf(16685) }
    MAIL[3] = { kind = "seller", itemName = "룬매듭 허리띠", bid = 9000, id = 13856, link = linkOf(13856) }
    advance(5)
    TakeInboxItem(1, 1)
    AutoLootMailItem(2)
    TakeInboxItem(3, 1)
    check("꺼낸 경매 낙찰 우편 2개를 기억(판매 대금 우편은 아님)", #Bo.arrivals == 2 and #MAIL_TAKEN == 3)
    advance(1)
    BAGS[3] = { itemID = 7944, hyperlink = beast, quality = 2, guid = "R1", stackCount = 1 }
    BAGS[4] = { itemID = 16685, hyperlink = linkOf(16685), quality = 3, guid = "E1", stackCount = 1 }
    fire("BAG_UPDATE_DELAYED")
    runTimers()
    local b1, b2 = ns.db.bought[1] or {}, ns.db.bought[2] or {}
    check("가방에 들어오면 바로 붙임: 살 때 적은 구매는 그대로 붙이고 두 번 적지 않음",
        #ns.db.bought == 2 and b1.guid == "R1" and b1.mailed and #Bo.arrivals == 0)
    check("살 때 못 적은 구매는 청구서의 낸 금액으로 적음", b2.id == 16685 and b2.guid == "E1"
        and b2.price == 21000 and b2.name == "원소술사 허리띠")
    c = costs()
    check("가방 패널 구매가에 둘 다", c.R1 == 30000 and c.E1 == 21000)
    check("진단 숫자", ns.db.boughtDiag.mailTakes == 2 and ns.db.boughtDiag.mailMatched == 1
        and ns.db.boughtDiag.mailAdded == 1)
    -- 가방이 가득 차서 못 꺼냄 → 기다리다 잊음. 다시 꺼내면 그때 적음(두 번 적지 않음).
    MAIL[4] = { kind = "buyer", itemName = "명사수 화승총", bid = 64000, id = 15325, link = linkOf(15325) }
    TakeInboxItem(4, 1)
    advance(Bo.ARRIVAL_WAIT + 1)
    put(5, 13856, "X1")
    check("들어오지 않은 낙찰품은 잊음", #Bo.arrivals == 0 and #ns.db.bought == 2)
    TakeInboxItem(4, 1)
    advance(1)
    put(6, 15325, "G1")
    local b3 = ns.db.bought[3] or {}
    check("다시 꺼내 들어오면 그때 적음", #ns.db.bought == 3 and b3.guid == "G1" and b3.price == 64000)
    -- 예전 버전이 전부터 있던 아이템에 잘못 붙인 구매: 그 낙찰품이 들어오면 옮겨 붙이고 두 번 적지 않음
    advance(10)
    local wrong = { id = 13856, name = "룬매듭 허리띠", price = 9500, t = time(), guid = "X1" }
    ns.db.bought[#ns.db.bought + 1] = wrong
    MAIL[5] = { kind = "buyer", itemName = "룬매듭 허리띠", bid = 9500, id = 13856, link = linkOf(13856) }
    advance(5)
    TakeInboxItem(5, 1)
    advance(1)
    put(7, 13856, "X2")
    check("잘못 붙은 구매는 산 아이템으로 옮김", wrong.guid == "X2" and #ns.db.bought == 4)
    -- 같은 아이템·같은 값의 구매가 둘(예전 버전이 전부터 있던 것에 붙인 것, 아직 안 붙은 것): 안 붙은 것을 먼저 붙인다
    advance(10)
    local stale = { id = 13856, name = "룬매듭 허리띠", price = 7000, t = time() - 5, guid = "X1" }
    local open = { id = 13856, name = "룬매듭 허리띠", price = 7000, t = time() - 5 }
    ns.db.bought[#ns.db.bought + 1] = stale
    ns.db.bought[#ns.db.bought + 1] = open
    MAIL[6] = { kind = "buyer", itemName = "룬매듭 허리띠", bid = 7000, id = 13856, link = linkOf(13856) }
    TakeInboxItem(6, 1)
    advance(1)
    put(8, 13856, "X4")
    check("같은 값의 구매가 둘이면 안 붙은 구매를 먼저 붙임", open.guid == "X4" and stale.guid == "X1"
        and #ns.db.bought == 6)

    -- 3) 다른 창에서 산 경매: 결과에 아이템 키가 없어도, 지금 열린 아이템이 아니어도 최근 검색에서 찾는다
    local B = ns.Buy
    local k = { itemID = 15325, itemLevel = 60, itemSuffix = 0 }
    AH.byKey[GS.KeyString(k)] = { { auctionID = 901, buyoutAmount = 70000, quantity = 1, itemLink = linkOf(15325) } }
    fire("ITEM_SEARCH_RESULTS_UPDATED", k)
    B.chosen = nil
    local n = #ns.db.bought
    C_AuctionHouse.PlaceBid(901, 70000)
    fire("AUCTION_HOUSE_CLOSED")
    fire("AUCTION_HOUSE_PURCHASE_COMPLETED", 901)
    check("다른 창에서 산 경매를 최근 검색 결과에서 찾고, 경매장을 닫은 뒤 완료돼도 적음", #ns.db.bought == n + 1
        and ns.db.bought[n + 1].id == 15325 and ns.db.bought[n + 1].price == 70000)
    fire("AUCTION_HOUSE_SHOW")
    runTimers()
    AH.byKey = {}

    ns.db.bought, ns.char.seen, BAGS, ns.db.boughtDiag = bought0, seen0, bags0, diag0
    MAIL, MAIL_TAKEN = {}, {}
    DQ.Invalidate()
    DQ.Index()
    runTimers()
end

------------------------------------------------------------------ 12-4. 계정 공통 구매 기록과 추정 구매가(v0.6.12)
-- 0.6.11 까지는 구매를 캐릭터마다 적어서, 부캐로 사서 우편으로 보낸 아이템은 받은 캐릭터에서 "-"였다(저장값: 구매가
-- 없이 분해한 135개 중 71개가 부캐가 산 아이템). 이제 계정 공통 목록에 적고, 아이템 GUID(우편으로 보내도 그대로)로 찾는다.
do
    local Bo, DQ = ns.Bought, ns.DEQueue
    local bought0, seen0 = ns.db.bought, ns.char.seen
    -- 1) 캐릭터에 남은 예전 목록은 접속할 때 공통 목록으로(산 시각 순, 이 캐릭터 이름)
    ns.db.bought = { { id = 13856, name = "룬매듭 허리띠", price = 9000, t = time() - 50, who = "부캐" } }
    ns.char.bought = {
        { id = 7944, name = "눈부신 미스릴 레이피어", price = 30000, t = time() - 100, guid = "OLD1" },
        { id = 7944, name = "눈부신 미스릴 레이피어", price = 31000, t = time() - 10 },
    }
    local moved = Bo.Adopt()
    local l = ns.db.bought
    check("0.6.11 까지 캐릭터에 적던 구매를 계정 공통 목록으로(산 시각 순, 이 캐릭터 이름)", moved == 2
        and rawget(ns.char, "bought") == nil and #l == 3 and l[1].price == 30000 and l[1].guid == "OLD1"
        and l[1].who == "가죽마부" and l[2].who == "부캐" and l[3].price == 31000 and l[3].who == "가죽마부")
    check("옮길 것이 없으면 그대로", Bo.Adopt() == 0 and #ns.db.bought == 3)
    Bo.Add({ id = 16685, link = linkOf(16685), total = 21000 })
    check("새로 산 것에도 산 캐릭터 이름", ns.db.bought[4].who == "가죽마부" and ns.db.bought[4].price == 21000)

    -- 2) 부캐가 자기 가방에서 GUID 를 붙인 구매: 우편으로 받은 이 캐릭터의 가방에서 같은 GUID 로 찾는다
    ns.db.bought = { { id = 7944, name = "눈부신 미스릴 레이피어", price = 25000, t = time() - 600, guid = "ALT1",
        who = "부캐" } }
    ns.char.seen = { ALT1 = time() - 60 }
    local index = { ALT1 = { guid = "ALT1", bag = 0, slot = 1, id = 7944, link = linkOf(7944) } }
    local costs, recs = Bo.Assign(index, {})
    check("부캐가 사서 보낸 아이템(GUID 그대로)에 그 구매가와 산 캐릭터", costs.ALT1 == 25000 and recs.ALT1
        and recs.ALT1.who == "부캐")
    check("분해하면 그 구매를 꺼냄", Bo.Take("ALT1", 7944, linkOf(7944)) == 25000 and #ns.db.bought == 0)
    -- 부캐가 아직 GUID 를 못 붙인 구매(짝 없음)도 산 뒤에 이 캐릭터 가방에 들어온 같은 아이템에 붙는다
    ns.db.bought = { { id = 7944, name = "눈부신 미스릴 레이피어", price = 26000, t = time() - 300, who = "부캐" } }
    ns.char.seen = { OLD7 = time() - 900, ALT2 = time() - 10 }
    index = { OLD7 = { guid = "OLD7", bag = 0, slot = 1, id = 7944, link = linkOf(7944) },
        ALT2 = { guid = "ALT2", bag = 0, slot = 2, id = 7944, link = linkOf(7944) } }
    costs = Bo.Assign(index, {})
    check("부캐의 짝 없는 구매: 산 뒤에 들어온 같은 아이템에만", costs.ALT2 == 26000 and costs.OLD7 == nil
        and ns.db.bought[1].guid == "ALT2")

    -- 3) 추정 기준: 아이템마다 가장 최근에 산 값, 최근 산 아이템의 구매가 합 ÷ 기대값 합
    local log0, stats0, seq0 = ns.char.log, ns.char.stats, ns.char.sessionSeq
    ns.db.bought, ns.char.log = {}, {}
    local function logged(id, cost, ev, t, extra)
        local r = { t = t, id = id, link = linkOf(id), cost = cost, ex = { min = ev, p10 = ev, p20 = ev }, expected = ev }
        for k, v in pairs(extra or {}) do r[k] = v end
        ns.Log.Add(r)
        return r
    end
    for i = 1, 19 do logged(16685, 7000, 10000, time() - 1000 + i) end
    local b = Bo.Basis()
    check("추정 기준: 실제 구매가가 있는 분해 기록이 20개보다 적으면 비율 없음", b.ratio == nil and b.n == 19
        and b.last[16685].price == 7000)
    check("비율이 없으면 같은 아이템 값으로만 추정", Bo.Estimate(b, { id = 7944 }, 20000) == nil
        and Bo.Estimate(b, { id = 16685 }, 20000) == 7000)
    logged(15325, 13000, 10000, time() - 500)
    b = Bo.Basis()
    -- (19 × 7000 + 13000) ÷ (20 × 10000) = 0.73
    check("추정 비율 = 최근 산 아이템의 구매가 합 ÷ 기대값 합", near(b.ratio, 0.73, 1e-9) and b.n == 20, b.ratio)
    logged(13856, nil, 10000, time() - 400, { estCost = 99999 })
    logged(13856, nil, 10000, time() - 300)                       -- 직접 얻은 아이템(구매가 없음)
    b = Bo.Basis()
    check("추정한 구매가와 구매가가 없는 기록은 기준에 넣지 않음", b.n == 20 and b.last[13856] == nil
        and near(b.ratio, 0.73, 1e-9))
    local est, by = Bo.Estimate(b, { id = 7944, bound = false }, 20000)
    check("같은 아이템을 산 값이 없으면 기대값 × 비율", est == math.floor(20000 * 0.73 + 0.5) and by == "ratio", est)
    ns.db.bought = { { id = 16685, name = "원소술사 허리띠", price = 8200, t = time() - 100, guid = "SOLD" } }
    b = Bo.Basis()
    est, by = Bo.Estimate(b, { id = 16685, bound = false }, 50000)
    check("같은 아이템을 산 값이 있으면 그중 가장 최근 값(구매 목록이 분해 기록보다 나중)", est == 8200 and by == "item", est)
    check("귀속된 아이템(직접 얻은 것)은 추정하지 않음", Bo.Estimate(b, { id = 16685, bound = true }, 50000) == nil)
    check("기대값을 모르면 비율로 추정하지 않음", Bo.Estimate(b, { id = 7944 }, nil) == nil
        and Bo.Estimate(b, { id = 7944 }, 0) == nil)
    -- 최근 EST_N(200)개만: 더 오래된 기록의 비율은 섞지 않는다
    ns.char.log = {}
    for i = 1, 50 do logged(7944, 10000, 10000, time() - 5000 + i) end      -- 오래된 것: 100%
    for i = 1, 200 do logged(7944, 5000, 10000, time() - 4000 + i) end      -- 최근 200개: 50%
    b = Bo.Basis()
    check("추정 비율은 최근 200개만", b.n == 200 and near(b.ratio, 0.5, 1e-9), b.ratio)

    -- 4) 분해: 구매 기록이 없는 거래 가능 아이템은 추정 구매가를 분해 기록(estCost)에, 귀속된 아이템은 없음
    ns.char.log, ns.char.stats = {}, nil
    ns.db.bought = { { id = 7944, name = "눈부신 미스릴 레이피어", price = 33000, t = time() - 100, guid = "SOLD2" } }
    local bags0 = BAGS
    BAGS = { [1] = { itemID = 7944, hyperlink = linkOf(7944), quality = 2, guid = "EST1", stackCount = 1 },
        [2] = { itemID = 13856, hyperlink = linkOf(13856), quality = 2, guid = "EST2", stackCount = 1, isBound = true } }
    DQ.Invalidate()
    DQ.Index()
    local r1 = ns.Stats.OnDisenchant(7944, linkOf(7944), "EST1")
    local r2 = ns.Stats.OnDisenchant(13856, linkOf(13856), "EST2")
    check("구매 기록 없이 분해한 거래 가능 아이템: 추정 구매가를 분해 기록에(구매가는 비움)", r1.cost == nil
        and r1.estCost == 33000 and #ns.db.bought == 1, r1.estCost)
    check("귀속된 아이템은 추정하지 않음(구매가 없는 아이템)", r2.cost == nil and r2.estCost == nil)
    ns.Log.SetMats(r1, { [11176] = 20 })
    ns.Log.SetMats(r2, { [11176] = 1 })
    local v1 = ns.Log.Value(r1)
    local p1, _, e1 = ns.Log.Profit(r1)
    check("이익은 추정 구매가로 셈", p1 == v1 - 33000 and e1 == true and ns.Log.Profit(r2) == nil)
    local sum = ns.Log.NewSum()
    ns.Log.AddTo(sum, r1)
    ns.Log.AddTo(sum, r2)
    check("합계: 추정 구매가 아이템은 산 아이템으로 세고 개수·합을 따로", sum.bought == 1 and sum.cost == 33000
        and sum.est == 1 and sum.estCost == 33000 and sum.free == 1 and sum.profit == v1 - 33000)
    local sm = ns.Stats.Summary()
    check("세션: 추정 구매가 포함", sm.est == 1 and sm.estCost == 33000 and sm.net == v1 - 33000)
    check("세션 한 줄: 추정이 섞인 순이익·시간당 앞에 ~", ns.DEFrame.StatsLine() == string.format(
        "세션 2개 · 순이익 %s · 시간당 %s", "~" .. ns.Gold(sm.net, true), "~" .. ns.Gold(sm.gph, true)),
        ns.DEFrame.StatsLine())
    check("짧은 표기: 추정이면 앞에 ~", ns.Gold(12000, false, true) == "~1.20g" and ns.Gold(-500, true, true) == "~-0.05g"
        and ns.Gold(3200, true, true) == "~+0.32g" and ns.Gold(nil, false, true) == "-")
    check("합계 표기: 100g 이상이면 골드 단위로 반올림, 그 아래는 짧은 표기와 같음", ns.GoldSum(999900) == "99.99g"
        and ns.GoldSum(1000000) == "100g" and ns.GoldSum(25920700) == "2592g" and ns.GoldSum(25925000) == "2593g"
        and ns.GoldSum(4919400, true, true) == "~+492g" and ns.GoldSum(-1506000, true) == "-151g"
        and ns.GoldSum(-1506000, false, true) == "~-151g" and ns.GoldSum(22100, true) == "+2.21g"
        and ns.GoldSum(-999900, true) == "-99.99g" and ns.GoldSum(0, true) == "0.00g" and ns.GoldSum(nil) == "-"
        and ns.GoldSum(123456700) == "12346g")
    ns.Stats.awaitLoot, ns.Stats.awaitRec, ns.Stats.earlyLoot = nil, nil, nil
    BAGS = bags0
    DQ.Invalidate()
    DQ.Index()
    ns.db.bought, ns.char.seen, ns.char.log, ns.char.stats, ns.char.sessionSeq = bought0, seen0, log0, stats0, seq0
    runTimers()
end

------------------------------------------------------------------ 13. 시세는 DustFlip 자체 스캔만
check("자체 시세가 없는 재료는 시세 없음", P.Get(20725) == nil)
check("자체 시세", P.Get(11176) == 2400 and select(2, P.Get(11176)) == "own")
advance(25 * 3600)
check("오래된 자체 시세도 그대로(다시 [스캔]하기 전까지)", P.Get(11176) == 2400)
local c2, t2 = P.Summary()
check("요약: 자체 시세 개수", c2 == 23 and t2 == 25, c2 .. "/" .. t2)
check("상태 글: 자체 스캔만", P.StatusText():find("재료 시세 23/25", 1, true) ~= nil, P.StatusText())

------------------------------------------------------------------ 14. 중립 경매장 판별
NPC_FACTION = nil
fire("AUCTION_HOUSE_SHOW")
check("고블린 경매인 → 중립", ns.House.Kind() == "neutral")
fire("AUCTION_HOUSE_CLOSED")
runTimers()
-- 경매장이 닫혀 있을 때 /df ah: 다음에 열 때 띄울지만 정한다.
ns.RunCommand("ah")
check("/df ah(경매장 닫힘): 다음에 안 띄움", ns.db.panel.shown == false and chatHas("DustFlip 패널: 닫아 둠"))
ns.RunCommand("경매장 on")
check("/df 경매장 on: 다음에 띄움", ns.db.panel.shown == true and chatHas("DustFlip 패널: 경매장과 함께 열림"))

------------------------------------------------------------------ 15. 슬래시 명령어
ns.RunCommand("cap 80")
check("/df cap 80", ns.db.capRatio == 0.8)
ns.RunCommand("minprofit 0.3")
check("/df minprofit 0.3: 최소 이익(골드)", ns.db.minProfit == 3000 and ns.Valuation.CapInfo(20000) == 16000
    and select(2, ns.Valuation.CapInfo(10000)) == "profit" and ns.Valuation.CapInfo(10000) == 7000)
check("CapInfo: 기대값이 최소 이익보다 작으면 상한 0", ns.Valuation.CapInfo(2000) == 0)
ns.RunCommand("최소이익 0")
check("한글 명령어: /df 최소이익 0", ns.db.minProfit == 0 and select(2, ns.Valuation.CapInfo(20000)) == "ratio")
ns.RunCommand("max 0")
check("/df max 0: 한 개 최대 가격 제한 없음", ns.db.maxPrice == 0 and ns.Valuation.CapInfo(200000) == 160000)
ns.RunCommand("최대 10")
check("한글 명령어: /df 최대 10", ns.db.maxPrice == 100000 and ns.Valuation.CapInfo(200000) == 100000
    and select(2, ns.Valuation.CapInfo(200000)) == "max")
ns.RunCommand("rules")
check("/df rules: 지금 구매 기준(경매장 밖에서는 창 없이 글만)", chatHas(string.format(
    "상한 기대값의 80%% · 최소 이익 %s · 한 개 최대 %s", ns.Gold(0), ns.Gold(100000)))
    and not (ns.Panel.rules and ns.Panel.rules:IsShown()))
ns.RunCommand("delevel 41 70")
check("/df delevel", ns.db.deMinItemLevel == 41 and ns.db.deMaxItemLevel == 70)
ns.RunCommand("price 20")
check("/df price 20 = 하위 20%", ns.db.priceMethod == "p20")
ns.RunCommand("price min")
check("/df price min", ns.db.priceMethod == "min")
ns.RunCommand("가격 10")
check("한글 명령어: /df 가격 10 = 하위 10%", ns.db.priceMethod == "p10")
ns.RunCommand("price 100")
check("모르는 값은 그대로(예전 100개 평균은 없어짐)", ns.db.priceMethod == "p10" and chatHas("하위 10%"))
ns.RunCommand("epic on")
check("/df epic on", ns.db.ahQuality.epic == true)
ns.RunCommand("영웅 끔")
check("한글 명령어: /df 영웅 끔", ns.db.ahQuality.epic == false)
ns.RunCommand("고급 off")
ns.RunCommand("green on")
check("/df 고급 off · /df green on", ns.db.ahQuality.green == true and chatHas("고급: 끔") and chatHas("고급: 켬"))
ns.RunCommand("source own")
check("없어진 명령어(/df source)는 도움말", ns.db.priceSource == nil)
ns.RunCommand("protect " .. linkOf(13856))
check("/df protect [링크]", ns.Protect.Is(13856))
ns.RunCommand("금지해제 13856")
check("한글 명령어: /df 금지해제", not ns.Protect.Is(13856))
SlashCmdList.DUSTFLIP("caps")
check("/dflip caps 출력", chatHas("템렙 구간별 매입 상한"))
-- /df help(v0.6.16): 처음 쓰는 사람에게 한 사이클(사기 → 분해)과 안내 보는 법 몇 줄만. 전에는 명령어 24줄이 한꺼번에
-- 나와 대부분 채팅창 위로 밀려 올라갔다. 명령어 전체는 /df help all (/df 도움말 전체).
local lines = #DEFAULT_CHAT_FRAME.lines
local function chatSince(n, text)                   -- n 번째 줄 뒤에 나온 채팅에 text 가 있는가
    for i = n + 1, #DEFAULT_CHAT_FRAME.lines do
        if DEFAULT_CHAT_FRAME.lines[i]:find(text, 1, true) then return true end
    end
    return false
end
SlashCmdList.DUSTFLIPSHORT("help")
local shortLines = #DEFAULT_CHAT_FRAME.lines - lines
check("/df help: 한 사이클과 안내 보는 법만(" .. #ns.L.HELP_START .. "줄)", shortLines == #ns.L.HELP_START
    and shortLines <= 6 and chatSince(lines, "[추천 넣기]") and chatSince(lines, "/df help all")
    and chatSince(lines, "/df guide") and not chatSince(lines, "/df delevel"), shortLines)
lines = #DEFAULT_CHAT_FRAME.lines
ns.RunCommand("도움말 전체")
check("/df 도움말 전체: 명령어 전체", #DEFAULT_CHAT_FRAME.lines - lines == #ns.L.HELP and #ns.L.HELP >= 20
    and chatSince(lines, "/df delevel") and chatSince(lines, "/df guide (/df 안내)"))
lines = #DEFAULT_CHAT_FRAME.lines
ns.RunCommand("help ALL")
check("/df help ALL(대문자도)", #DEFAULT_CHAT_FRAME.lines - lines == #ns.L.HELP)
lines = #DEFAULT_CHAT_FRAME.lines
ns.RunCommand("없는명령")
check("모르는 명령어: 짧은 도움말", #DEFAULT_CHAT_FRAME.lines - lines == #ns.L.HELP_START)
ns.RunCommand("clear")
check("/df clear", DQ.Count() == 0)
ns.RunCommand("add")
check("/df add", DQ.Count() == 2)
local wasShown = ns.BagPanel.IsShown()
ns.RunCommand("")
check("/df 는 가방 패널(분해 큐) 열기/닫기", ns.BagPanel.IsShown() ~= wasShown
    and ns.db.bagPanel.shown == ns.BagPanel.IsShown())
ns.RunCommand("queue")
check("/df queue 도 같음", ns.BagPanel.IsShown() == wasShown and ns.db.bagPanel.shown == wasShown)
DustFlip_OnCompartmentClick()
DustFlip_OnCompartmentClick()
check("미니맵 애드온 메뉴도 가방 패널", ns.BagPanel.IsShown() == wasShown)

------------------------------------------------------------------ 16. 툴팁
GameTooltip.lines = {}
TT_CALLBACK(GameTooltip, { hyperlink = linkOf(13856), guid = "G7" })
local joined = table.concat(GameTooltip.lines, "\n")
check("툴팁: 기대값", joined:find("분해 기대값", 1, true) ~= nil, joined)
check("툴팁: 기대값 줄에 계산 기준(가격 기준 · 수거기)", joined:find("분해 기대값 (하위 10% · 비전 수거기)", 1, true) ~= nil
    and joined:find("분해 기대값 (하위 10% · 버프 없음)", 1, true) ~= nil, joined)
check("툴팁: 큐 순서", joined:find("분해 큐 1번째", 1, true) ~= nil, joined)
check("툴팁: 결과 확률", joined:find("가루 75%", 1, true) ~= nil, joined)
GameTooltip.lines = {}
TT_CALLBACK(GameTooltip, { hyperlink = SECRET })
check("툴팁: 비밀값 링크는 건너뜀", #GameTooltip.lines == 0)
do
    local shows = 0
    rawset(GameTooltip, "Show", function() shows = shows + 1 end)
    GameTooltip.lines = {}
    TT_CALLBACK(GameTooltip, { hyperlink = linkOf(13856), guid = "G7" })
    TT_CALLBACK(GameTooltip, { hyperlink = linkOf(4614) })            -- 분해 불가 아이템
    check("툴팁 처리 중에는 줄만 붙이고 Show() 를 부르지 않음(오염 방지)", shows == 0 and #GameTooltip.lines > 0)
    rawset(GameTooltip, "Show", nil)
end

------------------------------------------------------------------ 16-2. 게임이 막은 기능 기록
-- "DustFlip이 지원하는 기능이 차단되었습니다" 창은 무엇이 막혔는지 보여 주지 않는다. 함수 이름을 저장하고 알린다.
do
    local blocked0 = ns.db.blocked
    ns.db.blocked = nil
    fire("ADDON_ACTION_FORBIDDEN", "OtherAddon", "UseContainerItem()")
    check("다른 애드온 때문이면 기록하지 않음", ns.db.blocked == nil)
    fire("ADDON_ACTION_FORBIDDEN", "DustFlip", "UseContainerItem()")
    fire("ADDON_ACTION_FORBIDDEN", "DustFlip", "UseContainerItem()")
    fire("ADDON_ACTION_BLOCKED", "DustFlip", "Show()")
    local said = 0
    for _, l in ipairs(DEFAULT_CHAT_FRAME.lines) do
        if l:find("블리자드 전용 기능(UseContainerItem()) 호출을 막음", 1, true) then said = said + 1 end
    end
    local list = ns.db.blocked or {}
    check("DustFlip 때문이면 함수 이름과 종류를 저장하고, 채팅에는 함수마다 한 번", #list == 3
        and list[1].f == "UseContainerItem()" and list[1].e == "forbidden" and list[3].e == "blocked" and said == 1
        and chatHas("블리자드 전용 기능(Show()) 호출을 막음"))
    for _ = 1, 25 do fire("ADDON_ACTION_FORBIDDEN", "DustFlip", "UseContainerItem()") end
    check("최근 20개만 둠", #ns.db.blocked == 20)
    ns.db.blocked = blocked0
end

------------------------------------------------------------------ 17. 가방 패널
local BP = ns.BagPanel
local items = BP.Items()
check("가방 패널: 분해 가능 장비 4개", #items == 4, #items)
local function verdictOf(id)
    for _, it in ipairs(items) do if it.id == id then return (BP.Verdict(it)) end end
end
check("판정: 상점가가 더 비싸면 판매", verdictOf(15325) == "판매", verdictOf(15325))
check("판정: 큐에 있으면 큐 순서", verdictOf(13856) == "큐1", verdictOf(13856))
check("판정: 분해가 나으면 분해", verdictOf(16685) == "분해", verdictOf(16685))
DQ.Clear()
BP.QueueWinners()
check("분해가 나은 것 모두 큐에: 채우기 조건(녹색만)을 따름", DQ.Count() == 2 and not DQ.Pos("G1"))
DQ.Clear()
ns.db.fill.blue = true                                   -- 기본값으로 되돌림
BP.QueueWinners()
check("파랑 칸이 켜져 있으면(기본) 파란템도", DQ.Count() == 3 and DQ.Pos("G1") ~= nil)
runTimers()
ContainerFrame1:Show()
runTimers()
check("가방을 열면 패널이 옆에 붙음", BP.frame and BP.frame:IsShown() and BP.floating == false)
-- 상점가 대신 구매가: 경매장에서 산 레이피어(10절, 3.65g)에만 값이 붙는다.
local function bagRow(guid)
    for _, r in ipairs(BP.frame.list.rows) do
        if r.item and r.item.guid == guid then return r end
    end
end
check("가방 패널 열: 상점 대신 구매가", BP.frame.head.cols[3].text == "구매가")
-- 맨 위 계산 기준 줄: 경매장 패널과 같은 두 칸(가격 기준, 비전 수거기 보너스). 목록의 분해 기대값이 이것을 따른다.
do
    local bf = BP.frame
    local function deOf(guid) return bagRow(guid) and bagRow(guid).cols[2].text end
    check("가방 패널: 계산 기준 줄(가격 기준·비전 수거기)", bf.method.text == "가격 기준: 하위 10%" and bf.salv.checked == true
        and bf.salv.label.text:find("비전 수거기 보너스 포함", 1, true) ~= nil)
    GameTooltip.lines, GameTooltip.text = {}, nil
    bf.method.scripts.OnEnter(bf.method)
    check("가격 기준 툴팁: 설명과 지금 시세", GameTooltip.text == "가격 기준"
        and table.concat(GameTooltip.lines, "\n"):find("가장 싼 10%·20%의 평균", 1, true) ~= nil
        and table.concat(GameTooltip.lines, "\n"):find("재료 시세 ", 1, true) ~= nil)
    local before = deOf("G7")
    bf.salv:SetChecked(false)
    bf.salv.scripts.OnClick(bf.salv)
    runTimers()
    check("가방 패널에서 수거기 보너스를 끄면 모든 계산이 그 기준(경매장 패널 칸도)", ns.db.salvager == false
        and bf.salv.checked == false and ns.Panel.frame.salv.checked == false and deOf("G7") ~= before, deOf("G7"))
    bf.salv:SetChecked(true)
    bf.salv.scripts.OnClick(bf.salv)
    bf.method.scripts.OnClick(bf.method)
    runTimers()
    check("가방 패널에서 가격 기준을 바꾸면(하위 20%) 경매장 패널 버튼도", ns.db.priceMethod == "p20"
        and bf.method.text == "가격 기준: 하위 20%" and ns.Panel.frame.method.text == "가격 기준: 하위 20%"
        and ns.db.salvager == true and deOf("G7") == before)
    ns.Prices.SetMethod("p10")
    ns.Valuation.SetSalvager(false)
    runTimers()
    check("다른 곳(경매장 패널·설정 창·명령어)에서 바꿔도 가방 패널 두 칸이 따라감", bf.salv.checked == false
        and bf.method.text == "가격 기준: 하위 10%" and deOf("G7") ~= before)
    ns.Valuation.SetSalvager(true)
    runTimers()
    -- 방금 분해 줄과 분해 결과 툴팁의 기대값도 지금 기준(분해할 때 세 기준의 기대값을 적어 둔다)
    local st = ns.char.stats
    local cur = { t = time(), sid = st and st.id, id = 7944, link = linkOf(7944), mats = { [10940] = 10 },
        px = { [10940] = { min = 199, p10 = 208, p20 = 210 } }, ex = { min = 1000, p10 = 2000, p20 = 3000 },
        expected = 5000 }
    ns.Log.Add(cur)
    local lastText = BP.LastText()
    GameTooltip.lines = {}
    BP.DoneTooltip(UIParent, cur)
    local curTip = table.concat(GameTooltip.lines, "\n")
    ns.Log.Delete(cur)
    check("방금 분해 줄: 지금 기준의 기대값", st and st.id and lastText:find(string.format("(기대 %s)", ns.Gold(2000)), 1, true)
        ~= nil, lastText)
    check("분해 결과 툴팁: 지금 기준의 기대값", curTip:find("기대값 | " .. ns.Money(2000), 1, true) ~= nil
        and curTip:find(ns.Money(5000), 1, true) == nil, curTip)
end
check("산 아이템에 구매가(경매장에서 산 값)", bagRow("G4").cols[3].text == "3.65g" and bagRow("G7").cols[3].text == "-"
    and ns.db.bought[1].guid == "G4", bagRow("G4").cols[3].text)
check("합계 줄: 상점 대신 구매가", BP.frame.total.text:find("구매가 3.65g", 1, true) ~= nil
    and BP.frame.total.text:find("상점", 1, true) == nil, BP.frame.total.text)
GameTooltip.lines = {}
bagRow("G4").scripts.OnEnter(bagRow("G4"))
check("가방 아이템 툴팁에 구매가", table.concat(GameTooltip.lines, "\n"):find("경매장에서 산 값 | 3g65s00c", 1, true) ~= nil)
check("내가 산 아이템이면 산 캐릭터는 안 보임", table.concat(GameTooltip.lines, "\n"):find("산 캐릭터", 1, true) == nil)
-- 추정 구매가(v0.6.12): 구매 기록이 없는 거래 가능 아이템(G1)은 "~"를 붙여 흐리게, 귀속된 아이템(G7)은 "-" 그대로.
do
    local log0 = ns.char.log
    ns.char.log = {}
    -- 최근 산 아이템 20개: 구매가 합 ÷ 기대값 합 = 70%
    for i = 1, 20 do
        ns.Log.Add({ t = time() - 3000 + i, id = 15325, link = linkOf(15325), cost = 7000,
            ex = { min = 10000, p10 = 10000, p20 = 10000 }, expected = 10000 })
    end
    BP.Refresh()
    local g1
    for _, it in ipairs(BP.Items()) do if it.guid == "G1" then g1 = it end end
    local want = math.floor(g1.ev.value * 0.7 + 0.5)
    check("구매 기록이 없는 거래 가능 아이템: 추정 구매가(기대값 × 최근 구매가 비율)를 ~ 와 흐린 색으로",
        g1.est == want and g1.estBy == "ratio" and g1.cost == nil and bagRow("G1").cols[3].text == "~" .. ns.Gold(want)
        and bagRow("G1").cols[3].color[1] == 0.55 and bagRow("G4").cols[3].text == "3.65g"
        and bagRow("G4").cols[3].color[1] == 0.8 and bagRow("G7").cols[3].text == "-", bagRow("G1").cols[3].text)
    check("합계 줄: 추정이 섞인 구매가 앞에 ~", BP.frame.total.text:find("구매가 ~" .. ns.Gold(36500 + want), 1, true) ~= nil,
        BP.frame.total.text)
    GameTooltip.lines = {}
    bagRow("G1").scripts.OnEnter(bagRow("G1"))
    local etip = table.concat(GameTooltip.lines, "\n")
    check("추정 구매가 툴팁: 값과 근거(비율·센 기록 수)", etip:find("추정 구매가 | " .. ns.Money(want), 1, true) ~= nil
        and etip:find("기대값의 70%로 추정(최근 20개 기준)", 1, true) ~= nil
        and etip:find("경매장에서 산 값", 1, true) == nil, etip)
    -- 같은 아이템을 산 값이 있으면 그 값
    ns.Log.Add({ t = time() - 10, id = 16685, link = linkOf(16685), cost = 8800,
        ex = { min = 20000, p10 = 20000, p20 = 20000 }, expected = 20000 })
    BP.Refresh()
    GameTooltip.lines = {}
    bagRow("G1").scripts.OnEnter(bagRow("G1"))
    etip = table.concat(GameTooltip.lines, "\n")
    check("같은 아이템을 산 값이 있으면 그 값(근거는 툴팁에)", bagRow("G1").cols[3].text == "~0.88g"
        and etip:find("추정 구매가 | 0g88s00c", 1, true) ~= nil
        and etip:find("같은 아이템의 마지막 구매가로 추정", 1, true) ~= nil, etip)
    -- 다른 캐릭터(부캐)가 사서 우편으로 보낸 아이템: 툴팁 구매가 아래에 산 캐릭터
    local who0 = ns.db.bought[1].who
    ns.db.bought[1].who = "부캐"
    BP.Refresh()
    GameTooltip.lines = {}
    bagRow("G4").scripts.OnEnter(bagRow("G4"))
    check("다른 캐릭터가 사서 보낸 아이템: 툴팁에 산 캐릭터", who0 == "가죽마부"
        and table.concat(GameTooltip.lines, "\n"):find("산 캐릭터: 부캐", 1, true) ~= nil, who0)
    ns.db.bought[1].who = who0
    ns.char.log = log0
    BP.Refresh()
    check("추정 기준이 없으면 다시 -", bagRow("G1").cols[3].text == "-", bagRow("G1").cols[3].text)
end
-- 버튼 네 개를 같은 폭으로 한 줄에: [추천 넣기]·[큐 비우기]·[금지 목록]·[분해 기록]([추천 넣기] 매크로 아이콘은
-- 이 줄이 아니라 [분해] 아이콘 왼쪽에 있다)
local btns = { BP.frame.addWin, BP.frame.clear, BP.frame.protBtn, BP.frame.logBtn }
check("버튼 글자를 줄여 한 줄에", BP.frame.addWin.text == "추천 넣기" and BP.frame.clear.text == "큐 비우기"
    and BP.frame.protBtn.text == "금지 목록" and BP.frame.logBtn.text == "분해 기록" and (function()
        for i, b in ipairs(btns) do
            if b.width ~= 81 or b.height ~= 22 then return false end
            local pt = b.points[1]
            if i > 1 and not (pt[1] == "LEFT" and pt[2] == btns[i - 1] and pt[3] == "RIGHT" and pt[4] == 4) then
                return false
            end
        end
        return btns[1].points[1][1] == "TOPLEFT" and btns[1].points[1][2] == 12 and 12 + 4 * 81 + 3 * 4 <= 360 - 12
    end)())
check("패널 아래쪽: 비전 수거기 상태와 아이콘", BP.frame.salvIcon.texture == 4620670
    and BP.frame.buff.text:find("비전 수거기", 1, true) ~= nil, BP.frame.buff.text)

-- 분해 큐 창에 있던 것은 모두 가방 패널에: 추천 대상 칸, 버프 잠금, [미루기], Ctrl+클릭(다음 차례로), 큐 예상
local bf = BP.frame
local function queueOrder()
    local out = {}
    for i, e in ipairs(DQ.List()) do out[i] = e.guid end
    return table.concat(out, ",")
end
local function rowOf(guid)
    for _, r in ipairs(bf.list.rows) do
        if r.item and r.item.guid == guid then return r end
    end
end
check("큐 순서(분해 기대값 순으로 넣음)", queueOrder() == "G4,G1,G7", queueOrder())
check("추천 대상 칸: 고급·희귀·영웅(정식 이름과 색)·귀속만", bf.fillChecks.green.label.text == "|cff1eff00고급|r"
    and bf.fillChecks.epic.label.text == "|cffa335ee영웅|r" and bf.fillChecks.boundOnly.label.text == "귀속만"
    and bf.fillChecks.blue.checked and not bf.fillChecks.epic.checked and bf.fillLabel.text == "추천 대상:")
do
    -- 추천 대상 줄을 패널 안에(v0.6.18): 2026-12-15 영어 화면에서 "Include: Uncommon · Rare · Epic · Soulbound only"가
    -- 패널 오른쪽 밖으로 넘쳤다. 넘칠 때만 칸 사이를 좁히고(4 → 0), 그래도 넘치면 마지막 칸 글을 자른다.
    -- 쓸 수 있는 폭 = 360 - 14 - 12 = 334, 칸 하나 = 24 + 1 + 글 폭.
    local order = { bf.fillChecks.green, bf.fillChecks.blue, bf.fillChecks.epic, bf.fillChecks.boundOnly }
    local function gaps()
        local out = {}
        for i, c in ipairs(order) do
            local p = rawget(c, "points")
            out[i] = p and p[#p] and (p[#p][2] == (i == 1 and bf.fillLabel or order[i - 1].label)) and p[#p][4]
        end
        return out
    end
    local function setWidths(head, labels)
        rawset(bf.fillLabel, "GetStringWidth", function() return head end)
        for i, c in ipairs(order) do rawset(c.label, "GetStringWidth", function() return labels[i] end) end
    end
    local cut
    rawset(order[4].label, "SetWidth", function(_, w) cut = w end)
    local g0 = gaps()
    check("추천 대상 줄: 글 폭을 모르면(게임 밖) 칸 사이 4 그대로", BP.FitFillRow(bf) == nil
        and g0[1] == 4 and g0[2] == 4 and g0[3] == 4 and g0[4] == 4, table.concat({ tostring(g0[1]), tostring(g0[4]) }, " "))
    setWidths(55, { 22, 22, 22, 33 })       -- 한국어: 55 + 4 * 25 + 99 + 4 * 4 = 270
    local gKo = BP.FitFillRow(bf)
    local g1 = gaps()
    check("추천 대상 줄: 들어가면(한국어) 그대로", gKo == nil and g1[1] == 4 and g1[4] == 4 and cut == nil)
    setWidths(43, { 65, 25, 23, 64 })       -- 영어: 43 + 100 + 177 = 320, 사이 4면 336 > 334 → 사이 3
    local gEn = BP.FitFillRow(bf)
    local g2 = gaps()
    check("추천 대상 줄: 영어 길이면 칸 사이만 좁혀 넣음", gEn == 3 and g2[1] == 3 and g2[2] == 3 and g2[3] == 3
        and g2[4] == 3 and cut == nil, tostring(gEn))
    setWidths(60, { 80, 40, 40, 100 })      -- 60 + 100 + 260 = 420, 사이 0 이어도 86 넘침 → 마지막 글 100 → 14
    local gLong = BP.FitFillRow(bf)
    local g3 = gaps()
    check("추천 대상 줄: 사이를 0까지 좁혀도 넘치면 마지막 칸 글을 남은 폭으로 자름", gLong == 0 and g3[4] == 0
        and cut == 14, tostring(gLong) .. " " .. tostring(cut))
    rawset(bf.fillLabel, "GetStringWidth", nil)
    for _, c in ipairs(order) do rawset(c.label, "GetStringWidth", nil) end
    rawset(order[4].label, "SetWidth", nil)
end
bf.fillChecks.boundOnly:SetChecked(true)
bf.fillChecks.boundOnly.scripts.OnClick(bf.fillChecks.boundOnly)
check("귀속만 칸을 켜면 설정에", ns.db.fill.boundOnly == true)
bf.fillChecks.boundOnly:SetChecked(false)
bf.fillChecks.boundOnly.scripts.OnClick(bf.fillChecks.boundOnly)
runTimers()
MOD.ctrl = true
rowOf("G7").scripts.OnClick(rowOf("G7"), "LeftButton")
MOD.ctrl = false
runTimers()
check("Ctrl+클릭: 다음 차례로(큐 맨 앞)", queueOrder() == "G7,G4,G1" and DEF.button.attrs["target-slot"] == 3, queueOrder())
bf.skip.scripts.OnClick(bf.skip)
runTimers()
check("[미루기]: 지금 차례를 맨 뒤로", queueOrder() == "G4,G1,G7" and DEF.button.attrs["target-slot"] == 4, queueOrder())
local auras = AURAS
AURAS = {}
bf.requireBuff:SetChecked(true)
bf.requireBuff.scripts.OnClick(bf.requireBuff)
runTimers()
check("버프 잠금 칸: 버프가 없으면 [분해] 버튼이 아무것도 겨누지 않음", ns.db.deRequireBuff == true
    and DEF.button.attrs.type == nil and bf.nextName.text == "비전 수거기 버프 없음: 잠김", bf.nextName.text)
bf.requireBuff:SetChecked(false)
bf.requireBuff.scripts.OnClick(bf.requireBuff)
runTimers()
check("잠금을 풀면 다시 겨눔", ns.db.deRequireBuff == false and DEF.button.attrs["target-slot"] == 4)
AURAS = auras
local itemIcon2 = ns.ItemIcon                      -- 재료 아이콘을 아는 게임처럼
ns.ItemIcon = function(x)
    local id = tonumber(x)
    if id and ns.Data.MATERIAL_BY_ID[id] then return 900000 + id end
    return itemIcon2(x)
end
GameTooltip.lines, GameTooltip.text = {}, nil
bf.list.rows[1].scripts.OnEnter(bf.list.rows[1])
ns.ItemIcon = itemIcon2
check("큐 묶음 제목에 마우스: 큐를 다 분해했을 때의 예상", bf.list.rows[1].item.header == "queue"
    and GameTooltip.text == "큐를 다 분해하면" and #GameTooltip.lines > 3)
do
    local fcText, iconRows, named = table.concat(GameTooltip.lines, "\n"), 0, nil
    for _, line in ipairs(GameTooltip.lines) do
        if line:find("^|T9%d+:16:16|t × %d") then iconRows = iconRows + 1 end
    end
    for _, m in ipairs(ns.Data.MATERIALS) do
        if fcText:find(ns.ItemName(m.id), 1, true) then named = ns.ItemName(m.id) end
    end
    check("예상 재료: 이름 대신 아이콘 × 개수", iconRows >= 1 and named == nil, fcText)
end
check("큐 묶음 제목: 개수·예상 값·걸릴 시간", bf.list.rows[1].name.text:find("분해 큐 3개 · 예상 ", 1, true) ~= nil
    and bf.list.rows[1].name.text:find("· " .. ns.Clock(3 * ns.Stats.PACE), 1, true) ~= nil, bf.list.rows[1].name.text)

-- 가방 패널에서 바로 분해: [분해] 버튼(따로 떠 있는 보안 버튼)이 패널의 빈 자리 위로 올라온다.
local bagDE = _G.DustFlipDEButton
check("배치 전에는 숨어 있음", not bagDE:IsShown())
BP.frame.deSlot.left, BP.frame.deSlot.bottom = 600, 120     -- 화면 배치가 끝난 것으로 친다
BP.PlaceButton()
check("[분해] 버튼이 패널 자리에 올라옴", bagDE:IsShown())
check("[분해] 버튼은 패널·가방 창에 기준점을 걸지 않음(UIParent 기준)", bagDE.parent == UIParent)
check("가방 패널 [분해] 버튼이 큐 맨 앞(칸 4)을 겨눔", bagDE.attrs.type == "spell" and bagDE.attrs["target-slot"] == 4
    and DEF.button == bagDE)
GameTooltip.lines, GameTooltip.text = {}, nil
bagDE.scripts.OnEnter(bagDE)
check("[분해] 버튼 툴팁: 단축키와 단축바 안내", GameTooltip.text == "분해 (큐 3개)"
    and table.concat(GameTooltip.lines, "\n"):find("단축키: 옵션 → 단축키 → 애드온 → DustFlip", 1, true) ~= nil
    and table.concat(GameTooltip.lines, "\n"):find("단축바로 끌기", 1, true) ~= nil, GameTooltip.text)
-- [분해] 버튼 왼쪽 아이콘(v0.6.13): 끌면 [분해] 매크로를 커서에 올린다(없으면 만든다). 행동 단축바에 놓으면 그 칸이
-- [분해] 버튼과 같다.
do
    local icon, slot = BP.frame.deMacro, BP.frame.deSlot
    local p = slot.points and slot.points[1]
    check("[분해] 버튼 왼쪽에 끌어 놓는 아이콘(마력 추출 그림), [분해] 자리는 그 오른쪽", icon ~= nil
        and icon.parent == BP.frame and icon.icon.texture == 900013262 and icon.drag and icon.drag[1] == "LeftButton"
        and p and p[1] == "TOPLEFT" and p[2] == icon and p[3] == "TOPRIGHT")
    check("아이콘은 보통 버튼(보안 버튼이 아니라 패널의 자식으로 둠)", rawget(icon, "secure") == nil
        and rawget(icon, "template") == nil)
    GameTooltip.lines, GameTooltip.text = {}, nil
    icon.scripts.OnEnter(icon)
    check("아이콘 툴팁: 끌어서 행동 단축바에", GameTooltip.text == "행동 단축바로 끌어 놓기"
        and table.concat(GameTooltip.lines, "\n"):find("[분해] 버튼과 같음", 1, true) ~= nil
        and table.concat(GameTooltip.lines, "\n"):find("매크로 'DustFlip'", 1, true) ~= nil, GameTooltip.text)
    check("아이콘 클릭은 아무것도 안 함(끌 때만 커서에 올림)", icon.scripts.OnClick == nil)
    MACROS, CURSOR, CURSOR_MACRO = {}, nil, nil
    icon.scripts.OnDragStart(icon)
    local m = MACROS[121]
    check("끌면 이 캐릭터 매크로 'DustFlip'(마력 추출 그림)을 만들어 커서에", m ~= nil and m.name == "DustFlip"
        and m.perChar and m.icon == 900013262 and m.body == "#showtooltip 마력 추출\n/click DustFlipDEButton"
        and CURSOR_MACRO == 121, m and m.body)
    local getName = C_Spell.GetSpellName
    C_Spell.GetSpellName = nil
    check("주문 이름을 모르면 /click 줄만", DEF.MacroBody() == "/click DustFlipDEButton")
    C_Spell.GetSpellName = getName
    check("만들었다고 알림", chatHas("매크로 'DustFlip' 만듦"))
    CURSOR = 15325                        -- 커서에 아이템을 든 채 끌면 아이템은 내려놓고 매크로를 든다
    icon.scripts.OnDragStart(icon)
    local general, perChar = GetNumMacros()
    check("다시 끌면 새로 만들지 않고 그 매크로를 커서에", general == 0 and perChar == 1 and CURSOR_MACRO == 121
        and CURSOR == nil)
    -- 이름을 바꿨거나 공용 칸에 있어도 내용에 /click DustFlipDEButton 이 있으면 그것을 쓴다
    MACROS, CURSOR_MACRO = { [1] = { name = "분해", icon = 1, body = "/cast 마력 추출\n/click DustFlipDEButton" } }, nil
    icon.scripts.OnDragStart(icon)
    check("내용에 /click DustFlipDEButton 이 있는 매크로를 씀(새로 만들지 않음)", CURSOR_MACRO == 1 and MACROS[121] == nil)
    -- 캐릭터 칸이 가득 차면 공용 칸에, 둘 다 가득 차면 알림만
    MACROS, CURSOR_MACRO = {}, nil
    for i = 121, 138 do MACROS[i] = { name = "c" .. i, icon = 1, body = "/sit" } end
    icon.scripts.OnDragStart(icon)
    check("캐릭터 칸이 가득 차면 공용 칸에", MACROS[1] ~= nil and MACROS[1].name == "DustFlip" and not MACROS[1].perChar
        and CURSOR_MACRO == 1)
    for i = 1, 120 do MACROS[i] = { name = "g" .. i, icon = 1, body = "/sit" } end
    CURSOR_MACRO = nil
    icon.scripts.OnDragStart(icon)
    check("매크로 칸이 모두 가득 차면 만들지 않고 알림", CURSOR_MACRO == nil and chatHas("매크로 칸이 가득 참"))
    -- 전투 중에는 만들지 않는다(게임이 막는다)
    MACROS = {}
    COMBAT = true
    icon.scripts.OnDragStart(icon)
    COMBAT = false
    check("전투 중에는 만들지 않고 알림", next(MACROS) == nil and CURSOR_MACRO == nil
        and chatHas("전투 중에는 매크로를 못 만듦"))
    -- 단축바 칸을 누르면 매크로의 /click 이 돈다. 블리자드 /click(SlashCommands.lua)과 같게: 버튼 이름만 주면 왼쪽
    -- 버튼을 뗄 때로 누른다(down = StringToBoolean(down or "", false)) → [분해] 버튼은 뗄 때 동작해서 1번에 분해 1번.
    local function slashClick(line)
        local action = line:match("^/click%s+(.-)%s*$")
        local name, mouseButton, down = action:match("([^%s]+)%s+([^%s]+)%s*(.*)")
        if not name then name = action end
        down = (down or ""):lower()
        _G[name]:Click(mouseButton or "LeftButton", down == "1" or down == "true")
    end
    local n = #SECURE_CASTS
    for line in DEF.MacroBody():gmatch("[^\n]+") do
        if line:find("^/click") then slashClick(line) end
    end
    check("단축바 칸(매크로) 한 번 = 큐 맨 앞 1개 분해", #SECURE_CASTS == n + 1 and SECURE_CASTS[#SECURE_CASTS].slot == 4)

    -- [추천 넣기] 매크로(v0.6.13): [분해] 아이콘 왼쪽의 위 화살표 상자를 끌면 '추천 넣기'(/click DustFlipAddButton)를
    -- 만든다. 단축바 칸을 누르면 숨은 버튼 DustFlipAddButton 이 [추천 넣기]처럼 분해 추천을 모두 큐에 넣는다(패널 없이).
    local add, addBtn = BP.frame.addMacro, _G.DustFlipAddButton
    local ap, dp = add and add.points and add.points[1], icon.points and icon.points[1]
    check("[분해] 아이콘 왼쪽에 끌어 놓는 아이콘(위 화살표 상자, 같은 크기), 보통 버튼, 클릭은 아무것도 안 함", add ~= nil
        and add.parent == BP.frame and add.icon.texture == 132764 and add.drag and add.drag[1] == "LeftButton"
        and add.width == 32 and add.height == 32 and icon.width == 32
        and rawget(add, "secure") == nil and add.scripts.OnClick == nil)
    check("차례: 상자 → [분해] 아이콘 → [분해] 자리(넣고 분해하는 순서, [분해] 아이콘은 [분해] 버튼 바로 옆)", ap ~= nil
        and ap[1] == "TOPLEFT" and ap[2] == 12 and dp ~= nil and dp[1] == "TOPLEFT" and dp[2] == add and dp[3] == "TOPRIGHT"
        and dp[4] == 4 and BP.frame.deSlot.points[1][2] == icon and 12 + 32 + 4 + 32 + 4 < 360 - 12 - 200)
    GameTooltip.lines, GameTooltip.text = {}, nil
    add.scripts.OnEnter(add)
    local addTip = table.concat(GameTooltip.lines, "\n")
    check("아이콘 툴팁: 끌어서 행동 단축바에, 가방 패널 없이 넣기", GameTooltip.text == "행동 단축바로 끌어 놓기"
        and addTip:find("[추천 넣기] 버튼과 같음", 1, true) ~= nil
        and addTip:find("매크로 '추천 넣기'", 1, true) ~= nil, addTip)
    check("누를 버튼은 접속할 때 만든 숨은 보통 버튼", addBtn ~= nil and addBtn == BP.addButton and not addBtn:IsShown()
        and addBtn.parent == UIParent and rawget(addBtn, "secure") == nil)
    MACROS, CURSOR, CURSOR_MACRO = {}, nil, nil
    icon.scripts.OnDragStart(icon)                       -- [분해] 매크로(121)
    add.scripts.OnDragStart(add)
    local am = MACROS[122]
    check("끌면 이 캐릭터 매크로 '추천 넣기'(위 화살표 상자)를 만들어 커서에([분해] 매크로와 따로)", am ~= nil
        and am.name == "추천 넣기" and am.perChar and am.icon == 132764 and am.body == "/click DustFlipAddButton"
        and CURSOR_MACRO == 122 and MACROS[121].body:find("DustFlipDEButton", 1, true) ~= nil, am and am.body)
    check("만들었다고 알림(무엇을 누르는지)", chatHas("매크로 '추천 넣기' 만듦(/click DustFlipAddButton)"))
    icon.scripts.OnDragStart(icon)
    check("[분해] 아이콘은 여전히 [분해] 매크로를", CURSOR_MACRO == 121)
    add.scripts.OnDragStart(add)
    check("다시 끌면 그 [추천 넣기] 매크로를(새로 만들지 않음)", CURSOR_MACRO == 122 and GetNumMacros() == 0
        and select(2, GetNumMacros()) == 2)
    -- 0.6.13 첫 빌드로 만든 매크로(파란 +)는 끌 때 지금 그림으로 바꾼다(이름·내용·번호 그대로). 직접 고른 그림은 둔다.
    MACROS, CURSOR_MACRO = {}, nil
    MACROS[121] = { name = "추천 넣기", icon = 135769, body = "/click DustFlipAddButton", perChar = true }
    DEFAULT_CHAT_FRAME.lines = {}
    add.scripts.OnDragStart(add)
    check("예전 기본 그림(파란 +)의 매크로는 끌 때 위 화살표 상자로(새로 만들지 않음)", CURSOR_MACRO == 121
        and MACROS[121].icon == 132764 and MACROS[121].name == "추천 넣기" and MACROS[121].body == "/click DustFlipAddButton"
        and select(2, GetNumMacros()) == 1 and chatHas("매크로 '추천 넣기' 아이콘을 바꿨습니다"))
    DEFAULT_CHAT_FRAME.lines = {}
    add.scripts.OnDragStart(add)
    check("한 번 바꾼 뒤에는 다시 알리지 않음", CURSOR_MACRO == 121 and #DEFAULT_CHAT_FRAME.lines == 0)
    MACROS[121].icon = 134400
    add.scripts.OnDragStart(add)
    check("직접 고른 그림은 그대로", MACROS[121].icon == 134400 and CURSOR_MACRO == 121)
    MACROS[122] = { name = "DustFlip", icon = 135769, body = "/click DustFlipDEButton", perChar = true }
    icon.scripts.OnDragStart(icon)
    check("[분해] 매크로는 그림을 바꾸지 않음", CURSOR_MACRO == 122 and MACROS[122].icon == 135769)
    MACROS = { [121] = MACROS[122], [122] = MACROS[121] }
    MACROS[122].icon = 132764
    for i = 1, 120 do MACROS[i] = { name = "g" .. i, icon = 1, body = "/sit" } end
    for i = 122, 138 do MACROS[i] = { name = "c" .. i, icon = 1, body = "/sit" } end
    CURSOR_MACRO = nil
    add.scripts.OnDragStart(add)
    check("칸이 가득 차면 어느 매크로인지 알림", CURSOR_MACRO == nil
        and chatHas("매크로 칸이 가득 참: '추천 넣기' 못 만듦"))
    -- 단축바 칸을 누르면: 큐를 비운 뒤 눌러도 [추천 넣기]처럼 다시 찬다(패널 버튼과 같은 결과)
    DQ.Clear()
    runTimers()
    check("큐를 비움", DQ.Count() == 0)
    DEFAULT_CHAT_FRAME.lines = {}
    slashClick("/click DustFlipAddButton")
    runTimers()
    check("단축바 [추천 넣기] 한 번 = 분해 추천을 모두 큐에(패널 버튼과 같은 순서)", queueOrder() == "G4,G1,G7"
        and chatHas("큐에 3개 넣음") and DEF.button.attrs["target-slot"] == 4, queueOrder())
    MACROS, CURSOR_MACRO = {}, nil
end
check("다음 분해 대상 표시", BP.frame.nextName.text:find("눈부신 미스릴 레이피어", 1, true) ~= nil, BP.frame.nextName.text)
-- 결과 확률 줄: 결과마다 앞에 그 재료의 아이콘(어떤 가루·정수·결정인지. 재료 이름은 길어서 쓰지 않는다, v0.6.13).
-- 무기라 가루와 정수의 확률이 바뀐다. 템렙 48 = 꿈가루 · 상급 황천의 정수 · 찬란하게 빛나는 큰 결정.
-- 수거기 보너스를 넣어 세므로(기본) 가루·정수의 최대 개수가 1 늘어 초록이다(결정은 그대로).
local G = ns.Stats.PLUS_COLOR
check("결과 확률 줄: 아이콘을 모르면 글자만, 수거기로 늘어난 최대 개수는 초록", ns.db.salvager and
    BP.frame.nextOdds.text == "가루 20% (1~" .. G .. "3|r) · 정수 75% (1~" .. G .. "3|r) · 결정 5% (1)",
    BP.frame.nextOdds.text)
local itemIcon0 = ns.ItemIcon
ns.ItemIcon = function(x)
    local id = tonumber(x)
    if id and ns.Data.MATERIAL_BY_ID[id] then return 900000 + id end
    return itemIcon0(x)
end
BP.RefreshDE()
local oddsLine = "|T911176:14:14|t 가루 20% (1~" .. G .. "3|r) · |T911175:14:14|t 정수 75% (1~" .. G .. "3|r) · "
    .. "|T911178:14:14|t 결정 5% (1)"
check("결과 확률 줄: 결과마다 그 재료의 아이콘(이름 없이, 글자는 그대로)", BP.frame.nextOdds.text == oddsLine,
    BP.frame.nextOdds.text)
GameTooltip.lines = {}
TT_CALLBACK(GameTooltip, { hyperlink = linkOf(7944) })
local oddsTip = table.concat(GameTooltip.lines, "\n")
check("아이템 툴팁의 결과 확률 줄에도 아이콘과 초록 최대 개수", oddsTip:find(oddsLine, 1, true) ~= nil, oddsTip)
MOD.shift = true
GameTooltip.lines = {}
TT_CALLBACK(GameTooltip, { hyperlink = linkOf(7944) })
MOD.shift = false
oddsTip = table.concat(GameTooltip.lines, "\n")
check("Shift 재료 내역: 같은 아이콘 + 이름, 개수는 결과 확률 줄과 같게(\"+0.5\" 대신 초록 최대 개수)",
    oddsTip:find("|T911175:14:14|t 상급 황천의 정수  75% · 1~" .. G .. "3|r개 | ", 1, true) ~= nil
    and oddsTip:find("|T911176:14:14|t 꿈가루  20% · 1~" .. G .. "3|r개 | ", 1, true) ~= nil
    and oddsTip:find("|T911178:14:14|t 찬란하게 빛나는 큰 결정  5% · 1개 | ", 1, true) ~= nil
    and oddsTip:find("+0.", 1, true) == nil, oddsTip)
-- 템렙 56 이상 무기(v0.6.15): 결정 2.5% · 가루 22.5%를 그대로(정수로 반올림하면 3% · 23%로 보였다)
MOD.shift = true
GameTooltip.lines = {}
TT_CALLBACK(GameTooltip, { hyperlink = linkOf(15325) })
MOD.shift = false
oddsTip = table.concat(GameTooltip.lines, "\n")
check("Shift 재료 내역: 템렙 56 이상 무기는 결정 2.5% · 가루 22.5%(소수 한 자리)",
    oddsTip:find("|T914344:14:14|t 눈부신 큰 결정  2.5% · 1개 | ", 1, true) ~= nil
    and oddsTip:find("|T916204:14:14|t 환영 가루  22.5% · 1~" .. G .. "3|r개 | ", 1, true) ~= nil
    and oddsTip:find("|T916203:14:14|t 상급 영원의 정수  75% · 1~" .. G .. "3|r개 | ", 1, true) ~= nil, oddsTip)
ns.Valuation.SetSalvager(false)
BP.RefreshDE()
check("수거기 보너스를 끄면 원래 개수(색 없음)", BP.frame.nextOdds.text
    == "|T911176:14:14|t 가루 20% (1~2) · |T911175:14:14|t 정수 75% (1~2) · |T911178:14:14|t 결정 5% (1)",
    BP.frame.nextOdds.text)
ns.Valuation.SetSalvager(true)
check("아이콘 태그: 모르는 아이템은 빈 글자", ns.IconTag(123456789) == "" and ns.IconTag(nil) == ""
    and ns.IconTag(11177, 12) == "|T911177:12:12|t ")
ns.ItemIcon = itemIcon0
BP.RefreshDE()
local castsBefore = #SECURE_CASTS
bagDE:Click("LeftButton", false)
check("가방 패널에서 바로 분해(큐 창 없이)", #SECURE_CASTS == castsBefore + 1 and SECURE_CASTS[#SECURE_CASTS].slot == 4)
BAGS[4].isLocked = true
fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast-9", 13262)
-- 꿈가루 2개 + 상급 황천의 정수 1개 = (2 × 24s + 3g24s90c) × 0.95 = 3g54s25c
LOOT = { { link = "|Hitem:11176::::|h[꿈가루]|h", qty = 2 }, { link = "|Hitem:11175::::|h[상급 황천의 정수]|h", qty = 1 } }
fire("LOOT_READY")
LOOT = {}
fire("LOOT_CLOSED")
runTimers()
check("분해 끝 → 다음 아이템(칸 1)을 겨눔", DQ.Pos("G4") == nil and bagDE.attrs["target-slot"] == 1)
check("다음 분해 대상이 바뀜", BP.frame.nextName.text:find("원소술사 허리띠", 1, true) ~= nil, BP.frame.nextName.text)
-- 가방 패널 목록 하나로: 분해 큐(순서대로) → 분해 완료(결과 골드) → 가방의 나머지
local rows = BP.Rows()
check("가방 패널 목록: 큐 → 분해 완료 → 가방", #rows == 7 and rows[1].header == "queue" and rows[2].guid == "G1"
    and rows[3].guid == "G7" and rows[4].header == "done" and rows[5].done ~= nil and rows[5].done.id == 7944
    and rows[6].header == "bag" and rows[7].id == 15325, #rows)
check("묶음 제목: 큐 개수와 예상 값", rows[1].text:find("분해 큐 2개 · 예상 ", 1, true) ~= nil, rows[1].text)
check("묶음 제목: 산 아이템을 분해했으면 결과와 순이익", rows[4].text == "분해 완료 1개 · 결과 3.54g · 순이익 -0.11g", rows[4].text)
check("묶음 제목: 가방", rows[6].text == "가방 1개", rows[6].text)
check("분해한 아이템은 전리품을 챙기기 전(잠김)에도 가방 묶음에 다시 안 나옴", (function()
    for _, it in ipairs(BP.Items()) do if it.guid == "G4" then return false end end
    return true
end)())
local doneRow = BP.frame.list.rows[5]
check("분해 완료 줄: 체크 표시·흐린 아이콘·결과 골드·완료", doneRow.name.text:find("ReadyCheck-Ready", 1, true) ~= nil
    and doneRow.name.text:find("눈부신 미스릴 레이피어", 1, true) ~= nil and doneRow.icon.desaturated == true
    and doneRow.cols[2].text == "+3.54g" and doneRow.cols[4].text == "완료", doneRow.cols[2].text)
check("분해 완료 줄: 구매가, 구매가보다 적게 나오면 결과 빨강", doneRow.cols[3].text == "3.65g"
    and doneRow.cols[2].color[1] == 1 and doneRow.cols[2].color[2] == 0.35 and #ns.db.bought == 0)
check("다음 줄은 흐림을 되돌림", BP.frame.list.rows[7].icon.desaturated == false)
check("방금 분해: 결과 골드와 이익(산 아이템)", BP.frame.last.text:find("방금 분해: ", 1, true) ~= nil
    and BP.frame.last.text:find("→ +3.54g (이익 -0.11g)", 1, true) ~= nil, BP.frame.last.text)
local itemIcon1 = ns.ItemIcon                      -- 재료 아이콘을 아는 게임처럼
ns.ItemIcon = function(x)
    local id = tonumber(x)
    if id and ns.Data.MATERIAL_BY_ID[id] then return 900000 + id end
    return itemIcon1(x)
end
GameTooltip.lines = {}
doneRow.scripts.OnEnter(doneRow)
ns.ItemIcon = itemIcon1
local tip = table.concat(GameTooltip.lines, "\n")
check("분해 완료 툴팁: 나온 재료(이름 대신 아이콘)와 결과 골드", tip:find("|T911176:16:16|t × 2 | 0g45s60c", 1, true) ~= nil
    and not tip:find("꿈가루", 1, true)
    and tip:find("결과 골드 | 3g54s25c", 1, true) ~= nil, tip)
check("분해 완료 툴팁: 구매가와 이익", tip:find("구매가 | 3g65s00c", 1, true) ~= nil
    and tip:find("이익 | -0g10s75c", 1, true) ~= nil, tip)
local headRow = BP.frame.list.rows[1]
check("묶음 제목 줄은 클릭해도 아무것도 안 함", (function()
    local n = DQ.Count()
    headRow.scripts.OnClick(headRow, "LeftButton")
    return DQ.Count() == n and headRow.name.text == rows[1].text
end)())
-- 전투: 시작 이벤트에서 숨기고(아직 잠기기 전), 끝나면 다시 올린다.
COMBAT = true
fire("PLAYER_REGEN_DISABLED")
check("전투 시작 → 가방 패널 [분해] 버튼 숨김·비움", not bagDE:IsShown() and bagDE.attrs.type == nil)
BP.PlaceButton()
check("전투 중에는 다시 올리지 않음", not bagDE:IsShown() and BP.frame.deSlot.text.text:find("전투", 1, true) ~= nil)
COMBAT = false
fire("PLAYER_REGEN_ENABLED")
runTimers()
check("전투 끝 → 다시 올라오고 겨눔", bagDE:IsShown() and bagDE.attrs.type == "spell" and bagDE.attrs["target-slot"] == 1)

-- 세션 기록 [초기화]: 기록과 목록의 분해 완료 묶음을 지운다.
bf.statsReset.scripts.OnClick(bf.statsReset)
runTimers()
check("[초기화] → 세션 기록과 분해 완료 묶음을 지움", #ns.Stats.Done() == 0 and ns.Stats.Summary() == nil
    and BP.Rows()[1].header == "queue" and bf.stats.text == "세션 기록 없음 (분해하면 시작)", bf.stats.text)

-- 패널을 끄면 가방 창 왼쪽 위에 다시 켜는 [DustFlip] 버튼
ns.RunCommand("bag off")
runTimers()
check("/df bag off → 패널 끄고 [DustFlip] 버튼", not BP.frame:IsShown() and BP.opener and BP.opener:IsShown()
    and ns.db.bagPanel.shown == false and not bagDE:IsShown())
check("[분해] 버튼이 숨어 있어도 단축키·/click 으로는 분해", (function()
    local n = #SECURE_CASTS
    bagDE:Click("LeftButton", false)
    return #SECURE_CASTS == n + 1 and SECURE_CASTS[#SECURE_CASTS].slot == 1
end)())
BP.opener.scripts.OnClick(BP.opener)
runTimers()
check("[DustFlip] 버튼으로 다시 켬", BP.frame:IsShown() and not BP.opener:IsShown() and ns.db.bagPanel.shown == true
    and bagDE:IsShown())
ContainerFrame1:Hide()
runTimers()
check("가방을 닫으면 패널·버튼도 닫힘", not BP.frame:IsShown() and not BP.opener:IsShown() and not bagDE:IsShown())
ns.RunCommand("bag")
check("가방 애드온용: /df bag 으로 따로 띄움", BP.frame:IsShown() and BP.floating == true)

-- 가방 창이 화면 아래쪽이면 패널 아래 끝을 가방 창 아래 끝에 맞춘다. 행동 단축바와 겹쳐도 패널만 올리지 않고
-- (0.6.11 까지는 올려서 아래 끝이 가방 창과 어긋났다), 가방 창과 같은 층에 그려 단축바에 가리지 않게 한다.
do
    local cf = ContainerFrame1
    BP.frame:Hide()
    BP.floating = false
    -- 화면 1080 높이, 가방 창은 오른쪽 아래(아래 끝 89, 가운데 350)에 열리고 층은 57(열릴 때 단축바 위로 올라옴)
    cf.GetCenter = function() return 1100, 350 end
    cf.GetEffectiveScale = function() return 1 end
    cf.GetTop = function() return 689 end
    cf.left, cf.right, cf.bottom = 900, 1300, 89
    cf.frameLevel = 57
    UIParent.GetHeight = function() return 1080 end
    UIParent.GetEffectiveScale = function() return 1 end
    BP.frame.GetEffectiveScale = function() return 1 end
    -- 패널 자리 아래쪽과 겹치는 행동 단축바(위 끝 115: 가방 창 아래 끝보다 26 높다. 0.6.11 은 패널을 28 올렸다)
    local bar = newFrame("Frame", "MultiBarBottomLeft")
    bar.left, bar.right, bar.bottom = 120, 640, 70
    bar.GetTop = function() return 115 end
    bar.GetEffectiveScale = function() return 1 end
    rawset(BP.frame, "points", nil)
    cf:Show()
    runTimers()
    local pts = BP.frame.points or {}
    local p = pts[#pts]
    check("가방 창이 아래쪽이면 패널 아래 끝을 가방 창 아래 끝에 맞춤(단축바와 겹쳐도 올리지 않음)", BP.frame:IsShown()
        and not BP.floating and p and p[1] == "BOTTOMRIGHT" and p[2] == cf and p[3] == "BOTTOMLEFT" and p[4] == -6
        and p[5] == 0, p and table.concat({ tostring(p[1]), tostring(p[3]), tostring(p[4]), tostring(p[5]) }, " "))
    check("패널은 가방 창과 같은 층(단축바 위)에 그림", BP.frame:GetFrameLevel() == 57
        and BP.frame:GetFrameStrata() == "MEDIUM")
    -- [분해] 버튼은 자리가 그대로여도 패널 층이 바뀌면 다시 패널 위로 올린다(가리지 않게)
    BP.frame.deSlot.left, BP.frame.deSlot.bottom = 600, 120
    BP.PlaceButton()
    local de = _G.DustFlipDEButton
    check("[분해] 버튼은 패널보다 위", de:IsShown() and de:GetFrameLevel() == 77, de:GetFrameLevel())
    cf.frameLevel = 140                                    -- 다른 가방 창을 눌러 층이 올라간 뒤 다시 엶
    cf:Hide()
    cf:Show()
    runTimers()
    check("가방 창 층이 바뀌면 패널과 [분해] 버튼(자리는 그대로)도 따라감", BP.frame:GetFrameLevel() == 140
        and de:GetFrameLevel() == 160, de:GetFrameLevel())
    cf.frameLevel = 9500
    cf:Hide()
    cf:Show()
    runTimers()
    check("층 상한: 패널 안 프레임과 [분해] 버튼이 올라갈 자리를 남김", BP.frame:GetFrameLevel() == BP.MAX_LEVEL
        and de:GetFrameLevel() == BP.MAX_LEVEL + 20, BP.frame:GetFrameLevel())
    -- 가방 창이 위쪽이어도 아래 끝을 맞춘다(v0.6.13: 0.6.12 까지는 위 끝을 맞춰 아래 끝이 어긋났다)
    cf.GetCenter = function() return 1100, 800 end
    rawset(BP.frame, "points", nil)
    cf:Hide()
    cf:Show()
    runTimers()
    pts = BP.frame.points or {}
    p = pts[#pts]
    check("가방 창이 위쪽이어도 패널 아래 끝을 맞춤(화면 위로 넘치면 화면 안으로 밀림)", p and p[1] == "BOTTOMRIGHT"
        and p[3] == "BOTTOMLEFT" and p[5] == 0 and rawget(BP.frame, "clamped") == true)
    cf:Hide()
    runTimers()
    cf.GetCenter, cf.GetEffectiveScale, cf.GetTop, cf.right, cf.bottom, cf.frameLevel = nil, nil, nil, nil, nil, nil
    UIParent.GetHeight, UIParent.GetEffectiveScale, BP.frame.GetEffectiveScale = nil, nil, nil
    _G.MultiBarBottomLeft = nil
    rawset(BP.frame, "frameLevel", nil)   -- 층 상한 확인에서 올린 층을 지운다(같은 층에서는 내리지 않으므로)
    ns.RunCommand("bag")
end

-- 가방 창이 여러 줄일 때(v0.6.13): 가장 왼쪽 줄의 맨 아래 창에 아래 끝을 맞추고, 열린 가방 창 중 가장 위의 층에 그린다.
-- 2026-12-12 스크린샷: 배낭(오른쪽 줄, 키 큼)과 재료 가방(왼쪽 줄, 짧음)의 아래 끝은 같았는데, 재료 가방 가운데가 화면
-- 위쪽 반이라 0.6.12 는 위 끝을 맞춰 패널 아래 끝이 가방 창들보다 130쯤 아래로 내려갔다.
do
    local back, reag, small = ContainerFrame1, ContainerFrame2, ContainerFrame3
    local function lastPoint(fr)
        local pts = rawget(fr or BP.frame, "points") or {}
        return pts[#pts] or {}, #pts
    end
    -- 화면 좌표(위로 갈수록 큼): 왼쪽 끝, 아래 끝, 층
    local function at(fr, left, bottom, level)
        fr.left, fr.bottom, fr.frameLevel = left, bottom, level
    end
    ns.db.bagPanel.shown = true
    BP.frame:Hide()
    BP.floating = false
    at(back, 790, 336, 60)                                -- 배낭: 오른쪽 줄
    at(reag, 600, 336, 70)                                -- 재료 가방: 왼쪽 줄(짧아서 가운데가 화면 위쪽 반)
    reag.GetCenter = function() return 690, 530 end
    back:Show()
    reag:Show()
    runTimers()
    local p = lastPoint()
    check("가장 왼쪽 줄의 창(짧은 재료 가방)에 붙이고 아래 끝을 맞춤", BP.frame:IsShown() and not BP.floating
        and p[1] == "BOTTOMRIGHT" and p[2] == reag and p[3] == "BOTTOMLEFT" and p[4] == -6 and p[5] == 0,
        tostring(p[1]) .. " " .. tostring(p[2] == back and "배낭" or p[2] == reag and "재료 가방" or p[2]))
    check("패널 층: 열린 가방 창 중 가장 위(70)", BP.frame:GetFrameLevel() == 70 and BP.frame:GetFrameStrata() == "MEDIUM",
        BP.frame:GetFrameLevel())
    reag:Hide()
    runTimers()
    p = lastPoint()
    check("재료 가방을 닫으면 배낭 아래 끝에 맞춤", BP.frame:IsShown() and p[1] == "BOTTOMRIGHT" and p[2] == back
        and p[3] == "BOTTOMLEFT")
    check("가방 창을 닫아도 패널 층은 내리지 않음(70 그대로: 경매장 위로 올린 패널이 다시 숨지 않게)",
        BP.frame:GetFrameLevel() == 70, BP.frame:GetFrameLevel())
    back:Hide()
    reag:Show()
    runTimers()
    p = lastPoint()
    check("재료 가방만 남겨도 그 창 아래 끝에 맞춤", BP.frame:IsShown() and p[1] == "BOTTOMRIGHT" and p[2] == reag)
    back:Show()
    runTimers()

    -- 같은 줄에 둘이 쌓임: 번호가 빠른 재료 가방(2)이 위, 작은 가방(3)이 맨 아래. 맨 아래 창에 맞춘다.
    at(small, 600, 336, 65)
    at(reag, 600, 523, 80)
    small:Show()
    runTimers()
    p = lastPoint()
    check("같은 줄에 여럿이면 맨 아래 창(번호가 늦어도)에 맞춤", p[1] == "BOTTOMRIGHT" and p[2] == small,
        tostring(p[2] == reag and "재료 가방(위)" or p[2]))
    check("패널 층: 붙인 창(65)보다 위에 그려지는 가방 창이 있으면 그 층(80)", BP.frame:GetFrameLevel() == 80,
        BP.frame:GetFrameLevel())
    at(small, 600.5, 336, 65)                             -- 왼쪽 끝이 조금(2 안) 달라도 같은 줄
    at(reag, 599.5, 523, 80)
    BP.Dock()
    check("왼쪽 끝이 조금 달라도 같은 줄로 봄", lastPoint()[2] == small)
    small:Hide()
    at(reag, 600, 336, 70)
    runTimers()

    -- 가방 창 크기 비율이 다르면 화면 좌표로 견준다: 재료 가방 900 × 0.6 = 540 이 배낭 790 보다 왼쪽
    reag.left = 900
    reag.GetEffectiveScale = function() return 0.6 end
    BP.Dock()
    check("가방 창 크기 비율이 달라도 화면에서 가장 왼쪽 창에 붙임", lastPoint()[2] == reag)
    reag.left, reag.GetEffectiveScale = 600, nil
    BP.Dock()

    -- 가방 창의 위치·층이 비밀값이면 그 값은 못 읽은 것으로 본다(셈하다 멈추면 패널이 붙지도 않는다)
    at(small, 300, 336, nil)
    small.GetLeft = function() return SECRET_NUM end         -- 가장 왼쪽이지만 위치를 못 읽음
    small.shown = true                                        -- (여는 알림 없이 바로 붙여 본다)
    local okDock, errDock = pcall(BP.Dock)
    check("가방 창 위치가 비밀값이면 그 창은 건너뛰고 붙임", okDock and lastPoint()[2] == reag, errDock)
    small.GetLeft, small.left = nil, 950                     -- 오른쪽 창, 이번엔 층이 비밀값
    small.GetFrameLevel = function() return SECRET_NUM end
    okDock, errDock = pcall(BP.Dock)
    check("다른 가방 창의 층이 비밀값이면 그 층은 빼고 맞춤", okDock and lastPoint()[2] == reag
        and BP.frame:GetFrameLevel() == 80, errDock or BP.frame:GetFrameLevel())
    small.GetFrameLevel, small.shown = nil, false

    -- 가방 창을 끌어 옮김(BlizzMove 등): 열고 닫는 알림이 없어도 화면 갱신 때(0.2초마다) 붙일 창을 다시 본다
    local onUpdate = BP.frame.scripts.OnUpdate
    local _, n0 = lastPoint()
    onUpdate(BP.frame, 0.3)
    onUpdate(BP.frame, 0.3)
    local _, n1 = lastPoint()
    check("가방 창이 그대로면 다시 붙이지 않음", n1 == n0, n0 .. " → " .. n1)
    back.left, back.bottom = 400, 200                     -- 배낭을 재료 가방 왼쪽 아래로 끌어 옮김
    onUpdate(BP.frame, 0.05)
    check("붙일 창은 0.2초마다 확인", lastPoint()[2] == reag)
    onUpdate(BP.frame, 0.2)
    p = lastPoint()
    check("가방 창을 끌어 옮기면 새로 가장 왼쪽인 창 아래 끝에 다시 맞춤", p[1] == "BOTTOMRIGHT" and p[2] == back
        and p[3] == "BOTTOMLEFT")

    -- 패널을 꺼 두면 [DustFlip] 버튼이 같은 창 왼쪽 위에 있고, 가방 창을 옮기면 따라간다
    ns.RunCommand("bag off")
    runTimers()
    local o = BP.opener
    check("패널을 끄면 [DustFlip] 버튼은 붙인 창 왼쪽 위", o:IsShown() and lastPoint(o)[1] == "TOPRIGHT"
        and lastPoint(o)[2] == back)
    back.left, back.bottom = 790, 336                     -- 배낭을 제자리로
    o.scripts.OnUpdate(o, 0.3)
    check("[DustFlip] 버튼도 가방 창을 옮기면 따라감", lastPoint(o)[2] == reag and lastPoint(o)[3] == "TOPLEFT")
    o.scripts.OnClick(o)
    runTimers()
    check("다시 켜면 가장 왼쪽 줄 창에 붙음", BP.frame:IsShown() and lastPoint()[2] == reag)

    -- 따로 띄운 패널은 가방 창을 옮겨도 그대로
    back:Hide()
    reag:Hide()
    runTimers()
    ns.RunCommand("bag")
    local _, nf = lastPoint()
    onUpdate(BP.frame, 0.3)
    check("따로 띄운 패널은 붙이지 않음", BP.floating == true and select(2, lastPoint()) == nf)
    for _, fr in ipairs({ back, reag, small }) do
        fr.bottom, fr.frameLevel, fr.GetCenter = nil, nil, nil
    end
    back.left, reag.left, small.left = 900, nil, nil
end

-- 경매장 창이 패널을 덮었을 때(v0.6.13): 패널·가방 창을 누르거나 패널을 켜면 패널을 앞으로(가방 창처럼).
-- 덮은 창이 없으면 올리지 않는다(누를 때마다 올리면 [분해] 버튼 위로 층이 끝없이 오른다).
-- 2026-12-13 스크린샷: 가방 창은 경매장 위인데 패널은 경매장 뒤라 아래쪽 버튼 줄만 보였다. 넷째 판(v0.6.13): 덮은 프레임이
-- 있으면 level 을 그 위로 두고, 게임의 '맨 앞으로'(Raise)로 패널을 올린 뒤 [분해] 버튼을 그 위로 올린다. 경매장 같은
-- toplevel 창은 level 과 따로 게임이 올린 층으로 그려져서(게임 안: 경매장 level 1 이 패널 level 501 을 덮음) level 만으로는
-- 못 이긴다. 누름·켬은 다음 화면에서 한다(게임이 누른 창을 먼저 올린다): click 이 타이머까지 돌린다.
do
    local back, AH, de, W = ContainerFrame1, AuctionHouseFrame, _G.DustFlipDEButton, ns.W
    local saved = { shown = AH.shown, level = rawget(AH, "frameLevel"), strata = rawget(AH, "strata") }
    local foci, ahOpen0 = GetMouseFoci, ns.ahOpen
    local focus
    GetMouseFoci = function() return { focus } end
    -- 화면 좌표(왼, 오, 아래, 위)
    local function box(fr, l, r, b, t)
        fr.left, fr.right, fr.bottom = l, r, b
        fr.GetTop = function() return t end
    end
    local function click(fr)
        focus = fr
        fire("GLOBAL_MOUSE_DOWN", "LeftButton")
        local top = fr                                      -- 게임: 누른 곳의 toplevel 창을 맨 앞으로(알림 다음이라 침)
        while type(top) == "table" and not rawget(top, "toplevel") do top = rawget(top, "parent") end
        if type(top) == "table" then top:Raise() end
        runTimers()                                         -- 다음 화면
    end
    local function lastNote()
        local ev = ns.db.layerLog and ns.db.layerLog.events
        return ev and ev[#ev] or ""
    end
    local function hasNote(pattern)
        for _, e in ipairs(ns.db.layerLog and ns.db.layerLog.events or {}) do
            if e:match(pattern) then return true end
        end
        return false
    end
    ns.db.layerLog = nil
    local ahList = CreateFrame("Frame", nil, AH)            -- 경매장 목록(창보다 높이 그려짐)
    AH.GetChildren = function() return ahList end
    -- 패널 안의 프레임과 [분해] 버튼은 패널 위에 겹쳐 있어도 덮은 창이 아니다(셈하면 누를 때마다 올라감)
    local inner = CreateFrame("Frame", nil, BP.frame)
    inner.GetFrameLevel = function() return (BP.frame:GetFrameLevel() or 0) + 2 end
    BP.frame.GetChildren = function() return inner end
    box(inner, 340, 680, 110, 600)
    box(de, 600, 640, 120, 160)
    -- 애드온이 못 만지는 창(forbidden): IsForbidden 말고는 무엇을 읽어도 오류
    local forbidden = setmetatable({}, { __index = function(_, k)
        if k == "IsForbidden" then return function() return true end end
        error("forbidden: " .. tostring(k))
    end })
    UIParent.GetChildren = function() return forbidden, AH, back, BP.frame, de end
    ns.db.bagPanel.shown = true
    rawset(BP.frame, "frameLevel", nil)
    back.left, back.bottom, back.frameLevel = 700, 100, 100
    back:Show()
    runTimers()
    check("가방 창을 열면 패널이 가방 창 층(100)", BP.frame:IsShown() and not BP.floating
        and BP.frame:GetFrameLevel() == 100, BP.frame:GetFrameLevel())
    box(BP.frame, 330, 690, 100, 616)
    box(AH, 55, 830, 300, 900)
    box(ahList, 230, 820, 320, 880)
    AH.shown, ahList.shown = true, true
    rawset(AH, "frameLevel", 150)                           -- 경매장을 눌러 가방 창·패널 위로
    rawset(ahList, "frameLevel", 160)
    local cov, coverTop, coverBy = BP.Covered(BP.frame)
    check("경매장이 패널을 덮음: 덮은 것 가운데 가장 높은 층(목록 160)과 그 프레임",
        cov == true and coverTop == 160 and coverBy == ahList, coverTop)
    rawset(AH, "frameLevel", 170)
    cov, coverTop, coverBy = BP.Covered(BP.frame)
    check("먼저 본 창(170)이 더 높으면 그 창(나중에 본 목록 160이 아님)", coverTop == 170 and coverBy == AH, coverTop)
    rawset(AH, "frameLevel", 150)

    click(BP.frame.head)                                    -- 패널 안(열 제목 줄)을 누름
    BP.PlaceButton()
    check("패널을 누르면 덮은 목록(160) 바로 위로(Raise 없이 층을 직접 정함)", BP.frame:GetFrameLevel() == 161,
        BP.frame:GetFrameLevel())
    check("[분해] 버튼도 다시 패널 위로", de:GetFrameLevel() == 181, de:GetFrameLevel())
    check("층 기록: 누름·덮은 층·바뀐 층", lastNote():find("front click pane covered=true top=160 by=", 1, true) ~= nil
        and lastNote():find(" 100>161", 1, true) ~= nil, lastNote())
    local snap = table.concat(ns.db.layerLog.snap or {}, "\n")
    check("층 기록: 그때 창들의 층(가방 패널, 경매장 창 안 가장 높은 프레임)",
        snap:find("DustFlipBagPanel MEDIUM 161", 1, true) ~= nil and snap:find("AH max MEDIUM 160", 1, true) ~= nil
        and snap:find("AH scanned 2", 1, true) ~= nil, snap)
    click(BP.frame)
    check("덮은 창이 없으면 다시 눌러도 올리지 않음(층이 끝없이 오르지 않음)", BP.frame:GetFrameLevel() == 161,
        BP.frame:GetFrameLevel())
    rawset(AH, "frameLevel", 250)                           -- 경매장을 누름: 게임이 경매장을 위로
    rawset(ahList, "frameLevel", 260)
    click(ahList)
    check("경매장을 누르면 경매장이 위(패널은 그대로)", BP.frame:GetFrameLevel() == 161, BP.frame:GetFrameLevel())
    click(nil)                                              -- 게임 화면을 누름
    check("게임 화면을 눌러도 그대로", BP.frame:GetFrameLevel() == 161)
    local slot = CreateFrame("Button", nil, back)          -- 가방 칸
    click(slot)
    check("가방 창(칸)을 누르면 패널도 경매장 위로(목록 260 위)", BP.frame:GetFrameLevel() == 261,
        BP.frame:GetFrameLevel())
    -- 넷째 판: 게임의 '맨 앞으로'(Raise). 패널·[분해] 버튼은 가방 창처럼 toplevel 이고, 패널 다음에 버튼을 올린다.
    check("패널·[분해] 버튼은 가방 창처럼 toplevel(게임이 보일 때·누를 때 올림)", BP.frame:IsToplevel() and de:IsToplevel())
    check("누르면 패널을 게임의 맨 앞으로(Raise), 그다음 [분해] 버튼을 그 위로", raisedAt(BP.frame) > 0
        and raisedAt(de) > raisedAt(BP.frame), raisedAt(BP.frame) .. " " .. raisedAt(de))
    check("층 기록: 게임이 올린 층(level/올린 층)까지, 패널·[분해] 버튼·경매장",
        lastNote():find(" | now 261/2", 1, true) ~= nil and lastNote():find(" de 181/2", 1, true) ~= nil
        and lastNote():find(" ah 250", 1, true) ~= nil, lastNote())
    check("층 숫자: 올리지 않았으면 level 만, 올렸으면 level/올린 층", W.LevelText(AH) == "250"
        and W.LevelText(BP.frame):match("^261/%d+$") ~= nil, W.LevelText(BP.frame))
    RAISES = {}
    click(ahList)
    check("경매장을 누르면 패널을 올리지 않음(경매장이 위로 오는 것은 그대로)", raisedAt(BP.frame) == 0)
    local reag = ContainerFrame2                            -- 가방을 하나 더 엶: 게임이 그 창을 맨 앞으로
    reag:Show()
    runTimers()
    check("가방 창이 새로 열리면 이미 보이던 패널도 맨 앞으로(가방 창과 같이), 그다음 [분해] 버튼",
        raisedAt(BP.frame) > 0 and raisedAt(de) > raisedAt(BP.frame)
        and lastNote():find("front dock pane", 1, true) ~= nil, lastNote())
    RAISES = {}
    reag:Hide()
    runTimers()
    check("가방 창 하나를 닫을 때는 올리지 않음(경매장을 눌러 올렸으면 그대로)", raisedAt(BP.frame) == 0)
    RAISES = {}
    COMBAT = true
    BP.BringToFront()
    COMBAT = false
    check("전투 중에는 패널만 올리고 [분해] 버튼(보안 버튼)은 그대로", raisedAt(BP.frame) > 0 and raisedAt(de) == 0)
    RAISES = {}
    rawset(BP.frame, "frameLevel", 262)                     -- 패널 층이 바뀜: [분해] 버튼 자리를 다시 맞춘다
    BP.PlaceButton()
    check("[분해] 버튼 자리를 다시 맞추면 버튼도 맨 앞으로(층을 다시 정해 올린 것이 풀려도)", raisedAt(de) > 0
        and de:GetFrameLevel() == 282, de:GetFrameLevel())
    rawset(BP.frame, "frameLevel", 261)
    BP.PlaceButton()
    ns.ahOpen = true
    click(BP.frame.head)
    runTimers()
    check("층 기록: 누르고 조금 뒤 무엇을 눌렀는지(게임이 누른 창을 올린 뒤의 층)",
        hasNote("^%d+:%d+:%d+ click "), lastNote())

    -- 덮었는지 보기: 창 안의 프레임, 다른 strata, 숨은 창, 겹치지 않음
    rawset(AH, "frameLevel", 100)
    rawset(ahList, "frameLevel", 400)
    check("창은 아래여도 창 안의 프레임(목록 400)이 위면 덮음", BP.Covered(BP.frame) == true)
    box(ahList, 700, 820, 620, 880)
    check("창 안의 프레임이 겹치지 않으면 덮지 않음", BP.Covered(BP.frame) == false)
    box(ahList, 230, 820, 320, 880)
    rawset(AH, "strata", "HIGH")
    rawset(ahList, "strata", "HIGH")
    check("다른 strata 의 창은 셈하지 않음(층으로는 못 올림)", BP.Covered(BP.frame) == false)
    rawset(AH, "strata", nil)
    rawset(ahList, "strata", nil)
    AH.shown = false
    check("닫힌 창은 셈하지 않음", BP.Covered(BP.frame) == false)
    AH.shown = true
    box(AH, 55, 320, 300, 900)
    box(ahList, 60, 320, 320, 880)
    check("겹치지 않는 창은 셈하지 않음", BP.Covered(BP.frame) == false)
    box(AH, 55, 830, 300, 900)
    box(ahList, 230, 820, 320, 880)
    -- 경매장 창을 먼저 본다: 앞선 창(다른 애드온)의 프레임으로 살펴볼 수가 다 차도 경매장은 놓치지 않는다
    local crowd, kids = CreateFrame("Frame"), {}
    box(crowd, 0, 2000, 0, 2000)
    for i = 1, 10 do
        kids[i] = CreateFrame("Frame", nil, crowd)
        rawset(kids[i], "frameLevel", 1)
    end
    crowd.GetChildren = function() return unpack(kids) end
    UIParent.GetChildren = function() return forbidden, crowd, back, BP.frame, de, AH end
    local scan0 = BP.COVER_SCAN
    BP.COVER_SCAN = 5
    check("경매장 창을 먼저 봄(앞선 창의 프레임으로 살펴볼 수가 차도)", BP.Covered(BP.frame) == true)
    BP.COVER_SCAN = 1
    check("살펴보는 프레임 수에는 상한(1이면 경매장 창만, 그 안의 목록은 못 봄)", BP.Covered(BP.frame) == false)
    BP.COVER_SCAN = scan0
    UIParent.GetChildren = function() return forbidden, AH, back, BP.frame, de end
    local covered0 = BP.Covered
    BP.Covered = function() error("boom") end
    click(BP.frame)
    BP.Covered = covered0
    check("덮었는지 보다 오류가 나도 누르기는 그대로(기록에 오류)", lastNote():find("covered=error", 1, true) ~= nil
        and BP.frame:GetFrameLevel() == 261, lastNote())

    -- 비밀값(v0.6.13 셋째 판): 2026-12-13 게임 안 층 기록에서 누를 때마다 "covered=error … arithmetic on local 'l'
    -- (a secret number value …)" 였고 패널 층은 2 그대로 경매장 뒤였다. 어떤 창의 위치가 비밀값이라 셈하다 통째로
    -- 멈췄다. 이제 못 읽는 값은 건너뛰고 나머지 창은 그대로 본다.
    local veiled = CreateFrame("Frame")                     -- 왼쪽 끝이 비밀값인 창(패널과 겹치고 더 높음)
    box(veiled, 0, 2000, 0, 2000)
    veiled.GetLeft = function() return SECRET_NUM end
    rawset(veiled, "frameLevel", 900)
    UIParent.GetChildren = function() return forbidden, veiled, AH, back, BP.frame, de end
    click(BP.frame)
    check("위치가 비밀값인 창이 있어도 덮은 경매장 목록(400) 위로(그 창은 건너뜀)", BP.frame:GetFrameLevel() == 401,
        BP.frame:GetFrameLevel())
    check("층 기록: 오류 없이 덮음, 못 읽은 창 수", lastNote():find("covered=true top=400", 1, true) ~= nil
        and lastNote():find(" unread=1:", 1, true) ~= nil, lastNote())
    local hush = CreateFrame("Frame", nil, AH)              -- 경매장 안의 층이 비밀값인 프레임: 그것만 건너뜀
    box(hush, 230, 820, 320, 880)
    hush.GetFrameLevel = function() return SECRET_NUM end
    local inside = CreateFrame("Frame", nil, hush)          -- 그 안의 프레임은 본다
    box(inside, 230, 820, 320, 880)
    rawset(inside, "frameLevel", 430)
    hush.GetChildren = function() return inside end
    AH.GetChildren = function() return ahList, hush end
    click(BP.frame)
    check("층이 비밀값인 프레임은 건너뛰고 그 안의 프레임(430)은 봄", BP.frame:GetFrameLevel() == 431,
        BP.frame:GetFrameLevel())
    check("층 기록의 창 층 줄도 비밀값에 멈추지 않음", ns.db.layerLog.snap[1] ~= "snap error"
        and table.concat(ns.db.layerLog.snap, "\n"):find("AH max MEDIUM 430", 1, true) ~= nil,
        table.concat(ns.db.layerLog.snap, " | "))
    local scanTop = W.ScanLayers(AH, 100)
    check("층 살펴보기도 비밀값 층은 건너뜀(그 안의 430)", scanTop.MEDIUM ~= nil and scanTop.MEDIUM.level == 430
        and scanTop.MEDIUM.frame == inside, scanTop.MEDIUM and scanTop.MEDIUM.level)
    check("층 한 줄: 비밀값은 secret", W.LayerLine(hush, "hush") == "hush MEDIUM secret", W.LayerLine(hush, "hush"))
    local broken = CreateFrame("Frame")                     -- 읽다 오류가 나는 창(다른 애드온): 그 창만 건너뜀
    broken.IsShown = function() error("boom") end
    UIParent.GetChildren = function() return forbidden, broken, AH, back, BP.frame, de end
    rawset(inside, "frameLevel", 440)
    click(BP.frame)
    check("창 하나를 읽다 오류가 나도 그 창만 건너뛰고 경매장 위로(440 위)", BP.frame:GetFrameLevel() == 441
        and lastNote():find(" bad=1", 1, true) ~= nil, lastNote())
    UIParent.GetChildren = function() return forbidden, AH, back, BP.frame, de end
    AH.GetChildren = function() return ahList end

    -- 켤 때도 앞으로
    rawset(AH, "frameLevel", 500)
    rawset(ahList, "frameLevel", 510)
    local o = BP.CreateOpener()
    box(o, 610, 690, 580, 600)
    BP.Toggle(false)
    check("[DustFlip] 버튼도 가방 창과 같은 층, toplevel", o:IsShown() and o:GetFrameLevel() == 100 and o:IsToplevel(),
        o:GetFrameLevel())
    RAISES = {}
    runTimers()
    check("새로 보인 [DustFlip] 버튼은 다음 화면에서 덮은 경매장 위로(목록 510 위), 게임의 맨 앞으로",
        o:GetFrameLevel() == 511 and raisedAt(o) > 0, o:GetFrameLevel())
    rawset(AH, "frameLevel", 550)                           -- 경매장을 눌러 위로
    rawset(ahList, "frameLevel", 560)
    click(slot)
    check("패널을 꺼 두었으면 가방 창을 누를 때 [DustFlip] 버튼을 앞으로(목록 560 위)", o:GetFrameLevel() == 561,
        o:GetFrameLevel())
    BP.Toggle(true)
    runTimers()
    check("패널을 켜면 덮은 경매장 위로", BP.frame:IsShown() and BP.frame:GetFrameLevel() == 561,
        BP.frame:GetFrameLevel())
    rawset(AH, "frameLevel", 9000)
    click(BP.frame)
    check("층 상한(8000)을 넘겨 올리지 않음", BP.frame:GetFrameLevel() == BP.MAX_LEVEL, BP.frame:GetFrameLevel())

    -- 가방 창을 다시 열면(패널이 새로 보이면) 다음 화면에서 앞으로: 가방 창은 열릴 때 맨 위로 올라온다
    rawset(AH, "frameLevel", 600)
    rawset(ahList, "frameLevel", 610)
    back:Hide()
    runTimers()
    rawset(BP.frame, "frameLevel", nil)
    back:Show()
    runTimers()
    check("가방 창을 다시 열면 패널이 덮은 경매장 위로(목록 610 위)", BP.frame:IsShown()
        and BP.frame:GetFrameLevel() == 611 and lastNote():find("front dock pane covered=true top=610", 1, true) ~= nil,
        BP.frame:GetFrameLevel())
    rawset(AH, "frameLevel", 700)                           -- 경매장을 눌러 위로
    rawset(ahList, "frameLevel", 710)
    BP.Dock()
    runTimers()
    check("이미 보이던 패널은 다시 붙여도 올리지 않음(경매장을 누른 뒤 가방 하나를 열고 닫을 때)",
        BP.frame:GetFrameLevel() == 611, BP.frame:GetFrameLevel())

    -- 경매장 뒤의 가방 창에 붙은 [DustFlip] 버튼(v0.6.23). 2026-12-16 스크린샷: 패널을 꺼 두고 경매장을 연 뒤 결합된
    -- 배낭을 누르자, 경매장 뒤에 깔린 왼쪽 가방 창(버튼을 붙인 창)은 그대로인데 버튼만 경매장 목록 한가운데로 떠올랐다.
    -- 어느 창이 위인지는 게임이 올린 차례(GetRaisedFrameLevel)로 보고, 못 읽으면 직접 센 차례로 본다.
    do
        local pane = _G.DustFlipPanel
        local paneShown0 = pane.shown
        box(back, 700, 900, 100, 616)                       -- 버튼 자리(가방 창 왼쪽 위 700, 616)가 경매장 창 안
        box(reag, 950, 1150, 100, 616)                      -- 오른쪽 가방 창(스크린샷의 결합된 배낭 자리)
        rawset(back, "raisedLevel", 40)                     -- 경매장(50)이 가방 창(40)보다 나중에 올라옴
        rawset(AH, "raisedLevel", 50)
        BP.Toggle(false)                                    -- 패널을 끔: 가방 창 왼쪽 위에 [DustFlip] 버튼
        runTimers()
        check("가방 창이 경매장 뒤면 [DustFlip] 버튼도 뒤라 감춤(투명, 클릭은 뒤로)", BP.dockedTo == back
            and BP.OpenerBehindAH() == true and o:IsShown() and o:GetAlpha() == 0 and not o:IsMouseEnabled(),
            o:GetAlpha())
        check("층 기록: 버튼을 감춘 까닭(덮은 창, 올린 차례)", hasNote("opener behind %S+ raised 40<50"), lastNote())
        RAISES = {}
        local level0 = o:GetFrameLevel()
        reag:Show()                                         -- 가방 창을 하나 더 엶: 게임이 그 창을 맨 앞으로
        runTimers()
        click(reag)                                         -- 그 가방 창을 누름(스크린샷의 버그)
        check("다른 가방 창을 열거나 눌러도 경매장 뒤의 [DustFlip] 버튼은 올리지 않음(감춘 채)", BP.dockedTo == back
            and raisedAt(o) == 0 and o:GetFrameLevel() == level0 and o:GetAlpha() == 0, o:GetFrameLevel())
        check("층 기록: 버튼이 경매장 뒤라 올리지 않음", hasNote("front click opener behind%-ah"), lastNote())
        rawset(back, "toplevel", true)                      -- 가방 창은 toplevel: 누르면 게임이 맨 앞으로
        rawset(AH, "toplevel", true)
        click(slot)                                         -- 버튼을 붙인 가방 창을 누름: 경매장 위로
        check("버튼을 붙인 가방 창을 누르면 버튼도 다시 보이고 맨 앞으로(가방 창 다음)", BP.OpenerBehindAH() == false
            and o:GetAlpha() == 1 and o:IsMouseEnabled() and raisedAt(o) > raisedAt(back),
            raisedAt(o) .. " " .. raisedAt(back))
        click(ahList)                                       -- 경매장을 누름: 게임이 경매장을 맨 앞으로
        o.scripts.OnUpdate(o, 0.3)                          -- 화면 갱신(0.2초마다)
        check("경매장을 누르면 버튼도 다시 경매장 뒤(감춤)", BP.OpenerBehindAH() == true and o:GetAlpha() == 0
            and not o:IsMouseEnabled(), o:GetAlpha())
        AH.shown = false                                    -- 경매장을 닫음
        o.scripts.OnUpdate(o, 0.3)
        check("경매장을 닫으면 버튼이 다시 보임", o:GetAlpha() == 1 and o:IsMouseEnabled(), o:GetAlpha())
        AH.shown = true
        o.scripts.OnUpdate(o, 0.3)
        check("경매장을 다시 열면(경매장이 위) 다시 감춤", o:GetAlpha() == 0, o:GetAlpha())

        box(back, 900, 1100, 100, 616)                      -- 버튼 자리가 경매장 창 밖(오른쪽)
        check("버튼 자리가 경매장 창 밖이면 경매장이 위여도 덮이지 않음", BP.OpenerBehindAH() == false)
        back.GetTop = function() return SECRET_NUM end
        check("가방 창 위치를 못 읽으면(비밀값) 덮이지 않은 것으로(전처럼 보임)", BP.OpenerBehindAH() == false)
        box(back, 700, 900, 100, 616)
        rawset(AH, "strata", "HIGH")
        rawset(back, "raisedLevel", 99999)
        check("경매장이 더 높은 strata 면 가방 창을 나중에 올렸어도 덮임", BP.OpenerBehindAH() == true)
        rawset(AH, "strata", "LOW")
        rawset(back, "raisedLevel", 1)
        check("경매장이 더 낮은 strata 면 덮이지 않음", BP.OpenerBehindAH() == false)
        rawset(AH, "strata", nil)

        pane.shown = true
        box(pane, 832, 1100, 300, 900)                      -- 경매장 창 오른쪽의 DustFlip 패널
        box(back, 900, 1100, 100, 616)                      -- 버튼 자리가 DustFlip 패널 안(경매장 창 밖)
        rawset(back, "raisedLevel", 60)
        rawset(pane, "raisedLevel", 70)
        check("경매장 옆 DustFlip 패널이 가방 창보다 위면 그 뒤도 덮임", BP.OpenerBehindAH() == true)
        rawset(pane, "raisedLevel", 55)
        check("DustFlip 패널이 가방 창보다 아래면 덮이지 않음", BP.OpenerBehindAH() == false)
        pane.left, pane.right, pane.bottom, pane.GetTop = nil, nil, nil, nil
        rawset(pane, "raisedLevel", nil)
        pane.shown = paneShown0

        -- 올린 차례를 못 읽을 때(비밀값·없는 클라이언트): 가방 창·경매장 창이 보이거나 그 안을 누른 차례
        box(back, 700, 900, 100, 616)
        back.GetRaisedFrameLevel = function() return SECRET_NUM end
        click(ahList)                                       -- 경매장을 나중에 누름
        o.scripts.OnUpdate(o, 0.3)
        check("올린 차례를 못 읽으면 직접 센 차례로: 경매장을 나중에 누르면 덮임", BP.OpenerBehindAH() == true
            and o:GetAlpha() == 0, o:GetAlpha())
        RAISES = {}
        click(slot)                                         -- 가방 창을 나중에 누름
        check("…가방 창을 나중에 누르면 다시 보이고 맨 앞으로", BP.OpenerBehindAH() == false and o:GetAlpha() == 1
            and raisedAt(o) > 0, o:GetAlpha())
        AH:Hide()
        AH:Show()                                           -- 경매장 창이 다시 보임(보일 때 차례를 매김)
        o.scripts.OnUpdate(o, 0.3)
        check("…경매장 창이 나중에 보이면 덮임", BP.OpenerBehindAH() == true and o:GetAlpha() == 0, o:GetAlpha())
        back.GetRaisedFrameLevel = nil

        rawset(back, "toplevel", nil)
        rawset(AH, "toplevel", nil)
        rawset(back, "raisedLevel", nil)
        rawset(AH, "raisedLevel", nil)
        back.right, back.GetTop = nil, nil
        reag:Hide()
        reag.left, reag.right, reag.bottom, reag.GetTop = nil, nil, nil, nil
        BP.Toggle(true)
        runTimers()
        check("패널을 다시 켜면 [DustFlip] 버튼은 숨김", BP.frame:IsShown() and not o:IsShown())
    end

    -- 층 기록의 크기: 최근 줄만, 횟수 상한 없음(오래 켜 둔 날도 마지막 때를 남김), 층은 잇단 기록마다 조금 뒤 한 번,
    -- 판이 바뀌면 새로
    for _ = 1, 200 do W.NoteLayer("t", "x") end
    check("층 기록은 최근 " .. W.LAYER_EVENTS .. "줄만", #ns.db.layerLog.events == W.LAYER_EVENTS)
    W.NoteLayer("over", "cap")
    check("기록 횟수 상한 없음(120번이 넘어도 마지막 때를 남김)", lastNote():find("over cap", 1, true) ~= nil, lastNote())
    runTimers()
    local snaps, snap0 = 0, W.SnapLayers
    W.SnapLayers = function() snaps = snaps + 1 return snap0() end
    ns.db.layerLog.snap = nil
    for _ = 1, 5 do W.NoteLayer("t", "x") end
    check("층은 조금 뒤에 적음(누른 창을 게임이 올린 뒤)", ns.db.layerLog.snap == nil)
    runTimers()
    W.SnapLayers = snap0
    check("층은 잇단 기록마다 한 번만 적음", snaps == 1 and type(ns.db.layerLog.snap) == "table", snaps)
    ns.db.layerLog.version = "old"
    W.NoteLayer("new", "ver")
    check("판이 바뀌면 지난 기록은 지움", #ns.db.layerLog.events == 1 and ns.db.layerLog.version == ns.version)

    GetMouseFoci, ns.ahOpen = foci, ahOpen0
    UIParent.GetChildren, AH.GetChildren, AH.GetTop, BP.frame.GetTop = nil, nil, nil, nil
    BP.frame.GetChildren, de.GetTop, de.left, de.right, de.bottom = nil, nil, nil, nil, nil
    o.GetTop, o.left, o.right, o.bottom = nil, nil, nil, nil
    AH.left, AH.right, AH.bottom = nil, nil, nil
    BP.frame.left, BP.frame.right, BP.frame.bottom = nil, nil, nil
    AH.shown = saved.shown
    rawset(AH, "frameLevel", saved.level)
    rawset(AH, "strata", saved.strata)
    rawset(BP.frame, "frameLevel", nil)
    back:Hide()
    runTimers()
    back.left, back.bottom, back.frameLevel = 900, nil, nil
end

------------------------------------------------------------------ 17-2. 스크롤 막대
local listParent, listTop = CreateFrame("Frame"), CreateFrame("Frame")
local lst = ns.W.List(listParent, listTop, 3, 18, { 20 }, { fill = function(row, it) row.name:SetText(it) end })
lst.rangeText = listParent:CreateFontString()
local ten = {}
for i = 1, 10 do ten[i] = "item" .. i end
lst:SetItems(ten)
check("스크롤 막대: 넘칠 때 보임", lst.bar:IsShown() and lst.rangeText.text == "1-3 / 10", lst.rangeText.text)
lst.bar.scripts.OnValueChanged(lst.bar, 5, true)
check("막대를 끌면 목록이 넘어감", lst.offset == 5 and lst.rows[1].name.text == "item6" and lst.rangeText.text == "6-8 / 10")
lst:Scroll(-1)
check("휠로 끝까지", lst.offset == 7 and lst.rangeText.text == "8-10 / 10")
lst:SetItems({ "a", "b" })
check("다 들어가면 막대 숨김", not lst.bar:IsShown() and lst.rangeText.text == "" and lst.offset == 0)

------------------------------------------------------------------ 17-3. 분해 기록 창(날짜별, 지우기)
do
    local Log, LF = ns.Log, ns.LogFrame
    check("분해 기록은 세션을 끊어도 남음", #Log.List() >= 109, #Log.List())
    -- 날짜가 분명하게: 어제·오늘 정오에 기록 4개(경매장에서 산 것 2개)
    local d = os.date("*t", time())
    local noon = os.time({ year = d.year, month = d.month, day = d.day, hour = 12 })
    local function add(t, id, value, cost)
        local r = { t = t, id = id, link = linkOf(id), ilvl = ITEMS[id][3], cost = cost, mats = { [11176] = 1 },
            value = value }
        Log.Add(r)
        return r
    end
    ns.char.log = {}
    local y1 = add(noon - 86400, 7944, 30000, 36500)    -- 어제: 산 레이피어, 구매가보다 적게 나옴
    local y2 = add(noon - 86400 + 60, 13856, 20000)
    local t1 = add(noon, 13856, 15000, 12000)           -- 오늘: 산 허리띠
    local t2 = add(noon + 60, 16685, 30000)
    local days, total = Log.Days()
    -- 순이익은 산 아이템만 센다: 구매가가 없는 아이템(직접 얻은 것)은 결과 골드만, 순이익에서는 뺀다.
    check("날짜별 묶음: 최근 날짜부터, 그날의 결과·구매가·순이익(산 아이템만)", #days == 2 and days[1].day == Log.DayKey(noon)
        and days[1].count == 2 and days[1].value == 45000 and days[1].cost == 12000 and days[1].profit == 15000 - 12000
        and days[1].recs[1] == t2 and days[2].count == 2 and days[2].profit == 30000 - 36500)
    check("구매가가 없는 아이템은 따로 셈(결과 골드만)", days[1].free == 1 and days[1].freeValue == 30000
        and days[1].bought == 1 and days[1].boughtValue == 15000)
    check("전체 합계", total.count == 4 and total.value == 95000 and total.cost == 48500 and total.profit == -3500
        and total.free == 2 and total.freeValue == 50000)
    check("이익: 구매가가 없으면 셈하지 않음", Log.Profit(t2) == nil and Log.Profit(t1) == 3000)
    check("산 아이템이 없는 묶음은 순이익 없음", (function()
        local sum = Log.NewSum()
        Log.AddTo(sum, t2)
        Log.AddTo(sum, y2)
        return sum.profit == nil and sum.value == 50000 and sum.free == 2
    end)())
    local wk = ns.L.LOG_WEEKDAYS[tonumber(os.date("%w", noon)) + 1]
    check("날짜 이름: 날짜(요일)와 오늘·어제", LF.DayLabel(days[1]) == Log.DayKey(noon) .. " (" .. wk .. ") · 오늘"
        and LF.DayLabel(days[2]):find("· 어제", 1, true) ~= nil, LF.DayLabel(days[1]))

    -- 가방 패널의 [분해 기록] 버튼으로 연다.
    BP.frame.logBtn.scripts.OnClick(BP.frame.logBtn)
    local lf = _G.DustFlipLogFrame
    check("[분해 기록] → 분해 기록 창", lf ~= nil and lf:IsShown() and LF.frame == lf)
    local r = lf.list.rows
    check("처음에는 최근 날짜만 펼침", r[1].item.day and r[1].item.open and r[2].item.rec == t2 and r[3].item.rec == t1
        and r[4].item.day and not r[4].item.open and not r[5]:IsShown())
    check("날짜 줄: 날짜·개수와 결과·구매가·순이익",
        r[1].name.text:find(Log.DayKey(noon) .. " (" .. wk .. ") · 오늘 · 2개", 1, true) ~= nil
        and r[1].cols[1].text == "4.50g" and r[1].cols[2].text == "1.20g" and r[1].cols[3].text == "+0.30g",
        r[1].cols[3].text)
    -- 칸보다 길면(영어 "yesterday" 등) "오늘·어제"만 빼서 개수가 잘리지 않게(v0.6.17)
    rawset(r[1].name, "GetUnboundedStringWidth", function(self) return self.text:find("오늘", 1, true) and 300 or 200 end)
    rawset(r[1].name, "GetWidth", function() return 250 end)
    LF.Refresh()
    check("날짜 줄이 칸에 안 들어가면 오늘·어제를 빼고 날짜·개수는 그대로",
        r[1].name.text:find(Log.DayKey(noon) .. " (" .. wk .. ") · 2개", 1, true) ~= nil
        and not r[1].name.text:find("오늘", 1, true), r[1].name.text)
    rawset(r[1].name, "GetUnboundedStringWidth", nil)
    rawset(r[1].name, "GetWidth", nil)
    LF.Refresh()
    check("칸에 들어가면 오늘·어제를 그대로", r[1].name.text:find("· 오늘 · 2개", 1, true) ~= nil, r[1].name.text)
    check("기록 줄: 시각·아이템과 결과·구매가·이익", r[3].name.text == os.date("%H:%M", noon) .. "  " .. linkOf(13856)
        and r[3].cols[1].text == "1.50g" and r[3].cols[2].text == "1.20g" and r[3].cols[3].text == "+0.30g", r[3].name.text)
    check("산 것이 아니면 구매가·이익 -(결과 골드만)", r[2].cols[1].text == "3.00g" and r[2].cols[2].text == "-"
        and r[2].cols[3].text == "-", r[2].cols[3].text)
    check("창 아래 전체 합계(순이익은 산 아이템만)", lf.total.text == "전체 4개 · 결과 9.50g · 구매가 4.85g · 순이익 -0.35g",
        lf.total.text)
    GameTooltip.lines = {}
    r[1].scripts.OnEnter(r[1])
    local dtip = table.concat(GameTooltip.lines, "\n")
    check("날짜 툴팁: 산 아이템의 재료·구매가·순이익과, 구매가가 없는 아이템은 따로",
        dtip:find("결과 골드 | 4g50s00c", 1, true) ~= nil
        and dtip:find("산 아이템에서 나온 재료 | 1g50s00c (1개)", 1, true) ~= nil
        and dtip:find("분해한 아이템 구매가 | 1g20s00c (1개)", 1, true) ~= nil
        and dtip:find("순이익 | 0g30s00c", 1, true) ~= nil
        and dtip:find("직접 얻은 아이템(순이익 제외) | 3g00s00c (1개)", 1, true) ~= nil, dtip)
    GameTooltip.lines = {}
    r[2].scripts.OnEnter(r[2])
    check("구매가가 없는 기록의 툴팁: 순이익에서 뺀다고 알림",
        table.concat(GameTooltip.lines, "\n"):find("구매가 없음(직접 얻음): 순이익에서 뺌", 1, true) ~= nil)
    r[4].scripts.OnClick(r[4], "LeftButton")
    check("날짜를 클릭하면 펼침", r[4].item.open and r[5].item.rec == y2 and r[6].item.rec == y1)
    check("구매가보다 적게 나온 기록은 이익 빨강", r[6].cols[3].text == "-0.65g" and r[6].cols[3].color[1] == 1
        and r[6].cols[3].color[2] == 0.35)
    GameTooltip.lines = {}
    r[6].scripts.OnEnter(r[6])
    local tip = table.concat(GameTooltip.lines, "\n")
    check("기록 툴팁: 언제·구매가·이익·지우는 법", tip:find(os.date("%Y-%m-%d %H:%M", noon - 86400), 1, true) ~= nil
        and tip:find("구매가 | 3g65s00c", 1, true) ~= nil and tip:find("이익 | -0g65s00c", 1, true) ~= nil
        and tip:find("오른쪽 클릭: 지우기", 1, true) ~= nil, tip)

    -- 지우기: 오른쪽 클릭 → 확인 창 → [지우기]
    r[6].scripts.OnClick(r[6], "RightButton")
    check("오른쪽 클릭 → 확인 창(아직 안 지움)", POPUP and POPUP.which == "DUSTFLIP_CONFIRM_DELETE"
        and POPUP.text:find("눈부신 미스릴 레이피어", 1, true) ~= nil and #Log.List() == 4)
    POPUP = nil                                         -- [취소]
    check("[취소]하면 그대로", #Log.List() == 4)
    r[6].scripts.OnClick(r[6], "RightButton")
    acceptPopup()
    runTimers()
    check("[지우기] → 그 기록만 지움", #Log.List() == 3 and Log.List()[1] == y2 and chatHas("분해 기록 1개를 지웠습니다.")
        and lf.total.text == "전체 3개 · 결과 6.50g · 구매가 1.20g · 순이익 +0.30g", lf.total.text)
    r[1].scripts.OnClick(r[1], "RightButton")
    check("날짜 줄 오른쪽 클릭 → 그날을 모두 지울지 물음", POPUP and POPUP.text:find("2개를 모두 지울까요?", 1, true) ~= nil,
        POPUP and POPUP.text)
    acceptPopup()
    runTimers()
    check("그날 기록을 모두 지움", #Log.List() == 1 and Log.List()[1] == y2
        and r[1].item.day.day == Log.DayKey(noon - 86400))

    -- 세션은 분해 기록을 센다: 기록을 지우면 세션 숫자에서도 빠진다.
    ns.Stats.OnDisenchant(16685, linkOf(16685))
    local rec = ns.Stats.Done()[1]
    check("새 분해도 분해 기록에", #Log.List() == 2 and ns.Stats.Summary().de == 1 and rec.id == 16685)
    -- 세션도 순이익은 산 아이템만: 직접 얻은 아이템만 분해했으면 나온 재료만 보이고 순이익·시간당 순이익은 없다.
    Log.SetMats(rec, { [11176] = 2 })
    local freeV = rec.value
    local sm = ns.Stats.Summary()
    check("세션: 산 아이템이 없으면 순이익 없음, 나온 재료만", sm.net == nil and sm.gph == nil and sm.free == 1
        and sm.freeActual == freeV and sm.actual == freeV and sm.grossGph == math.floor(freeV * 3600 / sm.seconds))
    check("세션 한 줄: 산 아이템이 없으면 나온 재료", ns.DEFrame.StatsLine() == string.format(
        "세션 1개 · 나온 재료 %s (산 아이템 없음)", ns.Gold(freeV)), ns.DEFrame.StatsLine())
    local paid = { t = time(), sid = ns.char.stats.id, id = 13856, link = linkOf(13856), cost = 12000,
        mats = { [11176] = 1 }, value = 15000 }
    Log.Add(paid)
    sm = ns.Stats.Summary()
    check("세션: 순이익 = 산 아이템의 재료 - 구매가(직접 얻은 아이템은 뺌)", sm.de == 2 and sm.costCount == 1
        and sm.boughtActual == 15000 and sm.net == 3000 and sm.gph == math.floor(3000 * 3600 / sm.seconds)
        and sm.actual == 15000 + freeV and sm.free == 1)
    GameTooltip.lines = {}
    ns.DEFrame.StatsTooltip(UIParent)
    local stip2 = table.concat(GameTooltip.lines, "\n")
    check("세션 툴팁: 산 아이템의 재료와 구매가가 없는 아이템을 따로",
        stip2:find("산 아이템에서 나온 재료 | 1g50s00c (1개)", 1, true) ~= nil
        and stip2:find("순이익 | 0g30s00c", 1, true) ~= nil
        and stip2:find("직접 얻은 아이템(순이익 제외) | " .. ns.Money(freeV) .. " (1개)", 1, true) ~= nil, stip2)
    ns.RunCommand("stats")
    check("/df stats: 산 아이템의 계산과 구매가가 없는 아이템을 따로",
        chatHas("산 아이템 1개: 재료 1g50s00c - 구매가 1g20s00c = 순이익 0g30s00c")
        and chatHas("구매가 없는 아이템 1개: 재료 " .. ns.Money(freeV) .. " (순이익에서 뺌)"))
    Log.Delete(paid)
    Log.Delete(rec)
    check("기록을 지우면 세션 숫자에서도 빠짐", ns.Stats.Summary().de == 0 and #ns.Stats.Done() == 0)
    runTimers()
    lf.clear.scripts.OnClick(lf.clear)
    check("[전체 지우기] → 확인 창", POPUP and POPUP.text:find("분해 기록 1개를 모두 지울까요?", 1, true) ~= nil)
    acceptPopup()
    runTimers()
    check("모두 지우면 빈 안내", #Log.List() == 0 and lf.empty:IsShown() and lf.total.text:find("전체 0개", 1, true) ~= nil)

    -- 추정 구매가(v0.6.12): 그 기록의 구매가·이익과, 그것이 섞인 날짜 줄·전체 합계 앞에 ~
    local a1 = add(noon, 13856, 15000, 12000)                    -- 산 허리띠(구매 기록 있음)
    local e1 = add(noon + 60, 7944, 30000)                        -- 구매 기록 없이 분해: 추정 구매가 2.10g
    e1.estCost = 21000
    LF.open = {}
    LF.Refresh()
    r = lf.list.rows
    check("추정 구매가 기록 줄: 구매가·이익 앞에 ~, 구매가는 흐리게", r[2].item.rec == e1 and r[2].cols[2].text == "~2.10g"
        and r[2].cols[2].color[1] == 0.55 and r[2].cols[3].text == "~+0.90g"
        and r[3].item.rec == a1 and r[3].cols[2].text == "1.20g" and r[3].cols[2].color[1] == 0.8
        and r[3].cols[3].text == "+0.30g", r[2].cols[2].text .. " " .. r[2].cols[3].text)
    check("추정이 섞인 날짜 줄: 구매가·순이익 앞에 ~", r[1].cols[2].text == "~3.30g" and r[1].cols[3].text == "~+1.20g",
        r[1].cols[2].text .. " " .. r[1].cols[3].text)
    check("추정이 섞인 전체 합계 앞에 ~", lf.total.text == "전체 2개 · 결과 4.50g · 구매가 ~3.30g · 순이익 ~+1.20g",
        lf.total.text)
    GameTooltip.lines = {}
    r[1].scripts.OnEnter(r[1])
    dtip = table.concat(GameTooltip.lines, "\n")
    check("날짜 툴팁: 추정 구매가 몇 개가 섞였는지", dtip:find("분해한 아이템 구매가 | 3g30s00c (2개)", 1, true) ~= nil
        and dtip:find("그중 추정 구매가 | 2g10s00c (1개)", 1, true) ~= nil, dtip)
    GameTooltip.lines = {}
    r[2].scripts.OnEnter(r[2])
    tip = table.concat(GameTooltip.lines, "\n")
    check("기록 툴팁: 추정 구매가와 그 값으로 센 이익", tip:find("추정 구매가 | 2g10s00c", 1, true) ~= nil
        and tip:find("이익(추정) | 0g90s00c", 1, true) ~= nil
        and tip:find("구매가 없음", 1, true) == nil, tip)

    -- 합계가 칸에 들어가게(v0.6.13). 2026-12-12 스크린샷: 날짜 줄 "2592.07g · ~2096… · ~+491…"(칸 폭 60),
    -- 전체 합계 "… · 순이익 ~+…"(오른쪽의 "1-18 / 480"과 한 줄). 100g 이상 합계는 골드 단위로, 목록 범위는 안내 줄로.
    local b1 = add(noon + 120, 13856, 25875700, 20940300)
    LF.Refresh()
    r = lf.list.rows
    check("날짜 줄: 100g 이상 합계는 골드 단위로", r[1].cols[1].text == "2592g" and r[1].cols[2].text == "~2097g"
        and r[1].cols[3].text == "~+495g", r[1].cols[1].text .. " " .. r[1].cols[2].text .. " " .. r[1].cols[3].text)
    check("기록 줄은 그대로(실버까지)", r[2].item.rec == b1 and r[2].cols[1].text == "2587.57g"
        and r[2].cols[2].text == "2094.03g" and r[2].cols[3].text == "+493.54g", r[2].cols[1].text)
    check("전체 합계도 골드 단위로", lf.total.text == "전체 3개 · 결과 2592g · 구매가 ~2097g · 순이익 ~+495g", lf.total.text)
    local function pointOf(fs, name)
        for _, p in ipairs(rawget(fs, "points") or {}) do
            if p[1] == name then return p end
        end
    end
    local tl, tr = pointOf(lf.total, "TOPLEFT"), pointOf(lf.total, "RIGHT")
    local rt, hl, hr = pointOf(lf.range, "TOPRIGHT"), pointOf(lf.hint, "TOPLEFT"), pointOf(lf.hint, "RIGHT")
    check("전체 합계는 줄 끝까지, 목록 범위는 아래 안내 줄 오른쪽", tl and tr and rt and hl and hr
        and tr[2] == lf and tr[3] == "RIGHT" and tr[4] == -14 and rt[2] == -14 and rt[3] == hl[3] and tl[3] == hl[3] + 16
        and hr[2] == lf.range and hr[3] == "LEFT" and lf.list.rangeText == lf.range)
    GameTooltip.lines, GameTooltip.text = {}, nil
    lf.totalHover.scripts.OnEnter(lf.totalHover)
    local ttip = table.concat(GameTooltip.lines, "\n")
    check("전체 합계에 마우스: 정확한 값", GameTooltip.text == "분해 기록 전체"
        and ttip:find("결과 골드 | 2592g07s00c", 1, true) ~= nil
        and ttip:find("분해한 아이템 구매가 | 2097g33s00c (3개)", 1, true) ~= nil
        and ttip:find("순이익 | 494g74s00c", 1, true) ~= nil, ttip)
    -- 가방 패널의 분해 완료 제목·합계 줄과 세션 줄(가방 패널·경매장 패널)도 같은 규칙
    local realDone = ns.Stats.Done
    ns.Stats.Done = function() return { b1 } end
    local hd = BP.Rows({})[1]
    ns.Stats.Done = realDone
    check("가방 패널 분해 완료 제목: 100g 이상은 골드 단위로", hd.header == "done"
        and hd.text == "분해 완료 1개 · 결과 2588g · 순이익 +494g", hd.text)
    local realItems, bagShown = BP.Items, BP.frame.shown
    BP.frame.shown = true
    BP.Items = function()
        return {
            { id = 13856, link = linkOf(13856), ev = { value = 19388800, ilvl = 51 }, cost = 15731100, vendor = 1500,
                quality = 2, guid = "BIG1" },
            { id = 7944, link = linkOf(7944), ev = { value = 300000, ilvl = 48 }, est = 250000, vendor = 4000,
                quality = 2, guid = "BIG2" },
        }
    end
    BP.Refresh()
    local bagTotal = BP.frame.total.text
    BP.Items, BP.frame.shown = realItems, bagShown
    BP.Refresh()
    check("가방 패널 합계 줄: 100g 이상은 골드 단위로", bagTotal:find("2개 · 분해 1969g · 구매가 ~1598g", 1, true) == 1,
        bagTotal)
    local realSummary = ns.Stats.Summary
    ns.Stats.Summary = function()
        return { de = 57, seconds = 3600, actual = 25920700, expected = 25000000, missing = false, net = 7353000,
            gph = 27039000, grossGph = 25920700, est = 1, estCost = 100000, boughtActual = 25000000, costCount = 50,
            cost = 17647000, free = 0, freeActual = 0, bought = 0, spent = 0 }
    end
    local statsLine = ns.DEFrame.StatsLine()
    local pf = ns.Panel.frame
    local panelShown = pf.shown
    pf.shown = true
    ns.Panel.RefreshStats()
    local panelLine = pf.stats.text
    GameTooltip.lines, GameTooltip.text = {}, nil
    pf.statsHover.scripts.OnEnter(pf.statsHover)
    local ptip = table.concat(GameTooltip.lines, "\n")
    ns.Stats.Summary = realSummary
    pf.shown = panelShown
    ns.Panel.RefreshStats()
    check("세션 한 줄: 100g 이상은 골드 단위로", statsLine == "세션 57개 · 순이익 ~+735g · 시간당 ~+2704g", statsLine)
    check("경매장 패널 세션 줄도 같은 규칙", panelLine == "세션 분해 57 · 결과 2592g · 순이익 ~+735g · 시간당 ~+2704g",
        panelLine)
    check("경매장 패널 세션 줄에 마우스: 정확한 값(가방 패널 세션 줄과 같은 툴팁)", GameTooltip.text == "이번 세션"
        and ptip:find("순이익 | 735g30s00c", 1, true) ~= nil, ptip)

    Log.Clear()
    LF.Refresh()
    GameTooltip.lines, GameTooltip.text = {}, nil
    lf.totalHover.scripts.OnEnter(lf.totalHover)
    check("기록이 없으면 전체 합계 툴팁 없음", #GameTooltip.lines == 0 and rawget(GameTooltip, "text") == nil)
    ns.RunCommand("기록")
    check("/df 기록 → 창 켜기/끄기", not lf:IsShown())
    ns.RunCommand("log")
    check("/df log → 다시 열기", lf:IsShown())
    lf:Hide()
end

------------------------------------------------------------------ 17-4. 가방 칸 표시(분해 큐)
-- 기본 가방 창에서 큐에 든 아이템 칸에 분해 아이콘과 큐 순서를 붙인다. 블리자드 칸 버튼과 가방 창에는 아무 값도
-- 쓰지 않고(아이템 사용이 오염되지 않게), 칸 목록(Items)과 버튼의 칸 번호만 읽는다.
do
    local DQ, BP = ns.DEQueue, ns.BagPanel
    local queue0, bags0, marks0 = ns.char.queue, {}, ns.db.bagMarks
    for s = 1, 8 do bags0[s], BAGS[s] = BAGS[s], nil end
    item(2, 13856, "M1")
    item(5, 7944, "M2")
    item(6, 16685, "M3")                                 -- 큐에 없음
    DQ.Invalidate()
    ns.char.queue = { { guid = "M1", id = 13856 }, { guid = "M2", id = 7944 } }
    -- 블리자드 칸 버튼 흉내: 칸 번호는 GetBagID·GetID 로만 읽힌다. 가방 창이 칸 목록(Items)을 가진다.
    local buttons = {}
    for s = 1, 8 do
        local b = CreateFrame("ItemButton", nil, ContainerFrame1)
        b.fakeSlot = s
        b.GetBagID = function() return 0 end
        b.GetID = function(self) return self.fakeSlot end
        buttons[s] = b
    end
    ContainerFrame1.Items = buttons
    -- 블리자드의 EnumerateValidItems 는 처음 부를 때 창의 size 를 써 넣는다(GetBagSize). DustFlip 은 이것을 부르면 안 된다.
    ContainerFrame1.EnumerateValidItems = function(self)
        if self.size == nil then self.size = #self.Items end
        return ipairs(self.Items)
    end
    local function keys(t)
        local list = {}
        for k in pairs(t) do list[#list + 1] = tostring(k) end
        table.sort(list)
        return table.concat(list, ",")
    end
    local before, frameKeys = {}, keys(ContainerFrame1)
    for s, b in ipairs(buttons) do before[s] = keys(b) end
    local function markAt(s)
        local m = BP.MarkOf(buttons[s])
        return (m and m:IsShown()) and m or nil
    end
    local function shown()
        local n = 0
        for s = 1, 8 do if markAt(s) then n = n + 1 end end
        return n
    end

    check("기본값: 가방 칸 표시 켬", ns.db.bagMarks == true)
    ContainerFrame1:Show()                               -- 창이 열릴 때 바로 칠함
    local m1, m2 = markAt(2), markAt(5)
    check("가방을 열면 큐에 든 칸에만 표시", m1 ~= nil and m2 ~= nil and shown() == 2, shown())
    check("표시: 마력 추출 주문 아이콘(게임이 주는 그림)과 큐 순서(패널의 큐1·큐2)", m1.num.text == "1"
        and m2.num.text == "2" and m1.icon.texture == 900013262 and m2.icon.texture == 900013262)
    -- 주문 아이콘을 못 읽으면 클래식의 마력 추출 그림을 쓰고, 기억하지 않아 다음에 다시 읽는다. 애드온 목록·미니맵
    -- 애드온 메뉴의 아이콘(.toc)도 같은 그림이다(v0.6.10: 그 전에는 리테일 그림인 분홍 가루).
    do
        local DE, getTex = ns.Disenchant, C_Spell.GetSpellTexture
        DE.deIcon = nil
        C_Spell.GetSpellTexture = function() return nil end
        local fallback = DE.SpellIcon()
        C_Spell.GetSpellTexture = getTex
        check("마력 추출 아이콘을 못 읽으면 클래식 그림(기억하지 않고 다음에 다시 읽음)",
            fallback == "Interface\\Icons\\Spell_Holy_RemoveCurse" and DE.deIcon == nil
            and DE.SpellIcon() == 900013262 and DE.deIcon == 900013262, tostring(fallback))
        local tocIcon
        for line in io.lines(ADDON_DIR .. "DustFlip.toc") do
            tocIcon = tocIcon or line:match("^## IconTexture:%s*(.-)%s*$")
        end
        check(".toc 아이콘(애드온 목록·미니맵 애드온 메뉴)도 마력 추출 그림", tocIcon ~= nil
            and tocIcon:lower() == ns.Data.DISENCHANT_ICON:lower(), tocIcon)
    end
    check("다음 차례(큐1)만 금색 테두리·금색 번호, 나머지는 파란 번호", m1.edge:IsShown() and not m2.edge:IsShown()
        and m1.num.color[1] == 1 and m2.num.color[1] == 0.4)
    check("표시는 칸 버튼의 자식이고 마우스를 받지 않음(클릭은 그대로 칸 버튼에)", m1.parent == buttons[2]
        and not m1:IsMouseEnabled())

    -- 전투 중에도 칠한다(표시는 보호된 프레임이 아니다). 전투 중에는 [분해] 버튼이 다시 겨누지 않아 DF_AIM 이 없으므로
    -- 가방·큐 이벤트만으로 따라가야 한다.
    COMBAT = true
    fire("PLAYER_REGEN_DISABLED")
    runTimers()                                           -- 전투 시작 때의 다시 칠하기를 먼저 끝낸다
    BAGS[7], BAGS[2] = BAGS[2], nil                       -- 큐1 아이템을 칸 2 → 칸 7 로 옮김
    fire("BAG_UPDATE_DELAYED")
    runTimers()
    check("아이템을 옮기면 표시도 따라감", markAt(7) ~= nil and markAt(7).num.text == "1" and not markAt(2) and shown() == 2)

    ContainerFrame1:Hide()
    check("가방을 닫으면 표시도 숨김", shown() == 0)
    buttons[1].fakeSlot, buttons[7].fakeSlot = 7, 1       -- 블리자드가 칸 버튼을 돌려 씀: 다시 열 때 버튼 1 이 칸 7
    ContainerFrame1:Show()
    check("돌려 쓴 칸 버튼: 버튼이 지금 맡은 칸을 따라 칠함", markAt(1) ~= nil and markAt(1).num.text == "1"
        and not markAt(7) and shown() == 2)
    buttons[1].fakeSlot, buttons[7].fakeSlot = 1, 7
    BP.PaintMarks()

    buttons[5]:Hide()                                     -- 블리자드가 돌려받아 숨긴 버튼
    BP.PaintMarks()
    check("숨은 칸 버튼에는 칠하지 않음", not markAt(5) and markAt(7) ~= nil)
    buttons[5]:Show()
    DQ.Remove("M1")
    runTimers()
    check("큐에서 빼면 표시가 사라지고, 다음 아이템이 금색", not markAt(7) and markAt(5) ~= nil
        and markAt(5).num.text == "1" and markAt(5).edge:IsShown())
    DQ.Add(0, 6)
    runTimers()
    check("큐에 넣으면 바로 표시", markAt(6) ~= nil and markAt(6).num.text == "2" and not markAt(6).edge:IsShown())
    COMBAT = false
    fire("PLAYER_REGEN_ENABLED")
    runTimers()

    ns.RunCommand("mark off")
    check("/df mark off: 표시 없음", ns.db.bagMarks == false and shown() == 0)
    ns.RunCommand("표시")
    check("/df 표시: 다시 켬", ns.db.bagMarks == true and shown() == 2)

    local same = true
    for s, b in ipairs(buttons) do
        if keys(b) ~= before[s] then same = false end
    end
    check("블리자드 칸 버튼과 가방 창에는 아무 값도 쓰지 않음", same and keys(ContainerFrame1) == frameKeys)

    ContainerFrame1:Hide()
    ContainerFrame1.Items, ContainerFrame1.EnumerateValidItems = nil, nil
    for s = 1, 8 do BAGS[s] = bags0[s] end
    ns.char.queue, ns.db.bagMarks = queue0, marks0
    for _, g in ipairs({ "M1", "M2", "M3" }) do ns.char.seen[g] = nil end
    DQ.Invalidate()
    runTimers()
end

------------------------------------------------------------------ 17-5. 시세 추이(v0.6.13)
-- 급등 상한은 사재기에만 쓰고, 주말처럼 진짜로 오른 시세는 고치지 않고 보여 준다. 시세를 넣을 때마다 그날 요약(시가·
-- 고가·저가·종가·머문 시간으로 가중한 중앙값, 개수, 시세 수)을 90일 남기고, 시세 추이 창에 시세판(전일비, 급등 표시)·
-- 일봉 차트(7일 중앙값, 매물 막대, 주말 배경)·견줄 값(지난주 같은 요일, 4주 범위, 요일 효과)을 보인다.
do
    local T, TF, P, L = ns.Trend, ns.TrendFrame, ns.Prices, ns.L
    local savedMethod, savedGuard, savedTrend = ns.db.priceMethod, ns.db.spikeGuard, ns.db.trend
    P.SetMethod("min")
    ns.db.spikeGuard = true
    local H = 3600
    local function med(list)
        local s = {}
        for i, v in ipairs(list) do s[i] = v end
        table.sort(s)
        local n = #s
        if n % 2 == 1 then return s[(n + 1) / 2] end
        return (s[n / 2] + s[n / 2 + 1]) / 2
    end

    -- 달력 계산: 날 수 ↔ 날 키, 요일(게임의 date 와 같다). 윤년·해 바뀜 포함 800일
    local okCal, badCal, prevN = true, nil, nil
    local base = os.time({ year = 2023, month = 12, day = 25, hour = 12 })
    for i = 0, 800 do
        local t = base + i * 86400
        local dk = tonumber(os.date("%Y%m%d", t))
        local n = T.DayNum(dk)
        if T.FromDayNum(n) ~= dk or T.Weekday(n) ~= tonumber(os.date("%w", t)) or (prevN and n ~= prevN + 1) then
            okCal, badCal = false, dk
        end
        prevN = n
    end
    check("달력 계산: 날 수 ↔ 날 키, 요일(윤년·해 바뀜 포함 800일)", okCal, badCal)

    -- 저장 글자
    local enc = T.Encode({ n = 3, u = 812, f = 545, e = 1205, min = { o = 100, h = 300, l = 100, c = 120, m = 110 },
        p10 = { o = 105, h = 310, l = 105, c = 125, m = 115 } })
    check("저장 글자: 빈칸으로 나눈 값, 모르는 값은 -", enc == "3 812 545 1205 100 300 100 120 110 105 310 105 125 115 - - - - -",
        enc)
    local back = T.Parse(enc)
    check("저장 글자를 되읽음(없는 기준은 nil)", back.n == 3 and back.u == 812 and back.min.m == 110 and back.p10.h == 310
        and back.p20 == nil)

    -- 그날 요약: 시세를 넣을 때마다(P.AddSample) 그날을 다시 센다
    local KEY, ID, ID2 = "Test|Trend", ns.Data.DUST.dream, ns.Data.DUST.vision
    local now0 = time()
    local day0 = T.DayStart(now0) - 2 * 86400                       -- 그저께 0시(이력 7일 안)
    -- 머문 시간: 100 은 20분, 300 은 40분(사재기로 잠깐, 매물 5개), 130 은 10시간이지만 6시간까지, 120 은 그날 끝까지
    P.AddSample(KEY, ID, day0 + 9 * H + 300, 100, 105, 106, 900)
    P.AddSample(KEY, ID, day0 + 9 * H + 1500, 300, 310, 320, 5)
    P.AddSample(KEY, ID, day0 + 10 * H + 300, 130, 135, 136, 1000)
    P.AddSample(KEY, ID, day0 + 20 * H + 300, 120, 125, 126, 800)
    local dk0 = T.Key(day0 + 12 * H)
    local book = T.Book(KEY, ID)
    local d = book and T.Parse(book[dk0])
    check("그날 요약: 시가·고가·저가·종가", d and d.min.o == 100 and d.min.h == 300 and d.min.l == 100 and d.min.c == 120,
        book and book[dk0])
    check("중앙값은 시세가 머문 시간으로 가중(시간 가중 평균 가격처럼): 130, 시세마다 같게 세면 120",
        d and d.min.m == 130, d and d.min.m)
    check("가격 기준마다 따로(하위 10%·20%)", d and d.p10.o == 105 and d.p10.m == 135 and d.p20.h == 320)
    check("개수 중앙값도 머문 시간으로: 1000, 시세마다 같게 세면 800", d and d.u == 1000, d and d.u)
    check("시세 수, 그날 처음·마지막 시각(0시부터 분)", d and d.n == 4 and d.f == 545 and d.e == 1205)
    local t3 = day0 - 86400
    local ds = T.Summarize({ { t3 + 1800, 200 }, { t3 + 12 * H + 1800, 100 }, { t3 + 13 * H + 1800, 150 } }, t3,
        t3 + 86400, now0)
    check("시세 하나는 6시간까지만 센다(급등 상한의 평소 값과 같은 규칙): 150, 끝없이 세면 200", ds and ds.min.m == 150,
        ds and ds.min.m)

    -- 더 많이 본 요약은 그대로, 접속할 때 이력으로 다시 채움, 90일 밖은 지움
    local rich = T.Encode({ n = 99, u = 1, min = { o = 1, h = 1, l = 1, c = 1, m = 1 } })
    book[dk0] = rich
    P.AddSample(KEY, ID, day0 + 21 * H + 300, 130, 135, 136, 700)
    check("이미 적은 요약이 시세를 더 많이 봤으면 그대로(그사이 이력에서 오래된 시세가 지워짐)", book[dk0] == rich)
    book[dk0] = nil
    T.Build()
    d = T.Parse(book[dk0])
    check("접속할 때 이력 전부로 다시 채움(T.Build)", d and d.n == 5 and d.min.c == 130, book[dk0])
    local today = T.DayNum(T.Key(now0))
    local tooOld, edge = T.FromDayNum(today - T.KEEP), T.FromDayNum(today - T.KEEP + 1)
    book[tooOld], book[edge] = rich, rich
    T.Build()
    check("90일 넘은 날은 지움(90일째는 남김)", book[tooOld] == nil and book[edge] == rich)
    book[edge] = nil
    local hx = P.History(KEY, ID)
    local oldT = now0 - (T.KEEP + 1) * 86400
    table.insert(hx, 1, { oldT, 50, 50, 50, 10 })                    -- 이력에 남은 아주 오래된 시세(있을 수 없지만)
    check("90일 밖 시각의 요약은 적지 않음", T.Update(KEY, ID, oldT) == false and book[T.Key(oldT)] == nil)
    table.remove(hx, 1)

    -- 접속할 때 이력을 채우는 동안은 시세마다 다시 세지 않고 끝에 한 번
    local during, builds = 0, 0
    local origU, origB = T.Update, T.Build
    T.Update = function(...)
        if P.seeding then during = during + 1 end
        return origU(...)
    end
    T.Build = function(...)
        builds = builds + 1
        return origB(...)
    end
    P.SeedHistory()
    T.Update, T.Build = origU, origB
    check("이력을 채우는 동안은 그날을 다시 세지 않고 끝에 한 번 채움", during == 0 and builds == 1 and not P.seeding,
        during .. " " .. builds)

    -- 견줄 값: 가짜 3주(하루 3%씩 내림 + 주말 10% 높음)
    local book2 = T.Book(KEY, ID2, true)
    local vals = {}
    local function fill(target)
        for i = 0, 20 do
            local n = today - 20 + i
            local wd = T.Weekday(n)
            local v = math.floor(10000 * 0.97 ^ i * ((wd == 0 or wd == 6) and 1.1 or 1) + 0.5)
            vals[i] = v
            target[T.FromDayNum(n)] = T.Encode({ n = 3, u = 1000, f = 600, e = 1200,
                min = { o = v, h = v, l = v, c = v, m = v } })
        end
    end
    fill(book2)
    local savedKeyPrices = ns.db.prices[KEY]
    ns.db.prices[KEY] = { [ID2] = { lo = 5000, pct = { [10] = 5000, [20] = 5000 }, units = 1200, t = now0 } }
    local st = T.Stats(KEY, ID2, "min", now0)
    check("기록이 있는 날 수, 마지막 날", st.days == 21 and st.last.num == today, st.days)
    check("전일비 = 지금 시세 / 전날 중앙값 - 1", st.prev and st.prev.num == today - 1
        and near(st.chg, 5000 / vals[19] - 1, 1e-9), st.chg)
    local last7 = {}
    for i = 14, 20 do last7[#last7 + 1] = vals[i] end
    check("7일 중앙값(마지막 날까지 7일)과 지금 시세의 차이", st.ma == med(last7) and near(st.dev, 5000 / st.ma - 1, 1e-9),
        st.ma)
    check("지난주 같은 요일 대비(요일이 같아 주말 효과는 빠짐): 0.97^7 - 1", near(st.wow, 0.97 ^ 7 - 1, 0.001), st.wow)
    local lo, hi = math.huge, 0
    for i = 0, 20 do lo, hi = math.min(lo, vals[i]), math.max(hi, vals[i]) end
    check("4주 범위: 날 중앙값의 최저·최고, 지금은 최저보다 아래", st.lo == lo and st.hi == hi and st.pos < 0)
    check("요일 효과: 하루 3%씩 내려도 주말 +10% 를 찾음(가운데 7일 평균에 대한 비율)",
        st.wkReady and near(st.weekend, 0.10, 0.01), st.weekend)
    local flat = true
    for w = 1, 5 do
        if math.abs(st.wk[w].r - st.wk[1].r) > 0.01 then flat = false end
    end
    check("요일 효과: 평일끼리는 같고(추세를 뺌) 토·일은 평일보다 높음", flat and st.wk[6].r > st.wk[1].r + 0.08
        and st.wk[0].r > st.wk[5].r + 0.08, string.format("%.3f %.3f %.3f", st.wk[1].r, st.wk[4].r, st.wk[6].r))
    check("요일 효과 글: 월요일부터, 주말이 평일보다", TF.WeekText(st):find(string.format(L.TREND_WEEKEND_FMT,
        TF.PctColored(st.weekend)), 1, true) and TF.WeekText(st):find(string.format(L.TREND_WEEK_FMT, st.wkDays, "")
        .. L.LOG_WEEKDAYS[2], 1, true) == 1, TF.WeekText(st))
    for i = 0, 9 do book2[T.FromDayNum(today - 20 + i)] = nil end   -- 11일만 남김
    local st11 = T.Stats(KEY, ID2, "min", now0)
    check("요일마다 두 번 보기 전에는 모으는 중", not st11.wkReady and st11.weekend == nil
        and TF.WeekText(st11) == string.format(L.TREND_WEEK_WAIT_FMT, 11, st11.wkSeen), TF.WeekText(st11))
    fill(book2)
    local series = T.Series(KEY, ID2, "min", 14, now0)
    check("차트용: 오늘까지 14일, 날마다 7일 중앙값", #series == 14 and series[14].num == today
        and series[14].v == vals[20] and series[14].ma == med(last7) and series[1].wday == T.Weekday(today - 13))
    ns.db.prices[KEY] = savedKeyPrices

    -- 시간대별(v0.6.14): 시세를 넣을 때마다 그날을 시간대(0~23시)마다 줄여 4주 남긴다. 스캔 시세만 쓴다.
    -- 이 파일의 주 함수는 지역 변수가 200개 가까이라, 새 확인은 do 블록 안에 둔다(HT 하나만 밖에).
    local HT = { KH = "Test|Hours", KH2 = "Test|Hours2" }
    do
    local KH, KH2 = HT.KH, HT.KH2
    local dh = T.DayStart(now0) - 86400                             -- 어제 0시
    P.AddSample(KH, ID, dh + 10 * H, 1000, 1100, 1200, 50)
    P.AddSample(KH, ID, dh + 10 * H + 1200, 1300, 1400, 1500, 70)
    P.AddSample(KH, ID, dh + 10 * H + 2400, 900, 1000, 1100, 60)
    P.AddSample(KH, ID, dh + 11 * H + 300, 5000, 5000, 5000, nil, true)    -- 분해 기록에서 옮긴 시세(개수 모름)
    P.AddSample(KH, ID, dh + 14 * H + 300, 2000, nil, nil, 40)
    local dkh = T.Key(dh + 12 * H)
    local hbook = T.HourBook(KH, ID)
    local hc = hbook and T.ParseHours(hbook[dkh])
    check("시간대별 요약: 시간대마다 값의 중앙값(10시 스캔 셋), 모르는 값은 없음", hc and hc.n == 4 and hc[10]
        and hc[10][2] == 1000 and hc[10][3] == 1100 and hc[10][4] == 1200 and hc[10][5] == 60 and hc[14]
        and hc[14][2] == 2000 and hc[14][3] == nil, hbook and hbook[dkh])
    check("분해 기록에서 옮긴 시세(개수 모름)는 그 시각에 본 값이 아니라 시간대별에서 뺌", hc and hc[11] == nil
        and P.History(KH, ID)[4][2] == 5000)
    local henc = T.EncodeHours({ n = 2, [0] = { 0, 500, nil, nil, 3 }, [23] = { 23, 700, 710, 720, 9 } })
    local hback = T.ParseHours(henc)
    check("시간대별 저장 글자: 스캔 수, 시간대마다 시·최저가·하위 10%·하위 20%·개수(모르는 값은 -)",
        henc == "2 0 500 - - 3 23 700 710 720 9" and hback.n == 2 and hback[0][2] == 500 and hback[0][3] == nil
        and hback[23][4] == 720 and hback[23][5] == 9 and hback[5] == nil, henc)
    hbook[dkh] = "9 10 1000 1100 1200 60"
    P.AddSample(KH, ID, dh + 15 * H, 2100, nil, nil, 45)
    check("이미 적은 시간대별 요약이 스캔을 더 많이 봤으면 그대로(이력에서 지워진 시세)",
        hbook[dkh] == "9 10 1000 1100 1200 60", hbook[dkh])

    -- 시간대 지수: 날마다 시세 수준이 달라도(며칠째 오르내림) 하루 안의 오르내림만 본다
    local hb2 = T.HourBook(KH2, ID, true)
    HT.hb2 = hb2
    local todayH = T.DayNum(T.Key(now0))
    local function dayKey(back) return T.FromDayNum(todayH - back) end
    for back, lvl in pairs({ [3] = 1000, [2] = 600, [1] = 1400 }) do
        local c = { n = 3, [10] = { 10, lvl * 0.9, nil, nil, 100 }, [14] = { 14, lvl, nil, nil, 100 },
            [18] = { 18, lvl * 1.2, nil, nil, 30 } }
        if back == 1 then
            c[12] = { 12, lvl, nil, nil, 100 }                      -- 12시는 하루만
            c.n = 4
        end
        hb2[dayKey(back)] = T.EncodeHours(c)
    end
    hb2[dayKey(5)] = T.EncodeHours({ n = 1, [3] = { 3, 800, nil, nil, 100 } })      -- 앞뒤 12시간에 다른 시세 없음
    hb2[dayKey(40)] = T.EncodeHours({ n = 1, [10] = { 10, 99999, nil, nil, 1 } })   -- 4주 밖
    local hs = T.Hours(KH2, ID, "min", now0)
    local function near(a, b) return a ~= nil and math.abs(a - b) < 1e-9 end
    check("시간대 지수: 날마다 시세 수준이 달라도(1000·600·1400) 하루 안의 비율만(10시 -10%, 14시 0%, 18시 +20%)",
        hs.h[10] and near(hs.h[10].r, -0.1) and near(hs.h[14].r, 0) and near(hs.h[18].r, 0.2) and hs.h[10].days == 3
        and hs.h[18].days == 3, hs.h[10] and hs.h[10].r)
    check("하루만 견준 시간대(12시)는 지수만 있고 가장 싼·비싼 때에는 넣지 않음", hs.h[12] and near(hs.h[12].r, 0)
        and hs.h[12].days == 1 and hs.good == 3)
    check("앞뒤 12시간에 다른 시세가 없으면(3시) 견주지 않음: 본 값만", hs.h[3] and hs.h[3].r == nil
        and hs.h[3].seen == 1 and hs.h[3].v == 800 and hs.h[3].days == 0)
    check("가장 싼 때 10시, 가장 비싼 때 18시(이틀 이상 견준 시간대가 셋 이상)", hs.ready and hs.best == 10
        and hs.worst == 18)
    check("본 날 4일(4주 밖 날은 뺌), 시간대 5개, 스캔 수, 본 값의 중앙값·범위, 개수 중앙값", hs.days == 4
        and hs.hours == 5 and hs.scans == 11 and hs.h[10].v == 900 and hs.h[10].lo == 540 and hs.h[10].hi == 1260
        and hs.h[18].u == 30 and hs.h[10].u == 100)
    local hs1 = T.Hours(KH, ID, "min", now0)
    check("견준 시간대가 적으면 모으는 중(가장 싼·비싼 때 없음)", hs1.hours == 1 and not hs1.ready and hs1.best == nil
        and hs1.good == 0)
    T.Build(now0)
    check("4주 밖 시간대별 요약은 접속할 때 지움", hb2[dayKey(40)] == nil and hb2[dayKey(1)] ~= nil)

    -- 하루 보기(v0.6.14 두 번째): 기록이 있는 날, 그날 시간대 값(골드)과 바로 앞에 본 시간대 값
    HT.days = T.HourDays(KH2, ID, now0)
    check("시간대별 기록이 있는 날(오래된 것부터, 4주 안)", #HT.days == 4 and HT.days[1] == dayKey(5)
        and HT.days[2] == dayKey(3) and HT.days[3] == dayKey(2) and HT.days[4] == dayKey(1), table.concat(HT.days, " "))
    HT.d1 = T.DayHours(KH2, ID, dayKey(1), "min", now0)
    check("하루의 시간대 값: 본 시간대만, 앞 시간대 값(그날 첫 시간대는 앞 날의 마지막 시간대)", HT.d1.hours == 4
        and HT.d1.scans == 4 and near(HT.d1.h[10].p, 1260) and near(HT.d1.h[10].prev.p, 720)
        and HT.d1.h[10].prev.dk == dayKey(2) and HT.d1.h[10].prev.hr == 18 and near(HT.d1.h[12].prev.p, 1260)
        and HT.d1.h[12].prev.dk == dayKey(1) and HT.d1.h[12].prev.hr == 10 and HT.d1.h[3] == nil
        and HT.d1.h[18].u == 30 and HT.d1.wday == T.Weekday(todayH - 1) and HT.d1.dk == dayKey(1),
        HT.d1.h[10] and HT.d1.h[10].prev and HT.d1.h[10].prev.p)
    check("그날 최저·최고와 그 시, 시간대 값 중앙값", near(HT.d1.lo, 1260) and HT.d1.loHr == 10
        and near(HT.d1.hi, 1680) and HT.d1.hiHr == 18 and near(HT.d1.level, 1400))
    HT.d5 = T.DayHours(KH2, ID, dayKey(5), "min", now0)
    check("4주 안에 앞 기록이 없으면 앞 시간대 값 없음", HT.d5.hours == 1 and HT.d5.h[3].prev == nil
        and near(HT.d5.h[3].p, 800))
    check("기록이 없는 날·4주 밖 날은 빈 하루", T.DayHours(KH2, ID, dayKey(0), "min", now0).hours == 0
        and next(T.DayHours(KH2, ID, dayKey(0), "min", now0).h) == nil
        and T.DayHours(KH2, ID, dayKey(40), "min", now0).hours == 0 and T.DayHours("Test|None", ID, dayKey(1)).hours == 0)
    check("앞·다음 날은 기록이 있는 날 중에서(없으면 nil)", TF.NextDay(HT.days, dayKey(1), -1) == dayKey(2)
        and TF.NextDay(HT.days, dayKey(1), 1) == nil and TF.NextDay(HT.days, dayKey(5), -1) == nil
        and TF.NextDay(HT.days, dayKey(4), -1) == dayKey(5) and TF.NextDay(HT.days, dayKey(4), 1) == dayKey(3)
        and TF.NextDay(HT.days, dayKey(0), -1) == dayKey(1))

    -- 버튼 폭은 글자에 맞춘다(v0.6.14, 다른 언어도 낸다): 글자 폭 + 양쪽 10, 적어도 처음 폭. 글자 폭을 모르면 그대로
    local function fakeButton(tw)
        return { width = 40, SetWidth = function(self, w) self.width = w end,
            GetFontString = function() return { GetStringWidth = function() return tw end } end }
    end
    local wide, narrow, unknown = fakeButton(61.3), fakeButton(12), fakeButton(nil)
    ns.W.FitButton(wide, 40)
    ns.W.FitButton(narrow, 40)
    ns.W.FitButton(unknown, 40)
    check("버튼 폭을 글자에 맞춤(긴 글자는 넓게, 짧으면 처음 폭, 모르면 그대로)", wide.width == 82 and narrow.width == 40
        and unknown.width == 40, wide.width)
    end

    -- 글자
    check("시세 글자: 1g 아래는 셋째 자리, 100g 이상은 골드만", TF.Price(620) == "0.062g" and TF.Price(54000) == "5.40g"
        and TF.Price(1234567) == "123g" and TF.Price(nil) == "-")
    check("비율 글자와 색(오름 빨강·내림 파랑·한국 증권 시세판)", TF.Pct(0.124) == "+12%" and TF.Pct(-0.034) == "-3%"
        and TF.Pct(0.004) == "0%" and TF.ChgColor(0.2) == TF.UP and TF.ChgColor(-0.2) == TF.DOWN
        and TF.ChgColor(0.001) == TF.FLAT and TF.UP[1] > TF.UP[3] and TF.DOWN[3] > TF.DOWN[1])
    check("개수 글자", TF.Count(1820) == "1,820" and TF.Count(999) == "999" and TF.Count(1234567) == "1,234,567")

    -- 창: 진영 경매장의 환상 가루에 가짜 3주
    local fkey, nkey = ns.House.Key("faction"), ns.House.Key("neutral")
    ns.db.priceDay[fkey] = ns.db.priceDay[fkey] or {}
    local savedDayF, savedRecF = ns.db.priceDay[fkey][ID2], ns.db.prices[fkey][ID2]
    local savedDayN = ns.db.priceDay[nkey] and ns.db.priceDay[nkey][ID2]
    if ns.db.priceDay[nkey] then ns.db.priceDay[nkey][ID2] = nil end
    local savedRecN = ns.db.prices[nkey] and ns.db.prices[nkey][ID2]
    if ns.db.prices[nkey] then ns.db.prices[nkey][ID2] = nil end
    local savedHistN = ns.db.priceHist[nkey] and ns.db.priceHist[nkey][ID2]
    if ns.db.priceHist[nkey] then ns.db.priceHist[nkey][ID2] = nil end
    -- 앞의 스캔이 남긴 진영 이력(0.12g)이 있으면 0.50g 는 진짜로 급등 상한에 걸린다: 이 절에서는 이력 없이 본다
    local savedHistF = ns.db.priceHist[fkey] and ns.db.priceHist[fkey][ID2]
    if ns.db.priceHist[fkey] then ns.db.priceHist[fkey][ID2] = nil end
    local fbook = {}
    fill(fbook)
    ns.db.priceDay[fkey][ID2] = fbook
    ns.db.prices[fkey][ID2] = { lo = 5000, pct = { [10] = 5000, [20] = 5000 }, units = 1200, t = time() }
    ns.db.trend = { days = 28, sel = ID2 }
    if TF.frame then TF.frame:Hide() end
    TF.Toggle(true)
    local f = TF.frame
    check("창이 열림(설정 창 위에 보이게 DIALOG)", f and f:IsShown() and f:GetFrameStrata() == "DIALOG")
    local function rowOf(id)
        for _, r in ipairs(f.list.rows) do
            if r.item and r.item.id == id and r:IsShown() then return r end
        end
    end
    local row = rowOf(ID2)
    local chg = 5000 / vals[19] - 1
    check("시세판: 재료마다 한 줄(낮은 템렙부터)", #f.list.items == #ns.Data.MATERIALS
        and f.list.items[1].id == ns.Data.MATERIALS_BY_LEVEL[1].id and row ~= nil)
    check("시세판: 지금 시세와 전일비, 내림은 파랑", row and row.cols[1].text == "0.500g" and row.cols[2].text == TF.Pct(chg)
        and row.cols[2].color[3] == TF.DOWN[3] and row.cols[2].color[1] == TF.DOWN[1], row and row.cols[2].text)
    check("고른 재료는 줄에 표시, 제목에 이름", row and row.sel:IsShown() and f.title.text:find(ns.ItemName(ID2), 1, true),
        tostring(row and row.sel:IsShown()) .. " " .. tostring(f.title.text) .. " " .. tostring(TF.sel))
    check("아래 글: 지금·전날, 지난주 같은 요일·7일 중앙값, 4주 범위, 매물, 요일 효과", f.stats.text:find(
        string.format(L.TREND_PREV_FMT, TF.DayText(T.FromDayNum(today - 1), T.Weekday(today - 1)), TF.Price(vals[19]),
        TF.PctColored(chg)), 1, true) and f.stats.text:find(string.format(L.TREND_MA_FMT, TF.Price(med(last7)),
        TF.PctColored(5000 / med(last7) - 1)), 1, true) and f.stats.text:find(string.format(L.TREND_RANGE_FMT,
        TF.Price(lo), TF.Price(hi), L.TREND_POS_BELOW), 1, true) and f.stats.text:find(string.format(L.TREND_UNITS_FMT,
        "1,200"), 1, true) and f.stats.text:find(L.TREND_WEEKEND_FMT:sub(1, 8), 1, true), f.stats.text)
    check("가격 기준 글", f.method.text == string.format(L.TREND_METHOD_FMT, P.MethodName("min")))

    -- 급등: 급등 상한으로 낮춰 세면 시세판에 "급등"(값은 경매장 값 그대로), 아래 글에 그 줄
    local origGuard = P.Guard
    P.Guard = function(key, id, rec)
        if id == ID2 then
            return { caps = { min = 4000, p10 = 4000, p20 = 4000 }, by = { min = "hist" }, base = { min = 3200 },
                ratio = 1.25 }
        end
        return origGuard(key, id, rec)
    end
    TF.Refresh()
    row = rowOf(ID2)
    check("급등 상한에 걸리면 시세판에 급등(값은 경매장 값)", row and row.cols[3].text == L.TREND_TAG_SPIKE
        and row.cols[1].text == "0.500g" and f.stats.text:find(L.TREND_SPIKE, 1, true), row and row.cols[3].text)
    P.Guard = origGuard
    TF.Refresh()
    row = rowOf(ID2)
    check("급등이 풀리면 표시도 없음", row and row.cols[3].text == "" and not f.stats.text:find(L.TREND_SPIKE, 1, true))

    -- 차트: 4주 = 28칸, 오른 날·내린 날, 잘린 꼬리, 얇은 매물, 주말 배경, 날짜
    fbook[T.FromDayNum(today - 2)] = T.Encode({ n = 5, u = 100, f = 600, e = 1300,
        min = { o = 5000, h = 60000, l = 4800, c = 6000, m = 5500 } })
    fbook[T.FromDayNum(today - 3)] = T.Encode({ n = 5, u = 1000, f = 600, e = 1300,
        min = { o = 6000, h = 6100, l = 4900, c = 5000, m = 5600 } })
    TF.Refresh()
    local s = f.slots
    check("차트: 보는 날마다 칸(4주 = 28칸, 기록 없는 앞 7일은 빈 칸)", #TF.series == 28 and not s[1].body:IsShown()
        and s[8].body:IsShown())
    check("종가가 시가보다 높은 날은 빨강, 낮은 날은 파랑", s[26].color == TF.UP and s[25].color == TF.DOWN
        and s[26].body.rgba[1] == TF.UP[1] and s[25].body.rgba[3] == TF.DOWN[3])
    check("사재기로 아주 긴 꼬리는 위를 잘라 표시(차트가 납작해지지 않게)", s[26].clipped and s[26].clip:IsShown()
        and not s[25].clipped)
    check("매물이 보이는 날 중앙값의 40% 아래면 주황 막대", s[26].thin and s[26].bar.rgba[1] == TF.UNITS_THIN[1]
        and not s[25].thin and s[25].bar.rgba[1] == TF.UNITS_COLOR[1])
    local sat, mon
    for i, e in ipairs(TF.series) do
        if e.wday == 6 then sat = i end
        if e.wday == 1 then mon = i end
    end
    check("토요일 칸은 파랑 배경, 평일은 배경 없음", s[sat].shade:IsShown() and s[sat].shade.rgba[3] == TF.SAT[3]
        and s[sat].shade.rgba[3] > s[sat].shade.rgba[1] and not s[mon].shade:IsShown())
    local e = TF.series[mon]
    check("4주: 날짜는 월요일에만(월/일)", s[mon].date:IsShown() and s[mon].date.text == string.format("%d/%d",
        math.floor(e.dk / 100) % 100, e.dk % 100) and not s[sat].date:IsShown())
    check("7일 중앙값 점", s[28].dot:IsShown() and not s[1].dot:IsShown())
    GameTooltip.lines, GameTooltip.text = {}, nil
    s[26].hover.scripts.OnEnter(s[26].hover)
    local tip = table.concat(GameTooltip.lines, "\n")
    check("칸에 마우스: 날짜, 시가·종가, 고가·저가, 중앙값, 매물, 시세 수", GameTooltip.text and GameTooltip.text:find(
        tostring(math.floor(TF.series[26].dk / 10000)), 1, true) and tip:find(string.format(L.TREND_TIP_OC_FMT,
        TF.Price(5000), TF.Price(6000)), 1, true) and tip:find(string.format(L.TREND_TIP_HL_FMT, TF.Price(60000),
        TF.Price(4800)), 1, true) and tip:find(string.format(L.TREND_TIP_MED_FMT, TF.Price(5500)), 1, true)
        and tip:find(string.format(L.TREND_UNITS_FMT, "100"), 1, true)
        and tip:find(string.format(L.TREND_TIP_SCANS_FMT, 5, "10:00", "21:40"), 1, true), tip)

    -- 기간 버튼: 2주면 날마다 날짜와 요일(토 파랑·일 빨강)
    f.periods[1].scripts.OnClick(f.periods[1])
    s = f.slots
    local sun
    for i, en in ipairs(TF.series) do
        if en.wday == 0 then sun = i end
    end
    check("2주: 14칸, 누른 기간 버튼은 꺼 둠", #TF.series == 14 and ns.db.trend.days == 14 and f.periods[1].disabled
        and not f.periods[2].disabled and not s[15].body:IsShown())
    check("2주: 날마다 날짜와 요일, 일요일은 빨강", s[sun].date:IsShown() and s[sun].wday:IsShown()
        and s[sun].wday.text:find(L.LOG_WEEKDAYS[1], 1, true) and s[sun].wday.text:find("|c" .. string.format("ff%02x",
        TF.UP[1] * 255), 1, true))

    -- 경매장(v0.6.14): 버튼 둘 [진영 경매장] [중립 경매장], 보는 쪽은 꺼 둠(기간 버튼처럼). 0.6.13 의 버튼 하나는
    -- 이름이 지금 상태인지 누르면 갈 곳인지 헷갈렸다(2026-12-14 상급 영원의 정수 중립 7.11g 를 진영 시세로 읽음).
    -- 보는 경매장은 창 제목줄과 차트 제목 끝에도 나온다. 중립에 기록이 없으면 빈 차트.
    local fb, nb = f.houses[1], f.houses[2]
    check("경매장 버튼 둘: 진영·중립, 보는 진영은 꺼 둠", #f.houses == 2 and fb.text == L.SELL_FACTION
        and nb.text == L.SELL_NEUTRAL and fb.disabled and not nb.disabled
        and TF.WindowTitle() == string.format(L.TREND_WINDOW_FMT, L.TREND_TITLE, L.SELL_FACTION), TF.WindowTitle())
    local p1 = f.periods[1].points and f.periods[1].points[1]
    check("기간 버튼은 [중립 경매장] 오른쪽", p1 ~= nil and p1[1] == "LEFT" and p1[2] == nb and p1[3] == "RIGHT")
    nb.scripts.OnClick(nb)
    check("[중립 경매장]: 중립으로, 그 버튼을 꺼 둠, 기록이 없으면 안내", TF.House() == "neutral" and nb.disabled
        and not fb.disabled and ns.db.trend.house == "neutral" and f.empty:IsShown() and f.empty.text == L.TREND_EMPTY
        and not s[1].body:IsShown())
    check("창 제목줄과 차트 제목 끝에 보는 경매장: 중립", TF.WindowTitle():find(L.SELL_NEUTRAL, 1, true) ~= nil
        and f.title.text:find(ns.ItemName(ID2), 1, true) ~= nil and f.title.text:find(L.SELL_NEUTRAL, 1, true) ~= nil,
        TF.WindowTitle() .. " / " .. f.title.text)
    nb.scripts.OnClick(nb)
    check("보는 쪽을 다시 눌러도 그대로", TF.House() == "neutral")
    fb.scripts.OnClick(fb)
    check("[진영 경매장]: 진영으로", TF.House() == "faction" and fb.disabled and not nb.disabled and not f.empty:IsShown())
    check("창 제목줄과 차트 제목 끝에 보는 경매장: 진영", TF.WindowTitle():find(L.SELL_FACTION, 1, true) ~= nil
        and f.title.text:find(L.SELL_FACTION, 1, true) ~= nil and f.title.text:find(L.SELL_NEUTRAL, 1, true) == nil,
        f.title.text)
    TF.SetHouse("other")
    check("모르는 경매장 값은 무시", TF.House() == "faction")

    -- [시간대](v0.6.14): 12주 대신. 고른 하루를 시간대별로(위의 가짜 기록: 5일 전 3시, 3·2·1일 전 10·14·18시, 1일 전
    -- 12시). 날짜별 차트처럼 골드 눈금, 보는 날은 [<] 날짜 [>]와 차트 제목 끝, 날짜별 차트의 칸을 누르면 그날.
    do
    local function hex(c) return string.format("ff%02x%02x%02x", c[1] * 255, c[2] * 255, c[3] * 255) end
    local function lastPt(tex) local pts = rawget(tex, "points") return pts and pts[#pts] end
    local function D(back) return T.FromDayNum(T.DayNum(T.Key(time())) - back) end
    local function dayText(dk) return TF.DayText(dk, T.Weekday(T.DayNum(dk))) end
    local U = {}
    check("기간 버튼은 [2주] [4주] 둘(12주는 뺌), 그 오른쪽에 [시간대], 그 오른쪽 [<] 날짜 [>]는 날짜별에서 숨김",
        #f.periods == 2 and f.periods[2].days == 28 and f.hourBtn ~= nil and f.hourBtn.text == L.TREND_BTN_HOURS
        and f.hourBtn.points[1][2] == f.periods[2] and f.prevDay.points[1][2] == f.hourBtn
        and f.nextDay.points[1][2] == f.dayText and not f.prevDay:IsShown() and not f.dayText:IsShown()
        and not f.nextDay:IsShown())
    T.HourBook(fkey, ID2, true)
    T.HourBook(nkey, ID2, true)
    local savedHourF, savedHourN = ns.db.priceHour[fkey][ID2], ns.db.priceHour[nkey][ID2]
    local fh = {}
    for k, v in pairs(HT.hb2) do fh[k] = v end
    ns.db.priceHour[fkey][ID2], ns.db.priceHour[nkey][ID2] = fh, nil
    f.hourBtn.scripts.OnClick(f.hourBtn)
    s = f.slots
    local nowHr = T.Hour(time())
    check("[시간대]: 기록이 있는 마지막 날(어제)의 시간대별, 그 버튼을 꺼 둠, [<] 날짜 [>]와 차트 제목 끝에 그 날짜",
        TF.View() == "hour" and ns.db.trend.view == "hour" and f.hourBtn.disabled and not f.periods[1].disabled
        and TF.dayHours.dk == D(1) and f.dayText:IsShown() and f.dayText.text == dayText(D(1)) and f.prevDay:IsShown()
        and f.nextDay:IsShown() and not f.prevDay.disabled and f.nextDay.disabled
        and f.title.text == string.format(L.TREND_TITLE_HOUR_FMT, ns.IconTag(ID2, 16) or "", ns.ItemName(ID2),
        L.SELL_FACTION, dayText(D(1))), f.title.text)
    U.lo, U.hi = TF.hourRange and TF.hourRange[1], TF.hourRange and TF.hourRange[2]
    U.y = function(v)
        return math.floor(math.max(0, math.min(TF.CHART.h, (v - U.lo) / (U.hi - U.lo) * TF.CHART.h)))
    end
    check("눈금은 날짜별처럼 골드(%가 아님), 범위에 앞 날 18시 값(0.072g)부터 그날 18시 값(0.168g)까지",
        U.lo ~= nil and U.lo < 720 and U.hi > 1680 and f.gridText[1].text == TF.Price(U.lo)
        and f.gridText[3].text == TF.Price(U.hi) and not f.gridText[2].text:find("%", 1, true), f.gridText[2].text)
    check("봉: 앞 시간대 값 → 이 시간대 값(10시는 앞 날 18시 0.072g → 0.126g 빨강, 14시는 같아 회색), 꼬리·노란 점 없음",
        s[11].body:IsShown() and s[11].color == TF.UP and lastPt(s[11].body)[5] == U.y(720) and s[13].color == TF.UP
        and s[15].color == TF.FLAT and s[19].color == TF.UP and lastPt(s[19].body)[5] == U.y(1400)
        and not s[4].body:IsShown() and not s[25].body:IsShown() and not s[11].wick:IsShown()
        and not s[11].dot:IsShown())
    check("흰 줄은 지금 시세(날짜별과 같음)", TF.stats.cur ~= nil and f.cur:IsShown()
        and f.curText.text == string.format(L.TREND_CUR_FMT, TF.Price(TF.stats.cur)))
    check("매물 막대: 그날 시간대 개수 중앙값의 40% 아래면 주황(18시)", s[19].thin
        and s[19].bar.rgba[1] == TF.UNITS_THIN[1] and not s[11].thin)
    check("시각 글자는 3시간마다(0시·3시·…·21시), 요일 줄 없음", s[1].date:IsShown() and s[1].date.text == TF.HourText(0)
        and s[4].date.text == TF.HourText(3) and s[19].date.text == TF.HourText(18) and not s[2].date:IsShown()
        and not s[1].wday:IsShown())
    check("오늘이 아니면 지금 시각 칸 노란 바탕 없음", not s[nowHr + 1].now and not s[nowHr + 1].shade:IsShown())
    check("아래 글: 지금 시세, 그날 최저·최고와 그 시각, 시간대 효과(요일 효과처럼), '견줌' 같은 말 없음",
        f.stats.text:find(TF.NowLine(TF.stats), 1, true) == 1
        and f.stats.text:find(string.format(L.TREND_HOUR_DAY_FMT, dayText(D(1)), TF.Price(1260), TF.HourText(10),
        TF.Price(1680), TF.HourText(18), 4, TF.Count(4)), 1, true)
        and f.stats.text:find(string.format(L.TREND_HOUR_BEST_FMT, 4, TF.HourText(10),
        TF.PctColored(TF.hours.h[10].r), TF.HourText(18), TF.PctColored(TF.hours.h[18].r)), 1, true)
        and not f.stats.text:find("견", 1, true), f.stats.text)
    check("범례도 시간대별(노란 칸 = 지금)", f.legend.text == string.format(L.TREND_HOUR_LEGEND_FMT, hex(TF.UP),
        hex(TF.DOWN), hex(TF.NOW_SHADE)), f.legend.text)
    local function hourTip(hr)
        GameTooltip.lines, GameTooltip.text = {}, nil
        s[hr + 1].hover.scripts.OnEnter(s[hr + 1].hover)
        return table.concat(GameTooltip.lines, "\n")
    end
    tip = hourTip(10)
    check("시간대 칸에 마우스: 날짜와 시, 시세와 앞 시간대(앞 날이면 날짜도) 시세보다 몇 %, 매물, 시간대 효과",
        GameTooltip.text == TF.TipDate(D(1), T.Weekday(T.DayNum(D(1)))) .. " " .. TF.HourText(10)
        and tip:find(string.format(L.TREND_HOUR_TIP_PRICE_FMT, TF.Price(1260)) .. string.format(
        L.TREND_HOUR_TIP_PREV_FMT, dayText(D(2)) .. " " .. TF.HourText(18), TF.Price(720),
        TF.PctColored(1260 / 720 - 1)), 1, true) and tip:find(string.format(L.TREND_UNITS_FMT, "100"), 1, true)
        and tip:find(string.format(L.TREND_HOUR_TIP_R_FMT, 3, TF.PctColored(TF.hours.h[10].r)), 1, true), tip)
    tip = hourTip(12)
    check("같은 날 앞 시간대는 시만, 하루만 본 시간대는 시간대 효과 없음", tip:find(string.format(
        L.TREND_HOUR_TIP_PREV_FMT, TF.HourText(10), TF.Price(1260), TF.PctColored(1400 / 1260 - 1)), 1, true)
        and not tip:find(string.format(L.TREND_HOUR_TIP_R_FMT, 1, ""), 1, true), tip)
    check("본 시세가 없는 시간대 툴팁", hourTip(5):find(L.TREND_HOUR_TIP_NONE, 1, true))
    GameTooltip.lines = {}
    f.help.scripts.OnEnter(f.help)
    check("도움말도 시간대별", table.concat(GameTooltip.lines, "\n"):find(string.format(L.TREND_HOUR_HELP, T.HOUR_HALF),
        1, true))
    s[11].hover.scripts.OnMouseUp(s[11].hover, "LeftButton")
    check("시간대 칸을 눌러도 그대로", TF.dayHours.dk == D(1) and TF.View() == "hour")

    -- [<] [>]: 기록이 있는 날로(4일 전은 기록이 없어 건너뜀)
    f.prevDay.scripts.OnClick(f.prevDay)
    check("[<]: 2일 전, [>] 켬, 10시는 앞 날 18시(0.120g)보다 내려 파랑, 제목 끝도 그 날짜", TF.dayHours.dk == D(2)
        and f.dayText.text == dayText(D(2)) and not f.nextDay.disabled and not f.prevDay.disabled
        and s[11].color == TF.DOWN and f.title.text:find(dayText(D(2)), 1, true) ~= nil, f.title.text)
    f.prevDay.scripts.OnClick(f.prevDay)
    f.prevDay.scripts.OnClick(f.prevDay)
    check("[<] 두 번: 3일 전 → 5일 전(4일 전은 건너뜀), 가장 오래된 날이면 [<] 꺼 둠, 앞 기록이 없는 봉은 회색",
        TF.dayHours.dk == D(5) and f.prevDay.disabled and not f.nextDay.disabled and s[4].body:IsShown()
        and s[4].color == TF.FLAT and not s[11].body:IsShown())
    f.prevDay.scripts.OnClick(f.prevDay)
    check("더 앞 날이 없으면 그대로", TF.dayHours.dk == D(5))
    f.nextDay.scripts.OnClick(f.nextDay)
    check("[>]: 3일 전", TF.dayHours.dk == D(3) and not f.prevDay.disabled)
    nb.scripts.OnClick(nb)
    check("중립에 시간대별 기록이 없으면 안내, [<] [>] 꺼 둠", f.empty:IsShown() and f.empty.text == L.TREND_HOUR_EMPTY
        and not s[11].body:IsShown() and f.prevDay.disabled and f.nextDay.disabled and TF.View() == "hour")
    fb.scripts.OnClick(fb)

    -- 날짜별 차트의 칸을 누르면 그날의 시간대별
    f.periods[1].scripts.OnClick(f.periods[1])
    check("[2주]: 날짜별로, [<] 날짜 [>] 숨김", TF.View() == "day" and not f.prevDay:IsShown() and not f.dayText:IsShown()
        and not f.nextDay:IsShown() and TF.dayHours == nil and not f.hourBtn.disabled)
    for i = 1, 14 do
        local e = rawget(s[i].hover, "entry")
        if e and e.dk == D(2) then U.slot2 = s[i] end
        if e and e.dk == D(0) then U.slot0 = s[i] end
    end
    GameTooltip.lines = {}
    U.slot2.hover.scripts.OnEnter(U.slot2.hover)
    check("날짜 칸 툴팁 끝에 누르면 시간대별", GameTooltip.lines[#GameTooltip.lines] == L.TREND_DAY_CLICK_HINT,
        GameTooltip.lines[#GameTooltip.lines])
    U.slot2.hover.scripts.OnMouseUp(U.slot2.hover, "RightButton")
    check("오른쪽 버튼은 그대로", TF.View() == "day")
    U.slot2.hover.scripts.OnMouseUp(U.slot2.hover, "LeftButton")
    check("날짜 칸을 누르면 그날의 시간대별", TF.View() == "hour" and TF.dayHours.dk == D(2) and f.dayText:IsShown()
        and f.dayText.text == dayText(D(2)) and f.hourBtn.disabled)
    f.periods[1].scripts.OnClick(f.periods[1])
    U.slot0.hover.scripts.OnMouseUp(U.slot0.hover, "LeftButton")
    check("시간대별 기록이 없는 날(오늘)을 누르면 그날 안내, [<]는 기록이 있는 앞 날로", TF.dayHours.dk == D(0)
        and f.empty:IsShown() and f.empty.text == L.TREND_HOUR_EMPTY_DAY and not f.prevDay.disabled
        and f.nextDay.disabled and f.dayText.text == dayText(D(0)))
    f.prevDay.scripts.OnClick(f.prevDay)
    check("[<]: 오늘에서 기록이 있는 어제로", TF.dayHours.dk == D(1) and not f.empty:IsShown())
    f.prevDay.scripts.OnClick(f.prevDay)
    TF.Toggle(false)
    TF.Toggle(true)
    check("창을 다시 열면 시간대별은 기록이 있는 마지막 날부터", TF.View() == "hour" and TF.dayHours.dk == D(1))
    fh[D(0)] = T.EncodeHours({ n = 1, [nowHr] = { nowHr, 1500, nil, nil, 100 } })
    TF.Toggle(false)
    TF.Toggle(true)
    check("오늘 기록이 있으면 오늘부터, 지금 시각 칸은 노란 바탕, 앞 시간대(어제 18시)보다 내려 파랑",
        TF.dayHours.dk == D(0) and TF.dayHours.today and s[nowHr + 1].now and s[nowHr + 1].shade:IsShown()
        and s[nowHr + 1].shade.rgba[4] == TF.NOW_SHADE[4] and s[nowHr + 1].color == TF.DOWN and f.nextDay.disabled
        and not f.prevDay.disabled)
    fh[D(0)] = nil

    f.periods[2].scripts.OnClick(f.periods[2])
    check("[4주]: 날짜별로 돌아옴(시간대 버튼은 켬)", TF.View() == "day" and ns.db.trend.view == nil
        and ns.db.trend.days == 28 and not f.hourBtn.disabled and f.periods[2].disabled and #TF.series == 28
        and TF.hours == nil and TF.dayHours == nil and rawget(s[11].hover, "hr") == nil and not s[nowHr + 1].now
        and not f.empty:IsShown() and not f.prevDay:IsShown() and f.title.text:find(L.SELL_FACTION, 1, true) ~= nil)
    GameTooltip.lines = {}
    f.help.scripts.OnEnter(f.help)
    check("날짜별 도움말", table.concat(GameTooltip.lines, "\n"):find(L.TREND_HELP, 1, true) and f.legend.text
        == string.format(L.TREND_LEGEND_FMT, hex(TF.UP), hex(TF.DOWN), hex(TF.MA_COLOR)))
    ns.db.trend.days = 84
    check("0.6.13 에 12주를 골라 두었으면 4주로", TF.Days() == 28)
    ns.db.trend.days = 28
    ns.db.priceHour[fkey][ID2], ns.db.priceHour[nkey][ID2] = savedHourF, savedHourN
    end

    -- 시세가 바뀌면(스캔·가격 기준) 다시 그림
    ns.db.prices[fkey][ID2].lo = 7000
    fire("DF_PRICES")
    runTimers()
    row = rowOf(ID2)
    check("시세가 바뀌면 다시 그림(오름은 빨강)", row and row.cols[1].text == "0.700g"
        and row.cols[2].color[1] == TF.UP[1], row and row.cols[1].text)
    -- 다른 재료를 누르면 그 재료
    local other = rowOf(ns.Data.MATERIALS_BY_LEVEL[1].id)
    other.scripts.OnClick(other, "LeftButton")
    check("시세판 줄을 누르면 그 재료의 차트", ns.db.trend.sel == ns.Data.MATERIALS_BY_LEVEL[1].id
        and f.title.text:find(ns.ItemName(ns.Data.MATERIALS_BY_LEVEL[1].id), 1, true))

    -- 여는 곳: /df 추이 [재료], 설정 창의 [시세 추이], 경매장 패널의 시세 줄
    ns.RunCommand("추이")
    check("/df 추이: 열려 있으면 닫음", not f:IsShown())
    ns.RunCommand("추이 환상")
    check("/df 추이 환상: 이름 일부로 그 재료를 골라 엶", f:IsShown() and ns.db.trend.sel == ID2)
    ns.RunCommand("trend 없는재료")
    check("모르는 재료면 알리고 창만", chatHas(string.format(L.TREND_NO_MAT_FMT, "없는재료")) and not f:IsShown())
    ns.Options.trendBtn.scripts.OnClick(ns.Options.trendBtn)
    check("설정 창의 [시세 추이]", f:IsShown())
    f:Hide()
    local ph = ns.Panel.frame and ns.Panel.frame.pricesHover
    GameTooltip.lines = {}
    if ph then ph.scripts.OnEnter(ph) end
    check("경매장 패널의 시세 줄: 툴팁에 안내", ph and table.concat(GameTooltip.lines, "\n"):find(L.PRICES_TREND_HINT, 1,
        true))
    if ph and ph.scripts.OnMouseUp then ph.scripts.OnMouseUp(ph) end
    check("경매장 패널의 시세 줄을 누르면 시세 추이 창", f:IsShown())
    f:Hide()
    -- 경매장 패널의 [시세](v0.6.14): 시세 줄 맨 오른쪽(스캔 고리는 그 왼쪽), 누를 때마다 열고 닫음. 첫 판의
    -- "시세 추이"는 버튼 밖으로 삐져나와(2026-12-14) 짧게 하고 폭은 글자에 맞춘다(W.FitButton).
    local tb = ns.Panel.frame and ns.Panel.frame.trend
    local tpt = tb and rawget(tb, "points") and tb.points[1]
    local spin = ns.Panel.frame and ns.Panel.frame.spin
    local spt = spin and rawget(spin, "points") and spin.points[1]
    check("경매장 패널의 [시세]: 시세 줄 맨 오른쪽, 스캔 고리는 그 왼쪽", tb ~= nil and tb.text == L.BTN_TREND_PANEL
        and tpt ~= nil and tpt[1] == "TOPRIGHT" and spt ~= nil and spt[1] == "RIGHT" and spt[2] == tb
        and spt[3] == "LEFT", tb and tb.text)
    GameTooltip.lines, GameTooltip.text = {}, nil
    if tb then tb.scripts.OnEnter(tb) end
    check("[시세] 툴팁: 창 이름과 여는 법", GameTooltip.text == L.TREND_TITLE
        and table.concat(GameTooltip.lines, "\n"):find(L.BTN_TREND_PANEL_TIP, 1, true) ~= nil, GameTooltip.text)
    if tb then tb.scripts.OnClick(tb) end
    check("[시세]를 누르면 시세 추이 창", f:IsShown())
    if tb then tb.scripts.OnClick(tb) end
    check("[시세]를 다시 누르면 닫힘", not f:IsShown())

    -- 되돌림
    ns.db.priceDay[fkey][ID2], ns.db.prices[fkey][ID2] = savedDayF, savedRecF
    if ns.db.priceDay[nkey] then ns.db.priceDay[nkey][ID2] = savedDayN end
    if ns.db.prices[nkey] then ns.db.prices[nkey][ID2] = savedRecN end
    if ns.db.priceHist[nkey] then ns.db.priceHist[nkey][ID2] = savedHistN end
    if ns.db.priceHist[fkey] then ns.db.priceHist[fkey][ID2] = savedHistF end
    ns.db.priceDay[KEY], ns.db.priceHist[KEY] = nil, nil
    ns.db.priceHour[KEY], ns.db.priceHour[HT.KH], ns.db.priceHour[HT.KH2] = nil, nil, nil
    ns.db.priceDay[HT.KH], ns.db.priceHist[HT.KH] = nil, nil
    ns.db.trend, ns.db.spikeGuard = savedTrend, savedGuard
    P.SetMethod(savedMethod)
end

------------------------------------------------------------------ 17-6. 툴팁은 짧게(v0.6.13)
-- 2026-12-13 "툴팁들이 고봉밥처럼 길다": 툴팁 문구를 핵심만 남겼다(한국어 5,272자 → 2,281자). 줄마다 짧게, 몇 줄만.
-- 규칙을 풀어 쓴 설명은 README 에 둔다. 다시 길어지지 않게 툴팁 문구(이름에 TIP·HELP·HINT, 툴팁에만 쓰는 줄)를 잰다.
do
    local function shown(text)                      -- 화면에 보이는 글자 수(색 코드는 빼고, 아이콘은 한 칸)
        text = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", "@")
        local n = 0
        for _ in text:gmatch("[^\128-\191]") do n = n + 1 end
        return n
    end
    local tipOnly = { "HEAD_ACTIVE", "HEAD_CLICK", "DEAL_UNCHECKED", "DEAL_BUYABLE", "DEAL_OVER_CAP",
        "DEAL_SALV_GREEN_ONLY", "TT_SPIKE", "TT_STALE", "TT_MISSING", "MATSEL_NO_PRICE", "MATSEL_REC_RULE_FMT",
        "MATSEL_WHY_LEVEL_FMT", "MATSEL_WHY_LOW_FMT", "MATSEL_WHY_FEW_FMT", "MATSEL_WHY_EPIC", "MATSEL_REC_REFRESH", "BAG_EST_RATIO_FMT", "BAG_EST_ITEM", "BAG_DONE_NO_COST", "ST_NONE",
        "PRICES_NO_STALE", "PRICES_SPIKE_NOTE", "PRICES_STALE_NOTE" }
    for loc, limit in pairs({ koKR = 60, enUS = 100 }) do
        local tbl, keys = ns.LOCALES[loc], {}
        for k, v in pairs(tbl) do
            if type(v) == "string" and (k:find("TIP", 1, true) or k:find("HELP", 1, true) or k:find("HINT", 1, true)) then
                keys[#keys + 1] = k
            end
        end
        for _, k in ipairs(tipOnly) do keys[#keys + 1] = k end
        table.sort(keys)
        local long, many, total = {}, {}, 0
        for _, k in ipairs(keys) do
            local v, lines = tbl[k], 0
            total = total + shown(v)
            for line in (v .. "\n"):gmatch("(.-)\n") do
                lines = lines + 1
                if shown(line) > limit then long[#long + 1] = k .. " " .. shown(line) end
            end
            if lines > 6 then many[#many + 1] = k .. " " .. lines end
        end
        check(loc .. " 툴팁 문구: 줄마다 " .. limit .. "자 이하", #keys >= 80 and #long == 0, #keys .. " " .. table.concat(long, ", "))
        check(loc .. " 툴팁 문구: 6줄 이하", #many == 0, table.concat(many, ", "))
        if loc == "koKR" then check("koKR 툴팁 문구 전체 3,000자 이하(전에는 5,272자)", total <= 3000, total) end
    end
end

------------------------------------------------------------------ 17-7. 사용법 안내(v0.6.16)
-- 경매장·가방 패널이 처음 보일 때 한 번씩 뜨는 말풍선(UI/Guide.lua). 한 사이클(사기 → 분해)에 꼭 쓰는 것만 짚는다:
-- 경매장 패널 [매물]·[전체] → 비전 수거기 칸 → [다음 매물 구매], 가방 패널 [추천 넣기] → 수거기 버프·잠금 → [분해].
do
    local G, AHP, BP, L = ns.Guide, ns.Panel, ns.BagPanel, ns.L
    local savedGuide, savedAuto, savedShown = ns.db.guide, ns.db.autoScan, ns.db.panel.shown
    ns.db.autoScan, ns.db.panel.shown = false, true
    G.Stop(false)
    G.queued = nil
    ns.db.guide = {}
    local function lastPoints(frame, n)
        local pts, out = rawget(frame, "points") or {}, {}
        for i = math.max(1, #pts - n + 1), #pts do out[#out + 1] = pts[i] end
        return out
    end
    local function ringAt(first, last)              -- 금색 테두리가 first(왼쪽 위)~last(오른쪽 아래) 칸을 두름
        local p = lastPoints(_G.DustFlipGuideRing, 2)
        return p[1] ~= nil and p[1][1] == "TOPLEFT" and p[1][2] == first and p[1][3] == "TOPLEFT"
            and p[2] ~= nil and p[2][1] == "BOTTOMRIGHT" and p[2][2] == last and p[2][3] == "BOTTOMRIGHT"
            and _G.DustFlipGuideRing:IsShown()
    end
    local function besideOn(side, panel)            -- 말풍선이 패널의 그쪽 바깥에 붙음
        local p = lastPoints(_G.DustFlipGuide, 1)[1]
        if not p or p[2] ~= panel then return false end
        if side == "left" then return p[1] == "RIGHT" and p[3] == "LEFT" end
        return p[1] == "LEFT" and p[3] == "RIGHT"
    end
    local function showing(key, step)
        return G.active ~= nil and G.active.key == key and G.active.step == step and _G.DustFlipGuide ~= nil
            and _G.DustFlipGuide:IsShown()
    end
    local function press(b) b.scripts.OnClick(b, "LeftButton") end

    -- 경매장을 처음 열면(패널이 보이면) 조금 뒤에 경매장 패널 안내가 뜬다
    if AHP.frame then AHP.frame:Hide() end
    fire("AUCTION_HOUSE_SHOW")
    check("패널이 보인 바로 그때는 아직 안 뜸(가방 패널이 가방 창 옆에 붙은 뒤에)", G.active == nil)
    runTimers()
    local panel, gf = AHP.frame, _G.DustFlipGuide
    check("경매장 패널 안내 1/3: 매물 찾기([매물]·[전체]를 두름, 패널 왼쪽 경매장 창 위)", showing("ah", 1)
        and gf.title.text == L.GUIDE_AH_SCAN_TITLE and gf.body.text == L.GUIDE_AH_SCAN and gf.count.text == "1/3"
        and gf.nextBtn.text == "다음" and ringAt(panel.scanGear, panel.scanAll) and besideOn("left", panel)
        and gf.side == "left", gf.count.text)
    check("말풍선: 다른 창보다 위(DIALOG), 화면 안, 클릭이 뒤로 새지 않음 · 테두리는 클릭을 받지 않음",
        gf:GetFrameStrata() == "DIALOG" and rawget(gf, "clamped") == true and gf:IsMouseEnabled()
        and not _G.DustFlipGuideRing:IsMouseEnabled())
    check("화살표: NPE 그림이 없으면 채팅 메뉴 화살표(오른쪽, 패널을 가리킴)", gf.arrow.texture == G.ARROW_FALLBACK
        and gf.arrow.dir == "right" and rawget(gf.arrow, "texCoord")[1] == 0)
    check("경매장을 열 때 자동 스캔은 꺼져 있음(안내가 [전체]·[매물]을 누르라고 함)", ns.db.autoScan == false
        and not ns.Prices.scanning and ns.GearScan.state == "idle")
    press(gf.nextBtn)
    check("2/3: 비전 수거기 보너스 칸", showing("ah", 2) and gf.body.text == L.GUIDE_AH_SALV
        and gf.title.text == L.GUIDE_SALV_TITLE and ringAt(panel.salv, panel.salv.label) and gf.count.text == "2/3")
    press(gf.nextBtn)
    check("3/3: [다음 매물 구매], 마지막 단계는 [완료]", showing("ah", 3) and gf.body.text == L.GUIDE_AH_BUY
        and ringAt(panel.buy, panel.buy) and gf.nextBtn.text == "완료")
    press(gf.nextBtn)
    check("[완료]: 경매장 패널 안내를 끝냄(다시 안 뜸)", G.active == nil and not gf:IsShown()
        and not _G.DustFlipGuideRing:IsShown() and ns.db.guide.ah == true and ns.db.guide.bag == nil)
    panel:Hide()
    fire("AUCTION_HOUSE_SHOW")
    runTimers()
    check("끝낸 안내는 경매장을 다시 열어도 안 뜸", G.active == nil and not gf:IsShown())
    check("[?] 버튼: 경매장 패널 제목 줄 닫기 버튼 왼쪽", panel.guideBtn ~= nil and panel.guideBtn.text == "?")
    press(panel.guideBtn)
    check("[?]를 누르면 끝낸 안내도 처음부터", showing("ah", 1) and ns.db.guide.ah == true)
    press(gf.nextBtn)
    panel:Hide()
    check("패널이 닫히면 안내도 닫힘(끝낸 것으로 적지 않음)", G.active == nil and not gf:IsShown())

    -- 가방 패널: [추천 넣기] → 비전 수거기 버프와 잠금 → [분해]와 단축바로 끌 아이콘
    local bag = BP.frame
    bag:Hide()
    bag:Show()
    runTimers()
    check("가방 패널 안내 1/3: [추천 넣기](가방 패널 왼쪽)", showing("bag", 1) and gf.body.text == L.GUIDE_BAG_ADD
        and ringAt(bag.addWin, bag.addWin) and besideOn("left", bag))
    press(gf.nextBtn)
    check("2/3: 비전 수거기 상태 줄 ~ '버프 없으면 잠그기' 칸", showing("bag", 2) and gf.body.text == L.GUIDE_BAG_SALV
        and ringAt(bag.salvIcon, bag.requireBuff.label))
    press(gf.nextBtn)
    check("3/3: 단축바로 끌 [분해] 아이콘 ~ [분해] 버튼 자리", showing("bag", 3) and gf.body.text == L.GUIDE_BAG_DE
        and ringAt(bag.deMacro, bag.deSlot))
    press(gf.nextBtn)
    check("가방 패널 안내도 끝냄", G.active == nil and ns.db.guide.bag == true)
    check("[?] 버튼: 가방 패널에도", bag.guideBtn ~= nil and bag.guideBtn.text == "?")
    press(bag.guideBtn)
    check("가방 패널 [?]: 그 패널의 안내", showing("bag", 1))
    G.Stop(false)

    -- 두 패널이 함께 보이면(경매장에서 가방을 엶) 한 번에 하나씩: 먼저 보인 경매장 패널이 끝나면 가방 패널
    local function runBatch()                       -- 지금 걸린 타이머만 돌린다(그 안에서 새로 건 것은 다음 차례)
        local q = C_Timer.queue
        C_Timer.queue = {}
        for _, fn in ipairs(q) do fn() end
    end
    ns.db.guide = {}
    panel:Hide()
    bag:Hide()
    fire("AUCTION_HOUSE_SHOW")
    runBatch()                                      -- 경매장 패널이 보임(안내는 조금 뒤에)
    bag:Show()                                      -- 그 사이에 가방을 엶
    runTimers()
    check("함께 보이면 먼저 보인 쪽(경매장 패널)만, 가방 패널은 기다림", showing("ah", 1) and G.queued == "bag",
        tostring(G.active and G.active.key) .. " " .. tostring(G.queued))
    for _ = 1, 3 do press(gf.nextBtn) end
    check("경매장 패널을 끝내면 바로는 안 뜨고", G.active == nil and ns.db.guide.ah == true)
    runTimers()
    check("조금 뒤 가방 패널 안내가 이어서 뜸", showing("bag", 1) and G.queued == nil)
    G.Stop(false)
    ns.db.guide = {}
    panel:Hide()
    bag:Hide()
    fire("AUCTION_HOUSE_SHOW")
    runTimers()
    bag:Show()
    check("안내가 떠 있을 때 가방 패널이 보이면 바로 기다림 줄에", showing("ah", 1) and G.queued == "bag")
    panel:Hide()
    runTimers()
    check("경매장을 닫으면 기다리던 가방 패널 안내가 뜸(경매장 패널 안내는 끝내지 않음)", showing("bag", 1)
        and ns.db.guide.ah == nil)
    -- [그만 보기]: 두 패널 다 끝내고 [?]로 다시 볼 수 있다고 알림
    press(gf.stopBtn)
    check("[그만 보기]: 두 패널의 안내를 모두 끝냄", G.active == nil and not gf:IsShown() and ns.db.guide.ah == true
        and ns.db.guide.bag == true and G.queued == nil and chatHas(L.GUIDE_STOPPED))

    -- 전투 중에는 띄우지 않는다
    ns.db.guide = {}
    bag:Hide()
    COMBAT = true
    fire("PLAYER_REGEN_DISABLED")
    bag:Show()
    runTimers()
    check("전투 중에는 안 뜨고 전투 뒤로 미룸", G.active == nil and G.queued == "bag" and not gf:IsShown())
    COMBAT = false
    fire("PLAYER_REGEN_ENABLED")
    runTimers()
    check("전투가 끝나면 뜸", showing("bag", 1))
    press(gf.nextBtn)
    COMBAT = true
    fire("PLAYER_REGEN_DISABLED")
    check("전투가 시작되면 숨김(안내는 그대로)", G.active ~= nil and G.active.step == 2 and not gf:IsShown()
        and not _G.DustFlipGuideRing:IsShown())
    COMBAT = false
    fire("PLAYER_REGEN_ENABLED")
    runTimers()
    check("전투가 끝나면 그 단계부터 다시", showing("bag", 2))

    -- 자리: 정한 쪽(왼쪽)에 화면이 모자라면 오른쪽. 화살표는 NPE 그림이 있으면 그것을.
    bag.left, bag.right, UIParent.left, UIParent.right = 10, 370, 0, 1365
    G.Paint()
    check("가방 패널을 화면 왼쪽 끝에 두면 말풍선은 오른쪽(화살표는 왼쪽을 가리킴)", besideOn("right", bag)
        and gf.side == "right" and gf.arrow.dir == "left" and rawget(gf.arrow, "texCoord")[1] == 1)
    bag.left, bag.right = 900, 1260
    local getAtlas = C_Texture.GetAtlasInfo
    C_Texture.GetAtlasInfo = function(name)
        if name == "NPE_ArrowRight" or name == "NPE_ArrowLeft" then return { width = 48, height = 48 } end
        return getAtlas(name)
    end
    G.Paint()
    check("자리가 있으면 왼쪽, 화살표는 NPE 그림", besideOn("left", bag) and gf.arrow.atlas == "NPE_ArrowRight")
    C_Texture.GetAtlasInfo = getAtlas
    bag.left, bag.right, UIParent.left, UIParent.right = nil, nil, nil, nil

    -- 다시 보기: /df guide(보이는 패널부터 바로), 설정 창 [안내 다시 보기](다음에 열 때)
    G.Stop(true)
    ns.db.guide.ah = true
    panel:Hide()
    fire("AUCTION_HOUSE_SHOW")
    runTimers()
    ns.RunCommand("안내")
    check("/df 안내: 끝낸 안내를 지우고 보이는 패널의 안내를 바로(경매장 패널 먼저, 가방 패널은 이어서)",
        showing("ah", 1) and G.queued == "bag" and next(ns.db.guide) == nil)
    panel:Hide()
    bag:Hide()
    runTimers()
    local lines = #DEFAULT_CHAT_FRAME.lines
    ns.RunCommand("guide")
    check("보이는 패널이 없으면 다음에 열 때 뜬다고 알림", G.active == nil
        and DEFAULT_CHAT_FRAME.lines[#DEFAULT_CHAT_FRAME.lines]:find(L.GUIDE_RESET_DONE, 1, true) ~= nil
        and #DEFAULT_CHAT_FRAME.lines == lines + 1)
    ns.db.guide = { ah = true, bag = true }
    check("설정 창 [안내 다시 보기]", ns.Options.guideBtn ~= nil and ns.Options.guideBtn.text == L.BTN_GUIDE_RESET)
    press(ns.Options.guideBtn)
    check("[안내 다시 보기]: 끝낸 안내를 지움", next(ns.db.guide) == nil and G.active == nil)

    -- 단계 글: 두 언어에 다 있고, 짧게(한국어 한 단계 90자 이하, 3줄 이하)
    local missing, long = {}, {}
    for _, key in ipairs(G.ORDER) do
        for _, st in ipairs(G.PANELS[key].steps) do
            for _, k in ipairs({ st.title, st.body }) do
                for loc, tbl in pairs(ns.LOCALES) do
                    if type(tbl[k]) ~= "string" or tbl[k] == "" then missing[#missing + 1] = loc .. "." .. k end
                end
            end
            local body, n, rows = ns.LOCALES.koKR[st.body] or "", 0, 1
            for _ in body:gmatch("[^\128-\191]") do n = n + 1 end
            for _ in body:gmatch("\n") do rows = rows + 1 end
            if n > 90 or rows > 3 then long[#long + 1] = st.body .. " " .. n .. "자 " .. rows .. "줄" end
        end
    end
    check("안내 단계 글은 두 언어에 다 있음", #missing == 0, table.concat(missing, ", "))
    check("안내 단계 글은 짧게(한국어 90자·3줄 이하)", #long == 0, table.concat(long, ", "))

    G.Stop(false)
    ns.db.guide, ns.db.autoScan, ns.db.panel.shown = savedGuide, savedAuto, savedShown
end

------------------------------------------------------------------ 17-8. 판매 창 낚시 매물 막기(v0.6.24)
-- 2026-12-15 밤: 시세 4.50g인 영원의 정수에 누군가 1.50g(67% 낮음)짜리를 올려 두었다(낚시 매물). 기본 [판매] 탭은 검색
-- 답이 오면 가격 칸을 가장 싼 매물 값으로 채운다. 올릴 가격이 스캔 최저가보다 기준(기본 50%) 이상 낮으면 판매 버튼을
-- 3초 덮어 막는다.
do
    local SG, P, L = ns.SellGuard, ns.Prices, ns.L
    local ahf = AuctionHouseFrame
    local key = ns.House.Key()
    local ID = 99001                                        -- 시험용 재료(다른 시험과 겹치지 않게)
    local t0 = time()
    for _, h in ipairs({ 22, 16, 10, 4 }) do                -- 최근 24시간 스캔 최저가 4.50g
        P.AddSample(key, ID, t0 - h * 3600, 45000, 45500, 46000, 500)
    end
    -- 블리자드 재료 판매 창 흉내(Blizzard_AuctionHouseCommoditiesSellFrame, live): 아이템을 넣으면 기본값을 넣고 검색을
    -- 보낸다(검색 중에는 올릴 수 없음). 답이 오면 가격 칸을 가장 싼 매물 값으로 채운다. 버튼 상태는 CanPostItem 을 따른다.
    local sf = CreateFrame("Frame", nil, ahf)
    local post = CreateFrame("Button", nil, sf)
    rawset(post, "frameLevel", 30)
    function post:SetEnabled(v) rawset(self, "disabled", not v) end
    local price, ready, posted = 0, false, {}
    sf.PriceInput = { GetAmount = function() return price end,
        SetAmount = function(_, v) price = v sf:UpdatePostState() end }
    sf.PostButton = post
    function sf:GetItem() return self.loc end
    function sf:GetUnitPrice() return self.PriceInput:GetAmount() end
    function sf:CanPostItem() return self.loc ~= nil and ready and price > 0 end
    function sf:UpdatePostButtonState() self.PostButton:SetEnabled(self:CanPostItem()) end
    function sf:UpdatePostState() self:UpdatePostButtonState() end
    function sf:SetItem(loc) self.loc, price, ready = loc, 5, false self:UpdatePostState() end
    function sf:PostItem() if self:CanPostItem() then posted[#posted + 1] = price end end
    post:SetScript("OnClick", function() sf:PostItem() end)
    local getID0 = C_Item.GetItemID
    C_Item.GetItemID = function(loc) return type(loc) == "table" and loc.itemID or nil end
    check("판매 창이 없으면(이 클라이언트 구조가 다르면) 붙지 않음", SG.Hook() == false and SG.overlay == nil)
    ahf.CommoditiesSellFrame = sf
    check("기본 경매장 재료 판매 창에 붙음", SG.Hook() == true and SG.Hook() == true and SG.overlay ~= nil)
    local o, w = SG.overlay, SG.watcher
    check("덮개는 판매 버튼의 자식, 버튼보다 위, 누름을 받음(아래 버튼으로 가지 않음)", o.parent == post
        and o:GetFrameLevel() == 35 and o:IsMouseEnabled() and not o:IsShown(), o:GetFrameLevel())
    check("시계는 판매 창의 자식(판매 창이 보일 때만 돎)", w ~= nil and w.parent == sf and w.scripts.OnUpdate ~= nil)
    check("기본: 켜짐, 기준 50%", SG.Enabled() and SG.DropPercent() == 50 and ns.db.sellGuard.drop == 50)
    local function tick() w.scripts.OnUpdate(w, 0.2) end
    local function rightClick(id) sf:SetItem({ itemID = id }) end      -- 가방에서 오른쪽 클릭
    local function answer(p) ready = true sf.PriceInput:SetAmount(p) end -- 검색 답: 가장 싼 매물 값
    local function press()                                  -- 덮개가 보이면 덮개가 누름을 받는다
        if o:IsShown() then return "held" end
        if post:IsEnabled() then post.scripts.OnClick(post) return "posted" end
        return "off"
    end
    check("스캔 최저가 = 이 경매장의 최근 24시간 중앙값", SG.Reference(ID) == 45000, SG.Reference(ID))
    rightClick(ID)
    check("검색 중(올릴 수 없음)에는 덮지 않음", not o:IsShown() and press() == "off")
    answer(15000)                                           -- 낚시 매물 1개가 가장 쌈(1.50g, 67% 낮음)
    check("올릴 가격이 기준(50%)보다 더 낮으면(67% 낮음) 버튼이 켜지는 그 순간 덮어 막음", o:IsShown()
        and press() == "held" and #posted == 0, o.text.text)
    check("덮개 글: 낚시 의심과 남은 초", o.text.text == string.format(L.BAIT_HOLD, 3), o.text.text)
    GameTooltip.lines = {}
    o.scripts.OnEnter(o)
    local tip = table.concat(GameTooltip.lines, "\n")
    check("마우스를 올리면 올릴 가격·스캔 최저가(골드)·낮은 정도·막는 시간·기준", GameTooltip.text == L.BAIT_TIP_TITLE
        and tip:find(string.format(L.BAIT_TIP_PRICE, "1.50g", "4.50g", 67), 1, true) ~= nil
        and tip:find(string.format(L.BAIT_TIP_HOLD, 3), 1, true) ~= nil
        and tip:find(string.format(L.BAIT_TIP_OPT, 50), 1, true) ~= nil, tip)
    o.scripts.OnLeave(o)
    advance(1.2)
    tick()
    check("남은 초가 줄어듦", o:IsShown() and o.text.text == string.format(L.BAIT_HOLD, 2), o.text.text)
    ready = false                                           -- 경매장이 다른 요청을 처리하는 중(DustFlip 스캔 등)
    sf:UpdatePostState()
    check("버튼이 꺼진 동안은 덮지 않음", not o:IsShown() and press() == "off")
    ready = true
    sf:UpdatePostState()
    check("다시 켜지면 세던 시간을 이어서 막음(처음부터 다시 세지 않음)", o:IsShown()
        and o.text.text == string.format(L.BAIT_HOLD, 2), o.text.text)
    advance(2)
    tick()
    check("3초가 지나면 풀려 그대로 올릴 수 있음(막는 것은 잠깐)", not o:IsShown() and press() == "posted"
        and posted[1] == 15000)
    ready = false
    sf:UpdatePostState()
    ready = true
    sf:UpdatePostState()
    check("시간이 지난 뒤 같은 아이템·값이면 버튼이 꺼졌다 켜져도 다시 막지 않음", not o:IsShown())
    rightClick(ID)
    answer(15000)
    check("다음 묶음(같은 낚시 매물 값)도 다시 3초 막음", o:IsShown() and press() == "held"
        and o.text.text == string.format(L.BAIT_HOLD, 3), o.text.text)
    sf.PriceInput:SetAmount(44000)                          -- 가격을 고침
    check("가격을 고치면 바로 풀림", not o:IsShown() and press() == "posted" and posted[#posted] == 44000)
    rightClick(ID)
    ready, price = true, 15000                              -- 끼어든 함수를 거치지 않고 버튼이 켜짐(다른 길)
    post:SetEnabled(true)
    tick()
    check("다른 길로 버튼이 켜져도 시계가 덮음", o:IsShown() and press() == "held")
    rightClick(ID)
    answer(43000)                                           -- 낚시 매물이 없음(평소 최저가)
    check("평소 값이면 덮지 않음(그대로 바로 올림)", not o:IsShown() and press() == "posted"
        and posted[#posted] == 43000)
    rightClick(ID)
    answer(31500)                                           -- 시세가 30% 내림(싸게 팔려는 단순 하락)
    check("단순 하락(30% 낮음)은 막지 않음", not o:IsShown() and press() == "posted")
    rightClick(ID)
    answer(22501)
    check("기준 50%: 2.2501g(49.998% 낮음)는 막지 않음", not o:IsShown())
    sf.PriceInput:SetAmount(22500)
    check("…2.2500g(50% 낮음)부터 막음", o:IsShown())
    SG.SetDropPercent(60)
    check("기준을 60%로 올리면 바로 풀림", not o:IsShown() and SG.DropPercent() == 60 and ns.db.sellGuard.drop == 60)
    sf.PriceInput:SetAmount(18000)
    check("…60%면 1.8000g(60% 낮음)부터 막음", o:IsShown())
    SG.SetDropPercent(5)
    local floor = SG.DropPercent()
    SG.SetDropPercent(95)
    check("기준은 10~90%로 자름", floor == 10 and SG.DropPercent() == 90, floor .. " " .. SG.DropPercent())
    SG.SetDropPercent(50)
    SG.SetEnabled(false)
    check("끄면 막던 것도 바로 풀림(저장)", not o:IsShown() and ns.db.sellGuard.enabled == false)
    rightClick(ID)
    answer(15000)
    check("끄면 낚시 값이어도 막지 않음", not o:IsShown() and press() == "posted")
    SG.SetEnabled(true)
    check("다시 켜면 지금 값도 바로 막음", o:IsShown() and press() == "held")
    -- 마지막 스캔이 낚시 매물 값을 최저가로 잡았어도 24시간 중앙값이라 흔들리지 않음
    P.AddSample(key, ID, time() - 60, 15000, 45500, 46000, 501)
    check("마지막 스캔이 낚시 매물 값이어도 스캔 최저가는 그대로", SG.Reference(ID) == 45000, SG.Reference(ID))
    -- 며칠 쉬었다 옴: 하루보다 오래된 스캔(5000)은 빼고 그 뒤 스캔(2400)으로만 본다
    for _, hr in ipairs({ 50, 44, 38, 32 }) do P.AddSample(key, 99003, t0 - hr * 3600, 5000, 5000, 5000, 500) end
    P.AddSample(key, 99003, t0 - 2 * 3600, 2400, 2400, 2400, 500)
    check("하루보다 오래된 스캔은 기준에서 뺌(며칠 쉬었다 와도 지난 시세로 막지 않음)", SG.Reference(99003) == 2400,
        SG.Reference(99003))
    rightClick(99003)
    answer(2300)
    check("…그 시세로 올리면 막지 않음", not o:IsShown() and press() == "posted")
    for _, hr in ipairs({ 30, 26 }) do P.AddSample(key, 99004, t0 - hr * 3600, 5000, 5000, 5000, 500) end
    rightClick(99004)
    answer(1000)
    check("하루 안에 스캔이 없으면 막지 않음", SG.Reference(99004) == nil and not o:IsShown() and press() == "posted")
    rightClick(99002)
    answer(1)
    check("스캔한 적 없는 아이템은 보지 않음", SG.Reference(99002) == nil and not o:IsShown() and press() == "posted")
    rightClick(ID)
    sf.shown = false                                        -- 다른 탭(판매 창이 안 보임)
    answer(15000)
    check("판매 창이 안 보이면 덮지 않음", not o:IsShown())
    sf.shown = true

    -- 설정 창 맨 위(왼쪽 열 첫 칸, 새 설정은 위에): 재료 판매 · 낚시 매물 막기 칸 · 기준 [-] 50% [+]
    local OP = ns.Options
    local col = OP.panel.dfCols[1]
    OP.baitCheck:Sync()
    OP.baitDrop:Sync()
    check("설정 창 맨 위: 재료 판매 · 낚시 매물 막기 칸(켜짐) · 기준 50%, 그 아래 시세와 기대값",
        col[1].text.text == L.OPT_SEC_SELL and col[2].region == OP.baitCheck and col[3].region == OP.baitDrop
        and col[4].text.text == L.OPT_SEC_PRICES and OP.baitCheck:GetChecked() == true
        and OP.baitDrop.value.text == "50%" and OP.baitDrop.label.text == L.OPT_BAIT_DROP, OP.baitDrop.value.text)
    OP.baitDrop.plus.scripts.OnClick(OP.baitDrop.plus)
    check("[+] 한 번에 5%", SG.DropPercent() == 55 and ns.db.sellGuard.drop == 55 and OP.baitDrop.value.text == "55%")
    local shift0 = MOD.shift
    MOD.shift = true
    OP.baitDrop.minus.scripts.OnClick(OP.baitDrop.minus)
    MOD.shift = shift0
    check("Shift+[-]도 5%(크게 바꾸던 Shift 는 뺌, 2026-12-16)", SG.DropPercent() == 50
        and OP.baitDrop.value.text == "50%", OP.baitDrop.value.text)
    OP.baitDrop.scripts.OnMouseWheel(OP.baitDrop, -1)
    check("휠도 됨", SG.DropPercent() == 45)
    OP.baitDrop.scripts.OnMouseWheel(OP.baitDrop, 1)
    GameTooltip.lines, GameTooltip.text = {}, nil
    OP.baitCheck.scripts.OnEnter(OP.baitCheck)
    check("설정 창 칸 툴팁도 지금 기준으로(재료 고르기 창과 같은 글)", GameTooltip.text == L.OPT_BAIT
        and table.concat(GameTooltip.lines, "\n") == string.format(L.OPT_BAIT_TIP_FMT, 50), GameTooltip.lines[1])
    OP.baitCheck:SetChecked(false)                          -- 게임은 누르면 칸이 먼저 바뀐다
    OP.baitCheck.scripts.OnClick(OP.baitCheck)
    check("칸을 끄면 꺼짐(저장)", not SG.Enabled() and ns.db.sellGuard.enabled == false)
    OP.baitCheck:SetChecked(true)
    OP.baitCheck.scripts.OnClick(OP.baitCheck)
    check("칸을 켜면 켜짐", SG.Enabled() and ns.db.sellGuard.enabled == true)

    ns.db.sellGuard = { enabled = true, drop = 50 }
    sf.loc = nil
    o:Hide()
    ahf.CommoditiesSellFrame = nil
    C_Item.GetItemID = getID0
    for _, name in ipairs({ "priceHist", "priceDay", "priceHour" }) do
        local b = rawget(ns.db, name)
        if type(b) == "table" and type(b[key]) == "table" then
            for _, id in ipairs({ ID, 99003, 99004 }) do b[key][id] = nil end
        end
    end
end

------------------------------------------------------------------ 18. 언어 파일
local function readAll(path)
    local f = assert(io.open(path, "rb"))
    local text = f:read("*a")
    f:close()
    return text
end
local used = {}
for line in io.lines(ADDON_DIR .. "DustFlip.toc") do
    local file = line:match("^([%w\\/_]+%.lua)%s*$")
    if file and not file:find("^Locales") then
        local text = readAll(ADDON_DIR .. file:gsub("\\", "/"))
        for k in text:gmatch("L%.([%u%d_]+)") do used[k] = true end
    end
end
for _, k in ipairs({ "FILL_BOUNDONLY", "QUALITY_2", "QUALITY_3", "QUALITY_4", "WHY_PROTECTED", "WHY_NODIS",
    "WHY_CLASS", "WHY_QUALITY", "WHY_EQUIPSET" }) do
    used[k] = true
end
local en, ko = ns.LOCALES.enUS, ns.LOCALES.koKR
local missEn, missKo, extra, badFmt = {}, {}, {}, {}
for k in pairs(used) do
    if en[k] == nil then missEn[#missEn + 1] = k end
    if ko[k] == nil then missKo[#missKo + 1] = k end
end
for k in pairs(ko) do if en[k] == nil then extra[#extra + 1] = k end end
local function specs(text)
    local out = {}
    for spec in text:gmatch("%%[%-%d%.]*([%a%%])") do
        if spec ~= "%" then out[#out + 1] = spec end
    end
    return table.concat(out)
end
for k, v in pairs(en) do
    if type(v) == "string" and type(ko[k]) == "string" and specs(v) ~= specs(ko[k]) then badFmt[#badFmt + 1] = k end
end
table.sort(missEn) table.sort(missKo) table.sort(extra) table.sort(badFmt)
check("enUS 에 빠진 키 없음", #missEn == 0, table.concat(missEn, ", "))
check("koKR 에 빠진 키 없음", #missKo == 0, table.concat(missKo, ", "))
check("koKR 에만 있는 키 없음", #extra == 0, table.concat(extra, ", "))
check("형식 문자열의 자리 수·종류가 같음", #badFmt == 0, table.concat(badFmt, ", "))
do
    -- 화면 글에 '견주다' 꼴의 말(견줌·견준·견주·견줄)을 쓰지 않는다(2026-12-14 "견줌이라는 단어 쓰지말고").
    local stiff = {}
    local function scan(k, v)
        if type(v) == "table" then
            for _, x in pairs(v) do scan(k, x) end
        elseif type(v) == "string" then
            for _, w in ipairs({ "견줌", "견준", "견주", "견줄" }) do
                if v:find(w, 1, true) then stiff[#stiff + 1] = k end
            end
        end
    end
    for k, v in pairs(ko) do scan(k, v) end
    table.sort(stiff)
    check("koKR 화면 글에 '견줌·견준' 같은 말 없음", #stiff == 0, table.concat(stiff, ", "))
end
do
    -- v0.6.17: 모든 언어 파일이 enUS 와 같은 키·종류·줄 수·형식 문자열을 쓰고, {이름}은 아는 것({salv}·{nexus})만.
    -- 자리 번호(%1$s)는 와우의 Lua 5.1 에 없다.
    local probs, locs = {}, {}
    local function add(loc, what, k) probs[#probs + 1] = loc .. " " .. what .. ": " .. k end
    for loc in pairs(ns.LOCALES) do locs[#locs + 1] = loc end
    table.sort(locs)
    for _, loc in ipairs(locs) do
        local t = ns.LOCALES[loc]
        for k, v in pairs(en) do
            local x = t[k]
            if x == nil then
                add(loc, "빠짐", k)
            elseif type(x) ~= type(v) then
                add(loc, "종류", k)
            elseif type(v) == "table" and #x ~= #v then
                add(loc, "줄 수", k)
            elseif type(v) == "string" and specs(v) ~= specs(x) then
                add(loc, "형식", k)
            end
        end
        for k, v in pairs(t) do
            if en[k] == nil then add(loc, "남는 키", k) end
            for _, s in ipairs(type(v) == "table" and v or { v }) do
                if type(s) == "string" then
                    if s:find("%%%d+%$") then add(loc, "자리 번호", k) end
                    for name in s:gmatch("{(%w+)}") do
                        if name ~= "salv" and name ~= "nexus" then add(loc, "{" .. name .. "}", k) end
                    end
                end
            end
        end
    end
    check("모든 언어 파일(" .. table.concat(locs, " ") .. "): 키·종류·줄 수·형식이 enUS 와 같음", #probs == 0,
        table.concat(probs, "; "))
end

------------------------------------------------------------------ 19. 언어 고르기·글자 점검(v0.6.17)
do
    local O, LC = ns.Options, ns.LayoutCheck
    local L = ns.L
    check("처음엔 자동: 클라이언트 언어(테스트는 koKR)", ns.db.lang == nil and ns.language == "koKR"
        and ns.clientLanguage == "koKR")
    check("언어 이름: 클라이언트 언어는 그대로, 라틴 글자가 아닌 다른 언어는 영어 이름도",
        ns.LanguageName("koKR") == "한국어" and ns.LanguageName("ruRU") == "Русский (Russian)"
        and ns.LanguageName("deDE") == "Deutsch")
    check("/df lang 인자: 짧은 이름·코드·자동, 모르는 값은 nil", ns.ParseLanguage("auto") == "auto"
        and ns.ParseLanguage("자동") == "auto" and ns.ParseLanguage("EN") == "enUS" and ns.ParseLanguage("enGB") == "enUS"
        and ns.ParseLanguage("koKR") == "koKR" and ns.ParseLanguage("xx") == nil and ns.ParseLanguage("") == nil)

    -- {salv}: 게임 이름을 아직 모르면 언어 파일의 이름, 게임 정보가 오면 게임 이름(클라이언트 언어일 때)
    check("{salv} → 언어 파일의 이름(게임 정보 없음)", L.GUIDE_SALV_TITLE == ns.LOCALES.koKR.SALV_NAME
        and L.SALV_NONE:find("{", 1, true) == nil and L.HELP_START[2]:find("{", 1, true) == nil, L.GUIDE_SALV_TITLE)
    ITEMS[279985] = { "비전 수거기(게임)", 1, 1, 15, 0, "", 0 }
    fire("GET_ITEM_INFO_RECEIVED", 279985, true)
    check("{salv} → 게임 정보가 오면 게임 이름", L.GUIDE_SALV_TITLE == "비전 수거기(게임)", L.GUIDE_SALV_TITLE)

    -- 설정 창 오른쪽 위 [언어] → 목록(자동 + 언어 파일이 있는 언어) → 고르면 저장하고 다시 불러오기를 묻는다
    O.Create()
    local btn = O.langBtn
    check("설정 창 [언어] 버튼: 못 읽는 언어로 바꿔도 찾게 영어 낱말도", btn ~= nil
        and btn.text == "언어 / Language: 자동 (한국어)", btn and btn.text)
    btn.scripts.OnClick(btn)
    local menu, rows, files = _G.DustFlipLangMenu, {}, 0
    for _ in pairs(ns.LOCALES) do files = files + 1 end
    for _, r in ipairs(menu and menu.rows or {}) do
        if r:IsShown() then rows[#rows + 1] = r end
    end
    check("목록: 자동 + 언어 파일이 있는 언어, 설정 창 위에", menu ~= nil and menu:IsShown() and #rows == files + 1
        and rows[1].code == false and rows[1].text.text == "자동 (한국어)" and menu:GetFrameStrata() == "FULLSCREEN_DIALOG",
        #rows .. " " .. tostring(rows[1] and rows[1].text.text))
    local enRow
    for _, r in ipairs(rows) do
        if r.code == "enUS" then enRow = r end
    end
    POPUP = nil
    DEFAULT_CHAT_FRAME.lines = {}
    enRow.scripts.OnClick(enRow)
    check("영어를 고르면: 저장, 목록 닫힘, 다시 불러오기를 지금 언어로 물음", ns.db.lang == "enUS" and not menu:IsShown()
        and POPUP ~= nil and POPUP.which == "DUSTFLIP_RELOAD" and POPUP.text == "언어: English\nUI를 다시 불러와 적용할까요?"
        and StaticPopupDialogs.DUSTFLIP_RELOAD.button1 == "UI 다시 불러오기"
        and chatHas("언어: English · /reload 하면 적용") and btn.text == "언어 / Language: English", POPUP and POPUP.text)
    check("다시 불러오기 전에는 글이 그대로(이미 만든 창과 섞이지 않게)", ns.language == "koKR" and L.OPT_LANG == "언어")
    local reloaded = false
    ReloadUI = function() reloaded = true end
    acceptPopup()
    check("[UI 다시 불러오기] → ReloadUI", reloaded)
    ReloadUI = nil
    ns.SetLanguage(ns.db.lang)                       -- 다시 불러온 셈(ADDON_LOADED)
    check("다시 불러오면 영어, {salv}는 영어 이름(게임 이름은 클라이언트 언어라 쓰지 않음)", ns.language == "enUS"
        and L.OPT_LANG == "Language" and L.GUIDE_SALV_TITLE == ns.LOCALES.enUS.SALV_NAME
        and O.LangButtonText() == "Language: English", L.GUIDE_SALV_TITLE)
    ITEM_QUALITY3_DESC = "희귀(게임)"
    check("등급 이름: 게임 언어와 다르면 언어 파일 이름(영어 설정 창에 한국어 등급이 섞이지 않게)",
        ns.QualityName(3) == ns.LOCALES.enUS.QUALITY_3 and ns.QualityName(4) == ns.LOCALES.enUS.QUALITY_4,
        ns.QualityName(3))
    ITEM_QUALITY3_DESC = nil
    POPUP = nil
    ns.RunCommand("lang auto")
    check("/df lang auto: 자동으로 되돌리고 물음(지금 언어인 영어로)", ns.db.lang == nil and POPUP ~= nil
        and POPUP.text == "Language: Auto (한국어)\nReload the UI to apply?", POPUP and POPUP.text)
    ns.SetLanguage(nil)
    POPUP = nil
    DEFAULT_CHAT_FRAME.lines = {}
    ns.RunCommand("언어 ko")
    check("/df 언어 ko: 지금 언어와 같으면 묻지 않고 알림만", ns.db.lang == "koKR" and POPUP == nil and chatHas("언어: 한국어"))
    ns.RunCommand("lang")
    check("/df lang: 지금 언어와 고를 수 있는 값", chatHas("언어: 한국어 · /df lang auto|en|"))
    ns.db.lang = nil
    ITEMS[279985] = nil

    -- 설정 창 두 열(v0.6.17): 창 폭을 반씩 나누고, 체크 칸 글은 자기 열 폭 안에서 감기며 감긴 만큼 다음 줄이 내려간다.
    -- 0.6.16 은 오른쪽 열을 x = 320 에 두고 글 폭을 두지 않아 영어 글이 오른쪽 열을 덮었다.
    do
        local p = O.panel
        local function lastPoint(r)
            local pts = rawget(r, "points")
            return pts and pts[#pts]
        end
        local leftCol, rightCol = p.dfCols[1], p.dfCols[2]
        local wrapped, nextRow, q = leftCol[2], leftCol[3], nil      -- 맨 위 재료 판매(v0.6.24): 낚시 막기 칸, 기준 줄
        for _, it in ipairs(leftCol) do q = q or it.quality end
        local widths = {}
        rawset(p, "GetWidth", function() return 660 end)
        rawset(wrapped.text, "SetWidth", function(_, w) widths[#widths + 1] = w end)
        rawset(wrapped.text, "GetStringHeight", function() return 24 end)     -- 두 줄로 감긴 셈
        O.Layout(p)
        local colW = math.floor((660 - 2 * O.PAD - O.GAP) / 2)
        local r1, w1, n1 = lastPoint(rightCol[1].region), lastPoint(wrapped.region), lastPoint(nextRow.region)
        check("설정 창: 오른쪽 열은 창 폭의 반 + 틈에서, 체크 칸 글은 열 폭 안에서 감기고 다음 줄은 감긴 만큼 아래로",
            r1 and r1[2] == O.PAD + colW + O.GAP and w1 and n1 and w1[3] - n1[3] == O.CHECK_TEXT_Y + 24 + 9
            and widths[#widths] == colW - 4 - O.CHECK_W,
            tostring(r1 and r1[2]) .. " " .. tostring(w1 and n1 and w1[3] - n1[3]) .. " " .. tostring(widths[#widths]))
        local oneRow = lastPoint(q.checks[1])
        rawset(q.label, "GetStringWidth", function() return 200 end)
        for _, c in ipairs(q.checks) do rawset(c.label, "GetStringWidth", function() return 60 end) end
        O.Layout(p)
        local wrappedRow = lastPoint(q.checks[1])
        check("설정 창: 등급 칸 셋이 열 폭에 안 들어갈 때만 다음 줄로", oneRow and oneRow[1] == "LEFT"
            and wrappedRow and wrappedRow[1] == "TOPLEFT", tostring(oneRow and oneRow[1]))
        rawset(p, "GetWidth", nil)
        rawset(wrapped.text, "SetWidth", nil)
        rawset(wrapped.text, "GetStringHeight", nil)
        rawset(q.label, "GetStringWidth", nil)
        for _, c in ipairs(q.checks) do rawset(c.label, "GetStringWidth", nil) end
        O.Layout(p)
    end

    -- /df layout: 보이는 DustFlip 창이 없으면 그렇다고
    DEFAULT_CHAT_FRAME.lines = {}
    ns.RunCommand("layout")
    check("/df layout: 열린 창이 없으면 알림", chatHas(L.LAYOUT_NONE))
    check("채팅에 보일 글: 코드를 빼고 UTF-8 글자 중간에서 자르지 않음", LC.Short("|cffffd100가나다라마바사|r", 10) == "가나다..."
        and LC.Short("abc", 10) == "abc")
    -- 가짜 창: 잘린 글, 일부러 자르는 글(아이템 이름), 창 밖 글, 멀쩡한 글, 넘친 버튼 글
    local function text(t)
        local fs = { dfMayCut = t.mayCut }
        fs.GetObjectType = function() return "FontString" end
        fs.IsVisible = function() return true end
        fs.GetText = function() return t.text end
        fs.GetStringWidth = function() return t.sw end
        fs.GetUnboundedStringWidth = function() return t.sw end
        fs.GetLeft = function() return t.l end
        fs.GetRight = function() return t.r end
        fs.IsTruncated = function() return t.cut == true end
        fs.GetJustifyH = function() return t.j or "LEFT" end
        fs.GetParent = function() return t.parent end
        return fs
    end
    local knob = { GetObjectType = function() return "Button" end, IsVisible = function() return true end,
        GetWidth = function() return 60 end }
    local knobText = text({ text = "Langer Knopf", sw = 70, l = 95, r = 165, j = "CENTER", parent = knob })
    knob.GetFontString = function() return knobText end
    knob.GetRegions = function() return knobText end
    local win = { IsVisible = function() return true end, GetLeft = function() return 0 end,
        GetRight = function() return 600 end }
    local cut = text({ text = "|cffffd100잘린 글자|r", sw = 300, l = 10, r = 210, cut = true })
    local name = text({ text = "일부러 자르는 이름", sw = 300, l = 10, r = 110, cut = true, mayCut = true })
    local out = text({ text = "창 밖 글", sw = 80, l = 560, r = 600 })
    local fine = text({ text = "멀쩡한 글", sw = 50, l = 10, r = 110 })
    win.GetRegions = function() return cut, name, out, fine end
    win.GetChildren = function() return knob end
    local roots = LC.ROOTS
    LC.ROOTS = { "DustFlipTestWindow" }
    DustFlipTestWindow = win
    DEFAULT_CHAT_FRAME.lines = {}
    ns.RunCommand("글자")
    check("/df 글자: 잘림·창 밖·넘침을 알림(일부러 자르는 칸과 멀쩡한 글은 빼고)", chatHas("글자 점검: 창 1개 · 문제 3개")
        and chatHas('TestWindow · 잘림: "잘린 글자" 300 > 200 px') and chatHas('TestWindow · 창 밖: "창 밖 글" 640 > 600 px')
        and chatHas('TestWindow · 넘침: "Langer Knopf" 70 > 52 px'), table.concat(DEFAULT_CHAT_FRAME.lines, " / "))
    -- 겹침: 같은 창의 두 글이 가로·세로 모두 2px 넘게 같은 자리에 그려지면(왼쪽 열 글이 오른쪽 열 글을 덮음)
    local function boxText(t)
        local fs = text(t)
        fs.GetTop = function() return t.top end
        fs.GetBottom = function() return t.bottom end
        return fs
    end
    local long = boxText({ text = "Auto-scan on open", sw = 330, l = 20, r = 300, top = -70, bottom = -82 })
    local rightText = boxText({ text = "Alt+click", sw = 180, l = 340, r = 520, top = -70, bottom = -82 })
    local below = boxText({ text = "Next row", sw = 100, l = 20, r = 120, top = -96, bottom = -108 })
    win.GetRegions = function() return long, rightText, below end
    win.GetChildren = function() end
    DEFAULT_CHAT_FRAME.lines = {}
    ns.RunCommand("layout")
    check("/df layout: 같은 창에서 겹친 글을 알림(겹치지 않은 줄은 빼고)", chatHas("글자 점검: 창 1개 · 문제 1개")
        and chatHas('TestWindow · 겹침: "Auto-scan on open" / "Alt+click" 10 px'),
        table.concat(DEFAULT_CHAT_FRAME.lines, " / "))
    win.GetRegions = function() return below end
    DEFAULT_CHAT_FRAME.lines = {}
    ns.RunCommand("layout")
    check("/df layout: 문제가 없으면 한 줄", chatHas("글자 점검: 창 1개 · 문제 없음"), table.concat(DEFAULT_CHAT_FRAME.lines, " / "))
    ns.RunCommand("layout long")
    local longGold, longSum = ns.Gold(12345), ns.GoldSum(5000000)
    runTimers()
    check("/df layout long: 점검하는 동안만 골드를 네 자리 꼴로", longGold == "9999.50g" and longSum == "9999g"
        and ns.Gold(12345) == "1.23g" and ns.layoutLong == nil and chatHas(L.LAYOUT_LONG), longGold .. " " .. longSum)
    LC.ROOTS = roots
    DustFlipTestWindow = nil
end

print(string.format("%d passed, %d failed", passed, failed))
if failed > 0 then os.exit(1) end
