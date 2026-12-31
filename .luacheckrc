std = "lua51"
max_line_length = 200
exclude_files = { "AngryOwlNest/Data/Recipes.lua", "AngryOwlNest/Data/Sources.lua", "AngryOwlNest/Data/PetSkills.lua", "AngryOwlNest/Data/Loot.lua", "AngryOwlNest/Data/BossPics.lua", "AngryOwlNest/Data/GameChanges.lua", "AngryOwlNest/Data/RaidCards.lua", "tests/**" }
globals = { "AngryOwlNestDB", "AngryOwlNestOut", "AngryOwlNest", "SlashCmdList", "UISpecialFrames", "StaticPopupDialogs" }
read_globals = {
    "QueryGuildEventLog", "GetNumGuildEvents", "GetGuildEventInfo",
    "GetNumTalentTabs", "GetTalentTabInfo", "GetSpecialization", "GetSpecializationInfo", "C_SpecializationInfo",
    "SetPortraitTexture", "SetPortraitTextureFromCreatureDisplayID", "EJ_GetNumTiers", "EJ_SelectTier", "EJ_GetInstanceByIndex", "EJ_GetEncounterInfoByIndex", "EJ_GetCreatureInfo", "EJ_GetCurrentTier", "EJ_SelectInstance", "SettingsPanel", "HideUIPanel", "Settings", "InterfaceOptions_AddCategory", "GetChannelList",
    "UnitArmor", "UnitResistance", "GetZoneText", "GetRealZoneText", "IsInInstance", "StaticPopup_Show", "IsModifiedClick", "RandomRoll", "IsAltKeyDown",
    "GetSubZoneText", "GetRaidTargetIndex", "SetRaidTarget", "UnitIsPlayer",
    "C_FriendList",
    "DepositGuildBankMoney", "GetRepairAllCost", "GetInboxNumItems", "GetInboxHeaderInfo", "GetInboxInvoiceInfo",
    "TakeInboxMoney", "AutoLootMailItem", "BuybackItem", "SendMail",
    "GetGuildBankItemInfo", "GetGuildBankItemLink", "GetGuildBankMoney", "GetGuildBankTabInfo",
    "GetNumGuildBankTabs", "QueryGuildBankTab",
  "C_AddOns", "C_ChatInfo", "C_Container", "Item", "GetQuestLink", "GetFixedLink", "ChatFrame_OpenChat", "ChatFrameUtil", "C_ClassColor", "C_GuildInfo", "C_Item", "C_Spell", "C_Timer", "C_TradeSkillUI",
  "CreateFrame", "DEFAULT_CHAT_FRAME", "GameTooltip", "GetAddOnMetadata", "GetAverageItemLevel", "GetCursorPosition",
  "GetGuildInfo", "GetGuildRosterInfo", "GetInventoryItemLink", "GetItemInfo", "GetLocale", "GetMoney",
  "GetNumGuildMembers", "GetProfessionInfo", "GetProfessions", "GetRealmName", "GetServerTime", "GetGameTime", "C_DateAndTime", "GetCurrentRegion", "GetTime",
  "GuildControlGetNumRanks", "GuildRoster", "InCombatLockdown", "IsInGuild", "IsPlayerSpell", "IsTrialAccount",
  "IsVeteranTrialAccount", "Minimap", "SetGuildRosterShowOffline", "UIParent", "UnitClass", "UnitFullName",
  "UnitLevel", "UnitRace", "debugstack", "time", "unpack", "IsEncounterInProgress", "UnitIsVisible", "ITEM_CLASSES_ALLOWED",
  "issecretvalue", "UnitIsPlayer", "UnitIsEnemy", "UnitCanCooperate", "UnitFactionGroup", "UnitName", "UnitExists", "UnitIsGroupLeader", "UnitIsGroupAssistant", "DoReadyCheck", "GetNumGroupMembers", "IsInRaid", "PlaySound", "SOUNDKIT", "date", "IsMouseButtonDown", "Enum",
  "TradeFrame", "GetTradeTargetItemLink", "GetTradeTargetItemInfo", "GetTargetTradeMoney", "GetPlayerTradeMoney",
  "GetTradePlayerItemLink", "TradeFrame_GetAvailableSlot", "ClickTradeButton", "CursorHasItem", "MenuUtil", "GetMouseButtonClicked", "ERR_TRADE_COMPLETE", "GetLocale", "ChatEdit_InsertLink", "GetCursorInfo", "ClearCursor",
  "hooksecurefunc", "C_Item", "RaidNotice_AddMessage", "RaidWarningFrame", "ChatTypeInfo", "SendChatMessage", "C_PartyInfo", "GetInventoryItemDurability", "C_UnitAuras", "C_Spell", "GetSpellInfo", "InCombatLockdown", "GetTime", "IsShiftKeyDown", "GetItemInfo", "ChatFrame_OpenChat",
  "C_TooltipInfo", "ENCHANTED_TOOLTIP_LINE", "UnitGUID", "UnitClassification", "UnitHealthMax",
  "UnitPowerMax", "UnitCreatureType", "UnitCreatureFamily", "UnitIsBossMob", "GetInstanceInfo", "IsInGroup", "GetLootRollItemLink", "GetNumLootItems", "GetLootSlotLink",
  "GetLootMethod", "UnitIsUnit", "GetMasterLootCandidate", "GiveMasterLoot", "GetLootThreshold", "GetLootSlotInfo", "UnitIsDead",
  "C_SpellBook", "GetSpellLevelLearned", "GetNumSpellTabs", "GetSpellTabInfo", "GetSpellBookItemInfo",
  "CreateMacro", "EditMacro", "GetMacroIndexByName", "GetNumMacros", "MAX_CHARACTER_MACROS",
  "RAID_CLASS_COLORS", "CLASS_ICON_TCOORDS", "ITEM_QUALITY_COLORS", "LOCALIZED_CLASS_NAMES_MALE",
}
self = false
unused_args = false
