## UnlockFeatureNetworkHandler — LobbyModule.onFeatureLevelResponse (src/game/lobby/LobbyModule.js)
## + FeatureLevelResponse (LobbyReceivePacket.js). FEATURE_LEVEL_REQUIRE is pushed by the server after login.
class_name UnlockFeatureNetworkHandler
extends RootNetworkHandler

static var _instance: UnlockFeatureNetworkHandler = null


static func getInstance() -> UnlockFeatureNetworkHandler:
	if _instance == null:
		_instance = UnlockFeatureNetworkHandler.new()
	return _instance


func onGameMessage(id: int, data: PackedByteArray) -> bool:
	match id:
		PacketId.FEATURE_LEVEL_REQUIRE:
			var response := FeatureLevelResponse.new(data)
			UnlockFeatureData.getInstance().setListLevelFeature(response.listLevelFeature)
			return true
	return false


class FeatureLevelResponse extends InPacket:
	var listLevelFeature: Array = []

	func readData() -> void:
		var nFeature := getByte()
		listLevelFeature = []
		for i in nFeature:
			var featureId := getInt()
			listLevelFeature.append({"featureId": featureId, "level": getInt()})
