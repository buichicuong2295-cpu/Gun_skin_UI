## ScrollList feel with real input events (Input.parse_input_event, touch with the emulated mouse + plain mouse):
## a drag that starts on a button inside a row scrolls and doesn't click it, a drag from a row's background scrolls,
## a fling keeps going (inertia), a drag held still before the release stops there, a tap on a row's button clicks it.
## Cocos rows (IGNORE root / images / a frame over the button): a drag from any point scrolls, the button still clicks.
## Run: godot --path . res://tests/runner.tscn -- res://tests/scene/test_scroll_feel.gd
extends Node

var _fail := 0
var _presses := 0
var _list: ScrollList


func _check(name: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + name)
	if not ok:
		_fail += 1


func _win(p: Vector2) -> Vector2:
	return get_tree().root.get_final_transform() * p


func _touch(p: Vector2, pressed: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = 0
	e.pressed = pressed
	e.position = _win(p)
	Input.parse_input_event(e)
	Input.flush_buffered_events()


func _touchDrag(from: Vector2, to: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.index = 0
	e.position = _win(to)
	e.relative = _win(to) - _win(from)
	Input.parse_input_event(e)
	Input.flush_buffered_events()


func _mouse(p: Vector2, pressed: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = pressed
	e.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
	e.position = _win(p)
	e.global_position = e.position
	Input.parse_input_event(e)
	Input.flush_buffered_events()


func _mouseMove(from: Vector2, to: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.button_mask = MOUSE_BUTTON_MASK_LEFT
	e.position = _win(to)
	e.global_position = e.position
	e.relative = _win(to) - _win(from)
	Input.parse_input_event(e)
	Input.flush_buffered_events()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


## press at p, move by dy in `steps` frames, optionally hold still `hold` s, release
func _drag(p: Vector2, dy: float, steps: int, useTouch: bool, hold := 0.0) -> void:
	if useTouch:
		_touch(p, true)
	else:
		_mouse(p, true)
	await get_tree().process_frame
	var cur := p
	for i in steps:
		var nxt := p + Vector2(0, dy * (i + 1) / steps)
		if useTouch:
			_touchDrag(cur, nxt)
		else:
			_mouseMove(cur, nxt)
		cur = nxt
		await get_tree().process_frame
	if hold > 0.0:
		await get_tree().create_timer(hold).timeout
	if useTouch:
		_touch(cur, false)
	else:
		_mouse(cur, false)
	await get_tree().process_frame


func _settle() -> void:
	await get_tree().create_timer(1.5).timeout


func run() -> int:
	var host := Control.new()
	host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	await get_tree().process_frame
	get_tree().root.add_child(host)
	_list = ScrollList.new()
	_list.position = Vector2(40, 150)
	_list.size = Vector2(560, 800)
	host.add_child(_list)
	for i in 40:
		var row := Control.new()
		row.custom_minimum_size = Vector2(540, 120)
		row.size = row.custom_minimum_size
		var bg := ColorRect.new()
		bg.color = Color(0.2, 0.2, 0.3) if i % 2 else Color(0.3, 0.2, 0.2)
		bg.size = row.size
		row.add_child(bg)
		var b := Button.new()  # a row-sized button (shop / inventory / mail cells): most presses land on it
		b.text = "row %d" % i
		b.position = Vector2(140, 10)
		b.size = Vector2(390, 100)
		b.pressed.connect(func(): _presses += 1)
		row.add_child(b)
		_list.add_item(row)
	await _frames(3)
	var onButton := Vector2(40 + 300, 150 + 400)  # row 3's button
	var onBg := Vector2(40 + 60, 150 + 400)

	for useTouch in [true, false]:
		var tag := "touch" if useTouch else "mouse"
		# 1. drag from a button
		_list.scroll_to(0, 0)
		_presses = 0
		await _drag(onButton, -300, 15, useTouch, 0.3)
		var off: float = _list._scroll_offset
		_check("%s: a drag starting on a row's button scrolls (offset %.0f)" % [tag, off], off > 250)
		_check("%s: ... and doesn't click the button (presses %d)" % [tag, _presses], _presses == 0)
		await _settle()
		# 2. drag from the background, held still before the release: no inertia
		_list.scroll_to(0, 0)
		await _drag(onBg, -300, 15, useTouch, 0.3)
		var atRelease: float = _list._scroll_offset
		await _settle()
		_check("%s: a drag held still stops where released (%.0f -> %.0f)" % [tag, atRelease, _list._scroll_offset],
			absf(_list._scroll_offset - atRelease) < 5)
		# 3. fling from a button: keeps going
		_list.scroll_to(0, 0)
		_presses = 0
		await _drag(onButton, -200, 5, useTouch)
		atRelease = _list._scroll_offset
		await _settle()
		_check("%s: a fling keeps going (%.0f -> %.0f)" % [tag, atRelease, _list._scroll_offset],
			_list._scroll_offset > atRelease + 200)
		_check("%s: ... no click (presses %d)" % [tag, _presses], _presses == 0)
		# 4. tap a button: one click, no scroll
		_list.scroll_to(0, 0)
		_presses = 0
		await _drag(onButton, -3, 1, useTouch)
		await _frames(5)
		_check("%s: a tap on a button clicks it once (presses %d, offset %.0f)" % [tag, _presses, _list._scroll_offset],
			_presses == 1 and absf(_list._scroll_offset) < 5)
		await _settle()
		# 6. a PASS button (shop packs: the press reaches the list too, which drags it directly): no click after a drag
		for row in _list.get_items():
			for c in row.get_children():
				if c is Button:
					c.mouse_filter = Control.MOUSE_FILTER_PASS
		_list.scroll_to(0, 0)
		_presses = 0
		await _drag(onButton, -300, 15, useTouch)
		_check("%s: a drag from a PASS button scrolls (offset %.0f)" % [tag, _list._scroll_offset], _list._scroll_offset > 250)
		_check("%s: ... and doesn't click it (presses %d)" % [tag, _presses], _presses == 0)
		_list.scroll_to(0, 0)
		_presses = 0
		await _drag(onButton, -3, 1, useTouch)
		await _frames(5)
		_check("%s: a tap on a PASS button still clicks it (presses %d)" % [tag, _presses], _presses == 1)
		for row in _list.get_items():
			for c in row.get_children():
				if c is Button:
					c.mouse_filter = Control.MOUSE_FILTER_STOP
		await _settle()
		# 5. a popup over the list (its own button under the finger): the list stays
		var popup := Control.new()
		popup.position = Vector2(100, 300)
		popup.size = Vector2(440, 500)
		popup.mouse_filter = Control.MOUSE_FILTER_STOP
		var pb := Button.new()
		pb.size = popup.size
		popup.add_child(pb)
		host.add_child(popup)
		await _frames(2)
		_list.scroll_to(0, 0)
		await _drag(onButton, -300, 15, useTouch)
		_check("%s: a drag on a popup over the list doesn't scroll it (offset %.0f)" % [tag, _list._scroll_offset],
			absf(_list._scroll_offset) < 1)
		popup.queue_free()
		await _settle()
	_list.queue_free()
	await _checkCocosRows(host)
	host.queue_free()
	return _fail


## a Cocos row (the Event16 exchange row, the chat title grid): the root and its images are not touch enabled (IGNORE,
## left so by add_item), a full-row frame drawn over the button too. A drag from any point of the row or of the gap
## between rows reaches the list (ccui.ScrollView takes the touches of its non-touch-enabled children); a tap on the
## button through the frame still clicks it
func _checkCocosRows(host: Control) -> void:
	var list := ScrollList.new()
	list.position = Vector2(40, 150)
	list.size = Vector2(560, 800)
	list.separation = 20
	host.add_child(list)
	var btnRect := Rect2(380, 50, 140, 60)
	for i in 20:
		var row := Control.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.size = Vector2(540, 160)
		for r in [Rect2(Vector2.ZERO, row.size), Rect2(10, 10, 120, 140)]:  # background, icon
			var img := ColorRect.new()
			img.color = Color(0.25, 0.3, 0.4) if r.position == Vector2.ZERO else Color(0.6, 0.5, 0.2)
			img.position = r.position
			img.size = r.size
			img.mouse_filter = Control.MOUSE_FILTER_IGNORE
			row.add_child(img)
		var b := Button.new()
		b.position = btnRect.position
		b.size = btnRect.size
		b.pressed.connect(func(): _presses += 1)
		row.add_child(b)
		var frame := ReferenceRect.new()  # over the button
		frame.size = row.size
		frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(frame)
		list.add_item(row)
	await _frames(3)
	var rowPos := Vector2(40, 150 + 180)  # the 2nd row
	var pts := [Vector2(5, 5), Vector2(70, 80), Vector2(250, 20), Vector2(250, 140), Vector2(535, 155), Vector2(450, 20),
		Vector2(300, 170)]  # ... the last one in the gap under the row
	var bad := []
	for useTouch in [true, false]:
		for p in pts:
			list.scroll_to(0, 0)
			await _frames(2)
			_presses = 0
			await _drag(rowPos + p, -200, 8, useTouch)
			if list._scroll_offset < 100 or _presses != 0:
				bad.append("%s %s: %.0f" % ["touch" if useTouch else "mouse", p, list._scroll_offset])
		list.scroll_to(0, 0)
		await _frames(2)
		_presses = 0
		await _drag(rowPos + btnRect.get_center(), -3, 1, useTouch)
		await _frames(5)
		_check("%s: a tap on a button under an IGNORE frame clicks it (presses %d)" % ["touch" if useTouch else "mouse",
			_presses], _presses == 1)
	_check("a drag from any point of an IGNORE row scrolls %s" % [bad], bad.is_empty())
	list.queue_free()
	await _settle()
