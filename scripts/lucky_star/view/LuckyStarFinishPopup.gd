## LuckyStarFinishPopup — ported from src/game/luckyStar/view/LuckyStarFinishPopup.js + LuckyStarFinishPopup2.js
## (layout Ccs.LuckyStarFinishPopup2): the quest is done: the gifts, "caught N <fish>", "with gun P"; gold bursts
## and after 3 s the popup flies into my gun (room) or the lobby's gold; then the gold goes onto the gun (room,
## claim answered) or the claim is sent (lobby). In a room the claim is sent at once.
## TODO(GĐ3): share (ShareImageModule) — the share button stays hidden as on web.
class_name LuckyStarFinishPopup
extends PopupBehavior

var haveReward := false
var _txtContent1 = null
var _txtContent2 = null
var _closing := false


static func create() -> LuckyStarFinishPopup:
	return LuckyStarFinishPopup.new()


func _init() -> void:
	super()
	syncAllChild(Ccs.LuckyStarFinishPopup2)
	_initPopup(180)
	_btnClose = null
	(ui("_imgPopup") as Control).mouse_filter = Control.MOUSE_FILTER_STOP
	for pair in [["_txtContent1", "_txtContent1"], ["_txtContent2", "_txtContent2"]]:
		var lbl = ui(pair[0])
		var rich = CustomRichText.createFromText(lbl) if lbl is Label else lbl
		set(pair[1], rich)
	ui("_btnShare").visible = false
	_localize()


func _localize() -> void:
	_setText(ui("_txtReceive"), Localization.text("TXT_LUCKY_STAR_RECEIVE"))
	_setText(ui("_txtContent"), Localization.text("TXT_LUCKY_STAR_CONTENT_COMPLETE"))
	_setText(ui("_txtShare"), Localization.text("text_share"))
	Utility.reloadImageTexture(ui("_imgTitle"), "ChucMung_6.png")


static func _setText(n, s: String) -> void:
	if n is Label:
		n.text = s
	elif n != null and n.has_method(&"setString"):
		n.setString(s)


## no outside / back close: it closes itself
func _onBtnCloseClicked() -> void:
	pass


func _ready() -> void:
	super()
	updateInfo()
	if ScreenMgr.isInFreemodeScreen():
		LuckyStarNetworkHandler.getInstance().sendLuckyStarClaimRequest()


func updateInfo() -> void:
	var info := LuckyStarManager.getInstance().getLuckyStarInfo()
	if info == null:
		queue_free()
		return
	_setGiftList(info.getListGift())
	_setFishId(info.getFishID(), info.getFishAmount())
	_setGunPower(info.getGunPower())
	get_tree().create_timer(0.4).timeout.connect(func():
		if is_instance_valid(self):
			effectCoin())


## each gift: amount + icon centred, 70 apart, 40 below "you receive"
func _setGiftList(giftList: Array) -> void:
	var root: Control = ui("_layoutRoot")
	var rec: Control = ui("_txtReceive")
	var y := LuckyStarPopup._centre(rec).y + 40
	var cx := root.size.x * 0.5
	for g in giftList:
		var label := Utility.createText(MeowUtils.formatNumber(g["amount"], 11, true), 45)
		var ls := Utility._settings(label)
		ls.font_color = Color8(246, 237, 21)
		ls.outline_color = Color8(16, 102, 138)
		ls.outline_size = 6
		label.size = label.get_minimum_size()
		root.add_child(label)
		var icon := TextureRect.new()
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon.texture = ResMgr.getTexture(ItemUtils.getItemImage(g["itemID"]))
		var isz: Vector2 = icon.texture.get_size() if icon.texture else Vector2(60, 60)
		var s := LuckyStarConstants.getScaleIcon(g["itemID"])
		icon.size = isz
		icon.pivot_offset = isz * 0.5
		icon.scale = Vector2.ONE * s
		root.add_child(icon)
		# UIUtils.alignCenterNodes([label, icon])
		var w := label.size.x + isz.x * s
		var lx := cx - w * 0.5
		label.position = Vector2(lx, y - label.size.y * 0.5)
		icon.position = Vector2(lx + label.size.x + isz.x * s * 0.5, y + 5) - isz * 0.5
		y += 70


func _setFishId(fishId: int, amount: int) -> void:
	var name_ := ("%d %s" % [amount, Localization.text("fish_name_%d" % fishId)]).to_upper()
	if _txtContent1:
		_txtContent1.setString(Localization.text("TXT_LUCKY_STAR_FINISH_CONTENT_1").replace("@name@", name_))


func _setGunPower(power: int) -> void:
	if _txtContent2:
		_txtContent2.setString(Localization.text("TXT_LUCKY_STAR_FINISH_CONTENT_2").replace("@gun@", str(power)))


func forReward() -> void:
	haveReward = true


## 80 coins burst, then the popup leaves
func effectCoin() -> void:
	var win := GameUtils.getWinSize(self)
	var center := Vector2(win.x * 0.5, win.y * 0.45)
	var dx := win.x * 2.0 / 3.0
	ActionUtils.showEffectExploreGold(self, center, [center.x - dx, center.x + dx], [0, 0], 80, 1000)
	Sound.playSoundEffect(SoundEffects.gold)
	hide_popup()


## after 3 s: flies small into my gun (room) or the lobby's gold, then gives the reward / claims
func hide_popup() -> void:
	if _closing:
		return
	_closing = true
	var target: CanvasItem = null
	if ScreenMgr.isInFreemodeScreen():
		var room = RoomScene.instance
		if room and room.myGun:
			target = room.myGun
	else:
		var lobby := StreakRewardPopup._lobbyLayer()
		if lobby:
			target = StreakRewardPopup._lobbyItemDesNode(lobby, ItemConstants.ITEM_ID.GOLD)
	var root := ovr_rootNode()
	var t := create_tween()
	t.tween_interval(3.0)
	if _bgr:
		t.tween_callback(func(): _bgr.create_tween().tween_property(_bgr, "modulate:a", 0.0, 0.1))
	if target and is_instance_valid(target) and root:
		var to: Vector2 = target.get_global_transform_with_canvas().origin
		var local := (root.get_parent() as CanvasItem).get_global_transform_with_canvas().affine_inverse() * to
		root.pivot_offset = root.size * 0.5
		t.tween_property(root, "position", local - root.size * 0.5, 0.3)
		t.parallel().tween_property(root, "scale", Vector2.ONE * 0.011, 0.3)
	t.tween_callback(_finish)


func _finish() -> void:
	if haveReward:
		if ScreenMgr.isInFreemodeScreen():
			LuckyStarManager.getInstance().effectRoomReward()
	elif ScreenMgr.getCurScreenId() == ScreenMgr.SCREEN_ID.LOBBY:
		LuckyStarNetworkHandler.getInstance().sendLuckyStarClaimRequest()
	queue_free()
