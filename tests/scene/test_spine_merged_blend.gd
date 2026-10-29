## The patched spine-godot (tools/spine/spine_godot_4.2_batch_slots.patch) draws the normal and the additive slots of a
## spine with one premultiplied-alpha shader (ICA_MERGED_SHADER, an additive vertex has its u + 2). CODE is a copy of
## it: one mesh through it against one mesh per quad with BLEND_MODE_MIX / BLEND_MODE_ADD (as the spine drew them),
## with tints and a modulate, pixel by pixel. Needs a 1:1 window (the halves are compared 250 px apart).
## godot --path . --rendering-method gl_compatibility --resolution 640x1136 res://tests/runner.tscn -- res://tests/scene/test_spine_merged_blend.gd
extends Node

const CODE := """shader_type canvas_item;
render_mode blend_premul_alpha;
varying vec4 v_color;
varying float v_add;
void vertex() {
	v_add = UV.x > 1.5 ? 1.0 : 0.0;
	UV.x -= 2.0 * v_add;
	v_color = COLOR;
}
void fragment() {
	vec4 c = texture(TEXTURE, UV) * v_color;
	COLOR = vec4(c.rgb * c.a, c.a * (1.0 - v_add));
}
"""


func _tex() -> ImageTexture:
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for y in 64:
		for x in 64:
			img.set_pixel(x, y, Color(x / 63.0, y / 63.0, 0.5, (x + y) / 126.0))
	return ImageTexture.create_from_image(img)


func _quad(pos: Vector2, add: bool, col: Color, v: PackedVector2Array, u: PackedVector2Array, c: PackedColorArray, idx: PackedInt32Array, uvShift: float) -> void:
	var b := v.size()
	for p in [Vector2(0, 0), Vector2(100, 0), Vector2(100, 100), Vector2(0, 100)]:
		v.append(pos + p)
		u.append(p / 100.0 + Vector2(uvShift if add else 0.0, 0))
		c.append(col)
	idx.append_array([b, b + 1, b + 2, b, b + 2, b + 3])


func _mesh(quads: Array, uvShift: float) -> ArrayMesh:
	var v := PackedVector2Array(); var u := PackedVector2Array(); var c := PackedColorArray(); var idx := PackedInt32Array()
	for q in quads:
		_quad(q[0], q[1], q[2], v, u, c, idx, uvShift)
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v; a[Mesh.ARRAY_TEX_UV] = u; a[Mesh.ARRAY_COLOR] = c; a[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m


func run() -> int:
	var tex := _tex()
	# background, then: normal, additive over it, normal over that, with tints
	var quads := [[Vector2(20, 20), false, Color(1, 1, 1, 1)], [Vector2(60, 60), true, Color(1, 0.6, 0.3, 0.8)],
		[Vector2(100, 30), false, Color(0.5, 1, 1, 0.7)], [Vector2(40, 110), true, Color(1, 1, 1, 1)]]
	var bg := ColorRect.new()
	bg.color = Color(0.1, 0.2, 0.4)
	bg.size = Vector2(500, 300)
	add_child(bg)
	# left: one mesh per quad, default materials (as the spine draws today); right: one mesh, merged shader
	var modulate := Color(1, 0.9, 0.8, 0.85)
	for q in quads:
		var mi := MeshInstance2D.new()
		mi.mesh = _mesh([q], 0.0)
		mi.texture = tex
		var mat := CanvasItemMaterial.new()
		mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD if q[1] else CanvasItemMaterial.BLEND_MODE_MIX
		mi.material = mat
		mi.modulate = modulate
		add_child(mi)
	var merged := MeshInstance2D.new()
	merged.mesh = _mesh(quads, 2.0)
	merged.texture = tex
	var sm := ShaderMaterial.new()
	sm.shader = Shader.new()
	sm.shader.code = CODE
	merged.material = sm
	merged.modulate = modulate
	merged.position = Vector2(250, 0)
	add_child(merged)
	for i in 3:
		await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var maxd := 0.0
	var bad := 0
	var tot := 0
	var vis := get_viewport().get_visible_rect().size
	var k := minf(img.get_width() / vis.x, img.get_height() / vis.y)
	for y in int(240 * k):
		for x in int(240 * k):
			var a := img.get_pixel(x, y)
			var b := img.get_pixel(x + int(round(250 * k)), y)
			var d := maxf(absf(a.r - b.r), maxf(absf(a.g - b.g), absf(a.b - b.b)))
			if d > 0.03:
				bad += 1
			maxd = maxf(maxd, d)
			tot += 1
	print("max channel diff %.4f, pixels over 0.03: %d / %d" % [maxd, bad, tot])
	var ok := k == 1.0 and maxd < 0.02
	print(("PASS " if ok else "FAIL ") + "merged shader matches the mix / add materials")
	return 0 if ok else 1
