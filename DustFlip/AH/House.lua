-- DustFlip: 지금 열린 경매장이 진영 경매장인지 중립(블랙워터) 경매장인지, 그리고 시세를 저장할 키.
--
-- 진영 경매인은 UnitFactionGroup("npc") 가 Alliance/Horde, 고블린 경매인(무법항·가젯잔·눈망루)은 중립이다.
-- NPC 정보를 못 얻으면 지역 이름으로 판단한다.
-- 포에버는 빌드 71037 부터 GetRealmName() 이 빈 문자열을 돌려준다(서버가 지역·규칙별로 합쳐져 있다).
-- 그래서 시세 키는 "지역 규칙|진영"(예: "KR PvP|Alliance")으로 만든다. 서버 이름이 오면 그 이름을 쓴다.
local _, ns = ...
local Data = ns.Data

local H = { neutral = false }
ns.House = H

-- 시세 키는 접속해 있는 동안 바뀌지 않는다(서버·규칙·진영). 재료 값을 찾을 때마다 게임 API 여러 개로 다시 만들면
-- 매물 수천 개를 평가할 때 느려서, 접속이 끝난 뒤(PLAYER_LOGIN · PLAYER_ENTERING_WORLD)에는 기억해 둔다.
-- 지역을 옮기거나 경매장을 열 때 새로 만든다.
local keys, ready = {}, false

local NEUTRAL_ZONES = {
    ["Booty Bay"] = true, ["Gadgetzan"] = true, ["Everlook"] = true,
    ["무법항"] = true, ["가젯잔"] = true, ["눈망루"] = true, ["눈망루 마을"] = true,
}

local function detect()
    keys = {}
    local neutral
    if UnitExists and UnitExists("npc") then
        local faction = UnitFactionGroup("npc")
        neutral = not (faction == "Alliance" or faction == "Horde")
    end
    if neutral == nil then
        local sub = GetSubZoneText and GetSubZoneText() or ""
        local zone = GetZoneText and GetZoneText() or ""
        neutral = NEUTRAL_ZONES[sub] or NEUTRAL_ZONES[zone] or false
    end
    H.neutral = neutral and true or false
    ns.Fire("DF_HOUSE")
end

ns.On("AUCTION_HOUSE_SHOW", detect)

--- "faction" 또는 "neutral".
function H.Kind()
    return H.neutral and "neutral" or "faction"
end

local function ruleActive(rule)
    if rule == nil or not (C_GameRules and C_GameRules.IsGameRuleActive) then return false end
    local ok, v = pcall(C_GameRules.IsGameRuleActive, rule)
    return ok and v == true
end

--- 서버 규칙: "Hardcore" / "RP-PvP" / "PvP" / "RP" / "Normal".
function H.Ruleset()
    local E = Enum and Enum.GameRule
    if not E then return "Normal" end
    if ruleActive(E.HardcoreRuleset) then return "Hardcore" end
    local pvp, rp = ruleActive(E.PvPRuleset), ruleActive(E.RPRuleset)
    if pvp and rp then return "RP-PvP" end
    if pvp then return "PvP" end
    if rp then return "RP" end
    return "Normal"
end

--- 시세를 나눠 저장하는 단위. 서버 이름이 있으면 그것, 포에버처럼 없으면 "KR PvP" 같은 지역 + 규칙.
function H.Realm()
    local realm = GetRealmName and GetRealmName()
    if type(realm) == "string" and realm ~= "" then return realm end
    local region = GetCurrentRegionName and GetCurrentRegionName()
    if type(region) ~= "string" or region == "" then region = "?" end
    return region .. " " .. H.Ruleset()
end

--- 시세를 저장하는 키. kind 를 안 주면 지금 경매장.
function H.Key(kind)
    kind = kind or H.Kind()
    local k = keys[kind]
    if k then return k end
    if kind == "neutral" then
        k = H.Realm() .. "|Neutral"
    else
        k = H.Realm() .. "|" .. ((UnitFactionGroup and UnitFactionGroup("player")) or "?")
    end
    if ready then keys[kind] = k end
    return k
end

local function renew()
    ready, keys = true, {}
end
ns.On("PLAYER_LOGIN", renew)
ns.On("PLAYER_ENTERING_WORLD", renew)

--- 지금 경매장의 판매 수수료(0.05 / 0.15).
function H.CurrentCut()
    return Data.CUT[H.Kind()]
end
