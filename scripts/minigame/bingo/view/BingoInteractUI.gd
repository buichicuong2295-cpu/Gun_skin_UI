## BingoInteractUI — ported from src/game/mini-game/menu/bingo/view/BingoInteractUI.js (layout Res.GBingoInteractGold)
## Menu over another player in Bingo: the Lật Cá gold menu (rings), no VIP frame, no idle reset.
class_name BingoInteractUI
extends GuiBCInteract


func _layout(_mode: int) -> String:
	return Res.GBingoInteractGold


func _module():
	return BingoManager.getInstance()


func _sendGift(toId: int) -> void:
	BingoNetworkHandler.getInstance().sendBingoGiftRequest(toId, 1)


func _mode() -> int:
	return BCUtils.BC_MODE.GOLD


func _vipUrl() -> String:
	return ""


func _localizeExtra() -> void:
	Utility.setOutline(ui("labelName"), Color8(26, 56, 122), 2)
	Utility.setOutline(ui("labelId"), Color8(26, 56, 122), 2)
	var s := Utility._settings(ui("labelAddFriend"))
	s.shadow_color = Color8(164, 148, 148)
	s.shadow_offset = Vector2(0, 1)
	s.shadow_size = 0


func onTouchEndEvent(sender: Control) -> void:
	if sender == ui("btnAddFriend"):
		onBtnAddFriendClicked()
	elif sender == ui("btnGive"):
		_sendGift(id)
	elif sender == ui("btnClose"):
		runActionDisappear()


## setId: no VIP check in Bingo
func setId(v: int) -> void:
	id = v
	(ui("labelId") as Label).text = Localization.text("txt_id") + ": " + str(v)
	(ui("btnAddFriend") as BaseButton).disabled = FriendModule.getInstance().getData().hasFriend(id)


## setUserName: no font size reset
func setUserName(n: String) -> void:
	var l: Label = ui("labelName")
	l.text = n
	MeowUtils.formatName(l, 200)


## setMode(): the ring icon (BingoUtils.getIconInteractName) + rings left
func setMode(_m: int) -> void:
	BCUtils.reloadTextureByIcon(ui("imageDiamond"), BingoUtils.getIconInteractName())
	refreshRings()


func refreshRings() -> void:
	if not hasUi("textMoreInfo"):
		return
	var n := ItemsManager.getInstance().getItemAmount(ItemConstants.ITEM_ID.RING)
	var text := Localization.text("bc_interact_menu_info").replace("@num@", MeowUtils._numStr(n)) \
		.replace("@item@", BingoUtils.getIconInteractName())
	ui("textMoreInfo").setString(text)
	(ui("btnGive") as BaseButton).disabled = n <= 0
