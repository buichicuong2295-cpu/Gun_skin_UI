## Gun skin previews (BaseGunSkin.create + setUpForShop = GunSkin.createForShop): MedalShopBuyPopup (idle, 15 px
## under the icon), GuildShopBuyPopup (x0.8, 20 px higher), ItemHint (110 px wide, showOff, super modes cycling),
## Event15EffectLayer (GunSkinRewardItem: violet glow, the cannon shooting fake bullets, pops in then fades away).
## Run: godot --path . res://tests/runner.tscn -- res://tests/scene/test_gun_skin_preview.gd [shot_dir]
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


func _wait(t: float) -> void:
	await get_tree().create_timer(t).timeout


func run() -> int:
	var args := OS.get_cmdline_user_args()
	_shots = args[1] if args.size() > 1 else ""
	var guns := ItemsManager.getInstance().getItemsConfigByCategories([ItemConstants.CATEGORY.GUN_SKIN]) \
		.map(func(c): return c.getId()).filter(func(id): return GunSkin.has(id))
	_check("gun skins with a config", guns.size() > 0)
	if guns.is_empty():
		return _fail
	GunSkin._load()
	var cycling: Array = guns.filter(func(id): return (GunSkin._configs[str(id)]["previewModes"] as Array).size() > 1)
	var reload: Array = cycling.filter(func(id): return GunSkin._configs[str(id)]["reloadAtlas"])
	var gunId: int = guns[0]
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(root)
	# shop state: upright (rotation 0), not the room chair state
	var g := GunSkin.createForShop(gunId)
	_check("createForShop: the shop state", g != null and g._isShop and g._state == g._cfg["shop"]["0"] \
		and g._spine != null and is_zero_approx(g._spine.rotation))
	if g:
		g.free()
	# MedalShopBuyPopup
	var buy := MedalShopBuyPopup.new()
	root.add_child(buy)
	buy.setIcon(gunId)
	buy.show_popup()
	await _wait(0.6)
	var img: Control = buy.ui("_imgItem")
	_check("buy popup: spine instead of the icon", is_instance_valid(buy._gunSkin) and not img.visible \
		and buy._gunSkin.get_parent() == img.get_parent() \
		and buy._gunSkin.position.is_equal_approx(InventoryItemUI._anchorCenter(img) + Vector2(0, 15)))
	await _shot("gun_skin_medal_buy_popup")
	buy.queue_free()
	# GuildShopBuyPopup
	var gbuy := GuildShopBuyPopup.new()
	root.add_child(gbuy)
	gbuy.setIcon(gunId)
	gbuy.show_popup()
	await _wait(0.6)
	_check("guild buy popup: x0.8, 20 px higher", is_instance_valid(gbuy._gunSkin) and gbuy._gunSkin.scale.is_equal_approx(Vector2(0.8, 0.8)) \
		and gbuy._gunSkin.position.is_equal_approx(InventoryItemUI._anchorCenter(gbuy.ui("_imgItem")) + Vector2(0, -5)))
	await _shot("gun_skin_guild_buy_popup")
	gbuy.queue_free()
	# ItemHint
	var delegate := ItemHintDelegate.new(root)
	var hint := delegate.getHint()
	var hintGun: int = reload[0] if not reload.is_empty() else (cycling[0] if not cycling.is_empty() else gunId)
	delegate.showItemHint(hintGun, -1, Vector2(320, 700))
	await _wait(0.5)
	var pv = hint.getPreview()
	_check("item hint: gun preview, 110 px wide", pv is GunSkin and hint._previewContainer.name == "gunPreview" \
		and is_equal_approx(pv.scale.x * pv.getWidth(), 110.0))
	await _shot("gun_skin_item_hint_0")
	if hintGun in cycling:
		var modes: Array = GunSkin._configs[str(hintGun)]["previewModes"]
		await _wait(2.0)
		_check("item hint: super mode cycled to %d" % int(modes[-1]), is_instance_valid(pv) and pv._superModeId == int(modes[-1]))
		await _shot("gun_skin_item_hint_1")
	delegate.hideItemHint() if delegate.has_method("hideItemHint") else hint.hide_hint()
	await _wait(0.5)
	# Event15EffectLayer
	var layer := Event15Popups.EffectLayer.new()
	root.add_child(layer)
	layer.showEffect(gunId)
	await _wait(0.1)
	var items := layer.get_children().filter(func(c): return c is GunSkinRewardItem)
	_check("event15: GunSkinRewardItem added", items.size() == 1)
	await _wait(0.6)
	var item: GunSkinRewardItem = items[0] if items.size() > 0 else null
	_check("event15: shown, violet board, cannon x2 turned 90", item != null and item.scale.is_equal_approx(Vector2.ONE) \
		and item._back.get_child_count() == 9 and item.gun.scale == Vector2(2, 2) and is_equal_approx(item.gun.rotation_degrees, 90))
	_check("event15: fake bullets", item != null and item.get_children().filter(func(c): return c is Sprite2D).size() > 0)
	await _shot("gun_skin_event15_effect")
	await _wait(4.6)
	_check("event15: the item gone after 4.8 s", not is_instance_valid(item) or item.modulate.a < 0.5)
	layer.queue_free()
	root.queue_free()
	return _fail
