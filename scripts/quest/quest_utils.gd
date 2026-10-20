## QuestUtils — the quest helpers of src/utils/GameUtils.js (getQuestDescription, getQuestIconByAction,
## goToByQuestAction) + RoomModule.checkAndJoinRoom; QuestUtils.js textures / colours are in QuestConstants.
## TODO(GĐ3-5): go-to targets of modules not ported yet (friend, wheel, mini-games, slot 3, medal shop, room interact
##              popup, gun suggestion in the room, facebook authorize) show "coming soon" for now.
class_name QuestUtils
extends RefCounted

const A := QuestConstants.QUEST_ACTION


## GameUtils.getQuestDescription(actionId, itemId, targetValue)
static func getQuestDescription(actionId: int, itemId: int, targetValue: int) -> String:
	var description := Localization.text("room_quest_action_id_" + str(actionId))
	var num := RoomUtil.numberToStr(targetValue)
	match actionId:
		A.FISH_CATCH, A.FISH_COMBO:
			var fishId := MapSagaModule.getInstance().getSuitableMapFish(itemId)
			description = description.replace("@num@", num)
			description = description.replace("@type@", Localization.text(getFishName(fishId)))
		A.GUN_CATCH:
			description = description.replace("@num@", num).replace("@item@", RoomUtil.numberToStr(itemId))
		A.BETMODE_SCORE, A.BETMODE_WIN, A.SNS_INVITE, A.FREEMODE_FIRE_SCORE, A.INGAME_TICKET_CATCH, A.WHEEL_TURN, \
				A.MG2_BET_SESSION, A.MG2_BET_TICKET, A.MG2_WIN, A.MG2_WIN_TOP, A.SLOT_3, A.MG3_BET, A.MG5_BET, A.MG6_BET, \
				A.BUY_ITEM:
			description = description.replace("@num@", num)
		A.INGAME_ITEM_USE, A.USE_ITEM_BUFF:
			description = description.replace("@name@", Localization.text(getItemName(itemId)))
	if actionId == A.WHEEL_TURN:
		description = description.replace("@minigame@", Localization.text("txt_title_diamond_slot"))
	return description


## GameUtils.getQuestIconByAction(actionId, extraId)
static func getQuestIconByAction(actionId: int, extraId: int) -> String:
	match actionId:
		A.FREEMODE_PLAY, A.PAYMENT_USE, A.INGAME_RECORD, A.FINISH_ALL, A.FREEMODE_FIRE_SCORE:
			return "quest_n_icon_play_game.png"
		A.FISH_CATCH, A.FISH_COMBO:
			return ItemUtils.getIconLuckyStar(MapSagaModule.getInstance().getSuitableMapFish(extraId))
		A.GUN_CATCH:
			return "new_gun_small_%d.png" % RoomModule.getInstance().getGunIdImage(extraId)
		A.BETMODE_PLAY, A.BETMODE_SCORE, A.BETMODE_WIN, A.INGAME_SOLO_SEND:
			return "quest_n_vs.png"
		A.FRIEND_GIFT:
			return "common_small_gold.png"
		A.FRIEND_MESSAGE:
			return "quest_n_send_message.png"
		A.SNS_INVITE, A.SEND_GIFT_FRIEND:
			return "quest_n_play_friend.png"
		A.IMAGE_SHARE:
			return "quest_photo.png"
		A.SNS_AUTHORIZE:
			return "quest_share_FZ.png"
		A.INGAME_TICKET_CATCH:
			return "quest_icon_gem.png"
		A.WHEEL_TURN:
			return "icon_wheel.png"
		A.MG2_BET_SESSION, A.MG2_BET_TICKET, A.MG2_WIN, A.MG2_WIN_TOP:
			return "quest_icon_bc.png"
		A.MINIGAME_PLAY:
			return "quest_n_mg.png"
		A.MINIGAME_WIN:
			return "quest_n_win_mg.png"
		A.INGAME_ITEM_USE, A.USE_ITEM_BUFF:
			# JS compares this.itemId (undefined on GameUtils) with HEART / RING: always the item image
			return ItemUtils.getItemImage(extraId)
		A.SLOT_3:
			return "quest_n_slot_basic.png"
		A.BUY_ITEM:
			return "icon_medal_shop.png"
		A.MG3_BET:
			return "quest_bet_mg3.png"
		A.MG5_BET:
			return "quest_bet_mg5.png"
		A.MG6_BET:
			return "quest_bet_mg6.png"
	return "quest_n_icon_play_game.png"


## GameUtils.goToByQuestAction(questAction, extraId)
static func goToByQuestAction(questAction: int, extraId: int) -> void:
	var isInRoom := ScreenMgr.isInFreemodeScreen()
	match questAction:
		A.FREEMODE_PLAY, A.INGAME_RECORD, A.USE_ITEM_BUFF, A.FINISH_ALL, A.IMAGE_SHARE, A.FREEMODE_FIRE_SCORE, \
				A.INGAME_TICKET_CATCH, A.INGAME_ITEM_USE:
			if not isInRoom:
				checkAndJoinRoom()
		A.FISH_CATCH, A.FISH_COMBO:
			if not isInRoom:
				checkAndJoinRoom(MapSagaModule.getInstance().getSuitableMapFish(extraId))
		A.GUN_CATCH:
			if not isInRoom:
				checkAndJoinRoom()
		_:
			PopupManager.showPopupUnavailable()


## RoomModule.checkAndJoinRoom(fishType): the map that has the fish (or the active one) when it can be joined now,
## else the normal room
static func checkAndJoinRoom(fishType: int = 0) -> void:
	var currentScreenId := ScreenMgr.getCurScreenId()
	var defaultMap := MapSagaModule.getInstance().getSuitableMap(fishType)
	var room := RoomModule.getInstance()
	if defaultMap and defaultMap.isEnabled() and defaultMap.canJoinNow():
		var mapId := defaultMap.getMapId()
		if MapSagaUtils.getScreenIdByRoomType(mapId) != currentScreenId:
			room.sendIngameJoinExtendRoom(mapId)
	elif currentScreenId != ScreenMgr.SCREEN_ID.ROOM_NORMAL:
		room.sendIngameJoinRoom()


## ItemUtils.getFishName(fishId) (fish skin config names not ported: default name key)
static func getFishName(fishId: int) -> String:
	return "fish_name_" + str(fishId)


## ItemUtils.getName(id): the item config's name key
static func getItemName(id: int) -> String:
	var config := ItemsManager.getInstance().getItemConfig(id)
	return config._name if config else ""
