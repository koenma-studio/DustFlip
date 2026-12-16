-- DustFlip: /df layout [long] (/df 글자) — 열린 DustFlip 창의 글자 점검(v0.6.17).
-- 언어마다 글 길이가 달라(독일어·러시아어는 영어보다 길다) 버튼 밖으로 삐져나오거나 "…"로 잘린 글을 찾는다.
-- 보이는 DustFlip 창만 훑어 채팅에 몇 줄로 알린다:
--   잘림: 폭이 정해진 글이 다 들어가지 않아 "…"로 끝남(IsTruncated)
--   넘침: 버튼 글이 버튼 안쪽보다 넓음(버튼 글은 가운데에 붙어 있어 잘리지 않고 밖으로 나온다)
--   창 밖: 글이 창의 왼쪽·오른쪽 끝을 넘음
--   겹침: 같은 창의 두 글이 같은 자리에 그려짐(2026-12-15 영어 설정 창: 왼쪽 열의 긴 글이 오른쪽 열 글을 덮었다)
-- 일부러 자르는 칸(목록의 아이템 이름: dfMayCut)은 세지 않는다. 고치지는 않고 알리기만 한다.
-- long: 골드 값을 가장 긴 꼴(ns.layoutLong: 9999g대)로 다시 그린 뒤 점검하고 되돌린다.
local _, ns = ...
local L = ns.L
local W = ns.W

local LC = {}
ns.LayoutCheck = LC

LC.ROOTS = { "DustFlipBagPanel", "DustFlipPanel", "DustFlipBuyRules", "DustFlipMatPicker", "DustFlipLogFrame",
    "DustFlipProtectFrame", "DustFlipTrend", "DustFlipOptions", "DustFlipGuide", "DustFlipLangMenu",
    "DustFlipDEButton", "DustFlipAHTab", "DustFlipAHTabButton" }
LC.MAX_LINES = 12      -- 채팅에 적는 문제 줄 수
LC.SLACK = 2           -- px: 반올림 차이는 봐준다(겹침도 가로·세로 모두 이보다 많이 겹쳐야 센다)
LC.BUTTON_EDGE = 4     -- 버튼 테두리: 버튼 글은 양쪽 4px 안에 들어가야 한다
LC.LONG_WAIT = 0.5     -- long: 다시 그려질 때까지 기다리는 초
LC.DEPTH = 12          -- 창 안으로 내려가는 깊이

local function num(v)
    if type(v) ~= "number" or ns.Secret(v) then return nil end
    return v
end

local function pass(ok, ...)
    if ok then return ... end
    return nil
end

--- x:method(...) — 그런 함수가 없거나 오류면 nil.
local function call(x, method, ...)
    local fn = type(x) == "table" and x[method] or nil
    if type(fn) ~= "function" then return nil end
    return pass(pcall(fn, x, ...))
end

--- 채팅에 보일 글: 색·그림 코드와 줄바꿈을 빼고, 길면 줄인다(UTF-8 글자 중간에서 자르지 않음).
function LC.Short(text, n)
    text = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", ""):gsub("|A.-|a", ""):gsub("\n", " ")
    if #text <= n then return text end
    local cut = n
    while cut > 0 do
        local b = text:byte(cut + 1)
        if not b or b < 0x80 or b >= 0xC0 then break end     -- 다음 바이트가 글자의 시작이면 여기서 자른다
        cut = cut - 1
    end
    return text:sub(1, cut) .. "..."
end

--- 보이는 글인가: 일부러 자르는 칸, 빈 글, 숨은 글은 아니다.
local function shownText(fs)
    if fs.dfMayCut or not call(fs, "IsVisible") then return nil end
    local text = call(fs, "GetText")
    if type(text) ~= "string" or ns.Secret(text) or text == "" then return nil end
    return text
end

--- 글이 차지하는 가로 자리(px). 한 줄 글은 정렬에 따라 글 폭만큼(상자보다 길면 상자 밖으로 나온다),
--- 여러 줄로 감긴 글과 "…"로 잘린 글은 상자.
local function spanX(fs, sw, left, right)
    local lines = num(call(fs, "GetNumLines")) or 1
    if call(fs, "IsTruncated") or (call(fs, "CanWordWrap") and lines > 1) then return left, right end
    local j, l = call(fs, "GetJustifyH"), left
    if j == "RIGHT" then
        l = right - sw
    elseif j == "CENTER" then
        l = (left + right - sw) / 2
    end
    return l, l + sw
end

--- 글이 그려지는 자리 → 왼쪽, 오른쪽, 아래, 위(px). 세로는 글 높이만큼(세로 정렬을 따른다). 모르면 nil.
function LC.TextRect(fs)
    local sw = num(call(fs, "GetUnboundedStringWidth")) or num(call(fs, "GetStringWidth"))
    local left, right = num(call(fs, "GetLeft")), num(call(fs, "GetRight"))
    local top, bottom = num(call(fs, "GetTop")), num(call(fs, "GetBottom"))
    if not (sw and left and right and top and bottom) then return nil end
    local l, r = spanX(fs, sw, left, right)
    local sh = num(call(fs, "GetStringHeight"))
    if sh and sh > 0 and sh < top - bottom then
        local v = call(fs, "GetJustifyV")
        if v == "TOP" then
            bottom = top - sh
        elseif v == "BOTTOM" then
            top = bottom + sh
        else
            bottom = (top + bottom - sh) / 2
            top = bottom + sh
        end
    end
    return l, r, bottom, top
end

--- 글 하나를 본다. 문제가 있으면 { kind, need, have }(px), 없으면 nil.
function LC.CheckText(fs, rootL, rootR)
    if not shownText(fs) then return nil end
    local sw = num(call(fs, "GetUnboundedStringWidth")) or num(call(fs, "GetStringWidth"))
    local left, right = num(call(fs, "GetLeft")), num(call(fs, "GetRight"))
    local boxW = (left and right) and (right - left) or num(call(fs, "GetWidth"))
    if call(fs, "IsTruncated") then
        return { kind = L.LAYOUT_CUT, need = sw or 0, have = boxW or 0 }
    end
    local parent = call(fs, "GetParent")
    if parent and call(parent, "GetObjectType") == "Button" and call(parent, "GetFontString") == fs then
        local inner = num(call(parent, "GetWidth"))
        inner = inner and inner - 2 * LC.BUTTON_EDGE
        if sw and inner and sw > inner + LC.SLACK then
            return { kind = L.LAYOUT_WIDE, need = sw, have = inner }
        end
    end
    if sw and left and right and rootL and rootR then
        local l, r = spanX(fs, sw, left, right)
        if l < rootL - LC.SLACK or r > rootR + LC.SLACK then
            return { kind = L.LAYOUT_OUT, need = math.max(r, rootR) - math.min(l, rootL), have = rootR - rootL }
        end
    end
    return nil
end

--- 같은 창의 글끼리 겹치는 쌍. rects = { { fs, l, r, b, t } }
function LC.Overlaps(rects)
    local pairs_ = {}
    for i = 1, #rects do
        local a = rects[i]
        for k = i + 1, #rects do
            local b = rects[k]
            local w = math.min(a.r, b.r) - math.max(a.l, b.l)
            local h = math.min(a.t, b.t) - math.max(a.b, b.b)
            if w > LC.SLACK and h > LC.SLACK then pairs_[#pairs_ + 1] = { a = a.fs, b = b.fs, w = w } end
        end
    end
    return pairs_
end

local function walk(frame, where, out, rects, rootL, rootR, depth)
    if depth > LC.DEPTH or not W.Usable(frame) then return end
    for _, r in ipairs({ call(frame, "GetRegions") }) do
        if W.Usable(r) and call(r, "GetObjectType") == "FontString" then
            local p = LC.CheckText(r, rootL, rootR)
            if p then
                p.where, p.text = where, LC.Short(r:GetText(), 32)
                out[#out + 1] = p
            end
            if shownText(r) then
                local l, rr, b, t = LC.TextRect(r)
                if l then rects[#rects + 1] = { fs = r, l = l, r = rr, b = b, t = t } end
            end
        end
    end
    for _, c in ipairs({ call(frame, "GetChildren") }) do
        if call(c, "IsVisible") then walk(c, where, out, rects, rootL, rootR, depth + 1) end
    end
end

--- 보이는 DustFlip 창을 훑는다. → 문제 목록, 훑은 창 수
function LC.Check()
    local out, windows = {}, 0
    for _, name in ipairs(LC.ROOTS) do
        local root = _G[name]
        if W.Usable(root) and call(root, "IsVisible") then
            windows = windows + 1
            local where, rects = (name:gsub("^DustFlip", "")), {}
            walk(root, where, out, rects, num(call(root, "GetLeft")), num(call(root, "GetRight")), 0)
            for _, o in ipairs(LC.Overlaps(rects)) do
                out[#out + 1] = { where = where, kind = L.LAYOUT_OVER, pair = true, w = o.w,
                    text = LC.Short(o.a:GetText(), 24), text2 = LC.Short(o.b:GetText(), 24) }
            end
        end
    end
    return out, windows
end

--- 점검하고 채팅에 알린다.
function LC.Report()
    local out, windows = LC.Check()
    if windows == 0 then
        ns.Print(L.LAYOUT_NONE)
    elseif #out == 0 then
        ns.Print(string.format(L.LAYOUT_OK_FMT, windows))
    else
        ns.Print(string.format(L.LAYOUT_BAD_FMT, windows, #out))
        for i = 1, math.min(#out, LC.MAX_LINES) do
            local p = out[i]
            if p.pair then
                ns.Print(string.format(L.LAYOUT_PAIR_FMT, p.where, p.kind, p.text, p.text2, math.floor(p.w + 0.5)))
            else
                ns.Print(string.format(L.LAYOUT_ROW_FMT, p.where, p.kind, p.text, math.floor(p.need + 0.5),
                    math.floor(p.have + 0.5)))
            end
        end
    end
    return out, windows
end

-- 골드를 쓰는 창을 다시 그린다(경매장·가방 패널, 기록, 시세 차트).
local function redraw()
    ns.Fire("DF_PRICES")
    ns.Fire("DF_STATS")
    ns.Fire("DF_BUY")
end

--- /df layout [long]
function LC.Run(long)
    if not long then
        LC.Report()
        return
    end
    if LC.busy then return end
    LC.busy = true
    ns.layoutLong = true
    ns.Print(L.LAYOUT_LONG)
    redraw()
    C_Timer.After(LC.LONG_WAIT, function()
        local ok, err = pcall(LC.Report)
        ns.layoutLong = nil        -- 점검에 실패해도 골드 표시는 꼭 되돌린다
        LC.busy = nil
        redraw()
        if not ok then geterrorhandler()(err) end
    end)
end
