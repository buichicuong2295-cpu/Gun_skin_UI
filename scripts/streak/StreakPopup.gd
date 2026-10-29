## StreakPopup — ported from src/game/streak/ui/StreakPopup.js (layout Ccs.StreakPopup) with the nested widgets
## StreakCharacterWidget.js, StreakMilestoneLayout.js, StreakMilestoneWidget.js, daily-reward/StreakDailyQuestWidget.js,
## StreakRestorePopup.js, StreakLostPopup.js (inner classes over the layout's nested instances).
## The streak: the mascot (spine npc_noc_streak: idle / active / freeze / melt) with the streak number, 5 milestones
## on a progress bar (tap a completed one = claim), today's quest (progress, claim), and when days were missed the
## restore box (gems to keep the streak, or fall back to the checkpoint) or the lost-streak box.
## Membership: the hint over the milestones (card name, gold login buff; tap = the membership popup) and the restore
## count out of the card's CardBenefit.StreakKeep days.
## Tapping the milestone bar opens StreakMPPopup (all milestones); a milestone claim hides it.
class_name StreakPopup
extends PopupBehavior

const SPINE_ATLAS := "texture/spine/streak/npc_noc_streak.atlas"

var character: Character = null
var milestoneLayout: MilestoneLayout = null
var questWidget: QuestWidget = null
var restoreLayout: RestoreLayout = null
var lostLayout: LostLayout = null
var vipDailyGift: VipDailyGiftBox = null
var _hasStreakUpAnim := false
var _streakMPPopup: StreakMPPopup = null


func _init() -> void:
	super()
	syncAllChild(Ccs.StreakPopup)
	_btnClose = ui("_btnClose") as BaseButton
	_initPopup()
	(ui("_layoutPopup") as Control).mouse_filter = Control.MOUSE_FILTER_STOP
	ui("_imgInventory").visible = false
	vipDailyGift = VipDailyGiftBox.new(ui("_vipDailyGift"))
	character = Character.new(ui("_mainCharacterWidget"), self)
	milestoneLayout = MilestoneLayout.new(ui("_milestoneLayout"), self)
	questWidget = QuestWidget.new(ui("_questWidget"), self)
	restoreLayout = RestoreLayout.new(ui("_restoreLayout"), self)
	lostLayout = LostLayout.new(ui("_lostLayout"), self)
	restoreLayout.root.visible = false
	lostLayout.root.visible = false
	_initEvents()


func _initEvents() -> void:
	milestoneLayout.setPressedCallback(func():
		_streakMPPopup = PopupManager.showLayerClass(StreakMPPopup) as StreakMPPopup
		if _streakMPPopup:
			_streakMPPopup.setHideCallback(func(): _streakMPPopup = null))


func _ready() -> void:
	super()
	var m := StreakManager.getInstance()
	m.setView(self)
	var data := m.getData()
	var quest := data.getDailyQuest()
	var lastShown := data.getLastShownStreak()
	var cur := data.getCurrentStreak()
	_hasStreakUpAnim = quest != null and lastShown < cur and not quest.isClaimed() and quest.isCompleted()
	data.setLastShownStreak(cur)
	questWidget.setQuestData(quest)
	milestoneLayout.loadMilestones()
	var shown := cur - 1 if _hasStreakUpAnim else cur
	character.setStreakValue(shown)
	character.setState(Character.STATE_NORMAL)
	milestoneLayout.setStreakValue(shown)
	if _hasStreakUpAnim:
		var temp := data.getLastUpdatedQuestProgress()
		questWidget.setTempCurrent(temp)
		questWidget.setStateWithCurrentValue(temp)
	elif m.isStreakFreeze():
		setFreezeStreakState()
	elif m.isLostStreak():
		m.setIsLostStreak(false)
		setLostStreakState()


## DailyHUD.onCollectVipDailyGifts: the claimed VIP gifts fly from the gift box to the lobby's currency icons
func onCollectVipDailyGifts(gifts: Array) -> void:
	if not VipData.getInstance().canClaimDailyGifts() or vipDailyGift == null:
		return
	var lobby := StreakRewardPopup._lobbyLayer()
	# over the popups: the screen (the default parent) is drawn under the streak popup
	var fxParent := StreakRewardPopup.collectFxHolder(gifts.size() * 0.3 + 4.0)
	var i := 0
	for g in gifts:
		var from := vipDailyGift.getItemPosition(g.getID())
		var des: CanvasItem = StreakRewardPopup._lobbyItemDesNode(lobby, g.getID()) if lobby else null
		if des == null:
			des = ui("_btnClose")
		GameUtils.collectItem(g.getID(), g.getAmount(), from, des, fxParent, i * 0.3, func():
			LobbyModule.getInstance().sendUpdateProfileUserInfo())
		i += 1


func _exit_tree() -> void:
	if StreakManager.getInstance().getView() == self:
		StreakManager.getInstance().setView(null)


## after the show animation: the streak-up plays (quest progress, then the streak counts up)
func _onShowDone() -> void:
	super()
	if not _hasStreakUpAnim:
		return
	var data := StreakManager.getInstance().getData()
	onQuestUpdate(data.getDailyQuest().getCurrentValue(), data.getCurrentStreak())


func setFreezeStreakState() -> void:
	var info := StreakManager.getInstance().getData().getRestoreInfo()
	restoreLayout.root.visible = true
	questWidget.root.visible = false
	milestoneLayout.setTxtMembershipHintVisible(false)
	restoreLayout.setRestoreInfo(info)
	character.setState(Character.STATE_FREEZE)
	milestoneLayout.setIsFreeze(true)


func setLostStreakState() -> void:
	character.setState(Character.STATE_LOST)
	lostLayout.setOkPressedCallback(_onAcceptLostStreak)
	milestoneLayout.root.visible = false
	questWidget.root.visible = false
	lostLayout.root.visible = true


func _onAcceptLostStreak() -> void:
	StreakManager.getInstance().refreshRedDot()
	var data := StreakManager.getInstance().getData()
	questWidget.setCurrentValue(data.getDailyQuest().getCurrentValue())
	loadMilestones()
	character.animLostStreak(data.getCurrentStreak())
	_popIn(milestoneLayout.root)
	_popIn(questWidget.root)
	_popOut(lostLayout.root)


static func _popIn(n: CanvasItem) -> void:
	n.visible = true
	n.modulate.a = 0
	n.create_tween().tween_property(n, "modulate:a", 1.0, 0.2)


static func _popOut(n: CanvasItem) -> void:
	var t := n.create_tween()
	t.tween_property(n, "modulate:a", 0.0, 0.2)
	t.tween_callback(func(): n.visible = false)


func loadMilestones() -> void:
	var data := StreakManager.getInstance().getData()
	milestoneLayout.loadMilestones()
	milestoneLayout.setStreakValue(data.getCurrentStreak())


func refresh() -> void:
	pass


## progress counts up to the new value; a completed quest then raises the streak
func onQuestUpdate(progress: int, currentStreak: int) -> void:
	var data := StreakManager.getInstance().getData()
	data.setLastUpdatedQuestProgress(progress)
	data.setLastShownStreak(currentStreak)
	var done := func():
		var q := data.getDailyQuest()
		if q.isClaimed() or not q.isCompleted():
			return
		completeStreak(currentStreak)
		questWidget.refreshState()
	if progress == questWidget.getCurrent():
		done.call()
	else:
		questWidget.updateProgressTo(progress, done)


## StreakManager.onCheat (non-live cheat "streak;<streak>;<claimedDay>")
func onCheatStreak(newStreak: int) -> void:
	get_tree().create_timer(1.0).timeout.connect(func():
		if is_instance_valid(self):
			milestoneLayout.loadMilestones()
			milestoneLayout.setStreakValue(newStreak))
	character.completeStreak(newStreak)
	character.onCheat()


func completeStreak(currentStreak: int) -> void:
	character.completeStreak(currentStreak)
	get_tree().create_timer(1.0).timeout.connect(func():
		if is_instance_valid(self):
			milestoneLayout.updateStreakTo(currentStreak))


## the quest reward flies to the inventory / counters
func claimQuest(reward: RewardItemData) -> void:
	questWidget.setState(QuestWidget.STATE_CLAIMED)
	var from := GameUtils.getWorldPosition(questWidget.n("_layoutReward"))
	var win := GameUtils.getWinSize(self)
	ClamOpenEffect.collectItem(self, reward.getID(), reward.getAmount(), from, func(_id): return Vector2(win.x * 0.5, win.y))


func claimMilestones(_rewards: Array) -> void:
	var data := StreakManager.getInstance().getData()
	milestoneLayout.updateMilestoneStatus(data.getClaimedDay(), data.getCurrentStreak())
	if is_instance_valid(_streakMPPopup):
		_streakMPPopup.hide_popup()


func onRestoreResponse(r: Dictionary) -> void:
	get_tree().create_timer(0.3).timeout.connect(func():
		if is_instance_valid(self):
			_popOut(restoreLayout.root)
			_popIn(questWidget.root)
			milestoneLayout.setTxtMembershipHintVisible(true))
	var cur := int(r.get("currentStreak", 0))
	milestoneLayout.setIsFreeze(false)
	var data := StreakManager.getInstance().getData()
	data.setLastShownStreak(cur)
	if bool(r.get("isRestore", false)):
		character.animUnfreeze(cur)
		milestoneLayout.setUseDiamondCnt(data.getUseDiamondCnt())
	else:
		character.animAcceptLost(cur)
		milestoneLayout.loadMilestones()
		milestoneLayout.setStreakValue(cur)


func onRestoreInfoResponse(info: StreakData.RestoreInfo) -> void:
	if restoreLayout.root.visible:
		restoreLayout.setRestoreInfo(info)


# ──────────────────────── Nested widgets ────────────────────────

## a nested layout instance: its nodes by name inside it (names repeat between instances)
class Part extends RefCounted:
	var root: Control = null
	var _owner: BaseNode = null

	func _init(r: Control, o: BaseNode = null) -> void:
		root = r
		_owner = o

	## the popup's name map first (labels it replaced by HtmlText are there), else a search in the instance
	func n(nodeName: String) -> Node:
		if _owner and _owner.hasUi(nodeName):
			var c: Node = _owner.ui(nodeName)
			if is_instance_valid(c) and root.is_ancestor_of(c):
				return c
		return root.find_child(nodeName, true, false)

	## Label or HtmlText / CustomRichText
	func setText(nodeName: String, t: String) -> void:
		var c = n(nodeName)
		if c is Label:
			(c as Label).text = t
		elif c != null and c.has_method(&"setString"):
			c.setString(t)

	func onTap(control: Control, cb: Callable) -> void:
		control.mouse_filter = Control.MOUSE_FILTER_STOP
		control.gui_input.connect(func(e: InputEvent):
			if e is InputEventMouseButton and not e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
				cb.call())

	func play(anim: String) -> AnimationPlayer:
		var ap := root.find_child("AnimationPlayer", false, false) as AnimationPlayer
		if ap and ap.has_animation(anim):
			ap.play(anim)
		return ap


## StreakCharacterWidget: the mascot and the streak number
class Character extends Part:
	const STATE_NORMAL := "NORMAL"
	const STATE_FREEZE := "FREEZE"
	const STATE_LOST := "LOST"
	## transition -> the idle it ends in
	const NEXT_IDLE := {"freeze_to_melt": "melt_idle", "freeze_to_streak": "streak_idle", "streak_active": "streak_idle",
		"melt_to_streak": "streak_idle", "streak_to_freeze": "freeze_idle"}

	var _spine: EventSpine = null
	var _streakValue := 0

	func _init(r: Control, o: BaseNode = null) -> void:
		super(r, o)
		var atlas := SpineUtils.resolveAtlas(StreakPopup.SPINE_ATLAS)
		if atlas != "":
			_spine = EventSpine.attach(n("_spineCharacter"), atlas, "streak_idle", true)
			_spine.setCompleteListener(func(anim: String):
				if NEXT_IDLE.has(anim):
					_run(NEXT_IDLE[anim], true))
		var cheat = n("_nodeCheat")
		if cheat:
			cheat.visible = CheatModule.getInstance().isEnabled()
			if cheat.visible:
				_initCheat()

	# StreakCharacterWidget._initCheat (non-live): the checkbox shows the content; tap "streak" / "claimed day" to pick
	# what +1 / +10 / -1 / -10 change, sent as "streak;<streak>;<claimedDay>"
	var _cheatType := ""
	var _labelByType := {}

	func _initCheat() -> void:
		var content = n("_nodeCheatContent")
		var box = n("_checkBoxCheat")
		if content == null:
			return
		content.visible = false
		if box is BaseButton:
			(box as BaseButton).toggled.connect(func(on: bool): content.visible = on)
		_labelByType = {"streak": n("_txtCheatStreak"), "claimedDay": n("_txtCheatClaimedDay")}
		for t in _labelByType:
			var l = _labelByType[t]
			if l is Label and (l as Label).label_settings:
				(l as Label).label_settings = (l as Label).label_settings.duplicate()  # converter sub-resources are shared
		_setCheatType("streak")
		for type in _labelByType:
			if _labelByType[type] is Control:
				onTap(_labelByType[type], func(): _setCheatType(type))
		var steps := {"_layoutAdd": 1, "_layoutAdd2": 10, "_layoutMinus": -1, "_layoutMinus2": -10}
		for nodeName in steps:
			var w = n(nodeName)
			if w is Control:
				var diff: int = steps[nodeName]
				GameUtils.initPressableWidget(w, func(): _cheatStreak(diff))
		onCheat()

	func _setCheatType(type: String) -> void:
		_cheatType = type
		for t in _labelByType:
			var l = _labelByType[t]
			if l is Label:
				var c := Color.GREEN if t == type else Color.WHITE
				if (l as Label).label_settings:
					(l as Label).label_settings.font_color = c
				else:
					(l as Label).add_theme_color_override("font_color", c)

	func _cheatStreak(diff: int) -> void:
		var currentStreak := _streakValue
		var claimedDay := StreakManager.getInstance().getData().getClaimedDay()
		if _cheatType == "streak":
			currentStreak = maxi(currentStreak + diff, 0)
		else:
			claimedDay = maxi(claimedDay + diff, 0)
		CheatModule.getInstance().sendCmd("streak;%d;%d" % [currentStreak, claimedDay])

	func onCheat() -> void:
		if n("_nodeCheat") == null or _labelByType.is_empty():
			return
		var data := StreakManager.getInstance().getData()
		setText("_txtCheatStreak", str(data.getCurrentStreak()))
		setText("_txtCheatClaimedDay", str(data.getClaimedDay()))

	func _run(anim: String, loop: bool = false) -> void:
		if _spine:
			_spine.setAnimation(0, anim, loop)

	func setStreakValue(v: int) -> void:
		setStreakNumber(v, false)

	func completeStreak(v: int) -> void:
		setStreakNumber(v, true)
		_run("streak_active")

	## the number rolls to the new one (StreakUp timeline)
	func setStreakNumber(v: int, hasAnim: bool) -> void:
		_streakValue = v
		if not hasAnim:
			setText("_txtStreakNumber", str(v))
			return
		setText("_txtStreakNumberNext", str(v))
		setText("_txtStreakNumberNext1", str(v))
		var ap := play("StreakUp")
		var done := func(): setText("_txtStreakNumber", str(v))
		if ap and ap.is_playing():
			ap.animation_finished.connect(func(_a): done.call(), CONNECT_ONE_SHOT)
		else:
			done.call()

	func setState(state: String) -> void:
		var anim := "streak_idle"
		var s := Localization.text("txt_continuous_day")
		match state:
			STATE_FREEZE:
				anim = "freeze_idle"
				s = Localization.text("txt_streak_about_to_lost").replace("<a>", "").replace("</a>", "")
			STATE_LOST:
				anim = "melt_idle"
		setText("_txtStreakLabel", s)
		_run(anim, true)

	func animUnfreeze(cur: int) -> void:
		setText("_txtStreakNumber", str(cur))
		setText("_txtStreakLabel", Localization.text("txt_continuous_day"))
		_run("freeze_to_streak")

	func animAcceptLost(cur: int) -> void:
		_run("freeze_to_melt")
		setStreakNumber(cur, true)
		setText("_txtStreakLabel", Localization.text("txt_continuous_day"))
		root.get_tree().create_timer(2.0).timeout.connect(func(): _run("melt_to_streak"))

	func animLostStreak(cur: int) -> void:
		setStreakNumber(cur, false)
		_run("melt_to_streak")


## StreakMilestoneLayout: 5 milestones around the current streak on a progress bar
class MilestoneLayout extends Part:
	var _widgets: Array = []  # StreakMilestoneWidget
	var _streakValueFloat := -1.0
	var _tween: Tween = null
	var _btnMembershipHint: Control = null
	var _pressedCallback := Callable()

	func _init(r: Control, o: BaseNode = null) -> void:
		super(r, o)
		n("_imgThumbFreeze").visible = false
		var bar: TextureProgressBar = n("_progressBar")  # setScale9Enabled(true) + UIUtils.setCapInsets(bar, 10)
		var ts := bar.texture_progress.get_size() if bar.texture_progress else Vector2(20, 20)
		UIUtils.setLoadingBarCapInsets(bar, Rect2(10, 10, ts.x - 20, ts.y - 20))
		GameUtils.initPressableWidget(n("_root"), func():
			if _pressedCallback.is_valid():
				_pressedCallback.call())
		_initHint()
		setUseDiamondCnt(0)

	## "{1}" = my card's name, "{2}" = its gold login buff (highlighted), + the hyperlink icon
	func _initHint() -> void:
		var data := MemberShipData.getInstance()
		var levelMembership := data.getCurrentMemberId()
		var cardNameStr := ""
		var buffPercent := 0.0
		var highlight := "<font color=#FCCE00 outline=#562F1F,2> %s </font>"  # HtmlTextBuilder.color().outline()
		if data.isHavingCard():
			cardNameStr = highlight % Localization.text("txt_member_ship_card_%d" % levelMembership)
			buffPercent = data.getCurrentBenefitBuff(MemberShipConstants.BENEFIT.BUFF_GOLD_LOGIN)
		var textBuffStr := highlight % ("+" + MemberShipBenefitIcon._num(buffPercent) + "%")
		var text := Localization.text("txt_member_buff").replace("{1}", cardNameStr).replace("{2}", textBuffStr)
		text += " " + "<font> <img src=#icon_hyperlink.png> </font>"
		setText("_txtMembershipHint", text)
		_initHintTouchArea()

	## a touch area over the text + arrow icon (on the root, not the text): the membership popup
	func _initHintTouchArea() -> void:
		if _btnMembershipHint:
			return
		_btnMembershipHint = Control.new()
		_btnMembershipHint.name = "_btnMembershipHint"
		root.add_child(_btnMembershipHint)
		onTap(_btnMembershipHint, func(): MemberShipModule.getInstance().showPopup())
		_updateHintTouchArea()
		root.ready.connect(_updateHintTouchArea, CONNECT_ONE_SHOT | CONNECT_DEFERRED)  # (JS onEnter)

	## follows the hint's real position and size once the root is laid out
	func _updateHintTouchArea() -> void:
		if not is_instance_valid(_btnMembershipHint):
			return
		var hint = n("_txtMembershipHint")
		if not (hint is Control):
			return
		var hintSize: Vector2 = hint.getRealContentSize() if hint.has_method(&"getRealContentSize") else (hint as Control).size
		var sz := Vector2(hintSize.x, hintSize.y + 10)
		var centre := InventoryItemUI._anchorCenter(hint as Control) if hint.get_parent() == root else 			(hint as Control).get_global_rect().get_center() - root.global_position
		_btnMembershipHint.size = sz
		_btnMembershipHint.position = centre - sz * 0.5

	func _barWidth() -> float:
		var bar: Control = n("_layoutProgressBar")
		return bar.offset_right - bar.offset_left if bar.size.x <= 0 else bar.size.x

	func loadMilestones() -> void:
		for w in _widgets:
			w.queue_free()
		_widgets = []
		var data := StreakManager.getInstance().getData()
		var shown := data.getShownMilestone()
		var parent: Control = n("_layoutMilestones")
		for i in shown.size():
			var w := StreakMilestoneWidget.new()
			w.setData(shown[i])
			parent.add_child(w)
			w.position = InventoryItemUI._anchorCenter(n("_nodeMs%d" % (i + 1)))
			_widgets.append(w)
		setUseDiamondCnt(data.getUseDiamondCnt())

	func setStreakValue(v: float, forceUpdateStatus: bool = true) -> void:
		var data := StreakManager.getInstance().getData()
		setStreakProgressBar(v)
		if floori(_streakValueFloat) != floori(v) or forceUpdateStatus:
			for w in _widgets:
				w.setStatus(_status(v, w.getDay(), data.getClaimedDay()))
		_streakValueFloat = v

	## "{x}" = the restores used / the membership card's keep days (CardBenefit.StreakKeep)
	func setUseDiamondCnt(v: int) -> void:
		var totalDays := MemberShipData.getInstance().getCurrentBenefitBuff2(ProtoEnum.membership.CardBenefit.StreakKeep)
		var displayValue := minf(v, totalDays)
		var progressHtmlStr := "<font color=#ffff00 outline=#101964,2 id=progressText> %s/%s </font>" % [
			MemberShipBenefitIcon._num(displayValue), MemberShipBenefitIcon._num(totalDays)]
		setText("_txtRestoreCount", Localization.text("txt_use_diamond_cnt").replace("{x}", progressHtmlStr))

	## thumb between the milestones the streak lies between (5 % before the first, 95 % after the last)
	func setStreakProgressBar(streak: float) -> void:
		var percent := 0.0
		if _widgets.is_empty():
			return
		var w := _barWidth()
		var last: Control = _widgets[_widgets.size() - 1]
		if _widgets[0].getDay() > streak:
			percent = 5
		elif last.getDay() == streak:
			percent = last.position.x / w * 100
		elif last.getDay() < streak:
			percent = 95
		else:
			for i in _widgets.size() - 1:
				var a: Control = _widgets[i]
				var b: Control = _widgets[i + 1]
				if a.getDay() <= streak and b.getDay() > streak:
					var pa := a.position.x / w
					var pb := b.position.x / w
					percent = (pa + (streak - a.getDay()) / float(b.getDay() - a.getDay()) * (pb - pa)) * 100
					break
		(n("_progressBar") as Range).value = percent
		var thumb: Control = n("_nodeThumb")
		var x := w * percent / 100
		thumb.offset_left = x - thumb.anchor_left * w
		thumb.offset_right = thumb.offset_left
		setText("_txtCurrentStreak", str(floori(streak)))

	## the bar runs up to the new streak in 0.2 s
	func updateStreakTo(newStreak: int) -> void:
		if _tween:
			_tween.kill()
		_tween = root.create_tween()
		_tween.tween_method(func(v: float): setStreakValue(v, false), _streakValueFloat, float(newStreak), 0.2)

	func updateMilestoneStatus(claimedDay: int, streak: int) -> void:
		for w in _widgets:
			w.setStatus(_status(streak, w.getDay(), claimedDay))

	static func _status(streak: float, day: int, claimedDay: int) -> int:
		if day <= claimedDay:
			return StreakMilestoneWidget.STATUS_CLAIMED
		if day <= streak:
			return StreakMilestoneWidget.STATUS_COMPLETED
		return StreakMilestoneWidget.STATUS_NEXT

	func setPressedCallback(callback: Callable) -> void:
		_pressedCallback = callback

	func setIsFreeze(b: bool) -> void:
		n("_imgThumbFreeze").visible = b

	func setTxtMembershipHintVisible(v: bool) -> void:
		if is_instance_valid(_btnMembershipHint):
			_btnMembershipHint.visible = v
		var h = n("_txtMembershipHint")
		if h:
			h.visible = v


## StreakDailyQuestWidget: today's quest (Doing / Complete / Claimed timelines)
class QuestWidget extends Part:
	const STATE_DOING := "DOING"
	const STATE_COMPLETE := "COMPLETE"
	const STATE_CLAIMED := "CLAIMED"

	var _questData: StreakData.QuestInfo = null
	var _current := 0
	var _target := 1
	var _state := ""
	var _tween: Tween = null

	func _init(r: Control, o: BaseNode = null) -> void:
		super(r, o)
		onTap(n("_layoutContent"), _onPressed)
		onTap(n("_layoutBtnClaim"), _onClaimPressed)
		onTap(n("_layoutBtnInfo"), _onInfoPressed)

	func _onInfoPressed() -> void:
		if _state == STATE_COMPLETE:
			_onClaimPressed()
		else:
			StreakManager.getInstance().showDailyRewardPopup()

	func _onPressed() -> void:
		if _state == STATE_COMPLETE:
			_onClaimPressed()
		elif _state == STATE_DOING and _questData and _questData.getQuestAction() == QuestConstants.QUEST_ACTION.FISH_CATCH:
			QuestUtils.checkAndJoinRoom()

	func _onClaimPressed() -> void:
		StreakManager.getInstance().sendClaimQuestRequest()

	func setQuestData(q: StreakData.QuestInfo) -> void:
		_questData = q
		if q == null:
			return
		var desc: Label = n("_txtDesc")
		desc.text = Localization.text("txt_streak_quest_%d" % q.getQuestAction()).replace("{num}", str(q.getTargetValue()))
		if q.getQuestAction() == QuestConstants.QUEST_ACTION.FISH_CATCH:
			UIUtils.loadImage(n("_imgQuestIcon"), "event13_icon_shoot_fish.png")  # ck.ImageView loadImage (LimitSize)
		setProgressValue(q.getCurrentValue(), q.getTargetValue())
		var reward := q.getReward()
		if reward:
			UIUtils.loadImage(n("_imgRewardIconSmall"), ItemUtils.getItemImage(reward.getID()))
			setText("_txtRewardValueSmall", MeowUtils.formatNumber(reward.getAmount(), 4, true))
		refreshState()

	func refreshState() -> void:
		setStateWithCurrentValue(_current)

	func setStateWithCurrentValue(v: int) -> void:
		var st := STATE_DOING
		if _questData and _questData.isClaimed():
			st = STATE_CLAIMED
		elif v >= _target:
			st = STATE_COMPLETE
		setState(st)

	func setTempCurrent(v: int) -> void:
		setProgressValue(v, _target)

	func setCurrentValue(v: int) -> void:
		setProgressValue(v, _target)

	func setProgressValue(cur: float, target: int) -> void:
		_current = floori(cur)
		_target = maxi(target, 1)
		setText("_txtProgressValue", "%d/%d" % [_current, _target])
		n("_layoutBtnClaim").visible = _current >= _target

	func setState(st: String) -> void:
		_state = st
		match st:
			STATE_DOING:
				play("Doing")
			STATE_COMPLETE:
				play("Complete")
			STATE_CLAIMED:
				play("Claimed")
				_setCompleteMessage()

	## the "you did it" line: top percent of players, or the streak
	func _setCompleteMessage() -> void:
		var data := StreakManager.getInstance().getData()
		var cur := data.getCurrentStreak()
		var top := data.getTopPercent()
		var key := "txt_streak_completed_quest_00"
		if top > 0 and top <= 80:
			var pool := []
			if top > 10:
				top = floori(top / 5.0) * 5
				pool = ["txt_streak_completed_quest_6", "txt_streak_completed_quest_7"]
			else:
				top = ceili(top / 5.0) * 5 if top > 1 else 1
				for i in range(1, 6):
					pool.append("txt_streak_completed_quest_%d" % i)
			key = pool[randi() % pool.size()]
		elif cur > 1:
			key = "txt_streak_completed_quest_01"
		var msg := Localization.text(key).replace("{percent}", "%d%%" % top).replace("{percentTo100}", "%d%%" % (100 - top)) \
			.replace("{x}", str(cur))
		setText("_txtComplete", msg + " " + Localization.text("txt_streak_comeback_tomorrow"))

	func updateProgressTo(v: int, callback: Callable) -> void:
		if _tween:
			_tween.kill()
		_tween = root.create_tween()
		_tween.tween_method(func(x: float): setProgressValue(x, _target), float(_current), float(v), 0.5)
		_tween.tween_callback(callback)

	func getCurrent() -> int:
		return _current


## StreakRestorePopup: missed days, keep the streak with gems or go back to the checkpoint, time left
class RestoreLayout extends Part:
	var _popup: StreakPopup = null
	var _missedDays := 0
	var _requiredDiamond := 0
	var _expireAt := 0.0

	func _init(r: Control, popup: StreakPopup) -> void:
		super(r, popup)
		_popup = popup
		onTap(n("_layoutYes"), _onYesPressed)
		onTap(n("_layoutNo"), _onNoPressed)

	func _onYesPressed() -> void:
		if float(LobbyModule.getInstance().getMyUserInfo().get("ticket", 0)) < _requiredDiamond:
			PopupManager.showPopupInform("txt_not_enough_gem", "emo_6.png")
			return
		StreakManager.getInstance().sendRestoreStreakRequest(true, _missedDays)

	func _onNoPressed() -> void:
		StreakManager.getInstance().getNetworkHandler().sendRestoreStreakRequest(false)

	func setRestoreInfo(info: StreakData.RestoreInfo) -> void:
		if info == null:
			return
		_missedDays = info.getMissedDays()
		_requiredDiamond = info.getRequiredDiamond()
		_expireAt = info.getExpiredSeconds()
		if _requiredDiamond <= 0:
			n("_layoutNo").visible = false
		setText("_txtDiamondAmount", MeowUtils.formatNumber(_requiredDiamond, 5, true))
		var cur := StreakManager.getInstance().getData().getCurrentStreak()
		setText("_txtUseDiamond", Localization.text("txt_streak_freeze_streak").replace("{x}", str(_missedDays)) \
			.replace("{y}", str(cur)))
		setText("_txtKeep", Localization.text("txt_streak_to_keep"))
		setText("_txtNo", Localization.text("txt_streak_to_checkpoint").replace("{x}", str(info.getCheckpointStreak())))
		_tick()

	## countdown to the end of the restore time; at 0 the streak falls back
	func _tick() -> void:
		if not is_instance_valid(root) or not root.is_inside_tree() or not root.visible:
			return
		var left := TimeUtil.getSecondsLeft(_expireAt)
		setText("_txtTimeLeft", Localization.text("txt_streak_lost_countdown").replace("{time}", TimeUtil.formatCountdownTime(maxf(left, 0))))
		if _expireAt > 0 and left <= 0:
			_onNoPressed()
			return
		root.get_tree().create_timer(1.0).timeout.connect(_tick)


## StreakLostPopup: the streak was lost (back to the checkpoint), OK
class LostLayout extends Part:
	var _ok: Callable

	func _init(r: Control, o: BaseNode = null) -> void:
		super(r, o)
		var cur := StreakManager.getInstance().getData().getCurrentStreak()
		setText("_txtDescription", Localization.text("txt_streak_lost_streak").replace("{number}", str(cur)))
		onTap(n("_layoutAccept"), func():
			if _ok.is_valid():
				_ok.call())

	func setOkPressedCallback(cb: Callable) -> void:
		_ok = cb
