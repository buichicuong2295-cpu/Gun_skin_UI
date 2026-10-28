## MemberShipBenefitIcon — ported from src/game/member-ship/view/MemberShipBenefitIcon.js
## The icon of a benefit in a benefit milestone row: one class for the JS subclasses (Cost, Quest, HowToPay, MapSaga,
## Value, GuildAttribute, Freeze, GuildImmutable, GuildQuest, GuildScore, Attribute, BuyEnergy, StreakFreezeDays),
## chosen by MemberShipBenefitIcon.create(id, value): a member-ship/icon layout with its texts, an image or "+N%".
## Zero-size node, origin = the icon centre.
class_name MemberShipBenefitIcon
extends BaseNode

const CB := ProtoEnum.membership.CardBenefit

var _id := 0
var _value := 0.0
var _itemID := 0
var _imgScale := 1.0
var _img: TextureRect = null
var _txtValue: Label = null


## MemberShipBenefitIcon.create(id, value)
static func create(id: int, value: float = 0.0) -> MemberShipBenefitIcon:
	var icon := MemberShipBenefitIcon.new()
	icon.name = "MemberShipBenefitIcon"
	icon._id = id
	icon._value = value
	if id == CB.Energy:
		icon._itemID = ItemConstants.ITEM_ID.ENDLESS_BOSS_ENERGY
		icon._imgScale = 0.4
	icon._initCCS()
	icon._updateData()
	return icon


static func _num(v: float) -> String:
	return str(int(v)) if v == floorf(v) else str(v)


func getID() -> int:
	return _id


## res.ccs.member_ship.* (content/member-ship, the ccs-parser toJsonConfigs output of tools/studiox/member-ship/icon):
## the JS loads these; the old export JSON (Ccs.MemberShipIcon*) was deleted with the StudioX move
func _getCCSFile() -> String:
	match _id:
		CB.Cost: return Res.ccs_member_ship_IconBenefit1
		CB.RefreshQuest, CB.BuyEnergy: return Res.ccs_member_ship_IconBenefit3
		CB.GuildContrib: return Res.ccs_member_ship_IconGuildAttribute
		CB.Freeze: return Res.ccs_member_ship_IconFreeze
		CB.GuildImmutable: return Res.ccs_member_ship_IconGuildImmutale
		CB.GuildScore: return Res.ccs_member_ship_IconGuildScore
		CB.Energy: return Res.ccs_member_ship_IconAttribute
		CB.StreakKeep: return Res.ccs_member_ship_IconStreakFreezeDays
	return ""


func _getImgFile() -> String:
	return "icon_member_tut_6.png" if _id == CB.MapSaga else ""


func _initCCS() -> void:
	var ccsFile := _getCCSFile()
	if ccsFile == "":
		_initMainImage()
		return
	syncAllChild(ccsFile)


func _initMainImage() -> void:
	var imgFile := _getImgFile()
	if imgFile != "":
		_img = TextureRect.new()
		_img.texture = ResMgr.getFrame(imgFile)
		_img.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if _img.texture:
			_img.size = _img.texture.get_size()
		_img.position = -_img.size * 0.5
		_img.pivot_offset = _img.size * 0.5
		add_child(_img)
	if _id == CB.MapSaga:
		scale = Vector2.ONE * 0.8
	elif _id in [CB.BuffEventToken, CB.BuffGoldLogin, CB.BuffGoldSupport]:
		# MemberShipBenefitValueIcon: "+N%" (28, #FCCE00, outline #562F1F 2)
		_txtValue = Utility.createText("+" + _num(_value) + "%", 28)
		Utility.setTextColor(_txtValue, Color("#FCCE00"))
		Utility.setOutline(_txtValue, Color("#562F1F"), 2)
		_txtValue.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_txtValue.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_txtValue.size = Vector2(160, 40)
		_txtValue.position = -_txtValue.size * 0.5
		add_child(_txtValue)


func _label(n: String) -> Label:
	return ui(n) as Label if hasUi(n) else null


func _setText(n: String, s: String) -> void:
	var l := _label(n)
	if l:
		l.text = s


func _timeCount() -> String:
	return Localization.text("txt_time_count").replace("{1}", _num(_value))


func _updateData() -> void:
	match _id:
		CB.Cost:
			# (gc.isvn(): "= N point")
			_setText("_txtInfo1", "= " + _num(_value) + " " + Localization.text("txt_member_point"))
		CB.RefreshQuest:
			_setText("_txtInfo1", "+ " + _timeCount())
			TextUtils.fitTextWidth(_label("_txtInfo1"), 110)
			_setText("_txtInfo2", Localization.text("txt_each_day"))
		CB.GuildContrib:
			_setText("_txtInfo1", "+" + _timeCount())
			TextUtils.fitTextWidth(_label("_txtInfo1"), 110)
		CB.Freeze:
			_setText("_txtInfo1", _timeCount())
			_setText("_txtInfo2", Localization.text("txt_freemode_per_wave"))
		CB.GuildScore:
			_setText("_txtInfo1", "+" + _num(_value) + "%")
		CB.Energy:
			_setText("_txtInfo1", "+" + _num(_value))
			var config := ItemsManager.getInstance().getItemConfig(_itemID)
			var img := ui("_imgIcon") as Control
			if config and img:
				Utility.reloadImageTexture(img, config.getIcon())
			if img:
				UIUtils.setCocosWidth(img, img.size.x * _imgScale)
				UIUtils.setCocosHeight(img, img.size.y * _imgScale)
		CB.BuyEnergy:
			_setText("_txtInfo1", _timeCount())
			TextUtils.fitTextWidth(_label("_txtInfo1"), 110)
			_setText("_txtInfo2", Localization.text("txt_each_day"))
			var config := ItemsManager.getInstance().getItemConfig(ItemConstants.ITEM_ID.ENDLESS_BOSS_ENERGY)
			var spr := ui("_imgIcon") as Sprite2D
			if spr:
				if config:
					spr.texture = ResMgr.getFrame(config.getIcon())
				if spr.texture:  # UIUtils.fitMin(img, 56, 56)
					var ts := spr.texture.get_size()
					spr.scale = Vector2.ONE * minf(56.0 / ts.x, 56.0 / ts.y)
		CB.StreakKeep:
			_setText("_txtInfo1", _num(_value) + " " + Localization.text("TXT_DAY"))
			TextUtils.fitTextWidth(_label("_txtInfo1"), 110)
			_alignCenter(_label("_txtInfo1"), ui("_imgIcon") as Sprite2D)
			_setText("_txtInfo2", Localization.text("txt_per_month"))


## UIUtils.alignCenterNodes([txt, icon]): side by side, centred in their parent (_root, zero width)
func _alignCenter(txt: Label, icon: Sprite2D) -> void:
	if txt == null or icon == null or icon.texture == null:
		return
	var s := Utility._settings(txt)
	var font: Font = s.font if s.font else txt.get_theme_font(&"font")
	var wText := font.get_string_size(txt.text, HORIZONTAL_ALIGNMENT_LEFT, -1, s.font_size).x
	var wIcon := icon.texture.get_size().x * absf(icon.scale.x)
	var parent := txt.get_parent() as Control
	var center := parent.size.x * 0.5 if parent else 0.0
	var x := center - (wText + wIcon) * 0.5
	txt.position.x = x + wText * 0.5 - txt.size.x * 0.5
	icon.position.x = x + wText + wIcon * 0.5
