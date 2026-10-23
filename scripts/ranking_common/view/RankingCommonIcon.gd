## RankingCommonIcon — ported from src/game/ranking-common/view/RankingCommonIcon.js
## (RankingCommonIconBehavior + ck.CountdownTimer; one script for the 9 icon layouts Ccs.RankingCommon*Icon)
## The lobby's ranking hub button (offer column 1): the layout of the leading available type (royal, free mode,
## NocIndex, guild, event 28 / 30 / 31 / 36, endless boss), my rank (top 3 as a medal number, event T1: the event's
## rank + its rank status icon), the time left (event T1 while ranking: "Kết quả"), the red dot of any type.
## Tap = RankingCommonModule.showPopup(). Hidden (and 0 x 0, like the JS layout margin) without an available type.
## Control of 100 x 90 (top-left origin, the JS icon size); the layout is centred in it.
class_name RankingCommonIcon
extends BaseNode

const T := ProtoEnum.ranking.RankingType
const ICON_SIZE := Vector2(100, 90)
const TIME_REMAIN_FONT_SIZE := 22
const DEFAULT_CCS_CLASS := "RankingCommonRoyalIcon"
const LAYOUTS := {
	RankingCommonEndlessBossIcon = Ccs.RankingCommonEndlessBossIcon,
	RankingCommonEvent28Icon = Ccs.RankingCommonEvent28Icon,
	RankingCommonEvent30Icon = Ccs.RankingCommonEvent30Icon,
	RankingCommonEvent31Icon = Ccs.RankingCommonEvent31Icon,
	RankingCommonEvent36Icon = Ccs.RankingCommonEvent36Icon,
	RankingCommonFreemodeIcon = Ccs.RankingCommonFreemodeIcon,
	RankingCommonGuildIcon = Ccs.RankingCommonGuildIcon,
	RankingCommonNocIndex = Ccs.RankingCommonNocIndex,
	RankingCommonRoyalIcon = Ccs.RankingCommonRoyalIcon,
}

## the layout class name (MenuLayer compares it to re-create the icon when the leading type changes)
var _ccsClassName := ""
var _displayType = null
## ck.CountdownTimer: the expire time (server seconds), < 0 = stopped
var _expireTime := -1.0
var _timer: Timer = null


## RankingCommonIcon.create(ccsClassName): "" = the class of the module's leading type; null when none
static func create(ccsClassName: String = "") -> RankingCommonIcon:
	if ccsClassName == "":
		ccsClassName = getCCSClassName()
	if ccsClassName == "":
		return null
	var icon := RankingCommonIcon.new()
	icon._initLayout(getSafeCCSClassName(ccsClassName))
	return icon


static func getSafeCCSClassName(ccsClassName: String) -> String:
	if ccsClassName == "":
		return ""
	return ccsClassName if LAYOUTS.has(ccsClassName) else DEFAULT_CCS_CLASS


## the layout class of a type (no argument: the module's available leading type); "" without a type
static func getCCSClassName(type = -1, eventId: int = 0) -> String:
	if typeof(type) == TYPE_INT and type == -1:
		var module := RankingCommonModule.getInstance()
		type = module.getAvailablePriorityType()
		eventId = module.getCurrentEventT1RankingEventId()
		if not eventId:
			eventId = module.getCurrentEventT1EventId()
	if type == null:
		return ""
	match type:
		T.FreeMode:
			return "RankingCommonFreemodeIcon"
		T.NocIndex:
			return "RankingCommonNocIndex"
		T.Guild:
			return "RankingCommonGuildIcon"
		T.EventT1:
			return getEventT1CCSClassName(eventId)
		T.EndlessBossPower, T.EndlessBossMemberShip:
			return "RankingCommonEndlessBossIcon"
	return DEFAULT_CCS_CLASS


static func getEventT1CCSClassName(eventId) -> String:
	match eventId:
		30:
			return "RankingCommonEvent30Icon"
		31:
			return "RankingCommonEvent31Icon"
		36:
			return "RankingCommonEvent36Icon"
	return "RankingCommonEvent28Icon"


func _initLayout(ccsClassName: String) -> void:
	_ccsClassName = ccsClassName
	syncAllChild(LAYOUTS[ccsClassName])
	name = "_iconRankingCommon"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rootNode.position = ICON_SIZE * 0.5
	if hasUi("_layoutRoot"):
		(ui("_layoutRoot") as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	var btn := ui("_btnRanking") as BaseButton
	btn.scale = Vector2.ONE * 0.9
	btn.pressed.connect(onBtnRankingClicked)
	if hasUi("_labelRank"):
		Utility._settings(ui("_labelRank")).font = Utility.getNumberFont()
		ui("_labelRank").visible = false
	for n in ["_imgReddot", "_imgRank", "_imgRankStatus"]:
		if hasUi(n):
			ui(n).visible = false
	if hasUi("_labelTimeRemain"):
		LabelStyle.setFontSize(ui("_labelTimeRemain"), TIME_REMAIN_FONT_SIZE)
	_timer = Timer.new()
	_timer.wait_time = 1.0
	_timer.timeout.connect(_updateTime)
	add_child(_timer)
	_syncLayoutVisible(false)
	updateInfo()


func _enter_tree() -> void:
	RankingCommonModule.getInstance().setIcon(self)
	var cb := func(_d = null): updateInfo()
	for ev in [RankingCommonConstants.Event.Info, RankingCommonConstants.Event.DetailInfo,
			RankingCommonConstants.Event.Reddot, CustomEvent.UPDATE_RANKING_ICON_INFO,
			CustomEvent.UPDATE_GUILD_LEAGUE_RANKING_INFO, CustomEvent.ENDLESS_BOSS_RANKING_INFO,
			CustomEvent.ENDLESS_BOSS_RANKING_TABLE, CustomEvent.ENDLESS_BOSS_RANKING_CLAIM,
			NocIndexConstants.Event.RankingUpdated, NocIndexConstants.Event.InfoLoaded,
			NocIndexConstants.Event.DailyRankingClaimed]:
		EventBus.addListenerToNode(self, ev, cb)


func _ready() -> void:
	updateInfo()


func _exit_tree() -> void:
	if RankingCommonModule.getInstance().getIcon() == self:
		RankingCommonModule.getInstance().setIcon(null)
	stopUpdateTime()


func onBtnRankingClicked() -> void:
	RankingCommonModule.getInstance().showPopup()
	setReddotVisible(false)


func updateInfo() -> void:
	if not is_instance_valid(self) or _rootNode == null:
		return
	var module := RankingCommonModule.getInstance()
	var data = module.getRoyalCommonInfo()
	_displayType = module.getAvailablePriorityType()
	var available := module.hasInfo() and _displayType != null
	_syncLayoutVisible(available)
	if not available:
		_clearRankState()
		setReddotVisible(false)
		_hideTimeRemain()
		return
	setReddotVisible(module.hasAnyReddot())
	_syncRank(data)
	_syncTime(data)


func getDisplayType():
	return _displayType


## MenuLayer after adding it to the column
func syncLayoutVisibility() -> void:
	_syncLayoutVisible(visible)


func _syncLayoutVisible(v: bool) -> void:
	visible = v
	custom_minimum_size = ICON_SIZE if v else Vector2.ZERO
	size = ICON_SIZE if v else Vector2.ZERO
	# the anchor point in the middle (Cocos node anchor 0.5): GameUtils.getWorldPosition / collectItem fly the exp /
	# ranking points to it, they went to the icon's top-left corner
	pivot_offset = size * 0.5


func _syncRank(data) -> void:
	if _syncEventT1Rank():
		return
	if hasUi("_imgRankStatus"):
		ui("_imgRankStatus").visible = false
	var rank := _getRankByType(_displayType, data)
	var img: Control = _nodes.get("_imgRank")
	var lbl: Label = _nodes.get("_labelRank")
	if rank >= 1 and rank <= 3:
		if img:
			img.visible = true
			Utility.reloadImageTexture(img, RankingCommonConstants.getRankIcon(rank))
		if lbl:
			lbl.visible = false
	elif rank > 3:
		if img:
			img.visible = false
		if lbl:
			lbl.visible = true
			lbl.text = str(rank)
	else:
		if img:
			img.visible = false
		if lbl:
			lbl.visible = false


func _getRankByType(type, royalData) -> int:
	match type:
		T.FreeMode:
			return _normalizeRank(RankingNewModule.getInstance().getMyRank())
		T.NocIndex:
			return _getNocIndexRank()
		T.Guild:
			return _getGuildRank()
		T.EndlessBossPower, T.EndlessBossMemberShip:
			var ranking := RankingCommonModule.getInstance()._endlessBossRanking(type)
			var mine = ranking.getMyRank() if ranking else null
			return _normalizeRank(mine.getRank()) if mine else 0
	return findMyRank(royalData.get("users", [])) if royalData is Dictionary else 0


func _getNocIndexRank() -> int:
	var info = NocIndexData.getInstance().getSelfRankingInfo()
	return _normalizeRank(info.get("rank", 0)) if info is Dictionary else 0


func _getGuildRank() -> int:
	var manager := RankingCommonModule.findInstance("GuildManager")
	var myGuild = RankingCommonModule.callIf(manager, &"getMyGuildInfo")
	var rankingData = RankingCommonModule.callIf(manager, &"getGuildRankingData")
	if myGuild == null or not rankingData is Dictionary:
		return 0
	var guilds: Array = rankingData.get("guilds", [])
	for i in guilds.size():
		if RankingCommonModule.hasFn(guilds[i], &"getGuildID") and guilds[i].getGuildID() == myGuild.getGuildID():
			return i + 1
	return 0


static func _normalizeRank(rank) -> int:
	var r := int(rank) if rank != null else 0
	return r if r > 0 else 0


## my place (1-based) in a ranking.CommonRankingInfo users list, 0 when I am not in it
static func findMyRank(users: Array) -> int:
	for i in users.size():
		if users[i] is Dictionary and int(users[i].get("userID", 0)) == UserData.currentUserId:
			return i + 1
	return 0


func _syncEventT1Rank() -> bool:
	if _displayType != T.EventT1:
		return false
	var data = RankingCommonModule.getInstance().getCurrentEventT1RankingData()
	var rank := int(data.getMyRankIndex()) if RankingCommonModule.hasFn(data, &"getMyRankIndex") else -1
	var statusIcon := str(data.getIconRankStatus()) if RankingCommonModule.hasFn(data, &"getIconRankStatus") else ""
	if hasUi("_imgRank"):
		ui("_imgRank").visible = false
	if hasUi("_labelRank"):
		var lbl := ui("_labelRank") as Label
		lbl.text = str(rank) if rank > 0 else ""
		lbl.visible = rank > 0
		if RankingCommonModule.hasFn(data, &"getTextRankStrokeStatus"):
			var c = data.getTextRankStrokeStatus()
			if c is Color:
				Utility.setOutline(lbl, c, 2)
	if hasUi("_imgRankStatus"):
		var img: Control = ui("_imgRankStatus")
		img.visible = statusIcon != ""
		if statusIcon != "":
			UIUtils.loadTexture(img, statusIcon)
	return true


func _syncTime(data) -> void:
	var module := RankingCommonModule.getInstance()
	var eventData = module.getCurrentEventT1RankingData() if _displayType == T.EventT1 else null
	if RankingCommonModule.hasFn(eventData, &"isRanking") and eventData.isRanking() and hasUi("_labelTimeRemain"):
		stopUpdateTime()
		setTimeLeftVisible(true)
		(ui("_labelTimeRemain") as Label).text = Localization.text("room_result_title")
		return
	if RankingCommonModule.hasFn(eventData, &"getTimeLeft") and _syncTimeValue(eventData.getTimeLeft()):
		return
	if RankingCommonModule.hasFn(eventData, &"getEXP") and _syncTimeValue(eventData.getEXP()):
		return
	if _syncTimeValue(_getTimeValueByType(_displayType, data)):
		return
	_hideTimeRemain()


## a remaining time (seconds) or an end time (server seconds)
func _getTimeValueByType(type, royalData) -> float:
	match type:
		T.FreeMode:
			return RankingNewModule.getInstance().getRemainTime()
		T.NocIndex:
			var resetTs := NocIndexData.getInstance().getRankingResetTs()
			return (resetTs - NocIndexUtils.nowMs()) * 0.001 if resetTs > 0 else 0.0
		T.Guild:
			var league = RankingCommonModule.callIf(RankingCommonModule.findInstance("GuildManager"), &"getMyGuildLeagueInfo")
			return float(league.getEndTime()) if RankingCommonModule.hasFn(league, &"getEndTime") else 0.0
		T.EndlessBossPower, T.EndlessBossMemberShip:
			var ranking := RankingCommonModule.getInstance()._endlessBossRanking(type)
			return ranking.getEXP() if ranking else 0.0
	return float(royalData.get("expireTime", 0)) if royalData is Dictionary else 0.0


## > now: an end time, else a remaining time; false when nothing to count
func _syncTimeValue(value) -> bool:
	var v := float(value) if value != null else 0.0
	if v <= 0:
		return false
	var now := TimeUtil.now()
	setExpireTime(v if v > now else now + v)
	return true


# ──────────────────────── ck.CountdownTimer ────────────────────────

func setExpireTime(expireTime: float) -> void:
	_expireTime = expireTime
	setTimeLeftVisible(true)
	_updateTime()
	if _timer and _timer.is_inside_tree() and _timer.is_stopped():
		_timer.start()
	elif _timer and not _timer.is_inside_tree():
		_timer.autostart = true


func setRemainTime(seconds: float) -> void:
	setExpireTime(TimeUtil.now() + seconds)


func stopUpdateTime() -> void:
	_expireTime = -1.0
	if _timer:
		_timer.autostart = false
		if _timer.is_inside_tree():
			_timer.stop()


func setTimeLeftVisible(v: bool) -> void:
	if hasUi("_labelTimeRemain"):
		ui("_labelTimeRemain").visible = v


func _updateTime() -> void:
	if _expireTime < 0:
		return
	var left := _expireTime - TimeUtil.now()
	if left <= 0:
		stopUpdateTime()
		_hideTimeRemain()
		return
	if hasUi("_labelTimeRemain"):
		(ui("_labelTimeRemain") as Label).text = TimeUtil.formatCountdownTime(left)


func _hideTimeRemain() -> void:
	stopUpdateTime()
	if hasUi("_labelTimeRemain"):
		(ui("_labelTimeRemain") as Label).text = ""
	setTimeLeftVisible(false)


func _clearRankState() -> void:
	if hasUi("_imgRank"):
		ui("_imgRank").visible = false
	if hasUi("_labelRank"):
		(ui("_labelRank") as Label).text = ""
		ui("_labelRank").visible = false
	if hasUi("_imgRankStatus"):
		ui("_imgRankStatus").visible = false


func setReddotVisible(v: bool) -> void:
	if hasUi("_imgReddot"):
		ui("_imgReddot").visible = v


func getIconReddot() -> Control:
	return _nodes.get("_imgReddot")
