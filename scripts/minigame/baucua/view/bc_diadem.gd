## BCDiadem — showDiadem / hideDiadem shared by GuiBCUser.js and GuiBCPlayer.js (identical code in both)
## "win" crown over the avatar of the biggest winner, with a light ring, a glow and blink particles.
class_name BCDiadem
extends RefCounted


static func _img(frame: String) -> TextureRect:
	var img := TextureRect.new()
	img.mouse_filter = Control.MOUSE_FILTER_IGNORE
	img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	img.texture = ResMgr.getTexture(frame)
	if img.texture:
		img.size = img.texture.get_size()
	img.pivot_offset = img.size * 0.5
	return img


## centre of the crown: (w / 2, h + 20) in the avatar image (Cocos)
static func show(avatarImage: Control) -> void:
	var c := Vector2(avatarImage.size.x * 0.5, avatarImage.size.y - (avatarImage.size.y + 20))
	var win := _img("win.png")
	win.name = "diadem"
	avatarImage.add_child(win)
	win.position = c - win.pivot_offset
	win.modulate.a = 0
	win.scale = Vector2.ONE * 0.8
	win.create_tween().tween_property(win, "modulate:a", 1.0, 0.1)
	var s := win.create_tween()
	s.tween_property(win, "scale", Vector2.ONE * 0.15, 1.0 / 6)
	s.tween_property(win, "scale", Vector2.ONE * 0.8, 1.0 / 15)
	s.tween_property(win, "scale", Vector2.ONE * 0.8, 1.0 / 15)
	s.tween_property(win, "scale", Vector2.ONE * 0.3, 1.0 / 15)
	var light := _img("wheel_eff_congrate.png")
	avatarImage.add_child(light)
	light.position = c - light.pivot_offset
	light.modulate.a = 0
	light.scale = Vector2.ONE * 0.3
	var lf := light.create_tween()
	lf.tween_interval(1.0 / 6)
	lf.tween_property(light, "modulate:a", 1.0, 1.0 / 6)
	lf.tween_property(light, "modulate:a", 0.0, 1.0 / 6)
	lf.tween_callback(light.queue_free)
	var ls := light.create_tween()
	ls.tween_interval(7.0 / 30)
	ls.tween_property(light, "scale", Vector2.ONE * 0.9, 9.0 / 30)
	var glow := _img("wheel_eff_congrate.png")
	avatarImage.add_child(glow)
	glow.position = c - glow.pivot_offset
	glow.modulate.a = 0
	glow.scale = Vector2.ONE * 2
	var gf := glow.create_tween()
	gf.tween_property(glow, "modulate:a", 1.0, 0.1)
	gf.tween_property(glow, "modulate:a", 0.0, 2.0 / 15)
	var gs := glow.create_tween()
	gs.tween_property(glow, "scale", Vector2.ONE * 1.6, 0.1)
	gs.tween_property(glow, "scale", Vector2.ONE * 0.6, 1.0 / 6)
	gs.tween_callback(glow.queue_free)
	var p := UIUtils.addParticleEffect(avatarImage, Res.blink_plist, Vector2(c.x, avatarImage.size.y - c.y), true)
	if p:
		var t := p.create_tween()
		t.tween_interval(3.5)
		t.tween_property(p, "modulate:a", 0.0, 0.5)
		t.tween_callback(p.queue_free)


static func hide(avatarImage: Control) -> void:
	var win := avatarImage.get_node_or_null("diadem") as CanvasItem
	if not win:
		return
	win.name = "diadem_out"
	var t := win.create_tween()
	t.tween_property(win, "modulate:a", 0.0, 0.5)
	t.tween_callback(win.queue_free)
