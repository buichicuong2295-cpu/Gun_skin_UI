## InventoryUtils — inventory helpers spread over the JS item module: ItemsManager.getInventoryConsumableItems /
## getInventoryEquipItems / getInventoryAquariumItems, ItemConfigData.getHtmlDescription / getAttributesDescription /
## hasAttribute / getAttributeValue (+ ItemAttributesData.getAttributeText), ItemsManager.checkItemIsFishSkinDefault /
## getFishBuff, InventoryItemUI.Config / getItemTargetSize,
## Utility.second2Exp.
## TODO(GĐ3): event token descriptions (EventManager), endless boss stats.
class_name InventoryUtils
extends RefCounted

const ID := ItemConstants.ITEM_ID
const CAT := ItemConstants.CATEGORY
const ATT := ItemConstants.ATTRIBUTE_TYPE

## InventoryItemUI.Config.Type
const BUTTON_TYPE := {
	"Normal": {"frame": "inventory_frame_equip_blue.png", "button": "inventory_base_item_normal.png", "txtColor": Color("#0e52c2")},
	"BonusGold": {"frame": "inventory_frame_equip_red.png", "button": "inventory_base_item_red.png", "txtColor": Color("#FFFF00"),
		"txtOutlineColor": Color("#562F1F")},
	"TimeExp": {"frame": "inventory_frame_equip_blue.png", "button": "inventory_base_item_blue.png", "txtColor": Color("#0e52c2")},
	"TimeItemBuff": {"frame": "inventory_frame_equip_green.png", "button": "inventory_base_item_green.png", "txtColor": Color("#007860")},
	"Eternal": {"frame": "inventory_frame_equip_yellow.png", "button": "inventory_base_item_yellow.png", "txtColor": Color("#9b310c")},
	"Secret": {"frame": "inventory_frame_equip_violet.png", "button": "inventory_base_item_secret.png", "txtColor": Color("#FFFF00"),
		"txtOutlineColor": Color("#562F1F")},
}


## ItemsManager.getInventoryConsumableItems: freemode + buff + blind box pieces + offer coupons + interact items,
## amount descending
static func getInventoryConsumableItems() -> Array:
	var im := ItemsManager.getInstance()
	var items := []
	for cat in [CAT.FREEMODE, CAT.BUFF_ITEM, CAT.BB_GUN_PIECE, CAT.OFFER_COUPON]:
		items.append_array(im.getItemsInventoryByCategory(cat, false))
	for id in [ID.HEART, ID.RING, ID.LIXI, ID.VIP_COUPON]:
		var item := im.getItemInventory(id)
		if item:
			items.append(item)
	ItemsManager._stableSort(items, func(a: ItemData, b: ItemData): return b.getAmount() - a.getAmount())
	return items


## ItemsManager.getInventoryEquipItems: EQUIPABLE group + shield, exp descending
static func getInventoryEquipItems() -> Array:
	if PrototypeQA.enabled():
		return PrototypeQA.inventory_test_skins()
	var items := getItemsInventoryByGroup(ItemConstants.GROUP.EQUIPABLE)
	var shield := ItemsManager.getInstance().getItemInventory(ID.SHIELD)
	if shield:
		items.append(shield)
	ItemsManager._stableSort(items, func(a: ItemData, b: ItemData): return b.getExp() - a.getExp())
	return items


static func getInventoryAquariumItems() -> Array:
	return getItemsInventoryByGroup(ItemConstants.GROUP.AQUARIUM)


## ItemsManager.getItemsInventoryByGroup(group)
static func getItemsInventoryByGroup(group: String) -> Array:
	var im := ItemsManager.getInstance()
	var arr := []
	for id in im._inventoryItems:
		var config := im.getItemConfig(id)
		if config and config.getGroup() == group:
			arr.append(im._inventoryItems[id])
	return arr


## ItemConfigData.getAttributeValue(type): 0 when the item has no such attribute
static func getAttributeValue(config: ItemConfigData, type: int) -> float:
	for a in config.getAttributes():
		if a and a["type"] == type:
			return a["value"]
	return 0


## ItemsManager.checkItemIsFishSkinDefault(id)
static func checkItemIsFishSkinDefault(id: int) -> bool:
	var config := ItemsManager.getInstance().getItemConfig(id)
	return config != null and config.getCategory() == CAT.FISH_SKIN and config.isSkinDefault()


## ItemsManager.getFishBuff(fishType): the exp bonus of the owned (available) skins of a fish type
static func getFishBuff(fishType: int) -> float:
	var im := ItemsManager.getInstance()
	var value := 0.0
	for id in im._inventoryItems:
		var item: ItemData = im._inventoryItems[id]
		var config := im.getItemConfig(item.getId()) if item else null
		if config == null or not im.checkItemCategory(config.getId(), CAT.FISH_SKIN) or config.getFishType() != fishType:
			continue
		if item.isAvailable():
			for att in config.getAttributes():
				if att["type"] == ATT.BONUS_FISH_EXP or att["type"] == ATT.BONUS_EXP:
					value += att["value"]
					break
	return value


static func hasAttribute(config: ItemConfigData, type: int) -> bool:
	for a in config.getAttributes():
		if a and a["type"] == type:
			return true
	return false


## ItemConfigData.getAttributesDescription: "attDes" of the config, else the attribute lines
static func getAttributesDescription(config: ItemConfigData) -> String:
	var attDes = config.data.get("attDes", "")
	if attDes is String and attDes != "":
		return attDes
	var lines := []
	for a in config.getAttributes():
		var s := getAttributeText(a["type"], a["value"])
		if s != "":
			lines.append(s)
	return "\n".join(lines)


## ItemAttributesData.getAttributeText(ignoreZero = true)
static func getAttributeText(type: int, value: float, ignoreZero: bool = true) -> String:
	if value == 0 and ignoreZero:
		return ""
	var n := str(roundi(value))
	match type:
		ATT.BONUS_EXP, ATT.BONUS_FISH_EXP:
			return Localization.text("txt_plus_exp").replace("@n@", n).to_upper()
		ATT.BONUS_GOLD:
			return ("+@n@% @resource@").replace("@n@", n).replace("@resource@", Localization.text("txt_gold")).to_upper()
		ATT.BONUS_ATTACKS_SPEED:
			return Localization.text("txt_plus_attack_speed").replace("@n@", n)
		ATT.BONUS_USE_ITEM_SUPER_MODE:
			return Localization.text("txt_bonus_use_item").replace("@n@", n)
		ATT.BONUS_RANKING_POINT:
			return Localization.text("txt_bonus_ranking_point").replace("@n@", n)
	return ""


## ItemConfigData.getHtmlDescription -> getCommonDescription
static func getHtmlDescription(config: ItemConfigData) -> String:
	var id := config.getId()
	var cat := config.getCategory()
	if cat == CAT.OFFER_COUPON:  # ItemOfferCouponConfigData: the percent, the running coupons, the max count
		return OfferCouponUtils.getHtmlDescription(id)
	if id in [ID.VIP_COUPON, ID.VIP_COUPON_GOLD, ID.VIP_COUPON_BONUS_GOLD, ID.SUMMON_BOSS, ID.VIP_COUPON_BONUS, ID.PIGGY_BONUS] \
			or cat in [CAT.BUFF_ITEM, CAT.OFFER_COUPON, CAT.CARD_CHEST]:
		return config.getDescription().replace("{name}", config.getName())
	if cat == CAT.BB_GUN_PIECE:  # ItemConfigData.getCommonDescription: the pieces a box needs, highlighted
		var desc := config.getDescription()
		var exchange = BlindBoxManager.getInstance().getBlindBoxExchangeItem(id)
		if exchange:
			desc = desc.replace("{number}", str(exchange["quantity"]))
		desc = desc.replace("{name}", config.getName())
		return desc.replace("<a>", "<font color=#FFF407 outline=none> ").replace("</a>", "</font>")
	if id == ID.MEMBER_SHIP_TOKEN:
		return Localization.text("txt_member_ship_token_des")
	var att := getAttributesDescription(config)
	if id == ID.SHIELD:
		return Localization.text(att)
	return att if att != "" else config.getDescription()


## InventoryItemUI.Config.getButtonType(itemConfig)
static func getButtonType(config: ItemConfigData) -> Dictionary:
	if config == null:
		return BUTTON_TYPE.Normal
	if hasAttribute(config, ATT.SECRET_SKIN):
		return BUTTON_TYPE.Secret
	if hasAttribute(config, ATT.ETERNAL_ITEM):
		return BUTTON_TYPE.Eternal
	if hasAttribute(config, ATT.BONUS_USE_ITEM_SUPER_MODE):
		return BUTTON_TYPE.TimeItemBuff
	if hasAttribute(config, ATT.BONUS_GOLD):
		return BUTTON_TYPE.BonusGold
	if checkItemUseTime(config.getId()):
		return BUTTON_TYPE.TimeExp
	return BUTTON_TYPE.Normal


## InventoryItemUI.getItemTargetSize(itemId)
static func getItemTargetSize(itemId: int) -> Vector2:
	match itemId:
		ID.YONE_GUN, ID.YONE_SECRET_GUN, ID.THANH_GIONG_SECRET_GUN:
			return Vector2(135, 135)
		ID.INUYASHA_GUN, ID.SUKUNA_GUN, ID.AZIR_GUN, ID.CELL_GUN, ID.BARAN_GUN:
			return Vector2(140, 140)
		ID.SAILOR_MOON_GUN, ID.MABU_SECRET_GUN, ID.AZIR_SECRET_GUN, ID.UTA_SECRET_GUN, ID.TANKFORMER_SECRET_GUN, \
				ID.VEGETA_GUN, ID.VEGETA_SECRET_GUN:
			return Vector2(125, 125)
	var cat := ItemsManager.getInstance().getItemCategory(itemId)
	if cat in [CAT.GUN_SKIN, CAT.WING, CAT.HUD, CAT.TRAIL]:
		return Vector2(110, 110)
	if cat == CAT.BUFF_ITEM:
		return Vector2(100, 100)
	if cat == CAT.GEM:
		return Vector2(50, 50)
	return Vector2(100, 100)


## ItemsManager.checkItemUseTime(id): items owned for a time (amount = days / expire time)
static func checkItemUseTime(id: int) -> bool:
	var config := ItemsManager.getInstance().getItemConfig(id)
	if config == null:
		return false
	return id == ID.SHIELD or config.getCategory() in [CAT.WING, CAT.GUN_SKIN, CAT.TRAIL, CAT.GEM, CAT.FISH_SKIN,
		CAT.MEMBERSHIP_CARD, CAT.HUD]


## ItemUtils.getCategoryName(category)
static func getCategoryName(category: String) -> String:
	match category:
		CAT.GUN_SKIN:
			return Localization.text("txt_category_gun_skin")
		CAT.WING:
			return Localization.text("txt_category_wings")
		CAT.HUD:
			return Localization.text("txt_category_hud")
		CAT.GEM:
			return Localization.text("txt_category_gem")
		CAT.TRAIL:
			return Localization.text("txt_category_trail")
		CAT.SHIELD:
			return Localization.text("txt_category_shield")
	return Localization.text("txt_category_others")


## Utility.second2Exp(seconds) -> meow.utils.second2Exp: the largest unit above 1
static func second2Exp(seconds: float) -> String:
	var s := roundi(seconds)
	var days := floori(s / 86400.0)
	if floori(days / 365.0) >= 1:
		return str(floori(days / 365.0)) + " " + Localization.text("TXT_YEAR")
	if days > 1:
		return str(days) + " " + Localization.text("day_text")
	var hours := floori(s / 3600.0)
	if hours > 1:
		return str(hours) + " " + Localization.text("hour_text")
	var mins := floori(s / 60.0)
	if mins > 1:
		return str(mins) + " " + Localization.text("minute_text")
	return str(s) + " " + Localization.text("second_text")
