-- DustFlip: 처음 쓰는 사람을 위한 말풍선 사용법 안내(v0.6.16).
--
-- 경매장 패널과 가방 패널이 처음 보일 때 한 번씩 뜬다. 한 사이클(경매장에서 사기 → 가방에서 분해)에 꼭 쓰는 것만
-- 짚는다. 고른 기준은 만든 사람이 실제로 한 사이클을 돌 때 쓴 조작이다(2026-12-15: 저장된 설정, 단축바 매크로,
-- 분해 기록 4,782개). 열 때 자동 스캔은 끄고 [전체]·[매물]로 스캔, 비전 수거기 보너스 포함과 버프 잠금을 켬,
-- [다음 매물 구매]로 사고, [분해]는 단축바로 끌어 놓은 매크로로 누름.
--   경매장 패널  [매물]·[전체] 스캔 → 비전 수거기 보너스 칸 → 초록 가격과 [다음 매물 구매]
--   가방 패널    [추천 넣기] → 비전 수거기 상태와 버프 잠금 → [분해]와 단축바로 끌기
-- 말풍선은 짚는 칸과 같은 높이에서 패널 왼쪽 바깥에 뜨고(두 패널 다 화면 오른쪽에 붙는다: 경매장 패널은 경매장 창
-- 오른쪽, 가방 패널은 가방 창 왼쪽. 왼쪽에 화면이 모자라면 오른쪽), 짚는 칸에는 금색 테두리를 두른다. [다음]으로 넘기고, 마지막 단계의 [완료]로 그 패널의 안내를 끝낸다.
-- [그만 보기]는 두 패널의 안내를 모두 끝낸다. 끝낸 안내는 ns.db.guide[패널] 에 적어 다시 띄우지 않는다. 다시 보려면
-- 패널 제목 줄의 [?](그 패널), /df guide, 설정 창의 [안내 다시 보기](다음에 패널을 열 때).
-- 전투 중에는 띄우지 않는다: 전투가 시작되면 숨기고 끝나면 그 단계부터 다시 그린다. 한 번에 한 패널의 안내만 띄우고,
-- 다른 패널의 안내는 앞의 안내가 끝나거나 그 패널이 닫힌 뒤에 잇는다. 패널이 닫히면 그 안내는 끝내지 않은 채로 닫혀,
-- 다음에 열 때 처음부터 뜬다. 0.6.15 까지 쓰던 사람에게도 한 번 뜬다(새 기능을 알리려고).
local _, ns = ...
local L = ns.L
local W = ns.W

local G = { active = nil, queued = nil }
ns.Guide = G

G.WIDTH = 250       -- 말풍선 폭
G.GAP = 22          -- 패널과 말풍선 사이(화살표 자리)
G.PAD = 12          -- 말풍선 안쪽 여백
G.ARROW = 20        -- 화살표 크기
G.RING = 5          -- 짚는 칸과 금색 테두리 사이
G.DELAY = 0.3       -- 패널이 보이고 이만큼 지나 띄운다(가방 패널이 가방 창 옆에 붙은 뒤)
G.BODY_FALLBACK = 48    -- 글자 높이를 모를 때(게임 밖 테스트) 본문 높이
-- 화살표: 블리자드 신규 이용자 안내(NPE)의 화살표. 그 그림이 없는 클라이언트면 채팅 메뉴의 오른쪽 화살표를 뒤집어 쓴다.
G.ARROW_ATLAS = { left = "NPE_ArrowLeft", right = "NPE_ArrowRight" }
G.ARROW_FALLBACK = "Interface\\ChatFrame\\ChatFrameExpandArrow"

--- 패널마다: 말풍선을 둘 쪽, 패널 프레임, 단계. 단계의 at(패널)은 테두리를 두를 칸(왼쪽 위 칸, 오른쪽 아래 칸)을
--- 돌려준다. 제목·본문은 언어 파일 키다(그릴 때 읽는다).
G.PANELS = {
    ah = {
        side = "left",          -- 경매장 창 위(패널 오른쪽은 대개 화면 끝이다: Panel.lua 의 매물 툴팁도 왼쪽에 띄운다)
        frame = function() return ns.Panel and ns.Panel.frame end,
        steps = {
            { title = "GUIDE_AH_SCAN_TITLE", body = "GUIDE_AH_SCAN", at = function(f) return f.scanGear, f.scanAll end },
            { title = "GUIDE_SALV_TITLE", body = "GUIDE_AH_SALV", at = function(f) return f.salv, f.salv.label end },
            { title = "GUIDE_AH_BUY_TITLE", body = "GUIDE_AH_BUY", at = function(f) return f.buy, f.buy end },
        },
    },
    bag = {
        side = "left",
        frame = function() return ns.BagPanel and ns.BagPanel.frame end,
        steps = {
            { title = "GUIDE_BAG_ADD_TITLE", body = "GUIDE_BAG_ADD", at = function(f) return f.addWin, f.addWin end },
            { title = "GUIDE_SALV_TITLE", body = "GUIDE_BAG_SALV",
                at = function(f) return f.salvIcon, f.requireBuff.label end },
            { title = "GUIDE_BAG_DE_TITLE", body = "GUIDE_BAG_DE", at = function(f) return f.deMacro, f.deSlot end },
        },
    },
}
G.ORDER = { "ah", "bag" }

------------------------------------------------------------------ 상태
local function guideDB()
    if type(ns.db.guide) ~= "table" then ns.db.guide = {} end
    return ns.db.guide
end

--- 그 패널의 안내를 끝냈는가(다시 띄우지 않음).
function G.Seen(key) return guideDB()[key] == true end

local function mark(key) guideDB()[key] = true end

--- 그 패널이 화면에 보이는가(경매장 패널은 경매장 창이 닫히면 IsShown 이 참이어도 안 보인다).
--- @return boolean, Frame|nil
function G.PanelShown(key)
    local spec = G.PANELS[key]
    local f = spec and spec.frame()
    if not f then return false, nil end
    local v = f.IsVisible and f:IsVisible()
    if v == nil then v = f:IsShown() end
    return v == true, f
end

------------------------------------------------------------------ 자리
--- 글자 높이: 줄바꿈된 여러 줄 전체(GetStringHeight 와 GetHeight 중 큰 쪽, 폭을 정한 글자는 둘 다 여러 줄을 잰다).
--- 모르면 fallback.
local function textHeight(fs, fallback)
    local best = 0
    for _, get in ipairs({ fs.GetStringHeight, fs.GetHeight }) do
        local h = get and W.Plain(get(fs))
        if h and h > best then best = h end
    end
    return best > 0 and best or fallback
end

--- 그 칸의 크기 비율(모르면 1).
local function scaleOf(r)
    return r.GetEffectiveScale and W.Plain(r:GetEffectiveScale()) or 1
end

--- 세로 중심(화면 단위). 모르면(비밀값, 아직 배치 전) nil.
local function centerY(r)
    if not (r and r.GetCenter) then return nil end
    local _, y = r:GetCenter()
    y = W.Plain(y)
    if not y then return nil end
    return y * scaleOf(r)
end

--- 왼쪽·오른쪽 끝(화면 단위). 모르면 nil.
local function edges(r)
    if not (r and r.GetLeft and r.GetRight) then return nil end
    local l, rt = W.Plain(r:GetLeft()), W.Plain(r:GetRight())
    if not (l and rt) then return nil end
    local s = scaleOf(r)
    return l * s, rt * s
end

--- 말풍선을 둘 쪽: 패널에 정한 쪽에 화면이 모자라면 반대쪽(양쪽 다 모자라면 정한 쪽, 화면 안으로 밀린다).
--- 가방 패널을 화면 왼쪽 끝으로 옮겨 두었으면 오른쪽에 뜬다.
function G.Side(preferred, panel, f)
    local l, r = edges(panel)
    local _, screen = edges(UIParent)
    if not (l and r and screen) then return preferred end
    local need = (G.GAP + G.WIDTH) * scaleOf(f)
    local fits = { right = r + need <= screen, left = l - need >= 0 }
    if fits[preferred] then return preferred end
    local other = preferred == "right" and "left" or "right"
    return fits[other] and other or preferred
end

--- 화살표를 칠한다: dir = 가리키는 쪽("left" ◀ 말풍선이 패널 오른쪽에 있을 때, "right" ▶).
local function paintArrow(tex, dir)
    local name = G.ARROW_ATLAS[dir]
    local atlas = C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(name)
    if atlas and tex.SetAtlas then
        tex:SetAtlas(name)
        tex:SetVertexColor(1, 1, 1)
    else
        tex:SetTexture(G.ARROW_FALLBACK)
        if dir == "left" then tex:SetTexCoord(1, 0, 0, 1) else tex:SetTexCoord(0, 1, 0, 1) end
        tex:SetVertexColor(1, 0.82, 0)
    end
    tex.dir = dir
end

------------------------------------------------------------------ 말풍선
function G.Create()
    if G.frame then return G.frame end
    local f = CreateFrame("Frame", "DustFlipGuide", UIParent)
    f:SetFrameStrata("DIALOG")           -- 경매장·가방 패널과 그 위 작은 창보다 위
    f:SetToplevel(true)
    f:SetClampedToScreen(true)
    f:EnableMouse(true)                  -- 말풍선을 눌러도 뒤로 새지 않게
    f:SetWidth(G.WIDTH)
    f.bg = f:CreateTexture(nil, "BACKGROUND")
    f.bg:SetAllPoints()
    f.bg:SetColorTexture(0.04, 0.04, 0.06, 0.94)
    f.border = W.Outline(f, 2, 1, 0.82, 0, 1)
    f.border:SetShown(true)
    f.count = W.Text(f, "GameFontDisableSmall", "RIGHT")
    f.count:SetPoint("TOPRIGHT", -G.PAD, -G.PAD)
    f.title = W.Text(f, "GameFontNormal")
    f.title:SetPoint("TOPLEFT", G.PAD, -G.PAD)
    f.title:SetPoint("RIGHT", f.count, "LEFT", -6, 0)
    f.body = W.Text(f, "GameFontHighlightSmall")
    f.body:SetPoint("TOPLEFT", f.title, "BOTTOMLEFT", 0, -6)
    f.body:SetWidth(G.WIDTH - 2 * G.PAD)
    f.body:SetWordWrap(true)
    f.nextBtn = W.Button(f, L.GUIDE_NEXT, 60, 20, function() G.Next() end)
    f.nextBtn:SetPoint("BOTTOMRIGHT", -(G.PAD - 2), G.PAD - 4)
    f.stopBtn = W.FitButton(W.Button(f, L.GUIDE_STOP, 70, 20, function() G.StopAll() end), 60)
    f.stopBtn:SetPoint("BOTTOMLEFT", G.PAD - 2, G.PAD - 4)
    f.arrow = f:CreateTexture(nil, "OVERLAY")
    f.arrow:SetSize(G.ARROW, G.ARROW)
    f:Hide()
    -- 짚는 칸의 금색 테두리: 마우스를 받지 않아 칸을 그대로 누를 수 있다.
    local ring = CreateFrame("Frame", "DustFlipGuideRing", UIParent)
    ring:SetFrameStrata("DIALOG")
    ring.border = W.Outline(ring, 2, 1, 0.82, 0, 1)
    ring.border:SetShown(true)
    ring:Hide()
    f.ring = ring
    G.frame = f
    return f
end

--- 말풍선과 테두리를 숨긴다(안내는 그대로: 전투가 끝나면 다시 그린다).
function G.Hide()
    local f = G.frame
    if not f then return end
    f:Hide()
    f.ring:Hide()
end

--- 지금 단계를 그린다. 패널이 안 보이거나 전투 중이면 숨기기만 한다.
function G.Paint()
    local a = G.active
    if not a then G.Hide() return end
    local spec = G.PANELS[a.key]
    local shown, panel = G.PanelShown(a.key)
    if not shown or ns.Combat() then G.Hide() return end
    local step = spec.steps[a.step]
    local first, last = step.at(panel)
    if not first then G.Hide() return end
    local f = G.Create()
    f.title:SetText(L[step.title])
    f.body:SetText(L[step.body])
    f.count:SetText(string.format(L.GUIDE_STEP_FMT, a.step, #spec.steps))
    f.nextBtn:SetText(a.step < #spec.steps and L.GUIDE_NEXT or L.GUIDE_DONE)
    W.FitButton(f.nextBtn, 60)
    f:SetHeight(math.floor(G.PAD + 14 + 6 + textHeight(f.body, G.BODY_FALLBACK) + 10 + 20 + G.PAD - 4 + 0.5))

    local ring = f.ring
    ring:ClearAllPoints()
    ring:SetPoint("TOPLEFT", first, "TOPLEFT", -G.RING, G.RING)
    ring:SetPoint("BOTTOMRIGHT", last or first, "BOTTOMRIGHT", G.RING, -G.RING)
    ring:Show()

    -- 말풍선은 패널 바깥, 짚는 칸과 같은 높이(화면 단위로 잰 차이를 말풍선 단위로 바꾼다)
    local dy = 0
    local py, ty = centerY(panel), centerY(first)
    local s = scaleOf(f)
    if py and ty and s > 0 then dy = (ty - py) / s end
    local side = G.Side(spec.side, panel, f)
    f:ClearAllPoints()
    f.arrow:ClearAllPoints()
    if side == "right" then
        f:SetPoint("LEFT", panel, "RIGHT", G.GAP, dy)
        f.arrow:SetPoint("RIGHT", f, "LEFT", -1, 0)
        paintArrow(f.arrow, "left")
    else
        f:SetPoint("RIGHT", panel, "LEFT", -G.GAP, dy)
        f.arrow:SetPoint("LEFT", f, "RIGHT", 1, 0)
        paintArrow(f.arrow, "right")
    end
    f.side = side
    f:Show()
    f:Raise()
end

------------------------------------------------------------------ 흐름
--- 그 패널의 안내를 처음 단계부터 띄운다(패널이 보일 때만). [?]는 끝낸 안내도 다시 띄운다.
--- @return boolean 띄웠는가
function G.Start(key)
    if not G.PANELS[key] or not G.PanelShown(key) then return false end
    G.active = { key = key, step = 1 }
    if G.queued == key then G.queued = nil end
    G.Paint()
    return true
end

--- 패널이 보였다: 끝내지 않은 안내면 조금 뒤에 띄운다. 다른 패널의 안내가 떠 있으면 그것이 끝난 뒤로 미루고,
--- 전투 중이면 전투가 끝난 뒤로 미룬다.
--- (경매장에서 가방을 열면 두 패널이 함께 보인다: 먼저 뜬 안내가 끝나면 다른 패널의 안내를 잇는다.)
function G.Maybe(key)
    if not G.PANELS[key] or G.Seen(key) then return end
    local function busy()
        if not G.active then return false end
        if G.active.key ~= key then G.queued = key end
        return true
    end
    if busy() then return end
    C_Timer.After(G.DELAY, function()
        if G.Seen(key) or busy() then return end
        if ns.Combat() then G.queued = key return end
        G.Start(key)
    end)
end

--- 기다리던 다른 패널의 안내를 잇는다(except 패널은 빼고).
local function resume(except)
    local q = G.queued
    G.queued = nil
    if q and q ~= except then G.Maybe(q) end
end

--- 다음 단계로. 마지막 단계였으면 그 패널의 안내를 끝낸다([완료]).
function G.Next()
    local a = G.active
    if not a then return end
    if a.step < #G.PANELS[a.key].steps then
        a.step = a.step + 1
        G.Paint()
    else
        G.Stop(true)
    end
end

--- 안내를 닫는다. done 이면 그 패널의 안내를 끝낸 것으로 적는다. 기다리던 다른 패널의 안내가 있으면 잇는다.
function G.Stop(done)
    local a = G.active
    G.active = nil
    G.Hide()
    if a and done then mark(a.key) end
    resume(a and a.key)
end

--- [그만 보기]: 두 패널의 안내를 모두 끝낸다. [?]로 다시 볼 수 있다고 알린다.
function G.StopAll()
    for _, key in ipairs(G.ORDER) do mark(key) end
    G.queued = nil
    G.Stop(true)
    ns.Print(L.GUIDE_STOPPED)
end

--- 설정 창 [안내 다시 보기]: 끝낸 안내를 지운다. 다음에 패널을 열면 처음부터 뜬다.
function G.Reset()
    G.queued = nil
    G.Stop(false)
    ns.db.guide = {}
    ns.Print(L.GUIDE_RESET_DONE)
end

--- /df guide: 끝낸 안내를 지우고, 보이는 패널의 안내를 바로 띄운다(경매장 패널 먼저, 가방 패널은 그 뒤에 이어서).
--- 보이는 패널이 없으면 다음에 열 때 뜬다고 알린다.
function G.Command()
    G.queued = nil
    G.Stop(false)
    ns.db.guide = {}
    local started = false
    for _, key in ipairs(G.ORDER) do
        if G.PanelShown(key) then
            if not started then started = G.Start(key) else G.queued = key end
        end
    end
    if not started then ns.Print(L.GUIDE_RESET_DONE) end
end

--- 패널이 닫혔다: 그 패널의 안내를 닫는다(끝낸 것으로 적지 않아, 다음에 열면 처음부터). 기다리던 다른 패널의 안내를 잇는다.
function G.OnPanelHide(key)
    if G.active and G.active.key == key then
        G.active = nil
        G.Hide()
        resume(key)
    end
end

--- 패널 제목 줄의 [?] 버튼: 누르면 그 패널의 안내를 처음부터(끝낸 안내도).
function G.HelpButton(panel, key)
    local b = W.Button(panel, "?", 22, 18, function() G.Start(key) end)
    if panel.CloseButton then
        b:SetPoint("RIGHT", panel.CloseButton, "LEFT", -2, 0)
    else
        b:SetPoint("TOPRIGHT", -30, -3)
    end
    W.Tip(b, L.GUIDE_BTN_TITLE)
    return b
end

------------------------------------------------------------------ 전투
ns.On("PLAYER_REGEN_DISABLED", function() if G.active then G.Hide() end end)
ns.On("PLAYER_REGEN_ENABLED", function()
    if G.active then
        G.Paint()
    else
        resume(nil)
    end
end)
