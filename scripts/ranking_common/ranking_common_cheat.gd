## RankingCommonCheat — ported from src/game/ranking-common/RankingCommonCheat.js (disabled like the JS)
## Fake RANKING_INFO / RANKING_DETAIL_INFO (20 royal bots just above my gold, 3 reward ranges) for the module's
## offline paths; RankingCommonModule.cheatAddFullData(true) shows the whole hub without a server.
## TODO(GĐ6): applyGuildData / applyEventT1Data (fake guild league and event 30 rankings: dev tool only).
class_name RankingCommonCheat
extends RefCounted

const T := ProtoEnum.ranking.RankingType

static var enabled := false
static var priorityType = null
static var eventT1EventId := 30


static func setEnabled(on: bool, priority = null) -> void:
	enabled = on
	priorityType = resolvePriorityType(priority)


static func toggle() -> void:
	setEnabled(not enabled)


## ranking.ResponseRankingInfo
static func createInfoResponse(priority = null) -> Dictionary:
	priority = resolvePriorityType(priority)
	priorityType = priority
	return {priorityType = priority, types = createDisplayTypes()}


static func resolvePriorityType(priority):
	if priority != null:
		return priority
	var types := [T.Royal, T.FreeMode, T.NocIndex, T.Guild, T.EventT1, T.EndlessBossPower]
	return types[randi() % types.size()]


static func createDisplayTypes() -> Array:
	var types := RankingCommonConstants.getDefaultDisplayTypes()
	for t in [T.Guild, T.EventT1]:
		if not types.has(t):
			types.append(t)
	return types


static func getEventT1EventId() -> int:
	return eventT1EventId if eventT1EventId else 30


## ranking.ResponseRankingDetailInfo (royal)
static func createDetailResponse(_type: int = T.Royal) -> Dictionary:
	return {type = T.Royal, royal = {commonInfo = createCommonInfo()}}


static func createCommonInfo() -> Dictionary:
	return {expireTime = TimeUtil.now() + 3600, hasReward = true, hasCurrentTable = true, minUser = 10,
		users = createUsers(), rewards = createRewards()}


static func createUsers() -> Array:
	var users := []
	var minScore := float(LobbyModule.getInstance().getMyUserInfo().get("gold", 0)) + 100000
	for i in 20:
		users.append({userID = 900000 + i, userName = "Royal Bot %d" % (i + 1), score = minScore + (19 - i) * 13750,
			lastUpdated = TimeUtil.now() - i * 60})
	return users


static func createRewards() -> Array:
	return [createReward(1, 1, 1000000, 50), createReward(2, 3, 500000, 30), createReward(4, 10, 200000, 10)]


static func createReward(rankFrom: int, rankTo: int, gold: int, gem: int) -> Dictionary:
	return {rankFrom = rankFrom, rankTo = rankTo, rewards = [{itemId = ItemConstants.ITEM_ID.GOLD, amount = gold},
		{itemId = ItemConstants.ITEM_ID.GEM, amount = gem}]}
