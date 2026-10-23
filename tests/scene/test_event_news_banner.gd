## EventNewsBanner offline: the "Sự kiện Hot" row of MailPopup — shown after the mails / before the hot news while the
## server's banner window is open and events run, one icon per running event (EventPopupBanner's list), rows of 4
## centred (one row on the frame centre, more rows bottom-up), "explore" closes the mail box and opens the events
## popup; the window closed: no row. HotNewsSlot: a banner news without a link opens nothing.
## Run: godot --path . res://tests/runner.tscn -- res://tests/scene/test_event_news_banner.gd [shot_dir|-]
extends Node

const EID := EventConstant.EVENT_ID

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


func _news(id: int, title: String, desc: String, link: String) -> NewsObject:
	var n := NewsObject.new()
	n.id = id
	n.startTime = int(TimeUtil.now()) - 60
	n.title = title
	n.description = desc
	n.externalLink = link
	return n


func run() -> int:
	var args := OS.get_cmdline_user_args()
	_shots = args[1] if args.size() > 1 and args[1] != "-" else ""
	UserData.currentUserId = 999002
	var scene := Control.new()
	scene.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	await get_tree().process_frame
	get_tree().root.add_child(scene)
	get_tree().current_scene = scene
	var now := int(TimeUtil.now())
	for d in [Event35Manager.getInstance().getData(), Event30Manager.getInstance().getData(),
			Event33Manager.getInstance().getData()]:
		d.setEnabled(true)
	Event35Manager.getInstance().getData().setEXP(now + 86400 * 2)
	Event30Manager.getInstance().getData().setEXP(now + 3600)
	Event33Manager.getInstance().getData().setEXP(now + 86400 * 5)
	var nEvents := EventPopupBanner.getListEventAvailable().size()
	_check("events running", nEvents == 3 and EventNewsBanner.hasContent())

	var data := MailData.getInstance()
	data.reset()
	data._listHotNews = [_news(1, "Tin mới", "Mô tả", "")]
	var handler := EventActiveListNetworkHandler.getInstance()

	# ── the window closed: no banner row ──
	handler._bannerVisibleUntil = 0
	var popup := MailModule.showPopup()
	await get_tree().create_timer(0.6).timeout
	_check("window closed: hot news only", popup._tableView.get_item_count() == 1 and not popup._showEventNewsBanner)
	popup.hide_popup()
	await get_tree().create_timer(0.6).timeout

	# ── the window open: [banner][hot news] ──
	handler._bannerVisibleUntil = now + 3600
	popup = MailModule.showPopup()
	await get_tree().create_timer(0.6).timeout
	_check("window open: banner + hot news rows", popup._tableView.get_item_count() == 2 and popup._showEventNewsBanner)
	var cell: Control = popup._tableView.get_items()[0]
	var banner := cell.get_child(0) as EventNewsBanner
	_check("first row is the banner (496x187)", banner != null and is_equal_approx(cell.size.y, EventNewsBanner.SIZE.y))
	_check("second row is the hot news", popup._tableView.get_items()[1].get_child(0) is HotNewsSlot)
	_check("one icon per running event", banner and banner.getGridItems().size() == nEvents)
	if banner:
		var items := banner.getGridItems()
		var ys := items.map(func(i): return snappedf((i as Control).position.y, 0.01))
		_check("one row: same y", ys.all(func(y): return y == ys[0]))
		var cx := banner._gridSize().x * 0.5
		var mid: Control = items[1]
		_check("row centred on the grid", absf(mid.position.x + mid.pivot_offset.x - cx) < 0.5)
		var frameCentreY: float = banner._imgFrame.size.y * 0.5 - (banner._gridIcons.anchor_top * banner._imgFrame.size.y + banner._gridIcons.offset_top)
		_check("one row: on the frame centre", absf(mid.position.y + mid.pivot_offset.y - frameCentreY) < 0.5)
		_check("icons scaled 0.6", is_equal_approx(mid.scale.x, EventNewsBanner.GRID_ICON_SCALE))
		_check("label empty hidden", not popup.ui("_labelEmpty").visible)
	await _shot("mail_event_news_banner")

	# ── 6 icons: 2 rows bottom-up (4 then 2), the second 55 px above ──
	if banner:
		var fake := []
		for i in 6:
			var it := EventItem.new()
			banner._gridIcons.add_child(it)
			fake.append(it)
		for it in banner._gridItems:
			it.queue_free()
		banner._gridItems = fake
		banner._layoutGridIcons()
		var y0: float = fake[0].position.y
		var y4: float = fake[4].position.y
		_check("2 rows: bottom row full, top row 55 px above", fake.slice(0, 4).all(func(i): return i.position.y == y0) \
			and is_equal_approx(y0 - y4, EventNewsBanner.ROW_HEIGHT))
		var cx2 := banner._gridSize().x * 0.5
		var topMid: float = (fake[4].position.x + fake[5].position.x) * 0.5 + fake[4].pivot_offset.x
		_check("top row (2) centred", absf(topMid - cx2) < 0.5)
		await _shot("mail_event_news_banner_2rows")

	# ── explore: the mail box closes, the events popup opens ──
	if banner:
		banner._btnExplore.pressed.emit()
	await get_tree().create_timer(0.8).timeout
	var parent := PopupManager.getParentForPopup()
	var eventPopup := parent.get_node_or_null(EventPopupBanner.NODE_NAME) as EventPopupBanner
	_check("explore: events popup opened (from the mailbox)", eventPopup != null and eventPopup.getTrackingFromFlow() == "mailbox")
	_check("explore: mail box closed", MailModule.getInstance().getMailPopup() == null or not is_instance_valid(popup) \
		or popup._isHiding or not popup.is_inside_tree())
	await _shot("mail_event_news_explore")
	if eventPopup:
		eventPopup.hide_popup()
	await get_tree().create_timer(0.6).timeout

	# ── a banner news without a link: marked read, nothing opened ──
	var slot := HotNewsSlot.new()
	scene.add_child(slot)
	var bannerNews := _news(2, "<BANNER/>", "https://example.com/b.png", "")
	slot.setInfo(bannerNews, 0)
	slot.onBtnOKClicked()
	_check("banner news without link: read, no crash", bannerNews.hasRead())
	slot.queue_free()

	handler._bannerVisibleUntil = 0
	data.reset()
	return _fail
