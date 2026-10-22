## MemberShipNetworkProtocol — ported from src/game/member-ship/network/MemberShipNetworkProtocol.js
## The old binary packets still in use: MEMBER_SHIP_TRIAL (cardId, numDay), MEMBER_SHIP_UPGRADE
## (currentCardId, previousCardId). MEMBER_SHIP_INFO is protobuf now (membership.ResponseMembershipInfo), so the
## binary MemberShipCardInfoResponse / readMemberShipCardInfos are not ported.
class_name MemberShipNetworkProtocol
extends RefCounted


class MemberShipCardTrialResponse extends InPacket:
	var cardId := 0
	var numDay := 0

	func readData() -> void:
		cardId = getInt()
		numDay = getInt()


class MemberShipUpgradeResponse extends InPacket:
	var currentCardId := 0
	var previousCardId := 0

	func readData() -> void:
		currentCardId = getInt()
		previousCardId = getInt()
