## Live (dev/sandbox) check of the lobby features of the lobby session: login with its own test user, then mail
## (MAIL_LIST / NEWS_INFO after login, MailPopup from the lobby button, red dot).
## Run: godot --path . res://tests/runner.tscn -- res://tests/scene/live_lobby_features.gd [shot_dir] [user_id]
## Default user 120 (other sessions use 32 / 41 / 77+ so their logins don't kick each other).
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
	await get_tree().create_timer(2.0).timeout

	# ── mail ──
	var data := MailData.getInstance()
	print("  mails=%d news=%d changelog=%d reddot=%s" % [data.getListItems().size(), data.getListHotNews().size(),
		data.getListChangelog().size(), data.hasReddot()])
	for m in data.getListItems():
		print("    mail %d type=%d from=%s rewards=%s msg=%s" % [m.getID(), m.getMailType(), m.getDisplayName(),
			m.getRewards(), m.getMessage().left(40)])
	_check("lobby inbox red dot follows data", lobby.ui("_imgReddotMail").visible == data.hasReddot())
	(lobby.ui("_btnMail") as BaseButton).pressed.emit()
	await get_tree().create_timer(0.8).timeout
	var popup := MailModule.getInstance().getMailPopup() as MailPopup
	_check("mail popup from lobby button", popup != null)
	if popup:
		_check("rows = mails + news", popup._tableView.get_item_count() == data.getListItems().size() + data.getListHotNews().size())
		await _shot("live_mail")
		popup._onBtnCloseClicked()
		await get_tree().create_timer(0.5).timeout
	# ── quest ──
	var qd := QuestModuleData.getInstance()
	_check("quest list received", qd.getListQuests().size() > 0 or qd.getTicketForRenew() >= 0)
	for q in qd.getListQuests():
		print("    quest %d status=%d %s %d/%d rewards=%s" % [q.getId(), q.getStatus(), q.getDescription(),
			q.getCurrentProcess(), q.getTotalProcess(), q.getListItems()])
	print("  weekly %d/%d/%d gifts=%s quickFinish=%d renew=%d" % [qd.weekly, qd.max1, qd.max2, qd.getListGift(),
		qd.getQuickFinishCost(), qd.getTicketForRenew()])
	_check("lobby quest red dot follows data", lobby.ui("_imgReddotQuest").visible == qd.hasRedDot())
	(lobby.ui("_btnQuest") as BaseButton).pressed.emit()
	await get_tree().create_timer(0.8).timeout
	var ql := QuestModule.getInstance().getQuestLayer() as QuestLayer
	_check("quest layer from lobby button", ql != null)
	if ql:
		_check("quest rows", ql._tableViewItems.get_item_count() == qd.getShownQuests().size())
		await _shot("live_quest")
		ql.onBtnCloseClicked()
		await get_tree().create_timer(0.5).timeout
	# ── medal shop + inventory ──
	var sd := MedalShopData.getInstance()
	_check("medal shop items received", sd.getListItems().size() > 0)
	print("  shop items=%d hotdeals=%d" % [sd.getListItems().size(), sd._listItemsHotDeal.size()])
	(lobby.ui("_btnMedalShop") as BaseButton).pressed.emit()
	await get_tree().create_timer(1.2).timeout
	var shop := MedalShopUI.getCurrent()
	_check("shop from lobby button", shop != null and shop._itemsTab._items.size() > 0)
	if shop:
		await _shot("live_shop")
		shop.hide_layer()
		await get_tree().create_timer(0.4).timeout
	(lobby.ui("_btnInventory") as BaseButton).pressed.emit()
	await get_tree().create_timer(1.2).timeout
	var inv := InventoryLayer.getCurrent()
	_check("inventory from lobby button", inv != null)
	if inv:
		print("  equipped: ", ItemSet.getMine().getItemIds())
		await _shot("live_inventory")
		inv.activeTab(ItemConstants.GROUP.EQUIPABLE)
		await get_tree().create_timer(0.8).timeout
		await _shot("live_inventory_equip")
		inv.hide_layer()
		await get_tree().create_timer(0.4).timeout
	print("  unhandled packets: ", Net.unhandled)
	return _fail
