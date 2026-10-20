## FishCell — ported from src/game/fish-lib/view/FishCell.js (built in code like the JS ccui.Widget)
## Zero-size node whose origin is the cell centre (Cocos widget anchor 0.5): position / scale it directly.
## TODO(GĐ3): FishInfoLayer (info button), IN-market snake icon.
class_name FishCell
extends Control

var _fishConfigData: FishConfigData = null
var _fishID := -1
var _fishType := -1

var _imgFrame: TextureRect
var _imgPosFish: Control
var _imgFish: TextureRect
var _txtValue: Label
var _txtName: Label
var _btnInfo: TextureButton
var _btnBig: TextureButton
var _imgVip: TextureRect
var _txtVip: Label
var _valueX := 0.0  # Cocos x of _txtValue (setIsVip moves it)


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_initChildren()
	_initEvents()


func _initChildren() -> void:
	_imgFrame = _createImage("Frame_basic.png")
	add_child(_imgFrame)
	_imgFrame.position = -_imgFrame.size * 0.5
	var fw := _imgFrame.size.x
	var fh := _imgFrame.size.y

	_imgPosFish = Control.new()
	_imgPosFish.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_imgPosFish.size = Vector2(160, 130)
	_imgFrame.add_child(_imgPosFish)
	Utility.setCenter(_imgPosFish, Vector2(fw * 0.5, fh * 0.595), fh)

	_imgFish = _createImage("cathantai_cell.png")
	_imgFrame.add_child(_imgFish)
	Utility.setCenter(_imgFish, Vector2(fw * 0.5, fh * 0.595), fh)

	_txtValue = Utility.createText("", 26)
	Utility.setOutline(_txtValue, Color.BLACK, 1)
	_imgFrame.add_child(_txtValue)
	_valueX = fw * 0.5
	Utility.setCenter(_txtValue, Vector2(_valueX, fh * 0.14), fh)

	_txtName = Utility.createText("", 22)
	Utility.setOutline(_txtName, Color.BLACK, 1)
	_imgFrame.add_child(_txtName)
	Utility.setCenter(_txtName, Vector2(fw * 0.5, fh * 0.905), fh)

	_btnInfo = _createButton("common_btn_help.png")
	_imgFrame.add_child(_btnInfo)
	Utility.setCenter(_btnInfo, Vector2(fw * 0.94, fh * 0.985), fh)
	_btnInfo.scale = Vector2(0.5, 0.5)

	_btnBig = _createButton("Frame_basic.png")
	_btnBig.modulate.a = 0
	_imgFrame.add_child(_btnBig)
	Utility.setCenter(_btnBig, Vector2(fw * 0.5, fh * 0.5), fh)

	_imgVip = _createImage("violet_tag.png")
	_imgFrame.add_child(_imgVip)
	Utility.setCenter(_imgVip, Vector2(15.06, 25), fh)
	_imgVip.scale = Vector2(0.8, 0.8)
	_imgVip.rotation_degrees = -30

	_txtVip = Utility.createText("VIP", 30)
	Utility.setTextColor(_txtVip, Color("#FFE724"))
	Utility.setOutline(_txtVip, Color("#562F1F"), 1)
	var ls := Utility._settings(_txtVip)
	ls.shadow_color = Color("#562F1F")
	ls.shadow_offset = Vector2(1, 1)  # cc.size(1, -1), y up
	_imgVip.add_child(_txtVip)
	Utility.setCenter(_txtVip, Vector2(_imgVip.size.x * 0.5, _imgVip.size.y * 0.55), _imgVip.size.y)


func doLayout() -> void:
	var fw := _imgFrame.size.x
	var fh := _imgFrame.size.y
	Utility.setCenter(_imgFish, Vector2(fw * 0.5, fh * 0.595), fh)
	Utility.setCenter(_txtName, Vector2(fw * 0.5, fh * 0.905), fh)
	Utility.setCenter(_txtValue, Vector2(fw * 0.5, fh * 0.14), fh)


func _initEvents() -> void:
	_btnInfo.pressed.connect(_onBtnInfoClicked)
	_btnBig.pressed.connect(_onBtnInfoClicked)


func setInfo(fishConfig: FishConfigData) -> void:
	if fishConfig == null:
		return
	_fishConfigData = fishConfig
	_fishID = fishConfig.getID()
	_fishType = fishConfig.getType()
	var fishSubName = fishConfig.getSubName()
	var fishName := Localization.text(fishConfig.getNameKey())
	if not (fishSubName is float or fishSubName is int) or fishSubName != 0:  # JS: fishSubName !== 0
		fishName = fishName + " " + str(fishSubName)
	if fishConfig.getInfo() == "":
		_btnBig.visible = false
		_btnInfo.visible = false
	_reloadImage(_imgFish, fishConfig.getIcon())
	_reloadImage(_imgFrame, fishConfig.getFrame())
	_txtName.text = fishName
	_txtValue.text = str(fishConfig.getValue())
	Utility.setTextColor(_txtName, getNameColorByType())
	setIsVip(fishConfig.isVip())
	TextUtils.fitTextWidth(_txtName, 150)
	TextUtils.fitTextWidth(_txtValue, 135)
	adjustSize()
	adjustPosition()


func setIsVip(b: bool) -> void:
	_imgVip.visible = b
	var fw := _imgFrame.size.x
	var fh := _imgFrame.size.y
	if b:
		var vipX: float = _imgVip.get_meta(&"_center").x
		var isOverlappedImgVip := _valueX - _txtValue.size.x / 2 < vipX + _imgVip.size.x / 2
		if isOverlappedImgVip:
			_valueX = fw * 0.62
			TextUtils.fitTextWidth(_txtValue, 115)  # UIUtils.smallerTextWidth
	else:
		_valueX = fw / 2
	Utility.setCenter(_txtValue, Vector2(_valueX, fh * 0.14), fh)


func setExtendInfo(info) -> void:
	if not info is Dictionary:
		return
	var icon: String = info.get("icon", "")
	var nameKey: String = info.get("nameKey", "")
	if icon != "":
		_reloadImage(_imgFish, icon)
	if nameKey != "":
		_txtName.text = Localization.text(nameKey)
		TextUtils.fitTextWidth(_txtName, 150)
	if info.has("prize"):
		_txtValue.text = "x" + MeowUtils.formatNumber(info["prize"], 4, true)
	if info.get("frame", ""):
		_reloadImage(_imgFrame, info["frame"])


func adjustSize() -> void:
	var targetSize := _imgPosFish.size
	var currentSize := _imgFish.size
	var scaleX := targetSize.x / currentSize.x
	var scaleY := targetSize.y / currentSize.y
	if scaleX < 1 or scaleY < 1:
		var minScale := minf(scaleX, scaleY)
		_imgFish.scale = Vector2(minScale, minScale)


func adjustPosition() -> void:
	var config: Dictionary = FishConstant.FishCellConfig.get(_fishID, {})
	if config.is_empty():
		return
	_imgFish.scale = Vector2(config["scale"], config["scale"])
	_imgFish.rotation_degrees = config["rotation"]
	Utility.setCenter(_imgFish, Vector2(_imgFrame.size.x * config["dx"], _imgFrame.size.y * config["dy"]), _imgFrame.size.y)


## getContentSize(): the frame size
func getContentSize() -> Vector2:
	return _imgFrame.size


func getNameColorByType() -> Color:
	match _fishType:
		FishConstant.FishCellType.BOSS_GOLD, FishConstant.FishCellType.BOSS_SKILL, FishConstant.FishCellType.JACKPOT:
			return Color8(246, 221, 102)
	return Color8(255, 255, 255)


func _onBtnInfoClicked() -> void:
	if _fishConfigData == null:
		return
	PopupManager.showPopupUnavailable()  # TODO(GĐ3): FishInfoLayer


# ──────────────────────── Helpers ────────────────────────

## UIUtils.createImageView(frame, PLIST_TEXTURE): content size = texture size
static func _createImage(frame: String) -> TextureRect:
	var img := TextureRect.new()
	img.mouse_filter = Control.MOUSE_FILTER_IGNORE
	img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	img.texture = ResMgr.getTexture(frame)
	if img.texture:
		img.size = img.texture.get_size()
	img.pivot_offset = img.size * 0.5
	return img


static func _createButton(frame: String) -> TextureButton:
	var b := TextureButton.new()
	b.texture_normal = ResMgr.getTexture(frame)
	b.ignore_texture_size = true
	b.stretch_mode = TextureButton.STRETCH_SCALE
	if b.texture_normal:
		b.size = b.texture_normal.get_size()
	return b


## Utility.reloadImageTexture: new texture, content size follows it (centre kept)
func _reloadImage(img: TextureRect, frame: String) -> void:
	var tex := ResMgr.getTexture(frame)
	if tex == null:
		return
	img.texture = tex
	if img == _imgFrame:
		img.size = tex.get_size()
		img.position = -img.size * 0.5
		img.pivot_offset = img.size * 0.5
	else:
		img.size = tex.get_size()  # resized -> Utility.setCenter keeps the centre
