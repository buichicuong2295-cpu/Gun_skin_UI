## GuildLeagueInfo — ported from src/game/guild/data/GuildLeague.js (GuildLeagueInfo; GuildLeagueRewardMilestone as
## inner class RewardMilestone; GuildLeagueRankUserReward as {rewards: Array[EventGiftData]})
## My guild's league: tier, score, end time, my rank among the members, reward milestones (claimable by score),
## the league fishes, top-3 user rewards.
class_name GuildLeagueInfo
extends RefCounted

const MS := GuildConstants.LEAGUE_MILESTONE_STATUS

var _tier := 0
var _score := 0.0
var _endTime := 0.0
var _rank := 0
var _milestones: Array = []  # RewardMilestone
var _fishIds: Array = []
var _minScoreToClaimReward := 0.0
var _hasReward := false
var _rankUserRewards: Array = []  # {rewards: Array}
var _type: int = GuildConstants.LEAGUE_RANK.STAND_STILL
var _leagueIndex := -1


static func create() -> GuildLeagueInfo:
	return GuildLeagueInfo.new()


## ica.protocol.guild.MyGuildLeagueResponse (FlatBuf dict)
static func createFromFlatBuffer(r: Dictionary) -> GuildLeagueInfo:
	var milestones := []
	for m in r.get("milestones", []):
		var milestone := RewardMilestone.new()
		if m:
			var rewards := []
			for g in m.get("reward", []):
				rewards.append(ItemGiftData.create(int(g.get("itemID", 0)), float(g.get("itemAmount", 0))))
			milestone.setID(int(m.get("id", 0)))
			milestone.setReward(rewards)
			milestone.setAccum(float(m.get("accum", 0)))
			milestone.setStatus(int(m.get("status", 0)))
		milestones.append(milestone)
	milestones.sort_custom(func(a, b): return a.getAccum() < b.getAccum())
	var rankUserRewards := []
	for rank in r.get("rankUserRewards", []):
		var rewards := []
		for g in rank.get("reward", []):
			rewards.append(EventGiftData.createWithData(int(g.get("itemID", 0)), float(g.get("itemAmount", 0))))
		rankUserRewards.append({"rewards": rewards})
	var league := GuildLeagueInfo.create()
	league.setEndTime(float(r.get("endTime", 0)))
	league.setRank(int(r.get("rank", 0)))
	league.setTier(int(r.get("tier", 0)))
	league.setScore(float(r.get("score", 0)))
	league.setFishIds(r.get("fishIds", []).duplicate())
	league.setRewards(milestones)
	league.setMinScoreToClaimReward(float(r.get("minScoreToClaimReward", 0)))
	league.setHasReward(bool(r.get("hasReward", false)))
	league.setRankUserRewards(rankUserRewards)
	return league


func getTier() -> int: return _tier
func setTier(tier: int) -> void: _tier = tier
func getScore() -> float: return _score


## a new score unlocks the blocked milestones it reached (not the last one, as in JS)
func setScore(num: float) -> void:
	_score = num
	for i in range(0, _milestones.size() - 1):
		var m: RewardMilestone = _milestones[i]
		if m and m.checkStatus(MS.BLOCK) and m.getAccum() <= num:
			m.setStatus(MS.CAN_CLAIM)


func getEndTime() -> float: return _endTime
func setEndTime(time: float) -> void: _endTime = time
func getLeagueType() -> int: return _type
func setLeagueType(type: int) -> void: _type = type
func getLeagueIndex() -> int: return _leagueIndex
func setLeagueIndex(leagueIndex: int) -> void: _leagueIndex = leagueIndex
func getMinScoreToClaimReward() -> float: return _minScoreToClaimReward
func setMinScoreToClaimReward(score: float) -> void: _minScoreToClaimReward = score


## my rank by league score among my guild's members
func getRank() -> int:
	var myGuild := GuildManager.getInstance().getMyGuildInfo()
	if myGuild:
		var members := myGuild.getGuildMembers()
		members.sort_custom(func(a, b): return a.getLeagueScore() > b.getLeagueScore())
		for i in members.size():
			if members[i] and GuildUtils.isMe(members[i].getUserID()):
				_rank = i + 1
	return _rank


func setRank(rank: int) -> void: _rank = rank + 1
func getRewards() -> Array: return _milestones
func setRewards(milestones: Array) -> void: _milestones = milestones
func hasTopRankReward() -> bool: return _hasReward
func setHasReward(hasReward: bool) -> void: _hasReward = hasReward
func getRankUserRewards() -> Array: return _rankUserRewards
func setRankUserRewards(rankUserRewards: Array) -> void: _rankUserRewards = rankUserRewards


func getRewardByMilestoneId(id: int) -> RewardMilestone:
	for m in _milestones:
		if m and m.getID() == id:
			return m
	return null


func getFishIds() -> Array: return _fishIds
func setFishIds(ids: Array) -> void: _fishIds = ids


func hasLeague() -> bool:
	return _endTime > 0 and _tier > 0


func hasReward() -> bool:
	for m in _milestones:
		if m and m.checkStatus(MS.CAN_CLAIM):
			return true
	return false


func canClaimReward() -> bool:
	var me := GuildManager.getInstance().getMeInMyGuild()
	var myScore := me.getLeagueScore() if me else 0.0
	return hasReward() and myScore >= _minScoreToClaimReward


func isTimeOut() -> bool:
	return _endTime - TimeUtil.now() <= 0


## the league fishes, with their active map variants (the five elements dragon = the 5 dragons)
func hasFishInLeague(fishType: int) -> bool:
	var mapIds := []
	for id in _fishIds:
		var mapId := MapSagaModule.getInstance().getSuitableMapUniqueFish(int(id), -1)
		if mapId == RoomConstants.FishType.FIVE_ELEMENTS_DRAGON:
			mapIds.append_array([RoomConstants.FishType.METAL_DRAGON, RoomConstants.FishType.WOOD_DRAGON,
				RoomConstants.FishType.WATER_DRAGON, RoomConstants.FishType.FIRE_DRAGON, RoomConstants.FishType.EARTH_DRAGON])
		else:
			mapIds.append(mapId)
	return _fishIds.has(fishType) or mapIds.has(fishType)


## GuildLeagueRewardMilestone
class RewardMilestone extends RefCounted:
	var _id := 0
	var _reward: Array = []  # ItemGiftData
	var _accum := 0.0
	var _status: int = GuildConstants.LEAGUE_MILESTONE_STATUS.BLOCK

	func getID() -> int: return _id
	func setID(id: int) -> void: _id = id
	func getReward() -> Array: return _reward
	func setReward(reward: Array) -> void: _reward = reward
	func getStatus() -> int: return _status
	func setStatus(status: int) -> void: _status = status
	func getAccum() -> float: return _accum
	func setAccum(num: float) -> void: _accum = num
	func checkStatus(status: int) -> bool: return _status == status
