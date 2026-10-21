## Offers (offline, the sandbox's two offers): OFFER_INFO parsing, the PREMIUM_NEW pair merged, icons + container,
## the Siêu Hải Tặc popup (spine theme 4) and the premium popup (theme 21), a bonus item hint, the pay button.
## Run: godot --path . res://tests/runner.tscn -- res://tests/scene/test_offer.gd [shot_dir]
extends Node

var _fail := 0
var _shots := ""


func _check(name: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + name)
	if not ok:
		_fail += 1


func _shot(file: String) -> void:
	if _shots == "":
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_shots.path_join(file))


## an OFFER_INFO packet body (after the header) like the sandbox's
func _packet(type: int) -> PackedByteArray:
	var b := StreamPeerBuffer.new()
	b.big_endian = true
	b.put_u8(1)  # controller
	b.put_16(PacketId.OFFER_INFO)
	b.put_u8(0)  # error
	b.put_16(type)
	b.put_double(1000.0)  # server time
	var offers := [
		["Siêu Hải Tặc", 4, "6", [[-2, 1, 369000.0], [10008, 1, 20.0], [-3, 1, 22.0], [10006, 1, 11.0], [10005, 1, 11.0]], 22000.0, 16, 1003],
		["Ngọc Ngà Châu Báu", 21, "21", [[-3, 1, 39000.0], [10006, 1, 550.0], [10001, 1, 60.0]], 1000000.0, 512, 1329],
		["Ngọc Ngà Châu Báu", 21, "21", [[-2, 1, 4000000.0], [10006, 1, 50.0], [10005, 1, 50.0], [10002, 1, 30.0]], 200000.0, 512, 1500],
	]
	b.put_u8(offers.size())
	for o in offers:
		_putString(b, o[0])
		b.put_double(1000.0 + 1800)  # 30 min left
		b.put_u8(o[1])
		_putString(b, o[2])
		b.put_u8(o[3].size())
		for it in o[3]:
			b.put_32(it[0])
			b.put_32(it[1])
			b.put_double(it[2])
		b.put_double(o[4])
		b.put_16(0)
		b.put_32(o[5])
		b.put_32(o[6])
		_putString(b, "")
	b.put_u8(1)  # channel rates
	b.put_u8(1)
	b.put_32(50)
	b.put_u8(0)  # ignore channels
	return b.data_array


func _putString(b: StreamPeerBuffer, s: String) -> void:
	var u := s.to_utf8_buffer()
	b.put_16(u.size())
	b.put_data(u)


func run() -> int:
	var args := OS.get_cmdline_user_args()
	_shots = args[1] if args.size() > 1 and DisplayServer.get_name() != "headless" else ""
	var screen := Control.new()
	screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	var scene0 := get_tree().current_scene
	get_tree().root.add_child.call_deferred(screen)
	await get_tree().process_frame
	get_tree().current_scene = screen

	var data := OfferData.getInstance()
	data.clearOnLogin()
	OfferNetworkManager.getInstance().onGameMessage(PacketId.OFFER_INFO, _packet(OfferConstant.TYPE.MAIN_MENU))
	var offers := data.getOffersByType(OfferConstant.TYPE.MAIN_MENU)
	_check("parsed: pirate + the premium pair merged", offers.size() == 2)
	var pirate: Offer = data.getOffer(Offer.createID(1, 0))
	_check("pirate offer", pirate != null and pirate.getTheme() == 4 and pirate.getIconTheme() == 6 and pirate.getItems().size() == 5
		and is_equal_approx(pirate.getPrice(), 22000) and int(pirate.getEXP() - Time.get_unix_time_from_system()) in range(1795, 1801))
	var premium: Offer = null
	for o in offers:
		if o is Offer.Premium:
			premium = o
	_check("premium: 2 offers, the second's look", premium != null and premium.getOffers().size() == 2 and premium.getTheme() == 21)
	_check("channel rate", is_equal_approx(data.getChannelRate(1), 0.5) and is_equal_approx(data.getChannelRate(9), 1.0))

	# icons in a container
	var c := OfferIconContainer.new()
	screen.add_child(c)
	c.position = Vector2(80, 200)
	c.setIcons(OfferManager.getInstance().createIcons([OfferConstant.TYPE.MAIN_MENU], false, 1.1, screen))
	await get_tree().create_timer(0.4).timeout
	_check("2 icons stacked", c.getNIcons() == 2 and c.getIcons()[1].position.y > c.getIcons()[0].position.y)
	var icon: OfferIcon = c.getIcons()[0]
	_check("icon countdown", icon._txtTime.visible and icon._txtTime.text != "")

	# the pirate popup from its icon
	icon._onClicked()
	await get_tree().create_timer(0.8).timeout
	var layer := screen.get_node_or_null(OfferManager.POPUP_OFFER + str(pirate.getID()))
	_check("pirate popup (spine theme)", layer is OfferLayer and layer.visible)
	if layer is OfferLayer:
		_check("name, 4 bonus items, main item, stamp", (layer.ui("_txtName") as Label).text == "SIÊU HẢI TẶC"
			and layer._bonusItems.size() == 4 and layer._mainItem != null and (layer.ui("_imgBonusBg") as Control).visible)
		_check("pay button price", layer._nodePay._txtPrice.text.begins_with("22,000"))
		await _shot("offer_pirate.png")
		var img: TextureRect = null
		for ch in (layer._bonusItems[0] as Control).get_children():
			if ch is TextureRect and ch.gui_input.get_connections().size() > 0:
				img = ch
		if img:
			layer.showHint(10008, img)
			await get_tree().create_timer(0.3).timeout
			_check("bonus item hint", layer._hintDelegate.getHint() != null and layer._hintDelegate.getHint().visible)
		layer.hide_popup()
		await get_tree().create_timer(0.5).timeout

	# the premium popup
	var pl = OfferManager.getInstance().showOffer(premium.getID(), screen)
	await get_tree().create_timer(0.8).timeout
	_check("premium popup", pl is OfferPremiumLayer and pl.visible)
	if pl is OfferPremiumLayer:
		var p1: Control = pl._panels[0]
		var p2: Control = pl._panels[1]
		_check("premium panels: main items + bonus cells", p1.get_node_or_null("_imgItemContainer/_mainItem") != null
			and p2.get_node("_imgItemContainer/_imgRewardsBg/_pnlBonusItems").get_child_count() >= 3)
		await _shot("offer_premium.png")
		pl.hide_popup()
		await get_tree().create_timer(0.5).timeout

	# a new OFFER_INFO of the same type replaces the offers
	OfferNetworkManager.getInstance().onGameMessage(PacketId.OFFER_INFO, _packet(OfferConstant.TYPE.MAIN_MENU))
	_check("replaced, not doubled", data.getOffersByType(OfferConstant.TYPE.MAIN_MENU).size() == 2)
	get_tree().current_scene = scene0
	screen.queue_free()
	data.clearOnLogin()
	return _fail
