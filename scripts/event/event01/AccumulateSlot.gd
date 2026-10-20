## AccumulateSlot — ported from src/game/event/event01/ui/accumulateSlot.js (layout Res.EVENT01_ACC_SLOT)
## One pay milestone: chest icon, gifts, status text / progress bar, claim button or "received" stamp.
## The node is the 480 x 96 slot (top-left = Cocos bottom-left of the list cell).
class_name AccumulateSlot
extends BaseNode

var index := 0
var listGift: Array = []

var imageBgr: Control
var imageBg: Control
var btnReceive: BaseButton
var imageReddot: Control
var imageIcon: Control
var spriteprogressBg: Sprite2D
var progressBarprogress: TextureProgressBar
var textStatus: Control  # CustomRichText
var spriteReceived: Control
var labelReceive: Label
var spriteDisable: Control
var imagePosGift: Control
var spriteTriangle: Sprite2D


static func create() -> AccumulateSlot:
	var s := AccumulateSlot.new()
	s._ctor()
	return s


func _ctor() -> void:
	syncAllChild(Res.EVENT01_ACC_SLOT)
	LayoutUtils.freezeAnchors(_rootNode)
	imageBgr = ui("imageBgr")
	imageBg = ui("imageBg")
	btnReceive = ui("btnReceive")
	imageReddot = ui("imageReddot")
	imageIcon = ui("imageIcon")
	spriteprogressBg = ui("spriteprogressBg")
	progressBarprogress = ui("progressBarprogress")
	textStatus = ui("textStatus")
	spriteReceived = ui("spriteReceived")
	labelReceive = ui("labelReceive")
	spriteDisable = ui("spriteDisable")
	imagePosGift = ui("imagePosGift")
	spriteTriangle = ui("spriteTriangle")
	imageBg.visible = false
	labelReceive.text = Localization.text("daily_received_text")
	if GC.DEFAULT_LANGUAGE == LangsConfig.MM:
		LabelStyle.setFontSize(labelReceive, 10)
		textStatus.setDefaultSize(15)
	elif GC.DEFAULT_LANGUAGE == LangsConfig.RU:
		LabelStyle.setFontSize(labelReceive, 10)
		textStatus.setDefaultSize(10)
	# TODO: gc.isEnglishLanguage / isbr / isSpanishLanguage font sizes (market helpers not ported)
	EventUiUtils.setLocalZOrder(spriteDisable, 10)
	spriteDisable.visible = false


## milestone: AccumulatePayModule.MilestonePay
func setInfo(milestone, payValue: float, inprogress: bool, idx: int) -> void:
	index = idx
	for g in listGift:
		if is_instance_valid(g):
			g.queue_free()
	var icon := mini(idx + 1, 8)
	Utility.reloadImageTexture(imageIcon, "Chest_0%d.png" % icon)
	# posBegin: imagePosGift's bottom-left (Cocos, imageBgr space)
	var posGift := EventUiUtils.getPos(imagePosGift)
	var posBegin := Vector2(posGift.x - imagePosGift.size.x * 0.5, posGift.y - imagePosGift.size.y * 0.5)
	var w := 69.0
	if milestone.giftSize >= 4:
		w = 65
		posBegin.x -= 8
	for i in milestone.giftSize:
		var gift := AccumulateGiftSlot.create()
		gift.setInfo(milestone.giftList[i])
		imageBgr.add_child(gift)
		# a cc.Layer: setPosition places its bottom-left
		var p := posBegin + Vector2(w * i, 0)
		gift.position = Vector2(p.x, imageBgr.size.y - p.y - gift.size.y)
		listGift.append(gift)

	if milestone.status == 2:
		spriteReceived.visible = true
		spriteDisable.visible = true
		btnReceive.visible = false
		imageBg.visible = false
		_progressVisible(false)
		textStatus.setString(Localization.text("txt_accumulate_opened"))
	elif milestone.status == 1:
		spriteReceived.visible = false
		spriteDisable.visible = false
		btnReceive.visible = true
		btnReceive.disabled = false
		btnReceive.modulate.a = 1
		imageReddot.visible = true
		_progressVisible(false)
		textStatus.setString(Localization.text("txt_accumulate_finish"))
		Utility.reloadImageTexture(imageBg, "GreenBox.png")
		imageBg.visible = true
	else:
		spriteReceived.visible = false
		spriteDisable.visible = false
		btnReceive.visible = true
		btnReceive.disabled = true
		btnReceive.modulate.a = 150 / 255.0
		imageReddot.visible = false
		_progressVisible(false)
		if inprogress:
			var need: float = milestone.milestone - payValue
			var str := Localization.text("txt_accumulate_progress")
			if GC.DEFAULT_LANGUAGE == LangsConfig.RU:
				str = str.replace("size = 24", "size = 13")
			str = str.replace("@num@", MeowUtils.formatNumber(need, 5, true))
			textStatus.setString(str)
			_progressVisible(true)
			var per: float = payValue / milestone.milestone
			progressBarprogress.value = per * 100
			# setPositionX(bgWidth * per - 3): Cocos x from the bar's left edge; Sprite2D children are centre based
			var bgW := spriteprogressBg.texture.get_size().x if spriteprogressBg.texture else 0.0
			spriteTriangle.position.x = bgW * per - 3 - bgW * 0.5
			Utility.reloadImageTexture(imageBg, "BlueBox.png")
			imageBg.visible = true
		else:
			textStatus.setString(Localization.text("txt_accumulate_pending"))


func _progressVisible(v: bool) -> void:
	spriteprogressBg.visible = v
	progressBarprogress.visible = v
	spriteTriangle.visible = v


func onTouchEndEvent(sender: Control) -> void:
	if sender == btnReceive:
		btnReceive.disabled = true
		AccumulatePayModule.getInstance().sendAccumulateClaimRequest(index)
