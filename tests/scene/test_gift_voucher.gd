## Gift vouchers offline: GIFT_VOUCHER_INFO -> manager (player's + default vouchers, best / by price), the inventory's
## voucher tab (cards sorted, the first shown with its tooltip gifts, tap selects).
## Run: godot --path . res://tests/runner.tscn -- res://tests/scene/test_gift_voucher.gd [shot_dir]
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


static func _proto(cmd: int, type: String, msg: Dictionary) -> PackedByteArray:
	var body := Proto.encode(type, msg)
	var data := PackedByteArray([1, (cmd >> 8) & 0xFF, cmd & 0xFF, 0])
	var n := body.size()
	data.append_array(PackedByteArray([n & 0xFF, (n >> 8) & 0xFF, (n >> 16) & 0xFF, (n >> 24) & 0xFF]))
	data.append_array(body)
	return data


static func _v(id: int, type: int, price: float, expire: int, bonus: int) -> Dictionary:
	return {"id": id, "type": type, "shopType": ProtoEnum.common.ShopType.PiggyBank, "price": price, "expireTime": expire,
		"bonusPercentage": bonus, "rewards": [{"itemId": ItemConstants.ITEM_ID.GOLD, "amount": 100000}]}


func run() -> int:
	var args := OS.get_cmdline_user_args()
	_shots = args[1] if args.size() > 1 else ""
	var T := ProtoEnum.gift_voucher.VoucherType
	var now := int(TimeUtil.now())
	var msg := {"vouchers": [_v(1, T.Standard, 20000, now + 7200, 10), _v(2, T.Premium, 50000, now + 3600, 20),
		_v(3, T.Luxury, 100000, now - 10, 30)], "defaultVouchers": [_v(2, T.Premium, 50000, 0, 20), _v(9, T.Standard, 10000, 0, 5)]}
	var net := GiftVoucherManager.getInstance().getNetwork()
	_check("info handled", net.onGameMessage(ProtoCmd.GIFT_VOUCHER_INFO, _proto(ProtoCmd.GIFT_VOUCHER_INFO,
		"gift_voucher.ResponseGiftVoucherInfo", msg)))
	var m := GiftVoucherManager.getInstance()
	_check("total vouchers (default 2 deduped)", m.getTotalVouchers().size() == 4 and m.hasVoucher())
	var best := m.findBestVoucher(ProtoEnum.common.ShopType.PiggyBank)
	_check("best available: 50k premium", best != null and best.getID() == 2)
	_check("by price", m.findVoucherWithPrice(ProtoEnum.common.ShopType.PiggyBank, 20000).getID() == 1)
	var scene := Control.new()
	scene.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	await get_tree().process_frame
	get_tree().root.add_child(scene)
	get_tree().current_scene = scene
	var inv := InventoryLayer.showInventoryUI()
	await get_tree().create_timer(0.8).timeout
	inv.activeTab(ItemConstants.GROUP.VOUCHER)
	await get_tree().create_timer(1.0).timeout
	var tab := inv.getVoucherTab()
	var cards := tab.getVoucherWidgets()
	_check("voucher tab: 4 cards, available first", cards.size() == 4 and cards[0].getInfo().isAvailable() \
		and not cards[3].getInfo().isAvailable())
	_check("first shown + tooltip gifts", tab._voucher.getInfo() == cards[0].getInfo() and tab._tooltip.getRewardWidgets().size() == 2)
	await _shot("voucher_tab")
	tab.selectVoucher(cards[1].getId())
	_check("tap selects", tab._voucher.getInfo().getID() == cards[1].getId())
	return _fail
