## MemberShipCard — ported from src/game/member-ship/view/MemberShipLevelingPopup.js (MemberShipCard)
## (layout Ccs.MemberShipCard) A small card on the leveling popup's progress line: the card + icon, the milestone dot
## with the level, the name; active = glow, bigger, white name. setAsReview: the next card on the main popup's bar.
## Zero-size node, origin = the milestone dot.
class_name MemberShipCard
extends BaseNode

const ACTION_TIME := 0.25
const CARD_SCALE := {ACTIVE = 1.2, DEACTIVE = 0.9}

var _touchCb := Callable()
var _isActiving := false
var _cardId := -1


static func create() -> MemberShipCard:
	return MemberShipCard.new()


func _init() -> void:
	super()
	syncAllChild(Ccs.MemberShipCard)
	name = "MemberShipCard"
	var img := ui("_imgCard") as Control
	img.mouse_filter = Control.MOUSE_FILTER_STOP
	img.gui_input.connect(_onCardTouched)


func _onCardTouched(e: InputEvent) -> void:
	if not (e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and not e.pressed):
		return
	if _touchCb.is_valid():
		_touchCb.call(_cardId)
	if not _isActiving:
		actionActive()


func _txt() -> Label:
	return ui("_txtCard") as Label


func _setTextStyle(fontSize: int, color: Color, outline: Color) -> void:
	var t := _txt()
	Utility._settings(t).font_size = fontSize
	Utility.setTextColor(t, color)
	Utility.setOutline(t, outline, 1)


func actionActive() -> void:
	var glow := ui("_imgGlow") as Control
	glow.visible = true
	glow.modulate.a = 0.0
	glow.create_tween().tween_property(glow, "modulate:a", 1.0, ACTION_TIME)
	var card := ui("_imgCard") as Control
	card.scale = Vector2.ONE * CARD_SCALE.DEACTIVE
	active()
	card.scale = Vector2.ONE * CARD_SCALE.DEACTIVE
	card.create_tween().tween_property(card, "scale", Vector2.ONE * CARD_SCALE.ACTIVE, ACTION_TIME)


func active() -> void:
	_isActiving = true
	(ui("_imgGlow") as Control).visible = true
	(ui("_imgCard") as Control).scale = Vector2.ONE * CARD_SCALE.ACTIVE
	_setTextStyle(20, Color("#FFFFFF"), Color("#bf4a15"))
	UIUtils.loadTexture(ui("_imgMilestone"), "icon_member_milestone.png")


func checkAndActionDeactive() -> void:
	if not _isActiving:
		return
	var glow := ui("_imgGlow") as Control
	glow.visible = true
	glow.modulate.a = 1.0
	glow.create_tween().tween_property(glow, "modulate:a", 0.0, ACTION_TIME)
	var card := ui("_imgCard") as Control
	deactive()
	card.scale = Vector2.ONE * CARD_SCALE.ACTIVE
	card.create_tween().tween_property(card, "scale", Vector2.ONE * CARD_SCALE.DEACTIVE, ACTION_TIME)


func deactive() -> void:
	_isActiving = false
	(ui("_imgGlow") as Control).visible = false
	(ui("_imgCard") as Control).scale = Vector2.ONE * CARD_SCALE.DEACTIVE
	_setTextStyle(18, Color("#ABE0FF"), Color("#4A6795"))
	UIUtils.loadTexture(ui("_imgMilestone"), "icon_member_milestone_1.png")


func isActiving() -> bool:
	return _isActiving


func disable() -> void:
	(ui("_imgIcon") as Control).visible = false
	Utility._settings(_txt()).font_size = 18
	Utility.setTextColor(_txt(), Color("#ABE0FF"))
	_txt().text = Localization.text("txt_coming_soon")
	(ui("_imgCard") as Control).scale = Vector2.ONE * 1.15
	Utility.reloadImageTexture(ui("_imgCard"), "member_card_black.png")


func setCardInfo(cardId: int) -> void:
	_txt().text = Localization.text("txt_member_ship_card_" + str(cardId))
	(ui("_txtMilestone") as Label).text = str(cardId)
	var card := ui("_imgCard") as Control
	var icon := ui("_imgIcon") as Control
	var iconX := UIUtils.getCocosX(icon)  # Cocos keeps the icon's x when the card is resized (no doLayout)
	Utility.reloadImageTexture(card, "member_card_small_%d.png" % cardId)
	Utility.reloadImageTexture(icon, "member_icon_small_%d.png" % cardId)
	_cardId = cardId
	UIUtils.setCocosX(icon, iconX)
	UIUtils.setCocosY(icon, card.size.y * (0.475 if cardId == 4 else 0.5))


func setTouchedCallback(callback: Callable) -> void:
	_touchCb = callback


func getCardId() -> int:
	return _cardId


func setAsReview() -> void:
	deactive()
	(ui("_imgMilestone") as Control).visible = false
	_txt().visible = false
	var card := ui("_imgCard") as Control
	card.scale = Vector2.ONE * 0.74
	UIUtils.setCocosY(card, -50)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
