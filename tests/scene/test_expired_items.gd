## Expired items popup offline: inventory with items ending in < 24 h (one sold in the medal shop, one from nowhere),
## a VIP pack ending in < 48 h, an expired item id (EXPIRED_ITEMS_INFO) -> ItemsManager.getItemFromFeature / getNearExpiredItems,
## PopupNotiExpiredItems (3 sections, shop item first, "+" dimmed for the one from nowhere), once a day.
## Run: godot --path . res://tests/runner.tscn -- res://tests/scene/test_expired_items.gd [shot_dir]
extends Node

const IID := ItemConstants.ITEM_ID
const FF := ItemConstants.FROM_FEATURE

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
	var me := LobbyModule.getInstance().getMyUserInfo()
	me["userId"] = 777040 + randi() % 1000  # a fresh show-time cache
	var im := ItemsManager.getInstance()
	# the medal shop sells FREEZE and TRACKER
	var shop := MedalShopData.getInstance()
	for id in [IID.FREEZE, IID.TRACKER]:
		var it := MedalShopData.Item.new()
		it.setItemId(id)
		shop._listItems.append(it)
	im.addItemInventory(IID.FREEZE, ItemData.create(IID.FREEZE, 0, 5 * 3600), true)
	im.addItemInventory(IID.SPEED_UP, ItemData.create(IID.SPEED_UP, 0, 3 * 3600), true)  # nowhere to get more
	im.addItemInventory(IID.BOMB, ItemData.create(IID.BOMB, 0, 3 * 86400), true)  # not soon
	_check("from feature", im.getItemFromFeature(IID.FREEZE) == FF.SHOP and im.getItemFromFeature(IID.SPEED_UP) == FF.NONE)
	_check("find more: shop", ItemsManager.getFindMoreFunc(FF.SHOP, IID.FREEZE).is_valid()
		and not ItemsManager.getFindMoreFunc(FF.NONE, IID.SPEED_UP).is_valid())
	var near := im.getNearExpiredItems(24 * 3600)
	_check("near expired: only the shop item", near.size() == 1 and near[0].getId() == IID.FREEZE)
	var pack := VipData.Info.new()
	pack.setType(VipConstants.TYPE_GOLD)
	pack.setExpireTime((TimeUtil.now() + 30 * 3600) * 1000)
	VipData.getInstance().setPacks([pack])
	LobbyModule.getInstance().getData()["expiredItemIds"] = [IID.TRACKER]
	var scene := Control.new()
	scene.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	await get_tree().process_frame
	get_tree().root.add_child(scene)
	get_tree().current_scene = scene
	var p := PopupNotiExpiredItems.checkAndShow()
	await get_tree().create_timer(0.8).timeout
	var w := p.getWidgets() if p else {}
	_check("popup: 1 vip, 1 near, 1 expired", p != null and w["vip"].size() == 1 and w["near"].size() == 1 and w["expired"].size() == 1)
	_check("sections shown", p.ui("_txtNearExpiredItem").visible and p.ui("_txtExpiredItem").visible and p.ui("_layoutVip").visible)
	_check("expired ids consumed", LobbyModule.getInstance().getExpiredItemIds().is_empty())
	await _shot("expired_items")
	p.hide_popup()
	await get_tree().create_timer(0.6).timeout
	_check("once a day", PopupNotiExpiredItems.checkAndShow() == null)
	VipData.getInstance().setPacks([])
	return _fail
