## ItemData — src/game/item/data/ItemData.js: one inventory entry (amount for consumables, remain seconds for timed items)
class_name ItemData
extends RefCounted

var _id := 0
var _exp := -1.0  # remain seconds, -1 = not timed
var _amount := 0.0
var _coolDown := 0.0


static func create(id: int, amount: float = 0, exp: float = -1) -> ItemData:
	var d := ItemData.new()
	d._id = id
	d._amount = amount
	d._exp = exp
	return d


func getId() -> int: return _id
func setId(id: int) -> void: _id = id
func getExp() -> float: return _exp
func setExp(exp: float) -> void: _exp = exp
func getAmount() -> float: return _amount
func setAmount(amount: float) -> void: _amount = amount
func getCoolDown() -> float: return _coolDown
func setCoolDown(c: float) -> void: _coolDown = c


func isAvailable() -> bool:
	return _exp > 0 or _amount > 0
