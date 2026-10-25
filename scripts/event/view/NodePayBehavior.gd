## NodePayBehavior — ported from src/ui/NodePayBehavior.js: a carousel of buttons (_node inside _layout) with prev /
## next buttons; each step slides _node by one button width (ease sine in-out) and fades the buttons.
## Subclasses bind _layout / _node / _btnPrev / _btnNext, then override _getButtonWidth, _getPageTurnActionTime,
## _adjust, _onSwitchButton, _checkCanSwitchBtn. Buttons need getIndex() / getModeId() and a Cocos-origin position.
class_name NodePayBehavior
extends BaseNode

var _btns: Array = []
var _index := 0
var _btnWidth := 100.0
var _pageTurnActionTime := 0.3
var _layout: Control
var _node: Control
var _btnPrev: BaseButton
var _btnNext: BaseButton
var _moveTweens: Array[Tween] = []


func _bindNodePay() -> void:
	_layout = ui("_layout")
	_node = ui("_node")
	_btnPrev = ui("_btnPrev")
	_btnNext = ui("_btnNext")
	_btns = []
	_index = 0
	_btnWidth = _getButtonWidth()
	_pageTurnActionTime = _getPageTurnActionTime()


func _getButtonWidth() -> float: return 100
func _getPageTurnActionTime() -> float: return 0.3
func _adjust(_selected: int) -> void: pass
func _onSwitchButton() -> void: pass
func _checkCanSwitchBtn() -> bool: return true
func _onAutoSweep() -> void: pass


func onTouchEndEvent(sender: Control) -> void:
	if sender == _btnNext:
		_onBtnNextClicked()
	elif sender == _btnPrev:
		_onBtnPrevClicked()


func _clearBtns() -> void:
	for btn in _btns:
		if is_instance_valid(btn):
			btn.queue_free()
	_btns = []
	_stopMoves()
	EventUiUtils.setX(_node, _layout.size.x * 0.5)


func _onBtnNextClicked(isAuto: bool = false) -> void:
	if not _checkCanSwitchBtn():
		return
	_doActionFade(true)
	_index += 1
	_moveNodeBy(-_btnWidth)
	_updateBtnState()
	if isAuto:
		_onAutoSweep()


func _onBtnPrevClicked(isAuto: bool = false) -> void:
	if not _checkCanSwitchBtn():
		return
	_doActionFade(false)
	_index -= 1
	_moveNodeBy(_btnWidth)
	_updateBtnState()
	if isAuto:
		_onAutoSweep()


## runAction(sequence(moveBy(...).easing(easeSineInOut), callFunc(_onSwitchButton))): quick taps add up the moves
func _moveNodeBy(dx: float) -> void:
	var t := _node.create_tween()
	ActionUtils.tweenMoveBy(t, _node, Vector2(dx, 0), _pageTurnActionTime) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	t.tween_callback(_onSwitchButton)
	_moveTweens = _moveTweens.filter(func(m: Tween): return m.is_valid())
	_moveTweens.append(t)


## a relayout / selectIndex during a slide: the running moves would keep adding to the new position
func _stopMoves() -> void:
	for t in _moveTweens:
		if t.is_valid():
			t.kill()
	_moveTweens = []


func _updateBtnState() -> void:
	_btnPrev.disabled = not (_index > 0)
	_btnNext.disabled = not (_index < _btns.size() - 1)
	_btnPrev.visible = _btns.size() > 1
	_btnNext.visible = _btns.size() > 1


func selectIndex(index: int) -> void:
	index = clampi(index, 0, _btns.size() - 1)
	_index = index
	var btn = _btns[index] if index >= 0 and index < _btns.size() else null
	if not is_instance_valid(btn):  # no pay button (no pack): nothing selected
		_index = -1
		_updateBtnState()
		return
	_stopMoves()
	EventUiUtils.setX(_node, _layout.size.x * 0.5 - EventUiUtils.getPos(_btns[index]).x)
	_updateBtnState()


func _doActionFade(isNext: bool) -> void:
	var btn = _btns[_index] if _index >= 0 and _index < _btns.size() else null
	var ni := _index + 1 if isNext else _index - 1
	var newBtn = _btns[ni] if ni >= 0 and ni < _btns.size() else null
	if btn:
		btn.modulate.a = 1
		var t: Tween = btn.create_tween()
		t.tween_interval(_pageTurnActionTime * 0.2)
		t.tween_property(btn, "modulate:a", 0.0, _pageTurnActionTime * 0.8)
	if newBtn:
		newBtn.modulate.a = 0
		var t2: Tween = newBtn.create_tween()
		t2.tween_interval(_pageTurnActionTime * 0.2)
		t2.tween_property(newBtn, "modulate:a", 1.0, _pageTurnActionTime * 0.8)


func _doLayout(selectedChannel: int) -> void:
	EventUiUtils.layoutHorizontal(_btns, Vector2(0, 5), _btnWidth)
	_adjust(selectedChannel)


func getBtnByModeId(modeId: int):
	for btn in _btns:
		if btn and btn.getModeId() == modeId:
			return btn
	return null


func getCurrentModeId() -> int:
	var button = _btns[_index] if _index >= 0 and _index < _btns.size() else null
	return button.getModeId() if button else 0


func enableChangeMode(enable: bool) -> void:
	if not enable:
		_btnPrev.disabled = true
		_btnNext.disabled = true
	else:
		_updateBtnState()


## Event22NodeMode._adjust / Event30NodeMode._adjust: centre the selected mode
func _adjustToMode(currentMode: int) -> void:
	if _btns.is_empty():
		return
	var button = _btns[0]
	if currentMode:
		var b = getBtnByModeId(currentMode)
		if b:
			button = b
	_node.position.x += -EventUiUtils.getPos(button).x
	_index = button.getIndex()
