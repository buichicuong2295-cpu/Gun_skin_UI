## GuildQuestItemData — ported from src/game/guild/data/GuildQuestItemData.js
## One guild quest: type (catch fish / gun catch / use item / win mini-game / buy item / guild score), target,
## progress, reward points, duration (minutes), expire time while doing it; icon and (rich / plain) description.
class_name GuildQuestItemData
extends RefCounted

const QT := GuildConstants.QUEST_TYPE

var _questId := 0
var _type := 0
var _targetValue := 0.0
var _currentProgress := 0.0
var _rewardPoints := 0.0
var _duration := 0  # minutes
var _expiredTime := 0.0
var _extraId := 0


static func create() -> GuildQuestItemData:
	return GuildQuestItemData.new()


## ica.proto.guild.QuestData
static func parseFromFlatObj(o: Dictionary) -> GuildQuestItemData:
	var d := GuildQuestItemData.create()
	d.setQuestId(int(o.get("questId", 0)))
	d.setType(int(o.get("questType", 0)))
	d.setTargetValue(float(o.get("targetValue", 0)))
	d.setCurrentProgress(float(o.get("currentProgress", 0)))
	d.setRewardPoints(float(o.get("rewardPoints", 0)))
	d.setDuration(int(o.get("duration", 0)))
	d.setExpiredTime(float(o.get("expireTime", 0)))
	d.setExtraId(int(o.get("extraId", 0)))
	return d


func getQuestId() -> int: return _questId
func setQuestId(value: int) -> void: _questId = value
func getType() -> int: return _type
func setType(value: int) -> void: _type = value
func getTargetValue() -> float: return _targetValue
func setTargetValue(value: float) -> void: _targetValue = value
func getCurrentProgress() -> float: return _currentProgress
func setCurrentProgress(value: float) -> void: _currentProgress = value
func getRewardPoints() -> float: return _rewardPoints
func setRewardPoints(value: float) -> void: _rewardPoints = value
func getDuration() -> int: return _duration
func setDuration(value: int) -> void: _duration = value
func getExpiredTime() -> float: return _expiredTime
func setExpiredTime(value: float) -> void: _expiredTime = value
func getExtraId() -> int: return _extraId
func setExtraId(value: int) -> void: _extraId = value


func isDoing() -> bool:
	return _expiredTime > 0 and not isExpired()


func isExpired() -> bool:
	return TimeUtil.isExpired(_expiredTime)


func isCompleted() -> bool:
	return _currentProgress >= _targetValue


func isInFreemode() -> bool:
	return _type != QT.WIN_MINIGAME


func getIcon() -> String:
	match _type:
		QT.WIN_MINIGAME:
			return "guild-quest/icon_minigame.png"
		QT.USE_ITEM:
			return "guild-quest/icon_item.png"
		QT.GUILD_SCORE:
			return "icon_guild_league_score_big.png"
		QT.GUN_CATCH, QT.BUY_ITEM, QT.CATCH_FISH:
			var action := questTypeToAction(_type)
			if action >= 0:
				return QuestUtils.getQuestIconByAction(action, _extraId)
	return ""


## the quest action of a guild quest type (-1 = none)
func questTypeToAction(questType: int) -> int:
	var A := QuestConstants.QUEST_ACTION
	match questType:
		QT.WIN_MINIGAME:
			return A["MINIGAME_WIN"]
		QT.USE_ITEM, QT.GUILD_SCORE:
			return A["FREEMODE_PLAY"]
		QT.GUN_CATCH:
			return A["GUN_CATCH"]
		QT.BUY_ITEM:
			return A["BUY_ITEM"]
		QT.CATCH_FISH:
			return A["FISH_CATCH"]
	return -1


## txt_guild_quest_action_<type> with {x} / {duration} / {fishName} / {gunValue} filled (rich: yellow BBCode-like
## <font> tags as in JS, for HtmlText)
func getDescription() -> String:
	return _describe(true)


func getPlainDescription() -> String:
	return _describe(false)


func _describe(rich: bool) -> String:
	var tagWrap := func(s: String) -> String:
		return "<font color=#FFFF00 outline=#8A4023,2> " + s + "</font>" if rich else s
	var description := Localization.text("txt_guild_quest_action_%d" % _type)
	var duration := TimeUtil.formatDurationTime(_duration * 60)
	var targetStr := GuildUtils.formatNumber(_targetValue)
	description = description.replace("{x}", tagWrap.call(targetStr)).replace("{duration}", tagWrap.call(duration))
	match _type:
		QT.CATCH_FISH:
			var fishId := MapSagaModule.getInstance().getSuitableMapFish(_extraId)
			description = description.replace("{fishName}", tagWrap.call(Localization.text(QuestUtils.getFishName(fishId))))
		QT.GUN_CATCH:
			description = description.replace("{gunValue}", tagWrap.call(GuildUtils.formatNumber(_extraId, 4)))
	return description
