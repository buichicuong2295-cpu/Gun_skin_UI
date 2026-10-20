## RewardItemData — ported from src/reward-item/data/RewardItemData.js
class_name RewardItemData
extends RefCounted

var _id: int = 0  # Item ID
var _amount: float = 0  # Item Amount
var _exp: float = -1  # Expired time (unix timestamps in second)
var _days: int = 0  # Days (used for information in reward, Ex. 7d Wing, 3d HUD, etc)


func setID(id) -> void: _id = int(id) if id != null else 0
func getID() -> int: return _id
func setAmount(amount) -> void: _amount = float(amount) if amount != null else 0.0
func getAmount() -> float: return _amount
func setEXP(exp) -> void: _exp = float(exp) if exp != null else -1.0
func getEXP() -> float: return _exp
func setDays(days: int) -> void: _days = days
func getDays() -> int: return _days


func addAmount(amount) -> void:
	_amount += float(amount) if amount != null else 0.0


func mergeItem(item: RewardItemData) -> void:
	if _id != item.getID():
		return
	addAmount(item.getAmount())
	if item._exp > _exp:
		_exp = item._exp
	_days += item._days


func getIcon() -> String:
	return ItemUtils.getItemImage(_id)


static func create() -> RewardItemData:
	return RewardItemData.new()


static func createWithData(itemId: int, amount: float) -> RewardItemData:
	var item := RewardItemData.new()
	item.setID(itemId)
	item.setAmount(amount)
	return item


## JS name keeps its typo (creatFromItemData)
static func creatFromItemData(itemData) -> RewardItemData:
	return createWithData(itemData.getID(), itemData.getAmount())


## ica.protocol.common.DataGift (flatbuffers) {itemId, amountLong}
static func createFromFlatObject(obj: Dictionary) -> RewardItemData:
	return createWithData(int(obj.get("itemId", 0)), float(obj.get("amountLong", 0)))


## ica.proto.common.DataGift {itemId, amount}
static func createFromProtoObject(obj: Dictionary) -> RewardItemData:
	return createWithData(int(obj.get("itemId", 0)), float(obj.get("amount", 0)))


static func createFromProtoObjectArr(items: Array) -> Array:
	var out := []
	for item in items:
		out.append(createFromProtoObject(item))
	return out


static func createFromFlatObjectArr(items: Array) -> Array:
	var out := []
	for item in items:
		out.append(createWithData(int(item.get("itemId", 0)), float(item.get("amount", 0))))
	return out
