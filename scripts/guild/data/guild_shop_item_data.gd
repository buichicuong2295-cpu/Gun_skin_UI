## GuildShopItemData — ported from src/game/guild/data/GuildShopItemData.js
## A guild shop item: the item (ItemGiftData), point cost, guild level required, weekly limit {current, max}.
class_name GuildShopItemData
extends RefCounted

var _shopID := 0
var _itemData: ItemGiftData = null
var _pointCost := 0.0
var _available := false
var _requiredGuildLevel := 0
var _limited = null  # {current, max} or null


## ica.proto.guild.GuildShopItem
static func parseFromFlatObj(o: Dictionary) -> GuildShopItemData:
	var info := GuildShopItemData.new()
	info.setShopID(int(o.get("shopID", 0)))
	var gift: Dictionary = o.get("itemData") if o.get("itemData") != null else {}
	info.setItemData(ItemGiftData.createFromDataGifts([gift])[0])
	info.setPointCost(float(o.get("pointCost", 0)))
	info.setAvailable(bool(o.get("available", false)))
	info.setRequiredGuildLevel(int(o.get("guildLevelRequire", 0)))
	var limited = o.get("limited")
	if limited != null:
		info.setLimited({"current": int(limited.get("current", 0)), "max": int(limited.get("max", 0))})
	return info


func getShopID() -> int: return _shopID
func setShopID(value: int) -> void: _shopID = value


func getItemId() -> int:
	return _itemData.getID() if _itemData else 0


func getItemData() -> ItemGiftData: return _itemData
func setItemData(value: ItemGiftData) -> void: _itemData = value
func getPointCost() -> float: return _pointCost
func setPointCost(value: float) -> void: _pointCost = value
func getAvailable() -> bool: return _available
func setAvailable(value: bool) -> void: _available = value
func getRequiredGuildLevel() -> int: return _requiredGuildLevel
func setRequiredGuildLevel(value: int) -> void: _requiredGuildLevel = value
func getLimited(): return _limited
func setLimited(value) -> void: _limited = value
func isLimited() -> bool: return _limited != null


func getRemainingLimit() -> int:
	if _limited == null:
		return 0
	return int(_limited["max"]) - int(_limited["current"])
