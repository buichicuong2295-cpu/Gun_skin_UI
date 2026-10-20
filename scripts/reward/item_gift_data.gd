## ItemGiftData — ported from src/game/item/data/ItemData.js (ItemGiftData part)
## Lives in scripts/reward (not scripts/item) because the event / reward ports own it.
class_name ItemGiftData
extends RefCounted

var _id: int = 0
var _amount: float = 0
var _days: int = 0  # số ngày hết hạn (0 = vĩnh viễn)


func setID(id: int) -> void: _id = id
func getID() -> int: return _id
func setAmount(amount: float) -> void: _amount = amount
func getAmount() -> float: return _amount
func setDays(days: int) -> void: _days = days
func getDays() -> int: return _days


static func create(id: int = 0, amount: float = 0) -> ItemGiftData:
	var item := ItemGiftData.new()
	if id and amount:
		item.setID(id)
		item.setAmount(amount)
	return item


## ItemGiftData.createFromDataGifts: ica.proto.common.DataGift[] {itemId, amount}
static func createFromDataGifts(gifts: Array) -> Array:
	var out := []
	for g in gifts:
		var item := ItemGiftData.new()
		item.setID(int(g.get("itemId", 0)))
		item.setAmount(float(g.get("amount", 0)))
		out.append(item)
	return out


static func mergeGift(g1: Array, g2: Array) -> Array:
	var gift1 := []
	for g in g1:
		gift1.append(_copy(g))
	var gift2 := []
	for g in g2:
		gift2.append(_copy(g))
	for a in gift1:
		for j in gift2.size():
			if a._id == gift2[j]._id:
				a._amount += gift2[j]._amount
				gift2.remove_at(j)
				break
	gift1.append_array(gift2)
	return gift1


static func _copy(g) -> ItemGiftData:
	var item := ItemGiftData.new()
	item.setID(g.getID())
	item.setAmount(g.getAmount())
	return item
