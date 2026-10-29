## GuiBCInteract — ported from src/game/mini-game/menu/baucua/ui/GuiBCInteract.js
## (layout Res.GBCInteract / Res.GBCInteractGold) Menu over another player: avatar, name, id, give 1 gem / ring,
## add friend, close (back key too). Node = Cocos widget (zero size), named "interact_menu_layer".
## Subclasses (Lật Cá, Bingo) override _layout / _module / _sendGift / _mode / _vipUrl / _localizeExtra.
class_name GuiBCInteract
extends BaseNode

const BC_MODE := BCUtils.BC_MODE

var id := -111
var avatar: Avatar = null
var defaultFontSize := 0
var imagePannelScale := 1.0


func _init() -> void:
	super()
	var mode := _mode()
	syncAllChild(_layout(mode))
	defaultFontSize = Utility._settings(ui("labelName")).font_size
	Utility.setTextBtnOrange(ui("labelGive"))
	Utility.setTextBtnOrange(ui("labelAddFriend"))
	imagePannelScale = (ui("imagePannel") as Control).scale.x
	initAvatar()
	localize()
	setMode(mode)
	(ui("imagePannel") as Control).mouse_filter = Control.MOUSE_FILTER_STOP


## @override
func _layout(mode: int) -> String:
	return Res.GBCInteract if mode == BC_MODE.GEM else Res.GBCInteractGold


## @override: the mini-game module (getData(), checkVIPHUD(id))
func _module():
	return BCModule.getInstance()


## @override
func _sendGift(toId: int) -> void:
	BCModule.getInstance().sendMG2GiftRequest(toId, 1)


## @override
func _mode() -> int:
	return DataBCModule.getInstance().getMode()


## @override: initAvatarVIP keeps the url (Bầu Cua) or starts empty (Lật Cá)
func _vipUrl() -> String:
	return avatar.url if avatar else ""


## @override: extra label styling of the subclass
func _localizeExtra() -> void:
	pass


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		runActionDisappear()


func _newAvatar(url: String, border: String) -> void:
	var img: Control = ui("imageAvatar")
	if avatar:
		avatar.queue_free()
	avatar = Avatar.create(url, Avatar.AVATAR_TYPE_SQUARE, border)
	img.add_child(avatar)
	var half := img.size * img.scale * 0.5
	avatar.position = half
	avatar.adaptWithSize(half.x * 2, half.y * 2)


func initAvatar() -> void:
	_newAvatar("", "")


func initAvatarVIP() -> void:
	_newAvatar(_vipUrl(), "BCPlayerAvatarFrameGolden.png")


## initAvatarHud(hud): the url kept, the HUD's hud.getMinigameOtherAvatarFrame()
func initAvatarHud(hud) -> void:
	var border := Avatar.getMinigameOtherAvatarFrame(hud.getId()) if hud else ""
	_newAvatar(avatar.url if avatar else "", border)


func refresh() -> void:
	(ui("imagePannel") as Control).scale = Vector2.ONE * imagePannelScale
	(ui("btnGive") as BaseButton).disabled = not _module().getData().canSendGift()
	(ui("btnAddFriend") as BaseButton).disabled = FriendModule.getInstance().getData().hasFriend(id)
	setMode(_mode())


func localize() -> void:
	var give: Label = ui("labelGive")
	var add: Label = ui("labelAddFriend")
	give.text = Localization.text("txt_give")
	add.text = Localization.text("txt_add_friend")
	for n in ["labelName", "labelId", "labelAddFriend", "labelGive"]:
		Utility._settings(ui(n)).font = Utility.getDefaultFont()
	TextUtils.fitTextWidth(add, (ui("btnAddFriend") as Control).size.x - 10)  # meow.cc.adjustFontSize(label, btn, 10)
	TextUtils.fitTextWidth(give, 75)
	_localizeExtra()


func onTouchEndEvent(sender: Control) -> void:
	_module().getData().resetIdelTime()
	if sender == ui("btnAddFriend"):
		onBtnAddFriendClicked()
	elif sender == ui("btnGive"):
		_sendGift(id)
	elif sender == ui("btnClose"):
		runActionDisappear()


func onBtnAddFriendClicked() -> void:
	FriendModule.getInstance().sendAddFriendRequest(id)
	(ui("btnAddFriend") as BaseButton).disabled = true


func setUserName(n: String) -> void:
	var l: Label = ui("labelName")
	l.text = n
	Utility._settings(l).font_size = defaultFontSize
	MeowUtils.formatName(l, 200)


func setId(v: int) -> void:
	id = v
	(ui("labelId") as Label).text = Localization.text("txt_id") + ": " + str(v)
	(ui("btnAddFriend") as BaseButton).disabled = FriendModule.getInstance().getData().hasFriend(id)
	if _module().checkVIPHUD(id):
		initAvatarVIP()


func setAvatar(url: String) -> void:
	avatar.updateAvatar(url)


func setHud(hud) -> void:
	initAvatarHud(hud)


func getId() -> int:
	return id


func runActionAppear(_node = null, _callback: Callable = Callable()) -> void:
	refresh()
	ActionGame.doZoomIn(getRootNode())


func runActionDisappear() -> void:
	queue_free()


func setMode(mode: int) -> void:
	BCUtils.reloadTextureByIcon(ui("imageDiamond"), BCUtils.getIconNameInteractByMode(mode))
	if mode == BC_MODE.GOLD:
		refreshRings()


## gold mode gives rings: "@num@ x @item@" + give enabled only with rings left
func refreshRings() -> void:
	if not hasUi("textMoreInfo") or _mode() != BC_MODE.GOLD:
		return
	var n := ItemsManager.getInstance().getItemAmount(ItemConstants.ITEM_ID.RING)
	var text := Localization.text("bc_interact_menu_info").replace("@num@", MeowUtils._numStr(n)) \
		.replace("@item@", BCUtils.getIconNameInteractByMode(DataBCModule.BC_MODE.GOLD))
	ui("textMoreInfo").setString(text)  # "text_*" labels are CustomRichText (BaseNode)
	(ui("btnGive") as BaseButton).disabled = n <= 0
