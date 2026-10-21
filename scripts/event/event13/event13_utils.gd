## Event13Utils — ported from src/game/event/event13/Event13Utils.js (+ EVENT13_CONFIG.MILESTONE_TYPE from
## Event13Constants.js): the "action" quests shared by Event13 / Event24 (icon, description, where to go).
## TODO(GĐ3): the gold shop in gotoFeature.
class_name Event13Utils
extends RefCounted

const MILESTONE_TYPE := {
	LOGIN = 1, PLAYING_TIME = 2, SHOOT_FISH = 3, SHOOT_BOSS = 4, CATCH_FISH = 5, CATCH_BOSS = 6, REACH_LEVEL = 7,
	GET_GOLD = 8, SPENT_GOLD = 9, GET_DIAMOND = 10, SPENT_DIAMOND = 11, ADD_FRIEND = 12, GIFT_FRIEND = 13,
	COMPLETE_QUEST = 14, SPIN_SLOT_MACHINE = 15, OPEN_MUSSEL = 16, USE_ITEM = 17,
}

const _ICONS := {
	1: "event13_icon_login.png", 2: "event13_icon_playing_time.png", 3: "event13_icon_shoot_fish.png",
	4: "event13_icon_shoot_boss.png", 5: "event13_icon_catch_fish.png", 6: "event13_icon_catch_boss.png",
	7: "event13_icon_levelup.png", 8: "event13_icon_earn_gold.png", 9: "event13_icon_use_gold.png",
	10: "event13_icon_earn_diamond.png", 11: "event13_icon_use_diamond.png", 12: "event13_icon_friend.png",
	13: "event13_icon_gift.png", 14: "event13_icon_quest.png", 15: "event13_icon_wheel.png",
	16: "event13_icon_mussle.png", 17: "event13_icon_hongtam_dandoi.png",
}


static func getIconByID(id: int) -> String:
	return _ICONS.get(id, "event13_icon.png")


static func getDescriptionByID(id: int) -> String:
	return Localization.text("txt_event13_action_%d" % id)


## getSpriteNotify(id): the action icon fitted in an item_box_vip frame (for NotificationLayer)
static func getSpriteNotify(id: int) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.texture = ResMgr.getTexture("item_box_vip.png")
	sprite.centered = false
	var icon := Sprite2D.new()
	icon.name = "icon"
	icon.texture = ResMgr.getTexture(getIconByID(id))
	sprite.add_child(icon)
	if sprite.texture and icon.texture:
		var s := sprite.texture.get_size()
		icon.position = s * 0.5
		var cur := icon.texture.get_size()
		var k: float = minf((s.x - 11) / cur.x, (s.y - 11) / cur.y)
		icon.scale = Vector2(k, k)
	return sprite


## the actions whose progress needs a fresh info request
static func checkActionNeedUpdateInfo(actionID: int) -> bool:
	return actionID in [MILESTONE_TYPE.GET_GOLD, MILESTONE_TYPE.GET_DIAMOND, MILESTONE_TYPE.COMPLETE_QUEST,
		MILESTONE_TYPE.GIFT_FRIEND, MILESTONE_TYPE.OPEN_MUSSEL]


static func gotoFeature(questId: int) -> void:
	match questId:
		MILESTONE_TYPE.LOGIN:
			pass
		MILESTONE_TYPE.SPENT_DIAMOND, MILESTONE_TYPE.SPIN_SLOT_MACHINE:
			WheelNetworkHandler.getInstance().sendWheelEnterRequest()
		MILESTONE_TYPE.GIFT_FRIEND:
			FriendModule.getInstance().showFriendLayer()
		MILESTONE_TYPE.COMPLETE_QUEST:
			QuestModule.getInstance().showQuestLayer()
		MILESTONE_TYPE.OPEN_MUSSEL:
			if DailyModule.getInstance().haveDailyReward():
				DailyModule.getInstance().showGuiDaily()
			else:
				var fid: int = UnlockFeatureData.FEATURE_ID.PEARL
				var featureLevel := UnlockFeatureData.getInstance().getLevelFeatureById(fid)
				var featureIcon := UnlockFeatureData.getInstance().getIconFeatureById(fid)
				if featureLevel > 0:
					var message := Localization.text("unlock_at").replace("@level@", str(featureLevel))
					PopupManager.showPopupInform(message, featureIcon, false, "popupInformDailyGift")
		_:
			if float(LobbyModule.getInstance().getMyUserInfo().get("gold", 0)) > 0:
				QuestUtils.checkAndJoinRoom()
			else:
				var offer := OfferData.getInstance().getFirstOfferByType(OfferConstant.TYPE.MAIN_MENU)
				if offer:
					OfferManager.getInstance().showOffer(offer.getID())
				else:
					PopupManager.showPopupUnavailable()  # TODO(GĐ3): ShopModule.openShop(SHOP_GOLD)


static func _rich(s: String, strokeColor: String, color: String) -> String:
	return "<color = %s><stroke = 2;%s>%s</stroke></color>" % [color, strokeColor, s]


## NotificationLayer.notifyEvent13AccumulateComplete(index, num, eventNameKey): "<event>: <action with the amount>"
## with the action icon. NotificationLayer is looked up at run time (scripts/system, owned by another session).
static func notifyAccumulateComplete(index: int, num: float, eventNameKey: String = "TXT_EVENT13") -> void:
	var tut := "res://scripts/tutorial/tutorial_data.gd"  # tutorialData.inTutorial() (another session's module)
	if ResourceLoader.exists(tut):
		var td = load(tut).getInstance()
		if td and td.has_method("inTutorial") and td.inTutorial():
			return
	var path := "res://scripts/system/notification_layer.gd"
	if not ResourceLoader.exists(path):
		return
	var layer = load(path).getInstance()
	if layer == null or not layer.has_method("notifyWithOneSpriteAndRichText"):
		return
	var eventName := Localization.text(eventNameKey) + ": "
	var tokens := Localization.text("txt_event13_action_%d" % index).split("@num@")
	var parts := []
	for t in tokens:
		parts.append(_rich(t, "#000000", "#FFFFFF"))
	var strNum := _rich(" " + MeowUtils.formatNumber(num, 13, true) + " ", "#FF0000", "#FCCE00")  # addPadding(1)
	var message := "<stroke = 2;#FF0000><color = #FCCE00>%s </color></stroke>" % eventName + strNum.join(parts)
	layer.notifyWithOneSpriteAndRichText(message, getSpriteNotify(index), 19)
