## MemberShipNetworkHandler — src/game/member-ship/network/MemberShipNetworkHandler.js lives in MemberShipModule
## (its RootNetworkHandler, registered in main.gd). This name keeps the JS call sites working:
## MemberShipNetworkHandler.getInstance().sendMemberShipInfoRequest() (the shop after a payment, VIP, event 24).
class_name MemberShipNetworkHandler
extends RefCounted


static func getInstance() -> MemberShipModule:
	return MemberShipModule.getInstance()
