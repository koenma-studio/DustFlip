-- DustFlip: 설정 창(ESC → 옵션 → 애드온 → DustFlip). /df options 로도 연다.
local _, ns = ...
local L = ns.L
local W = ns.W

local O = {}
ns.Options = O

------------------------------------------------------------------ 언어(v0.6.17)
-- 처음엔 게임 언어를 따른다(자동, ns.db.lang = nil). 설정 창 오른쪽 위 버튼을 누르면 고르는 목록이 뜨고, 고르면
-- 저장한 뒤 UI 다시 불러오기를 묻는다(이미 만든 창의 글은 다시 불러와야 바뀐다). /df lang 도 같은 길로 온다.
-- 묻는 창은 지금 언어로 쓴다: 잘못 고른 언어라도 지금 읽는 글로 [나중에]를 누를 수 있게.

--- 버튼 글: "언어 / Language: 자동 (한국어)". 못 읽는 언어로 바꿨어도 찾을 수 있게 영어 낱말을 함께 적는다.
function O.LangButtonText()
    local head = L.OPT_LANG
    if head ~= "Language" then head = head .. " / Language" end
    return head .. ": " .. ns.LanguageLabel(ns.db.lang)
end

--- 언어를 고른다. setting: 언어 코드, nil = 자동(게임 언어). 다시 불러와야 바뀌면 true.
function O.PickLanguage(setting)
    ns.db.lang = setting
    if O.langBtn then O.langBtn:Sync() end
    local name = ns.LanguageLabel(setting)
    if ns.KnownLanguage(setting or ns.clientLanguage) == ns.language then
        ns.Print(string.format(L.LANG_NOW_FMT, name))
        return false
    end
    ns.Print(string.format(L.LANG_SET_FMT, name))
    if StaticPopup_Show and StaticPopupDialogs then
        local d = StaticPopupDialogs.DUSTFLIP_RELOAD
        if not d then
            d = { text = "%s", timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
                OnAccept = function() if ReloadUI then ReloadUI() end end }
            StaticPopupDialogs.DUSTFLIP_RELOAD = d
        end
        d.button1, d.button2 = L.BTN_RELOAD, L.BTN_LATER
        StaticPopup_Show("DUSTFLIP_RELOAD", string.format(L.LANG_APPLY_FMT, name))
    end
    return true
end

-- 고르는 목록: 자동 + 언어 파일이 있는 언어(그 언어로 적은 이름). 지금 값에 체크 표시.
local menu
local MENU_ROW, MENU_PAD = 20, 6

local function hideMenu()
    if menu then menu:Hide() end
end

local function menuText(setting)
    if setting == nil then return string.format(L.LANG_AUTO_FMT, ns.LanguageName(ns.clientLanguage)) end
    return ns.LanguageName(setting)
end

local function menuRow(m, i)
    local r = m.rows[i]
    if r then return r end
    r = CreateFrame("Button", nil, m)
    r:SetHeight(MENU_ROW)
    r:SetPoint("TOPLEFT", MENU_PAD, -MENU_PAD - (i - 1) * MENU_ROW)
    r:SetPoint("RIGHT", m, "RIGHT", -MENU_PAD, 0)
    r:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
    r.check = r:CreateTexture(nil, "OVERLAY")
    r.check:SetSize(14, 14)
    r.check:SetPoint("LEFT", 2, 0)
    r.check:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
    r.text = W.Text(r, "GameFontHighlightSmall")
    r.text:SetPoint("LEFT", 20, 0)
    r:SetScript("OnClick", function(self)
        hideMenu()
        O.PickLanguage(self.code or nil)
    end)
    m.rows[i] = r
    return r
end

--- 목록을 owner(언어 버튼) 아래에 연다. 열려 있으면 닫는다.
function O.ToggleLangMenu(owner)
    if menu and menu:IsShown() then
        menu:Hide()
        return
    end
    if not menu then
        menu = CreateFrame("Frame", "DustFlipLangMenu", UIParent)
        menu:SetFrameStrata("FULLSCREEN_DIALOG")     -- 설정 창 위
        menu:SetToplevel(true)
        menu:SetClampedToScreen(true)
        menu:EnableMouse(true)
        menu.bg = menu:CreateTexture(nil, "BACKGROUND")
        menu.bg:SetAllPoints()
        menu.bg:SetColorTexture(0.04, 0.04, 0.06, 0.96)
        menu.border = W.Outline(menu, 1, 0.6, 0.6, 0.6, 1)
        menu.border:SetShown(true)
        menu.rows = {}
        menu:Hide()
        O.langMenu = menu
    end
    local list = { false }                           -- false = 자동
    for _, l in ipairs(ns.LANGUAGES) do
        if ns.LOCALES[l.code] then list[#list + 1] = l.code end
    end
    local width = 120
    for i, setting in ipairs(list) do
        local r = menuRow(menu, i)
        r.code = setting                             -- 언어 코드, false = 자동
        r.text:SetText(menuText(setting or nil))
        r.check:SetShown(ns.db.lang == (setting or nil))
        r:Show()
        local tw = tonumber(r.text.GetStringWidth and r.text:GetStringWidth())
        if tw then width = math.max(width, math.ceil(tw) + 28) end
    end
    for i = #list + 1, #menu.rows do menu.rows[i]:Hide() end
    menu:SetSize(width + 2 * MENU_PAD, #list * MENU_ROW + 2 * MENU_PAD)
    menu:ClearAllPoints()
    menu:SetPoint("TOPRIGHT", owner, "BOTTOMRIGHT", 0, -2)
    menu.owner = owner
    menu:Show()
end

-- 목록 밖을 누르면 닫는다(버튼을 누르면 버튼이 닫는다).
ns.On("GLOBAL_MOUSE_DOWN", function()
    if not (menu and menu:IsShown()) then return end
    if menu:IsMouseOver() or (menu.owner and menu.owner:IsMouseOver()) then return end
    menu:Hide()
end)

--- 버튼을 누를 때마다 다음 값으로 바뀌는 선택 버튼.
local function cycler(parent, width, label, title, tip, onClick)
    local b = W.Button(parent, "", width, 22, function(self) onClick() self:Sync() end)
    b.Sync = function(self) self:SetText(label()) end
    W.Tip(b, title, tip)
    b:Sync()
    return b
end

O.PAD = 16             -- 창 가장자리(px)
O.GAP = 24             -- 두 열 사이
O.WIDTH = 600          -- 창 폭을 아직 모를 때(처음 보이기 전) 쓰는 폭
O.CHECK_W = 25         -- 체크 칸(24) + 글 앞 틈(1): 체크 칸 글은 열 폭에서 이만큼 뺀 폭 안에서 감긴다
O.CHECK_TEXT_Y = 5     -- 체크 칸 위 끝에서 글 첫 줄 위 끝까지: 한 줄이면 체크 칸 가운데
O.STEP_W = 96          -- 숫자 칸([-] 25% [+]) 폭: 글은 그 오른쪽에서 열 폭 안에 감긴다

--- 글 높이: 줄이 감기면 여러 줄 전체(GetStringHeight 와 GetHeight 중 큰 쪽). 모르면 fallback.
local function textHeight(fs, fallback)
    local best = 0
    for _, get in ipairs({ fs.GetStringHeight, fs.GetHeight }) do
        local h = type(get) == "function" and W.Plain(get(fs))
        if h and h > best then best = h end
    end
    return best > 0 and best or fallback
end

--- 글 폭(px). 모르면 0.
local function textWidth(fs)
    return W.Plain(fs:GetStringWidth()) or 0
end

--- 한 열을 위(y)에서부터 차례로 놓는다. 체크 칸·제목 글은 열 폭 안에서 감기고, 줄 높이는 감긴 글을 따른다.
local function layoutColumn(items, x, width, y)
    for _, it in ipairs(items) do
        y = y - (it.before or 0)
        if it.quality then
            -- 등급 줄: [이름:] [x]고급 [x]희귀 [x]영웅. 열 폭에 안 들어가면 칸 셋은 다음 줄로.
            local q = it.quality
            q.label:ClearAllPoints()
            q.label:SetPoint("TOPLEFT", x + it.dx, y - 6)
            local need = textWidth(q.label)
            for i, c in ipairs(q.checks) do need = need + (i == 1 and 4 or 8) + O.CHECK_W + textWidth(c.label) end
            local oneRow = need <= width - it.dx
            for i, c in ipairs(q.checks) do
                c:ClearAllPoints()
                if i == 1 and not oneRow then
                    c:SetPoint("TOPLEFT", x + it.dx, y - 22)
                else
                    c:SetPoint("LEFT", i == 1 and q.label or q.checks[i - 1].label, "RIGHT", i == 1 and 4 or 8, -1)
                end
            end
            y = y - (oneRow and 26 or 48)
        elseif it.buttons then
            -- 버튼 줄: 열 폭에 안 들어가면 다음 버튼은 아래 줄로
            local bx = 0
            for i, b in ipairs(it.buttons) do
                local bw = W.Plain(b:GetWidth()) or 0
                if i > 1 and bx + 4 + bw > width - it.dx then
                    y, bx = y - 28, 0
                elseif i > 1 then
                    bx = bx + 4
                end
                b:ClearAllPoints()
                b:SetPoint("TOPLEFT", x + it.dx + bx, y)
                bx = bx + bw
            end
            y = y - 28
        else
            it.region:ClearAllPoints()
            it.region:SetPoint("TOPLEFT", x + it.dx, y)
            local h = it.minH
            if it.text then
                it.text:SetWidth(math.max(40, width - it.dx - (it.textX or 0)))
                h = math.max(h, (it.textY or 0) + textHeight(it.text, 12) + 9)
            end
            y = y - h
        end
    end
    return y
end

--- 설정 창의 자리(v0.6.17): 제목·설명 아래에서 두 열이 창 폭을 반씩 나눈다. 창이 보일 때와 크기가 바뀔 때.
function O.Layout(p)
    p = p or O.panel
    if not (p and p.dfCols) then return end
    local w = W.Plain(p:GetWidth())
    if not w or w < 300 then w = O.WIDTH end
    local colW = math.floor((w - 2 * O.PAD - O.GAP) / 2)
    p.dfSub:SetWidth(w - 2 * O.PAD)
    local top = O.PAD + textHeight(p.dfTitle, 16) + 6 + textHeight(p.dfSub, 12) + 14
    local y = -math.max(70, math.ceil(top))
    layoutColumn(p.dfCols[1], O.PAD, colW, y)
    layoutColumn(p.dfCols[2], O.PAD + colW + O.GAP, colW, y)
end

function O.Create()
    if O.panel then return O.panel end
    local p = CreateFrame("Frame", "DustFlipOptions", UIParent)
    p.name = "DustFlip"
    p:Hide()

    local title = W.Text(p, "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 16, -16)
    title:SetText("DustFlip " .. (ns.version or ""))
    local sub = W.Text(p, "GameFontHighlightSmall")
    sub:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -6)     -- 폭은 O.Layout 이 창 폭에 맞춘다
    sub:SetWordWrap(true)
    sub:SetText(L.OPT_SUB)

    local syncs = {}
    -- 언어(v0.6.17): 오른쪽 위. 누르면 고르는 목록(위).
    O.langBtn = W.Button(p, "", 120, 22, function(self) O.ToggleLangMenu(self) end)
    O.langBtn:SetPoint("TOPRIGHT", -16, -14)
    O.langBtn.Sync = function(self)
        self:SetText(O.LangButtonText())
        W.FitButton(self, 120)
    end
    W.Tip(O.langBtn, L.OPT_LANG, L.LANG_TIP)
    O.langBtn:Sync()
    syncs[#syncs + 1] = O.langBtn
    p:SetScript("OnHide", hideMenu)
    -- 두 열(v0.6.17): 창 폭을 반씩 나눠 쓰고, 체크 칸 글은 자기 열 안에서 줄을 바꾼다. 자리는 창이 보일 때와 크기가
    -- 바뀔 때 O.Layout 이 정한다. 0.6.16 은 오른쪽 열을 x = 320 에 두고 글 폭을 정하지 않아, 영어로 바꾸면 왼쪽 열의
    -- 긴 글이 오른쪽 열 글을 덮고 오른쪽 열 글은 창 밖으로 나갔다(2026-12-15 사용자 스크린샷).
    local cols = { {}, {} }
    local cur = cols[1]
    local function add(item)
        cur[#cur + 1] = item
        return item
    end
    local function section(text, before)
        local fs = W.Text(p, "GameFontNormal")
        fs:SetText(text)
        fs:SetWordWrap(true)
        add({ region = fs, text = fs, dx = 0, minH = 24, before = before })
    end
    local function check(label, get, set, tip)
        local c = W.Check(p, label, get, set, tip)
        c.label:ClearAllPoints()
        c.label:SetPoint("TOPLEFT", c, "TOPRIGHT", 1, -O.CHECK_TEXT_Y)   -- 한 줄이면 체크 칸 가운데, 길면 아래로 감긴다
        c.label:SetWordWrap(true)
        add({ region = c, text = c.label, dx = 4, textX = O.CHECK_W, textY = O.CHECK_TEXT_Y, minH = 26 })
        syncs[#syncs + 1] = c
        return c
    end
    local function place(frame, synced, before)
        add({ region = frame, dx = 8, minH = 28, before = before })
        if synced then syncs[#syncs + 1] = frame end
        return frame
    end

    -- 왼쪽 열 맨 위: 재료 판매(v0.6.24, 새 설정은 위에). 판매 탭 낚시 매물 막기 칸과 기준 %([-] 50% [+]). 재료 고르기
    -- 창 맨 위에도 같은 칸이 있다(같은 설정, SG.StepperOpts).
    local SG = ns.SellGuard
    section(L.OPT_SEC_SELL)
    O.baitCheck = check(L.OPT_BAIT, function() return SG.Enabled() end, function(v) SG.SetEnabled(v) end,
        function() return SG.CheckTip() end)
    O.baitDrop = W.Stepper(p, O.STEP_W, SG.StepperOpts())
    O.baitDrop.label = W.Text(p, "GameFontHighlightSmall")
    O.baitDrop.label:SetPoint("TOPLEFT", O.baitDrop, "TOPRIGHT", 4, -O.CHECK_TEXT_Y)
    O.baitDrop.label:SetWordWrap(true)
    O.baitDrop.label:SetText(L.OPT_BAIT_DROP)
    add({ region = O.baitDrop, text = O.baitDrop.label, dx = 4 + O.CHECK_W, textX = O.STEP_W + 4,
        textY = O.CHECK_TEXT_Y, minH = 26 })
    syncs[#syncs + 1] = O.baitDrop

    -- 왼쪽 열: 시세와 기대값
    section(L.OPT_SEC_PRICES, 6)
    check(L.OPT_AUTOSCAN, function() return ns.db.autoScan end,
        function(v) ns.db.autoScan = v ns.Fire("DF_PRICES") end, L.OPT_AUTOSCAN_TIP)
    local method = cycler(p, 230, function() return string.format(L.OPT_METHOD_FMT, ns.Prices.MethodName()) end,
        L.OPT_METHOD_TIP_TITLE, function() return ns.Prices.MethodTip() end, function() ns.Prices.CycleMethod() end)
    local methodSync = method.Sync
    method.Sync = function(self)
        methodSync(self)
        W.FitButton(self, 230)
    end
    place(method, true)
    check(ns.Disenchant.SalvagerTag(14) .. L.OPT_SALVAGER, function() return ns.db.salvager end,
        function(v) ns.Valuation.SetSalvager(v) end, L.OPT_SALVAGER_TIP)
    check(L.OPT_SPIKE, function() return ns.Prices.GuardOn() end, function(v) ns.Prices.SetGuard(v) end, L.OPT_SPIKE_TIP)
    -- 경매장 이득 매물 등급: 고급·희귀·영웅(경매장 패널의 칸과 같다). 한 줄에 안 들어가면 칸 셋은 다음 줄로.
    local quality = { label = W.Text(p, "GameFontHighlightSmall"), checks = {} }
    quality.label:SetText(L.OPT_QUALITY)
    for q = 2, 4 do
        local key = ns.Valuation.QUALITY_KEY[q]
        local c = W.Check(p, ns.QualityName(q, true), function() return ns.db.ahQuality[key] end,
            function(v) ns.db.ahQuality[key] = v ns.Fire("DF_DEALS") end, L.QUALITY_TIP)
        quality.checks[#quality.checks + 1] = c
        syncs[#syncs + 1] = c
    end
    add({ quality = quality, dx = 8 })
    check(L.OPT_NEUTRAL, function() return ns.db.sellHouse == "neutral" end,
        function(v) ns.db.sellHouse = v and "neutral" or "faction" ns.Fire("DF_PRICES") end, L.OPT_NEUTRAL_TIP)
    check(L.OPT_BUDGET_GOLD, function() return not ns.Buy.FixedBudget() end,
        function(v) ns.db.budgetMode = v and "gold" or "fixed" ns.Fire("DF_BUY") end, L.OPT_BUDGET_GOLD_TIP)
    -- 날짜별 재료 시세(v0.6.13): 요일·추세를 보고 사용자가 판단한다(값은 고치지 않는다). 창은 이 설정 창 위에 뜬다.
    O.trendBtn = W.FitButton(W.Button(p, L.BTN_TREND, 130, 22, function() ns.TrendFrame.Toggle(true) end), 130)
    W.Tip(O.trendBtn, L.BTN_TREND, L.BTN_TREND_TIP)
    place(O.trendBtn, false, 4)

    -- 오른쪽 열: 분해와 화면
    cur = cols[2]
    section(L.OPT_SEC_DE)
    check(L.OPT_ALTCLICK, function() return ns.db.altClick end, function(v) ns.db.altClick = v end, L.OPT_ALTCLICK_TIP)
    check(L.OPT_AUTOOPEN, function() return ns.db.autoOpenQueue end, function(v) ns.db.autoOpenQueue = v end)
    check(L.OPT_EQUIPSET, function() return ns.db.protectEquipSets end, function(v) ns.db.protectEquipSets = v end)
    check(L.CHK_REQUIRE_BUFF, function() return ns.db.deRequireBuff end,
        function(v) ns.db.deRequireBuff = v ns.Fire("DF_PROTECT") end, L.CHK_REQUIRE_BUFF_TIP)
    section(L.OPT_SEC_UI, 6)
    check(L.OPT_TOOLTIP, function() return ns.db.tooltip.enabled end, function(v) ns.db.tooltip.enabled = v end)
    check(L.OPT_OVERLAY, function() return ns.db.overlay.enabled end,
        function(v) ns.db.overlay.enabled = v ns.Fire("DF_OVERLAY") end)
    check(L.OPT_BAGPANEL, function() return ns.db.bagPanel.shown end, function(v) ns.BagPanel.SetEnabled(v) end)
    check(L.OPT_BAGMARKS, function() return ns.db.bagMarks end, function(v) ns.BagPanel.SetMarks(v) end, L.OPT_BAGMARKS_TIP)
    check(L.OPT_AHPANEL, function() return ns.db.panel.shown end, function(v) ns.Panel.Toggle(v) end)
    local b1 = W.FitButton(W.Button(p, L.BTN_BAG_PANEL, 90, 22, function() ns.BagPanel.Toggle() end), 90)
    local b2 = W.FitButton(W.Button(p, L.BTN_PROTECT_LIST, 90, 22, function() ns.ProtectFrame.Toggle() end), 90)
    add({ buttons = { b1, b2 }, dx = 6, before = 8 })
    -- 사용법 안내(v0.6.16): 끝낸 안내를 지워, 다음에 경매장·가방 패널을 열면 처음부터 다시 뜬다.
    O.guideBtn = W.FitButton(W.Button(p, L.BTN_GUIDE_RESET, 90, 22, function()
        if ns.Guide then ns.Guide.Reset() end
    end), 90)
    add({ buttons = { O.guideBtn }, dx = 6 })

    p.dfTitle, p.dfSub, p.dfCols = title, sub, cols   -- 설정 창(게임 프레임)의 키와 겹치지 않게 df
    p:SetScript("OnShow", function(self)
        for _, s in ipairs(syncs) do s:Sync() end
        O.Layout(self)
    end)
    p:SetScript("OnSizeChanged", function(self) O.Layout(self) end)
    O.Layout(p)

    if Settings and Settings.RegisterCanvasLayoutCategory and Settings.RegisterAddOnCategory then
        local ok, cat = pcall(Settings.RegisterCanvasLayoutCategory, p, "DustFlip")
        if ok and cat then
            pcall(Settings.RegisterAddOnCategory, cat)
            O.category = cat
        end
    elseif InterfaceOptions_AddCategory then
        InterfaceOptions_AddCategory(p)
    end
    O.panel = p
    return p
end

function O.Open()
    local p = O.Create()
    local cat = O.category
    if cat and Settings and Settings.OpenToCategory then
        local id = (cat.GetID and cat:GetID()) or cat.ID
        if pcall(Settings.OpenToCategory, id) then return end
    end
    if InterfaceOptionsFrame_OpenToCategory then
        InterfaceOptionsFrame_OpenToCategory(p)
        InterfaceOptionsFrame_OpenToCategory(p)
    end
end
