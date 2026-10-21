## VipUtils — ported from src/game/vip/VipUtils.js
## Names, icons, boards and glows per VIP type; benefit icons / names / formatted values; HUD item <-> VIP type;
## benefit order. (getPaymentPack / hasPackPrice wait for the shop port.)
class_name VipUtils
extends RefCounted

const BENEFIT_PRIORITY := [VipConstants.BENEFIT_VIP_COUPON, VipConstants.BENEFIT_VIP_ROOM,
	VipConstants.BENEFIT_VIP_ROOM_ROYAL, VipConstants.BENEFIT_SUPER_MODE_BOOSTER, VipConstants.BENEFIT_PAYMENT_BONUS,
	VipConstants.BENEFIT_DAILY_BONUS, VipConstants.BENEFIT_SHELL_BONUS, VipConstants.BENEFIT_QUEST_BONUS,
	VipConstants.BENEFIT_AVATAR_FRAME, VipConstants.BENEFIT_NEXT_EXTENSION]


static func _byType(type: int, gold: String, platinum: String, diamond: String) -> String:
	match type:
		VipConstants.TYPE_GOLD:
			return gold
		VipConstants.TYPE_PLATINUM:
			return platinum
		VipConstants.TYPE_DIAMOND:
			return diamond
	return ""


static func getVipName(type: int) -> String:
	return _byType(type, Localization.text("txt_personal_record_title_21"),
		Localization.text("txt_personal_record_title_22"), Localization.text("txt_personal_record_title_23"))


static func getVipIcon(type: int) -> String:
	return _byType(type, "vip_icon_gold.png", "vip_icon_platinum.png", "vip_icon_diamond.png")


static func getVipIconSmall(type: int) -> String:
	return _byType(type, "icon_vip_gold_small.png", "icon_vip_platinum_small.png", "icon_vip_diamond_small.png")


static func getVipIconTag(type: int) -> String:
	return _byType(type, "icon_vip_gold_tag.png", "icon_vip_platinum_tag.png", "icon_vip_diamond_tag.png")


static func getVipGlow(type: int) -> String:
	return _byType(type, "vip_glow_gold.png", "vip_glow_platinum.png", "vip_glow_diamond.png")


static func getVipBoard(type: int) -> String:
	return "vip_board_%d.png" % type


static func getBenefitIcon(type: int, vipType: int) -> String:
	if type == VipConstants.BENEFIT_AVATAR_FRAME:
		var s := _byType(vipType, "icon_hud_vip_gold.png", "icon_hud_vip_platinum.png", "icon_hud_vip_diamond.png")
		if s != "":
			return s
	match type:
		VipConstants.BENEFIT_SHELL_BONUS:
			return "lobby_daily_reward.png"
		VipConstants.BENEFIT_QUEST_BONUS:
			return "vip_quest_bonus_icon.png"
		VipConstants.BENEFIT_PAYMENT_BONUS:
			return "icon_offer_freemode.png"
		VipConstants.BENEFIT_NEXT_EXTENSION:
			return "vip_next_extension_icon.png"
		VipConstants.BENEFIT_DAILY_BONUS:
			return "vip_daily_gift_icon.png"
		VipConstants.BENEFIT_VIP_ROOM:
			return "title_vip_room_2.png"
		VipConstants.BENEFIT_VIP_ROOM_ROYAL:
			return "title_vip_room_3.png"
		VipConstants.BENEFIT_SUPER_MODE_BOOSTER:
			return "vip_super_mode_icon.png"
		VipConstants.BENEFIT_VIP_COUPON:
			return "icon_vip_coupon.png"
	return ""


static func getBenefitName(type: int, vipType: int) -> String:
	if type == VipConstants.BENEFIT_AVATAR_FRAME:
		var s := _byType(vipType, "txt_hud_vip_gold", "txt_hud_vip_platinum", "txt_hud_vip_diamond")
		if s != "":
			return Localization.text(s)
	elif type == VipConstants.BENEFIT_VIP_COUPON:
		return Localization.text("txt_item_vip_coupon")
	elif type == VipConstants.BENEFIT_VIP_ROOM or type == VipConstants.BENEFIT_VIP_ROOM_ROYAL:
		return ""
	return Localization.text("txt_vip_benefit_%d" % type)


static func _num(v: float) -> String:
	return str(int(v)) if v == floor(v) else str(v)


static func formatBenefitBonus(value: float, type: int) -> String:
	var day := Localization.text("TXT_DAY").to_lower()
	match type:
		VipConstants.BENEFIT_AVATAR_FRAME, VipConstants.BENEFIT_VIP_COUPON:
			return _num(value) + " " + day
		VipConstants.BENEFIT_DAILY_BONUS:
			return "+" + _num(value) + "/" + day
		VipConstants.BENEFIT_NEXT_EXTENSION:
			return "+" + _num(value) + " " + day
		VipConstants.BENEFIT_PAYMENT_BONUS, VipConstants.BENEFIT_QUEST_BONUS, VipConstants.BENEFIT_SHELL_BONUS:
			return "+" + _num(value) + "%"
		VipConstants.BENEFIT_VIP_ROOM, VipConstants.BENEFIT_VIP_ROOM_ROYAL:
			return Localization.text("txt_vip_room_feature")
		VipConstants.BENEFIT_SUPER_MODE_BOOSTER:
			return "-" + _num(value) + "%"
	return "+" + _num(value) + "%"


static func getAvatarHudIdWithVipType(type: int) -> int:
	match type:
		VipConstants.TYPE_PLATINUM:
			return ItemConstants.ITEM_ID.VIP_PLATINUM_HUD
		VipConstants.TYPE_DIAMOND:
			return ItemConstants.ITEM_ID.VIP_DIAMOND_HUD
	return ItemConstants.ITEM_ID.VIP_GOLD_HUD


static func getVipTypeMapWithAvatarHud(id: int) -> int:
	match id:
		ItemConstants.ITEM_ID.VIP_GOLD_HUD, ItemConstants.ITEM_ID.VIP_COUPON:
			return VipConstants.TYPE_GOLD
		ItemConstants.ITEM_ID.VIP_PLATINUM_HUD:
			return VipConstants.TYPE_PLATINUM
	return VipConstants.TYPE_DIAMOND


## benefits in the display order (VipData.Benefit)
static func sortBenefits(benefits: Array) -> Array:
	var out := benefits.duplicate()
	out.sort_custom(func(a, b): return BENEFIT_PRIORITY.find(a.getType()) < BENEFIT_PRIORITY.find(b.getType()))
	return out


static func getIconByGiftType(type: int) -> String:
	match type:
		VipConstants.GIFT_GOLD:
			return "common_small_gold.png"  # ItemUtils.getItemImageSmall(GOLD)
		VipConstants.GIFT_DIAMOND:
			return "common_small_diamond.png"  # ItemUtils.getItemImageSmall(GEM)
	return "vip_daily_gift_icon.png"


## ActionUtils.idleBtn(btn, scale, fps): the button breathes (scale x1.2 .. x1.35 of `scale`), forever
static func idleBtn(btn: Control, s: float = 0.9, fps: float = 60) -> Tween:
	if not is_instance_valid(btn):
		return null
	btn.pivot_offset = btn.size * 0.5
	btn.scale = Vector2.ONE * s
	var t := btn.create_tween().set_loops()
	for step in [[30, 1.2], [18, 1.3], [4, 1.25], [3, 1.35], [20, 1.2]]:
		t.tween_property(btn, "scale", Vector2.ONE * s * step[1], step[0] / fps)
	return t
