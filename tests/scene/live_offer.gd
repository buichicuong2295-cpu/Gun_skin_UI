## Sandbox: log in (user 32) and print the offers OFFER_INFO brought (type, theme, icon theme, group, price, items),
## to know which offer layouts / icons the server uses. Skipped (OK) without config_env.json pointing to dev/sandbox.
## Run: godot --headless --path . res://tests/runner.tscn -- res://tests/scene/live_offer.gd
extends Node

var _fail := 0


func _check(name: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + name)
	if not ok:
		_fail += 1


func _waitFor(cond: Callable, timeout: float) -> bool:
	var t := 0.0
	while t < timeout:
		if cond.call():
			return true
		await get_tree().create_timer(0.1).timeout
		t += 0.1
	return false


func run() -> int:
	if not FileAccess.file_exists("res://config_env.json") or GC.isLocal() or GC.isLive():
		print("SKIP: needs config_env.json pointing to dev/sandbox")
		return 0
	OfferNetworkManager.getInstance().addDelegate(self)
	add_child(load("res://scenes/main.tscn").instantiate())
	if not await _waitFor(func(): return get_tree().current_scene is LoginScene, 3.0):
		_check("login screen", false)
		return _fail
	var login: LoginScene = get_tree().current_scene
	login._popupIDLogin()
	await get_tree().create_timer(0.3).timeout
	login._idLoginLayer._editbox.text = "32"
	login._idLoginLayer._onBtnLoginClicked()
	_check("lobby", await _waitFor(func(): return get_tree().current_scene is LobbyLayer, 15.0))
	await get_tree().create_timer(3.0).timeout  # LoginManager asks the main menu offers
	var offers: Dictionary = OfferData.getInstance().getOffers()
	print("OFFERS ", offers.size())
	for o: Offer in offers.values():
		var items := o.getItems().map(func(it): return "%d:%s x%s" % [it.getID(), it.getType(), it.getAmount()])
		print("  id=%d type=%d theme=%d icon=%d group=%d price=%s disc=%d bonus=%d exp_in=%ds name=%s items=%s premium=%s" % [
			o.getID(), o.getType(), o.getTheme(), o.getIconTheme(), o.getGroup(), o.getPrice(), o.getDiscount(),
			o.getBonusPercentage(), int(o.getEXP() - Time.get_unix_time_from_system()), o.getName(), items, o is Offer.Premium])
	_check("offers received", offers.size() > 0)
	var lobby = get_tree().current_scene
	var c = lobby._offerIconContainer if lobby is LobbyLayer else null
	_check("lobby offer icons", c != null and c.getNIcons() == OfferData.getInstance().getOffersByTypes(LobbyLayer.OFFER_MENU_TYPES).size())
	var args := OS.get_cmdline_user_args()
	if args.size() > 1 and DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(args[1].path_join("offer_lobby.png"))
	print("UNHANDLED ", Net.unhandled.keys().map(func(k): return "%d %s" % [k, PacketId.getMessageName(k)]))
	Net.disconnectServer()
	return _fail


func onOfferInfoResponse(r) -> void:
	print("OFFER_INFO err=%d type=%d offers=%d channels=%s" % [r.getError(), r.type, r.offers.size(), r.channelRateMap])
