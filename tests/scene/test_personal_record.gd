## Personal records offline: PERSONAL_RECORD_INFO (protobuf) -> data, profile titles tab (rows, shown title first,
## total buffs), CHANGE_TITLE, NOTIFY -> congratulation popup, album (years, book, summary), icons, red dots.
## Run: godot --path . res://tests/runner.tscn -- res://tests/scene/test_personal_record.gd [shot_dir]
extends Node

const ATT := ItemConstants.ATTRIBUTE_TYPE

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


## protobuf response packet: controller 1, cmd (short), error 0, int32 LE length, message bytes
static func _proto(cmd: int, type: String, msg: Dictionary) -> PackedByteArray:
	var body := Proto.encode(type, msg)
	var data := PackedByteArray([1, (cmd >> 8) & 0xFF, cmd & 0xFF, 0])
	var n := body.size()
	data.append_array(PackedByteArray([n & 0xFF, (n >> 8) & 0xFF, (n >> 16) & 0xFF, (n >> 24) & 0xFF]))
	data.append_array(body)
	return data


static func _bytes(cmd: int, a: int, b: int) -> PackedByteArray:
	var p := OutPacket.new(cmd)
	p.putByte(1)
	p.putShort(cmd)
	p.putByte(0)
	p.putByte(a)
	p.putByte(b)
	return p.getData()


static func _rec(id: int, level: int, maxLevel: int, amount: int, nextRequire: int, exp: float) -> Dictionary:
	var r := {"id": id, "level": level, "requireCount": maxLevel, "amount": amount, "nextRequire": nextRequire}
	if exp > 0:
		r["buffs"] = [{"skill": ATT.BONUS_EXP, "value": exp}]
	return r


func run() -> int:
	var args := OS.get_cmdline_user_args()
	_shots = args[1] if args.size() > 1 else ""
	var info := LobbyModule.getInstance().getMyUserInfo()
	info["userId"] = 999003
	info["level"] = 30
	UserData.setBoolFromKey("PERSONAL_RECORD_FIRST_JOIN_999003", false)
	var scene := Control.new()
	scene.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	await get_tree().process_frame
	get_tree().root.add_child(scene)
	get_tree().current_scene = scene
	var h := PersonalRecordNetworkHandler.getInstance()
	var d := PersonalRecordData.getInstance()
	var year := d.getCurrentYear()
	var ID := PersonalRecordUtils.ID
	var msg := {"selectTitleId": ID.CATCH_DRAGON, "currentYear": year, "records": [
		_rec(ID.LOGIN, 2, 9, 12, 20, 2), _rec(ID.CATCH_DRAGON, 5, 9, 40, 60, 5), _rec(ID.BOMB, 0, 9, 3, 10, 0),
		_rec(ID.CATCH_FOX, 9, 9, 500, 500, 10), _rec(ID.BIGGEST_BOSS_GOLD, 1, 9, 1234567, 5000000, 1)],
		"yearlyRecords": [{"year": year - 1, "records": [_rec(ID.LOGIN, 7, 9, 99, 100, 3), _rec(ID.CHAT, 2, 9, 5, 10, 1)]},
			{"year": year, "records": [_rec(ID.LOGIN, 2, 9, 12, 20, 2), _rec(ID.CATCH_DRAGON, 5, 9, 40, 60, 5),
				_rec(ID.CATCH_FOX, 9, 9, 500, 500, 10), _rec(ID.BIGGEST_BOSS_GOLD, 1, 9, 1234567, 5000000, 1)]}]}
	_check("PERSONAL_RECORD_INFO handled", h.onGameMessage(PacketId.PERSONAL_RECORD_INFO,
		_proto(PacketId.PERSONAL_RECORD_INFO, "profile.ResponsePersonalRecordInfo", msg)))
	_check("records parsed", d.isAvailable() and d.getMilestones().size() == 5 and d.getPersonalRecordShowOff() == ID.CATCH_DRAGON \
		and d.getMilestone(ID.CATCH_DRAGON).getAttributes()[0]["value"] == 5.0 and d.getYearlyRecords().size() == 2)
	_check("buffs summed", d.getPersonalAttribute(ATT.BONUS_EXP) == 18.0 and d.getAttributesText() != "+0% EXP")
	_check("red dot until seen", d.checkReddot() and d.hasTitle())
	_check("medal levels", PersonalRecordUtils.getMedalLevel(2) == 1 and PersonalRecordUtils.getMedalLevel(5) == 2 \
		and PersonalRecordUtils.getMedalLevel(9) == 3 and PersonalRecordUtils.getMedalLevel(0) == 1)
	_check("year summary", d.getTitlesDescriptionForYear(year - 1).begins_with(Localization.text("txt_total") + ": 2"))
	_check("boss gold format", PersonalRecordIcon._formatBossGold(1234567) == "1.23M" and PersonalRecordIcon._formatBossGold(999) == "999")

	UserData.setBoolFromKey("TUTORIAL_ALBUM_POPUP", false)
	UserData.setBoolFromKey("TUTORIAL_ALBUM_RECORD", false)
	var layer := ProfileLayer.showLayer(ProfileLayer.INDEX.RANKING)
	await get_tree().create_timer(0.5).timeout
	_check("tab red dot", layer._btns[ProfileLayer.INDEX.PERSONAL_RECORD].get_node("reddot_personal_record").visible)
	layer._onBtnFeatureClicked(ProfileLayer.INDEX.PERSONAL_RECORD)
	await get_tree().create_timer(0.5).timeout
	var pp := layer._personalRecordPanel
	_check("titles tab: 5 rows, shown title first", layer._index == ProfileLayer.INDEX.PERSONAL_RECORD and pp.visible \
		and pp._milestones.size() == 5 and pp._milestones[0].getID() == ID.CATCH_DRAGON \
		and pp._milestones[0].getState() == PersonalRecordMilestone.STATE.ACTIVE and pp._milestones[1].getID() == ID.CATCH_FOX)
	_check("locked row dimmed", pp._milestones[4].getID() == ID.BOMB and pp._milestones[4]._layoutDisable.visible)
	_check("red dot gone once seen", not d.checkReddot() \
		and not layer._btns[ProfileLayer.INDEX.PERSONAL_RECORD].get_node("reddot_personal_record").visible)
	_check("icons drawn", pp._milestones[0]._icon._imgMedal.texture != null and pp._milestones[0]._icon._imgIcon.texture != null)
	_check("album button: light sweep + hint hand", pp.ui("_btnAlbum").material is ShaderMaterial 		and is_instance_valid(pp._hintAlbum) and pp._hintAlbum.get_parent() == pp.ui("_btnAlbum").get_parent())
	await _shot("personal_record_panel")
	# CHANGE_TITLE ok -> fox is shown
	h.onGameMessage(PacketId.PERSONAL_RECORD_CHANGE_TITLE, _bytes(PacketId.PERSONAL_RECORD_CHANGE_TITLE, ID.CATCH_FOX, 1))
	await get_tree().process_frame
	var fox: PersonalRecordMilestone = pp._getMilestone(ID.CATCH_FOX)
	_check("title changed", d.getPersonalRecordShowOff() == ID.CATCH_FOX and fox.getState() == PersonalRecordMilestone.STATE.ACTIVE \
		and pp._getMilestone(ID.CATCH_DRAGON).getState() == PersonalRecordMilestone.STATE.DEACTIVE)
	# hint on a medal
	pp.showRecordHint(fox._icon, fox.getData())
	await get_tree().create_timer(0.3).timeout
	_check("record hint", pp._hint.visible)
	# NOTIFY: new record -> kept, info asked again; the tab shows the congratulation popup
	h.onGameMessage(PacketId.PERSONAL_RECORD_NOTIFY, _bytes(PacketId.PERSONAL_RECORD_NOTIFY, ID.HOPE_STAR, 3))
	h.onGameMessage(PacketId.PERSONAL_RECORD_NOTIFY, _bytes(PacketId.PERSONAL_RECORD_NOTIFY, ID.LOGIN, 3))
	_check("new records kept", d.getNewRecords().size() == 2 and d.isUpdated())
	h.onGameMessage(PacketId.PERSONAL_RECORD_INFO, _proto(PacketId.PERSONAL_RECORD_INFO, "profile.ResponsePersonalRecordInfo", msg))
	await get_tree().create_timer(0.8).timeout
	var cp := pp._congratulationPopup
	_check("congratulation popup with 2 medals", is_instance_valid(cp) and cp.visible and cp._listIcon.size() == 2 \
		and d.getNewRecords().is_empty())
	await _shot("personal_record_congratulation")
	if is_instance_valid(cp):
		cp.hide_popup()
		await get_tree().create_timer(0.5).timeout
	# album: cover of this year, open the book, flip to last year
	pp._onBtnSelectTitleClicked()
	await get_tree().create_timer(0.6).timeout
	var al := pp._albumPopup
	_check("album opened: hint hand gone", pp._hintAlbum == null and UserData.getBoolFromKey("TUTORIAL_ALBUM_POPUP", false))
	_check("album cover: 2 tutorial hint hands, light sweep on open", is_instance_valid(al) and al._nodeHints.size() == 2 		and al.ui("_btnOpen").material is ShaderMaterial)
	_check("album cover", is_instance_valid(al) and al._selectedYear == year and al.ui("_layoutCover").visible \
		and not al.ui("_btnPrevYear").has_meta(&"_disabled") and al.ui("_btnNextYear").has_meta(&"_disabled"))
	await _shot("personal_record_album_cover")
	al._onChangeToLayoutTitle()
	await get_tree().create_timer(0.5).timeout
	_check("album book: hint hands gone", al._nodeHints.is_empty())
	_check("album book: 4 medals, summary", al.ui("_layoutBook").visible and al._listIcon.size() == 4 \
		and (al.ui("_txtSummary") as Label).text.contains("4"))
	al.showTitleDescription(d.getAllRecordOfYear(year)[0], al._listIcon[0])
	await get_tree().create_timer(0.4).timeout
	_check("medal description callout", al.ui("_nodeTitleDescription").visible)
	await _shot("personal_record_album_book")
	al._onChangeToLayoutYear()
	await get_tree().create_timer(0.3).timeout
	al._onBtnPrevYearClicked()
	await get_tree().create_timer(0.5).timeout
	_check("previous year", al._selectedYear == year - 1 and al.ui("_btnPrevYear").has_meta(&"_disabled") \
		and not al.ui("_btnNextYear").has_meta(&"_disabled"))
	al._onChangeToLayoutTitle()
	await get_tree().create_timer(0.3).timeout
	_check("last year's 2 medals", al._listIcon.size() == 2)
	al._onBtnCloseClicked()
	await get_tree().create_timer(0.5).timeout
	_check("album hidden, reset to the cover", not al.visible and al.ui("_layoutCover").visible)
	return _fail
