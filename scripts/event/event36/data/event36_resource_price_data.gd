## Event36ResourcePriceData — ported from src/game/event/event36/data/Event36ResourcePriceData.js
## Gold price of one unit of a resource (gold / diamond / shell) the pouch value is converted to.
class_name Event36ResourcePriceData
extends RefCounted

var _itemId: int = 0
var _price: float = 0


func setItemId(itemId: int) -> void: _itemId = itemId
func getItemId() -> int: return _itemId
func setPrice(price: float) -> void: _price = price
func getPrice() -> float: return _price


## ica.proto.event36.ResourcePriceInfo {itemId, price}
static func createFromProtobuf(pb) -> Event36ResourcePriceData:
	if not pb is Dictionary:
		return null
	var data := Event36ResourcePriceData.new()
	data.setItemId(int(Event36Constants.toNumber(pb.get("itemId", 0))))
	data.setPrice(Event36Constants.toNumber(pb.get("price", 0)))
	return data
