## UnlockFeatureData — ported from src/game/unlockFeature/UnlockFeatureData.js (+ CONSTANTS.FEATURE_ID, Constants.js)
## Level each feature unlocks at (server packet FEATURE_LEVEL_REQUIRE, pushed after login) and the per-feature
## red dots. JS LobbyModule.onFeatureLevelResponse is UnlockFeatureNetworkHandler here (keeps lobby_module untouched).
## The unlock popup is view/PopupUnlockFeature.gd. TODO(GĐ4): IconUnlockFeature (the locked icon with its level)
class_name UnlockFeatureData
extends RefCounted

## CONSTANTS.FEATURE_ID
const FEATURE_ID := {
	COMMUNITY = 1, EVENT = 2, INBOX = 3, INVENTORY = 4, PEARL = 5, DAILY_GIFT = 6, WINGS_GOLDEN = 7, WINGS_BAT = 8,
	WINGS_ANGEL = 9, RAINBOW_BULLET = 10, SUN_BULLET = 11, HUD_VIP = 12, HUD_AVATAR = 13, WHEEL = 14, QUEST = 15,
	OFFER = 16, SHOP = 17, SHIELD = 18, RANKING = 19, EXP_100 = 20, HOPE_STAR = 21, BC_GOLD = 22, BC_DIAMOND = 23,
	FISH_FLIP = 24, BINGO = 25, AIM = 26, INVITE = 27, FREEZE = 28, DOUBLE_BULLET = 29, WINGS_1 = 30, WINGS_2 = 31,
	WINGS_3 = 32, REBORN = 34, SLOT3 = 35, GOURD_CRAB = 36, POKER = 37, ENDLESS_BOSS = 38, STREAK = 39, EVENT_23 = 40,
	MINIGAME = 100,
}
const MIN_LEVEL := 1
const MIN_LEVEL_SHOW_ICON := 5
const DISTANCE_LEVEL_TO_SHOW := 500
const MIN_LEVEL_SHOW_POP_UP := 0

static var _inst: UnlockFeatureData = null

## [{level, featureId}] sorted by level
var _listLevelFeature: Array = []
var _redDotFeature := {}
var _currentFeature = null
var _lastestLevel = null


static func getInstance() -> UnlockFeatureData:
	if _inst == null:
		_inst = UnlockFeatureData.new()
	return _inst


## LoginManager.clearDataBeforeLogin: the red dots and the saved level are the last account's (its level-up unlock
## popups); the feature levels come again after the login
func clearOnLogin() -> void:
	_redDotFeature = {}
	_currentFeature = null
	_lastestLevel = null


static func _myLevel() -> int:
	return int(LobbyModule.getInstance().getMyUserInfo().get("level", 0))


static func _myLevelReborn() -> int:
	return int(LobbyModule.getInstance().getMyUserInfo().get("levelReborn", 0))


## getNextFeature: the next feature to unlock within DISTANCE_LEVEL_TO_SHOW levels (null after reborn)
func getNextFeature():
	if _myLevelReborn() >= 1:
		return null
	var currentLevel := _myLevel()
	var nextFeature = null
	for featureInfo in _listLevelFeature:
		if featureInfo["level"] > MIN_LEVEL_SHOW_ICON and featureInfo["level"] > currentLevel:
			if featureInfo["level"] - currentLevel <= DISTANCE_LEVEL_TO_SHOW:
				nextFeature = featureInfo
			break
	_currentFeature = nextFeature
	return nextFeature


func addFeatureRequired(featureId: int, level: int) -> void:
	for ft in _listLevelFeature:
		if ft["featureId"] == featureId:
			ft["level"] = level
			return
	_listLevelFeature.append({"level": level, "featureId": featureId})


func checkFeatureIsUnlocked() -> bool:
	return _currentFeature != null and _myLevel() >= _currentFeature["level"]


func getLevelFeatureById(featureId: int) -> int:
	for ft in _listLevelFeature:
		if ft and ft["featureId"] == featureId:
			return ft["level"]
	return -1


func setListLevelFeature(list: Array) -> void:
	for ft in list:
		addFeatureRequired(ft["featureId"], ft["level"])
	sortListLevelFeature()


func sortListLevelFeature() -> void:
	_listLevelFeature.sort_custom(func(a, b): return a["level"] < b["level"])


## getUnlockedFeatures(resetLastestLevel): features unlocked since saveCurrentLevel (QUEST excluded)
func getUnlockedFeatures(resetLastestLevel: bool = true):
	if _lastestLevel == null or _lastestLevel == 0 or _myLevelReborn() >= 1:
		return null
	var currentLevel := _myLevel()
	if currentLevel < MIN_LEVEL_SHOW_POP_UP:
		return null
	var minLevel := maxi(_lastestLevel, MIN_LEVEL_SHOW_POP_UP)
	var unlockFeatures := []
	for featureInfo in _listLevelFeature:
		if featureInfo["level"] > minLevel:
			if featureInfo["level"] <= currentLevel and featureInfo["featureId"] != FEATURE_ID.QUEST:
				unlockFeatures.append(featureInfo["featureId"])
			else:
				break
	if resetLastestLevel:
		_lastestLevel = null
	return unlockFeatures


func isFeatureUnlocked(featureId: int) -> bool:
	if _myLevelReborn() >= 1:
		return true
	return _myLevel() >= getLevelRequired(featureId)


func saveCurrentLevel() -> void:
	_lastestLevel = _myLevel()


func checkRedDotFeature(featureId: int) -> bool:
	return _redDotFeature.get(featureId, false)


func setRedDotFeature(featureId: int, value: bool) -> void:
	_redDotFeature[featureId] = value


## getLevelRequired(featureId): 1 when the server sent no level for it
func getLevelRequired(featureId: int) -> int:
	for ft in _listLevelFeature:
		if ft["featureId"] == featureId:
			return ft["level"]
	return 1


## UnlockFeatureData.FeatureConfig[featureId].icon
const FEATURE_ICONS := {
	FEATURE_ID.COMMUNITY: "Society_Button.png", FEATURE_ID.EVENT: "Event_Icon.png", FEATURE_ID.HOPE_STAR: "NgoisaohyVong_Icon.png",
	FEATURE_ID.INBOX: "lobby_mail.png", FEATURE_ID.INVENTORY: "btn_inventory.png", FEATURE_ID.INVITE: "InviteFriend_Button.png",
	FEATURE_ID.BC_GOLD: "quest_icon_bc.png", FEATURE_ID.BC_DIAMOND: "quest_icon_bc.png", FEATURE_ID.FISH_FLIP: "IconFishFlip.png",
	FEATURE_ID.BINGO: "personal_record_icon_3.png", FEATURE_ID.OFFER: "offer_icon_002.png", FEATURE_ID.PEARL: "lobby_daily_reward.png",
	FEATURE_ID.DAILY_GIFT: "giftIcon.png", FEATURE_ID.QUEST: "lobby_quest.png", FEATURE_ID.RANKING: "Ranking_Icon.png",
	FEATURE_ID.SHOP: "icon_medal_shop.png", FEATURE_ID.EXP_100: "icon_exp_x2.png", FEATURE_ID.WINGS_GOLDEN: "icon_golden_wing_small.png",
	FEATURE_ID.WINGS_BAT: "icon_bat_wing.png", FEATURE_ID.WINGS_ANGEL: "icon_fairy_wing.png", FEATURE_ID.RAINBOW_BULLET: "Item_Bullet_VIP.png",
	FEATURE_ID.SUN_BULLET: "Item_Bullet_VIP_SUN.png", FEATURE_ID.HUD_VIP: "Item_Avatar_VIP.png", FEATURE_ID.HUD_AVATAR: "icon_hud_gold.png",
	FEATURE_ID.SHIELD: "room_icon_shield.png", FEATURE_ID.AIM: "icon_tracker.png", FEATURE_ID.FREEZE: "icon_freeze.png",
	FEATURE_ID.DOUBLE_BULLET: "icon_speedup.png", FEATURE_ID.WINGS_1: "icon_butterfly_wings.png", FEATURE_ID.WINGS_2: "icon_bird_wings.png",
	FEATURE_ID.WINGS_3: "icon_dragon_wings.png", FEATURE_ID.WHEEL: "icon_wheel.png", FEATURE_ID.REBORN: "icon_reborn.png",
	FEATURE_ID.SLOT3: "icon_slot3.png", FEATURE_ID.POKER: "icon_poker.png", FEATURE_ID.ENDLESS_BOSS: "icon_endless_boss.png",
	FEATURE_ID.STREAK: "streak/icon_streak_lobby.png", FEATURE_ID.EVENT_23: "event13_icon.png",
}


func getIconFeatureById(featureId: int) -> String:
	return FEATURE_ICONS.get(featureId, "")


## UnlockFeatureData.FeatureConfig[featureId].name (localization key)
const FEATURE_NAMES := {
	FEATURE_ID.COMMUNITY: "TXT_COMMUNITY", FEATURE_ID.EVENT: "name_feature_event",
	FEATURE_ID.HOPE_STAR: "name_feature_hope_star", FEATURE_ID.INBOX: "inbox_title",
	FEATURE_ID.INVENTORY: "txt_inventory", FEATURE_ID.INVITE: "txt_invite_friend",
	FEATURE_ID.BC_GOLD: "name_feature_bc_gold", FEATURE_ID.BC_DIAMOND: "name_feature_bc_diamond",
	FEATURE_ID.FISH_FLIP: "name_feature_fish_flip", FEATURE_ID.BINGO: "name_feature_bingo",
	FEATURE_ID.OFFER: "name_feature_offer", FEATURE_ID.PEARL: "txt_open_clam_title",
	FEATURE_ID.DAILY_GIFT: "daily_title", FEATURE_ID.QUEST: "quest_title", FEATURE_ID.RANKING: "name_feature_ranking",
	FEATURE_ID.SHOP: "name_feature_shop", FEATURE_ID.EXP_100: "txt_item_double_exp",
	FEATURE_ID.WINGS_GOLDEN: "ATW_WING", FEATURE_ID.WINGS_BAT: "TXT_ITEM_BAT_WING",
	FEATURE_ID.WINGS_ANGEL: "txt_item_fairy_wings", FEATURE_ID.RAINBOW_BULLET: "txt_item_trail_rainbow",
	FEATURE_ID.SUN_BULLET: "txt_item_trail_sun", FEATURE_ID.HUD_VIP: "txt_item_hud_vip",
	FEATURE_ID.HUD_AVATAR: "name_feature_hud_avatar", FEATURE_ID.SHIELD: "txt_item_shield",
	FEATURE_ID.AIM: "txt_item_tracker", FEATURE_ID.FREEZE: "txt_item_freeze",
	FEATURE_ID.DOUBLE_BULLET: "txt_item_speedup", FEATURE_ID.WINGS_1: "txt_item_butterfly_wings",
	FEATURE_ID.WINGS_2: "txt_item_bird_wings", FEATURE_ID.WINGS_3: "txt_item_dragon_wings",
	FEATURE_ID.WHEEL: "txt_title_diamond_slot", FEATURE_ID.REBORN: "txt_reborn", FEATURE_ID.SLOT3: "txt_slot3",
	FEATURE_ID.POKER: "poker", FEATURE_ID.ENDLESS_BOSS: "txt_endless_boss", FEATURE_ID.STREAK: "txt_streak_name",
	FEATURE_ID.EVENT_23: "TXT_EVENT13"
}

## UnlockFeatureData.FeatureConfig[featureId].group: the lobby button the feature lives under (STREAK has none)
const FEATURE_GROUPS := {
	FEATURE_ID.COMMUNITY: FEATURE_ID.COMMUNITY, FEATURE_ID.EVENT: FEATURE_ID.EVENT,
	FEATURE_ID.HOPE_STAR: FEATURE_ID.HOPE_STAR, FEATURE_ID.INBOX: FEATURE_ID.INBOX,
	FEATURE_ID.INVENTORY: FEATURE_ID.INVENTORY, FEATURE_ID.INVITE: FEATURE_ID.INVITE,
	FEATURE_ID.BC_GOLD: FEATURE_ID.MINIGAME, FEATURE_ID.BC_DIAMOND: FEATURE_ID.MINIGAME,
	FEATURE_ID.FISH_FLIP: FEATURE_ID.MINIGAME, FEATURE_ID.BINGO: FEATURE_ID.MINIGAME,
	FEATURE_ID.OFFER: FEATURE_ID.OFFER, FEATURE_ID.PEARL: FEATURE_ID.PEARL, FEATURE_ID.DAILY_GIFT: FEATURE_ID.PEARL,
	FEATURE_ID.QUEST: FEATURE_ID.QUEST, FEATURE_ID.RANKING: FEATURE_ID.RANKING, FEATURE_ID.SHOP: FEATURE_ID.SHOP,
	FEATURE_ID.EXP_100: FEATURE_ID.SHOP, FEATURE_ID.WINGS_GOLDEN: FEATURE_ID.SHOP,
	FEATURE_ID.WINGS_BAT: FEATURE_ID.SHOP, FEATURE_ID.WINGS_ANGEL: FEATURE_ID.SHOP,
	FEATURE_ID.RAINBOW_BULLET: FEATURE_ID.SHOP, FEATURE_ID.SUN_BULLET: FEATURE_ID.SHOP,
	FEATURE_ID.HUD_VIP: FEATURE_ID.SHOP, FEATURE_ID.HUD_AVATAR: FEATURE_ID.SHOP, FEATURE_ID.SHIELD: FEATURE_ID.SHOP,
	FEATURE_ID.AIM: FEATURE_ID.SHOP, FEATURE_ID.FREEZE: FEATURE_ID.SHOP, FEATURE_ID.DOUBLE_BULLET: FEATURE_ID.SHOP,
	FEATURE_ID.WINGS_1: FEATURE_ID.SHOP, FEATURE_ID.WINGS_2: FEATURE_ID.SHOP, FEATURE_ID.WINGS_3: FEATURE_ID.SHOP,
	FEATURE_ID.WHEEL: FEATURE_ID.WHEEL, FEATURE_ID.REBORN: FEATURE_ID.REBORN, FEATURE_ID.SLOT3: FEATURE_ID.SLOT3,
	FEATURE_ID.POKER: FEATURE_ID.MINIGAME, FEATURE_ID.ENDLESS_BOSS: FEATURE_ID.MINIGAME,
	FEATURE_ID.EVENT_23: FEATURE_ID.EVENT
}


func getFeatureNameById(featureId: int) -> String:
	return FEATURE_NAMES.get(featureId, str(featureId))


func getGroupById(featureId: int) -> int:
	return FEATURE_GROUPS.get(featureId, -1)


## enableRedDotByFeatureId: the red dot of the feature's lobby button (the lobby refreshes the dots it shows)
func enableRedDotByFeatureId(featureId: int) -> void:
	var groupId := getGroupById(featureId)
	if groupId < 0:
		return
	setRedDotFeature(groupId, true)
	var lobby := ScreenMgr.getCurrScreen()
	if lobby == null or not lobby.has_method(&"refreshRedDotByFeature"):
		return
	lobby.call(&"refreshRedDotByFeature", groupId)
