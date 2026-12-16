-- luacheck 설정(WoW Lua 5.1). 설치돼 있다면 저장소 맨 위에서: luacheck DustFlip
std = "lua51"
max_line_length = 140
exclude_files = { "tests/" }
ignore = { "212" }   -- 쓰지 않는 인자(이벤트 콜백 등)
files["DustFlip/Locales/"] = { max_line_length = false }   -- 긴 안내 문구

-- 애드온이 쓰는 전역: 저장값, 슬래시 명령어, 단축키 이름, 미니맵 애드온 메뉴, ESC 로 닫는 창 목록
globals = {
    "DustFlipDB", "DustFlipCharDB", "SlashCmdList", "UISpecialFrames", "StaticPopupDialogs",
    "BINDING_HEADER_DUSTFLIP", "SLASH_DUSTFLIP1", "SLASH_DUSTFLIP2", "SLASH_DUSTFLIPSHORT1",
    "DustFlip_OnCompartmentClick",
}

-- 읽기만 하는 게임 API(포에버 1.60.1 = 리테일 12.x 계열 클라이언트)
-- 블리자드 전용(보호된) 함수는 넣지 않는다: SpellStopTargeting 처럼 애드온이 부르면 게임이 막고 "차단되었습니다" 창을
-- 띄운다. 여기 없으면 luacheck 가 "정의되지 않은 변수"로 알려 준다.
read_globals = {
    "AutoLootMailItem", "GetInboxInvoiceInfo", "GetInboxItem", "GetInboxItemLink", "GetInboxText", "TakeInboxItem",
    "AuctionHouseFrame", "AuctionHouseFrameDisplayMode", "AuctionHouseSearchContext", "C_AddOns", "C_AuctionHouse", "C_Container", "C_CurrencyInfo", "C_GameRules", "C_Item",
    "C_Spell", "C_Texture", "C_Timer", "C_UnitAuras", "ChatFrame1", "ChatFrameUtil", "ClearCursor", "Constants", "CreateFrame", "date",
    "CreateMacro", "EditMacro", "GetMacroInfo", "GetNumMacros", "MAX_ACCOUNT_MACROS", "PickupMacro",
    "DEFAULT_CHAT_FRAME", "Enum", "EventRegistry", "GameTooltip", "GetAddOnMetadata", "GetCurrentRegionName",
    "GetCursorInfo", "geterrorhandler", "GetLocale", "GetLootSlotInfo", "GetLootSlotLink", "GetMoney", "GetMouseFoci",
    "debugprofilestop", "GetMouseFocus", "GetNumLootItems", "GetRealmName", "GetSubZoneText", "GetTime",
    "GetZoneText",
    "GameFontDisableSmall", "GameFontHighlightSmall", "GameFontNormalSmall", "GetItemInfo", "ReloadUI",
    "HandleModifiedItemClick", "hooksecurefunc", "InCombatLockdown", "InterfaceOptions_AddCategory",
    "InterfaceOptionsFrame_OpenToCategory", "IsAltKeyDown", "IsControlKeyDown", "issecretvalue", "IsShiftKeyDown",
    "ITEM_QUALITY_COLORS", "ItemLocation", "ItemRefTooltip", "LootFrame", "PanelTemplates_DeselectTab",
    "PanelTemplates_TabResize", "PlaySound", "ScrollUtil", "Settings", "SOUNDKIT",
    "SpellIsTargeting", "StaticPopup_Show", "time", "TooltipDataProcessor", "UIParent", "UnitCastingInfo",
    "UnitChannelInfo", "UnitExists", "UnitFactionGroup", "UnitName",
}
