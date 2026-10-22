## EndlessBossTutLayer — ported from src/game/endless-boss/view/tutorial/EndlessBossTutLayer.js
## (+ EndlessBossTutManager.createDialogs) The tutorial over everything: the dialogs of a stage played one after the
## other (placed at their "stage_<stage>_<step>" marks), tap anywhere = ENDLESS_BOSS_TAP, skip shown while a step
## waits for the player; at the end of a stage: the next stage or back to the play.
## (EndlessBossIntroTut is not used: addIntroLayer is commented out in the JS)
class_name EndlessBossTutLayer
extends PopupBehavior

const TS := EndlessBossData.TutorialStage
const TSTEP := EndlessBossData.TutorialStep

var _curStageID: int = TS.UNKOWN
var _curStepID: int = TSTEP.STEP_1
var _dialogs: Array = []
## mark name -> position (layout local)
var _mapPos := {}


static func showLayer() -> EndlessBossTutLayer:
	var p := EndlessBossTutLayer.new()
	p.syncAllChild(Ccs.EndlessBossTutLayer)
	p.setIgnoreAction(true)
	(p.ui("_panelSkip") as Control).visible = false
	p._initPopup(200)
	p.z_index = 20
	var popup: Control = p.ui("_layoutPopup")
	popup.mouse_filter = Control.MOUSE_FILTER_STOP
	popup.gui_input.connect(func(e: InputEvent):
		var released: bool = (e is InputEventMouseButton and (e as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT \
			and not e.pressed) or (e is InputEventScreenTouch and not e.pressed)
		if released:
			p._onTap())
	GameUtils.initPressableWidget(p.ui("_panelSkip"), p.skip)
	for n in (p.ui("_layoutPositionDialog") as Node).get_children():
		if n is Control:
			p._mapPos[String(n.name)] = n
	PopupManager.showLayer(p, "tutorial_layer", null)
	return p


## the mark's anchor in _layoutPopup
func getPositionDialog(key: String):
	var n: Control = _mapPos.get(key)
	if not is_instance_valid(n):
		return null
	var popup: Control = ui("_layoutPopup")
	return popup.get_global_transform().affine_inverse() * (n.get_global_transform() * n.pivot_offset)


func setVisibleSkip(v: bool) -> void:
	(ui("_panelSkip") as Control).visible = v


func skip() -> void:
	EndlessBossManager.getInstance().skip(_curStageID)


## the PopupBehavior close (back key, a tap outside) disabled: the tutorial ends only by finishStage() / skip(). Closed
## midway the layer would go with the highlighted node (e.g. the player at stage 5) and the game stays paused
func _onBtnCloseClicked() -> void:
	pass


func _onTap() -> void:
	EventBus.dispatchCustomEvent(CustomEvent.ENDLESS_BOSS_TAP, null)


## a step waits for the player
func _onDialogShow(_d) -> void:
	setVisibleSkip(true)


func addDialogs(dialogs: Array) -> void:
	var popup: Control = ui("_layoutPopup")
	for d in dialogs:
		if not d:
			continue
		d.visible = false
		_dialogs.append(d)
		popup.add_child(d)
		popup.move_child(d, popup.get_child_count() - 1)
		_placeDialog.call_deferred(d)
		d.setCallbackFinished(finishStep)
		d.setCallbackShow(_onDialogShow)
	# the skip button over the dialogs
	var skipPanel: Control = ui("_panelSkip")
	skipPanel.get_parent().move_child(skipPanel, skipPanel.get_parent().get_child_count() - 1)


## the marks have their places once the layer is laid out
func _placeDialog(d) -> void:
	if not is_instance_valid(d):
		return
	var pos = getPositionDialog(d.getStageKey())
	if pos != null:
		d.position = pos


func getDialog(stageID: int, stepID: int):
	for d in _dialogs:
		if d.isMe(stageID, stepID):
			return d
	return null


func addIntroLayer() -> void:
	pass


func startStage(stageID: int) -> void:
	_curStageID = stageID
	if not _dialogs.is_empty():
		_dialogs[0].startPlay()
	setVisibleSkip(false)


func finishStage(stageID: int) -> void:
	var manager := EndlessBossManager.getInstance()
	var cur := _curStageID
	manager.removeTutorialLayer()
	manager.finishStage(stageID)
	match cur:
		TS.INTRODUCTION:
			manager.playTutorial(TS.REWARDS_SKIN)
		TS.REWARDS_SKIN:
			manager.playTutorial(TS.PLAY_NOW_GUIDE)
		TS.MOVEMENT_GUIDE:
			manager.playTutorial(TS.BOSS_GUIDE)
		TS.BOSS_GUIDE, TS.POWER_UP, TS.END_GAME:
			var pl = manager.getPlayLayer()
			if pl:
				pl.onResumed()


func finishStep(stageID: int, stepID: int, _isSkip: bool) -> void:
	# hidden while the text runs; the next dialog shows it again when it waits
	setVisibleSkip(false)
	var nextId := stepID + 1
	var nextDialog = getDialog(stageID, nextId)
	if nextDialog:
		_curStepID = nextId
		if stageID == TS.UNLOCK and stepID == TSTEP.STEP_2:
			var menu = MiniGameManager.getInstance().getMenu()
			if menu:
				clearNodeHighLight()
				var d1 = getDialog(stageID, 1)
				if d1:
					d1.visible = false
				var btn = menu.getBtnMinigame(MiniGameConstants.MINIGAME_ID.ENDLESS_BOSS)
				if btn:
					nextDialog.flowNode(btn, true, Vector2(-50, -50))
					nextDialog.customPositionHand(0, 70)
		nextDialog.startPlay()
	else:
		finishStage(_curStageID)


func hideAllLastDialog() -> void:
	if _curStageID == TS.UNLOCK:
		for i in range(_curStepID, -1, -1):
			var d = getDialog(_curStageID, i)
			if d:
				d.visible = false


func clearNodeHighLight() -> void:
	for d in _dialogs:
		if is_instance_valid(d):
			d.clearNodeHighLight()


static func _dialog(stageID: int, stepID: int, messageKey: String, firstDelay: float, img: String, nameKey: String) -> EndlessBossDialog:
	var d := EndlessBossDialog.create(stageID, stepID)
	d.setMessage(Localization.text(messageKey))
	d.setFirstDelayTime(firstDelay)
	d.setCharacterInfo(img, Localization.text(nameKey))
	return d


static func _tapMessage(stageID: int, stepID: int) -> EndlessBossMessage:
	var m := EndlessBossMessage.create(stageID, stepID)
	m.setMessage(Localization.text("txt_tap_to_continue"))
	m.setFirstDelayTime(0.5)
	return m


static func _hand(stageID: int, stepID: int, node, addHand: bool, firstDelay: float = 0.5, vec2 = null) -> EndlessBossDialogHand:
	var h := EndlessBossDialogHand.create(stageID, stepID)
	h.setFirstDelayTime(firstDelay)
	if node:
		h.flowNode(node, addHand, vec2)
	return h


## EndlessBossTutManager.createDialogs
func createDialogs(manager, stageID: int, stepID: int, stageGifts: Dictionary) -> Array:
	var C := EndlessBossDialog
	var dialogs := []
	match stageID:
		TS.UNLOCK:
			dialogs.append(_dialog(stageID, TSTEP.STEP_1, "txt_endless_boss_stage_1", 0.5, C.IMG_CHARACTER, C.NAME_CHARACTER))
			var node = manager.getNodeNeedHighLightForStep(stageID, stepID)
			if node:
				var d2 := _hand(stageID, TSTEP.STEP_2, node, true, 0.5, Vector2(-50, -50))
				dialogs.append(d2)
			dialogs.append(_hand(stageID, 3, null, false, 0.03))
		TS.INTRODUCTION:
			var d1 := _dialog(stageID, TSTEP.STEP_1, "txt_endless_boss_stage_2_1", 0.15, C.IMG_BOSS, C.NAME_BOSS)
			d1.setAlign(C.ALIGN_RIGHT)
			return [d1, _dialog(stageID, TSTEP.STEP_2, "txt_endless_boss_stage_2_2", 1.5, C.IMG_CHARACTER, C.NAME_CHARACTER),
				_tapMessage(stageID, TSTEP.STEP_3)]
		TS.REWARDS_SKIN:
			var d1 := _dialog(stageID, TSTEP.STEP_1, "txt_endless_boss_stage_3_1", 0.5, C.IMG_CHARACTER, C.NAME_CHARACTER)
			var gifts = stageGifts.get(stageID)
			if not gifts:
				return []
			var d2 := EndlessBossDialogRewards.create(stageID, TSTEP.STEP_2)
			d2.setFirstDelayTime(0.5)
			d2.setRewards(gifts)
			return [d1, d2, _tapMessage(stageID, TSTEP.STEP_3)]
		TS.PLAY_NOW_GUIDE:
			var d1 := _dialog(stageID, TSTEP.STEP_1, "txt_endless_boss_stage_4_1", 0.5, C.IMG_CHARACTER, C.NAME_CHARACTER)
			var node = manager.getNodeNeedHighLightForStep(stageID, stepID)
			if node:
				return [d1, _hand(stageID, TSTEP.STEP_2, node, true)]
			return [d1]
		TS.MOVEMENT_GUIDE:
			var node = manager.getNodeNeedHighLightForStep(stageID, TSTEP.STEP_1)
			if node:
				dialogs.append(_hand(stageID, TSTEP.STEP_1, node, false))
			dialogs.append(_dialog(stageID, TSTEP.STEP_2, "txt_endless_boss_stage_5_2", 0.5, C.IMG_CHARACTER, C.NAME_CHARACTER))
			dialogs.append(_tapMessage(stageID, TSTEP.STEP_3))
		TS.BOSS_GUIDE:
			var node1 = manager.getNodeNeedHighLightForStep(stageID, TSTEP.STEP_1)
			if node1:
				dialogs.append(_hand(stageID, TSTEP.STEP_1, node1, false))
			var node2 = manager.getNodeNeedHighLightForStep(stageID, TSTEP.STEP_2)
			if node2:
				dialogs.append(_hand(stageID, TSTEP.STEP_2, node2, false))
			dialogs.append(_dialog(stageID, TSTEP.STEP_3, "txt_endless_boss_stage_6_3", 0.5, C.IMG_CHARACTER, C.NAME_CHARACTER))
			dialogs.append(_tapMessage(stageID, TSTEP.STEP_4))
		TS.POWER_UP:
			var node = manager.getNodeNeedHighLightForStep(stageID, TSTEP.STEP_1)
			if node:
				var d1 := _hand(stageID, TSTEP.STEP_1, node, false)
				# the orb waits at its mark
				var pos = getPositionDialog("stage_7_1_orb")
				if pos != null and node.has_method("setPosition"):
					var popup: Control = ui("_layoutPopup")
					var playLayer = manager.getPlayLayer()
					node.setPosition(playLayer.fromGlobal(popup.get_global_transform() * pos) if playLayer else EndlessBossEntity.fromView(pos))
				d1.setDelayTime(1.0)
				dialogs.append(d1)
			dialogs.append(_dialog(stageID, TSTEP.STEP_2, "txt_endless_boss_stage_7_2", 0.5, C.IMG_CHARACTER, C.NAME_CHARACTER))
			dialogs.append(_tapMessage(stageID, 3))
		TS.END_GAME:
			var node1 = manager.getNodeNeedHighLightForStep(stageID, TSTEP.STEP_1)
			if node1:
				dialogs.append(_hand(stageID, TSTEP.STEP_1, node1, false))
			var d2 := _dialog(stageID, TSTEP.STEP_2, "txt_endless_boss_stage_8_2", 0.5, C.IMG_BOSS, C.NAME_BOSS)
			d2.setAlign(C.ALIGN_RIGHT)
			dialogs.append(d2)
			var node3 = manager.getNodeNeedHighLightForStep(stageID, TSTEP.STEP_3)
			if node3:
				dialogs.append(_hand(stageID, TSTEP.STEP_3, node3, false))
			var d4 := _dialog(stageID, TSTEP.STEP_4, "txt_endless_boss_stage_8_4", 0.5, C.IMG_CHARACTER, C.NAME_CHARACTER)
			d4.setDelayTime(1.0)
			dialogs.append(d4)
			dialogs.append(_tapMessage(stageID, TSTEP.STEP_5))
	return dialogs
