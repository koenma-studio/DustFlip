-- DustFlip: [분해] 보안 버튼, 그리고 가방 패널이 쓰는 분해 툴팁·상태 글.
--
-- 블리자드 보안 버튼(SecureActionButtonTemplate)에 "마력 추출 주문 + 가방 칸"을 걸어 둔다.
-- 버튼(또는 단축키, /click DustFlipDEButton) 한 번 = 분해 1번. 겨누는 대상은 언제나 큐의 맨 앞 아이템이다.
-- 분해가 끝나면 큐에서 빠지고 버튼이 다음 아이템을 겨눈다. 그래서 같은 버튼을 계속 누르면 큐가 차례로 줄어든다.
-- 분해 큐 창은 따로 없다. 큐는 가방 패널(UI/BagPanel.lua)에서 보고 다룬다.
-- [분해] 버튼은 하나(DustFlipDEButton)다. 접속 때 UIParent 에 숨겨 만들어 두고(단축키와 /click 은 숨은 버튼도 누른다),
-- 가방 패널이 보이면 전투 밖에서 패널의 빈 자리 위로 올라온다.
-- 단축바 매크로(v0.6.13): 가방 패널의 [분해] 버튼 왼쪽 아이콘을 끌면 "/click DustFlipDEButton" 매크로를 만들어 커서에
-- 올린다(아래 '단축바 매크로'). 행동 단축바에 놓으면 그 칸이 [분해] 버튼과 같다.
-- 규칙
--   버튼 설정(SetAttribute)은 전투 밖에서만 바꾼다. 전투에 들어가는 순간(PLAYER_REGEN_DISABLED) 비워서,
--   전투 중 가방이 바뀌어도 엉뚱한 아이템을 분해하지 않게 한다. 전투가 끝나면 다시 겨눈다.
--   누르기 직전(PreClick)에 그 칸에 아직 같은 아이템이 있는지 다시 확인한다.
--   시전 중이거나 전리품 창이 열려 있거나, 다른 주문이 대상을 기다리는 중(모닥불 설치 등)이면 그 클릭은 건너뛴다.
--   착용 중인 아이템은 절대 겨누지 않는다. 보안 동작은 target-slot 만 있고 target-bag 이 없으면 그 번호의 착용 칸을
--   겨눈다(PickupInventoryItem). 그래서 겨누기 전과 누르기 직전에 대상이 메고 있는 가방 칸이고 그 아이템을 착용
--   중이 아닌지 보고, target-slot 은 늘 target-bag 과 함께만 둔다(지울 때는 target-slot 부터, 걸 때는 target-bag 부터).
--   대상 지정을 애드온이 취소할 수는 없다: SpellStopTargeting 은 블리자드 전용이라 애드온이 부르면 게임이 막고
--   "DustFlip이 지원하는 기능이 차단되었습니다" 창을 띄운다(v0.6.3 까지 그랬다). 취소는 플레이어가 ESC 로 한다.
--   버튼은 가방 창이나 가방 패널에 붙이지 않는다(보안 프레임의 보호 상태가 부모·기준 창으로 번진다).
--   버튼이 하는 일은 블리자드 보안 버튼의 "spell" 동작 그대로다: spell 속성의 주문을 시전하고, target-bag·target-slot
--   이 가리키는 가방 칸의 아이템을 대상으로 쓴다(SecureTemplates.lua).
local _, ns = ...
local L = ns.L
local Data = ns.Data
local W = ns.W

local F = { buttons = {}, fighting = false }
ns.DEFrame = F

F.BUTTON = "DustFlipDEButton"

--- 버튼을 비운다: 눌러도 아무것도 하지 않는다. 동작(type)부터 지우고, 칸 번호(target-slot)를 가방(target-bag)보다
--- 먼저 지운다(target-slot 만 남는 순간이 없게).
local function disarm(b)
    b:SetAttribute("type", nil)
    b:SetAttribute("target-slot", nil)
    b:SetAttribute("target-bag", nil)
    b:SetAttribute("spell", nil)
end

--- 버튼이 가방 bag 의 slot 칸에 마력 추출을 걸게 한다. 바꾸는 동안 눌려도 아무것도 하지 않게 동작(type)을 맨 나중에
--- 켜고, 가방(target-bag)을 칸 번호보다 먼저 둔다.
local function aimAt(b, bag, slot)
    b:SetAttribute("type", nil)
    b:SetAttribute("target-bag", bag)
    b:SetAttribute("target-slot", slot)
    b:SetAttribute("spell", Data.DISENCHANT_SPELL)
    b:SetAttribute("type", "spell")
end

--- 이 대상을 분해해도 되는가: 메고 있는 가방 칸이고, 그 아이템을 착용 중이 아니다.
local function safeTarget(a)
    return a ~= nil and ns.IsBagSlot(a.bag, a.slot) and not ns.IsEquipped(a.guid)
end
F.SafeTarget = safeTarget

--- 지금 누르면 안 되는 이유(시전 중, 전리품 창, 다른 주문이 대상을 기다림). 없으면 nil.
function F.Busy()
    if UnitCastingInfo and UnitCastingInfo("player") then return L.DE_BUSY end
    if UnitChannelInfo and UnitChannelInfo("player") then return L.DE_BUSY end
    if LootFrame and LootFrame:IsShown() then return L.DE_LOOT_FIRST end
    if SpellIsTargeting and SpellIsTargeting() then return L.DE_TARGETING end
    return nil
end

--- 전투 중인가(전투 시작 이벤트부터 끝 이벤트까지. 시작 이벤트 안에서는 아직 버튼을 바꿀 수 있다).
function F.InCombat() return F.fighting or ns.Combat() end

local function stillThere(a)
    local c = C_Container.GetContainerItemInfo(a.bag, a.slot)
    if not c or c.isLocked then return false end
    return ns.SlotGUID(a.bag, a.slot) == a.guid
end

--- [분해] 버튼 글자.
function F.ButtonText()
    local n = ns.DEQueue.Count()
    if F.aimed then return string.format(L.DE_BTN_FMT, n) end
    if F.InCombat() then return L.DE_BTN_COMBAT end
    if F.reason == "nobuff" then return L.DE_BTN_LOCKED end
    return n > 0 and L.DE_BTN_WAIT or L.DE_BTN_EMPTY
end

--- 겨눈 아이템이 없을 때 그 이유.
function F.WhyText()
    local n = ns.DEQueue.Count()
    return (F.InCombat() and L.DE_COMBAT_WAIT) or (F.reason == "nobuff" and L.DE_NOBUFF)
        or (n > 0 and L.DE_WAIT) or L.DE_NONE
end

--- 모든 [분해] 버튼의 글자를 맞춘다(글자는 전투 중에도 바꿀 수 있다).
function F.PaintButtons()
    local text = F.ButtonText()
    for _, b in ipairs(F.buttons) do b:SetText(text) end
end

--- 큐의 맨 앞 아이템을 [분해] 버튼에 건다(전투 중에는 바꿀 수 없어서 아무것도 하지 않는다).
function F.Aim()
    if #F.buttons == 0 or F.InCombat() then return end
    local entry, at = ns.DEQueue.Next()
    local reason
    if entry and not safeTarget({ bag = at.bag, slot = at.slot, guid = entry.guid }) then entry, at = nil, nil end
    if entry and ns.db.deRequireBuff and not ns.Disenchant.SalvagerAura() then
        entry, at, reason = nil, nil, "nobuff"
    end
    for _, b in ipairs(F.buttons) do
        if entry then aimAt(b, at.bag, at.slot) else disarm(b) end
    end
    if entry then
        F.aimed = { guid = entry.guid, id = entry.id, link = at.link or entry.link, bag = at.bag, slot = at.slot }
    else
        F.aimed = nil
    end
    F.reason = reason
    F.PaintButtons()
    ns.Fire("DF_AIM")
end

local function preClick(self, _, down)
    if down then return end          -- 동작은 뗄 때 한 번(useOnKeyDown = false)
    F.armed = nil
    if F.InCombat() then ns.Notice(L.DE_COMBAT) return end
    local busy = F.Busy()
    if busy then
        disarm(self)             -- 이번 클릭은 아무것도 하지 않게. PostClick 에서 다시 겨눈다
        ns.Notice(busy)
        return
    end
    local a = F.aimed
    if not (a and stillThere(a)) then
        ns.DEQueue.Invalidate()
        F.Aim()
        a = F.aimed
    end
    -- 마지막 확인: 버튼이 겨눈 칸이 그 가방 칸 그대로이고 착용 중인 아이템이 아니다. 아니면 이번 클릭은 아무것도 안 한다.
    if a and not (safeTarget(a) and self:GetAttribute("target-bag") == a.bag
        and self:GetAttribute("target-slot") == a.slot) then
        disarm(self)
        a = nil
    end
    F.armed = a
end

local function postClick(self, _, down)
    if down then return end
    local a = F.armed
    F.armed = nil
    if a then ns.DEQueue.OnClicked(a) end
    if not F.InCombat() and self:GetAttribute("type") == nil then ns.Debounce("de.aim", 0.1, F.Aim) end
end

--- [분해] 보안 버튼을 만든다(전투 밖에서). 만든 버튼은 F.Aim 이 겨눈다.
function F.MakeButton(name, parent)
    local b = CreateFrame("Button", name, parent, "SecureActionButtonTemplate,UIPanelButtonTemplate")
    -- 마우스·단축키·/click 모두 "뗄 때" 한 번 동작하게 한다.
    b:RegisterForClicks("AnyUp", "AnyDown")
    b:SetAttribute("useOnKeyDown", false)
    b:SetScript("PreClick", preClick)
    b:SetScript("PostClick", postClick)
    F.buttons[#F.buttons + 1] = b
    b:SetText(F.ButtonText())
    if not F.InCombat() then ns.Debounce("de.aim", 0.1, F.Aim) end
    return b
end

--- [분해] 버튼(DustFlipDEButton)을 만든다. 단축키가 바로 동작하도록 접속 때 부른다.
--- UIParent 에 숨겨 두고, 가방 패널이 보이면 패널 위로 올린다. 전투 중이면 만들지 않는다(전투가 끝나면 만든다).
--- @return Button|nil
function F.Create()
    if F.button then return F.button end
    if F.InCombat() then return nil end
    local b = F.MakeButton(F.BUTTON, UIParent)
    b:SetSize(300, 32)
    b:SetFrameStrata("MEDIUM")
    b:SetToplevel(true)     -- 가방 패널(toplevel) 위에 남게: 보일 때·누를 때 맨 앞으로(BP.RaiseButton 도 다시 올림)
    W.Tip(b, function() return F.ButtonText() end, L.DE_BTN_TIP)
    b:Hide()
    F.button = b
    return b
end

------------------------------------------------------------------ 단축바 매크로(v0.6.13)
-- 가방 패널의 [분해] 버튼 왼쪽 아이콘을 끌면 [분해] 매크로를 커서에 올린다. 행동 단축바 칸에 놓으면 그 칸(이나 그
-- 칸의 단축키)을 누를 때마다 [분해] 버튼을 한 번 누른 것과 같다: 큐 맨 앞 아이템 1개 분해.
--   /click 은 마우스 버튼과 down 을 주지 않으면 왼쪽 버튼을 "뗄 때"로 누른다(블리자드 SlashCommands.lua:
--   down = StringToBoolean(down or "", false)). [분해] 버튼은 뗄 때 동작하므로(useOnKeyDown = false) 한 번 = 분해 1번.
--   매크로 내용은 "#showtooltip 마력 추출" + "/click DustFlipDEButton"(단축바 칸의 툴팁·쿨다운이 마력 추출 주문의
--   것), 아이콘은 마력 추출 주문 그림(숫자로 못 얻으면 물음표: 그때도 #showtooltip 이 주문 그림을 보인다).
--   이미 있으면(이름과 상관없이 내용에 "/click DustFlipDEButton" 이 있는 매크로) 새로 만들지 않고 그것을 쓴다.
--   새로 만들 때는 이 캐릭터 매크로 칸에(분해는 마법부여사만 한다), 가득 찼으면 공용 칸에 만든다.
--   매크로를 만드는 것은 전투 중에 막혀 있어서 전투 밖에서만 한다.
-- [추천 넣기] 매크로(v0.6.13): 가방 패널 [분해] 아이콘 왼쪽의 위 화살표 상자를 끌면 같은 식으로 만든다. 내용은
--   "/click DustFlipAddButton"(숨은 보통 버튼, 누르면 [추천 넣기]와 같다: UI/BagPanel.lua BP.CreateAddButton). 큐에
--   넣는 일은 보호된 동작이 아니어서 전투 중에도 된다. 두 매크로를 단축바에 두면 가방 패널을 열지 않고 넣고 분해한다.
--   이름은 L.ADD_MACRO_NAME("추천 넣기"), 아이콘은 F.ADD_ICON(INV_Crate_04: 위 화살표 상자, 클래식 아이콘). 이미 있는
--   매크로의 그림이 예전 기본 그림(F.ADD_OLD_ICONS: 0.6.13 첫 빌드의 파란 +)이면 끌 때 지금 그림으로 바꾼다(EditMacro,
--   이름·내용은 그대로). 직접 고른 그림은 그대로 둔다.
--   찾을 때는 내용에 "/click DustFlipAddButton" 이 있는 매크로를 찾는다([분해] 매크로와 섞이지 않는다).
F.MACRO_NAME = "DustFlip"
F.MACRO_ICON = 134400          -- 물음표(주문 그림 번호를 모를 때)
F.MACRO_CLICK = "/click " .. F.BUTTON
F.ADD_BUTTON = "DustFlipAddButton"
F.ADD_CLICK = "/click " .. F.ADD_BUTTON
F.ADD_ICON = 132764            -- Interface/Icons/INV_Crate_04(위 화살표가 그려진 나무 상자)
F.ADD_OLD_ICONS = { [135769] = true }  -- Spell_ChargePositive(파란 +): 0.6.13 첫 빌드의 기본 그림

--- 마력 추출 주문 이름(이 클라이언트 언어). 모르면 nil.
local function spellName()
    if not (C_Spell and C_Spell.GetSpellName) then return nil end
    local ok, name = pcall(C_Spell.GetSpellName, Data.DISENCHANT_SPELL)
    if not ok or type(name) ~= "string" or ns.Secret(name) or name == "" then return nil end
    return name
end

--- [분해] 매크로 아이콘: 마력 추출 주문 그림 번호. 번호로 못 얻으면 물음표.
function F.MacroIcon()
    local icon = ns.Disenchant.SpellIcon()
    if type(icon) == "number" then return icon end
    return F.MACRO_ICON
end

--- [분해] 매크로 내용: "#showtooltip 마력 추출\n/click DustFlipDEButton"(주문 이름을 모르면 /click 줄만).
function F.MacroBody()
    local name = spellName()
    if name then return "#showtooltip " .. name .. "\n" .. F.MACRO_CLICK end
    return F.MACRO_CLICK
end

-- 매크로 종류: de = [분해], add = [추천 넣기]. click = 찾을 때 볼 내용, name·icon·body = 만들 때 쓸 값.
F.MACROS = {
    de = { click = F.MACRO_CLICK, name = function() return F.MACRO_NAME end,
        icon = function() return F.MacroIcon() end, body = function() return F.MacroBody() end },
    add = { click = F.ADD_CLICK, name = function() return L.ADD_MACRO_NAME end,
        icon = function() return F.ADD_ICON end, body = function() return F.ADD_CLICK end, old = F.ADD_OLD_ICONS },
}

local function macroKind(kind)
    return F.MACROS[kind or "de"] or F.MACROS.de
end

--- 이미 있는 매크로(kind: "de" 기본 = 내용에 /click DustFlipDEButton, "add" = /click DustFlipAddButton)의 번호.
--- 캐릭터 칸부터 찾는다. 없으면 nil.
function F.FindMacro(kind)
    if not (GetNumMacros and GetMacroInfo) then return nil end
    local click = macroKind(kind).click
    local general, perChar = GetNumMacros()
    local base = MAX_ACCOUNT_MACROS or 120
    local function look(from, to)
        for i = from, to do
            local _, _, body = GetMacroInfo(i)
            if type(body) == "string" and not ns.Secret(body) and body:find(click, 1, true) then return i end
        end
    end
    return look(base + 1, base + (tonumber(perChar) or 0)) or look(1, tonumber(general) or 0)
end

--- 이미 있는 매크로의 그림이 예전 기본 그림(m.old)이면 지금 기본 그림으로 바꾼다(이름·내용은 그대로).
--- @return number|nil 바꿨으면 매크로 번호(EditMacro 가 돌려준 것, 없으면 그대로), 안 바꿨으면 nil
local function repaint(index, m)
    if not (m.old and EditMacro) then return nil end
    local name, icon, body = GetMacroInfo(index)
    if not m.old[icon] or type(name) ~= "string" or type(body) ~= "string" or ns.Secret(name) or ns.Secret(body) then
        return nil
    end
    local ok, edited = pcall(EditMacro, index, name, m.icon(), body)
    if not ok then return nil end
    return type(edited) == "number" and edited > 0 and edited or index
end

--- 매크로를 찾거나 만든다(kind 는 F.FindMacro). @return number|nil 매크로 번호, string|nil 못 했으면 그 까닭
--- (채팅 글), boolean 새로 만들었는가, boolean 있던 매크로의 예전 그림을 바꿨는가
function F.EnsureMacro(kind)
    local m = macroKind(kind)
    if F.InCombat() then return nil, L.MACRO_COMBAT end
    if not (CreateMacro and PickupMacro) then return nil, string.format(L.MACRO_NO_API, m.click) end
    local index = F.FindMacro(kind)
    if index then
        local edited = repaint(index, m)
        if edited then return edited, nil, false, true end
        return index
    end
    local name, body, icon = m.name(), m.body(), m.icon()
    for _, perChar in ipairs({ true, false }) do
        local ok, made = pcall(CreateMacro, name, icon, body, perChar)
        if ok and type(made) == "number" and made > 0 then return made, nil, true end
    end
    return nil, string.format(L.MACRO_FULL, name)
end

--- 아이콘을 끌 때: 매크로를 커서에 올린다(없으면 만든다, kind 는 F.FindMacro). @return boolean 올렸는가
function F.PickupMacro(kind)
    local index, why, made, repainted = F.EnsureMacro(kind)
    if not index then
        ns.Print(why)
        return false
    end
    local m = macroKind(kind)
    if made then
        ns.Print(string.format(L.MACRO_MADE_FMT, m.name(), m.click))
    elseif repainted then
        ns.Print(string.format(L.MACRO_ICON_FMT, m.name()))
    end
    if GetCursorInfo and GetCursorInfo() and ClearCursor then ClearCursor() end
    PickupMacro(index)
    return true
end

------------------------------------------------------------------ 툴팁·상태 글(가방 패널)
--- 큐를 다 분해하면: 예상 값, 걸릴 시간, 결과 확률, 재료별 예상 개수.
function F.ForecastTooltip(owner)
    local fc = ns.Stats.Forecast()
    GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
    GameTooltip:SetText(L.FC_TITLE, 1, 1, 1)
    if fc.count == 0 then
        GameTooltip:AddLine(L.DE_NONE, 0.7, 0.7, 0.7, true)
    else
        GameTooltip:AddDoubleLine(L.FC_VALUE, ns.Money(fc.value) .. (fc.missing and "*" or ""), 1, 0.82, 0, 1, 1, 1)
        GameTooltip:AddDoubleLine(L.FC_TIME, ns.Clock(fc.seconds), 1, 0.82, 0, 1, 1, 1)
        local pct = ns.Stats.PctText
        GameTooltip:AddDoubleLine(L.FC_ODDS, string.format("%s %s%% · %s %s%% · %s %s%%",
            L.KIND_DUST, pct(fc.odds.dust), L.KIND_ESSENCE, pct(fc.odds.essence), L.KIND_SHARD, pct(fc.odds.shard)),
            1, 0.82, 0, 1, 1, 1)
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine(L.FC_MATS, 1, 0.82, 0)
        local ids = {}
        for id in pairs(fc.mats) do ids[#ids + 1] = id end
        table.sort(ids, function(a, b) return fc.mats[a] > fc.mats[b] end)
        for _, id in ipairs(ids) do
            local price = ns.Prices.Get(id)
            GameTooltip:AddDoubleLine(ns.Prices.MatTag(id) .. string.format("× %.1f", fc.mats[id]),   -- 이름 대신 아이콘
                price and ns.Money(fc.mats[id] * price * (1 - ns.Valuation.Cut())) or "?", 0.85, 0.85, 0.85, 1, 1, 1)
        end
        if fc.missing then GameTooltip:AddLine(L.TT_MISSING, 1, 0.35, 0.35, true) end
    end
    GameTooltip:Show()
end

--- 세션 기록 툴팁: 결과 골드, 분해한 아이템의 구매가, 순이익, 시간당 순이익(GPH).
--- 순이익은 산 아이템만 센다. 구매가가 없는 아이템은 나온 재료 값만 따로 보인다.
function F.StatsTooltip(owner)
    local s = ns.Stats.Summary()
    GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
    GameTooltip:SetText(L.ST_TITLE, 1, 1, 1)
    if not s then
        GameTooltip:AddLine(L.ST_NONE, 0.7, 0.7, 0.7, true)
    else
        local money = ns.Money
        local function color(v) if v < 0 then return 1, 0.35, 0.35 end return 0.3, 1, 0.3 end
        GameTooltip:AddDoubleLine(L.ST_DE, tostring(s.de), 1, 0.82, 0, 1, 1, 1)
        GameTooltip:AddDoubleLine(L.ST_TIME, ns.Clock(s.seconds), 1, 0.82, 0, 1, 1, 1)
        GameTooltip:AddDoubleLine(L.ST_ACTUAL, money(s.actual) .. (s.missing and "*" or ""), 1, 0.82, 0, 1, 1, 1)
        GameTooltip:AddDoubleLine(L.ST_EXPECTED, money(s.expected), 1, 0.82, 0, 1, 1, 1)
        if s.expected > 0 then
            GameTooltip:AddDoubleLine(L.ST_LUCK, string.format("%d%%", math.floor(s.actual / s.expected * 100 + 0.5)), 1, 0.82, 0, 1, 1, 1)
        end
        if s.net then
            GameTooltip:AddDoubleLine(L.ST_BOUGHT_ACTUAL, string.format(L.ST_COST_FMT, money(s.boughtActual), s.costCount),
                1, 0.82, 0, 1, 1, 1)
            GameTooltip:AddDoubleLine(L.ST_COST, string.format(L.ST_COST_FMT, money(s.cost), s.costCount), 1, 0.82, 0, 1, 1, 1)
            if s.est > 0 then
                GameTooltip:AddDoubleLine(L.ST_EST, string.format(L.ST_COST_FMT, money(s.estCost), s.est),
                    1, 0.82, 0, 0.7, 0.7, 0.7)
            end
            GameTooltip:AddDoubleLine(L.ST_NET, money(s.net), 1, 0.82, 0, color(s.net))
            GameTooltip:AddDoubleLine(L.ST_GPH, money(s.gph), 1, 0.82, 0, color(s.gph))
        end
        if s.free > 0 then
            GameTooltip:AddDoubleLine(L.ST_FREE, string.format(L.ST_COST_FMT, money(s.freeActual), s.free),
                1, 0.82, 0, 0.7, 0.7, 0.7)
        end
        GameTooltip:AddDoubleLine(L.ST_GROSS_GPH, money(s.grossGph), 1, 0.82, 0, 0.7, 0.7, 0.7)
        if s.bought > 0 then
            GameTooltip:AddDoubleLine(L.ST_SPENT, string.format(L.ST_SPENT_FMT, money(s.spent), s.bought), 1, 0.82, 0, 1, 1, 1)
        end
        if s.pace then GameTooltip:AddDoubleLine(L.ST_PACE, string.format(L.ST_PACE_FMT, s.pace), 1, 0.82, 0, 1, 1, 1) end
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine(L.ST_HINT, 0.6, 0.6, 0.6, true)
    end
    GameTooltip:Show()
end

--- 비전 수거기 아이템 툴팁.
function F.SalvagerTooltip(owner)
    GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
    if GameTooltip.SetItemByID then pcall(GameTooltip.SetItemByID, GameTooltip, Data.SALVAGER_ITEM) end
    GameTooltip:AddLine(L.OPT_SALVAGER_TIP, 0.5, 0.8, 1, true)
    GameTooltip:Show()
end

--- 세션 기록 한 줄: "세션 12개 · 순이익 +3.10g · 시간당 +24.50g". 산 아이템을 분해하지 않았으면
--- "세션 5개 · 나온 재료 2.40g (산 아이템 없음)". 추정 구매가가 섞였으면 순이익·시간당 앞에 ~.
--- 100g 이상이면 골드 단위로("시간당 +270g", ns.GoldSum): 오른쪽에 [초기화] 버튼이 있어 줄이 좁다(v0.6.13).
function F.StatsLine()
    local s = ns.Stats.Summary()
    if not s then return L.ST_NONE_SHORT end
    if s.net then
        local est = s.est > 0
        return string.format(L.ST_LINE_FMT, s.de, ns.GoldSum(s.net, true, est), ns.GoldSum(s.gph, true, est))
    end
    return string.format(L.ST_LINE_FREE_FMT, s.de, ns.GoldSum(s.actual))
end

--- 비전 수거기 상태: 버프 글자, 색(r, g, b), 버프가 있는가, 설치 쿨다운 글자.
function F.SalvagerStatus()
    local D = ns.Disenchant
    local aura = D.SalvagerAura()
    local text, r, g, b
    if aura then
        local left = D.SalvagerLeft(aura)
        text = left and string.format(L.SALV_ACTIVE_FMT, ns.Clock(left)) or L.SALV_ACTIVE
        r, g, b = 0.3, 1, 0.3
    else
        text, r, g, b = L.SALV_NONE, 1, 0.45, 0.45
    end
    local cd, cdText = D.SalvagerCooldown(), ""
    if cd and cd > 0 then
        cdText = string.format(L.SALV_CD_FMT, ns.Clock(cd))
    elseif cd then
        cdText = L.SALV_READY
    end
    return text, r, g, b, aura ~= nil, cdText
end

--- 비전 수거기 아이콘(텍스처)에 지금 상태를 칠한다: 버프가 없으면 흑백으로 흐리게.
function F.PaintSalvagerIcon(tex, active)
    if not tex then return end
    if tex.SetDesaturated then tex:SetDesaturated(not active) end
    tex:SetAlpha(active and 1 or 0.55)
end

--- 창에 비전 수거기 아이콘 + 상태 글자 + 쿨다운 글자를 만든다(y = 창 위에서부터).
function F.SalvagerRow(f, y)
    f.salvIcon = f:CreateTexture(nil, "ARTWORK")
    f.salvIcon:SetSize(16, 16)
    f.salvIcon:SetPoint("TOPLEFT", 14, y)
    local icon = ns.Disenchant.SalvagerIcon()
    if icon then f.salvIcon:SetTexture(icon) else f.salvIcon:SetTexture(W.QUESTION_ICON) end
    W.Hover(f, f.salvIcon, F.SalvagerTooltip)
    f.cd = W.Text(f, "GameFontNormalSmall", "RIGHT")
    f.cd:SetPoint("TOPRIGHT", -14, y - 3)
    f.buff = W.Text(f, "GameFontNormalSmall")
    f.buff:SetPoint("TOPLEFT", 34, y - 3)
    f.buff:SetPoint("RIGHT", f.cd, "LEFT", -6, 0)
end

--- F.SalvagerRow 로 만든 줄을 지금 상태로 칠한다.
function F.PaintSalvagerRow(f)
    local text, r, g, b, active, cd = F.SalvagerStatus()
    f.buff:SetText(text)
    f.buff:SetTextColor(r, g, b)
    f.cd:SetText(cd)
    F.PaintSalvagerIcon(f.salvIcon, active)
end

------------------------------------------------------------------ 이벤트
local function reAim() if #F.buttons > 0 then ns.Debounce("de.aim", 0.1, F.Aim) end end

ns.On("BAG_UPDATE_DELAYED", reAim)
ns.On("ITEM_LOCK_CHANGED", reAim)
ns.On("LOOT_CLOSED", reAim)
ns.On("DF_PROTECT", reAim)
ns.On("DF_QUEUE", reAim)
ns.On("PLAYER_REGEN_DISABLED", function()
    -- 전투 시작 이벤트 안에서는 아직 버튼을 바꿀 수 있다. 여기서 비워 둔다.
    F.fighting = true
    if #F.buttons > 0 then
        for _, b in ipairs(F.buttons) do disarm(b) end
        F.aimed = nil
        F.PaintButtons()
        ns.Fire("DF_AIM")
    end
end)
ns.On("PLAYER_REGEN_ENABLED", function()
    F.fighting = false
    if not F.button then F.Create() end      -- 전투 중에 접속했다
    F.PaintButtons()
    reAim()
end)
ns.OnUnit("UNIT_AURA", "player", function(unit)
    if unit == "player" and ns.db.deRequireBuff then reAim() end
end)
