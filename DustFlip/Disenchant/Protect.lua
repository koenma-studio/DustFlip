-- DustFlip: 분해 금지 목록.
--
-- 아이템 ID 단위로 저장하고(계정 공통), 이 목록의 아이템은 큐에 들어가지 않으며 분해 버튼도 겨누지 않는다.
-- 넣는 방법: 금지 목록 창에 끌어 놓기, 가방 패널·큐 창에서 클릭, /df protect [아이템 링크].
local _, ns = ...
local L = ns.L

local P = {}
ns.Protect = P

function P.Is(itemID)
    return itemID ~= nil and ns.db.protect[itemID] ~= nil
end

--- 목록에 넣거나 뺀다. 넣으면 큐에서도 뺀다.
function P.Set(itemID, on, quiet)
    if not itemID then return end
    on = on and true or false
    local was = P.Is(itemID)
    ns.db.protect[itemID] = on or nil
    if on and ns.DEQueue then ns.DEQueue.RemoveItemID(itemID) end
    if was ~= on then
        if not quiet then
            ns.RequestItem(itemID)
            ns.Print(string.format(on and L.PROT_ADDED_FMT or L.PROT_REMOVED_FMT, ns.ColoredName(itemID)))
        end
        ns.Fire("DF_PROTECT")
    end
end

function P.Toggle(itemID)
    P.Set(itemID, not P.Is(itemID))
    return P.Is(itemID)
end

--- 목록(이름순).
function P.List()
    local out, names = {}, {}
    for id in pairs(ns.db.protect) do
        out[#out + 1] = id
        names[id] = ns.ItemName(id)
    end
    table.sort(out, function(a, b)
        if names[a] ~= names[b] then return names[a] < names[b] end
        return a < b
    end)
    return out
end

function P.Count()
    local n = 0
    for _ in pairs(ns.db.protect) do n = n + 1 end
    return n
end
