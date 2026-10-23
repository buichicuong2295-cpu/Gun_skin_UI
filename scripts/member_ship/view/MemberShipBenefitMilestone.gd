## MemberShipBenefitMilestone — ported from src/game/member-ship/view/MemberShipBenefitMilestone.js
## (layout Ccs.MemberShipBenefitMilestone) A benefit row: the frame, the benefit text (txt_member_ship_benefit_<id>,
## {1} = the value / the card price) and its icon (MemberShipBenefitIcon) on the right.
## Zero-size node, origin = the row centre (frame 405 x 58).
class_name MemberShipBenefitMilestone
extends BaseNode

const B := MemberShipConstants.BENEFIT
const TEXT_AREA := Vector2(230, 60)

var _txtColor := "<font color=#FFF6CB>"
var _txtBenefit: HtmlText = null
var _imgBenefit: MemberShipBenefitIcon = null
var _info: MemberShipBenefit = null


static func create() -> MemberShipBenefitMilestone:
	return MemberShipBenefitMilestone.new()


func _init() -> void:
	super()
	syncAllChild(Ccs.MemberShipBenefitMilestone)
	name = "MemberShipBenefitMilestone"


func getInfo() -> MemberShipBenefit:
	return _info


func getTextBenefit() -> HtmlText:
	return _txtBenefit


func setMilestoneInfo(info: MemberShipBenefit) -> void:
	if info == null:
		return
	_info = info
	var id := info.getID()
	var value := info.getValue()
	var string := _txtColor + Localization.text("txt_member_ship_benefit_" + str(id)) + "</font>"
	var label := ui("_txtBenefit") as Label if ui("_txtBenefit") is Label else null
	match id:
		B.COST:
			var cost := MemberShipData.getInstance().getCost()
			var currencySymbol := str(GC.MARKET.get("currencySymbol", "$"))
			string = string.replace("{1}", "<font color=#FCCE00> " + MemberShipBenefitIcon._num(cost) + currencySymbol + "</font>")
		B.BUFF_EVENT_TOKEN, B.BUFF_GOLD_LOGIN, B.BUFF_GOLD_SUPPORT, B.REFRESH_QUEST:
			string = string.replace("{1}", MemberShipBenefitIcon._num(value))
		B.HOW_TO_PAY:
			if label:
				Utility._settings(label).font_size = 22
				UIUtils.setCocosWidth(label, 360)
				UIUtils.setCocosHeight(label, 222)
	_txtBenefit = MemberShipUtils.html(ui("_txtBenefit"))
	_nodes["_txtBenefit"] = _txtBenefit
	if _txtBenefit:
		_txtBenefit.setString(string)
		pass  # (JS: meow.cc.adjustFontSizeWithArea(this._txtBenefit, cc.size(230, 60)) commented out)
	_imgBenefit = MemberShipBenefitIcon.create(id, value)
	ui("_nodeIcon").add_child(_imgBenefit)


## meow.cc.adjustFontSizeWithArea(text, size): shrink the font until the wrapped text fits the area
static func _adjustFontSizeWithArea(text: HtmlText, area: Vector2) -> void:
	var font: Font = text._defaultFont if text._defaultFont else Utility.getDefaultFont()
	var fontSize := text.getFontSize()
	var plain := text.getPlainString()
	while fontSize > 8:
		var h := font.get_multiline_string_size(plain, HORIZONTAL_ALIGNMENT_LEFT, area.x, fontSize).y
		if h <= area.y:
			break
		fontSize -= 1
	if fontSize != text.getFontSize():
		text.setDefaultFontSize(fontSize)


## show(delay): zoom in (ActionUtils.zoomPopup)
func show_(delay: float = 0.0) -> void:
	scale = Vector2.ONE
	modulate.a = 0.0
	var t := create_tween()
	t.tween_interval(delay)
	t.tween_callback(func(): scale = Vector2.ONE * 0.5)
	t.tween_property(self, "modulate:a", 1.0, 0.15)
	t.parallel().tween_property(self, "scale", Vector2.ONE, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
