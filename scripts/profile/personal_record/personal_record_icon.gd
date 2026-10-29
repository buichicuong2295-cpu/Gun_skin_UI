## PersonalRecordIcon — ported from src/game/profile/personal-record/view/PersonalRecordIcon.js
## A record title as a medal: bronze / silver / gold medal with the record's icon, 3 stars (level within the
## medal), the year ribbon under it (biggest boss gold amount on the icon for that record), optional title text.
## Level <= 0 or no id: grey. setTouchedFunction(cb): tap on the medal or the ribbon (presses in).
## The node's origin is the medal + ribbon centre (Cocos widget of size 0).
class_name PersonalRecordIcon
extends Control

var _touchFunc: Callable
var _scaleFactor := 1.0
var _medalLevel := PersonalRecordUtils.MEDAL_BRONZE
var _fitTitleWithMedalWidth := false
var _imgMedal: TextureRect = null
var _imgIcon: TextureRect = null
var _imgMark: TextureRect = null
var _txtMarkYear: Label = null
var _txtTitle: Label = null
var _txtBossGold: Label = null
var _stars: Array = []
var _medalY := 0.0  # Cocos y of the medal centre
var _titleY := 1.22  # title height on the medal (fraction, Cocos y up)
var _titleBottom := false


static func create() -> PersonalRecordIcon:
	return PersonalRecordIcon.new()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_imgMedal = _image("PersonalRecordMedal_1.png", "_imgMedal")
	_imgIcon = _image("", "_imgIcon")
	_imgMedal.add_child(_imgIcon)
	_imgMark = _image("record_mark_1.png", "_imgMark")
	add_child(_imgMark)
	add_child(_imgMedal)
	_txtMarkYear = _label("2023", 34, Color.WHITE, Color("#442207"), 1)
	_txtMarkYear.name = "_txtMarkYear"
	var ls := _txtMarkYear.label_settings
	ls.shadow_color = Color("#442207")
	ls.shadow_offset = Vector2(0, 2)
	_imgMark.add_child(_txtMarkYear)
	_txtTitle = _label("", 30, Color("#FFFC00"), Color("#6F2508"), 2)
	_txtTitle.name = "_txtTitle"
	_txtTitle.visible = false
	_imgMedal.add_child(_txtTitle)
	for i in 3:
		var star := _image("", "star_%d" % i)
		_imgMedal.add_child(star)
		_stars.append(star)
	_layout()
	var mh := _imgMedal.size.y
	setScaleFactor(mh / (mh + _imgMark.size.y * 0.5) if mh > 0 else 1.0)


static func _image(file: String, n: String) -> TextureRect:
	var img := TextureRect.new()
	img.name = n
	img.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_setTexture(img, file)
	return img


static func _setTexture(img: TextureRect, file: String) -> void:
	img.texture = ResMgr.getTexture(file) if file != "" else null
	img.size = img.texture.get_size() if img.texture else Vector2.ZERO
	img.pivot_offset = img.size * 0.5


static func _label(t: String, fontSize: int, color: Color, outline: Color, outlineSize: int) -> Label:
	var l := Label.new()
	l.text = t
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var ls := LabelSettings.new()
	ls.font = Utility.getDefaultFont()
	ls.font_size = fontSize
	ls.font_color = color
	ls.outline_color = outline
	ls.outline_size = outlineSize * Utility.OUTLINE_FACTOR
	l.label_settings = ls
	l.set_meta(&"_defaultFontSize", fontSize)
	return l


## centre a label on a Godot point of its parent
static func _centre(l: Label, p: Vector2) -> void:
	l.size = l.get_minimum_size()
	l.pivot_offset = l.size * 0.5
	l.position = p - l.size * 0.5


## ribbon under the medal, medal raised by a quarter of the ribbon (Cocos y up -> Godot y down)
func _layout() -> void:
	var ms := _imgMedal.size
	var ks := _imgMark.size
	_medalY = ks.y * 0.25
	var markY := -ms.y * 0.45 + ks.y * 0.25
	_imgMedal.position = Vector2(0, -_medalY) - ms * 0.5
	_imgMark.position = Vector2(0, -markY) - ks * 0.5
	_centre(_txtMarkYear, Vector2(ks.x * 0.5, ks.y * 0.75))
	_layoutTitle()


func _layoutTitle() -> void:
	var ms := _imgMedal.size
	if _titleBottom:
		_centre(_txtTitle, Vector2(ms.x * 0.5, ms.y + _imgIcon.size.y * 0.25))
	else:
		_centre(_txtTitle, Vector2(ms.x * 0.5, ms.y * (1 - _titleY)))


## setInfo(id, level, year = this year, bossGold)
func setInfo(id: int, level: int, year: int = -1, bossGold = null) -> void:
	_medalLevel = PersonalRecordUtils.getMedalLevel(level)
	if year < 0:
		year = PersonalRecordData.getInstance().getCurrentYear()
	_setTexture(_imgIcon, PersonalRecordUtils.getRecordImage(id))
	_setTitle(id, level)
	_setTexture(_imgMedal, PersonalRecordUtils.getMedalImage(_medalLevel))
	_setTexture(_imgMark, PersonalRecordUtils.getMarkImage(_medalLevel))
	if year:
		_txtMarkYear.text = str(year)
	_layout()
	_setBossGold(id, bossGold)
	_setStars(level)
	_adjust(id)
	setDisableState(id <= 0 or level < 0)


func _setBossGold(id: int, bossGold) -> void:
	if id != PersonalRecordUtils.ID.BIGGEST_BOSS_GOLD or bossGold == null:
		if _txtBossGold:
			_txtBossGold.visible = false
		return
	if _txtBossGold == null:
		_txtBossGold = _label("", 34, Color("#F6DA15"), Color("#631C00"), 3)
		_txtBossGold.name = "_txtBossGold"
		_imgIcon.add_child(_txtBossGold)
	_txtBossGold.visible = true
	_txtBossGold.label_settings.font_size = 34
	_txtBossGold.text = _formatBossGold(float(bossGold))
	TextUtils.fitTextWidth(_txtBossGold, _imgIcon.size.x * 0.9)
	_centre(_txtBossGold, Vector2(_imgIcon.size.x * 0.5, _imgIcon.size.y * 0.85))


## 1234567 -> "1.23M" (at most 2 decimals, cut not rounded)
static func _formatBossGold(value: float) -> String:
	value = maxf(value, 0)
	var units := ["", "K", "M", "B"]
	var order := 0
	while value >= 1000 and order < units.size() - 1:
		value /= 1000
		order += 1
	if order == 0:
		return str(int(value))
	var v := floorf(value * 100) / 100
	return (str(int(v)) if v == floorf(v) else str(v)) + units[order]


func _setTitle(id: int, level: int) -> void:
	_txtTitle.text = PersonalRecordUtils.getRecordTitle(id, level)
	_txtTitle.label_settings.font_size = 30
	TextUtils.fitTextWidth(_txtTitle, 130 if _fitTitleWithMedalWidth else 200)


## level stars: 1-3 lit in each medal (level 3 -> 3, 4 -> 1 ...)
func _setStars(level: int) -> void:
	var nStar := 0
	if level > 0:
		nStar = level - int(floor(level / 3.0 - 0.1)) * 3
	var ms := _imgMedal.size
	var cfg: Array = PersonalRecordUtils.STARS[_medalLevel]
	for i in _stars.size():
		var star: TextureRect = _stars[i]
		_setTexture(star, "PersonalRecordStar_0.png" if i < nStar else PersonalRecordUtils.getStarImage(_medalLevel))
		star.scale = Vector2.ONE * cfg[i][1]
		var p: Vector2 = cfg[i][0]
		star.position = Vector2(ms.x * p.x, ms.y * (1 - p.y)) - star.size * 0.5


## icon (anchored bottom centre) per record, a bit higher and smaller on gold medals
func _adjust(id: int) -> void:
	var w := _imgMedal.size.x
	var h := _imgMedal.size.y
	var x := w * 0.5
	var y := h * 0.25
	match id:
		PersonalRecordUtils.ID.CATCH_GENIUS_FISH, PersonalRecordUtils.ID.CATCH_LION:
			y = h * 0.215
		PersonalRecordUtils.ID.BOMB, PersonalRecordUtils.ID.BILLIONAIRE, PersonalRecordUtils.ID.MILLIONAIRE:
			y = h * 0.28
		PersonalRecordUtils.ID.CATCH_DRAGON:
			x = w * 0.46
			y = h * 0.18
		PersonalRecordUtils.ID.CATCH_FOX:
			x = w * 0.56
			y = h * 0.235
		PersonalRecordUtils.ID.CATCH_PHOENIX, PersonalRecordUtils.ID.CATCH_GOLD_MERMAID, PersonalRecordUtils.ID.WIN_GOURD_CRAB:
			y = h * 0.175
		PersonalRecordUtils.ID.HOPE_STAR, PersonalRecordUtils.ID.DAILY_QUEST:
			y = h * 0.23
		PersonalRecordUtils.ID.CATCH_PIRANHA:
			x = w * 0.56
		PersonalRecordUtils.ID.USE_EVT_TICKETS:
			x = w * 0.57
			y = h * 0.215
		PersonalRecordUtils.ID.BUY_SKIN:
			y = h * 0.225
		PersonalRecordUtils.ID.GUILD_LEAGUE:
			y = h * 0.15
		PersonalRecordUtils.ID.KING_OF_SEA:
			y = h * 0.16
	_imgIcon.scale = Vector2.ONE
	if _medalLevel == PersonalRecordUtils.MEDAL_GOLD:
		_imgIcon.scale = Vector2(0.95, 0.95)
		y += h * 0.035
	var s := _imgIcon.size
	_imgIcon.pivot_offset = Vector2(s.x * 0.5, s.y)
	_imgIcon.position = Vector2(x - s.x * 0.5, h - y - s.y)
	if _titleBottom:
		_layoutTitle()


func getContentSize() -> Vector2:
	return _imgMedal.size + Vector2(0, 60 if _txtTitle.visible else 0)


func getIconSize() -> Vector2:
	return _imgMedal.size


func setScaleFactor(value: float) -> void:
	if is_nan(value) or value <= 0:
		value = 1
	_scaleFactor = value
	scale = Vector2.ONE * value


func setTouchedFunction(func_: Callable) -> void:
	_touchFunc = func_
	for n in [_imgMedal, _imgMark]:
		n.mouse_filter = Control.MOUSE_FILTER_STOP
		if not n.gui_input.is_connected(_onMedalInput):
			n.gui_input.connect(_onMedalInput)


func _onMedalInput(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			scale = Vector2.ONE * (_scaleFactor - 0.05)
		else:
			scale = Vector2.ONE * _scaleFactor
			if _touchFunc.is_valid() and not ScrollList.dragCancels(self):  # a list it is in was dragged: no tap
				_touchFunc.call()


func showTitle() -> void:
	_txtTitle.visible = true


func setTitleBottom() -> void:
	_titleBottom = true
	_layoutTitle()


func fitTitleWithMedalWidth(enable: bool = true) -> void:
	_fitTitleWithMedalWidth = enable
	_txtTitle.label_settings.font_size = 30
	TextUtils.fitTextWidth(_txtTitle, 130 if enable else 200)
	_titleY = 1.1 if enable else 1.22
	_layoutTitle()


func hideMark() -> void:
	_imgMark.visible = false


func setDisableState(b: bool) -> void:
	GameUtils.setGrayScaleEnabled(_imgMedal, b)
	GameUtils.setGrayScaleEnabled(_imgIcon, b)


## as an avatar: no ribbon, medal centred
func setAsAvatar() -> void:
	hideMark()
	_imgMedal.position.y = -_imgMedal.size.y * 0.5


static func createAvatarImage(id: int) -> TextureRect:
	return _image(PersonalRecordUtils.getRecordImage(id), "_imgAvatar")
