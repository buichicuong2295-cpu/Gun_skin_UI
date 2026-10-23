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
	var room := RoomModule.getInstance()
	match questAction:
		A.INGAME_ITEM_USE:
			if isInRoom:
				showInteractPopupForQuestGift(extraId)
			else:
				checkAndJoinRoom()
		A.FREEMODE_PLAY, A.INGAME_RECORD, A.USE_ITEM_BUFF, A.FINISH_ALL, A.IMAGE_SHARE, A.FREEMODE_FIRE_SCORE, 				A.INGAME_TICKET_CATCH:
			if not isInRoom:
				checkAndJoinRoom()
		A.FISH_CATCH, A.FISH_COMBO:
			if not isInRoom:
				checkAndJoinRoom(MapSagaModule.getInstance().getSuitableMapFish(extraId))
		A.GUN_CATCH:
			room.setGunPowerSuggest(extraId)
			if not isInRoom:
				checkAndJoinRoom()
			elif room.getCurrentGunPower() < extraId:  # a bigger gun already: nothing to do
				room.checkAndChangeGun(room._myCurrGunId, true)
		A.FRIEND_GIFT, A.FRIEND_MESSAGE, A.SNS_INVITE, A.SEND_GIFT_FRIEND:
			FriendModule.getInstance().showFriendLayer(PopupManager.getParentForPopup(), 0, questAction)
		A.WHEEL_TURN:
			if isInRoom:
				_popupAskLeaveRoomToDoQuest(func():
					room.sendIngameLeaveZone(true)
					WheelNetworkHandler.getInstance().sendWheelEnterRequest())
			else:
				WheelNetworkHandler.getInstance().sendWheelEnterRequest()
		A.MG2_BET_SESSION, A.MG2_BET_TICKET, A.MG2_WIN, A.MG2_WIN_TOP, A.MINIGAME_PLAY, A.MINIGAME_WIN:
			goToLobbyAndDoCallback(func(): MiniGameManager.getInstance().showMenu())
		A.SLOT_3:
			if SlotThreeData.getInstance().isEnable():
				goToLobbyAndDoCallback(func(): SlotThreeManager.getInstance().goToSlot3())
		A.BUY_ITEM:
			if not isInRoom or not showMedalShopQuickBuy():
				MedalShopModule.getInstance().showMedalShop(extraId)
		A.MG3_BET:
			if isInRoom:
				room.sendIngameLeaveZone(true)
			LatCaModule.getInstance().goToMinigame()
		A.MG5_BET:
			if isInRoom:
				room.sendIngameLeaveZone(true)
			BingoManager.getInstance().goToMinigame()
		_:
			# SNS_AUTHORIZE (Facebook authorize), MG6_BET (poker): not in this client
			PopupManager.showPopupUnavailable()


## RoomModule.showInteractPopupForQuestGift(itemId): a rose / heart / ring quest opens the interact popup of a random
## other player in the room
static func showInteractPopupForQuestGift(itemId: int) -> void:
	var scene := RoomScene.instance
	if scene == null or not is_instance_valid(scene):
		return
	if not [ItemConstants.ITEM_ID.ROSE, ItemConstants.ITEM_ID.HEART, ItemConstants.ITEM_ID.RING].has(itemId):
		return
	var myId := int(LobbyModule.getInstance().getMyUserInfo().get("userId", 0))
	var users := []
	for p in scene.listPlayers:
		if is_instance_valid(p) and p.userInfo and int(p.userInfo.get("userId", 0)) != myId:
			users.append(p.userInfo)
	if not users.is_empty():
		RoomModule.getInstance().showGuiUseItem(users.pick_random())


## RoomModule.showMedalShopQuickBuy: the room's quick-buy medal shop (false outside a room)
static func showMedalShopQuickBuy() -> bool:
	var scene := RoomScene.instance
	if scene == null or not is_instance_valid(scene):
		return false
	MedalShopModule.getInstance().sendMedalShopInfoRequest(MedalShopData.FROM_FREEMODE)
	MedalShopQuickBuyPopup.showPopup(scene)
	return true


## GameUtils.goToLobbyAndDoCallback: in the lobby now, else ask to leave the room, then the callback 1.2 s after the lobby
static func goToLobbyAndDoCallback(callback: Callable) -> void:
	if ScreenMgr.getCurScreenId() == ScreenMgr.SCREEN_ID.LOBBY:
		callback.call()
		return
	_popupAskLeaveRoomToDoQuest(func():
		RoomModule.getInstance().sendIngameLeaveZone(true)
		ScreenMgr.viewScreenById(ScreenMgr.SCREEN_ID.LOBBY, func():
			(Engine.get_main_loop() as SceneTree).create_timer(1.2).timeout.connect(callback)))


## GameUtils._popupAskLeaveRoomToDoQuest
static func _popupAskLeaveRoomToDoQuest(yesCallback: Callable) -> void:
	PopupManager.showPopupConfirm("PopupLeaveRoom", Localization.text("txt_leave_room_to_do_quest"),
		Emoticon.random(Emoticon.GROUP_POSITIVE), yesCallback)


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
