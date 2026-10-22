## MiniGameManager — ported from src/game/mini-game/controller/MiniGameManager.js
## (+ MenuLayer.onBtnMiniGameClicked / refreshRedDotMiniGame, LobbyModule.canJoinMinigame,
## BCModule.sendMinigameUseItem + MinigameUseItemRequest / MinigameUseItemResponse)
## Which mini-games the menu lists comes from the server GAME_FUNCTION flags (SystemModule).
class_name MiniGameManager
extends RefCounted

const MINIGAME_ID := MiniGameConstants.MINIGAME_ID

static var _instance: MiniGameManager = null

var miniGameMenu: Node = null


static func getInstance() -> MiniGameManager:
	if _instance == null:
		_instance = MiniGameManager.new()
	return _instance


func refreshMenu() -> void:
	if is_instance_valid(miniGameMenu):
		miniGameMenu.refresh()


func getMiniGameIds() -> Array:
	var ids := []
	if SystemModule.isOn("USE_ENDLESS_BOSS"):
		ids.append(MINIGAME_ID.ENDLESS_BOSS)
	if SystemModule.isOn("NOCINDEX_FEATURE_ENABLED"):
		ids.append(MINIGAME_ID.NOC_INDEX)
	if SlotThreeData.getInstance().isEnable():
		ids.append(MINIGAME_ID.SLOT_THREE)
	if SystemModule.isOn("MINIGAME2_TICKET"):
		ids.append(MINIGAME_ID.DICE_GAME_GEM)
	if SystemModule.isOn("MINIGAME2_GOLD"):
		ids.append(MINIGAME_ID.DICE_GAME_GOLD)
	if SystemModule.isOn("MINIGAME3_SERVICE"):
		ids.append(MINIGAME_ID.FLIP_FISH)
	if SystemModule.isOn("MINIGAME5_SERVICE"):
		ids.append(MINIGAME_ID.BINGO)
	# POKER: commented out in the JS client (USE_MINIGAME_06 && PokerData.isAvailable())
	return ids


## showMenu: one MiniGameMenu on the running screen; a second call only re-taps the endless boss hand
## TODO(GĐ5): NocIndex lazy load group, CUSTOM_EVENT.ENDLESS_BOSS_HAND_TAP
func showMenu() -> void:
	var scene := ScreenMgr.getCurrScreen()
	if not is_instance_valid(scene):
		return
	if is_instance_valid(scene.get_node_or_null("mini_game_menu")):
		return
	var menu := MiniGameMenu.new()
	menu.name = "mini_game_menu"
	scene.add_child(menu)
	menu.show_menu()


func setMenu(menu: Node) -> void:
	miniGameMenu = menu


func getMenu() -> Node:
	return miniGameMenu if is_instance_valid(miniGameMenu) else null


## MenuLayer.onBtnMiniGameClicked
## TODO(GĐ2): tutorial.inTutorial() -> showPopupFeatureComingSoon
func onBtnMiniGameClicked() -> void:
	if getMiniGameIds().is_empty():
		PopupManager.showPopupUnavailable()  # showPopupFeatureComingSoon
	else:
		showMenu()
	UnlockFeatureData.getInstance().setRedDotFeature(UnlockFeatureData.FEATURE_ID.MINIGAME, false)


## MenuLayer.refreshRedDotMiniGame: lobby button red dot = unlock red dot or any item red dot
func hasRedDotMiniGame() -> bool:
	var ids := getMiniGameIds()
	if ids.is_empty():
		return false
	if UnlockFeatureData.getInstance().checkRedDotFeature(UnlockFeatureData.FEATURE_ID.MINIGAME):
		return true
	for id in ids:
		if MiniGameSingleItem.hasReddot(id):
			return true
	return false


## LobbyModule.canJoinMinigame(id): gem for DICE_GAME_GEM, gold for the others
static func canJoinMinigame(minigameId: int) -> bool:
	var me := LobbyModule.getInstance().getMyUserInfo()
	var data: Dictionary = LobbyModule.getInstance()._data
	if minigameId == MINIGAME_ID.DICE_GAME_GEM:
		return me.get("ticket", 0) >= data.get("MIN_GEM_MINIGAME", 0)
	return me.get("gold", 0) >= data.get("MIN_GOLD_MINIGAME", 0)


## showPopupNotEnoughResource(minigameID): "need N gold/gem" -> bankrupt flow
func showPopupNotEnoughResource(minigameID: int) -> void:
	var data: Dictionary = LobbyModule.getInstance()._data
	var resourceName := Localization.text("txt_gold")
	var requiredAmount = data.get("MIN_GOLD_MINIGAME", 0)
	PopupRuleManager.setResourceId(ItemConstants.ITEM_ID.GOLD)
	if minigameID == MINIGAME_ID.DICE_GAME_GEM:
		PopupRuleManager.setResourceId(ItemConstants.ITEM_ID.GEM)
		resourceName = Localization.text("txt_item_gem")
		requiredAmount = data.get("MIN_GEM_MINIGAME", 0)
	var message := StrUtils.formatStr(Localization.text("txt_join_minigame_not_enough_res"),
		[resourceName, requiredAmount, resourceName])
	var popup := PopupManager.inform(message, Emoticon.random(-1), func():
		PopupRuleManager.popupBankruptFromUserAction(true))
	if popup and popup.has_method(&"setRichTextEnabled"):
		popup.setRichTextEnabled(true)


## BCModule.sendMinigameUseItem(itemId, amount)
func sendMinigameUseItem(itemId: int, amount: int) -> void:
	var req := MinigameUseItemRequest.new()
	req.itemId = itemId
	req.amount = amount
	Net.sendPacket(req)


## BCRequests.js MinigameUseItemRequest (the JS field is named userId but carries the item id)
class MinigameUseItemRequest extends OutPacket:
	var itemId := 0
	var amount := 0

	func getId() -> int:
		return PacketId.MINIGAME_USE_ITEM

	func writeData() -> void:
		putInt(itemId)
		putInt(amount)


## BCResponses.js MinigameUseItemResponse (MINIGAME_USE_ITEM is read by every mini-game handler)
class MinigameUseItemResponse extends InPacket:
	var result := 0
	var userId := 0
	var itemId := 0
	var amount := 0
	var expireTime := 0  # second

	func readData() -> void:
		result = getInt()
		userId = getInt()
		itemId = getInt()
		amount = getInt()
		expireTime = getInt()
