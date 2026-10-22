## MemberShipUtils — ported from src/game/member-ship/MemberShipUtils.js
## The card's popup header / profile popup background and close button files.
class_name MemberShipUtils
extends RefCounted


static func getPopupFile(cardId: int) -> String:
	match cardId:
		1: return Res.background_member_ship_popup_1  # ca he
		2: return Res.background_member_ship_popup_2  # ca noc
		3: return Res.background_member_ship_popup_3  # tien ca vang
		4: return Res.background_member_ship_popup_3  # than ma
		5: return Res.background_member_ship_popup_4  # than tai
		6: return Res.background_member_ship_popup_5  # thanh long
	return Res.background_member_ship_popup_5


static func getPopupProfile(cardId: int) -> String:
	match cardId:
		1: return Res.background_profile_popup_member_1
		2: return Res.background_profile_popup_member_2
		3: return Res.background_profile_popup_member_3
		4: return Res.background_profile_popup_member_4
		5: return Res.background_profile_popup_member_5
		6: return Res.background_profile_popup_member_6
	return Res.background_profile_popup_member_1  # (JS: res.background.member_ship.popup_member_1, undefined)


static func getBtnCloseFile(cardId: int) -> String:
	match cardId:
		1: return "btn_close_member_1.png"
		2: return "btn_close_member_2.png"
	return "btn_close_member_1.png"


## HtmlText.createFromText(text, true) unless the layout already made it an HtmlText
static func html(node: Node) -> HtmlText:
	if node is HtmlText:
		return node as HtmlText
	if node is Label:
		return HtmlText.createFromText(node as Label, true)
	return null


## the benefit rows (MemberShipBenefitMilestone, dy apart, the first topPad lower) in a ScrollList over the layout's
## scroll view (its own scrolling off); returns the milestones. The scroll view must be in the tree (sizes resolved).
static func fillBenefitList(scrollView: Control, benefits: Array, dy: float, topPad: float = 0.0) -> Array:
	if scrollView is ScrollContainer:
		(scrollView as ScrollContainer).horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		(scrollView as ScrollContainer).vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	for c in scrollView.get_children():
		if c is ScrollList:
			scrollView.remove_child(c)
			c.queue_free()
	var list := ScrollList.new()
	list.name = "BenefitList"
	list.position = Vector2.ZERO
	list.size = scrollView.size
	list.custom_minimum_size = scrollView.size
	list.separation = 0
	scrollView.add_child(list)
	var w := scrollView.size.x
	if topPad > 0:
		var pad := Control.new()
		pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pad.custom_minimum_size = Vector2(w, topPad)
		pad.size = pad.custom_minimum_size
		list.add_item(pad)
	var milestones := []
	for info in benefits:
		var row := Control.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.custom_minimum_size = Vector2(w, dy)
		row.size = row.custom_minimum_size
		list.add_item(row)
		var m := MemberShipBenefitMilestone.create()
		m.position = Vector2(w * 0.5, dy * 0.5)
		row.add_child(m)
		m.setMilestoneInfo(info)
		milestones.append(m)
	return milestones


## new Date(seconds * 1000) in local time: {year, month (1-12), day, ...}
static func localDate(seconds: float) -> Dictionary:
	return Time.get_datetime_dict_from_unix_time(int(seconds) + int(Time.get_time_zone_from_system().get("bias", 0)) * 60)
