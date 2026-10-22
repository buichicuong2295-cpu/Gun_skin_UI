## GuildQuestIcon — ported from src/game/guild/view/guild-quest/GuildQuestIcon.js (layout Ccs.GuildQuestIcon;
## + ck.CountdownTimer): the guild quest button (guild lobby, and the free-mode room when I have quests).
## No quest: the quest button (opens GuildQuestPopup). Doing one: its type icon, a countdown ring, progress x/y and
## the time left; tap = GuildQuestProgressPopup. Ended: a check (completed, pulsing; tap = claim) or a cross (failed;
## tap = GuildQuestFailedPopup, the quest is dropped). Registered as GuildManager's quest icon while in the tree.
## Room hook (the room is owned by another session): setIsInRoom(true) / isInRoom(); remove() when I have no quest
## left; onClaimedQuest(). UIUtils.setContainer: the node is 100 x 100, pivot at the centre.
class_name GuildQuestIcon
extends BaseNode

var _questIcon: GuildQuestTypeIcon = null
var _timer: TextureProgressBar = null
var _countdown: GuildQuestUi.Countdown = null
var _totalSeconds := 0.0
var _current := 0.0
var _target := 0.0
var _isInRoom := false
var _onIconHideCallback: Callable = Callable()
var _touchMeTween: Tween = null


static func create() -> GuildQuestIcon:
	return GuildQuestIcon.new()


func _init() -> void:
	super()
	syncAllChild(Ccs.GuildQuestIcon)
	GuildQuestUi.applyTextures(self, "GuildQuestIcon")
	GuildQuestUi.setContainer(self, ui("_layoutRoot"))
	_questIcon = GuildQuestTypeIcon.adoptFrom(ui("_questIcon"))
	initUI()


## onEnter
func _enter_tree() -> void:
	_syncData()
	_initEvents()
	GuildManager.getInstance().setQuestIcon(self)


func _exit_tree() -> void:
	if GuildManager.getInstance().getQuestIcon() == self:
		GuildManager.getInstance().setQuestIcon(null)
	if _onIconHideCallback.is_valid():
		_onIconHideCallback.call()


func initUI() -> void:
	var layoutTimer: Control = ui("_layoutTimer")
	var nodeTimer := _questIcon.getNodeTimer()
	layoutTimer.get_parent().remove_child(layoutTimer)
	layoutTimer.owner = null
	nodeTimer.add_child(layoutTimer)
	# UIUtils.alignCenter: centred on the (zero-size) timer node
	var sz := layoutTimer.size
	layoutTimer.set_anchors_preset(Control.PRESET_TOP_LEFT)
	layoutTimer.size = sz
	layoutTimer.position = -sz * 0.5
	# _timer is a radial cc.ProgressTimer of guild-quest/icon_cooldown_1.png
	var placeholder: Control = ui("_timer")
	_timer = TextureProgressBar.new()
	_timer.name = "_timer"
	_timer.fill_mode = TextureProgressBar.FILL_CLOCKWISE
	_timer.texture_progress = ResMgr.getTexture("guild-quest/icon_cooldown_1.png")
	_timer.nine_patch_stretch = true
	_timer.min_value = 0
	_timer.max_value = 100
	_timer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_timer.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_timer.position = placeholder.position
	_timer.size = placeholder.size
	placeholder.get_parent().add_child(_timer)
	placeholder.get_parent().move_child(_timer, placeholder.get_index())
	placeholder.visible = false
	_nodes["_timer"] = _timer
	_countdown = GuildQuestUi.Countdown.new(self, ui("_txtTimeLeft"))
	_countdown.formatFunc = func(seconds: float) -> String: return LuckyStarConstants.milToTimeTourFormat(seconds, true, true)
	_countdown.onTick = _setTimeString
	_countdown.onExpired = onTimeExpired


func remove() -> void:
	queue_free()


func onClaimedQuest() -> void:
	setHasDoingQuest(false)


func _initEvents() -> void:
	EventBus.addListenerToNode(self, CustomEvent.GUILD_QUEST_UPDATE, _onGuildQuestUpdate)
	EventBus.addListenerToNode(self, CustomEvent.GUILD_CANCEL_QUEST, _onGuildCancelQuest)
	if not (ui("_layoutQuestIcon") as Control).has_meta(&"_guildPressable"):
		ui("_layoutQuestIcon").set_meta(&"_guildPressable", true)
		GameUtils.initPressableWidget(ui("_layoutQuestIcon"), _onPressLayoutDoing)
		GameUtils.initPressableWidget(ui("_layoutQuestBtn"), _onPressLayoutQuestBtn)


func _syncData() -> void:
	var doingQuest := GuildManager.getInstance().getDoingQuest()
	setHasDoingQuest(doingQuest != null)
	if doingQuest == null:
		return
	var expiredTime := doingQuest.getExpiredTime()
	_totalSeconds = doingQuest.getDuration() * 60
	playCCSAnimDoing()
	setExpireTime(expiredTime)
	if not doingQuest.isExpired():
		setProgress(doingQuest.getCurrentProgress(), doingQuest.getTargetValue())
	_questIcon.setData(doingQuest)


func setExpireTime(seconds: float) -> void:
	_countdown.setExpireTime(seconds)


func _setVisible(names: Dictionary) -> void:
	for n in names:
		ui(n).visible = names[n]


func playCCSAnimNoneQuest() -> void:
	_setVisible({"_layoutQuestIcon": false, "_layoutQuestBtn": true})
	stopTouchMe()


func playCCSAnimDoing() -> void:
	_setVisible({"_imgGlow": false, "_layoutResult": false, "_layoutTimer": false, "_layoutProgress": true,
		"_imgReddot": false, "_layoutQuestIcon": true, "_layoutQuestBtn": false})
	stopTouchMe()


func playCCSAnimCompleted() -> void:
	_setVisible({"_imgGlow": true, "_imgCheck": true, "_imgCross": false, "_layoutResult": true, "_layoutTimer": false,
		"_layoutProgress": false, "_imgReddot": true, "_layoutQuestIcon": true, "_layoutQuestBtn": false})
	stopTouchMe()
	_touchMeTween = ProphecyWidgets.touchMe(ui("_layoutQuestIcon"))


func playCCSAnimFailed() -> void:
	_setVisible({"_imgGlow": false, "_imgCheck": false, "_imgCross": true, "_layoutResult": true, "_layoutTimer": false,
		"_layoutProgress": false, "_imgReddot": true, "_layoutQuestIcon": true, "_layoutQuestBtn": false})
	stopTouchMe()


func setHasDoingQuest(hasDoingQuest: bool) -> void:
	if hasDoingQuest:
		playCCSAnimDoing()
	else:
		playCCSAnimNoneQuest()


## ck.CountdownTimer._setTimeString override: the ring shows the time left of the quest's duration
func _setTimeString(seconds: float) -> void:
	var percent := seconds / _totalSeconds * 100.0 if _totalSeconds > 0 else 0.0
	_timer.value = percent


func setProgress(current: float, target: float) -> void:
	_current = current
	_target = target
	if current >= target:
		onTimeExpired()
	else:
		ui("_layoutResult").visible = false
		(ui("_txtProgress") as Label).text = GuildUtils.formatNumber(current, 5) + "/" + GuildUtils.formatNumber(target, 5)


func onEndQuest(isCompleted: bool) -> void:
	if isCompleted:
		playCCSAnimCompleted()
	else:
		playCCSAnimFailed()


## JS stops the actions of _layoutQuestBtn; the pulse runs on _layoutQuestIcon, so that one is stopped too
func stopTouchMe() -> void:
	if _touchMeTween and _touchMeTween.is_valid():
		_touchMeTween.kill()
	_touchMeTween = null
	for n in ["_layoutQuestBtn", "_layoutQuestIcon"]:
		(ui(n) as Control).scale = Vector2.ONE


## ck.CountdownTimer.onTimeExpired (also called when the target is reached)
func onTimeExpired() -> void:
	_countdown.stopUpdateTime()
	_countdown.setTimeLeftVisible(false)
	onEndQuest(_current >= _target)


func _onGuildCancelQuest(_data = null) -> void:
	queue_free()


func _onGuildQuestUpdate(data) -> void:
	if not data is Dictionary:
		return
	var quest = data.get("quest")
	match int(data.get("updateType", 0)):
		GuildConstants.QUEST_UPDATE_TYPE.SELECT_QUEST:
			_syncData()
		GuildConstants.QUEST_UPDATE_TYPE.UPDATE_PROGRESS:
			if quest:
				setProgress(quest.getCurrentProgress(), quest.getTargetValue())
		GuildConstants.QUEST_UPDATE_TYPE.CANCEL_QUEST:
			cancelQuest()


func _onPressLayoutDoing() -> void:
	if ui("_layoutResult").visible:
		if ui("_imgCross").visible:
			GuildQuestFailedPopup.showLayer()
			var questData := GuildManager.getInstance().getQuestData()
			if questData:
				questData.cancelQuest()
			cancelQuest()
		else:
			GuildManager.getInstance().requestClaimQuest()
	else:
		var doingQuest := GuildManager.getInstance().getDoingQuest()
		if doingQuest == null:
			return
		var popup := GuildQuestProgressPopup.create()
		popup.setData(doingQuest)
		PopupManager.showLayer(popup)


func setOnIconHideCallback(callback: Callable) -> void:
	_onIconHideCallback = callback


func _onPressLayoutQuestBtn() -> void:
	GuildQuestPopup.showLayer()


func cancelQuest() -> void:
	if not GuildManager.getInstance().hasQuest() and _isInRoom:
		remove()
	else:
		setHasDoingQuest(false)


func isInRoom() -> bool:
	return _isInRoom


func setIsInRoom(value: bool) -> void:
	_isInRoom = value
