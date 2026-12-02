extends Control

signal selected(slot: int)
const GEM := preload("res://scenes/event/skin_puzzle_demo/card_ui/seal_jewel.png")
const GEM_SHADER := preload("res://scenes/event/skin_puzzle_demo/seal_gem.gdshader")
const PREVIEW_SHADER := preload("res://scenes/event/skin_puzzle_demo/seal_preview.gdshader")
const PEARL := preload("res://scenes/event/skin_puzzle_demo/black_pearl.png")
const FONT := preload("res://assets/markets/vn/fonts/font_default_bold.ttf")
const COLORS := [Color("#49ed49"), Color("#a254f5"), Color("#ffc53e")]
const CENTER := Vector2(295, 270)
const RADIUS := Vector2(230, 218)
const NODE_SIZE := Vector2(98, 104)
var buttons: Array[Button] = []
var jewels: Array[TextureRect] = []
var _badges: Array[Control] = []
var _halos: Array[TextureRect] = []
var _pearls: Array[TextureRect] = []
var _open: Array[bool] = []
var _selected := -1
var _intro_running := false
signal intro_finished
var _phase := 0.0
var _pulse := 0.0
var _hero: TextureRect
var _hero_material: ShaderMaterial
var _orbit: Container

class OrbitSlots extends Container:
	var point_for_slot: Callable
	var offsets: Array[Vector2] = []  # per gem shift, used by the opening animation (shift_slot)
	func shift_slot(index: int, value: Vector2) -> void:
		while offsets.size() <= index:
			offsets.append(Vector2.ZERO)
		offsets[index] = value
		queue_sort()
	func _notification(what: int) -> void:
		if what != NOTIFICATION_SORT_CHILDREN or not point_for_slot.is_valid():
			return
		for i in get_child_count():
			var child := get_child(i) as Control
			var shift: Vector2 = offsets[i] if i < offsets.size() else Vector2.ZERO
			fit_child_in_rect(child, Rect2(point_for_slot.call(i) - NODE_SIZE * .5 + shift, NODE_SIZE))

class StatusBadge extends Control:
	var opened := false:
		set(value):
			opened = value
			queue_redraw()
	func _draw() -> void:
		draw_circle(Vector2(14,14), 13, Color("#319523") if opened else Color("#3c2b24"))
		draw_arc(Vector2(14,14), 13, 0, TAU, 32, Color("#ffe69d"), 2, true)
		if opened:
			draw_polyline(PackedVector2Array([Vector2(6,14),Vector2(12,20),Vector2(23,7)]), Color.WHITE, 3.2, true)
		else:
			draw_arc(Vector2(14,11), 5, PI, TAU, 16, Color("#fff0c9"), 3, true)
			draw_rect(Rect2(7,11,14,12),Color("#fff0c9"))
			draw_line(Vector2(14,15), Vector2(14,20), Color("#4b3725"), 2.5, true)

func _ready() -> void:
	name = "SkinSealBoard"
	size = Vector2(590, 560)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hero = _texture(self, null, Rect2(143, 140, 304, 330))
	_hero.name = "SealedSkinPreview"
	_hero.pivot_offset = _hero.size * .5
	_hero_material = ShaderMaterial.new()
	_hero_material.shader = PREVIEW_SHADER
	_hero.material = _hero_material
	_orbit = OrbitSlots.new()
	_orbit.point_for_slot = node_center
	_orbit.name = "NineSealSlots"
	_orbit.size = size
	_orbit.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_orbit)
	for slot in 9:
		var button := Button.new()
		button.name = "Seal_%d" % (slot+1)
		button.custom_minimum_size = NODE_SIZE
		button.flat = true
		button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		button.accessibility_name = "Phong ấn %d" % (slot+1)
		for state in ["normal", "hover", "pressed", "focus", "disabled"]:
			button.add_theme_stylebox_override(state, StyleBoxEmpty.new())
		_orbit.add_child(button)
		var halo := _texture(button, _halo_texture(), Rect2(-12,-10,122,122))
		halo.self_modulate = Color("#ffdf72")
		halo.hide()
		_halos.append(halo)
		var jewel := _texture(button, GEM, Rect2(Vector2.ZERO, NODE_SIZE))
		var material := ShaderMaterial.new()
		material.shader = GEM_SHADER
		material.set_shader_parameter("gem_color", COLORS[slot / 3])
		jewel.material = material
		jewels.append(jewel)
		var number := Label.new()
		number.text = str(slot+1)
		number.position = Vector2(17,26)
		number.size = Vector2(64,48)
		number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		number.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		number.add_theme_font_override("font", FONT)
		number.add_theme_font_size_override("font_size", 39)
		number.add_theme_color_override("font_outline_color", Color("#402a21"))
		number.add_theme_constant_override("outline_size", 5)
		number.mouse_filter = Control.MOUSE_FILTER_IGNORE
		button.add_child(number)
		var badge := StatusBadge.new()
		badge.position = Vector2(35,70)
		badge.size = Vector2(28,28)
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		button.add_child(badge)
		_badges.append(badge)
		var pearl := _texture(button, PEARL, Rect2(66,72,34,34))
		pearl.hide()
		_pearls.append(pearl)
		button.pressed.connect(func(): selected.emit(slot))
		button.mouse_entered.connect(func(): jewel.self_modulate = Color(1.13,1.13,1.08))
		button.mouse_exited.connect(func(): jewel.self_modulate = Color.WHITE)
		buttons.append(button)
		_open.append(false)
	print("[SkinSealBoard] ready: 9 nodes")

static func node_center(slot: int) -> Vector2:
	var angle := -PI/2.0 + TAU * slot / 9.0
	return CENTER + Vector2(cos(angle), sin(angle)) * RADIUS

func set_state(art: Texture2D, states: Array[bool], selection: int, busy: bool, prestige: bool) -> void:
	_hero.texture = art
	_open.assign(states)
	_selected = selection
	var opened := 0
	for slot in 9:
		var unlocked := states[slot]
		opened += int(unlocked)
		buttons[slot].disabled = busy or prestige or unlocked or _intro_running
		_badges[slot].opened = unlocked
		var chosen := slot == selection and not unlocked
		_halos[slot].visible = unlocked or chosen
		_halos[slot].self_modulate = Color(COLORS[slot / 3], .40) if unlocked else Color("#ffe27a")
		_halos[slot].pivot_offset = _halos[slot].size * .5
		_halos[slot].scale = Vector2.ONE * 1.25 if chosen else Vector2.ONE
		_pearls[slot].visible = chosen
		# The chosen gem is larger and bright; the other locked gems dim so it stands out.
		jewels[slot].pivot_offset = NODE_SIZE * .5
		jewels[slot].scale = Vector2.ONE * 1.08 if chosen else Vector2.ONE
		if unlocked or chosen:
			jewels[slot].modulate = Color.WHITE
		else:
			jewels[slot].modulate = Color(.62,.66,.78) if selection >= 0 else Color(.80,.83,.93)
		buttons[slot].z_index = 2 if chosen else 0
	_hero_material.set_shader_parameter("sealed", 1.0 - float(opened) / 9.0)
	_hero.modulate.a = .80 + .20 * float(opened) / 9.0
	queue_redraw()

func _process(delta: float) -> void:
	_phase += delta
	for slot in 9:
		if _halos[slot].visible:
			var chosen := slot == _selected and not _open[slot]
			_halos[slot].modulate.a = (.85 + .15 * sin(_phase*5)) if chosen else (.68 + .22 * sin(_phase*3 + slot))
	queue_redraw()

func _draw() -> void:
	var orbit := PackedVector2Array()
	for i in 97:
		var angle := TAU * i / 96.0
		orbit.append(CENTER + Vector2(cos(angle),sin(angle)) * RADIUS)
	draw_polyline(orbit, Color("#ffc65a"), 2.5 + _pulse*3, true)
	for offset in [-9.0, 9.0]:
		var ring := PackedVector2Array()
		for i in 97:
			var angle := TAU * i / 96.0
			ring.append(CENTER + Vector2(cos(angle),sin(angle)) * (RADIUS + Vector2.ONE*offset))
		draw_polyline(ring, Color(.43,.69,1,.18), 1, true)
	for slot in _open.size():
		if not _open[slot]:
			continue
		var points := PackedVector2Array()
		for i in 25:
			points.append(_beam_point(slot, float(i)/24.0))
		var color: Color = COLORS[slot/3]
		draw_polyline(points, Color(color,.11), 18.2, true)
		draw_polyline(points, Color(color,.75), 3.9, true)
		var spark := _beam_point(slot, fmod(_phase*.45 + slot*.13,1.0))
		draw_circle(spark, 4, Color(color,.28))
		draw_circle(spark, 1.7, Color.WHITE)
	if _selected >= 0 and _selected < _open.size() and not _open[_selected]:
		var center := node_center(_selected) + Vector2(0, 2)
		var pulse := .5 + .5 * sin(_phase * 4.0)
		draw_arc(center, 55.0 + pulse * 3.0, 0, TAU, 48, Color(1, .9, .45, .25 + .30 * pulse), 9, true)
		draw_arc(center, 53.0, 0, TAU, 48, Color("#ffd24a"), 3.5, true)
		for i in 4:
			var start := _phase * 1.6 + i * TAU / 4.0
			draw_arc(center, 61.0, start, start + .75, 12, Color.WHITE, 3, true)
	for i in 3:
		draw_arc(Vector2(295,447), 55+i*22, 0,TAU,64,Color(.3,.8,1,.15+_pulse*.25),1.3,true)
	if _pulse > .01:
		draw_arc(CENTER, 180+_pulse*36, 0,TAU,64,Color(1,.88,.5,_pulse*.75),3,true)

func _beam_point(slot: int, t: float) -> Vector2:
	var start := node_center(slot)
	var finish := Vector2(295,380)
	var side := -1.0 if start.x < 295 else 1.0
	return start.bezier_interpolate(start.lerp(finish,.45)+Vector2(side*48,18), finish+Vector2(side*35,-15),finish,t)

## Opening animation: the character appears first, then the nine gems fly in one after another from outside the screen,
## each along its own direction (all around, 360 degrees), and settle on their places on the ring.
func play_intro() -> void:
	_intro_running = true
	for button in buttons:
		button.disabled = true
	var orbit := _orbit as OrbitSlots
	_hero.pivot_offset = _hero.size * .5
	_hero.scale = Vector2.ONE * .82
	_hero.self_modulate.a = 0.0
	var hero := create_tween().set_parallel(true)
	hero.tween_property(_hero, "self_modulate:a", 1.0, .45)
	hero.tween_property(_hero, "scale", Vector2.ONE, .55).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var order: Array[int] = []
	for slot in 9:
		order.append(slot)
	order.shuffle()  # they do not arrive in numbered order
	var last := 0.0
	for turn in order.size():
		var slot: int = order[turn]
		var away := (node_center(slot) - CENTER).normalized()
		var delay := .5 + turn * .08
		var button := buttons[slot]
		button.modulate.a = 0.0
		orbit.shift_slot(slot, away * 800.0)
		var fly := create_tween()
		fly.tween_interval(delay)
		fly.tween_callback(func(): button.modulate.a = 1.0)
		fly.tween_method(func(t: float): orbit.shift_slot(slot, away * 800.0 * (1.0 - t)), 0.0, 1.0, .5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		fly.tween_callback(func(): orbit.shift_slot(slot, Vector2.ZERO))
		last = maxf(last, delay + .5)
	var done := create_tween()
	done.tween_interval(last + .05)
	done.tween_callback(func():
		_intro_running = false
		intro_finished.emit())


func play_unlock(slot: int, finished: Callable) -> void:
	var gem := jewels[slot]
	gem.pivot_offset = NODE_SIZE*.5
	var tween := create_tween()
	tween.tween_property(gem,"scale",Vector2.ONE*1.22,.16).set_trans(Tween.TRANS_BACK)
	tween.tween_property(gem,"scale",Vector2.ONE,.23).set_trans(Tween.TRANS_BACK)
	tween.tween_callback(finished)

## The ninth piece: all nine gems rush back into the character (the opening animation, reversed), the character
## flares bright, the ring pulses, then `finished` runs (the reward). The gems are put back in their places at the end.
func play_complete(finished: Callable) -> void:
	var orbit := _orbit as OrbitSlots
	_intro_running = true
	for button in buttons:
		button.disabled = true
	var gather := create_tween().set_parallel(true)
	for slot in 9:
		var toward := (CENTER - node_center(slot)) * 0.92
		gather.tween_method(func(t: float): orbit.shift_slot(slot, toward * t), 0.0, 1.0, .55).set_delay(slot * .025).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
		gather.tween_property(jewels[slot], "scale", Vector2.ONE * .25, .55).set_delay(slot * .025).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		gather.tween_property(buttons[slot], "modulate:a", 0.0, .2).set_delay(.4 + slot * .025)
	_hero.pivot_offset = _hero.size * .5
	var flare := create_tween()
	flare.tween_interval(.5)
	flare.tween_property(self, "_pulse", 1.0, .2)
	flare.parallel().tween_property(_hero, "self_modulate", Color(2.4, 2.2, 1.8), .2)
	flare.parallel().tween_property(_hero, "scale", Vector2.ONE * 1.16, .24).set_trans(Tween.TRANS_BACK)
	flare.tween_property(self, "_pulse", 0.0, .45)
	flare.parallel().tween_property(_hero, "self_modulate", Color.WHITE, .45)
	flare.parallel().tween_property(_hero, "scale", Vector2.ONE, .40).set_trans(Tween.TRANS_BACK)
	flare.tween_callback(func():
		for slot in 9:  # the gems go back to their places, ready for the next board
			orbit.shift_slot(slot, Vector2.ZERO)
			jewels[slot].scale = Vector2.ONE
			buttons[slot].modulate.a = 1.0
		_intro_running = false
		finished.call())


func play_miss(slot: int, finished: Callable) -> void:
	var gem := jewels[slot]
	var motion := create_tween()
	motion.tween_property(gem,"position:x",-5.0,.06)
	motion.tween_property(gem,"position:x",5.0,.08)
	motion.tween_property(gem,"position:x",-3.0,.07)
	motion.tween_property(gem,"position:x",0.0,.08)
	motion.tween_callback(finished)

static func _texture(parent: Node, texture: Texture2D, rect: Rect2) -> TextureRect:
	var image := TextureRect.new()
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.position = rect.position
	image.size = rect.size
	image.texture = texture
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(image)
	return image

static func _halo_texture() -> GradientTexture2D:
	var gradient := Gradient.new()
	gradient.colors = PackedColorArray([Color.WHITE,Color(1,1,1,0)])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(.5,.5)
	texture.fill_to = Vector2(1,.5)
	return texture

