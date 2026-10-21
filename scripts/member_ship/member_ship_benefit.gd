## MemberShipBenefit — ported from src/game/member-ship/data/MemberShipCardInfo.js (MemberShipBenefit)
## One benefit of a card: id (ProtoEnum.membership.CardBenefit) and value.
class_name MemberShipBenefit
extends RefCounted

var _id: int = MemberShipConstants.BENEFIT.MAP_SAGA
var _value: float = 0.0


static func create(id: int, value: float) -> MemberShipBenefit:
	var b := MemberShipBenefit.new()
	b.setID(id)
	b.setValue(value)
	return b


func setID(id: int) -> void: _id = id
func getID() -> int: return _id
func setValue(value: float) -> void: _value = value
func getValue() -> float: return _value
