## GuildLeagueClaimRewardLayer — ported from src/game/guild/view/guild-league/GuildLeagueClaimRewardLayer.js
## The top-3 league reward of the last league (GuildManager.showLeagueRewardPopup): the board drops from the top and
## squashes, then the light and the gift frame fade in, the gifts pop one by one, then the title, my name, the rank
## (TOP 1..3 art, else "TOP n") and the claim button. A tap anywhere / back / claim closes it; when hidden the
## manager's function queue goes on.
## EffectConfetti (z 3) runs when the show is done.
class_name GuildLeagueClaimRewardLayer
extends PopupBehavior

var _items: Array = []  # ItemCell
var _isClaimed := false
var _isDoneAnim := false
var _rank := 0
var _avatar: Avatar = null
var _imgPopup: Control = null
var _imgFx: Control = null
var _imgFrameGift: Control = null
var _imgRank: Control = null
var _txtRank: Label = null
var _imgTitle: Control = null
var _txtUserName: Label = null
var _btnClaim: BaseButton = null
var _effectConfetti: EffectConfetti = null


static func create() -> GuildLeagueClaimRewardLayer:
	return GuildLeagueClaimRewardLayer.new()


func _init() -> void:
	super()
	_initLayer()
	_localize()


func _localize() -> void:
	(ui("_txtClaim") as Label).text = Localization.text("TXT_CLAIM")
	Utility.reloadImageTexture(_imgTitle, "ChucMung_2.png")


func ovr_rootNode() -> Control:
	return _imgPopup


func _initLayer() -> void:
	_initCCS()
	_initAvatar()
	_initEffectConfetti()
	_initData()
	_initBgr(180)
	_bgr.modulate.a = 0.95
	_bgrOpacity = 0.95
	_initState()
	_initEvent()


func _initCCS() -> void:
	syncAllChild(Ccs.GuildLeagueClaimRewardLayer)
	_imgPopup = ui("_imgPopup")
	_imgTitle = ui("_imgTitle")
	_imgRank = ui("_imgRank")
	_txtRank = ui("_txtRank")
	_imgFx = ui("_imgFx")
	_imgFrameGift = ui("_imgFrameGift")
	_txtUserName = ui("_txtUserName")
	_btnClaim = ui("_btnClaim")


func _initAvatar() -> void:
	var holder: Control = ui("_imgAvatar")
	if is_instance_valid(holder):
		_avatar = Avatar.create("", Avatar.AVATAR_TYPE_CIRCLE)
		var s := holder.size * holder.scale
		_avatar.position = s * 0.5
		_avatar.adaptWithSize(s.x, s.y)
		_avatar.updateAvatar(str(LobbyModule.getInstance().getMyUserInfo().get("avatar", "")))
		_avatar.setBorderVisible(false)
		holder.add_child(_avatar)
	_txtUserName.text = LobbyLayer.getDisplayName(LobbyModule.getInstance().getMyUserInfo())


func _initEffectConfetti() -> void:
	_effectConfetti = EffectConfetti.create()
	add_child(_effectConfetti)


## claim, back key, a tap anywhere: close (RootPopup.hide is ignored while showing)
func _initEvent() -> void:
	_btnClaim.pressed.connect(_onBtnClaimClicked)
	_imgPopup.mouse_filter = Control.MOUSE_FILTER_STOP
	_imgPopup.gui_input.connect(_onTapRelease.bind(_onBtnClaimClicked))


func _initState() -> void:
	_imgFx.visible = false
	_btnClaim.visible = false
	_imgRank.visible = false
	_txtRank.visible = false
	_imgTitle.visible = false
	_txtUserName.visible = false
	_imgFrameGift.visible = false


func _initData() -> void:
	_items = []
	_isClaimed = false
	_isDoneAnim = false


func _onBtnClaimClicked() -> void:
	hide_popup()


## the bgr's tap and the back key go through _onBtnCloseClicked: same as the claim button
func _onBtnCloseClicked() -> void:
	_onBtnClaimClicked()


func _onShowDone() -> void:
	super()
	_playAnim()
	_effectConfetti.run()


func _onHideDone() -> void:
	GuildManager.getInstance().shiftAndDoFuncQueue()
	super()


func isDoneAnim() -> bool:
	return _isDoneAnim


func getItems() -> Array:
	return _items


## show: drop from a screen higher (sine in), squash 1.1 x 0.85, back to 1; then the light / gift frame fade in
func playShowAnimation(callback: Callable) -> void:
	var winH := GameUtils.getWinSize(self).y
	_imgPopup.pivot_offset = _imgPopup.size * 0.5
	var y := _imgPopup.position.y
	_imgPopup.position.y = y - winH
	_imgPopup.scale = Vector2(0.85, 1.1)
	var t := _imgPopup.create_tween()
	t.tween_property(_imgPopup, "position:y", y, 0.7).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	t.tween_property(_imgPopup, "scale", Vector2(1.1, 0.85), 0.25).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	t.tween_property(_imgPopup, "scale", Vector2.ONE, 0.125).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	t.tween_callback(func():
		_imgFx.modulate.a = 0
		_imgFx.visible = true
		_imgFx.create_tween().tween_property(_imgFx, "modulate:a", 1.0, 0.3)
		_imgFrameGift.modulate.a = 0
		_imgFrameGift.visible = true
		_imgFrameGift.create_tween().tween_property(_imgFrameGift, "modulate:a", 1.0, 0.15)
		callback.call())
	if _bgr:
		_bgr.modulate.a = 0
		_bgr.create_tween().tween_property(_bgr, "modulate:a", _bgrOpacity, 0.2)


func setRank(rank: int) -> void:
	var img := "guild_top1.png"
	match rank:
		1: img = "guild_top1.png"
		2: img = "guild_top2.png"
		3: img = "guild_top3.png"
	_rank = rank
	var useArtText := rank >= 1 and rank <= 3
	_imgRank.visible = useArtText
	_txtRank.visible = not useArtText
	_txtRank.text = "TOP " + str(rank)
	Utility.reloadImageTexture(_imgRank, img)


func isUseArtText() -> bool:
	return _rank >= 1 and _rank <= 3


## items: ItemGiftData[] in the gift frame, spread over its width (hidden until the show is done)
func setItems(items: Array) -> void:
	var nItems := items.size()
	for item in items:
		if item:
			var cell := ItemCell.create()
			cell.setID(item.getID())
			cell.setAmount(item.getAmount())
			cell.visible = false
			formatItemCell(cell)
			_imgFrameGift.add_child(cell)
			_items.append(cell)
	if nItems > 0:
		EventUiUtils.layoutHorizontal(_items, _imgFrameGift.size * 0.5, _imgFrameGift.size.x / nItems)


func formatItemCell(item: ItemCell) -> void:
	if not item:
		return
	EventRewardUtils.formatItemCell(item, Vector2(70, 70))
	LabelStyle.setTextColor(item._txtAmount, Color.WHITE)
	LabelStyle.enableOutline(item._txtAmount, Color("#8a1d65"), 2)
	LabelStyle.setFontSize(item._txtAmount, 25)
	# anchor (0.5, 0) at (panel width / 2, 15)
	var h := item._txtAmount.get_minimum_size().y
	item._centerAmount(item._pnlBackground.size.x * 0.5, 15 + h * 0.5)
	if ItemsManager.getInstance().checkItemCategory(item.getID(), ItemConstants.CATEGORY.GUILD_MEDAL):
		item._txtAmount.visible = false


func _playAnim() -> void:
	_showReward()
	_showComponents()


func _showReward() -> void:
	var delay := 0.0
	for item in _items:
		var gift: ItemCell = item
		var t := gift.create_tween()
		t.tween_interval(delay)
		t.tween_callback(func():
			gift.visible = true
			gift.modulate.a = 1
			ProphecyWidgets.scalePopup(gift, 2.6, 1, 0))
		delay += 0.2


func _showComponents() -> void:
	var t := create_tween()
	t.tween_interval(1)
	t.tween_callback(func():
		_imgTitle.visible = true
		RewardActions.scaleIn(_imgTitle))
	t.tween_interval(0.3)
	t.tween_callback(func():
		_txtUserName.visible = true
		_txtUserName.pivot_offset = _txtUserName.size * 0.5
		RewardActions.scaleIn(_txtUserName))
	t.tween_interval(0.3)
	t.tween_callback(func():
		var useArtText := isUseArtText()
		_imgRank.visible = useArtText
		_txtRank.visible = not useArtText
		_txtRank.pivot_offset = _txtRank.size * 0.5
		RewardActions.scaleIn(_txtRank)
		RewardActions.scaleIn(_imgRank))
	t.tween_interval(0.3)
	t.tween_callback(func():
		_btnClaim.visible = true
		RewardActions.scaleIn(_btnClaim)
		_isDoneAnim = true)
