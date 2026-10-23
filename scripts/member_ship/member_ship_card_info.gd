## MemberShipCardInfo — ported from src/game/member-ship/data/MemberShipCardInfo.js
## A membership rank: its member id (name / assets), its rank (order), the points it needs and its benefits (MemberShipBenefit). getBenefitValue(CardBenefit.X).
class_name MemberShipCardInfo
extends RefCounted

const CB := ProtoEnum.membership.CardBenefit

## getTotalBenefits order
const PRIORITY_IDS := [CB.MapSaga, CB.Cost, CB.RefreshQuest, CB.BuffEventToken, CB.Energy, CB.BuyEnergy,
	CB.GuildContrib, CB.GuildScore, CB.Freeze, CB.GuildImmutable, CB.BuffGoldLogin, CB.StreakKeep,
	CB.BuffGoldSupport, CB.HowToPay]

var _memberId := 1
var _rank := 0
var _point := 0
var _benefits: Array = []  # MemberShipBenefit


## createFromProtobuf(ica.proto.membership.MembershipInfo): + the map saga benefit (value 1) every card has
static func createFromProtobuf(protobuf: Dictionary) -> MemberShipCardInfo:
	var info := MemberShipCardInfo.new()
	info.setMemberId(int(protobuf.get("memberId", 0)))
	info.setRank(int(protobuf.get("rank", 0)))
	info.setPoint(int(protobuf.get("point", 0)))
	var benefits := []
	for b in protobuf.get("benefits", []):
		benefits.append(MemberShipBenefit.create(int(b.get("id", 0)), float(b.get("value", 0))))
	benefits.append(MemberShipBenefit.create(CB.MapSaga, 1))
	info.setBenefits(benefits)
	return info


func isAvailable() -> bool:
	return _memberId > 0


func setMemberId(memberId: int) -> void: _memberId = memberId
func getMemberId() -> int: return _memberId
func setRank(rank: int) -> void: _rank = rank
func getRank() -> int: return _rank
func setPoint(point: int) -> void: _point = point
func getPoint() -> int: return _point
func setBenefits(benefits: Array) -> void: _benefits = benefits
func getBenefits() -> Array: return _benefits


## the benefits in PRIORITY_IDS order (unknown ids last; stable like the JS sort on short arrays)
func getTotalBenefits() -> Array:
	var array := _benefits.duplicate()
	var keyed := []
	for i in array.size():
		var idx: int = PRIORITY_IDS.find(array[i].getID())
		keyed.append([idx if idx >= 0 else 9999, i, array[i]])
	keyed.sort_custom(func(a, b): return a[0] < b[0] or (a[0] == b[0] and a[1] < b[1]))
	return keyed.map(func(k): return k[2])


func getBenefitValue(id: int) -> float:
	for b in _benefits:
		if b and b.getID() == id:
			return b.getValue()
	return 0.0
