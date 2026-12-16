-- DustFlip: 분해 큐.
--
-- 분해할 아이템을 순서대로 담아 두는 목록(캐릭터별 저장). 가방 칸이 아니라 아이템 고유 식별자(GUID)로 기억해서
-- 가방을 정리해도 같은 물건을 가리킨다. 분해 버튼은 언제나 큐의 맨 앞 아이템만 겨눈다(UI/DEFrame.lua).
-- 분해가 끝나면(UNIT_SPELLCAST_SUCCEEDED) 그 아이템을 큐에서 빼고, 버튼은 다음 아이템을 겨눈다.
-- 버튼 한 번에 분해 한 번: 블리자드가 허용하는 최대치다. 자동 반복·타이머 분해는 하지 않는다.
--
-- 게임이 분해를 거부하면(UI_ERROR_MESSAGE) 이유에 따라 처리한다.
--   분해 불가 아이템  → 큐에서 빼고 learnedNoDE 에 기억해 다시는 넣지 않는다
--   마법부여 숙련도 부족 → 큐에서 빼고 이번 접속 동안 [가방에서 채우기]에서 건너뛴다
--   가방 가득 참      → 알리기만 한다(아이템은 큐에 남음)
-- 착용 중인 아이템은 어떤 경우에도 분해하지 않는다: 큐에 넣지 않고(Disenchant.Check), 큐에 있던 아이템을 착용하면
-- 큐에서 뺀다(PLAYER_EQUIPMENT_CHANGED). 큐는 가방 칸만 읽고, [분해] 버튼도 겨누기 전에 다시 본다(UI/DEFrame.lua).
local _, ns = ...
local L = ns.L
local Data = ns.Data

local DQ = { doomed = {}, skillSkip = {}, lastClick = nil, ready = false }
ns.DEQueue = DQ

DQ.DOOM_SECONDS = 10   -- 분해가 끝난 아이템은 전리품을 챙길 때까지 가방에 남는다. 그동안 다시 겨누지 않는다
DQ.CLICK_WINDOW = 15   -- 버튼을 누르고 이 시간 안에 끝난 분해는 그 버튼이 겨눈 아이템으로 본다
DQ.ERROR_WINDOW = 3    -- 버튼을 누르고 이 시간 안에 뜬 오류는 그 아이템 때문으로 본다

function DQ.List() return ns.char.queue end
function DQ.Count() return #ns.char.queue end
function DQ.Changed(what) ns.Fire("DF_QUEUE", what) end

------------------------------------------------------------------ 가방 색인
-- 가방 전체를 한 번 읽어 GUID → 칸 정보로 묶어 둔다. 가방이 바뀌면 다시 읽는다.
local index, dirty = {}, true

function DQ.Invalidate() dirty = true end

--- @return table [guid] = { guid, bag, slot, id, link, locked, quality, bound, count }
function DQ.Index()
    if not dirty then return index end
    local idx = {}
    ns.EachBagSlot(function(bag, slot)
        local c = C_Container.GetContainerItemInfo(bag, slot)
        if c and c.itemID then
            local guid = ns.SlotGUID(bag, slot)
            if guid then
                idx[guid] = { guid = guid, bag = bag, slot = slot, id = c.itemID, link = c.hyperlink,
                    locked = c.isLocked and true or false, quality = c.quality,
                    bound = c.isBound and true or false, count = c.stackCount or 1 }
            end
        end
    end)
    index, dirty = idx, false
    if ns.Bought then ns.Bought.Note(idx) end    -- 새로 들어온 아이템(산 뒤에 들어왔는지, 우편함에서 꺼낸 낙찰품)
    return index
end

------------------------------------------------------------------ 목록 다루기
function DQ.Pos(guid)
    if not guid then return nil end
    for i, e in ipairs(DQ.List()) do
        if e.guid == guid then return i end
    end
    return nil
end

local function doomed(guid)
    local t = DQ.doomed[guid]
    if t and GetTime() - t < DQ.DOOM_SECONDS then return true end
    DQ.doomed[guid] = nil
    return false
end

local WHY = { protected = "WHY_PROTECTED", nodis = "WHY_NODIS", class = "WHY_CLASS",
    quality = "WHY_QUALITY", equipset = "WHY_EQUIPSET", equipped = "WHY_EQUIPPED" }

--- 가방 칸의 아이템을 큐 끝에 넣는다. quiet 가 아니면 넣을 수 없는 이유를 채팅창에 알린다.
--- @return boolean ok, string|nil why
function DQ.Add(bag, slot, quiet)
    local ok, why, info = ns.Disenchant.Check(bag, slot)
    if not ok then
        if not quiet and info and WHY[why] then
            ns.Print(string.format(L.Q_REFUSED_FMT, info.link or ns.ColoredName(info.itemID), L[WHY[why]]))
        end
        return false, why
    end
    local guid = ns.SlotGUID(bag, slot)
    if not guid then return false, "empty" end
    if DQ.Pos(guid) then return false, "dup" end
    if doomed(guid) then return false, "doomed" end
    local q = DQ.List()
    q[#q + 1] = { guid = guid, id = info.itemID, link = info.link }
    DQ.Changed("add")
    return true
end

function DQ.Remove(guid)
    local pos = DQ.Pos(guid)
    if not pos then return false end
    table.remove(DQ.List(), pos)
    DQ.Changed("remove")
    return true
end

--- 큐에 있으면 빼고, 없으면 넣는다. @return true(넣음) | false(뺌) | nil(넣지 못함)
function DQ.Toggle(bag, slot)
    local guid = ns.SlotGUID(bag, slot)
    if not guid then return nil end
    if DQ.Pos(guid) then DQ.Remove(guid) return false end
    return DQ.Add(bag, slot) and true or nil
end

--- 이 아이템을 다음 차례로.
function DQ.MoveToFront(guid)
    local pos = DQ.Pos(guid)
    if not pos or pos == 1 then return end
    local q = DQ.List()
    table.insert(q, 1, table.remove(q, pos))
    DQ.Changed("order")
end

--- 지금 차례인 아이템을 맨 뒤로 미룬다.
function DQ.Skip()
    local _, _, pos = DQ.Next()
    if not pos or DQ.Count() < 2 then return end
    local q = DQ.List()
    local e = table.remove(q, pos)    -- 먼저 뺀다: q[#q + 1] = table.remove(...) 는 칸 번호를 빼기 전에 정해 구멍이 난다
    q[#q + 1] = e
    DQ.Changed("order")
end

function DQ.Clear()
    if DQ.Count() == 0 then return end
    ns.char.queue = {}
    DQ.Changed("clear")
end

--- 이 아이템 ID 를 큐에서 모두 뺀다(금지 목록에 넣었을 때).
function DQ.RemoveItemID(itemID)
    local q, kept = DQ.List(), {}
    for _, e in ipairs(q) do
        if e.id ~= itemID then kept[#kept + 1] = e end
    end
    if #kept ~= #q then
        ns.char.queue = kept
        DQ.Changed("remove")
    end
end

--- 조건(등급·템렙·귀속)에 맞는 가방 아이템을 모두 큐에 넣는다. @return 넣은 개수
function DQ.Fill()
    local q, added = DQ.List(), 0
    for _, info in ipairs(ns.Disenchant.Candidates()) do
        local guid = ns.SlotGUID(info.bag, info.slot)
        if guid and not DQ.Pos(guid) and not doomed(guid) then
            q[#q + 1] = { guid = guid, id = info.itemID, link = info.link }
            added = added + 1
        end
    end
    if added > 0 then DQ.Changed("add") end
    return added
end

--- 다음에 분해할 아이템: 가방에 있고, 잠겨 있지 않고, 금지 목록에 없고, 착용 중이 아닌 첫 아이템.
--- @return table|nil entry, table|nil at(가방 칸 정보), number|nil pos
function DQ.Next()
    local idx = DQ.Index()
    for i, e in ipairs(DQ.List()) do
        local at = idx[e.guid]
        if at and not at.locked and not doomed(e.guid) and not ns.Protect.Is(e.id) and not ns.IsEquipped(e.guid) then
            return e, at, i
        end
    end
    return nil
end

--- 착용 중인 아이템을 큐에서 빼고 알린다(큐에 있던 아이템을 착용했을 때). @return 뺀 개수
function DQ.DropEquipped()
    local q, kept, dropped = DQ.List(), {}, {}
    for _, e in ipairs(q) do
        if ns.IsEquipped(e.guid) then dropped[#dropped + 1] = e else kept[#kept + 1] = e end
    end
    if #dropped == 0 then return 0 end
    ns.char.queue = kept
    for _, e in ipairs(dropped) do ns.Print(string.format(L.Q_EQUIPPED_FMT, e.link or ns.ColoredName(e.id))) end
    DQ.Invalidate()
    DQ.Changed("remove")
    return #dropped
end

--- 화면용 목록: { pos, guid, id, link, bag, slot, missing(가방에 없음), locked }
function DQ.Entries()
    local idx, out = DQ.Index(), {}
    for i, e in ipairs(DQ.List()) do
        local at = idx[e.guid]
        out[#out + 1] = { pos = i, guid = e.guid, id = e.id, link = (at and at.link) or e.link,
            bag = at and at.bag, slot = at and at.slot, missing = at == nil, locked = at and at.locked }
    end
    return out
end

--- 가방에 없는 아이템(팔았거나 은행에 넣음)과 금지 목록의 아이템을 큐에서 뺀다.
--- 접속 직후 가방을 아직 못 읽었을 때 큐를 지우지 않도록, 가방이 준비된 뒤에만 한다.
function DQ.Prune()
    if not DQ.ready then return end
    local idx = DQ.Index()
    if next(idx) == nil then return end
    local q, kept = DQ.List(), {}
    for _, e in ipairs(q) do
        if idx[e.guid] and not ns.Protect.Is(e.id) then kept[#kept + 1] = e end
    end
    if #kept ~= #q then
        ns.char.queue = kept
        DQ.Changed("prune")
    end
end

------------------------------------------------------------------ 분해 결과
--- 분해 버튼이 아이템을 겨눈 채 눌렸다(UI/DEFrame.lua 의 PostClick).
function DQ.OnClicked(aimed)
    DQ.lastClick = { guid = aimed.guid, id = aimed.id, link = aimed.link, at = GetTime() }
end

--- 마력 추출 시전 완료. 버튼으로 분해했으면 그 아이템, 아니면(주문책에서 직접 시전) 잠긴 큐 아이템을 뺀다.
--- 분해된 아이템은 전리품을 챙길 때까지 잠긴 채 가방에 남아 있어서 잠김으로 알아볼 수 있다.
function DQ.OnSucceeded()
    local c = DQ.lastClick
    DQ.lastClick = nil
    local guid, id, link, other
    if c and GetTime() - c.at <= DQ.CLICK_WINDOW then guid, id, link = c.guid, c.id, c.link end
    if not guid then
        DQ.Invalidate()
        local idx = DQ.Index()
        for _, e in ipairs(DQ.List()) do
            local at = idx[e.guid]
            if at and at.locked then guid, id, link = e.guid, e.id, at.link or e.link break end
        end
        if not guid then
            -- 큐에 없는 아이템을 직접 분해했다: 잠긴 장비를 찾아 세션 기록에만 쓴다.
            for g, at in pairs(idx) do
                if at.locked and at.quality and at.quality >= 2 and at.quality <= 4 then
                    id, link, other = at.id, at.link, g
                    break
                end
            end
        end
    end
    if ns.Stats then ns.Stats.OnDisenchant(id, link, guid or other) end
    if not guid then DQ.Changed("cast") return end
    DQ.doomed[guid] = GetTime()
    if not DQ.Remove(guid) then DQ.Changed("cast") end
end

local function same(message, key)
    local s = _G[key]
    return type(s) == "string" and message == s
end

function DQ.OnError(message)
    local c = DQ.lastClick
    if not c or GetTime() - c.at > DQ.ERROR_WINDOW then return end
    if type(message) ~= "string" or ns.Secret(message) then return end
    local name = c.link or ns.ColoredName(c.id)
    if same(message, "SPELL_FAILED_CANT_BE_DISENCHANTED") then
        DQ.lastClick = nil
        ns.db.learnedNoDE[c.id] = true
        ns.Fire("DF_DEALS")                 -- 경매장 매물 목록에서도 뺀다
        DQ.Remove(c.guid)
        ns.Print(string.format(L.DE_LEARNED_FMT, name))
    elseif same(message, "SPELL_FAILED_CANT_BE_DISENCHANTED_SKILL") then
        DQ.lastClick = nil
        DQ.skillSkip[c.id] = true
        DQ.Remove(c.guid)
        ns.Print(string.format(L.DE_SKILL_FMT, name))
    elseif same(message, "ERR_INV_FULL") then
        ns.Notice(L.DE_BAGS_FULL)
    end
end

local function isDE(unit, spellID)
    return unit == "player" and not ns.Secret(spellID) and spellID == Data.DISENCHANT_SPELL
end

ns.OnUnit("UNIT_SPELLCAST_SUCCEEDED", "player", function(unit, _, spellID)
    if isDE(unit, spellID) then DQ.OnSucceeded() end
end)
for _, event in ipairs({ "UNIT_SPELLCAST_FAILED", "UNIT_SPELLCAST_FAILED_QUIET", "UNIT_SPELLCAST_INTERRUPTED" }) do
    ns.OnUnit(event, "player", function(unit, _, spellID)
        if isDE(unit, spellID) then DQ.Invalidate() DQ.Changed("cast") end
    end)
end
ns.On("UI_ERROR_MESSAGE", function(_, message) DQ.OnError(message) end)

------------------------------------------------------------------ 가방 변화
ns.On("PLAYER_ENTERING_WORLD", function()
    DQ.Invalidate()
    C_Timer.After(3, function()
        DQ.ready = true
        DQ.Invalidate()
        DQ.Prune()
        DQ.Changed("load")
    end)
end)
ns.On("BAG_UPDATE_DELAYED", function() DQ.Invalidate() DQ.Prune() end)
ns.On("PLAYER_EQUIPMENT_CHANGED", function()
    ns.ForgetEquipped()
    DQ.Invalidate()
    DQ.DropEquipped()
end)
ns.On("ITEM_LOCK_CHANGED", function() DQ.Invalidate() end)
ns.On("LOOT_CLOSED", function() DQ.Invalidate() end)

------------------------------------------------------------------ 가방에서 Alt+클릭
-- 기본 가방(과 이 함수를 부르는 가방 애드온)의 아이템을 Alt+클릭하면 큐에 넣거나 뺀다.
-- 블리자드 함수가 끝난 뒤에 따라 불리는 hooksecurefunc 라서 기본 동작을 망가뜨리지 않는다.
-- 캐릭터 창의 착용 칸은 무시한다. 아이템 위치를 모르면 마우스 아래 가방 칸을 보되, 그 칸의 아이템이 누른 아이템과
-- 같을 때만 쓴다(가방 칸처럼 보이는 다른 버튼을 잘못 읽지 않게).
local function bagSlotOf(link, itemLocation)
    if type(itemLocation) == "table" then
        if itemLocation.IsEquipmentSlot then
            local ok, isEquip = pcall(itemLocation.IsEquipmentSlot, itemLocation)
            if ok and isEquip then return nil end
        end
        if itemLocation.IsBagAndSlot then
            local ok, isBag = pcall(itemLocation.IsBagAndSlot, itemLocation)
            if ok and isBag then return itemLocation:GetBagAndSlot() end
        end
    end
    local focus = (GetMouseFoci and GetMouseFoci()[1]) or (GetMouseFocus and GetMouseFocus())
    if type(focus) == "table" and focus.GetBagID and focus.GetID then
        local ok, bag = pcall(focus.GetBagID, focus)
        local okS, slot = pcall(focus.GetID, focus)
        if ok and okS and ns.IsBagSlot(bag, slot) then
            local want = ns.ItemIDFromLink(link)
            if not want or C_Container.GetContainerItemID(bag, slot) == want then return bag, slot end
        end
    end
    return nil
end

local function onModifiedClick(link, itemLocation)
    if not ns.db.altClick then return end
    if not (IsAltKeyDown() and not IsShiftKeyDown() and not IsControlKeyDown()) then return end
    local bag, slot = bagSlotOf(link, itemLocation)
    if bag and slot then DQ.Toggle(bag, slot) end
end

if hooksecurefunc and HandleModifiedItemClick then
    hooksecurefunc("HandleModifiedItemClick", onModifiedClick)
end
