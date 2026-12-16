-- DustFlip: 아이템 툴팁에 분해 기대값·매입 상한·결과 확률, 큐·금지 상태를 붙인다.
-- 기대값 줄에 계산 기준(가격 기준 · 비전 수거기)을 함께 적는다. 매물이 없어 지난 시세를 쓴 재료, 급등 상한으로
-- 낮춰 센 재료가 있으면 알린다. Shift 를 누르고 있으면 재료별 확률·개수·가격(지난 시세면 언제 본 값인지, 낮춰
-- 셌으면 경매장 값)을 보여 준다. 결과 확률 줄과 Shift 재료 줄에는 그 재료의 아이콘을 붙인다(v0.6.13).
-- 툴팁 데이터 처리기(TooltipDataProcessor)의 뒤 처리에서는 줄만 붙이고 Show() 를 부르지 않는다. 블리자드가 처리 끝에
-- 크기를 맞추고, 처리 도중에 애드온 코드가 Show() 를 부르면 툴팁(과 그 뒤의 블리자드 동작)이 오염될 수 있다.
-- 예전 클라이언트의 OnTooltipSetItem 후킹(이미 보이는 툴팁)에서만 Show() 로 크기를 다시 맞춘다.
local _, ns = ...
local L = ns.L

local function addLines(tooltip, link, guid, resize)
    local id = ns.ItemIDFromLink(link)
    if not id then return end
    local ev = ns.Valuation.Evaluate(id, nil, link)
    if not ev then return end
    tooltip:AddLine(" ")
    tooltip:AddLine(L.TT_HEADER, 0.61, 0.48, 1)
    if ev.noDE then
        tooltip:AddLine(L.TT_NODE, 0.6, 0.6, 0.6)
        if resize then tooltip:Show() end
        return
    end
    if ns.Protect.Is(id) then tooltip:AddLine(L.TT_PROTECTED, 1, 0.5, 0.25) end
    local pos = guid and ns.DEQueue.Pos(guid)
    if pos then tooltip:AddLine(string.format(L.TT_IN_QUEUE_FMT, pos), 0.4, 0.75, 1) end
    local method = ns.Prices.MethodName()
    if ev.salvager then
        tooltip:AddDoubleLine(ns.Disenchant.SalvagerTag(12) .. string.format(L.TT_VALUE_SALV_FMT, method),
            ns.Money(ev.value), 1, 1, 1, 1, 1, 1)
        tooltip:AddDoubleLine(string.format(L.TT_VALUE_PLAIN_FMT, method), ns.Money(ev.plain), 0.7, 0.7, 0.7, 0.7, 0.7, 0.7)
    else
        tooltip:AddDoubleLine(string.format(L.TT_VALUE_PLAIN_FMT, method), ns.Money(ev.value), 1, 1, 1, 1, 1, 1)
    end
    tooltip:AddDoubleLine(L.TT_CAP, ns.Money(ev.cap), 0.3, 1, 0.3, 0.3, 1, 0.3)
    if ev.missing then tooltip:AddLine(L.TT_MISSING, 1, 0.35, 0.35) end
    if ev.stale then tooltip:AddLine(L.TT_STALE, 1, 0.6, 0.25, true) end
    if ev.capped then tooltip:AddLine(L.TT_SPIKE, 1, 0.45, 0.45, true) end
    if IsShiftKeyDown() then
        for _, p in ipairs(ev.parts) do
            local price = p.price and ns.Money(p.price) or "?"
            if p.stale then price = price .. " " .. string.format(L.TT_PART_STALE_FMT, ns.Age(p.seen)) end
            if p.raw then price = price .. " " .. string.format(L.TT_PART_SPIKE_FMT, ns.Money(p.raw)) end
            -- 개수는 결과 확률 줄과 같게(수거기 보너스면 늘어난 최대 개수가 초록, v0.6.13. 그 전에는 " +0.5" 를 붙였다)
            tooltip:AddDoubleLine(ns.IconTag(p.id) .. ns.ItemName(p.id) .. "  "
                .. string.format(L.TT_PART_FMT, ns.Stats.PctText(p.chance), ns.Stats.QtyText(p)),
                price, 0.8, 0.8, 0.8, 0.8, 0.8, 0.8)
        end
        local src = ns.Prices.SourceText(ev.sources, ev.oldest)
        if src then tooltip:AddLine(string.format(L.TT_SOURCE_FMT, src, ns.Prices.MethodName()), 0.6, 0.6, 0.6) end
    else
        tooltip:AddLine(ns.Stats.OddsText(ev), 0.75, 0.75, 0.75, true)
        tooltip:AddLine(L.TT_SHIFT, 0.5, 0.5, 0.5)
    end
    if resize then tooltip:Show() end
end

local function onItem(tooltip, data, resize)
    if not ns.db.tooltip.enabled then return end
    if tooltip ~= GameTooltip and tooltip ~= ItemRefTooltip then return end
    local link, guid
    if type(data) == "table" then
        link, guid = data.hyperlink, data.guid
    end
    if (type(link) ~= "string" or ns.Secret(link)) and tooltip.GetItem then
        local _, l = tooltip:GetItem()
        link = l
    end
    if type(link) ~= "string" or ns.Secret(link) then return end
    if type(guid) ~= "string" or ns.Secret(guid) then guid = nil end
    local ok, err = pcall(addLines, tooltip, link, guid, resize)
    if not ok then geterrorhandler()(err) end
end

if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
    TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, function(tooltip, data) onItem(tooltip, data, false) end)
else
    GameTooltip:HookScript("OnTooltipSetItem", function(tooltip) onItem(tooltip, nil, true) end)
    if ItemRefTooltip then ItemRefTooltip:HookScript("OnTooltipSetItem", function(tooltip) onItem(tooltip, nil, true) end) end
end
