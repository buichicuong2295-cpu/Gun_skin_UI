## Event16TokenRatePopup — src/game/event/event16/view/info/Event16TokenRatePopup.js (+ Event16GunMilestone): which
## fruits each gun power (or super mode gun range) can drop — a ticked circle per fruit; opens scrolled to my gun,
## whose row pulses.
class_name Event16TokenRatePopup
extends PopupBehavior

const POPUP_NAME := "Event16TokenRatePopup"
const ROW_H := 70.0

var _list: ScrollList = null
var _milestones: Array = []
var _currentPower := 0


static func showPopup(power: int) -> Event16TokenRatePopup:
	var parent := PopupManager.getParentForPopup()
	if parent == null:
		return null
	var p := parent.get_node_or_null(POPUP_NAME) as Event16TokenRatePopup
	if p == null:
		p = Event16TokenRatePopup.new()
		p.name = POPUP_NAME
		p._currentPower = power
		parent.add_child(p)
	p.show_popup()
	return p


func _init() -> void:
	super()
	syncAllChild(Event16Manager.getInstance().getCCS("Event16TokenRatePopup"))
	Event16Manager.getInstance().retheme(self)
	_initPopup()
	(ui("_imgPopup") as Control).mouse_filter = Control.MOUSE_FILTER_STOP
	_list = MapSagaInfoPopup._createScrollList(ui("_scrollview"))


func _ready() -> void:
	super()
	_syncMilestones()


func _syncMilestones() -> void:
	_milestones = []
	_list.clear_items()
	var width: float = (ui("_scrollview") as Control).size.x
	var rates := Event16Data.getInstance().getTokenRate()
	for i in rates.size():
		var m := GunMilestone.new()
		var row := Control.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.custom_minimum_size = Vector2(width, ROW_H)
		row.size = row.custom_minimum_size
		row.add_child(m)
		m.position = row.size * 0.5
		_list.add_item(row)
		m.setInfo(rates[i], i)  # in the tree: the anchored layout has its real rects
		_milestones.append(m)
	get_tree().create_timer(0.1).timeout.connect(func():
		if is_instance_valid(self):
			scrollToCurrentMilestone())


func scrollToCurrentMilestone() -> void:
	if _currentPower <= 0:
		return
	var idx := 0
	for i in _milestones.size():
		if _milestones[i].hasPowerInRange(_currentPower):
			idx = i
	if idx >= _milestones.size():
		return
	_list.scroll_to(maxf(0, idx * ROW_H - ROW_H), 0.5)
	var m: Control = _milestones[idx]
	var t := m.create_tween()
	t.tween_interval(0.5)
	t.tween_property(m, "scale", Vector2.ONE * 1.1, 0.25)
	t.tween_property(m, "scale", Vector2.ONE * 0.8, 0.15)
	t.tween_property(m, "scale", Vector2.ONE, 0.1)


## Event16GunMilestone: one gun row (layout origin = row centre)
class GunMilestone extends BaseNode:
	var _info: Event16Data.GunRateInfo = null

	func _init() -> void:
		super()
		syncAllChild(Event16Manager.getInstance().getCCS("Event16GunMilestone"))
		Event16Manager.getInstance().retheme(self)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _checkFor(tokenId: int) -> TextureRect:
		var i := Event16Constants.FRUIT_IDS.find(tokenId)
		return ui("_imgCheck%d" % (i + 1)) if i >= 0 else null

	func setInfo(info: Event16Data.GunRateInfo, index: int) -> void:
		_info = info
		var mgr := Event16Manager.getInstance()
		var line := mgr.getFrame("event16_line_%d.png" % (index % 2 + 1))
		var frame := mgr.getFrame("event16_frame_gun_%d.png" % (index % 2 + 1))
		for pair in [["_imgLine", line], ["_imgMilestone", frame]]:  # the layout's rect, whatever the frame size
			var img: TextureRect = ui(pair[0])
			if pair[1]:
				img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				img.texture = pair[1]
		var unchecked := ResMgr.getFrame("icon_uncheck_circle.png")
		for k in range(1, 6):
			(ui("_imgCheck%d" % k) as TextureRect).texture = unchecked
		for r in info.tokenRates:
			var icon := _checkFor(int(r["tokenId"]))
			if icon:
				icon.texture = ResMgr.getFrame("icon_check_circle_green.png" if int(r["rate"]) > 0 else "icon_uncheck_circle.png")
		var hasGun := info.hasGunImage()
		var txt: Label = ui("_txtValue")
		txt.text = info.getBriefString()
		var gun: TextureRect = ui("_imgGun")
		gun.visible = hasGun
		gun.texture = ResMgr.getFrame(RoomUtil.getGunIconImageByGunPower(int(info.gunPower)))
		if gun.texture and gun.size.x > 0 and gun.size.y > 0:  # adjustImgWithTargetSize(55, 55)
			gun.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			gun.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			gun.pivot_offset = gun.size * 0.5
			gun.scale = Vector2.ONE * minf(55.0 / gun.size.x, 55.0 / gun.size.y)
		var centerY := txt.position.y + txt.size.y * 0.5
		txt.set_anchors_preset(Control.PRESET_TOP_LEFT)
		var ms := txt.get_minimum_size()
		txt.size = ms
		txt.position = Vector2(75.0 if hasGun else 90.0 - ms.x * 0.5, centerY - ms.y * 0.5)  # anchor (0 | 0.5, 0.5)

	func hasPowerInRange(power: int) -> bool:
		return _info != null and _info.hasPowerInRange(power)
