## Profile with a membership card (ProfileLayerWithMemberShip): member id 6 (Than Long) / 7 (Con Bang) / 8 (Ca Ho)
## layouts, popup width, the icon spine on _nodeSpine with its plate, the card name image, the profile background, the
## membership info panel without fill (StudioX "ComboBoxIndex": 0).
## Run: godot --path . res://tests/runner.tscn -- res://tests/scene/test_profile_member.gd [shot_dir]
extends Node

var _fail := 0
var _shots := ""


func _check(name: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + name)
	if not ok:
		_fail += 1


func _shot(name: String) -> void:
	if _shots == "" or DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_shots.path_join(name + ".png"))


func run() -> int:
	var args := OS.get_cmdline_user_args()
	_shots = args[1] if args.size() > 1 else ""
	var scene := Control.new()
	scene.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	await get_tree().process_frame
	get_tree().root.add_child(scene)
	get_tree().current_scene = scene
	var md := MemberShipData.getInstance()
	md.setExpireTime(TimeUtil.now() + 86400)
	for c in [[6, "ThanLong", 610.0], [7, "ConBang", 620.0], [8, "", 0.0], [2, "", 0.0], [1, "", 0.0], [3, "", 0.0],
			[4, "", 0.0], [5, "", 0.0]]:
		md.setCurrentMemberId(c[0])
		var layer := ProfileLayer.showLayer()
		await get_tree().create_timer(0.6).timeout
		var ok: bool = layer is ProfileLayerWithMemberShip and (layer as ProfileLayerWithMemberShip)._cardId == c[0]
		_check("member %d: its layout" % c[0], ok)
		if not ok:
			if layer:
				layer.name = "ProfileLayer_old"
				layer.queue_free()
				await get_tree().process_frame
			continue
		var pl := layer as ProfileLayerWithMemberShip
		var popup: Control = pl.ui("_imgPopup")
		if c[1] != "":
			_check("member %d: popup width %d" % [c[0], c[2]], is_equal_approx(popup.size.x, c[2]))
			var sp: SpineSprite = pl._spine.getSprite() if pl._spine else null
			_check("member %d: %s spine on _nodeSpine" % [c[0], c[1]], sp != null and pl._spine.get_parent() == pl.ui("_nodeSpine")
				and pl._spine.getCurrentAnimationName(0) == c[1])
		else:
			_check("member %d: no spine" % c[0], pl._spine == null)
		# the rank name image of this member id (txt_member_ship_<id>.png), not the layout's default 1 (Ca He)
		var nameTex := (pl.ui("_imgMember") as TextureRect).texture
		var want := ResMgr.getTexture(MemberShipUtils.getCardNameFile(c[0]))
		_check("member %d: card name image %s" % [c[0], nameTex.resource_path.get_file() if nameTex else "null"],
			want != null and nameTex == want)
		var bg := (popup as TextureRect).texture if popup is TextureRect else null
		_check("member %d: profile background %s" % [c[0], MemberShipUtils.getPopupProfile(c[0]).get_file()],
			bg != null and bg == ResMgr.getTexture(MemberShipUtils.getPopupProfile(c[0])))
		var info := pl.ui("_layoutMembershipInfo") as Control
		var st := info.get_theme_stylebox("panel") as StyleBoxFlat if info is PanelContainer or info is Panel else null
		_check("member %d: membership info panel not filled" % c[0], st == null or st.bg_color.a == 0.0)
		await _shot("profile_member_%d" % c[0])
		pl.name = "ProfileLayer_old"
		pl.queue_free()
		await get_tree().process_frame
	md.setExpireTime(0)
	md.setCurrentMemberId(1)
	if get_tree().current_scene == scene:
		get_tree().current_scene = null
	scene.queue_free()
	return _fail
