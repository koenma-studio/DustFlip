-- DustFlip: 가방 아이템이 분해 대상인지 판단, 큐 채우기 조건, 마력 추출 아이콘, 비전 수거기 버프·쿨다운·아이콘.
local _, ns = ...
local Data = ns.Data

local D = {}
ns.Disenchant = D

------------------------------------------------------------------ 마력 추출
--- 마력 추출 주문 아이콘(파일 ID 또는 경로). 게임이 그 주문에 쓰는 그림을 그대로 받아 쓴다(주문책과 같은 그림).
--- 그림 경로를 박아 두지 않는 까닭: 리테일의 마력 추출 아이콘(INV_Enchant_Disenchant, 분홍 가루)과 클래식의 것
--- (Spell_Holy_RemoveCurse)이 다르다. 못 읽으면 Data.DISENCHANT_ICON 을 주고, 그때는 기억하지 않아 다음에 다시 읽는다.
function D.SpellIcon()
    if D.deIcon then return D.deIcon end
    local icon
    if C_Spell and C_Spell.GetSpellTexture then
        local ok, t = pcall(C_Spell.GetSpellTexture, Data.DISENCHANT_SPELL)
        if ok then icon = t end
    end
    if icon == nil or ns.Secret(icon) then return Data.DISENCHANT_ICON end
    D.deIcon = icon
    return icon
end

------------------------------------------------------------------ 비전 수거기
--- 비전 수거기 아이콘(파일 ID 또는 경로). 아이템 아이콘을 먼저 보고, 없으면 버프 주문 아이콘. 모르면 nil.
function D.SalvagerIcon()
    if D.icon then return D.icon end
    local icon = ns.ItemIcon(Data.SALVAGER_ITEM)
    if not icon and C_Item and C_Item.GetItemIconByID then
        local ok, t = pcall(C_Item.GetItemIconByID, Data.SALVAGER_ITEM)
        if ok then icon = t end
    end
    if not icon and C_Spell and C_Spell.GetSpellTexture then
        local ok, t = pcall(C_Spell.GetSpellTexture, Data.SALVAGER_AURA)
        if ok then icon = t end
    end
    if icon == nil or ns.Secret(icon) then return nil end
    D.icon = icon
    return icon
end

--- 글자 앞에 넣는 비전 수거기 아이콘("|T…|t "). 아이콘을 모르면 빈 문자열.
function D.SalvagerTag(size)
    local icon = D.SalvagerIcon()
    if not icon then return "" end
    size = size or 14
    return string.format("|T%s:%d:%d|t ", tostring(icon), size, size)
end

--- 비전 수거기 근처 버프(Boosted Disenchanting).
--- 주문 ID로 바로 찾는다. 전투 중 오라 정보는 '비밀값'일 수 있어 비교하면 오류가 나므로,
--- 목록을 훑는 예비 방법은 전투 밖에서만 쓰고 비밀값은 건너뛴다.
--- @return table|nil aura (C_UnitAuras 의 AuraData: expirationTime 등)
function D.SalvagerAura()
    if not C_UnitAuras then return nil end
    if C_UnitAuras.GetPlayerAuraBySpellID then
        local ok, a = pcall(C_UnitAuras.GetPlayerAuraBySpellID, Data.SALVAGER_AURA)
        if ok and a then return a end
        if ok and ns.Combat() then return nil end
    end
    if ns.Combat() or not C_UnitAuras.GetAuraDataByIndex then return nil end
    for i = 1, 60 do
        local ok, a = pcall(C_UnitAuras.GetAuraDataByIndex, "player", i, "HELPFUL")
        if not ok or not a then break end
        local id, name = a.spellId, a.name
        if not ns.Secret(id) and id == Data.SALVAGER_AURA then return a end
        if not ns.Secret(name) and name and Data.SALVAGER_AURA_NAMES[name] then return a end
    end
    return nil
end

--- 버프가 몇 초 남았는지(지속 시간이 없거나 읽을 수 없으면 nil).
function D.SalvagerLeft(aura)
    aura = aura or D.SalvagerAura()
    local exp = aura and aura.expirationTime
    if exp == nil or ns.Secret(exp) then return nil end
    if exp > 0 then return math.max(0, exp - GetTime()) end
    return nil
end

--- 비전 수거기 설치물의 남은 쿨다운(초). 0 = 바로 설치 가능, nil = 확인 불가.
function D.SalvagerCooldown()
    local getCD = (C_Container and C_Container.GetItemCooldown) or _G.GetItemCooldown
    if not getCD then return nil end
    local ok, start, duration = pcall(getCD, Data.SALVAGER_ITEM)
    if not ok or ns.Secret(start) or ns.Secret(duration) then return nil end
    if start and duration and start > 0 and duration > 1.5 then
        return math.max(0, start + duration - GetTime())
    end
    return 0
end

------------------------------------------------------------------ 가방 아이템 판단
--- 장비 관리자의 장비 구성에 들어 있는가.
function D.InEquipmentSet(bag, slot)
    local fn = C_Container and C_Container.GetContainerItemEquipmentSetInfo
    if not fn then return false end
    local ok, inSet = pcall(fn, bag, slot)
    return ok and inSet == true
end

--- 가방 칸의 아이템을 분해 큐에 넣을 수 있는가. 착용 중인 아이템은 어떤 경우에도 안 된다.
--- @return boolean ok, string|nil why, table|nil info
---   why: "notbag"(가방 칸이 아님: 착용 칸·은행) | "empty" | "equipped"(착용 중) | "protected"(금지 목록) |
---        "nodis"(게임이 막음) | "class"(장비 아님) | "quality" | "equipset"
---   info: { bag, slot, itemID, link, quality, ilvl, locked, bound }
function D.Check(bag, slot)
    if not ns.IsBagSlot(bag, slot) then return false, "notbag" end
    local c = C_Container.GetContainerItemInfo(bag, slot)
    if not c or not c.itemID then return false, "empty" end
    local id, link = c.itemID, c.hyperlink
    local info = { bag = bag, slot = slot, itemID = id, link = link, quality = c.quality,
        locked = c.isLocked and true or false, bound = c.isBound and true or false }
    if ns.IsEquipped(ns.SlotGUID(bag, slot)) then return false, "equipped", info end
    if ns.Protect.Is(id) then return false, "protected", info end
    local ok, why = ns.Valuation.CanDisenchant(id, link)
    if not ok then return false, why, info end
    local q = c.quality or ns.ItemQuality(link or id)
    info.quality = q
    if not q or q < 2 or q > 4 then return false, "quality", info end
    if ns.db.protectEquipSets and D.InEquipmentSet(bag, slot) then return false, "equipset", info end
    info.ilvl = ns.ItemLevel(link or id)
    return true, nil, info
end

--- [가방에서 채우기] 조건: 등급, 템렙 범위, 귀속 여부, 이번 접속에서 숙련도 부족으로 실패한 아이템 제외.
function D.FillMatch(info)
    local f = ns.db.fill
    local q = info.quality
    if q == 2 and not f.green then return false end
    if q == 3 and not f.blue then return false end
    if q == 4 and not f.epic then return false end
    if f.boundOnly and not info.bound then return false end
    local ilvl = info.ilvl
    if ilvl and (ilvl < (ns.db.deMinItemLevel or 1) or ilvl > (ns.db.deMaxItemLevel or 999)) then return false end
    if ns.DEQueue and ns.DEQueue.skillSkip[info.itemID] then return false end
    return true
end

--- 큐 채우기 대상 전부(가방 순서).
function D.Candidates()
    local out = {}
    ns.EachBagSlot(function(bag, slot)
        local ok, _, info = D.Check(bag, slot)
        if ok and not info.locked and D.FillMatch(info) then out[#out + 1] = info end
    end)
    return out
end
D.Pieces = D.Candidates
