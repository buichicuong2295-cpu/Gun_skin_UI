## LuckyStarIcon — ported from src/game/luckyStar/view/LuckyStarIcon.js (layout Ccs.luckyStarIcon)
## The lucky star in the room's feature column: the fish to catch, progress n/N, the time left (radial countdown),
## done / failed (tick or cross, the icon pulses); waiting for the next quest: the star icon and its unlock time
## (then asks the info again, spinner). Tap = LuckyStarManager.showRoomPopup().
## A Control of the layout's size (96) scaled from its top-left; GuiRoomLayoutFeature centres it.
class_name LuckyStarIcon
extends BaseNode

var remainTime := 0.0
var totalTime := 0.0
var _endTime := 0.0
var _waitingNext := false
var _counting := false
var _loadingSince := -1.0
var imageCountdown: TextureProgressBar = null
var _pulse: Tween = null
var _spin: Tween = null


static func create() -> LuckyStarIcon:
	return LuckyStarIcon.new()


func _init() -> void:
	super()
	syncAllChild(Ccs.luckyStarIcon)
	name = "LuckyStarIcon"
	ui("_imgFinish").visible = false
	ui("_panelLoading").visible = false
	var progress: Control = ui("_layoutProgress")
	progress.get_parent().move_child(progress, -1)
	var loading: Control = ui("_panelLoading")
	loading.get_parent().move_child(loading, -1)
	custom_minimum_size = size
	GameUtils.initPressableWidget(ui("_imgBg"), onIconClicked)
	set_process(false)


func _enter_tree() -> void:
	EventBus.addListenerToNode(self, CustomEvent.LUCKY_STAR_INFO_UPDATED, func(_v = null): syncData())
	syncData()


func _label(n: String) -> Label:
	return ui(n) as Label


func syncData() -> void:
	var info := LuckyStarManager.getInstance().getLuckyStarInfo()
	if info == null:
		setWaitingToNext()
		return
	_waitingNext = false
	setVisibleLoading(false)
	Utility.reloadImageTexture(ui("_imgIconFish"), ItemUtils.getIconLuckyStar(info.getFishID()))
	_label("_txtNumFish").text = "%d/%d" % [info.getFishProgress(), info.getFishAmount()]
	totalTime = info.getDuration()
	if info.getStatus() == LuckyStarConstants.STATUS_IN_PROGRESS:
		remainTime = info.getExpireTime() - SystemModule.getInstance().getTimeServer() / 1000.0
		_label("_txtTime").text = LuckyStarConstants.milToTimeTourFormat(remainTime, true, true)
		startCountdown()
	elif info.getStatus() == LuckyStarConstants.STATUS_WAITING:
		_label("_txtTime").text = LuckyStarConstants.milToTimeTourFormat(totalTime, true, true)
	updateInfo()


func updateInfo() -> void:
	var info := LuckyStarManager.getInstance().getLuckyStarInfo()
	if info == null:
		setWaitingToNext()
		return
	ui("_txtTime").visible = true
	ui("_layoutProgressText").visible = true
	ui("_imgStar").visible = true
	Utility.reloadImageTexture(ui("_imgIconFish"), ItemUtils.getIconLuckyStar(info.getFishID()))
	if info.getStatus() == LuckyStarConstants.STATUS_IN_PROGRESS and not _counting:
		var remain := info.getExpireTime() - SystemModule.getInstance().getTimeServer() / 1000.0
		if remain <= 0:
			return
		totalTime = info.getDuration()
		remainTime = remain
		startCountdown()
	_label("_txtNumFish").text = "%d/%d" % [info.getFishProgress(), info.getFishAmount()]
	info.updateStatus()
	var st := info.getStatus()
	if st == LuckyStarConstants.STATUS_COMPLETE or st == LuckyStarConstants.STATUS_FAIL:
		stopCountdown()
		ui("_imgFinish").visible = true
		ui("_layoutProgressText").visible = false
		var bg: Control = ui("_imgBg")
		bg.pivot_offset = bg.size * 0.5
		if _pulse == null:
			_pulse = bg.create_tween().set_loops()
			_pulse.tween_property(bg, "scale", Vector2.ONE * 1.3, 0.3)
			_pulse.tween_property(bg, "scale", Vector2.ONE, 0.3)
			_pulse.tween_interval(0.4)
		if st == LuckyStarConstants.STATUS_FAIL:
			bg.modulate = Color8(150, 150, 150)
			Utility.reloadImageTexture(ui("_imgFinish"), "check_in_checkbox2.png")


func setWaitingToNext() -> void:
	var info := LuckyStarManager.getInstance().getLuckyStarNextInfo()
	if info == null:
		return
	_waitingNext = true
	ui("_txtTime").visible = true
	ui("_layoutProgressText").visible = false
	ui("_imgStar").visible = false
	Utility.reloadImageTexture(ui("_imgIconFish"), "NgoisaohyVong_Icon.png")
	setEndTime(info.getCoolDown())


func setEndTime(endTime: float) -> void:
	_endTime = endTime
	_setTextTime(_endTime - Time.get_unix_time_from_system())
	set_process(true)


func _setTextTime(remain: float) -> void:
	_label("_txtTime").text = TimeUtil.formatCountdownTime(remain)


func _process(dt: float) -> void:
	if _waitingNext:
		var remain := _endTime - Time.get_unix_time_from_system()
		if remain > 0:
			if remain <= 86400:
				_setTextTime(remain)
		else:
			_waitingNext = false
			ui("_txtTime").visible = false
			requestInfo()
	if _counting:
		countdown(dt)
	# the spinner asks again every second while shown
	if _loadingSince >= 0 and Time.get_ticks_msec() / 1000.0 - _loadingSince >= 1.0:
		requestInfo()
	if not _waitingNext and not _counting and _loadingSince < 0:
		set_process(false)


func requestInfo() -> void:
	setVisibleLoading(true)
	LuckyStarNetworkHandler.getInstance().sendLuckyStarInfoRequest()


func setVisibleLoading(v: bool) -> void:
	ui("_panelLoading").visible = v
	var img: Control = ui("_imgLoading")
	if _spin:
		_spin.kill()
		_spin = null
	_loadingSince = -1.0
	if v:
		img.pivot_offset = img.size * 0.5
		_spin = img.create_tween().set_loops()
		_spin.tween_property(img, "rotation", TAU, 5.0).from(0.0)
		_loadingSince = Time.get_ticks_msec() / 1000.0
		set_process(true)


## the radial countdown over the background (Countdown_Luckystar.png, counter-clockwise)
func createCountdownProgressTimer() -> void:
	if imageCountdown and is_instance_valid(imageCountdown):
		imageCountdown.queue_free()
	var bg: Control = ui("_imgBg")
	imageCountdown = TextureProgressBar.new()
	imageCountdown.name = "imageCountdown"
	imageCountdown.mouse_filter = Control.MOUSE_FILTER_IGNORE
	imageCountdown.texture_progress = ResMgr.getTexture("Countdown_Luckystar.png")
	imageCountdown.fill_mode = TextureProgressBar.FILL_COUNTER_CLOCKWISE
	imageCountdown.max_value = 100
	imageCountdown.value = 100
	var s: Vector2 = imageCountdown.texture_progress.get_size() if imageCountdown.texture_progress else bg.size
	imageCountdown.size = s
	imageCountdown.pivot_offset = s * 0.5
	imageCountdown.position = size * 0.5 - s * 0.5  # _imgBg fills the icon (maybe not laid out yet)
	imageCountdown.scale = Vector2.ONE * (scale.x - 0.05)
	bg.add_child(imageCountdown)
	bg.move_child(imageCountdown, 0)


func startCountdown() -> void:
	createCountdownProgressTimer()
	_counting = true
	set_process(true)


func countdown(dt: float) -> void:
	remainTime -= dt
	var percent := 0.0
	if totalTime > 0:
		percent = maxf(remainTime * 100.0 / totalTime, 0)
	if imageCountdown:
		imageCountdown.value = percent
	if remainTime <= 0:
		remainTime = 0
		stopCountdown()
		updateInfo()
	_label("_txtTime").text = LuckyStarConstants.milToTimeTourFormat(remainTime, true, true)


func stopCountdown() -> void:
	_counting = false


func onIconClicked() -> void:
	var m := LuckyStarManager.getInstance()
	var info := m.getLuckyStarInfo()
	if info == null and m.getLuckyStarNextInfo() == null:
		return
	m.showRoomPopup()
	if info and info.getStatus() in [LuckyStarConstants.STATUS_COMPLETE, LuckyStarConstants.STATUS_FAIL,
			LuckyStarConstants.STATUS_END]:
		queue_free()
