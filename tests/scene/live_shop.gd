## Live (dev/sandbox) check of the shop: login (lobby session user 120), the lobby's gold "+" opens the gold shop
## (real SHOP_INFO: channels / packs parsed, tabs shown), then the gem shop. No payment is made.
## (2026-10-21 the sandbox offers only Google IAP to this client: no tab, like the JS web client.)
## Run: godot --path . res://tests/runner.tscn -- res://tests/scene/live_shop.gd [shot_dir] [user_id]
extends Node

const DEFAULT_USER := 120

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


func _waitFor(cond: Callable, timeout: float) -> bool:
	var t := 0.0
	while t < timeout:
		if cond.call():
			return true
		await get_tree().create_timer(0.1).timeout
		t += 0.1
	return cond.call()


func _closePopups() -> void:
	var lobby := get_tree().current_scene as LobbyLayer
	if lobby:
		lobby._funcsQueue.clear()
	for c in get_tree().current_scene.get_children():
		if c is PopupBehavior:
			c.queue_free()
	await get_tree().process_frame


func run() -> int:
	if not FileAccess.file_exists("res://config_env.json") or GC.isLocal() or GC.isLive():
		print("SKIP: needs config_env.json pointing to dev/sandbox")
		return 0
	var args := OS.get_cmdline_user_args()
	_shots = args[1] if args.size() > 1 and args[1] != "-" else ""
	var userId := int(args[2]) if args.size() > 2 else DEFAULT_USER
	add_child(load("res://scenes/main.tscn").instantiate())
	_check("login screen", await _waitFor(func(): return get_tree().current_scene is LoginScene, 3.0))
	GC.LOGIN_USER_ID = userId
	LoginManager.loginWithID(userId)
	_check("lobby after login", await _waitFor(func(): return get_tree().current_scene is LobbyLayer, 15.0))
	if not get_tree().current_scene is LobbyLayer:
		return _fail
	var lobby: LobbyLayer = get_tree().current_scene
	await get_tree().create_timer(2.5).timeout
	await _closePopups()
	var sm := ShopModule.getInstance()
	print("  carriers=%s zlpPromo first=%s repay=%s" % [ShopModuleData.getInstance().getListCarriers().map(func(c): return [c.getId(), c.isAvailable()]),
		sm.getZaloPayPromoFirstPay(), sm.getZaloPayPromoRePay()])
	lobby.onBtnBuyGoldClicked()
	_check("gold shop opens", await _waitFor(func(): return sm.getShopLayer() != null, 8.0))
	var view := sm.getShopLayer()
	if view == null:
		return _fail
	await get_tree().create_timer(1.0).timeout
	var d := ShopModuleData.getInstance()
	for c in d.getListChannelsData():
		print("  channel %d (%s) bonus=%s packs=%s gifts=%d" % [c.channel, Localization.text(ShopConstant.getChannelNameKey(c.channel)), c.bonus,
			c.listPacks.map(func(p): return [p.idLocalPayment, p.price, p.amount, p.mask]), c.channelGifts.size()])
	var raw := sm.lastShopInfo
	if raw:
		print("  raw: type=%d default=%d channels=%s" % [raw.paymentType, raw.defaultChannel, raw.listPaymentChannelsInfo.map(func(c): return [c.channel, c.listPacks.size()])])
	print("  default=%d location=%d tokenRates=%s" % [d.getDefaultChannel(), d.getLocation(), d._tokenRateMap])
	_check("gold shop type", d.getShopType() == ShopConstant.SHOP_TYPE.SHOP_GOLD)
	_check("shop info parsed", raw != null and raw.listPaymentChannelsInfo.size() > 0 and raw.location > 0)
	_check("one tab per local channel (IAP dropped off native)", view.getListTabs().size() == d.getListChannelsData().size())
	if view.getListTabs().size() > 0:
		var tab := view.getTabByChannel(view.getActiveChannel())
		_check("active tab has packs", tab != null and tab.getListPacks().size() > 0)
	else:
		print("  (the server offers only IAP channels to this client: the shop shows no tab, as the JS web client)")
	await _shot("live_shop_gold")
	view.onBtnDiamondClicked()
	_check("gem shop opens", await _waitFor(func(): return sm.getShopLayer() != null and sm.getShopLayer() != view, 8.0))
	await get_tree().create_timer(1.0).timeout
	_check("gem shop type", d.getShopType() == ShopConstant.SHOP_TYPE.SHOP_DIAMOND)
	await _shot("live_shop_gem")
	sm.closeShop()
	await get_tree().create_timer(0.3).timeout
	_check("closed", sm.getShopLayer() == null)
	return _fail
