## Channel mission offline: MISSION_INFO (missions + milestones -> asks for the quiz) / MISSION_QUIZ_INFO (questions)
## -> ChannelMissionData; hasHelp (ZLP / Zing / ATM); the help popup (4 pages: ZaloPay, Zing, ATM, quiz; the title
## per page, arrows disabled at the ends, gotoChannel), the quiz (no choice: toast, a wrong one: retry locks, all right:
## the done mark); MISSION_SUBMIT finishes the guide mission; no question: 3 pages. The shop: the help button shows
## on ZLP / ATM (not SMS) and opens the guide of the active channel.
## Run: godot --path . res://tests/runner.tscn -- res://tests/scene/test_channel_mission.gd [shot_dir|-]
extends Node

const CH := ShopConstant.CHANNEL
const ST := ShopConstant.SHOP_TYPE
const MID := ChannelMissionConstants.ID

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


static func _pk(cmd: int) -> OutPacket:
	var p := OutPacket.new(cmd)
	p.putByte(1)
	p.putShort(cmd)
	p.putByte(0)
	return p


func _send(p: OutPacket) -> bool:
	var data := p.getData()
	return ChannelMissionModule.getInstance().onGameMessage(InPacket.new(data).getCmdId(), data)


func _popup() -> ChannelMissionHelpPopup:
	return PopupManager.getParentForPopup().get_node_or_null(ChannelMissionModule.HELP_POPUP_NAME) as ChannelMissionHelpPopup


func _closePopup() -> void:
	var p := _popup()
	if p:
		p.onBtnCloseClicked()
	await get_tree().create_timer(0.6).timeout


func _putQuiz(p: OutPacket, questions: Array) -> void:
	p.putByte(questions.size())
	for q in questions:
		p.putByte(q[0])
		p.putString(q[1])
		p.putByte(q[2].size())
		for c in q[2]:
			p.putString(c)
		p.putByte(q[3])


func run() -> int:
	var args := OS.get_cmdline_user_args()
	_shots = args[1] if args.size() > 1 and args[1] != "-" else ""
	var scene := Control.new()
	scene.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	await get_tree().process_frame
	get_tree().root.add_child(scene)
	get_tree().current_scene = scene
	var module := ChannelMissionModule.getInstance()
	var data := ChannelMissionData.getInstance()
	data.reset()

	_check("hasHelp: ZLP / Zing / ATM, not SMS / IAP", ChannelMissionConstants.hasHelp(CH.ZLP) and ChannelMissionConstants.hasHelp(CH.ZING) \
		and ChannelMissionConstants.hasHelp(CH.ATM) and not ChannelMissionConstants.hasHelp(CH.SMS) \
		and not ChannelMissionConstants.hasHelp(CH.IAP_GOOGLE))

	# ── MISSION_INFO: 2 missions (read ZLP guide: count 0 / limit 1; quiz: count 1 / claimed 0) + 1 milestone ──
	var p := _pk(PacketId.MISSION_INFO)
	p.putByte(2)
	for m in [[MID.READ_HELP_ZLP, 0, 0, "Đọc hướng dẫn ZaloPay", 1, 1], [MID.QUIZ, 1, 0, "Trắc nghiệm", 2, 1]]:
		p.putByte(m[0])
		p.putByte(m[1])
		p.putByte(m[2])
		p.putString(m[3])
		p.putByte(m[4])
		p.putByte(m[5])
	p.putByte(1)
	p.putByte(1)
	p.putBool(false)
	p.putByte(3)
	p.putByte(1)
	p.putInt(ItemConstants.ITEM_ID.GOLD)
	p.putInt(5000)
	p.putByte(2)  # current stars
	_check("MISSION_INFO handled", _send(p))
	_check("missions parsed, finished first", data.getMissions().size() == 2 and data.getMissions()[0].getId() == MID.QUIZ \
		and data.getMissions()[0].isFinished() and data.getMission(MID.READ_HELP_ZLP).getStatus() == ChannelMissionConstants.STATUS.PROCESSING)
	_check("milestone parsed", data.getMilestones().size() == 1 and data.getMilestone(1)["required"] == 3 \
		and data.getMilestone(1)["gifts"].size() == 1 and data.getMilestoneCurrent() == 2)
	_check("red dot (a finished mission)", data.hasRedDot())

	# ── MISSION_QUIZ_INFO: 2 questions ──
	p = _pk(PacketId.MISSION_QUIZ_INFO)
	_putQuiz(p, [[1, "Kênh nạp nào nhanh nhất?", ["Thẻ Zing", "ATM", "ZaloPay", "Google Play"], 3],
		[2, "Thẻ Zing mua ở đâu?", ["Quán net", "Ngân hàng"], 1]])
	_check("MISSION_QUIZ_INFO handled", _send(p))
	var qs := data.getQuestions()
	_check("questions parsed", qs.size() == 2 and qs[0].getChoices().size() == 4 and qs[0].getAnswerID() == 3 \
		and qs[1].getQuestion() == "Thẻ Zing mua ở đâu?")

	# ── the help popup on ATM ──
	var popup := module.showMissionHelpPopup(CH.ATM, false)
	await get_tree().create_timer(0.6).timeout
	_check("help popup shown (once)", popup != null and _popup() == popup and module.showMissionHelpPopup(CH.ZLP) == null)
	_check("4 pages, ATM page", popup.getNumPage() == 4 and popup.getCurPageIndex() == 2)
	var atmTitle := StrUtils.formatStr(Localization.text("TXT_HELP_PAY_TITLE_FORMAT"),
		[Localization.text(ShopConstant.getChannelNameKey(CH.ATM)).to_upper()])
	_check("ATM title", (popup.ui("_lbTitle") as Label).text == atmTitle)
	_check("timer hidden, dots shown", not popup.ui("_lbTimer").visible and popup.ui("_panelDots").visible)
	await _shot("channel_mission_help_atm")
	popup.handleTouch(popup._btnRight)
	await get_tree().create_timer(0.5).timeout
	_check("right: the quiz page, right arrow off", popup.getCurPageIndex() == 3 and popup._btnRight.disabled \
		and (popup.ui("_lbTitle") as Label).text == Localization.text("TXT_TITLE_QUIZ"))
	_check("2 quiz questions", popup.getQuestions().size() == 2)
	await _shot("channel_mission_help_quiz")

	# quiz: nothing chosen -> -1 (toast), status stays idle
	var q0: ChannelMissionQuiz = popup.getQuestions()[0]
	var q1: ChannelMissionQuiz = popup.getQuestions()[1]
	popup.onclickOk()
	_check("nothing chosen: idle", popup._status == ChannelMissionConstants.QUIZ_STATUS.IDLE and popup._btnOk.visible)
	# a wrong answer -> retry, locked
	q0._answer[0].onClick()
	q1._answer[0].onClick()
	popup.onclickOk()
	_check("a wrong answer: retry + locked", popup._status == ChannelMissionConstants.QUIZ_STATUS.REPLAY \
		and (popup.ui("_lbBtnOk") as Label).text == Localization.text("TXT_RESET_QUIZ") and q0._imgLock.visible \
		and q0._answer[0]._imgStatus.visible and not q0._answer[0].isCorrect() and q1._answer[0].isCorrect())
	await _shot("channel_mission_quiz_wrong")
	popup.onclickOk()
	_check("retry: reset", popup._status == ChannelMissionConstants.QUIZ_STATUS.IDLE and not q0._imgLock.visible \
		and q0._selected == null)
	q0._answer[2].onClick()
	q1._answer[0].onClick()
	popup.onclickOk()
	_check("all right: done mark, OK hidden", not popup._btnOk.visible and popup._imgStatus.visible)
	await get_tree().create_timer(0.6).timeout
	await _shot("channel_mission_quiz_done")
	popup.handleTouch(popup._btnLeft)
	popup.handleTouch(popup._btnLeft)
	popup.handleTouch(popup._btnLeft)
	_check("left x3: ZaloPay page, left arrow off", popup.getCurPageIndex() == 0 and popup._btnLeft.disabled)
	await _closePopup()
	_check("closed", _popup() == null)

	# ── MISSION_SUBMIT (guide read on ZLP) -> the mission finishes ──
	p = _pk(PacketId.MISSION_SUBMIT)
	p.putByte(0)
	p.putByte(CH.ZLP)
	p.putBool(true)
	_check("MISSION_SUBMIT handled", _send(p))
	_check("ZLP guide mission finished", data.getMission(MID.READ_HELP_ZLP).isFinished())
	p = _pk(PacketId.MISSION_CLAIM)
	p.putByte(0)
	p.putByte(MID.READ_HELP_ZLP)
	p.putBool(true)
	_send(p)
	_check("MISSION_CLAIM: claimed, stars +1", data.getMission(MID.READ_HELP_ZLP).isClaimed() and data.getMilestoneCurrent() == 3)

	# ── the do-quest mode: page fixed, countdown ──
	popup = module.showMissionHelpPopup(CH.ZING, true)
	await get_tree().create_timer(0.3).timeout
	_check("do quest: Zing page, timer 15, dots hidden", popup.getCurPageIndex() == 1 and popup.ui("_lbTimer").visible \
		and (popup.ui("_lbTimer") as Label).text == "15" and not popup.ui("_panelDots").visible)
	popup.updateTime(15)
	_check("do quest: time out -> check mark", popup.ui("_imgCheck").visible and not popup.ui("_lbTimer").visible)
	await _closePopup()

	# ── no question: no quiz page ──
	data.setQuestions([])
	popup = module.showMissionHelpPopup(CH.ZLP, false)
	await get_tree().create_timer(0.3).timeout
	_check("no question: 3 pages", popup.getNumPage() == 3 and popup.getCurPageIndex() == 0 and popup._dots.size() == 3)
	await _closePopup()

	# ── the shop's help button ──
	data.setQuestions(qs)
	var me := LobbyModule.getInstance().getMyUserInfo()
	me["userId"] = 782001
	me["level"] = 60
	var sm := ShopModule.getInstance()
	var prices := [20000.0, 50000.0]
	var s := _pk(PacketId.SHOP_INFO)
	s.putByte(ST.SHOP_GOLD)
	s.putByte(CH.ZLP)
	s.putByte(3)
	for ch in [CH.ZLP, CH.ATM, CH.SMS]:
		s.putByte(ch)
		s.putInt(0)
		s.putByte(prices.size())
		for i in prices.size():
			s.putInt(100 + i)
			s.putDouble(prices[i])
			s.putInt(7 if ch != CH.SMS else ShopConstant.SHOP_MASK_VIETTEL)
			s.putInt(int(prices[i]) * 100)
			s.putByte(0)
	s.putByte(1)  # location (byte)
	s.putByte(0)  # partner
	s.putInt(1)  # location
	s.putByte(0)  # token rates
	sm.cmdSendShopInfo(ST.SHOP_GOLD, func(): pass)
	_check("shop info handled", sm.onGameMessage(PacketId.SHOP_INFO, s.getData()))
	var view := sm.showShop(0, 0, ST.SHOP_GOLD)
	await get_tree().create_timer(0.8).timeout
	_check("shop: ZLP active, help shown", view != null and view.getActiveChannel() == CH.ZLP and view.ui("btnHelp").visible)
	await _shot("channel_mission_shop_help")
	view.activeChannel(CH.SMS)
	_check("SMS: no help", not view.ui("btnHelp").visible)
	view.activeChannel(CH.ATM)
	_check("ATM: help", view.ui("btnHelp").visible)
	(view.ui("btnHelp") as BaseButton).pressed.emit()
	await get_tree().create_timer(0.6).timeout
	popup = _popup()
	_check("help button: the ATM guide", popup != null and popup.getCurPageIndex() == 2)
	await _shot("channel_mission_shop_help_popup")
	await _closePopup()
	data.reset()
	return _fail
