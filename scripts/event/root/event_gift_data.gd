## EventGiftData — ported from src/game/event/root/data/EventGiftData.js
class_name EventGiftData
extends RefCounted

var _id: int = 0  # ItemConstants.ITEM_ID.NONE is undefined in JS
var _amount: float = 0


func setID(id: int) -> void: _id = id
func getID() -> int: return _id
func setAmount(amount: float) -> void: _amount = amount
func getAmount() -> float: return _amount


static func create() -> EventGiftData:
	return EventGiftData.new()


static func createWithData(itemId: int, itemAmount: float) -> EventGiftData:
	var data := EventGiftData.new()
	data.setID(itemId)
	data.setAmount(itemAmount)
	return data


## ica.proto.common.DataGift {itemId, amount}
static func createFromProtoObject(obj: Dictionary) -> EventGiftData:
	return createWithData(int(obj.get("itemId", 0)), float(obj.get("amount", 0)))


static func createFromProtoObjectArr(items: Array) -> Array:
	var out := []
	for item in items:
		out.append(createFromProtoObject(item))
	return out


static func findGift(gifts: Array, id: int) -> EventGiftData:
	for gift in gifts:
		if gift and gift.getID() == id:
			return gift
	return null


static func readArrayProto(rewards: Array) -> Array:
	return createFromProtoObjectArr(rewards)


## fr.InPacket.readEventGifts (byte count, then int id + int amount)
static func readEventGifts(p: InPacket) -> Array:
	var out := []
	for i in p.getByte():
		var item := EventGiftData.new()
		item.setID(p.getInt())
		item.setAmount(p.getInt())
		out.append(item)
	return out


## fr.InPacket.readEventGiftsLong (byte count, then int id + long amount)
static func readEventGiftsLong(p: InPacket) -> Array:
	var out := []
	for i in p.getByte():
		var item := EventGiftData.new()
		item.setID(p.getInt())
		item.setAmount(p.getLong())
		out.append(item)
	return out
