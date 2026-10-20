## Mail offline: fake MAIL_LIST / NEWS_INFO / MAIL_CLAIM / MAIL_CLAIM_ALL packets -> MailData, red dot event,
## MailPopup rows (MailSlot + HotNewsSlot), ChangelogPopup, InboxContentLayer, InboxRewardLayer.
## Run: godot --path . res://tests/runner.tscn -- res://tests/scene/test_mail.gd [shot_dir]
extends Node

var _fail := 0
var _shots := ""
var _redDot = null


func _check(name: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + name)
	if not ok:
		_fail += 1


func _shot(name: String) -> void:
	if _shots == "" or DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_shots.path_join(name + ".png"))


## InPacket bytes: controller id, cmd id, error, payload
static func _packet(cmd: int) -> OutPacket:
	var p := OutPacket.new(cmd)
	p.putByte(1)
	p.putShort(cmd)
	p.putByte(0)
	return p


static func _putMail(p: OutPacket, id: int, type: int, name: String, sendTime: int, expire: int, msg: String, rewards: Array) -> void:
	p.putInt(id)
	p.putInt(1000 + id)
	p.putString(name)
	p.putString("")
	p.putInt(sendTime)
	p.putShort(type)
	p.putInt(expire)
	p.putString(msg)
	p.putString("https://example.com")
	p.putByte(rewards.size())
	for r in rewards:
		p.putInt(r[0])
		p.putInt(r[1])


func _send(p: OutPacket) -> bool:
	var data := p.getData()
	var cmd := InPacket.new(data).getCmdId()
	return MailModule.getInstance().onGameMessage(cmd, data)


func run() -> int:
	var args := OS.get_cmdline_user_args()
	_shots = args[1] if args.size() > 1 else ""
	UserData.currentUserId = 999001  # read flags are per user
	var module := MailModule.getInstance()
	var data := MailData.getInstance()
	data.reset()
	EventBus.addListenerToNode(self, MailConstants.EVENT_REFRESH_RED_DOT, func(v): _redDot = v)
	var now := int(SystemModule.getInstance().getTimeServer() / 1000.0)
	var GOLD := ItemConstants.ITEM_ID.GOLD
	var GEM := ItemConstants.ITEM_ID.GEM

	# MAIL_LIST: gift with 2 rewards (expires in 2 h), gift with 8 rewards, a message, a browser mail
	var p := _packet(PacketId.MAIL_LIST)
	p.putBool(false)
	p.putShort(4)
	_putMail(p, 11, MailConstants.TYPE.GIFT, "Admin", now - 7200, now + 7200, "Quà bảo trì", [[GOLD, 50000], [GEM, 20]])
	var many := []
	for i in 8:
		many.append([GOLD, 1000 * (i + 1)])
	_putMail(p, 12, MailConstants.TYPE.GIFT, "", now - 200000, now + 3 * 86400, "Quà sự kiện", many)
	_putMail(p, 13, MailConstants.TYPE.MESSAGE, "Bạn bè", now - 30, 0, "Chào bạn!", [])
	_putMail(p, 14, MailConstants.TYPE.BROWSER, "News", now - 600, 0, "Xem trang chủ", [])
	_check("MAIL_LIST handled", _send(p))
	_check("4 mails parsed", data.getListItems().size() == 4)
	var m11 := data.getItem(11)
	_check("mail 11 fields", m11 and m11.getMessage() == "Quà bảo trì" and m11.getRewards().size() == 2 \
		and m11.getRewards()[0]["id"] == GOLD and m11.getRewards()[0]["amount"] == 50000)
	_check("mail 12 display name falls back to sender id", data.getItem(12).getDisplayName() == "1012")
	_check("claim all available (2 mails with rewards)", data.hasItemToClaim())
	_check("red dot event (unread mails)", _redDot == true)
	_check("time text", m11.getTimeText() != "" and m11.getTimeLeft() > 7000)

	# append mode replaces by id / adds
	p = _packet(PacketId.MAIL_LIST)
	p.putBool(true)
	p.putShort(1)
	_putMail(p, 14, MailConstants.TYPE.BROWSER, "News", now - 600, 0, "Xem trang chủ (mới)", [])
	_send(p)
	_check("append keeps 4, replaces 14", data.getListItems().size() == 4 and data.getItem(14).getMessage().ends_with("(mới)"))

	# NEWS_INFO: 2 news (one banner) + 2 changelog entries
	p = _packet(PacketId.NEWS_INFO)
	p.putShort(4)
	for n in [[1, now - 100, "Sự kiện mới", "Mô tả sự kiện rất dài " .repeat(3), "browser:https://example.com", "NEWS"],
			[2, now - 50, "<BANNER/>", "https://example.com/banner.png", "https://example.com", "NEWS"],
			[3, now - 5000, "Phiên bản 3.3.2", "- Sửa lỗi<br>- Thêm <font color=#FF0000>map mới</font>", "cl_332", "CHANGELOG"],
			[4, now - 1000, "Phiên bản 3.3.3", "- Tối ưu &amp; ổn định", "cl_333", "CHANGELOG"]]:
		p.putInt(n[0])
		p.putInt(n[1])
		for s in n.slice(2):
			p.putString(s)
	_check("NEWS_INFO handled", _send(p))
	_check("news / changelog split", data.getListHotNews().size() == 2 and data.getListChangelog().size() == 2)
	_check("changelog newest first", data.getListChangelog()[0].getId() == 4)
	_check("banner type", data.getListHotNews()[1].getType() == NewsObject.TYPE.BANNER)

	# popup (popups live on the running scene)
	var scene := Control.new()
	scene.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	await get_tree().process_frame
	get_tree().root.add_child(scene)
	get_tree().current_scene = scene
	var popup := MailModule.showPopup()
	await get_tree().create_timer(0.6).timeout
	_check("MailPopup shown + registered", popup != null and module.getMailPopup() == popup)
	_check("table rows = mails + news", popup._tableView.get_item_count() == 6)
	_check("claim all visible", popup.ui("_btnClaimAll").visible and not popup.ui("_labelEmpty").visible)
	_check("changelog button visible", popup.ui("_btnChangelog").visible)
	var firstSlot: MailSlot = popup._tableView.get_items()[0].get_child(0)
	_check("first slot rewards", firstSlot._rewards.size() == 2)
	_check("countdown under a day", firstSlot._countdown and (firstSlot.ui("_txtTimeLeft") as Label).text.contains(":"))
	var slot12: MailSlot = popup._tableView.get_items()[1].get_child(0)
	_check("8 rewards scaled to 6 / 8", slot12._rewards.size() == 8 and is_equal_approx(slot12._rewards[0].scale.x, 0.75))
	_check("hot news aware after open", not data.getListHotNews()[0].hasAware() == false)
	await _shot("mail_popup")

	# MESSAGE mail -> InboxContentLayer
	var slot13: MailSlot = popup._tableView.get_items()[2].get_child(0)
	slot13._onBtnClaimClicked()
	await get_tree().create_timer(0.4).timeout
	var content := PopupManager.getParentForPopup().get_node_or_null("inbox_content_layer") as InboxContentLayer
	_check("message opens InboxContentLayer", content != null and content.id == 13 \
		and (content.ui("labelContent") as Label).text == "Chào bạn!")
	_check("message marked read", data.getItem(13).hasRead())
	await _shot("mail_content")
	if content:
		content._onBtnCloseClicked()
	await get_tree().create_timer(0.4).timeout

	# MAIL_CLAIM 11 ok
	p = _packet(PacketId.MAIL_CLAIM)
	p.putByte(MailConstants.RETURN_CODE.SUCCESS)
	p.putInt(11)
	_send(p)
	await get_tree().process_frame
	_check("claim removes mail 11", not data.hasItem(11) and data.getListItems().size() == 3)
	await get_tree().create_timer(0.2).timeout
	_check("popup refreshed (5 rows)", popup._tableView.get_item_count() == 5)
	_check("no claim all with 1 reward mail", not popup.ui("_btnClaimAll").visible)

	# changelog popup
	popup._onBtnChangelogClicked()
	await get_tree().create_timer(0.6).timeout
	var cl := PopupManager.getParentForPopup().get_node_or_null("ChangelogPopup") as ChangelogPopup
	_check("changelog popup", cl != null and cl._listChangelogSlots.size() == 2)
	_check("changelog seen", not data.hasChangelogReddot())
	if cl:
		var s0: ChangelogSlot = cl._listChangelogSlots[0]
		_check("changelog slot height grows with content", s0.size.y > 49 + 12 and s0._richTextContent.getPlainString().contains("&") )
		await _shot("mail_changelog")
		cl._onBtnCloseClicked()
	await get_tree().create_timer(0.4).timeout

	# MAIL_CLAIM_ALL -> InboxRewardLayer, popup hides
	p = _packet(PacketId.MAIL_CLAIM_ALL)
	p.putByte(1)
	p.putInt(1)
	p.putInt(12)
	_send(p)
	await get_tree().create_timer(0.8).timeout
	var reward := PopupManager.getParentForPopup().get_node_or_null("InboxRewardLayer") as InboxRewardLayer
	_check("reward layer: 8 gold rewards merged into 1", reward != null and reward._items.size() == 1 \
		and reward._items[0].getAmount() == 36000)
	_check("mail popup hidden", not is_instance_valid(popup) or popup._isHiding or not popup.is_inside_tree())
	await _shot("mail_reward")
	if reward:
		reward._onBtnClaimClicked()
		await get_tree().create_timer(2.2).timeout
		_check("reward layer removed after collect", not is_instance_valid(reward))

	# expired claim -> inform popup, unknown error -> can't claim popup
	p = _packet(PacketId.MAIL_CLAIM)
	p.putByte(5)
	p.putInt(14)
	_send(p)
	await get_tree().process_frame
	_check("claim error keeps mail", data.hasItem(14) \
		and PopupManager.getParentForPopup().get_node_or_null("popup_can_not_claim_reward") != null)
	return _fail
