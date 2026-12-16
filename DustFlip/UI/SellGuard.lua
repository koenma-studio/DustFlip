-- DustFlip: 기본 경매장 [판매] 탭의 낚시 매물 막기(v0.6.24).
--
-- 2026-12-16: 재료를 취소했다 다시 올리기를 되풀이하던 중 누군가 아주 싼 값에 1개를 올렸고, 그 값에 다시 올린 물량을
-- 그 사람이 싸게 사 갔다. 기본 [판매] 탭은 검색 답이 오면 가격 칸을 가장 싼 매물 값으로 채운다(블리자드
-- UpdatePriceSelection: 첫 검색 결과의 unitPrice, 깎지 않음). 같은 값이면 나중 매물이 먼저 팔린다. 그래서 가방에서
-- 오른쪽 클릭하고 바로 판매 버튼을 누르면 낚시 매물 값 그대로 올라간다.
-- 막기: 올릴 가격이 이 경매장의 스캔 최저가보다 기준(ns.db.sellGuard.drop, 기본 50%) 이상 낮으면 판매 버튼을
--   SG.HOLD(3)초 동안 빨간 칸으로 덮어 누르지 못하게 하고 남은 초를 적는다. 마우스를 올리면 두 값과 기준을 보여 준다.
--   가격을 고치면 바로 풀리고, 시간이 지나면 그대로 누를 수 있다. 가방에서 새로 넣으면(다음 묶음) 다시 센다.
--   끄기·기준: 설정 창 맨 위 "재료 판매"(ns.db.sellGuard.enabled, drop: SG.MIN~SG.MAX %). 블리자드 버튼·가격 칸·창에는
--   값을 쓰지 않는다(버튼 위에 칸을 얹고 함수 뒤에 끼어들 뿐).
-- 스캔 최저가: 이 경매장(ns.House.Key)에서 최근 SG.SPAN(24시간) 안에 한 스캔들의 최저가 중앙값(P.Baseline 의 시간 가중,
--   스캔마다 최대 6시간). 마지막 스캔이 그 낚시 매물을 최저가로 잡았어도 앞 스캔들이 있으면 흔들리지 않는다. 그 안에 스캔이
--   없으면 보지 않는다. P.Baseline 에 이력을 통째로 주면(급등 상한의 "평소 시세") 며칠 쉬었다 와도 지난 시세가 기준으로
--   남는다: 2026-12-11~16 스캔 401번을 되짚으니 40%에서 39번을 막았고 38번이 실제 시세 하락이었다(하루 안 스캔만: 6번).
--   기본 50%: 사용자가 낚시로 느낀 것은 2026-12-15 밤 영원의 정수 4.50g → 1.50g(67% 낮음) 한 번뿐. 스캔 기록에서 가장 싼
--   값이 하위 10% 평균보다 10% 넘게 낮던 두 건(35%, 30% 낮음)은 싸게 팔려는 단순 하락으로 봤다. 하루 안 스캔으로
--   되짚으면(374번) 막는 수: 25% 20번, 30% 15번, 40% 6번, 50% 2번.
-- 언제 보나: 블리자드가 판매 버튼을 켜고 끈 뒤(UpdatePostButtonState·UpdatePostState)와 아이템을 넣은 뒤(SetItem).
--   검색 답이 와서 가격이 채워지는 그 순간 버튼도 켜지므로 누르기 전에 덮인다. 판매 창이 보이는 동안 SG.TICK(0.1초)
--   마다도 다시 본다(남은 초, 다른 길로 버튼이 켜질 때). 버튼이 꺼져 있으면(검색 중, 경매장이 요청 처리 중) 덮지 않고
--   세던 시간은 그대로 둔다(DustFlip 스캔과 겹쳐도 처음부터 다시 세지 않게). 창 구조가 다르면 붙지 않고, 오류가 나면 꺼진다.
local _, ns = ...
local L = ns.L
local W = ns.W

local SG = { HOLD = 3, TICK = 0.1, SPAN = 24 * 3600, MIN = 10, MAX = 90, STEP = 5 }
ns.SellGuard = SG

local hooked = setmetatable({}, { __mode = "k" })
local holding, holdUntil        -- 막는 "아이템:가격"과 막는 끝 시각(GetTime)
local seen = {}                 -- 지난번 본 경매장·아이템·가격과 그 스캔 최저가(시세 이력이 바뀌거나 1분 지나면 다시 셈)

--- 이 경매장의 스캔 최저가(동): 최근 SG.SPAN 안에 한 스캔들의 최저가 중앙값. 그 안에 스캔이 없으면 nil.
function SG.Reference(itemID, key)
    local h = ns.Prices.History(key or ns.House.Key(), itemID)
    if type(h) ~= "table" then return nil end
    local now, recent = time(), {}
    for i = #h, 1, -1 do                -- 시각 순서로 쌓여 있다: 뒤에서부터 SG.SPAN 안의 것만
        local s = h[i]
        if type(s) ~= "table" or type(s[1]) ~= "number" or s[1] < now - SG.SPAN then break end
        table.insert(recent, 1, s)
    end
    if #recent == 0 then return nil end
    local base = ns.Prices.Baseline(recent, now)
    local v = base and base.min
    return type(v) == "number" and v > 0 and v or nil
end

local function reference(itemID, price)
    local key = ns.House.Key()
    local k = tostring(key) .. "|" .. itemID .. ":" .. price
    local ver, now = ns.Prices.histVer, GetTime()
    if seen.k ~= k or seen.ver ~= ver or now - seen.at > 60 then
        seen.k, seen.ver, seen.at, seen.ref = k, ver, now, SG.Reference(itemID, key)
    end
    return seen.ref
end

local function conf()
    local c = ns.db.sellGuard
    if type(c) ~= "table" then
        c = {}
        ns.db.sellGuard = c
    end
    return c
end

--- 켜져 있나(설정 창 "낚시 매물 값이면 판매 버튼 잠깐 막기").
function SG.Enabled()
    return conf().enabled ~= false
end

--- 기준(%): 스캔 최저가보다 이만큼 이상 낮으면 막는다. SG.MIN~SG.MAX 로 자른다.
function SG.DropPercent()
    local v = tonumber(conf().drop) or ns.DEFAULTS.sellGuard.drop
    return math.max(SG.MIN, math.min(SG.MAX, math.floor(v + 0.5)))
end

function SG.SetEnabled(v)
    conf().enabled = v and true or false
    SG.Check()
end

--- 기준 칸([-] 50% [+]) 설정. 설정 창 "재료 판매"와 재료 고르기 창 맨 위가 같이 쓴다: 5%씩, 휠도 된다. Shift 로
--- 크게 바꾸던 것은 2026-12-16에 뺐다(사용자: 굳이 싶어. 10~90%를 5%씩이면 많아야 16번).
function SG.StepperOpts()
    return {
        get = function() return SG.DropPercent() end,
        set = function(v) SG.SetDropPercent(v) end,
        text = function(v) return string.format("%d%%", v) end,
        min = SG.MIN, max = SG.MAX, step = SG.STEP,
        tip = string.format(L.BAIT_STEP_TIP_FMT, SG.STEP),
    }
end

--- 켜고 끄는 칸의 툴팁: 지금 기준(%)으로 무엇을 막는지.
function SG.CheckTip()
    return string.format(L.OPT_BAIT_TIP_FMT, SG.DropPercent())
end

function SG.SetDropPercent(v)
    conf().drop = math.max(SG.MIN, math.min(SG.MAX, math.floor((tonumber(v) or 0) + 0.5)))
    SG.Check()
end

--- 낚시 매물 값인가: 스캔 최저가보다 기준(%) 이상 낮다.
function SG.IsBait(price, ref)
    return type(price) == "number" and type(ref) == "number" and ref > 0
        and price <= ref * (1 - SG.DropPercent() / 100)
end

-- 판매 창에서 지금 올릴 아이템 ID 와 개당 가격. 판매 버튼이 꺼져 있거나(눌러도 안 올라감) 못 읽으면 nil.
local function look(sf)
    local b = W.Usable(sf) and sf.PostButton or nil
    if not (W.Usable(b) and sf:IsShown() and b:IsEnabled()) then return nil end
    local okItem, loc = pcall(sf.GetItem, sf)
    if not (okItem and loc) then return nil end
    local itemID = loc
    if type(loc) ~= "number" then
        local okID, id = pcall(C_Item.GetItemID, loc)
        itemID = okID and id or nil
    end
    local okPrice, price = pcall(sf.GetUnitPrice, sf)
    itemID, price = W.Plain(itemID), okPrice and W.Plain(price) or nil
    if not (itemID and price and price > 0) then return nil end
    return itemID, price
end

-- 덮개: 막는 시간이 남았으면 남은 초를 적어 보이고, 아니면 숨긴다.
local function paint()
    local o = SG.overlay
    local left = holding and (holdUntil - GetTime()) or 0
    if left <= 0 then
        o:Hide()
        return
    end
    o.text:SetText(string.format(L.BAIT_HOLD, math.ceil(left)))
    o:Show()
end

local function checkNow()
    if not SG.Enabled() then            -- 설정 창에서 끔
        holding = nil
        SG.overlay:Hide()
        return
    end
    local itemID, price = look(SG.frame)
    if not itemID then                  -- 지금은 눌러도 올라가지 않는다: 덮지 않고, 세던 시간은 둔다
        SG.overlay:Hide()
        return
    end
    local ref = reference(itemID, price)
    if not SG.IsBait(price, ref) then
        holding = nil
        SG.overlay:Hide()
        return
    end
    local key = itemID .. ":" .. price
    if holding ~= key then holding, holdUntil = key, GetTime() + SG.HOLD end
    SG.price, SG.ref = price, ref
    paint()
end

--- 지금 판매 버튼을 막아야 하는지 보고 덮개를 맞춘다. 블리자드 함수 뒤와 시계에서 불린다(인자는 보지 않는다).
function SG.Check()
    if SG.broken or not SG.overlay then return end
    local ok, err = pcall(checkNow)
    if not ok then
        SG.broken = true                -- 한 번 실패하면 끈다(오류 반복 방지)
        SG.overlay:Hide()
        geterrorhandler()(err)
    end
end

-- 툴팁: 올릴 가격과 스캔 최저가(골드), 낮은 정도, 막는 시간, 기준과 바꾸는 곳.
local function tipBody()
    local price, ref = SG.price, SG.ref
    if not (price and ref) then return nil end
    local pct = math.floor((1 - price / ref) * 100 + 0.5)
    return string.format(L.BAIT_TIP_PRICE, ns.Gold(price), ns.Gold(ref), pct) .. "\n"
        .. string.format(L.BAIT_TIP_HOLD, SG.HOLD) .. "\n"
        .. string.format(L.BAIT_TIP_OPT, SG.DropPercent())
end

-- 판매 버튼을 덮는 칸(그 버튼의 자식이라 창과 함께 움직이고 숨는다).
local function build(btn)
    local o = CreateFrame("Button", nil, btn)
    o:SetAllPoints(btn)
    local level = W.Plain(btn:GetFrameLevel())
    if level then o:SetFrameLevel(level + 5) end
    o:EnableMouse(true)                                 -- 누름을 받아 아래 판매 버튼으로 가지 않게
    local bg = o:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints(o)
    bg:SetColorTexture(0.55, 0.05, 0.05, 0.92)
    o.text = W.Text(o, "GameFontHighlight", "CENTER")
    o.text:SetPoint("CENTER", o, "CENTER", 0, 0)
    W.Tip(o, L.BAIT_TIP_TITLE, tipBody)
    o:Hide()
    return o
end

-- 시계: 판매 창의 자식이라 판매 창이 보이는 동안만 SG.TICK 마다 다시 본다.
local function watch(sf)
    local f = CreateFrame("Frame", nil, sf)
    local wait = 0
    f:SetScript("OnUpdate", function(_, elapsed)
        wait = wait - (type(elapsed) == "number" and elapsed or 0)
        if wait > 0 then return end
        wait = SG.TICK
        SG.Check()
    end)
    return f
end

--- 기본 경매장의 재료 판매 창(CommoditiesSellFrame)에 붙인다. 붙었으면 true.
function SG.Hook()
    local ahf = _G.AuctionHouseFrame
    local sf = W.Usable(ahf) and ahf.CommoditiesSellFrame or nil
    if not (W.Usable(sf) and W.Usable(sf.PostButton) and type(sf.GetUnitPrice) == "function"
        and type(sf.GetItem) == "function") then
        return false
    end
    if hooked[sf] then return true end
    hooked[sf] = true
    SG.frame, SG.overlay = sf, build(sf.PostButton)
    SG.watcher = watch(sf)
    for _, name in ipairs({ "UpdatePostButtonState", "UpdatePostState" }) do
        if type(sf[name]) == "function" then hooksecurefunc(sf, name, SG.Check) end
    end
    if type(sf.SetItem) == "function" then
        hooksecurefunc(sf, "SetItem", function()
            holding = nil               -- 가방에서 새로 넣음(다음 묶음): 같은 값이어도 다시 막는다
            SG.Check()
        end)
    end
    return true
end

ns.On("AUCTION_HOUSE_SHOW", function() C_Timer.After(0, SG.Hook) end)
