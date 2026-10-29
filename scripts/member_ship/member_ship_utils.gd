## MemberShipUtils — ported from src/game/member-ship/MemberShipUtils.js
## The rank's files (popup header, profile popup / frame, card, card name, icons, close button), the rank effects
## (Than Long card: the diamond facet sparkle; Than Long / Con Bang icons: the Icon_TL_CB spine, Than Long's with the
## sparkle), the rating texts (buildRatingText) and the HtmlTextBuilder strings they use.
class_name MemberShipUtils
extends RefCounted


static func getPopupFile(cardId: int) -> String:
	match cardId:
		1: return Res.background_member_ship_popup_1  # ca he
		2: return Res.background_member_ship_popup_2  # ca noc
		3: return Res.background_member_ship_popup_3  # tien ca vang
		4: return Res.background_member_ship_popup_3  # than ma
		5: return Res.background_member_ship_popup_4  # than tai
		6: return Res.background_member_ship_popup_5  # than long
		7: return Res.background_member_ship_popup_7  # con bang
		8: return Res.background_member_ship_popup_2  # ca ho: the blue header art of ca noc
	return Res.background_member_ship_popup_5


static func getPopupProfile(cardId: int) -> String:
	match cardId:
		1: return Res.background_profile_popup_member_1
		2: return Res.background_profile_popup_member_2
		3: return Res.background_profile_popup_member_3
		4: return Res.background_profile_popup_member_4
		5: return Res.background_profile_popup_member_5
		6: return Res.background_profile_popup_member_6  # than long
		7: return Res.background_profile_popup_member_7  # con bang
		8: return Res.background_profile_popup_member_8  # ca ho
	return Res.background_profile_popup_member_1  # (JS: res.background.member_ship.popup_member_1, undefined)


static func getProfileFrameFile(memberId: int) -> String:
	if memberId <= 0:
		return "frame_member_ship_profile_1.png"
	return "frame_member_ship_profile_%d.png" % memberId


static func getCardNameFile(memberId: int) -> String:
	return "txt_member_ship_%d.png" % memberId


static func getCardFile(memberId: int) -> String:
	return "member_card_%d.png" % memberId


static func getCardIconFile(memberId: int) -> String:
	return "member_icon_%d.png" % memberId


static func getCardIconSmallFile(memberId: int) -> String:
	return "member_icon_small_%d.png" % memberId


## the Ca Ho icon centre as a fraction of the card (the art is off centre; measured on the MemberShipPopup card)
const CA_HO_ICON_ANCHOR := Vector2(0.553, 0.511)


## alignCardIcon(imgIcon, imgCard, memberId): the icon (a child of the card image) of the rank: Ca Ho at
## CA_HO_ICON_ANCHOR, the other ranks back at the layout position (the card is reused for another rank: extend popup,
## card list). Call it AFTER the card texture loaded (the new card size).
static func alignCardIcon(imgIcon: Control, imgCard: Control, memberId: int) -> void:
	if not imgIcon.has_meta(&"layoutPos"):
		imgIcon.set_meta(&"layoutPos", Vector2(UIUtils.getCocosX(imgIcon), UIUtils.getCocosY(imgIcon)))
	if memberId == MemberShipConstants.MEMBER_ID.CA_HO:
		UIUtils.setCocosPosition(imgIcon, imgCard.size * CA_HO_ICON_ANCHOR)
	else:
		UIUtils.setCocosPosition(imgIcon, imgIcon.get_meta(&"layoutPos"))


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


# ──────────────────────── Rank effects ────────────────────────

## the diamond facet sparkle of the Than Long card (DiamondFacet.fsh uniforms without "u_")
const CARD_DIAMOND_SPARKLE := {cells = 7.0, jitter = 0.3, tilt = 0.9, sharp = 6.5, glint = 2.6, spin = 12.0,
	sweeps = 8.0, edge = 0.22, star = 1.0, starRate = 0.35}
## as the card but a twice denser grid (the spine icon is much smaller than the card)
const ICON_DIAMOND_SPARKLE := {cells = 14.0, jitter = 0.3, tilt = 0.9, sharp = 6.5, glint = 2.6, spin = 12.0,
	sweeps = 8.0, edge = 0.22, star = 1.0, starRate = 0.35}
const DIAMOND_FACET_PERIOD := 36.0  # ShaderUtils.DIAMOND_FACET_PERIOD
const DIAMOND_FACET_SHADER := "res://shaders/member_ship_diamond_facet.gdshader"
## the lozenge plate behind the animal of the Icon_TL_CB spine (sheet member-ship)
const ICON_SPINE_BG := "member_icon_spine_bg.png"


## AnimationUtils.diamondSparkle: the facet shader on a node (size = its local rect), random seed and phase
static func diamondSparkle(node: CanvasItem, params: Dictionary, size: Vector2, origin: Vector2 = Vector2.ZERO) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = load(DIAMOND_FACET_SHADER)
	mat.set_shader_parameter("u_size", size)
	mat.set_shader_parameter("u_origin", origin)
	mat.set_shader_parameter("u_aspect", size.y / size.x if size.x > 0 else 1.0)
	mat.set_shader_parameter("u_period", DIAMOND_FACET_PERIOD)
	mat.set_shader_parameter("u_seed", Vector2(randf() * 100, randf() * 100))
	mat.set_shader_parameter("u_time_offset", randf() * DIAMOND_FACET_PERIOD)
	for k in params:
		mat.set_shader_parameter("u_" + str(k), params[k])
	node.material = mat
	return mat


## applyCardEffect(imgCard, memberId): the rank's effect on a card picture (member_card_* / member_card_small_*);
## call it AFTER every texture load (and after the grayscale: removing the grayscale clears the material). A card
## picture reused for another rank (extend popup, card list) gets its effect removed, only the one put here.
static func applyCardEffect(imgCard: CanvasItem, memberId: int) -> void:
	if imgCard == null:
		return
	if memberId == MemberShipConstants.MEMBER_ID.THAN_LONG:
		var size: Vector2 = (imgCard as Control).size if imgCard is Control else Vector2(100, 100)
		diamondSparkle(imgCard, CARD_DIAMOND_SPARKLE, size)
		imgCard.set_meta(&"_hasCardEffect", true)
	elif imgCard.get_meta(&"_hasCardEffect", false):
		imgCard.material = null
		imgCard.set_meta(&"_hasCardEffect", false)


## the rank with an animated icon (spine Icon_TL_CB) instead of the member_icon_* picture: its animation, "" if none
static func getIconSpineAnim(memberId: int) -> String:
	match memberId:
		MemberShipConstants.MEMBER_ID.THAN_LONG: return "ThanLong"
		MemberShipConstants.MEMBER_ID.CON_BANG: return "ConBang"
	return ""


## setIconSpineBg(spine, visible): the plate under the spine icon (the old "Icon" slot: scale 0.5, centre
## (-0.72, 2.54) y-up)
static func setIconSpineBg(spine: Node2D, visible: bool) -> void:
	var bg := spine.get_node_or_null("_iconSpineBg") as Sprite2D
	if not visible:
		if bg:
			bg.visible = false
		return
	if bg == null:
		var tex := ResMgr.getFrame(ICON_SPINE_BG)
		if tex == null:
			return  # the market's sheet has no plate yet
		bg = Sprite2D.new()
		bg.name = "_iconSpineBg"
		bg.texture = tex
		bg.position = Vector2(-0.72, -2.54)
		bg.scale = Vector2.ONE * 0.5
		bg.z_index = -1
		bg.use_parent_material = false
		spine.add_child(bg)
	bg.visible = true


## applyIconSpineEffect(spine, anim): Than Long's diamond sparkle on the spine (not on its plate)
static func applyIconSpineEffect(spine: Node2D, anim: String, box: Rect2) -> void:
	# (a SpineSprite draws its normal-blend slots with normal_material, not its own material)
	var sp := spine as SpineSprite
	if anim == "ThanLong":
		var mat := diamondSparkle(spine, ICON_DIAMOND_SPARKLE, box.size, box.position)
		if sp:
			spine.material = null
			sp.normal_material = mat
		spine.set_meta(&"_hasIconEffect", true)
	elif spine.get_meta(&"_hasIconEffect", false):
		spine.material = null
		if sp:
			sp.normal_material = null
		spine.set_meta(&"_hasIconEffect", false)


## applyIconSpine(imgIcon, memberId, withBg): the spine icon of the rank over the icon picture (call it AFTER the
## picture's texture load: the picture keeps the size / layout, only its drawing is hidden), fit in the picture's
## rect, centred on its bounds. withBg: the icon is NOT on a card picture -> the plate under the animal. A picture
## reused for another rank gets its static look back.
static func applyIconSpine(imgIcon: Control, memberId: int, withBg: bool = false) -> void:
	if imgIcon == null:
		return
	var anim := getIconSpineAnim(memberId)
	var spine := imgIcon.get_node_or_null("_iconSpine") as SpineSprite
	if anim == "":
		imgIcon.self_modulate.a = 1.0
		if spine:
			spine.visible = false
		return
	if spine == null:
		spine = SpineUtils.createFromAtlas(Res.spine_member_ship_icon_atlas)
		if spine == null:
			return
		spine.name = "_iconSpine"
		imgIcon.add_child(spine)
		spine.set_meta(&"anim", "")
	imgIcon.self_modulate.a = 0.0
	spine.visible = true
	if str(spine.get_meta(&"anim", "")) != anim:
		spine.get_animation_state().set_animation(anim, true, 0)
		spine.set_meta(&"anim", anim)
	setIconSpineBg(spine, withBg)
	# the skeleton origin is not the picture centre: measure the bounds at scale 1, centre them in the picture,
	# fit the narrower side
	spine.scale = Vector2.ONE
	spine.position = Vector2.ZERO
	spine.update_skeleton(0)
	var sk := spine.get_skeleton()
	var box: Rect2 = sk.get_bounds() if sk else Rect2()
	var size := imgIcon.size
	if box.size.x <= 0 or box.size.y <= 0:
		spine.position = size * 0.5
		return
	var sc := minf(size.x / box.size.x, size.y / box.size.y)
	spine.scale = Vector2.ONE * sc
	spine.position = size * 0.5 - (box.position + box.size * 0.5) * sc
	applyIconSpineEffect(spine, anim, box)


# ──────────────────────── Texts ────────────────────────

## HtmlTextBuilder.create(text)...build(): "<font k=v ...> text </font>" (attrs in order)
static func font(text, attrs: Dictionary) -> String:
	var parts := []
	for k in attrs:
		parts.append("%s=%s" % [k, attrs[k]])
	return "<font" + ((" " + " ".join(parts)) if parts.size() > 0 else "") + "> " + str(text) + " </font>"


## HtmlTextBuilder.appendImage(src, scale)
static func img(src: String, scale: float = 1.0) -> String:
	return "<img src=#" + src + ("" if scale == 1.0 else " scale=" + str(scale)) + ">"


## createHighlightedTextBuilder(text, fontSize).build(): gold text with a brown outline
static func highlighted(text, fontSize: int) -> String:
	return font(text, {"outline": "#562F1F,2", "size": fontSize, "color": "#FCCE00"})


## the rank name in the gold font of every rating sentence
static func getHighlightedCardName(memberId: int) -> String:
	var name := Localization.text("txt_member_ship_card_%d" % memberId)
	return "<font size=25 color=#FCCE00 outline=#562F1F,2>" + " " + name + "</font>"


## buildRatingText(cardId, type, previousCardId): the texts of the monthly rating popups, shared by
## MemberShipCongratPopup (no vouchers: title + note) and MemberShipResetPopup (with vouchers: + voucherNote);
## {title, note, voucherNote} with the fonts in.
static func buildRatingText(cardId: int, type: int, previousCardId: int = 0) -> Dictionary:
	var R := MemberShipConstants.RATING
	# the insurance sentence needs the old and the new rank, else the plain down copy
	if type == R.DOWN_INSURED and not (cardId > 0 and previousCardId > 0):
		type = R.DOWN
	var title := ""
	var note := ""
	var voucherNote := ""
	match type:
		R.DOWN_INSURED:
			title = Localization.text("txt_member_ship_down_rank")
			note = Localization.text("txt_member_notify_rank_down_insured")
			voucherNote = Localization.text("txt_gift_voucher_reward_1")
		R.DOWN:
			title = Localization.text("txt_what_a_pity")
			note = Localization.text("txt_none_member_ship") if cardId <= 0 else Localization.text("txt_member_notify_rank_down")
			voucherNote = Localization.text("txt_gift_voucher_reward_1")
		R.KEEP:
			if cardId <= 0:
				title = Localization.text("notice_text")
				note = Localization.text("txt_member_notify_none")
				voucherNote = Localization.text("txt_gift_voucher_reward_3")
			else:
				title = Localization.text("txt_congrat")
				note = Localization.text("txt_member_notify_rank_keep")
				voucherNote = Localization.text("txt_gift_voucher_reward_2")
	note = "<font size=23 color=#FFFFFF outline=#562F1F,2>" + note + "</font>"
	if type == R.DOWN_INSURED:
		# {1} the old rank with the insurance, {2} the rank getting the benefits this month
		note = note.replace("{1}", getHighlightedCardName(previousCardId))
		note = note.replace("{2}", getHighlightedCardName(cardId))
	else:
		note = note.replace("{1}", getHighlightedCardName(cardId))
	return {"title": title, "note": note, "voucherNote": voucherNote}
