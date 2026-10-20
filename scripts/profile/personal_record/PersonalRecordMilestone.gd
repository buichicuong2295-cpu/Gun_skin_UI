## PersonalRecordMilestone — ported from src/game/profile/personal-record/view/PersonalRecordMilestone.js
## (built in code like the JS, not from Res.PERSONAL_RECORD_MILESTONE_CCS): one record row of the profile's title
## tab: medal icon (tap: hint), title, buff, progress bar, goal; locked rows are dimmed; the shown title has the
## green frame and a ticked box. Tapping an unlocked row selects it as the shown title.
## The node's origin is the row centre.
class_name PersonalRecordMilestone
extends Control

enum STATE { ACTIVE = 1, DEACTIVE = 2 }

const SLOT_SIZE := Vector2(500, 192)
const BTN_HEIGHT := 180.0

var _data: PersonalRecordData.Milestone = null
var _state := STATE.DEACTIVE
var _hintDelegate = null
var _touchDisabled := false
var _iconTapFrame := -1

var _btnMilestone: NinePatchRect = null
var _imgCheckBox: TextureRect = null
var _imgCheck: TextureRect = null
var _layoutDisable: ColorRect = null
var _txtTitle: Label = null
var _txtAttribute: Label = null
var _txtDescription: Label = null
var _imgProgressBg: TextureRect = null
var _progressBar: TextureProgressBar = null
var _txtProgress: Label = null
var _icon: PersonalRecordIcon = null


static func create() -> PersonalRecordMilestone:
	return PersonalRecordMilestone.new()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_btnMilestone = NinePatchRect.new()
	_btnMilestone.name = "_btnMilestone"
	_btnMilestone.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_btnMilestone)
	_loadBtn("PersonalRecordMilestone_1.png")
	var w := _btnMilestone.size.x
	var h := BTN_HEIGHT
	_imgCheckBox = PersonalRecordIcon._image("PersonalRecordCheckBox_1.png", "_imgCheckBox")
	_btnMilestone.add_child(_imgCheckBox)
	_place(_imgCheckBox, Vector2(w * 0.94, h * 0.84))
	_imgCheck = PersonalRecordIcon._image("check_in_checkbox.png", "_imgCheck")
	_imgCheck.visible = false
	_imgCheckBox.add_child(_imgCheck)
	_imgCheck.position = (_imgCheckBox.size - _imgCheck.size) * 0.5
	_layoutDisable = ColorRect.new()
	_layoutDisable.color = Color(0, 0, 0, 100 / 255.0)
	_layoutDisable.size = Vector2(500, 180)
	_layoutDisable.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layoutDisable.visible = false
	_layoutDisable.z_index = 1
	_btnMilestone.add_child(_layoutDisable)
	_txtTitle = PersonalRecordIcon._label("", 30, Color("#efcc28"), Color.BLACK, 2)
	_btnMilestone.add_child(_txtTitle)
	_txtAttribute = PersonalRecordIcon._label("", 27, Color("#26e3ff"), Color.BLACK, 2)
	_btnMilestone.add_child(_txtAttribute)
	_txtDescription = PersonalRecordIcon._label("", 25, Color("#316ec1"), Color.BLACK, 0)
	_btnMilestone.add_child(_txtDescription)
	_imgProgressBg = PersonalRecordIcon._image("PersonalRecordBar_1.png", "_imgProgressBg")
	_btnMilestone.add_child(_imgProgressBg)
	_place(_imgProgressBg, Vector2(w * 0.63, h * 0.4))
	_progressBar = TextureProgressBar.new()
	_progressBar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_progressBar.texture_progress = ResMgr.getTexture("PersonalRecordBar_2.png")
	if _progressBar.texture_progress:
		_progressBar.size = _progressBar.texture_progress.get_size()
	_progressBar.value = 50
	_imgProgressBg.add_child(_progressBar)
	var bs := _imgProgressBg.size
	_progressBar.position = Vector2(bs.x * 0.5, bs.y * (1 - 0.475)) - _progressBar.size * 0.5
	_txtProgress = PersonalRecordIcon._label("", 20, Color.WHITE, Color.BLACK, 1)
	_txtProgress.z_index = 1
	_imgProgressBg.add_child(_txtProgress)
	_icon = PersonalRecordIcon.create()
	_btnMilestone.add_child(_icon)
	_icon.position = Vector2(w * 0.15, h * (1 - 0.475))
	_icon.setTouchedFunction(_onIconTouched)
	_btnMilestone.gui_input.connect(_onBtnInput)


func _loadBtn(file: String) -> void:
	var tex := ResMgr.getTexture(file)
	_btnMilestone.texture = tex
	var ts := tex.get_size() if tex else Vector2(500, BTN_HEIGHT)
	var m := ts / 3
	_btnMilestone.patch_margin_left = int(m.x)
	_btnMilestone.patch_margin_right = int(m.x)
	_btnMilestone.patch_margin_top = int(m.y)
	_btnMilestone.patch_margin_bottom = int(m.y)
	_btnMilestone.size = Vector2(ts.x, BTN_HEIGHT)
	_btnMilestone.pivot_offset = _btnMilestone.size * 0.5
	_btnMilestone.position = -_btnMilestone.size * 0.5


## centre a node on a Cocos point (y up) of the row frame
static func _place(n: Control, cocos: Vector2) -> void:
	n.position = Vector2(cocos.x, BTN_HEIGHT - cocos.y) - n.size * 0.5


func _centreLabel(l: Label, cocos: Vector2, parentH: float) -> void:
	PersonalRecordIcon._centre(l, Vector2(cocos.x, parentH - cocos.y))


func setHintDelegate(d) -> void:
	_hintDelegate = d


func _onIconTouched() -> void:
	_iconTapFrame = Engine.get_process_frames()
	if _touchDisabled or _data == null or _hintDelegate == null:
		return
	_hintDelegate.showRecordHint(_icon, _data)


func _onBtnInput(e: InputEvent) -> void:
	if _touchDisabled or not (e is InputEventMouseButton) or e.button_index != MOUSE_BUTTON_LEFT:
		return
	scale = Vector2.ONE * (0.975 if e.pressed else 1.0)


## a tap on the row (from the list's item_clicked); a tap on the medal only shows its hint
func onClicked() -> void:
	scale = Vector2.ONE
	if _touchDisabled or _iconTapFrame == Engine.get_process_frames():
		return
	_onChooseRecord()


func _onChooseRecord() -> void:
	if _data == null or _data.getLevel() == 0:
		return
	if _data.getID() == PersonalRecordData.getInstance().getPersonalRecordShowOff():
		return
	PersonalRecordNetworkHandler.getInstance().sendChooseRecordTitleRequest(_data.getID(), false)


func getID() -> int:
	return _data.getID() if _data else 0


func getData() -> PersonalRecordData.Milestone:
	return _data


func setInfo(data: PersonalRecordData.Milestone) -> void:
	_data = data
	var w := _btnMilestone.size.x
	_txtTitle.text = data.getRecordTitleText()
	TextUtils.fitTextWidth(_txtTitle, 260)
	_centreLabel(_txtTitle, Vector2(w * 0.63, BTN_HEIGHT * 0.85), BTN_HEIGHT)
	_txtAttribute.text = data.getAttributesText()
	_centreLabel(_txtAttribute, Vector2(w * 0.63, BTN_HEIGHT * 0.61), BTN_HEIGHT)
	_txtDescription.text = data.getDescriptionText()
	TextUtils.fitTextWidth(_txtDescription, 350)
	_centreLabel(_txtDescription, Vector2(w * 0.63, BTN_HEIGHT * 0.15), BTN_HEIGHT)
	_setProgress(data)
	_imgCheckBox.visible = not data.isLock()
	_layoutDisable.visible = data.isLock()
	_icon.setInfo(data.getID(), data.getLevel(), -1, data.getCurrentAccumulate())


func _setProgress(data: PersonalRecordData.Milestone) -> void:
	if not data.isMaxLevel():
		_txtProgress.text = MeowUtils.formatNumber(data.getCurrentAccumulate(), 7, true) + "/" \
			+ MeowUtils.formatNumber(data.getNextAccumulate(), 7, true)
	else:
		_txtProgress.text = MeowUtils.formatNumber(data.getCurrentAccumulate(), 7, true)
	var bs := _imgProgressBg.size
	PersonalRecordIcon._centre(_txtProgress, Vector2(bs.x * 0.5, bs.y * (1 - 0.55)))
	_progressBar.value = clampf(data.getAccumulatePercentage(), 0, 100)


func setState(state: int) -> void:
	_state = state
	var active := state == STATE.ACTIVE
	_loadBtn("PersonalRecordMilestone_2.png" if active else "PersonalRecordMilestone_1.png")
	_imgCheck.visible = active
	PersonalRecordIcon._setTexture(_imgCheckBox, "PersonalRecordCheckBox_2.png" if active else "PersonalRecordCheckBox_1.png")
	_place(_imgCheckBox, Vector2(_btnMilestone.size.x * 0.94, BTN_HEIGHT * 0.84))
	_imgCheck.position = (_imgCheckBox.size - _imgCheck.size) * 0.5


func getState() -> int:
	return _state


func hideProgress() -> void:
	_progressBar.create_tween().tween_property(_progressBar, "modulate:a", 0.0, 0.2)


func disableTouch() -> void:
	_btnMilestone.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_touchDisabled = true


func setupForNotify() -> void:
	disableTouch()
	_imgCheckBox.visible = false
	_layoutDisable.visible = false
