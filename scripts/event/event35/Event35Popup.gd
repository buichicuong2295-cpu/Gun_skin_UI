## Event35Popup — ported from src/game/event/event35/view/Event35Popup.js (layout Ccs.Event35Popup, + ItemHintDelegate)
## The forest tower: the milestones stacked in the scroll view (first at the bottom), the jackpot in the top frame,
## the NPC standing on the last claimed pedestal (behind its chest). Jump = claim-all: each resolved milestone plays
## in turn (the NPC jumps, the chest opens, the gifts burst, a granted buff flies to the next milestone and boosts
## its gift amounts), skip settles the rest at once, then the reward popup. Torches gained while the popup was
## closed fly in and run the progress bar from the old amount.
## The ccui.ScrollView becomes a ScrollList holding one inner container (_inner, Cocos coords from its bottom).
## "buy more" = the Event15 piggy bank on the suggested pack (the gold shop without the piggy bank).
class_name Event35Popup
extends PopupBehavior

const NPC_Z_ORDER := 10
const BUFF_TIP_Z_ORDER := 100
const BUFF_TIP_OFFSET_Y := 20.0
const NPC_ANIM_IDLE := "idle"
const NPC_ANIM_JUMPING := "jumping"
## the 1 s jumping animation: leaves the ground at 1/6, apex at 3/6, lands at 4/6
const NPC_JUMP_START_TIME := 1.0 / 6
const NPC_JUMP_RISE_DURATION := 2.0 / 6
const NPC_JUMP_FALL_DURATION := 1.0 / 6
const NPC_JUMP_APEX_X_RATIO := 2.0 / 3
const NPC_JUMP_HEIGHT := 95.0
## the NPC stands behind the chest: raised over the pedestal centre so its head shows
const NPC_LANDING_OFFSET_Y := 60.0
const NPC_SPINE_OFFSET_Y := -70.0
const NPC_GRASS_Z_ORDER := 11
const NPC_GRASS_ANCHOR_Y := 0.52
const NPC_GRASS_SCALE_X := 0.72
const NPC_GRASS_SCALE_Y := 0.4
const NPC_GRASS_OFFSET_Y := -88.0
const NPC_FRESH_VISIBLE_Y := 100.0
const NPC_FRESH_GAP := 65.0
const MILESTONE_PADDING_TOP := 82.5
const MILESTONE_PADDING_BOTTOM := 190.0
const SCROLL_DURATION := 0.4
const BUFF_FLY_START_SCALE := 0.7
const BUFF_POP_DURATION := 0.16
const BUFF_POP_SCALE := 1.35
const BUFF_FLY_DURATION := 0.42
const BUFF_FLY_END_SCALE := 0.38
const BUFF_FLY_ARC_HEIGHT := 70.0
const BUFF_IMPACT_SQUASH_DURATION := 0.08
const BUFF_IMPACT_BOUNCE_DURATION := 0.14
const BUFF_IMPACT_SCALE_X := 0.52
const BUFF_IMPACT_SCALE_Y := 0.25
const BUFF_IMPACT_END_SCALE := 0.48
const PLAY_GLOW_DELAY := 0.6
const PLAY_GLOW_DURATION := 0.5
const PLAY_GLOW_SCALE_MIN := 0.85
const PLAY_GLOW_SCALE_MAX := 1.1

var _milestones: Array = []  # Event35Milestones.MilestoneWidget[]
var _finalMilestone: Event35Milestones.FinalWidget
var _progress: Event35Widgets.Progress
var _npcSpine: EventSpine = null
var _grassGround: TextureRect = null
var _resolveQueue: Array = []
var _pendingRewards: Array = []
var _isPlayingResolve := false
var _isWaitingReward := false
var _isMultiStepResolve := false
var _isSkipping := false
var _currentResolveStep = null
var _currentResolveStepSettled := false
var _resolveStepToken := 0
var _activeScatterWidget = null
var _activeQuantityWidget = null
var _buffFlyIcon: Control = null
var _playGlowOn := false
var _playGlowTween: Tween = null
var _revealingWidget = null
var _buffFxInitMilestoneId := -1
var _buffTip: ItemHint = null
var _buffTipNode: Node = null
var _buffTipMilestoneId := -1
var _buffTipPercent := 0.0
var _restoreNPCContextOnHydrate := false
var _popupRestY := 0.0
var _isPlayingTokenAnim := false
var _hasCapturedTokenGain := false
var _waitingForFinalBlindBox := false
var _finalBlindBoxIds: Array = []
var _isBlindBoxOpening := false
var _isCycleResetPopupPending := false
var _isCycleResetPopupShown := false
var _autoScrolling := false
var _homeTimer := 0
var _npcTween: Tween = null
var _hintDelegate: ItemHintDelegate = null
var _scrollList: ScrollList = null
var _inner: Control = null

var _layout: Control
var _scrollView: Control
var _imgPopup: Control
var _imgNPC: Control
var _btnHelp: Control
var _btnPlay: BaseButton
var _btnPlayGlow: Control
var _panelSkip: Control
var _panelHere: Control
var _txtIndex: Label
var _txtLimitToken: Node
var _txtTokenPerFire: Node


func _init() -> void:
	super()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	syncAllChild(Ccs.Event35Popup)
	_layout = _rootNode.get_node("_layout")  # (the jackpot widget has a _layout too)
	_scrollView = ui("_scrollView")
	_imgPopup = ui("_imgPopup")
	_btnHelp = ui("_btnHelp")
	_btnClose = ui("_btnClose")
	_btnPlay = ui("_btnPlay")
	_btnPlayGlow = ui("_btnPlayGlow")
	_panelSkip = ui("_panelSkip")
	_panelHere = ui("_panelHere")
	_txtIndex = _panelHere.get_node("_imgMilestoneIndex/_txtIndex")
	_txtLimitToken = ui("_txtLimitToken")
	_txtTokenPerFire = ui("_txtTokenPerFire")
	_finalMilestone = Event35Milestones.FinalWidget.adoptFrom(_imgPopup.get_node("_finalMilestone"))
	_progress = Event35Widgets.Progress.adoptFrom(_imgPopup.get_node("_progress"))
	_hintDelegate = ItemHintDelegate.new(self)
	_initScroll()
	_initEvents()


## the ccui.ScrollView: a ScrollList over the inner container (the layout's scroll disabled)
func _initScroll() -> void:
	var sv := _scrollView as ScrollContainer
	if sv:
		sv.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		sv.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scrollList = ScrollList.new()
	_scrollList.position = Vector2.ZERO
	_scrollList.size = _scrollView.size
	_scrollList.custom_minimum_size = _scrollView.size  # (the ScrollContainer sizes its children)
	_scrollList.separation = 0
	_scrollView.add_child(_scrollList)
	_inner = Control.new()
	_inner.name = "_innerContainer"
	_inner.mouse_filter = Control.MOUSE_FILTER_PASS
	_inner.size = _scrollView.size
	_inner.custom_minimum_size = _inner.size


func _initEvents() -> void:
	_btnClose.pressed.connect(_onBtnCloseClicked)
	GameUtils.initPressableWidget(_btnHelp, _onBtnHelpClicked)
	_btnPlay.pressed.connect(_onBtnPlayClicked)
	GameUtils.initPressableWidget(_panelSkip, _onBtnSkipClicked)
	_progress.setNextMilestoneClickHandler(_onNextMilestoneClicked)
	_finalMilestone.setOnClickCallback(_onMilestoneClicked)
	_panelHere.visible = false
	GameUtils.initPressableWidget(_panelHere, _onPanelHereClicked)
	EventBus.addListenerToNode(self, Event35Data.EVENT_UPDATE_TOKEN, func(_d = null): _onUpdateToken())
	EventBus.addListenerToNode(self, Event35Data.EVENT_JUMP_RESOLVED, _onClaimResolved)
	EventBus.addListenerToNode(self, Event35Data.EVENT_CYCLE_RESET, func(_d = null): _onCycleReset())
	EventBus.addListenerToNode(self, Event35Data.EVENT_BUFF_GRANTED, _onBuffApplied)
	EventBus.addListenerToNode(self, Event35Data.EVENT_CONTENT_HYDRATED, func(_d = null): _onContentHydrated())
	EventBus.addListenerToNode(self, Event35Data.EVENT_REQUEST_FAILED, func(_d = null): _syncActionControls())
	EventBus.addListenerToNode(self, CustomEvent.BLIND_BOX_OPENING, _onBlindBoxOpening)
	EventBus.addListenerToNode(self, CustomEvent.BLIND_BOX_OPENED, _onBlindBoxOpened)


## _initState: the list height = from its bottom to 40 % under the top frame's centre (in the tree)
func _ready() -> void:
	super()
	_scrollList.add_item(_inner)  # (the list makes its content in its _ready)
	_imgPopup.mouse_filter = Control.MOUSE_FILTER_STOP  # enableTouched(_imgPopup, true, true)
	var y := EventUiUtils.getPos(_imgPopup).y - _imgPopup.size.y * 0.4
	var height := y - EventUiUtils.getPos(_scrollView).y
	if height > 0:
		UIUtils.setCocosHeight(_scrollView, height)
		_scrollList.custom_minimum_size = _scrollView.size
		_scrollList.size = _scrollView.size
	_playGlowOn = false
	_btnPlayGlow.visible = false
	_popupRestY = _imgPopup.position.y
	_ensureNPCAnchor()
	_initNPC()


func _process(_dt: float) -> void:
	_onScrollViewMoved()


# ──────────────────────── NPC ────────────────────────

## the NPC node (the layout has none): a zero-size node in the inner container, the spine 70 px under it
func _ensureNPCAnchor() -> void:
	if _imgNPC:
		return
	_imgNPC = Control.new()
	_imgNPC.name = "Event35NPC"
	_imgNPC.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_inner.add_child(_imgNPC)
	EventUiUtils.setLocalZOrder(_imgNPC, NPC_Z_ORDER)


func _initNPC() -> void:
	if is_instance_valid(_npcSpine):
		return
	_npcSpine = EventSpine.create(Res.spine_event35_npc_atlas, NPC_ANIM_IDLE, true)
	_npcSpine.name = "Event35NPCSpine"
	_npcSpine.position = Vector2(0, -NPC_SPINE_OFFSET_Y)
	_imgNPC.add_child(_npcSpine)


## parent: the scroll (= its inner container), a pedestal (behind the chest) or the top frame (jackpot)
func _moveNPCToParent(parent: Node, zOrder: int = NPC_Z_ORDER) -> void:
	if parent == _scrollView:
		parent = _inner
	if not _imgNPC or not parent:
		return
	if _imgNPC.get_parent() != parent:
		_imgNPC.reparent(parent, true)
	EventUiUtils.setLocalZOrder(_imgNPC, zOrder)


## into the pedestal it landed on, behind its chest (the world position kept)
func _moveNPCBehindChest(widget, pedestalIdx: int) -> bool:
	if not _imgNPC or not widget or not widget.has_method("getPedestal"):
		return false
	var pedestal = widget.getPedestal(pedestalIdx)
	if not pedestal or not pedestal.visible:
		return false
	_moveNPCToParent(pedestal, Event35Widgets.PedestalWidget.NPC_Z_ORDER)
	_syncNPCGlow(widget, pedestalIdx)
	return true


## the glow only on the pedestal the NPC stands on
func _syncNPCGlow(widget, pedestalIdx: int) -> void:
	for w in _milestones:
		if w:
			w.setNPCGlowAt(pedestalIdx if w == widget else -1)


## the NPC y in the inner container (Cocos); NAN when it is outside the scroll (jackpot)
func _getNPCInnerY() -> float:
	if not _imgNPC or not _inner.is_ancestor_of(_imgNPC):
		return NAN
	var g := _imgNPC.get_global_transform().origin
	var l := _inner.get_global_transform().affine_inverse() * g
	return _inner.size.y - l.y


## the foreground grass at the foot of the tower (under milestone 1), fixed in the inner container
func _initGrass() -> void:
	if is_instance_valid(_grassGround):
		return
	var tex := ResMgr.getTexture("e35_grass_foreground.png")
	if not tex:
		return
	var grass := TextureRect.new()
	grass.texture = tex
	grass.mouse_filter = Control.MOUSE_FILTER_IGNORE
	grass.size = tex.get_size()
	grass.pivot_offset = Vector2(grass.size.x * 0.5, grass.size.y * (1 - NPC_GRASS_ANCHOR_Y))
	grass.scale = Vector2(NPC_GRASS_SCALE_X, NPC_GRASS_SCALE_Y)
	grass.visible = false
	_inner.add_child(grass)
	EventUiUtils.setLocalZOrder(grass, NPC_GRASS_Z_ORDER)
	_grassGround = grass


func _syncGrassGround() -> void:
	_initGrass()
	if not _grassGround or _milestones.is_empty():
		return
	var groundY: float = max(NPC_FRESH_VISIBLE_Y, _firstBottom() - NPC_FRESH_GAP)
	EventUiUtils.setPos(_grassGround, Vector2(_inner.size.x * 0.5, groundY + NPC_GRASS_OFFSET_Y))
	_grassGround.visible = true


## the bottom (Cocos, inner container) of milestone 1
func _firstBottom() -> float:
	var first = _milestones[0]
	return EventUiUtils.getPos(first).y - first.getContentSize().y * 0.5


func _playNPCAnimation(animName: String, loop: bool = true) -> void:
	if is_instance_valid(_npcSpine):
		_npcSpine.setAnimation(0, animName, loop)


func _playNPCJumpAnimation() -> void:
	if is_instance_valid(_npcSpine):
		_npcSpine.setAnimation(0, NPC_ANIM_JUMPING, false)
		_npcSpine.addAnimation(0, NPC_ANIM_IDLE, true, 0)


func _stopNPC() -> void:
	if _npcTween and _npcTween.is_valid():
		_npcTween.kill()
	_npcTween = null


# ──────────────────────── show / exit ────────────────────────

func show_popup() -> void:
	Event35Manager.getInstance().setPopup(self)
	# before syncData: the display token keeps the pending torches out
	_captureTokenGainSinceLastSeen()
	syncData()
	get_tree().create_timer(0.05).timeout.connect(func():
		if is_instance_valid(self):
			scrollToNPCContext(0))
	_schedulePendingTokenAnim()
	_checkFirstOpenGuide()
	visible = true


## the guide shows by itself on the first entry of each round
func _checkFirstOpenGuide() -> void:
	var manager := Event35Manager.getInstance()
	if manager.hasShownGuide():
		return
	manager.markGuideShown()
	_showTutorial()


func _showTutorial() -> void:
	if _layout.has_node("tutorialPopup"):
		return
	var tutorialPopup := Event35Popups.Tutorial.new()
	tutorialPopup.name = "tutorialPopup"
	_layout.add_child(tutorialPopup)
	EventUiUtils.setLocalZOrder(tutorialPopup, 10)
	tutorialPopup.show_popup()


func _exit_tree() -> void:
	_isPlayingTokenAnim = false
	_settleResolveOnExit()
	if Event35Manager.getInstance().getPopup() == self:
		Event35Manager.getInstance().setPopup(null)


func syncData() -> void:
	var evtData := Event35Manager.getInstance().getData()
	var allMilestones := evtData.getMilestones()
	var normal := allMilestones.slice(0, max(0, allMilestones.size() - 1))
	var final = allMilestones[allMilestones.size() - 1] if not allMilestones.is_empty() else null
	_syncMilestones(normal)
	_syncFinalMilestone(final)
	_syncProgress(evtData)
	_syncTokenText()
	_syncLimitToken(evtData.getCurrentTokenFree(), evtData.getMaxTokenFree())
	_syncTokenPerFire()
	_syncBuffActive()
	_syncNPCPosition()
	_syncActionControls()
	_markTokenSeen()


func _syncActionControls() -> void:
	var manager := Event35Manager.getInstance()
	var current := manager.getData().getCurrentMilestone()
	var busy := manager.getNetwork().hasPendingRequest() or isResolvingFlow()
	# without enough torches the button still works (it offers the shop)
	_btnPlay.disabled = not (current != null and not busy)
	_btnPlay.visible = not busy
	_syncPlayGlow(current != null and current.canJump() and not busy)
	_panelSkip.visible = _isPlayingResolve and _isMultiStepResolve and not _isSkipping


## the play button glow (enough torches): rest, shrink in, grow out fading (only when the state changes)
func _syncPlayGlow(on: bool) -> void:
	if on == _playGlowOn:
		return
	_playGlowOn = on
	if _playGlowTween and _playGlowTween.is_valid():
		_playGlowTween.kill()
	_btnPlayGlow.visible = on
	if not on:
		return
	_btnPlayGlow.modulate.a = 0
	var base := _btnPlayGlow.scale
	_playGlowTween = _btnPlayGlow.create_tween().set_loops()
	_playGlowTween.tween_interval(PLAY_GLOW_DELAY)
	_playGlowTween.tween_property(_btnPlayGlow, "scale", Vector2.ONE * PLAY_GLOW_SCALE_MIN, PLAY_GLOW_DURATION)
	_playGlowTween.parallel().tween_property(_btnPlayGlow, "modulate:a", 1.0, PLAY_GLOW_DURATION)
	_playGlowTween.tween_property(_btnPlayGlow, "scale", Vector2.ONE * PLAY_GLOW_SCALE_MAX, PLAY_GLOW_DURATION)
	_playGlowTween.parallel().tween_property(_btnPlayGlow, "modulate:a", 0.0, PLAY_GLOW_DURATION)
	_btnPlayGlow.scale = base


## EVENT_CONTAINER_MOVED: the top frame follows a pull past the top; the "here" panel
func _onScrollViewMoved() -> void:
	if not _scrollList:
		return
	var overscrollDown: float = max(0.0, -_scrollList._scroll_offset)
	var y := _popupRestY + overscrollDown * _scrollView.scale.y
	if _imgPopup.position.y != y:
		_imgPopup.position.y = y
	_syncPanelHere()


# ──────────────────────── buffs ────────────────────────

## the "xN" badge on a milestone boosted by the previous one (history included), the background glow on the
## current milestone only, the buff tip on the next buff pedestal
func _syncBuffActive() -> void:
	var currentId := Event35Manager.getInstance().getData().getCurrentMilestoneId()
	var buffWidgets: Array = _milestones.duplicate()
	buffWidgets.append(_finalMilestone)
	for widget in buffWidgets:
		if not widget:
			continue
		var milestoneId: int = widget.getMilestoneId()
		var incoming := _incomingBuffPercent(milestoneId)
		var imgBuff = widget.get("_imgBuff")
		if imgBuff:
			imgBuff.visible = incoming > 0
		var txtBuff = widget.get("_txtBuff")
		if incoming > 0 and txtBuff:
			txtBuff.text = "x" + Event35Data.buffMultiplierText(incoming)
		widget.setRewardBoostPercent(incoming)
		var isBuffed := incoming > 0 and milestoneId == currentId
		if widget.has_method("setBuffFxActive"):
			widget.setBuffFxActive(isBuffed, isBuffed and milestoneId == _buffFxInitMilestoneId)
	_buffFxInitMilestoneId = -1
	_syncBuffTip(_findBuffItemTarget(currentId))


## the buff percent this milestone receives from the previous one (its landed pedestal)
func _incomingBuffPercent(milestoneId: int) -> float:
	var milestones := Event35Manager.getInstance().getData().getMilestones()
	for i in range(1, milestones.size()):
		if milestones[i].getID() == milestoneId:
			var landed = milestones[i - 1].getLandedChest()
			return landed.getBuffValue() if landed else 0.0
	return 0.0


## the buff tooltip: the buff boosts the NEXT milestone's gifts (not the gold of the fish)
func showBuffHintAtNode(percent: float, node: Control, offsetY: float) -> void:
	if is_instance_valid(_buffTip) and _buffTipNode == node:
		return
	var itemId := Event35Widgets.BuffBadgeWidget.getItemIdByPercent(percent)
	if not itemId:
		itemId = ItemConstants.ITEM_ID.BUFF_50
	showItemHintAtNode(itemId, 5, node, offsetY)
	var hint := _hintDelegate.getHint()
	if hint:
		var multiplier := Event35Data.buffMultiplierText(percent)
		hint.setItemName(Localization.text("txt_event35_buff_title").replace("%s", multiplier))
		hint.setItemDescription(Localization.text("txt_event35_buff_desc").replace("%s", multiplier))


## the first buff pedestal from the current milestone up: {widget, node, percent}
func _findBuffItemTarget(currentId: int):
	var started := false
	for widget in _milestones:
		var info: Event35Data.MilestoneInfo = widget.getInfo() if widget else null
		if not info:
			continue
		if not started:
			if info.getID() != currentId:
				continue
			started = true
		var pedestals := info.getPedestals()
		for j in pedestals.size():
			var percent: float = pedestals[j].getBuffValue() if pedestals[j] else 0.0
			if percent <= 0:
				continue
			var pedestal = widget.getPedestal(j)
			var buffWidget = pedestal.getBuffWidget() if pedestal else null
			var node = buffWidget._imgBuffBadge if buffWidget else (pedestal if pedestal else widget)
			return {"widget": widget, "node": node, "percent": percent}
	return null


## a permanent buff tip on the milestone holding the buff item (its own ItemHint in the inner container: it
## scrolls with the tower and never hides on a touch)
func _syncBuffTip(target) -> void:
	var widget = target.widget if target else null
	var percent: float = target.percent if target else 0.0
	if not widget or percent <= 0:
		if is_instance_valid(_buffTip):
			_buffTip.queue_free()
		_buffTip = null
		_buffTipNode = null
		_buffTipMilestoneId = -1
		_buffTipPercent = 0
		return
	if not is_instance_valid(_buffTip):
		_buffTip = ItemHint.create()
		_buffTip.set_process_input(false)  # (no touch-outside hide)
		_buffTip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_inner.add_child(_buffTip)
		EventUiUtils.setLocalZOrder(_buffTip, BUFF_TIP_Z_ORDER)
		_buffTipMilestoneId = -1
		_buffTipPercent = 0
	var anchorNode: Control = target.node if target.node else widget
	_buffTipNode = anchorNode
	var hint := _hintDelegate.getHint()
	if _hintDelegate._targetNode == anchorNode and hint and hint.visible:
		_hintDelegate.hideItemHint()
	var c := anchorNode.get_global_transform() * (anchorNode.size * 0.5)
	var tipPos := _inner.get_global_transform().affine_inverse() * c
	_buffTip.position = tipPos + Vector2(0, -BUFF_TIP_OFFSET_Y)
	var halfWidth := _buffTip.getContentSize().x * 0.5
	var tipX := _buffTip.position.x
	if tipX - halfWidth < 0:
		_buffTip.right()
	elif tipX + halfWidth > _inner.size.x:
		_buffTip.left()
	else:
		_buffTip.center()
	var milestoneId: int = widget.getMilestoneId()
	if _buffTipMilestoneId == milestoneId and _buffTipPercent == percent:
		return
	_buffTipMilestoneId = milestoneId
	_buffTipPercent = percent
	var itemId := Event35Widgets.BuffBadgeWidget.getItemIdByPercent(percent)
	_buffTip.show_hint(itemId if itemId else ItemConstants.ITEM_ID.BUFF_50, -1)
	var multiplierText := Event35Data.buffMultiplierText(percent)
	_buffTip.setItemName(Localization.text("txt_event35_buff_title").replace("%s", multiplierText))
	_buffTip.setItemDescription(Localization.text("txt_event35_buff_desc").replace("%s", multiplierText))


# ──────────────────────── milestones / progress ────────────────────────

## the milestones stacked from the bottom (their own heights), centred; the inner container grows to fit
func _syncMilestones(milestones: Array) -> void:
	# the NPC may stand in an old widget's pedestal: out first
	_moveNPCToParent(_scrollView)
	for w in _milestones:
		if is_instance_valid(w):
			w.get_parent().remove_child(w)
			w.queue_free()
	_milestones = []
	for index in milestones.size():
		var widget := Event35Milestones.MilestoneWidget.create()
		widget.setInfo(milestones[index])
		widget.setIndex(index)
		widget.setOnClickCallback(_onMilestoneClicked)
		_milestones.append(widget)
		_inner.add_child(widget)
	var innerWidth := _inner.size.x
	var milestonesHeight := 0.0
	for w in _milestones:
		milestonesHeight += w.getContentSize().y
	var innerHeight: float = max(_scrollView.size.y, milestonesHeight + MILESTONE_PADDING_TOP + MILESTONE_PADDING_BOTTOM)
	_inner.size = Vector2(innerWidth, innerHeight)
	_inner.custom_minimum_size = _inner.size
	_scrollList._relayout()
	_scrollList.scroll_to_bottom()
	var unusedHeight := innerHeight - milestonesHeight - MILESTONE_PADDING_TOP - MILESTONE_PADDING_BOTTOM
	var cursorY: float = MILESTONE_PADDING_BOTTOM + max(0.0, unusedHeight) * 0.5
	for w in _milestones:
		var h: float = w.getContentSize().y
		EventUiUtils.setPos(w, Vector2(innerWidth * 0.5, cursorY + h * 0.5))
		cursorY += h
	_syncGrassGround()
	EventUiUtils.setLocalZOrder(_imgNPC, NPC_Z_ORDER)


func _syncFinalMilestone(info) -> void:
	if info:
		_finalMilestone.setInfo(info)


func _syncProgress(data: Event35Data) -> void:
	_progress.syncData(data, _getDisplayToken())


## torches added to the data that have not flown into the bar yet (bought, or picked up in the room)
func _getPendingToken() -> float:
	return max(0.0, Event35Manager.getInstance().getTokenFromFreemode())


## the torches gained since the last visit (bought / mail while closed) become the pending part
func _captureTokenGainSinceLastSeen() -> void:
	var manager := Event35Manager.getInstance()
	var data := manager.getData()
	if data.getMilestones().is_empty():
		return
	_hasCapturedTokenGain = true
	var lastSeen := manager.getLastSeenToken()
	if lastSeen < 0:
		return
	var gain := data.getToken() - lastSeen
	if gain <= _getPendingToken():
		return
	manager.setTokenFromFreemode(gain)


func _schedulePendingTokenAnim() -> void:
	if not _hasCapturedTokenGain or _getPendingToken() <= 0:
		return
	get_tree().create_timer(0.35).timeout.connect(func():
		if is_instance_valid(self):
			_playTokenFlyInAnim())


func _markTokenSeen() -> void:
	if not _hasCapturedTokenGain:
		return
	Event35Manager.getInstance().saveLastSeenToken(_getDisplayToken())


## the torches fly from the screen centre into the bar icon, then the bar runs
func _playTokenFlyInAnim() -> void:
	var amount := _getPendingToken()
	var desNode := getNodeClaimGift(ItemConstants.ITEM_ID.EVENT_35_TOKEN)
	if amount <= 0 or not is_instance_valid(desNode):
		_playTokenEarnedAnim()
		return
	GameUtils.collectItem(ItemConstants.ITEM_ID.EVENT_35_TOKEN, amount, GameUtils.getWinSize(self) * 0.5, desNode, self, 0,
		_playTokenEarnedAnim)


func _getDisplayToken() -> float:
	return max(0.0, Event35Manager.getInstance().getData().getToken() - _getPendingToken())


## (the layout has no current token text: _txtCurrentToken / _txtCurrentToken_Final are not there)
func _syncTokenText(_token: float = -1) -> void:
	pass


func _syncNPCPosition() -> void:
	if not _imgNPC or _isPlayingResolve:
		return
	_moveNPCToParent(_scrollView)
	var lastClaimed = null
	for w in _milestones:
		var info: Event35Data.MilestoneInfo = w.getInfo()
		if info and info.isClaimed():
			lastClaimed = w
	# the flag only where the NPC really stands (none before the first claim)
	for w in _milestones:
		w.setFlagVisible(w == lastClaimed)
	_syncHereIndex(lastClaimed)
	var target = null
	var landedPedestalIdx := -1
	if lastClaimed:
		landedPedestalIdx = max(0, lastClaimed.getInfo().getLandedChestIndex())
		target = _getNPCTargetPosition(lastClaimed, landedPedestalIdx)
	elif not _milestones.is_empty():
		target = _getNPCTargetPosition(_milestones[0], 0)
		if target != null:
			# under milestone 1, on the grass (Cocos y in the inner container -> Godot)
			var y: float = max(NPC_FRESH_VISIBLE_Y, _firstBottom() - NPC_FRESH_GAP)
			target.y = _inner.size.y - y
	if target != null:
		_imgNPC.position = target
	if lastClaimed:
		_moveNPCBehindChest(lastClaimed, landedPedestalIdx)
	else:
		_syncNPCGlow(null, -1)
	_playNPCAnimation(NPC_ANIM_IDLE, true)


## the pedestal (or the jackpot's rewards panel) anchor raised by the landing offset, Godot position in the NPC's
## parent
func _getNPCTargetPosition(widget, pedestalIdx: int):
	if not widget or not _imgNPC or not _imgNPC.get_parent():
		return null
	var targetNode: CanvasItem = widget
	if widget.has_method("getPedestal"):
		targetNode = widget.getPedestal(pedestalIdx)
	elif widget.hasUi("_panelRewards"):
		targetNode = widget.ui("_panelRewards")
	var parent := _imgNPC.get_parent() as CanvasItem
	var target := parent.get_global_transform().affine_inverse() * _anchorGlobal(targetNode)
	target.y -= NPC_LANDING_OFFSET_Y
	return target


func _getTokenImgTag() -> String:
	return "<img src=#" + Event35Data.getTokenIcon() + " scale=0.45>"


## "Giới hạn nhận {icon} từ bắn cá hôm nay: {1}/{2}"
func _syncLimitToken(current: int, maxValue: int) -> void:
	_setRich(_txtLimitToken, Localization.text("txt_event35_daily_limit").replace("{icon}", _getTokenImgTag())
		.replace("{1}", str(current)).replace("{2}", str(maxValue)))


## "Bắn %s Viên Đạn sẽ nhận được 1{icon}"
func _syncTokenPerFire() -> void:
	var perToken := Event35Manager.getInstance().getData().getGoldPerToken()
	var s := Localization.text("txt_event35_fire_earn_token").replace("%s", MeowUtils.formatNumber(perToken, 13, true))
	_setRich(_txtTokenPerFire, s.replace("{icon}", _getTokenImgTag()))


static func _setRich(n: Node, t: String) -> void:
	if n is Label:
		(n as Label).text = t
	elif n and n.has_method("setString"):
		n.setString(t)


func _getWidgetById(milestoneId: int):
	for w in _milestones:
		if w and w.getMilestoneId() == milestoneId:
			return w
	if _finalMilestone and _finalMilestone.getMilestoneId() == milestoneId:
		return _finalMilestone
	return null


func getMilestoneWidgetById(id: int):
	return _getWidgetById(id)


# ──────────────────────── scrolling ────────────────────────

func _jumpToTop(time: float) -> void:
	_scrollList.scroll_to(0, time)


func _jumpToBottom() -> void:
	_scrollList.scroll_to_bottom()


func scrollToCurrentMilestone(time: float = 0.3) -> void:
	var current := Event35Manager.getInstance().getData().getCurrentMilestone()
	if not current:
		_jumpToBottom()
		return
	scrollToMilestone(current.getID(), time)


func scrollToMilestone(milestoneId: int, time: float = 0.3) -> void:
	var widget = _getWidgetById(milestoneId)
	if not widget:
		_jumpToBottom()
		return
	if widget == _finalMilestone:
		_jumpToTop(time)
		return
	_scrollToInnerY(EventUiUtils.getPos(widget).y, time)


## targetY (Cocos, inner container) in the middle of the view
func _scrollToInnerY(targetY: float, time: float) -> void:
	var contentH := _inner.size.y
	var viewH := _scrollView.size.y
	var rng := contentH - viewH
	if rng <= 0:
		return
	var percent := 1 - targetY / rng
	var middleOffset := (viewH * 0.5) / rng
	percent = clampf(percent + middleOffset, 0, 1)
	_scrollList.scroll_to(percent * rng, time)


## the NPC (last claimed milestone) and the next milestone together in the view (fresh: under M1 and M1)
func scrollToNPCContext(time: float = 0.3, resolvedMilestoneId: int = -1) -> void:
	if _milestones.is_empty() or not _imgNPC:
		return
	_beginHomeScroll(time)
	var resolvedIndex := -1
	if resolvedMilestoneId >= 0:
		for i in _milestones.size():
			if _milestones[i].getMilestoneId() == resolvedMilestoneId:
				resolvedIndex = i
				break
	else:
		for j in range(_milestones.size() - 1, -1, -1):
			var info: Event35Data.MilestoneInfo = _milestones[j].getInfo()
			if info and info.isClaimed():
				resolvedIndex = j
				break
	var nextWidget = _milestones[0]
	if resolvedIndex >= 0:
		nextWidget = _milestones[resolvedIndex + 1] if resolvedIndex + 1 < _milestones.size() else _finalMilestone
	if nextWidget == _finalMilestone:
		_jumpToTop(time)
		return
	var npcInnerY := _getNPCInnerY()
	if is_nan(npcInnerY):
		_jumpToTop(time)
		return
	var targetY := (npcInnerY + EventUiUtils.getPos(nextWidget).y) * 0.5 if nextWidget else npcInnerY
	_scrollToInnerY(targetY, time)


## the "here" panel hides while the auto scroll runs, then shows if the NPC is out of the view
func _beginHomeScroll(time: float) -> void:
	_autoScrolling = true
	_panelHere.visible = false
	_homeTimer += 1
	var gen := _homeTimer
	get_tree().create_timer(max(time, 0.0) + 0.1).timeout.connect(func():
		if is_instance_valid(self) and gen == _homeTimer:
			_autoScrolling = false
			_syncPanelHere())


## the "here" panel shows the index of the milestone the NPC stands on (the first one before any claim)
func _syncHereIndex(widget) -> void:
	var w = widget if widget else (_milestones[0] if not _milestones.is_empty() else null)
	if not w:
		return
	_txtIndex.text = Localization.text("txt_event35_milestone_index").replace("%s", str(w.getIndex() + 1))


func _syncPanelHere() -> void:
	if _autoScrolling or not _imgNPC:
		_panelHere.visible = false
		return
	_panelHere.visible = not _isHerePositionVisible()


func _isHerePositionVisible() -> bool:
	var r := _scrollView.get_global_rect()
	var y := _imgNPC.get_global_transform().origin.y
	return y >= r.position.y and y <= r.end.y


func _onPanelHereClicked() -> void:
	scrollToNPCContext(0.3)


func updateMilestonesState(ids: Array) -> void:
	for id in ids:
		var w = _getWidgetById(id)
		if w:
			w._refresh()


func resetNPC() -> void:
	_resolveQueue.clear()
	_pendingRewards.clear()
	_isPlayingResolve = false
	_isWaitingReward = false
	_isMultiStepResolve = false
	_isSkipping = false
	_currentResolveStep = null
	_currentResolveStepSettled = false
	_activeScatterWidget = null
	_activeQuantityWidget = null
	_revealingWidget = null
	_stopNPC()
	_syncNPCPosition()
	_syncActionControls()


# ──────────────────────── earn token effect ────────────────────────

## where the bought torches fly (InboxRewardLayer delegate): the torch icon of the bar
func getNodeClaimGift(itemId: int) -> Control:
	if itemId != ItemConstants.ITEM_ID.EVENT_35_TOKEN:
		return null
	return _progress.getTokenIconNode()


func onEventTokenCollectedStart() -> void:
	pass


func onEventTokenCollected() -> void:
	_playTokenEarnedAnim()


## the bar runs from the old torches to the real ones, then the pending part is cleared
func _playTokenEarnedAnim() -> void:
	if not is_instance_valid(self):
		return
	var manager := Event35Manager.getInstance()
	var pending := _getPendingToken()
	if pending <= 0:
		syncData()
		return
	var data := manager.getData()
	var toToken := data.getToken()
	var fromToken: float = max(0.0, toToken - pending)
	manager.setTokenFromFreemode(0)
	_isPlayingTokenAnim = true
	_progress.playProgressFrom(data, fromToken, toToken, func():
		_isPlayingTokenAnim = false
		_onUpdateToken())


# ──────────────────────── buttons ────────────────────────

func _onBtnCloseClicked() -> void:
	if isResolvingFlow():
		return
	Event35Manager.logAction("Event35Exit")
	queue_free()


func _onBtnHelpClicked() -> void:
	if isResolvingFlow():
		return
	Event35Manager.logAction("Event35Help")
	_showTutorial()


func _onMilestoneClicked(widget) -> void:
	var info: Event35Data.MilestoneInfo = widget.getInfo() if widget else null
	if not info or info.isResolved() or info.isRequesting() or info.isRevealing() or isResolvingFlow():
		return
	var manager := Event35Manager.getInstance()
	if manager.getNetwork().hasPendingRequest():
		return
	var data := manager.getData()
	if info.getAccumulateToken() > data.getToken():
		_promptNotEnoughToken(info)
		return
	var current := data.getCurrentMilestone()
	if not current or not current.canJump():
		return
	manager.requestJump(current.getID())
	_syncActionControls()


func _onBtnPlayClicked() -> void:
	if isResolvingFlow():
		return
	var manager := Event35Manager.getInstance()
	var current := manager.getData().getCurrentMilestone()
	if not current:
		return
	if not current.canJump():
		_promptNotEnoughToken(current)
		return
	manager.requestJump(current.getID())
	_syncActionControls()


## the milestone the bar shows (not the first unclaimed one)
func _onNextMilestoneClicked() -> void:
	var milestone := Event35Manager.getInstance().getData().getProgressMilestone()
	if milestone:
		_promptNotEnoughToken(milestone)


## not enough torches: shoot fish (if today's free torches are left) or buy more
func _promptNotEnoughToken(current: Event35Data.MilestoneInfo) -> void:
	# the torches come with the piggy packs: "buy more" opens the piggy bank on the suggested pack (fresh shop info
	# first; the suggested pack wins over the voucher one), the gold shop when the piggy bank is off
	var openShop := func():
		if Event15Data.getInstance().isAvailable():
			var packId := _suggestPiggyPackId(current)
			ShopModule.getInstance().cmdSendShopInfo(ShopConstant.SHOP_TYPE.SHOP_FISHY_BANK, func():
				Event15Manager.getInstance().showPopup(Callable(), 0, packId, null, true))
			return
		ShopModule.getInstance().openShop(ShopConstant.SHOP_TYPE.SHOP_GOLD)
	var shootFish := func():
		var eventPopup = Event35Manager.getInstance().getPopup()
		if is_instance_valid(eventPopup):
			eventPopup.queue_free()
		if not RoomScene.instance and RoomModule.getInstance().has_method("checkAndJoinRoom"):
			RoomModule.getInstance().call("checkAndJoinRoom")
	var parent := PopupManager.getParentForPopup()
	if parent == null:
		return
	var data := Event35Manager.getInstance().getData()
	var missing := _missingToken(current)
	var tokenName := Localization.text("txt_event35_token_name_0")
	var tokenIcon := "<img src=#" + Event35Data.getTokenIcon() + " scale=0.4>"
	var message := Localization.text("txt_event35_not_enough_token").replace("{1}", MeowUtils.formatNumber(missing, 13, true)) \
		.replace("{2}", tokenName + " " + tokenIcon)
	var popup := Event35Popups.InformPopup.new()
	popup.setMessage(message)
	var canShootFish := data.hasTokenFreeToClaim()
	popup.setLayoutLeftVisible(canShootFish)
	popup.setLayoutRightVisible(true)
	if canShootFish:
		popup.setTextLeft(Localization.text("TXT_SHOOT_FISH"))
		popup.setLeftFunc(shootFish)
	popup.setTextRight(Localization.text("TXT_BUY_MORE"))
	popup.setRightFunc(openShop)
	popup.setBtnCloseVisible(true)
	parent.add_child(popup)
	popup.show_popup()


## the cheapest piggy pack whose torches (price / unit price x the channel token rate) cover the missing ones, else
## the biggest pack; -1 when none
func _suggestPiggyPackId(milestone: Event35Data.MilestoneInfo) -> int:
	var packs := Event15Data.getInstance().getPacks()
	if packs.is_empty():
		return -1
	var unitPrice := float(Event35Manager.getInstance().getData().getUnitPrice())
	var missing := _missingToken(milestone)
	if unitPrice <= 0 or missing <= 0:
		return -1
	var rate := _piggyTokenRate()
	var cheapestEnough = null
	var cheapestPrice := 0.0
	var biggest = null
	var biggestPrice := 0.0
	for pack in packs:
		if not pack:
			continue
		var price := float(pack.price)
		if price <= 0:
			continue
		if biggest == null or price > biggestPrice:
			biggest = pack
			biggestPrice = price
		if floorf(floorf(price / unitPrice) * rate) < missing:
			continue
		if cheapestEnough == null or price < cheapestPrice:
			cheapestEnough = pack
			cheapestPrice = price
	var chosen = cheapestEnough if cheapestEnough != null else biggest
	return int(chosen.id) if chosen != null else -1


## the token rate of the piggy bank's pay channel (as Event15Popup._syncTokens shows the torches of each pack)
func _piggyTokenRate() -> float:
	var rate := ShopModuleData.getInstance().getTokenRate(Event15Manager.getInstance().getCurrentPayChannel())
	return rate if rate > 0 else 1.0


func _missingToken(milestone: Event35Data.MilestoneInfo) -> float:
	if not milestone:
		return 0.0
	return max(0.0, milestone.getAccumulateToken() - Event35Manager.getInstance().getData().getToken())


# ──────────────────────── listeners ────────────────────────

func _onUpdateToken() -> void:
	if _isPlayingTokenAnim:
		return
	if not _hasCapturedTokenGain:
		_captureTokenGainSinceLastSeen()
		_schedulePendingTokenAnim()
	var evtData := Event35Manager.getInstance().getData()
	_syncProgress(evtData)
	_syncTokenText()
	_syncLimitToken(evtData.getCurrentTokenFree(), evtData.getMaxTokenFree())
	for w in _milestones:
		w._refresh()
	_finalMilestone._refresh()
	_syncActionControls()
	_markTokenSeen()


## the server's batch: every resolved milestone plays in turn
func _onClaimResolved(resolvedList) -> void:
	if resolvedList == null:
		return
	if not resolvedList is Array:
		resolvedList = [resolvedList]
	if resolvedList.is_empty():
		return
	var data := Event35Manager.getInstance().getData()
	for result in resolvedList:
		_resolveQueue.append(result)
		var milestone := data.getMilestoneById(result["milestoneId"])
		if milestone:
			var resolvedRewards := milestone.getResolvedRewards()
			_pendingRewards.append_array(resolvedRewards)
			if result["milestoneId"] == _finalMilestone.getMilestoneId():
				_finalBlindBoxIds = _getAutoOpenBlindBoxIds(resolvedRewards)
				_waitingForFinalBlindBox = not _finalBlindBoxIds.is_empty()
				_isBlindBoxOpening = false
				_isCycleResetPopupPending = false
				_isCycleResetPopupShown = false
	if _resolveQueue.size() > 1:
		_isMultiStepResolve = true
	if not _isPlayingResolve:
		_playNextResolvedStep()


func _playNextResolvedStep() -> void:
	if _resolveQueue.is_empty():
		_finishResolvedSequence()
		return
	_isPlayingResolve = true
	_syncActionControls()
	_btnClose.disabled = true
	_btnHelp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scrollList.scroll_enabled = false
	var result: Dictionary = _resolveQueue.pop_front()
	_currentResolveStep = result
	_currentResolveStepSettled = false
	_resolveStepToken += 1
	var stepToken := _resolveStepToken
	var widget = _getWidgetById(result["milestoneId"])
	if not widget or not _imgNPC:
		_currentResolveStep = null
		_playNextResolvedStep()
		return
	_moveNPCToParent(_imgPopup if widget == _finalMilestone else _scrollView)
	var pedestalIdx: int = max(0, int(result.get("landedChestIndex", result.get("pedestalIdx", 0))))
	var info: Event35Data.MilestoneInfo = widget.getInfo()
	var pedestals: Array = info.getPedestals() if info else []
	pedestalIdx = mini(pedestalIdx, max(0, pedestals.size() - 1))
	var target = _getNPCTargetPosition(widget, pedestalIdx)
	if target == null:
		_currentResolveStep = null
		_playNextResolvedStep()
		return
	# skipping: straight to the target, chest open, next step (no jump / reveal / scroll wait)
	if _isSkipping:
		_stopNPC()
		_imgNPC.position = target
		_settleStepAtTarget(widget, pedestalIdx)
		_activeScatterWidget = null
		_currentResolveStep = null
		_currentResolveStepSettled = false
		scrollToNPCContext(0, result["milestoneId"])
		_playNextResolvedStep()
		return
	var start := _imgNPC.position
	# apex: 2/3 of the way, 95 px over the higher end (Godot y down)
	var apex := Vector2(start.x + (target.x - start.x) * NPC_JUMP_APEX_X_RATIO, min(start.y, target.y) - NPC_JUMP_HEIGHT)
	_playNPCJumpAnimation()
	_stopNPC()
	_npcTween = _imgNPC.create_tween()
	_npcTween.tween_interval(NPC_JUMP_START_TIME)
	_npcTween.tween_property(_imgNPC, "position", apex, NPC_JUMP_RISE_DURATION).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_npcTween.tween_property(_imgNPC, "position", target, NPC_JUMP_FALL_DURATION).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	_npcTween.tween_callback(func():
		_settleStepAtTarget(widget, pedestalIdx, _onStepScatterReady.bind(result, stepToken)))


## the chest is open and the gifts burst: scroll, then the buff flies to the next milestone
func _onStepScatterReady(result: Dictionary, stepToken: int) -> void:
	if _isSkipping or not _imgNPC or stepToken != _resolveStepToken:
		return
	scrollToNPCContext(SCROLL_DURATION, result["milestoneId"])
	get_tree().create_timer(SCROLL_DURATION).timeout.connect(func():
		if not is_instance_valid(self) or stepToken != _resolveStepToken:
			return
		var granted = result.get("grantedBuff")
		if granted and granted.get("type", 0):
			_playBuffFly(result, stepToken)
		else:
			_finishCurrentScatter(stepToken))


## the NPC behind the chest, the chest opens, the milestone is resolved (jump and skip alike)
func _settleStepAtTarget(widget, pedestalIdx: int, onRevealed: Callable = Callable()) -> void:
	_moveNPCBehindChest(widget, pedestalIdx)
	if widget.getMilestoneId() == _buffTipMilestoneId:
		_syncBuffTip(null)
	if widget.has_method("setBuffFxActive"):
		widget.setBuffFxActive(false)
	_currentResolveStepSettled = true
	_activeScatterWidget = widget
	_revealingWidget = widget
	widget.playReveal(pedestalIdx, {"instant": _isSkipping, "onScatterReady": onRevealed})
	if widget.getInfo():
		widget.getInfo().setState(Event35Data.STATE.RESOLVED)


## skip: the remaining steps settle at once, then the reward popup
func _onBtnSkipClicked() -> void:
	if not _isPlayingResolve or _isSkipping:
		return
	_isSkipping = true
	_resolveStepToken += 1
	_stopNPC()
	if _revealingWidget and _revealingWidget.has_method("finishChestFx"):
		_revealingWidget.finishChestFx()
	if is_instance_valid(_buffFlyIcon):
		_buffFlyIcon.queue_free()
	_buffFlyIcon = null
	if _activeQuantityWidget:
		_activeQuantityWidget.finishRewardBoostUpdate(true)
	if _activeScatterWidget:
		_activeScatterWidget.cancelGiftScatter()
	_activeQuantityWidget = null
	_activeScatterWidget = null
	# only the step still jumping goes back (an opened chest is not settled twice)
	if _currentResolveStep != null and not _currentResolveStepSettled:
		_resolveQueue.push_front(_currentResolveStep)
	_currentResolveStep = null
	_currentResolveStepSettled = false
	_syncActionControls()
	_playNextResolvedStep()


## the buff badge pops out of the landed pedestal and jumps onto the next milestone (squash on impact)
func _playBuffFly(result: Dictionary, stepToken: int) -> void:
	var buff = result.get("grantedBuff")
	var percent := _getGrantedBuffValue(buff)
	var targetId := int(buff.get("targetMilestoneId", buff.get("appliesToMilestoneId", 0))) if buff else 0
	var targetWidget = _getWidgetById(targetId)
	if not _imgNPC or percent <= 0 or not targetWidget:
		_applyStagedGrantedBuff(targetWidget, targetId, percent, stepToken)
		return
	var itemId := Event35Widgets.BuffBadgeWidget.getItemIdByPercent(percent)
	if not itemId:
		_applyStagedGrantedBuff(targetWidget, targetId, percent, stepToken)
		return
	var effect := Event35Widgets.BuffBadgeWidget.create()
	effect.setGift(Event35Data.ChestInfo.createGift({"itemId": itemId, "amount": 1}))
	effect.setTipEnabled(false)
	effect.setTouchEnabled(false)
	var sourceWidget = _getWidgetById(result["milestoneId"])
	var pedestal = sourceWidget.getPedestal(max(0, int(result.get("landedChestIndex", 0)))) \
		if sourceWidget and sourceWidget.has_method("getPedestal") else null
	var sourceBuff = pedestal.getBuffWidget() if pedestal else null
	var sourceNode: CanvasItem = sourceBuff._imgBuffBadge if sourceBuff else _imgNPC
	var targetNode: CanvasItem = targetWidget.get("_nodeSpineBuff") if targetWidget.get("_nodeSpineBuff") else targetWidget
	var startPos := _layout.get_global_transform().affine_inverse() * _anchorGlobal(sourceNode)
	var endPos := _layout.get_global_transform().affine_inverse() * _anchorGlobal(targetNode)
	effect.position = startPos
	effect.scale = Vector2.ONE * BUFF_FLY_START_SCALE
	_layout.add_child(effect)
	EventUiUtils.setLocalZOrder(effect, 50)
	_buffFlyIcon = effect
	var t := effect.create_tween()
	t.tween_property(effect, "scale", Vector2.ONE * BUFF_POP_SCALE, BUFF_POP_DURATION).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_method(func(k: float):
		effect.position = startPos.lerp(endPos, k) + Vector2(0, -BUFF_FLY_ARC_HEIGHT * 4 * k * (1 - k)),
		0.0, 1.0, BUFF_FLY_DURATION).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	t.parallel().tween_property(effect, "scale", Vector2.ONE * BUFF_FLY_END_SCALE, BUFF_FLY_DURATION)
	t.tween_property(effect, "scale", Vector2(BUFF_IMPACT_SCALE_X, BUFF_IMPACT_SCALE_Y), BUFF_IMPACT_SQUASH_DURATION) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	t.tween_property(effect, "scale", Vector2.ONE * BUFF_IMPACT_END_SCALE, BUFF_IMPACT_BOUNCE_DURATION) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_callback(func():
		if stepToken != _resolveStepToken:
			return
		_buffFlyIcon = null
		effect.queue_free()
		_applyStagedGrantedBuff(targetWidget, targetId, percent, stepToken))


## the anchor point (pivot) of a node, global
static func _anchorGlobal(n: CanvasItem) -> Vector2:
	var local := (n as Control).pivot_offset if n is Control else Vector2.ZERO
	return n.get_global_transform() * local


func _getGrantedBuffValue(buff) -> float:
	if not buff:
		return 0.0
	var value := float(buff.get("value", 0))
	if value > 0:
		return value
	match int(buff.get("type", 0)):
		Event35Data.BUFF_TYPE.GoldBonus25: return 25.0
		Event35Data.BUFF_TYPE.GoldBonus50: return 50.0
		Event35Data.BUFF_TYPE.GoldBonus100: return 100.0
	return 0.0


## exactly one staged buff (not the future ones of the batch): badge, glow, gift amounts count up
func _applyStagedGrantedBuff(targetWidget, _targetId: int, percent: float, stepToken: int) -> void:
	if stepToken != _resolveStepToken:
		return
	if not targetWidget or percent <= 0:
		_finishCurrentScatter(stepToken)
		return
	var imgBuff = targetWidget.get("_imgBuff")
	if imgBuff:
		imgBuff.visible = true
	var txtBuff = targetWidget.get("_txtBuff")
	if txtBuff:
		txtBuff.text = "x" + Event35Data.buffMultiplierText(percent)
	if targetWidget.has_method("setBuffFxActive"):
		targetWidget.setBuffFxActive(true, true)
	_activeQuantityWidget = targetWidget
	targetWidget.playRewardBoostUpdate(percent, func():
		if stepToken != _resolveStepToken:
			return
		_activeQuantityWidget = null
		_finishCurrentScatter(stepToken))


func _finishCurrentScatter(stepToken: int) -> void:
	if stepToken != _resolveStepToken:
		return
	var widget = _activeScatterWidget
	var next := func():
		if stepToken != _resolveStepToken:
			return
		_activeScatterWidget = null
		_currentResolveStep = null
		_currentResolveStepSettled = false
		_playNextResolvedStep()
	if widget:
		widget.finishGiftScatter(false, next)
	else:
		next.call()


func _finishResolvedSequence() -> void:
	var rewards := _pendingRewards.duplicate()
	_pendingRewards.clear()
	_isPlayingResolve = false
	_isWaitingReward = not rewards.is_empty()
	_isMultiStepResolve = false
	_isSkipping = false
	_currentResolveStep = null
	_revealingWidget = null
	_playNPCAnimation(NPC_ANIM_IDLE, true)
	_syncBuffActive()
	_syncActionControls()
	_btnClose.disabled = false
	_btnHelp.mouse_filter = Control.MOUSE_FILTER_STOP
	_scrollList.scroll_enabled = true
	if not rewards.is_empty():
		Event35Manager.getInstance().claimRewards(rewards, _onResolveFlowDone)
	else:
		_onResolveFlowDone()


func _onResolveFlowDone() -> void:
	_isWaitingReward = false
	_restoreNPCContextOnHydrate = true
	Event35Manager.getInstance().getNetwork().flushDeferredState()
	if is_instance_valid(self) and is_inside_tree():
		_syncActionControls()


## leaving mid-flow: the rewards are still claimed, the deferred state flushed
func _settleResolveOnExit() -> void:
	if not _isPlayingResolve:
		return
	_resolveStepToken += 1
	_isPlayingResolve = false
	_isMultiStepResolve = false
	_isSkipping = false
	_currentResolveStep = null
	_currentResolveStepSettled = false
	_revealingWidget = null
	_stopNPC()
	if is_instance_valid(_buffFlyIcon):
		_buffFlyIcon.queue_free()
	_buffFlyIcon = null
	if _activeQuantityWidget:
		_activeQuantityWidget.finishRewardBoostUpdate(true)
	if _activeScatterWidget:
		_activeScatterWidget.cancelGiftScatter()
	_activeQuantityWidget = null
	_activeScatterWidget = null
	var rewards := _pendingRewards.duplicate()
	_pendingRewards.clear()
	_resolveQueue.clear()
	var network := Event35Manager.getInstance().getNetwork()
	if not rewards.is_empty():
		Event35Manager.getInstance().claimRewards(rewards, network.flushDeferredState)
	else:
		network.flushDeferredState()


func isResolvingFlow() -> bool:
	return _isPlayingResolve or _isWaitingReward


func _onContentHydrated() -> void:
	var network := Event35Manager.getInstance().getNetwork()
	if not isResolvingFlow() and not _isPlayingTokenAnim and not network.hasPendingRequest():
		var restoreNPCContext := _restoreNPCContextOnHydrate
		_restoreNPCContextOnHydrate = false
		syncData()
		if restoreNPCContext:
			scrollToNPCContext(0)


func _onCycleReset() -> void:
	syncData()
	get_tree().create_timer(0.05).timeout.connect(func():
		if is_instance_valid(self):
			scrollToNPCContext(0))
	if _waitingForFinalBlindBox or _isBlindBoxOpening:
		_isCycleResetPopupPending = true
		return
	_showCycleResetPopup()


## the gun / wings blind boxes of the jackpot open by themselves: the reset popup waits for them
func _getAutoOpenBlindBoxIds(rewards: Array) -> Array:
	var items := ItemsManager.getInstance()
	var ids := []
	for r in rewards:
		if not r:
			continue
		var id: int = r.getID()
		if items.checkItemGroup(id, ItemConstants.GROUP.BLIND_BOX) \
				and (items.checkItemCategory(id, ItemConstants.CATEGORY.BB_GUN) or items.checkItemCategory(id, ItemConstants.CATEGORY.BB_WINGS)) \
				and not ids.has(id):
			ids.append(id)
	return ids


static func _getBlindBoxEventId(data) -> int:
	return int(data.get("boxId", 0)) if data is Dictionary else 0


func _onBlindBoxOpening(data) -> void:
	var boxId := _getBlindBoxEventId(data)
	if _waitingForFinalBlindBox and _finalBlindBoxIds.has(boxId):
		_isBlindBoxOpening = true


func _onBlindBoxOpened(data) -> void:
	if not _waitingForFinalBlindBox and not _isBlindBoxOpening:
		return
	var boxId := _getBlindBoxEventId(data)
	if not _finalBlindBoxIds.has(boxId):
		return
	_finalBlindBoxIds.erase(boxId)
	if not _finalBlindBoxIds.is_empty():
		return
	_waitingForFinalBlindBox = false
	_isBlindBoxOpening = false
	if _isCycleResetPopupPending:
		_showCycleResetPopup()


func _showCycleResetPopup() -> void:
	if _isCycleResetPopupShown:
		return
	_isCycleResetPopupPending = false
	_isCycleResetPopupShown = true
	Event35Manager.getInstance().showPopupReset()


## a buff granted without the fly (not during the flow): the target glow plays "init"
func _onBuffApplied(buff) -> void:
	if isResolvingFlow() or Event35Manager.getInstance().getNetwork().hasPendingRequest():
		return
	if buff is Event35Data.BuffInfo:
		_buffFxInitMilestoneId = buff.getTargetMilestoneId()
	_syncBuffActive()
	for w in _milestones:
		w._refresh()


## ItemHintDelegate.showItemHintAtNode
func showItemHintAtNode(itemId: int, autoHide: float, node: CanvasItem, offsetY: float = 0) -> void:
	_hintDelegate.showItemHintAtNode(itemId, autoHide, node, offsetY)
