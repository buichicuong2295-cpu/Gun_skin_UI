## ProfileModule — the profile part of src/game/lobby/LobbyModule.js: sendProfileRequest / onProfileAchievement
## (PROFILE_ACHIEVEMENT, ProfileAchievementResponse of LobbyReceivePacket.js; field order = wire format).
## The response goes out as CustomEvent.PROFILE_ACHIEVEMENT_RESPONSE (ProfileLayer's RankingPanel shows the medals).
class_name ProfileModule
extends RootNetworkHandler

static var _instance: ProfileModule = null


static func getInstance() -> ProfileModule:
	if _instance == null:
		_instance = ProfileModule.new()
	return _instance


func onGameMessage(id: int, data: PackedByteArray) -> bool:
	if id == PacketId.PROFILE_ACHIEVEMENT:
		EventBus.dispatchCustomEvent(CustomEvent.PROFILE_ACHIEVEMENT_RESPONSE, ProfileAchievementResponse.new(data))
		return true
	return false


func sendProfileRequest() -> void:
	sendPacketId(PacketId.PROFILE_ACHIEVEMENT)


class ProfileAchievementResponse extends InPacket:
	var medals: Array = []  # {"id", "amount"}
	var nTop1 := 0
	var nTop3 := 0
	var nTop10 := 0
	var avgRank := -1.0
	var fishes: Array = []  # {"id", "amount"}

	func readData() -> void:
		var size := getByte()
		for i in size:
			var type := getShort()
			var nItems := getShort()
			for j in nItems:
				var id := getInt()
				var amount := getDouble()
				if type == 1:
					medals.append({"id": id, "amount": amount})
		size = getShort()
		var totalRank := 0.0
		var totalTimes := 0
		for i in size:
			var rank := getInt()
			var count := getInt()
			totalRank += rank * count
			totalTimes += count
			if rank <= 0:
				nTop1 += count
				nTop3 += count
				nTop10 += count
			elif rank <= 2:
				nTop3 += count
				nTop10 += count
			elif rank <= 9:
				nTop10 += count
		avgRank = totalRank / totalTimes if totalTimes > 0 else -1.0
		var fishLen := getByte()
		for i in fishLen:
			var fid := getInt()
			fishes.append({"id": fid, "amount": getLong()})
