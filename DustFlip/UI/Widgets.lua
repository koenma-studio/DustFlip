-- DustFlip: 창·글자·버튼·체크박스·아이템 목록을 만드는 작은 도구들.
local _, ns = ...
local L = ns.L

local W = {}
ns.W = W

W.QUESTION_ICON = 134400   -- 물음표 아이콘(아이템 정보가 아직 없을 때)

function W.Text(parent, template, justify)
    local fs = parent:CreateFontString(nil, "OVERLAY", template or "GameFontHighlightSmall")
    fs:SetJustifyH(justify or "LEFT")
    fs:SetWordWrap(false)
    return fs
end

function W.Button(parent, label, width, height, onClick)
    local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    b:SetSize(width or 90, height or 22)
    b:SetText(label)
    -- 글자는 한 줄로만(버튼보다 길면 두 줄로 넘어가지 않고 잘린다)
    local fs = b.GetFontString and b:GetFontString()
    if fs and fs.SetWordWrap then fs:SetWordWrap(false) end
    if onClick then b:SetScript("OnClick", onClick) end
    return b
end

--- 버튼 폭을 글자에 맞춘다(v0.6.14): 글자 폭 + 양쪽 pad(기본 10), 적어도 minWidth. 버튼 글자는 가운데에만 붙어 있어
--- 버튼보다 길면 잘리지 않고 밖으로 삐져나온다(2026-12-14 경매장 패널의 44px [시세 추이]). 언어마다 글자 길이가 달라
--- (다른 언어도 낼 예정) 새 버튼은 이것으로 폭을 맞춘다. 글자 폭을 모르면(게임 밖 테스트) 폭을 그대로 둔다.
--- 오른쪽에 붙인 버튼이면 왼쪽으로 넓어진다.
function W.FitButton(b, minWidth, pad)
    local fs = b.GetFontString and b:GetFontString()
    local tw = fs and fs.GetStringWidth and tonumber(fs:GetStringWidth())
    if tw and tw > 0 then
        b:SetWidth(math.max(minWidth or 0, math.ceil(tw) + 2 * (pad or 10)))
    end
    return b
end

--- 버튼 글의 폭(px). 모르면(게임 밖) nil. text 를 주면 그 글로 재고 원래 글로 되돌린다.
local function textWidth(b, text)
    local fs = b.GetFontString and b:GetFontString()
    if not (fs and fs.GetStringWidth) then return nil end
    local old
    if text then
        old = b:GetText()
        b:SetText(text)
    end
    local tw = tonumber(fs:GetStringWidth())
    if text then b:SetText(old) end
    if tw and tw > 0 then return math.ceil(tw) end
    return nil
end

--- 글이 바뀌는 버튼(예: [재료] ↔ [중지])의 폭을 가장 긴 글에 맞춘다(v0.6.17). 적어도 minWidth.
function W.FitButtonTexts(b, texts, minWidth, pad)
    local w = minWidth or 0
    for _, t in ipairs(texts) do
        local tw = textWidth(b, t)
        if tw then w = math.max(w, tw + 2 * (pad or 10)) end
    end
    b:SetWidth(w)
    return b
end

--- 한 줄(total px)을 나눠 쓰는 버튼들(왼쪽부터, 사이 gap)의 폭(v0.6.17). 글이 모두 지금 폭에 들어가면 그대로 둔다
--- (한국어·영어 배치는 그대로). 아니면 글 폭(+ 양쪽 pad)만큼 주고 남는 폭을 똑같이 나눈다. 그래도 모자라면 글꼴을
--- 한 단계 작게 해서 다시 잰다. 글 폭을 모르면(게임 밖) 그대로 둔다.
function W.FitRow(buttons, total, gap, pad)
    pad = pad or 6
    local n = #buttons
    local avail = total - gap * (n - 1)
    local function measure()
        local need, sum = {}, 0
        for i, b in ipairs(buttons) do
            local tw = textWidth(b)
            if not tw then return nil end
            need[i] = tw + 2 * pad
            sum = sum + need[i]
        end
        return need, sum
    end
    local need, sum = measure()
    if not need then return end
    local fits = true
    for i, b in ipairs(buttons) do
        local w = tonumber(b.GetWidth and b:GetWidth())
        if not w or need[i] > w then fits = false end
    end
    if fits then return end
    if sum > avail and GameFontNormalSmall then
        for _, b in ipairs(buttons) do
            if b.SetNormalFontObject then
                b:SetNormalFontObject(GameFontNormalSmall)
                if b.SetHighlightFontObject and GameFontHighlightSmall then b:SetHighlightFontObject(GameFontHighlightSmall) end
                if b.SetDisabledFontObject and GameFontDisableSmall then b:SetDisabledFontObject(GameFontDisableSmall) end
            end
        end
        need, sum = measure()
        if not need then return end
    end
    local extra = (avail - sum) / n
    for i, b in ipairs(buttons) do b:SetWidth(math.max(1, math.floor(need[i] + extra))) end
end

--- 마우스를 올리면 설명을 띄운다. title·body 는 문자열이나, 부를 때마다 글자를 돌려주는 함수.
function W.Tip(frame, title, body)
    frame:SetScript("OnEnter", function(self)
        local t = type(title) == "function" and title() or title
        local b = type(body) == "function" and body() or body
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(t, 1, 1, 1)
        if b then GameTooltip:AddLine(b, nil, nil, nil, true) end
        GameTooltip:Show()
    end)
    frame:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

--- 글자·아이콘처럼 마우스를 받지 않는 것 위에 투명한 칸을 덮어, 올리면 onEnter(칸) 을 부른다.
function W.Hover(parent, region, onEnter)
    local h = CreateFrame("Frame", nil, parent)
    h:SetAllPoints(region)
    h:EnableMouse(true)
    h:SetScript("OnEnter", onEnter)
    h:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return h
end

local CHECK_SIZE, CHECK_LABEL_X = 24, 1     -- 체크 칸 크기, 칸 오른쪽 끝에서 글까지

--- 체크박스. get() 으로 지금 값을 읽고(Sync), 누르면 set(새 값).
function W.Check(parent, label, get, set, tip)
    local c = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
    c:SetSize(CHECK_SIZE, CHECK_SIZE)
    c.label = W.Text(c, "GameFontHighlightSmall")
    c.label:SetPoint("LEFT", c, "RIGHT", CHECK_LABEL_X, 1)
    c.label:SetText(label)
    c.Sync = function(self) self:SetChecked(get() and true or false) end
    c:SetScript("OnClick", function(self) set(self:GetChecked() and true or false) end)
    if tip then W.Tip(c, label, tip) end
    c:Sync()
    return c
end

--- 체크 칸 한 줄(앞 글 head 뒤로 W.Check 칸들이 차례로 붙은 줄)을 폭 avail(head 왼쪽 끝부터 px) 안에 넣는다(v0.6.18).
--- 다 들어가면 그대로 둔다(한국어 화면은 그대로). 넘치면 칸 사이를 gap 에서 minGap 까지 좁히고, 그래도 넘치면 마지막
--- 칸 글에 남은 폭만 줘서 "…"로 자른다(툴팁 제목에는 다 있음). 영어 가방 패널의 [추천 대상] 줄("Include: Uncommon ·
--- Rare · Epic · Soulbound only")이 패널 밖으로 넘쳤다(2026-12-15). 글 폭을 모르면(게임 밖) 그대로 둔다.
-- @return number|nil 좁힌 칸 사이(좁히지 않았으면 nil)
function W.FitChecks(head, checks, avail, gap, minGap, dy)
    local function width(fs)
        local w = fs and fs.GetStringWidth and tonumber(fs:GetStringWidth())
        if w and w > 0 then return math.ceil(w) end
    end
    local fixed = width(head)
    if not fixed then return nil end
    for _, c in ipairs(checks) do
        local w = width(c.label)
        if not w then return nil end
        fixed = fixed + CHECK_SIZE + CHECK_LABEL_X + w
    end
    local n = #checks
    if n == 0 or fixed + n * gap <= avail then return nil end
    local g = math.max(minGap, gap - math.ceil((fixed + n * gap - avail) / n))
    local prev = head
    for _, c in ipairs(checks) do
        c:ClearAllPoints()
        c:SetPoint("LEFT", prev, "RIGHT", g, dy or 0)
        prev = c.label
    end
    local over = fixed + n * g - avail
    if over > 0 then
        local last = checks[n].label
        last:SetWidth(math.max(1, width(last) - over))
    end
    return g
end

--- 계산 기준 두 칸. 경매장 패널과 가방 패널에 같은 것을 둔다: [가격 기준: …](누를 때마다 최저가 → 하위 10% →
--- 하위 20%)과 [비전 수거기 보너스 포함]. 모든 기대값·이익(경매장 매물의 이익·상한, 가방 패널, 툴팁, 분해 결과 골드·
--- 순이익)이 이 두 설정을 따른다. 바뀌면(DF_PRICES) 둘 다 :Sync() 로 다시 그린다. 자리는 부르는 쪽이 가격 기준
--- 버튼에 정하고, 체크 칸은 그 오른쪽에 붙는다.
--- @return Button method, CheckButton salv
function W.BasisControls(parent, width)
    local method = W.Button(parent, "", width, 20, function() ns.Prices.CycleMethod() end)
    method.Sync = function(self) self:SetText(string.format(L.OPT_METHOD_FMT, ns.Prices.MethodName())) end
    W.Tip(method, L.OPT_METHOD_TIP_TITLE, function() return ns.Prices.MethodTip() end)
    method:Sync()
    local salv = W.Check(parent, ns.Disenchant.SalvagerTag(14) .. L.CHK_SALVAGER, function() return ns.db.salvager end,
        function(v) ns.Valuation.SetSalvager(v) end, L.OPT_SALVAGER_TIP)
    salv:SetPoint("LEFT", method, "RIGHT", 4, 0)
    return method, salv
end

--- 숫자 칸: [-] 값 [+]. 누를 때마다 step 만큼, Shift 를 누르고 있으면 big 만큼 바꾼다. 마우스 휠도 된다.
--- 값은 정수로 다룬다(퍼센트, 동). opts = { get() -> 수, set(수), text(수) -> 글자, min, max, step, big,
---   changed() = 바꾼 뒤 부름, tip = +/- 버튼 설명 }
function W.Stepper(parent, width, opts)
    local s = CreateFrame("Frame", nil, parent)
    s:SetSize(width, 22)
    s:EnableMouse(true)
    s.minus = W.Button(s, "-", 22, 22)
    s.minus:SetPoint("LEFT", s, "LEFT", 0, 0)
    s.plus = W.Button(s, "+", 22, 22)
    s.plus:SetPoint("RIGHT", s, "RIGHT", 0, 0)
    s.value = W.Text(s, "GameFontHighlight", "CENTER")
    s.value:SetPoint("LEFT", s.minus, "RIGHT", 2, 0)
    s.value:SetPoint("RIGHT", s.plus, "LEFT", -2, 0)
    function s:Sync() self.value:SetText(opts.text(opts.get())) end
    function s:Step(dir)
        local big = IsShiftKeyDown and IsShiftKeyDown() and opts.big or nil
        local v = opts.get() + dir * (big or opts.step)
        v = math.max(opts.min, math.min(opts.max, v))
        if v ~= opts.get() then
            opts.set(v)
            if opts.changed then opts.changed(v) end
        end
        self:Sync()
    end
    s.minus:SetScript("OnClick", function() s:Step(-1) end)
    s.plus:SetScript("OnClick", function() s:Step(1) end)
    if opts.tip then
        W.Tip(s.minus, "-", opts.tip)
        W.Tip(s.plus, "+", opts.tip)
    end
    s:EnableMouseWheel(true)
    s:SetScript("OnMouseWheel", function(_, delta) s:Step(delta > 0 and 1 or -1) end)
    s:Sync()
    return s
end

--- 프레임 둘레의 선(위·아래·왼쪽·오른쪽). 굵기 size, 색 r, g, b, a. o:SetShown(참/거짓)으로 켜고 끈다.
function W.Outline(frame, size, r, g, b, a)
    local o = { lines = {}, shown = false }
    local function line(from, to, across)
        local t = frame:CreateTexture(nil, "OVERLAY")
        t:SetColorTexture(r, g, b, a)
        t:SetPoint(from, frame, from, 0, 0)
        t:SetPoint(to, frame, to, 0, 0)
        if across then t:SetHeight(size) else t:SetWidth(size) end
        t:Hide()
        o.lines[#o.lines + 1] = t
    end
    line("TOPLEFT", "TOPRIGHT", true)
    line("BOTTOMLEFT", "BOTTOMRIGHT", true)
    line("TOPLEFT", "BOTTOMLEFT", false)
    line("TOPRIGHT", "BOTTOMRIGHT", false)
    function o:SetShown(v)
        self.shown = v and true or false
        for _, t in ipairs(self.lines) do
            if self.shown then t:Show() else t:Hide() end
        end
    end
    function o:IsShown() return self.shown end
    return o
end

--- 도는 고리(스캔 중 표시). 블리자드 경매장이 검색할 때 쓰는 로딩 그림(auctionhouse-ui-loadingspinner)을
--- 1초에 한 바퀴 돌린다. 그 그림이 없는 클라이언트면 새로고침 화살표를 쓴다. 보이는 동안만 돈다.
W.SPINNER_ATLAS = "auctionhouse-ui-loadingspinner"
W.SPINNER_FALLBACK = "Interface\\Buttons\\UI-RefreshButton"
function W.Spinner(parent, size)
    local holder = CreateFrame("Frame", nil, parent)
    holder:SetSize(size, size)
    local tex = holder:CreateTexture(nil, "OVERLAY")
    tex:SetAllPoints()
    local atlas = C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(W.SPINNER_ATLAS)
    if atlas and tex.SetAtlas then tex:SetAtlas(W.SPINNER_ATLAS) else tex:SetTexture(W.SPINNER_FALLBACK) end
    local anim = tex.CreateAnimationGroup and tex:CreateAnimationGroup()
    if anim then
        anim:SetLooping("REPEAT")
        local turn = anim:CreateAnimation("Rotation")
        if turn then
            turn:SetDegrees(-360)
            turn:SetDuration(1)
        end
    end
    holder.tex, holder.anim = tex, anim
    holder:SetScript("OnShow", function(self) if self.anim then self.anim:Play() end end)
    holder:SetScript("OnHide", function(self) if self.anim then self.anim:Stop() end end)
    holder:Hide()
    return holder
end

------------------------------------------------------------------ 창
function W.SavePoint(f, key)
    local point, _, relPoint, x, y = f:GetPoint(1)
    if point then ns.db.frames[key] = { point, relPoint, x, y } end
end

function W.PlaceSaved(f, key, default)
    local p = ns.db.frames[key]
    f:ClearAllPoints()
    if p and p[1] then
        f:SetPoint(p[1], UIParent, p[2], p[3], p[4])
    else
        f:SetPoint(default[1], UIParent, default[1], default[2] or 0, default[3] or 0)
    end
end

--- 움직일 수 있는 창. opts:
---   point = { 기준점, x, y } 처음 위치, protected = 보안 버튼이 들어 있음(전투 중 움직이거나 닫지 않음),
---   canMove = function() 지금 끌어서 옮길 수 있는가, onClose = 닫기 버튼을 눌렀을 때, special = ESC 로 닫기,
---   onCombatClose = 전투 중 닫기 버튼(보안 창은 바로 닫을 수 없다)
function W.Window(name, title, width, height, key, opts)
    opts = opts or {}
    local f = CreateFrame("Frame", name, UIParent, "BasicFrameTemplateWithInset")
    f:SetSize(width, height)
    f:SetFrameStrata("MEDIUM")
    f:SetToplevel(true)
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", function(self)
        if opts.protected and ns.Combat() then return end
        if opts.canMove and not opts.canMove() then return end
        self:StartMoving()
    end)
    f:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        if self.SetUserPlaced then self:SetUserPlaced(false) end   -- 위치는 우리가 저장한다
        W.SavePoint(self, key)
    end)
    if f.TitleText then f.TitleText:SetText(title) end
    W.PlaceSaved(f, key, opts.point or { "CENTER", 0, 0 })
    if f.CloseButton then
        -- 기본 닫기 버튼은 전투 중 보안 창을 닫으려다 막힌다. 그래서 직접 처리한다.
        f.CloseButton:SetScript("OnClick", function()
            if opts.protected and ns.Combat() then
                if opts.onCombatClose then opts.onCombatClose() else ns.Notice(L.MSG_COMBAT_LATER) end
                return
            end
            if opts.onClose then opts.onClose() end
            f:Hide()
        end)
    end
    if opts.special and UISpecialFrames then table.insert(UISpecialFrames, name) end
    return f
end

------------------------------------------------------------------ 아이템 목록
--- 아이템 한 줄: 아이콘, 이름, 오른쪽 열들(widths = 왼쪽부터 각 열의 폭).
function W.ItemRow(parent, height, widths)
    local row = CreateFrame("Button", nil, parent)
    row:SetHeight(height)
    row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(height - 2, height - 2)
    row.icon:SetPoint("LEFT", 1, 0)
    row.cols = {}
    local right = -2
    for i = #widths, 1, -1 do
        local fs = W.Text(row, nil, "RIGHT")
        fs:SetWidth(widths[i])
        fs:SetPoint("RIGHT", row, "RIGHT", right, 0)
        right = right - widths[i] - 4
        row.cols[i] = fs
    end
    row.name = W.Text(row)
    row.name.dfMayCut = true  -- 긴 아이템 이름은 일부러 "…"로 자른다(/df layout 이 세지 않음)
    row.name:SetPoint("LEFT", row.icon, "RIGHT", 4, 0)
    row.name:SetPoint("RIGHT", row, "RIGHT", right, 0)
    row.nameRight = right     -- 이름 칸 오른쪽 끝(열들 왼쪽). 제목 줄처럼 줄 끝까지 쓸 때 되돌릴 자리
    return row
end

--- 이름 칸을 줄 끝까지(wide) 넓히거나 열들 왼쪽까지로 되돌린다.
function W.WideName(row, wide)
    row.name:SetPoint("RIGHT", row, "RIGHT", wide and -2 or row.nameRight, 0)
end

-- 목록 줄의 오른쪽 여백: 창 테두리 12 + 스크롤 막대 12 + 사이 4.
-- 목록 위에 열 제목 줄을 둘 때는 그 줄의 오른쪽도 이만큼 띄워야 열이 맞는다.
W.LIST_RIGHT = 28
local BAR_W = 12

--- 마우스 휠이나 오른쪽 스크롤 막대로 넘기는 목록. handlers = { fill(row, item), click(item, button, row), enter(item, row) }
--- list.rangeText 에 글자를 걸어 두면 넘길 때마다 "1-12 / 30" 을 적는다.
function W.List(parent, top, count, height, widths, handlers)
    local list = { rows = {}, offset = 0, items = {} }
    for i = 1, count do
        local row = W.ItemRow(parent, height, widths)
        row:SetPoint("TOPLEFT", top, "BOTTOMLEFT", 0, -(i - 1) * height)
        row:SetPoint("RIGHT", parent, "RIGHT", -W.LIST_RIGHT, 0)
        row:SetScript("OnClick", function(self, button)
            if self.item and handlers.click then handlers.click(self.item, button, self) end
        end)
        row:SetScript("OnEnter", function(self)
            if self.item and handlers.enter then handlers.enter(self.item, self) end
        end)
        row:SetScript("OnLeave", function() GameTooltip:Hide() end)
        row:Hide()
        list.rows[i] = row
    end

    -- 스크롤 막대: 한 화면에 다 들어가지 않을 때만 보인다. 손잡이를 끌거나 막대를 눌러 넘긴다.
    -- 세로 막대는 위가 0(맨 위 줄)이다.
    local bar = CreateFrame("Slider", nil, parent)
    bar:SetOrientation("VERTICAL")
    bar:SetWidth(BAR_W)
    bar:SetPoint("TOPLEFT", list.rows[1], "TOPRIGHT", 4, 0)
    bar:SetPoint("BOTTOMLEFT", list.rows[count], "BOTTOMRIGHT", 4, 0)
    bar:EnableMouse(true)
    bar.track = bar:CreateTexture(nil, "BACKGROUND")
    bar.track:SetAllPoints()
    bar.track:SetColorTexture(0, 0, 0, 0.45)
    bar:SetThumbTexture("Interface\\Buttons\\WHITE8X8")
    bar.thumb = bar.GetThumbTexture and bar:GetThumbTexture() or nil
    if bar.thumb then
        bar.thumb:SetVertexColor(0.85, 0.72, 0.35, 0.95)
        bar.thumb:SetSize(BAR_W - 2, 24)
    end
    bar:SetMinMaxValues(0, 0)
    bar:SetValueStep(1)
    if bar.SetObeyStepOnDrag then bar:SetObeyStepOnDrag(true) end
    bar:EnableMouseWheel(true)
    bar:SetScript("OnMouseWheel", function(_, delta) list:Scroll(delta) end)
    bar:SetScript("OnValueChanged", function(_, value)
        if list.syncing then return end          -- Paint 가 막대를 맞추는 중
        local v = math.floor((tonumber(value) or 0) + 0.5)
        if v ~= list.offset then
            list.offset = v
            list:Paint()
        end
    end)
    bar:Hide()
    list.bar = bar

    function list:Paint()
        local n, shown = #self.items, #self.rows
        local maxOffset = math.max(0, n - shown)
        if self.offset > maxOffset then self.offset = maxOffset end
        if self.offset < 0 then self.offset = 0 end
        for i, row in ipairs(self.rows) do
            local item = self.items[i + self.offset]
            row.item = item
            if item then handlers.fill(row, item) row:Show() else row:Hide() end
        end
        self.syncing = true
        if maxOffset > 0 then
            bar:SetMinMaxValues(0, maxOffset)
            bar:SetValue(self.offset)
            if bar.thumb then bar.thumb:SetHeight(math.max(16, math.floor(count * height * shown / n))) end
            bar:Show()
        else
            bar:SetMinMaxValues(0, 0)
            bar:SetValue(0)
            bar:Hide()
        end
        self.syncing = false
        if self.rangeText then self.rangeText:SetText(self:Range()) end
    end
    function list:SetItems(items)
        self.items = items or {}
        self:Paint()
    end
    function list:Scroll(delta)
        self.offset = self.offset - delta * 3
        self:Paint()
    end
    --- "1-9 / 23" (한 화면에 다 들어가면 빈 문자열).
    function list:Range()
        local n = #self.items
        if n <= #self.rows then return "" end
        return string.format("%d-%d / %d", self.offset + 1, math.min(n, self.offset + #self.rows), n)
    end
    return list
end

--- 가방 칸(또는 링크)의 아이템 툴팁 + 조작 안내 한 줄.
function W.ItemTooltip(owner, bag, slot, link, hint)
    GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
    local shown = false
    if bag and slot and GameTooltip.SetBagItem then shown = pcall(GameTooltip.SetBagItem, GameTooltip, bag, slot) end
    if not shown and link then pcall(GameTooltip.SetHyperlink, GameTooltip, link) end
    if hint then GameTooltip:AddLine(hint, 0.5, 0.8, 1, true) end
    GameTooltip:Show()
end

------------------------------------------------------------------ 층(strata·level) 도구와 기록(v0.6.13)
-- 재료 고르기 창과 가방 패널이 경매장 창 뒤로 숨는 일은 게임 안에서만 일어났다. 두 번 고친 뒤에도 그대로였다
-- (2026-12-13, 다시 시작·/reload 뒤에도). 그래서 게임 안의 실제 층을 ns.db.layerLog 에 남긴다. /reload 하거나 접속을
-- 끊으면 저장 파일에 쓰이고, 거기서 읽는다. 최근 W.LAYER_EVENTS 줄만 둔다.
W.STRATA = { "BACKGROUND", "LOW", "MEDIUM", "HIGH", "DIALOG", "FULLSCREEN", "FULLSCREEN_DIALOG", "TOOLTIP" }
local STRATA_RANK = {}
for i, s in ipairs(W.STRATA) do STRATA_RANK[s] = i end

--- strata 의 순서(BACKGROUND = 1 … TOOLTIP = 8). 모르면 0.
function W.StrataRank(s) return STRATA_RANK[s] or 0 end

--- 애드온이 만질 수 있는 프레임인가(못 만지는 창은 IsForbidden 말고는 읽기만 해도 오류).
function W.Usable(x) return type(x) == "table" and not (x.IsForbidden and x:IsForbidden()) end

--- 셈·비교할 수 있는 값이면 그대로, 아니면 nil: kind(기본 "number")가 아니거나 비밀값(ns.Secret)이면 nil.
--- 다른 창(블리자드·다른 애드온)의 위치·층·크기는 비밀값일 수 있다. 비밀값도 type 은 "number" 라서 type 만 보면
--- 지나가고, 셈하는 순간 오류가 난다(2026-12-13 층 기록: 어떤 창의 왼쪽 끝이 비밀값이라 가방 패널을 앞으로 올리기가
--- 누를 때마다 오류로 멈췄고, 패널은 층 2 그대로 경매장 뒤였다). 그런 값은 못 읽은 것으로 본다.
function W.Plain(v, kind)
    if type(v) ~= (kind or "number") or ns.Secret(v) then return nil end
    return v
end

--- 프레임 이름. 이름이 없으면 게임이 주는 경로 이름, 그것도 없으면 "?". 길면 뒤쪽 80자만.
function W.FrameName(x)
    local n = x.GetName and W.Plain(x:GetName(), "string")
    if not n and x.GetDebugName then n = W.Plain(x:GetDebugName(), "string") end
    if not n then return "?" end
    if #n > 80 then n = "…" .. n:sub(-80) end
    return n
end

--- root 와 그 안의 보이는 프레임을 limit 개까지 살펴, strata 마다 가장 높은 level 과 그 프레임을 찾는다.
--- 돌려줌: { [strata] = { level = n, frame = x } }, 살펴본 프레임 수
function W.ScanLayers(root, limit)
    local top, seen = {}, 0
    limit = limit or 4000
    local function visit(x)
        seen = seen + 1
        if seen > limit then return end
        local s, l = W.Plain(x:GetFrameStrata(), "string"), W.Plain(x:GetFrameLevel())   -- 비밀값은 건너뜀
        if s and l and (not top[s] or l > top[s].level) then
            top[s] = { level = l, frame = x }
        end
        for _, c in ipairs({ x:GetChildren() }) do
            if W.Usable(c) and c:IsShown() then visit(c) end
        end
    end
    if W.Usable(root) and root:IsShown() then visit(root) end
    return top, math.min(seen, limit)
end

--- W.ScanLayers 결과에서 가장 높은 strata(없으면 nil).
function W.TopStrata(top)
    local best
    for s in pairs(top) do
        if not best or W.StrataRank(s) > W.StrataRank(best) then best = s end
    end
    return best
end

--- 프레임의 층 숫자: "level", 게임이 맨 앞으로 올려 그려지는 층이 다르면 "level/올린 층". 비밀값은 "secret".
--- toplevel 창(경매장·가방 창)은 보일 때·누를 때 게임이 올리는데, 그 층은 frame level 과 따로다(10.2.5
--- GetRaisedFrameLevel). 2026-12-13 층 기록에서 경매장 창은 level 1 인데 level 501 패널을 덮었다.
function W.LevelText(x)
    local function say(v) return ns.Secret(v) and "secret" or tostring(v) end
    local base = x:GetFrameLevel()
    local text = say(base)
    local up = x.GetRaisedFrameLevel and x:GetRaisedFrameLevel()
    if W.Plain(up) and W.Plain(base) and up ~= base then text = text .. "/" .. up end
    return text
end

--- 프레임 하나의 층: "이름 strata level[/올린 층] [top] [fixed] [hidden]". 비밀값은 "secret".
function W.LayerLine(x, label)
    if not W.Usable(x) then return nil end
    local strata = x:GetFrameStrata()
    local parts = { label or W.FrameName(x), ns.Secret(strata) and "secret" or tostring(strata), W.LevelText(x) }
    if x.IsToplevel and x:IsToplevel() then parts[#parts + 1] = "top" end
    if x.IsFixedFrameStrata and x:IsFixedFrameStrata() then parts[#parts + 1] = "fixed" end
    if not x:IsShown() then parts[#parts + 1] = "hidden" end
    return table.concat(parts, " ")
end

W.LAYER_EVENTS = 16     -- 남기는 최근 기록 줄 수
W.SNAP_DELAY = 0.2      -- 기록한 뒤 이만큼 지나 그때의 층을 적는다(잇단 기록은 한 번만)

--- 지금 창들의 층을 ns.db.layerLog.snap 에 남긴다: 우리 창, 열린 가방 창, 경매장 창, 경매장 창 안에서 strata 마다
--- 가장 높은 프레임.
function W.SnapLayers()
    local log = ns.db and ns.db.layerLog
    if type(log) ~= "table" then return end
    local lines = {}
    local function add(x, label)
        local line = x and W.LayerLine(x, label)
        if line then lines[#lines + 1] = line end
    end
    for _, name in ipairs({ "AuctionHouseFrame", "DustFlipPanel", "DustFlipMatPicker", "DustFlipBuyRules",
        "DustFlipBagPanel", "DustFlipDEButton" }) do
        add(_G[name], name)
    end
    local BP = ns.BagPanel
    if BP and BP.opener then add(BP.opener, "opener") end
    if BP and BP.BagFrames then
        for _, bag in ipairs(BP.BagFrames()) do
            if bag:IsShown() then add(bag) end
        end
    end
    local ah = _G.AuctionHouseFrame
    if W.Usable(ah) and ah:IsShown() then
        local top, seen = W.ScanLayers(ah, 8000)
        for _, s in ipairs(W.STRATA) do
            local t = top[s]
            if t then lines[#lines + 1] = string.format("AH max %s %d %s", s, t.level, W.FrameName(t.frame)) end
        end
        lines[#lines + 1] = "AH scanned " .. seen
    end
    log.snap = lines
    log.snapAt = date("%H:%M:%S")
end

--- 층(W.SnapLayers)을 적는다. 읽다 오류가 나면 "snap error".
local function snapNow()
    local log = ns.db and ns.db.layerLog
    if type(log) ~= "table" then return end
    if not pcall(W.SnapLayers) then log.snap = { "snap error" } end
end

--- 기록 한 줄(최근 W.LAYER_EVENTS 줄)과, W.SNAP_DELAY 뒤 그때의 층(W.SnapLayers). 판이 바뀌면 지난 기록은 지운다.
--- 횟수 상한은 없다(v0.6.13 넷째 판): 접속마다 120번까지였는데, 오래 켜 둔 날 정작 패널이 숨은 때를 남기지 못했다
--- (2026-12-13: 마지막 기록 19:46:33, 숨은 스크린샷은 그 뒤). 층은 잇단 기록마다 한 번만 적는다.
function W.NoteLayer(what, detail)
    if not ns.db then return end
    local log = ns.db.layerLog
    if type(log) ~= "table" or log.version ~= ns.version then
        log = { version = ns.version, events = {} }
        ns.db.layerLog = log
    end
    local ev = log.events
    ev[#ev + 1] = date("%H:%M:%S") .. " " .. what .. (detail and (" " .. detail) or "")
    while #ev > W.LAYER_EVENTS do table.remove(ev, 1) end
    ns.Debounce("layers.snap", W.SNAP_DELAY, snapNow)
end

--- 층을 살펴볼 때인가: 재료 고르기·구매 기준 창이 열렸거나, 경매장이 열린 동안 가방 패널([DustFlip] 버튼)이 보일 때.
local function watching()
    local function shown(x) return W.Usable(x) and x:IsShown() end
    if shown(_G.DustFlipMatPicker) or shown(_G.DustFlipBuyRules) then return true end
    if not (ns.AuctionHouseOpen and ns.AuctionHouseOpen()) then return false end
    local BP = ns.BagPanel
    return shown(_G.DustFlipBagPanel) or (BP ~= nil and shown(BP.opener))
end

-- 그런 때 화면을 누르면, 게임이 누른 창을 앞으로 올린 뒤(조금 뒤) 무엇을 눌렀는지와 층을 남긴다.
local clicked
ns.On("GLOBAL_MOUSE_DOWN", function()
    if not watching() then return end
    local focus = (GetMouseFoci and (GetMouseFoci() or {})[1]) or (GetMouseFocus and GetMouseFocus())
    clicked = W.Usable(focus) and W.FrameName(focus) or "-"
    ns.Debounce("layers.click", 0.15, function() W.NoteLayer("click", clicked) end)
end)
