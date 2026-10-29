## Login packets — ported from src/login/network/LoginRequest.js, LoginResponse.js
class_name LoginPackets
extends RefCounted


class HandshakeRequest extends OutPacket:
	func _init() -> void:
		super()
		setControllerId(0)

	func getId() -> int:
		return PacketId.HANDSHAKE

	func writeData() -> void:
		putInt(GC.CLIENT_VERSION)


class LoginRequest extends OutPacket:
	var sessionKey := ""
	var gameId := ""
	var clientVersion := 0
	var clientSource := ""
	var deviceID := ""
	var deviceName := ""
	var osVersion := ""
	var connectionType := ""
	var languageCode := 0
	var operatorName := ""
	var osPlatform := ""
	var packageName := ""
	var isGuest := false
	var mccmnc := ""
	var xorDecodeSS := 0
	var userID := 0
	var rootClientVersion := 0
	var paymentRestrictVersion := 0
	var rootPaymentRestrictVersion := 0
	var gameVersion := ""

	func getId() -> int:
		return PacketId.LOGIN

	func writeData() -> void:
		putString(sessionKey)
		putInt(-1 if GC.isLiveBuild() else userID)  # gc.isLive() ? -1: the dev machine sends the id to live too
		putShort(clientVersion)
		putShort(rootClientVersion)
		putString(clientSource)
		putString(deviceID)
		putString(deviceName)
		putString(osVersion)
		putString(connectionType)
		putByte(languageCode)
		putString(operatorName)
		putString(gameId)
		putString(osPlatform)
		putInt(paymentRestrictVersion)
		putInt(rootPaymentRestrictVersion)
		putString(packageName)
		putInt(1 if isGuest else 0)
		putString(mccmnc)
		putShort(xorDecodeSS)
		putString(gameVersion)


class LogoutRequest extends OutPacket:
	func getId() -> int:
		return PacketId.SYSTEM_LOGOUT


class BanNotifyResponse extends InPacket:
	var banTo := 0
	var reason := ""
	var userId := 0

	func readData() -> void:
		banTo = getInt()
		reason = getString()
		userId = getInt()


class ReloginResponse extends InPacket:
	var ip := ""
	var port := 0

	func readData() -> void:
		ip = getString()
		port = getInt()


class DetectingCountryResponse extends InPacket:
	var country := ""
	var convertGross := 0.0

	func readData() -> void:
		country = getString()
		convertGross = getDouble()
