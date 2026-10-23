## RankingNewModule — ported from src/game/ranking/RankingNewModule.js (+ RankingNewConstants.js, data/RankingNewData.js
## as Player / RewardGroup, network/RankingNewNetworkHandler.js + RankingNewNetworkProtocol.js as Network)
## The weekly ranking ("Xếp hạng"): RANKING_INFO (current / reward table) -> RANKING_LIST_NEW (players sorted by score
## then time, my rank, gifts per rank range, end time); RANKING_REWARDS (my rank's gifts when a table ended).
## Events: CustomEvent.UPDATE_RANKING_ICON_INFO, UPDATE_RANKING_REDDOT. Lobby: RankingIcon; showFeature().
class_name RankingNewModule
extends RefCounted

const GROUP_01 := 2331
const MEDAL_1_1 := 5001
const MEDAL_10_1 := 5901

static var _instance: RankingNewModule = null
static var showedMascot := false

var timeStart := -1.0
var timeEnd := -1.0
var type := 1
var tableId := 0
var typeReward := 0
var tableRewardId := 0
var isRewards := false
var isCurrentTable := false
var group := 0
var listRank: Array = []  # Player
var listUserInfo: Array = []  # FriendInfo
var myRankInfo: Player = null
var myRankOld := 50
var _listAddFriend: Array = []
var _network: Network = null


static func getInstance() -> RankingNewModule:
	if _instance == null:
		_instance = RankingNewModule.new()
	return _instance


func _init() -> void:
	_network = Network.new()
	initData()


func getNetwork() -> Network:
	return _network


func initData() -> void:
	listRank = []
	listUserInfo = []
	myRankInfo = null
	myRankOld = 50
	isCurrentTable = false
	isRewards = false
	timeStart = -1
	timeEnd = -1
	_listAddFriend = []


func reset() -> void:
	initData()


func rankingIsOpen() -> bool:
	return SystemModule.isOn("USE_RANKING_NEW")


func isUnlocked() -> bool:
	var lv := UnlockFeatureData.getInstance().getLevelFeatureById(UnlockFeatureData.FEATURE_ID.RANKING)
	return int(LobbyModule.getInstance().getMyUserInfo().get("level", 0)) >= lv


func hasTable() -> bool: return isCurrentTable
## (JS also checks type / tableId are numbers: always ints here)
func hasValidListRequestInfo() -> bool:
	return hasTable()


func hasRankList() -> bool: return listRank.size() > 0
func hasReward() -> bool: return isRewards
func setMyRankInfo(v: Player) -> void: myRankInfo = v
func getMyRankInfo() -> Player: return myRankInfo


func getMyRank() -> int:
	return myRankInfo.rank if myRankInfo else -1


func getMyRankOld() -> int: return myRankOld
func setMyRankOld(v: int) -> void: myRankOld = v
func addUserInfo(info) -> void: listUserInfo.append(info)


func getUserInfo(userID: int):
	for u in listUserInfo:
		if u.getId() == userID:
			return u
	return null


func getRemainTime() -> float:
	return timeEnd - SystemModule.getInstance().getTimeServer() / 1000.0


func getTimeEnd() -> float: return timeEnd
func setListRank(v: Array) -> void: listRank = v
func getListRank() -> Array: return listRank
func setGroup(v: int) -> void: group = v
func getGroup() -> int: return group
func addFriend(id: int) -> void: _listAddFriend.append(id)


func getFriendInfo(id: int):
	return id if id in _listAddFriend else null


## by score (descending), ranks 1..n, mine found
func sortListUser() -> void:
	ItemsManager._stableSort(listRank, func(a, b) -> float: return b.score - a.score)
	var me := int(LobbyModule.getInstance().getMyUserInfo().get("userId", 0))
	for i in listRank.size():
		listRank[i].setRank(i + 1)
		if listRank[i].userID == me:
			myRankInfo = listRank[i]


## the icon's tap: the table (and its list), or the welcome popup (level reached)
func showFeature() -> void:
	if hasTable():
		_network.sendRankingListRequest(true)
		showPopupMain()
	elif isUnlocked():
		showPopupWelcome()


func showPopupMain() -> Node:
	var parent := PopupManager.getParentForPopup()
	if parent == null or parent.get_node_or_null("RankingLayer"):
		return null
	var popup := RankingNewLayer.new()
	PopupManager.showLayer(popup, "RankingLayer", parent)
	return popup


func showPopupWelcome() -> Node:
	var parent := PopupManager.getParentForPopup()
	if parent == null or parent.get_node_or_null("RankingWelcomePopup"):
		return null
	var popup := RankingNewViews.WelcomePopup.new()
	PopupManager.showLayer(popup, "RankingWelcomePopup", parent)
	return popup


## rank: 0-based (0..2 top: the top popup)
func showPopupReward(channel: int, rank: int, rewards: Array) -> void:
	if rewards.is_empty():
		return
	var after := func():
		var layer := RankingNewLayer.getCurrent()
		if layer:
			layer.toUpdateData()
		LobbyModule.getInstance().sendUpdateProfileUserInfo()
	if rank <= 2:
		RankingNewViews.CongratTopPopup.showPopup(rewards, rank, after)
	else:
		RankingNewViews.CongratPopup.showPopup(rewards, rank, channel, after)


func checkAndReqInfo() -> void:
	if not isCurrentTable:
		_network.sendRankingInfoRequest()


func getImageRank(rank: int) -> String:
	rank -= 1
	return "Rank%d.png" % rank if rank >= 0 and rank <= 2 else "RankDefault.png"


func getGroupName(g: int) -> String:
	var keys := {0: "fish_name_1", 1: "fish_name_2", 2: "fish_name_3", 3: "fish_name_9", 4: "fish_name_10",
		5: "fish_name_14", 6: "fish_name_19", 7: "fish_name_18", 8: "txt_ranking_8", 9: "txt_ranking_9", 10: "txt_ranking_10"}
	return Localization.text(keys[g]) if keys.has(g) else str(g)


func getImageGroup(channel: int, rank: int) -> String:
	return "Rank_%d_%d.png" % [channel, rank] if rank >= 0 and rank <= 2 and channel >= 0 else "RankDefault.png"


func getRankNumImage(rank: int) -> String:
	return "rank_%d_num.png" % rank if rank >= 1 and rank <= 3 else "rank_1_num.png"


# ──────────────────────── RankingNewConstants ────────────────────────

static func getIconRank(rank: int) -> String:
	match rank:
		1:
			return "rank_1st_small.png"
		2:
			return "rank_2nd_small.png"
		3:
			return "rank_3rd_small.png"
	return "rank_other.png"


static func isMedal(itemID: int) -> bool:
	return itemID >= MEDAL_1_1 and itemID <= MEDAL_10_1


static func getFileMedal(medalID: int) -> String:
	return "RankMedal_%d.png" % medalID


static func getMedalByGroup(g: int, rank: int) -> String:
	var dGroup := g - GROUP_01
	if rank <= 3:
		return getFileMedal(MEDAL_1_1 + dGroup * 100 + rank - 1)
	return "Rank_4_%d.png" % (1 + dGroup)


## RankingNewObject: a player of the table
class Player extends RefCounted:
	var rank := -1
	var userID := 0
	var score := 0.0
	var gold := 0.0
	var country := 0
	var lastUpdate := 0.0
	var avatar := ""
	var userName := ""
	var rewards: Array = []  # {itemId, itemAmount}

	func _init(id: int = 0, n: String = "", s: float = 0, last: float = 0, g: float = 0, c: int = 0) -> void:
		userID = id
		userName = n
		score = s
		lastUpdate = last
		gold = g
		country = c

	func setRank(v: int) -> void: rank = v
	func getRank() -> int: return rank
	func setRewards(v: Array) -> void: rewards = v.duplicate()


## RANKING_INFO / RANKING_REWARDS / RANKING_LIST_NEW (binary)
class Network extends RootNetworkHandler:
	func onDisconnect() -> void:
		RankingNewModule.getInstance().reset()

	func onGameMessage(id: int, data: PackedByteArray) -> bool:
		match id:
			PacketId.RANKING_INFO:
				onRankingInfoResponse(InfoResponse.new(data))
			PacketId.RANKING_REWARDS:
				onRankingRewardResponse(RewardsResponse.new(data))
			PacketId.RANKING_LIST_NEW:
				onRankingListResponse(ListResponse.new(data))
			_:
				return false
		return true

	func sendRankingInfoRequest() -> void:
		sendPacketId(PacketId.RANKING_INFO)

	func sendRankingRewardRequest() -> void:
		var m := RankingNewModule.getInstance()
		print("[RankingNewNetworkHandler] <sendRankingRewardRequest> hasReward=", m.hasReward(),
			" typeReward=", m.typeReward, " tableRewardId=", m.tableRewardId)
		var req := RewardsRequest.new(PacketId.RANKING_REWARDS)
		req.type = m.typeReward
		req.tableId = m.tableRewardId
		sendPacket(req)

	func sendRankingListRequest(openFromIcon: bool) -> void:
		var m := RankingNewModule.getInstance()
		if not m.hasValidListRequestInfo():
			sendRankingInfoRequest()
			return
		var req := RewardsRequest.new(PacketId.RANKING_LIST_NEW)
		req.type = m.type
		req.tableId = m.tableId
		req.withOpenFlag = true
		req.openFromIcon = openFromIcon
		sendPacket(req)

	func onRankingInfoResponse(r: InfoResponse) -> void:
		var m := RankingNewModule.getInstance()
		m.isRewards = r.rewardSize > 0
		m.isCurrentTable = r.currentSize > 0
		# (only the lists that came keep their table: an empty list doesn't wipe the other's ids)
		if m.isCurrentTable:
			m.type = r.type
			m.tableId = r.tableId
		if m.isRewards:
			m.typeReward = r.typeReward
			m.tableRewardId = r.tableRewardId
		print("[RankingNewNetworkHandler] <onRankingInfoResponse> currentSize=", r.currentSize, " rewardSize=",
			r.rewardSize, " type=", r.type, " tableId=", r.tableId, " typeReward=", r.typeReward,
			" tableRewardId=", r.tableRewardId)
		if m.isRewards:
			EventBus.dispatchCustomEvent(CustomEvent.UPDATE_RANKING_REDDOT, true)
		if m.isCurrentTable:
			sendRankingListRequest(false)

	func onRankingRewardResponse(r: RewardsResponse) -> void:
		var m := RankingNewModule.getInstance()
		if r.result != 1:
			m.isRewards = false
			return
		m.showPopupReward(r.group, r.rank, r.rewards)
		m.isRewards = false
		EventBus.dispatchCustomEvent(CustomEvent.UPDATE_RANKING_ICON_INFO)

	func onRankingListResponse(r: ListResponse) -> void:
		var m := RankingNewModule.getInstance()
		m.timeEnd = r.timeEnd
		m.timeStart = r.timeStart
		m.setGroup(r.group)
		m.setListRank(r.users)
		m.setMyRankInfo(r.myRankInfo)
		EventBus.dispatchCustomEvent(CustomEvent.UPDATE_RANKING_ICON_INFO)
		var layer := RankingNewLayer.getCurrent()
		if layer:
			layer.setFirstLoad(true)
			layer.toUpdateData()

	## RankingNewRewardsRequest (type byte, table int) / RankingNewListRequest (+ openFromIcon bool)
	class RewardsRequest extends OutPacket:
		var _cmd := 0
		var type := 1
		var tableId := 0
		var withOpenFlag := false
		var openFromIcon := false

		func _init(cmd: int) -> void:
			super(cmd)
			_cmd = cmd

		func getId() -> int:
			return _cmd

		func writeData() -> void:
			putByte(type)
			putInt(tableId)
			if withOpenFlag:
				putBool(openFromIcon)

	## (as the JS: the last current / reward table of each list)
	class InfoResponse extends InPacket:
		var currentSize := 0
		var rewardSize := 0
		var type := 0
		var tableId := 0
		var typeReward := 0
		var tableRewardId := 0

		func readData() -> void:
			currentSize = getShort()
			for i in currentSize:
				type = getShort()
				tableId = getInt()
			rewardSize = getShort()
			for i in rewardSize:
				typeReward = getShort()
				tableRewardId = getInt()

	class RewardsResponse extends InPacket:
		var result := 0
		var rank := 0
		var group := 0
		var rewards: Array = []

		func readData() -> void:
			result = getShort()
			if result != 1:
				return
			rank = getShort()
			group = getShort()
			var n := getByte()
			for i in n:
				var id := getInt()
				rewards.append({"itemId": id, "itemAmount": getInt()})
			rewards.sort_custom(func(a, b): return a["itemAmount"] > b["itemAmount"])

	class ListResponse extends InPacket:
		var tableId := 0
		var type := 0
		var group := 0
		var timeStart := 0.0
		var timeEnd := 0.0
		var users: Array = []
		var groupRewards: Array = []  # {rankFrom, rankTo, rewards}
		var myRankInfo: Player = null

		func readData() -> void:
			tableId = getInt()
			type = getShort()
			group = getShort()
			timeStart = getInt()
			timeEnd = getInt()
			var me := int(LobbyModule.getInstance().getMyUserInfo().get("userId", 0))
			var n := getShort()
			for i in n:
				var id := getInt()
				var nm := getString()
				var sc := getDouble()
				var last := getDouble()
				var gold := getDouble()
				var country := getShort()
				users.append(Player.new(id, nm, sc, last, gold, country))
			ItemsManager._stableSort(users, func(a, b) -> float:
				return (b.score - a.score) if b.score != a.score else (a.lastUpdate - b.lastUpdate))
			for i in users.size():
				users[i].setRank(i + 1)
				if users[i].userID == me:
					myRankInfo = users[i]
			var g := getShort()
			for i in g:
				var from := getShort()
				var to := getShort()
				var rw := []
				var rn := getByte()
				for j in rn:
					var id := getInt()
					rw.append({"itemId": id, "itemAmount": getInt()})
				rw.sort_custom(func(a, b): return a["itemAmount"] > b["itemAmount"])
				groupRewards.append({"rankFrom": from, "rankTo": to, "rewards": rw})
			for u in users:
				var r = _rewardsOf(u.rank)
				if r != null:
					u.setRewards(r)

		func _rewardsOf(rank: int):
			rank -= 1
			for gr in groupRewards:
				if rank >= gr["rankFrom"] and rank <= gr["rankTo"]:
					return gr["rewards"]
			return null
