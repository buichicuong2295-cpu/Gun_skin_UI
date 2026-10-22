## EventZLPBanner — ported from src/game/shop/ui/vn/EventZLPBanner.js (EventZLPBanner_1 / _2; layouts
## res.ZLP_BANNER_1 / 2) + ZLPOfferIcon.js (inner class ZLPOfferIcon). (JS renamed from EventZalopayBanner /
## ZaloPayOfferIcon.)
## The ZLP sale banner: first pay (-90%) or repay (-50%); "pay" asks the 50k gold pack by ZLP (by banner).
## Opening it tells the server it was viewed (ZLP_BANNER_VIEW 0 / 1). The lobby offer column shows a ZLP sale
## icon with the time left (ZLPOfferIcon) that opens the banner.
class_name EventZLPBanner
extends PopupBehavior

const TYPE := {SALE_90 = 0, SALE_50 = 1}
const NAME := ["Event_ZLP_Banner_1", "Event_ZLP_Banner_2"]
const PRICE := [5000, 35000]

var _type := 0


static func create(type: int) -> EventZLPBanner:
	if type != TYPE.SALE_90 and type != TYPE.SALE_50:
		return null
	var b := EventZLPBanner.new()
	b._type = type
	b.name = NAME[type]
	b._build()
	return b


func _build() -> void:
	syncAllChild(getFileCCS(_type))
	_initPopup()
	(ui("_imgPopup") as Control).mouse_filter = Control.MOUSE_FILTER_STOP
	(ui("_btnPay") as BaseButton).pressed.connect(_onBtnPayClicked)
	ShopModule.getInstance().sendZLPViewBanner(_type)


## res.ZLP_BANNER_1 / 2 (content/popup/ZLPPromoBanner1 / 2); the old Zalopay* scene until the Res table lists it
static func getFileCCS(type: int) -> String:
	var path := "res://scenes/content/popup/ZLPPromoBanner%d.tscn" % (type + 1)
	if ResourceLoader.exists(path):
		return path
	return "res://scenes/content/popup/ZalopayPromoBanner%d.tscn" % (type + 1)


func _onBtnPayClicked() -> void:
	var sm := ShopModule.getInstance()
	sm._isHaveZLP = false
	sm.cmdSendShopZLPNew(ShopConstant.SHOP_TYPE.SHOP_GOLD, 50000, true)
	hide_popup()


func getPrice() -> int:
	return PRICE[_type]


func getTypeString() -> String:
	return "fisrt_pay" if _type == TYPE.SALE_90 else "re_pay"


static func getImageIcon(type: int) -> String:
	match type:
		TYPE.SALE_90: return "zlp_sale_90.png"
		TYPE.SALE_50: return "zlp_sale_50.png"
	return ""


## ZLPOfferIcon: the ZLP sale icon (0.35) and the time left of the offer (from a day before the end);
## gone when the offer ends. Zero-size node, origin = the icon centre (content SIZE).
class ZLPOfferIcon extends Control:
	const SIZE := Vector2(80, 75)

	var _type := -1
	var _endTime := 0.0
	var _btnOffer: TextureButton = null
	var _txtTime: Label = null

	static func create(type: int) -> ZLPOfferIcon:
		var i := ZLPOfferIcon.new()
		i._type = type
		i._initUI()
		return i

	func _initUI() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		_btnOffer = TextureButton.new()
		_btnOffer.name = "_btnOffer"
		_btnOffer.texture_normal = ResMgr.getFrame(EventZLPBanner.getImageIcon(_type))
		if _btnOffer.texture_normal:
			_btnOffer.size = _btnOffer.texture_normal.get_size()
		_btnOffer.pivot_offset = _btnOffer.size * 0.5
		_btnOffer.scale = Vector2.ONE * 0.35
		_btnOffer.position = -_btnOffer.size * 0.5
		_btnOffer.pressed.connect(func(): ShopModule.getInstance().showEventZLPBanner(Callable(), _type))
		add_child(_btnOffer)
		_txtTime = Utility.createText("", 20)
		_txtTime.name = "_txtTime"
		var ls := Utility._settings(_txtTime)
		ls.font_color = Color("#FFFB91")
		ls.outline_color = Color.BLACK
		ls.outline_size = 2
		add_child(_txtTime)
		set_process(false)

	func _ready() -> void:
		setEndTime()
		scale = Vector2.ZERO
		create_tween().tween_property(self, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	func setEndTime() -> void:
		_endTime = ShopModule.getInstance().getZlpOfferExpiredTime()
		var remain := _endTime - TimeUtil.now()
		if remain <= 0:
			queue_free()
		elif remain >= 86400:
			setTextEndTime(remain)
		else:
			set_process(true)

	func setTextEndTime(remain: float) -> void:
		_txtTime.text = TimeUtil.formatCountdownTime(remain)
		_txtTime.reset_size()
		_txtTime.position = Vector2(_btnOffer.size.x * 0.426 * 0.35 - SIZE.x * 0.5, SIZE.y * 0.5 + 5) - _txtTime.size * 0.5

	func _process(_dt: float) -> void:
		var remain := _endTime - TimeUtil.now()
		if remain <= 0:
			set_process(false)
			queue_free()
			return
		setTextEndTime(remain)

	func getType() -> int:
		return _type
