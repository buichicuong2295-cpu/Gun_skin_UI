## RankingCommonButtonTab — ported from src/game/ranking-common/view/RankingCommonButtonTab.js
## (layout Ccs.RankingCommonButtonTab) A tab of the ranking hub's bottom bar: the type's icon (its natural size),
## name, time left (or "Đi tới"), red dot; green name when selected; tap = callback(tab).
## Zero-size node, origin = the bottom centre (the popup sets the JS anchor (0.5, 0)): the icon sits above it.
class_name RankingCommonButtonTab
extends BaseNode

const T := ProtoEnum.ranking.RankingType
const MIN_VISUAL_WIDTH := 110.0
const COLOR_NAME_ON := Color("#B7FF94")
const COLOR_NAME_OFF := Color8(214, 214, 214)
const COLOR_TIME_ON := Color8(255, 255, 255)
const COLOR_TIME_OFF := Color8(190, 190, 190)

var _type = null
var _selected := false
var _callback: Callable = Callable()


static func create(type = T.Royal, callback: Callable = Callable()) -> RankingCommonButtonTab:
	var tab := RankingCommonButtonTab.new()
	tab.setData(type)
	tab.setCallback(callback)
	return tab


func _init() -> void:
	super()
	syncAllChild(Ccs.RankingCommonButtonTab)
	GameUtils.initPressableWidget(ui("_imgButton"), _onClicked)
	(ui("_txtTime") as Label).text = ""
	setSelected(false)


func setData(type) -> void:
	_type = type
	_setButtonTexture(_getIconByType(type))
	(ui("_txtName") as Label).text = RankingCommonConstants.getTypeName(type)
	syncData()


func syncData() -> void:
	ui("_imgReddot").visible = _hasReddot(_type)
	(ui("_txtTime") as Label).text = _getTimeText(_type)


func getType():
	return _type


func getVisualWidth() -> float:
	return maxf((ui("_imgButton") as Control).size.x, MIN_VISUAL_WIDTH)


func setCallback(callback: Callable) -> void:
	_callback = callback


func setSelected(selected: bool) -> void:
	_selected = selected
	Utility.setTextColor(ui("_txtName"), COLOR_NAME_ON if selected else COLOR_NAME_OFF)
	Utility.setTextColor(ui("_txtTime"), COLOR_TIME_ON if selected else COLOR_TIME_OFF)


func isSelected() -> bool:
	return _selected


## the icon at its natural size, centred on the origin (bottom at y 0); the red dot at (93.8 %, 76.3 %) of it
func _setButtonTexture(frame: String) -> void:
	var img: Control = ui("_imgButton")
	var tex := ResMgr.getTexture(frame)
	if tex == null:
		return
	UIUtils.loadTexture(img, frame)
	var sz := tex.get_size()
	img.offset_left = -sz.x * 0.5
	img.offset_right = sz.x * 0.5
	img.offset_top = -sz.y
	img.offset_bottom = 0
	img.pivot_offset = Vector2(sz.x * 0.5, sz.y)
	UIUtils.setCocosPosition(ui("_imgReddot"), Vector2(sz.x * 0.9382, sz.y * 0.7628))


func _getIconByType(type) -> String:
	match type:
		T.EndlessBossPower, T.EndlessBossMemberShip:
			return "ranking_endless_boss_icon.png"
		T.EventT1:
			return "ranking_event_icon.png"
		T.FreeMode:
			return "ranking_freemode_icon.png"
		T.Guild:
			return "ranking_guild_icon.png"
		T.NocIndex:
			return "ranking_noc_index_icon.png"
	return "ranking_royal_icon.png"


func _hasReddot(type) -> bool:
	var m := RankingCommonModule.getInstance()
	if RankingCommonConstants.isEndlessBossType(type):
		return m.hasReddotByType(T.EndlessBossPower) or m.hasReddotByType(T.EndlessBossMemberShip)
	return m.hasReddotByType(type)


func _getTimeText(type) -> String:
	# the event's info is on its way: keep the last text
	if type == T.EventT1 and RankingCommonModule.getInstance().isEventT1InfoPending():
		return (ui("_txtTime") as Label).text
	var remain := _getRemainTime(type)
	if remain > 0:
		return TimeUtil.formatCountdownTime(remain)
	return RankingCommonConstants.getTypeTimeText(type)


func _getRemainTime(type) -> float:
	var m := RankingCommonModule.getInstance()
	match type:
		T.Royal:
			var info = m.getRoyalCommonInfo()
			return _remainByEndTime(float(info.get("expireTime", 0))) if info is Dictionary else 0.0
		T.FreeMode:
			return RankingNewModule.getInstance().getRemainTime()
		T.NocIndex:
			var resetTs := NocIndexData.getInstance().getRankingResetTs()
			return (resetTs - NocIndexUtils.nowMs()) * 0.001 if resetTs > 0 else 0.0
		T.Guild:
			var manager := RankingCommonModule.findInstance("GuildManager")
			var league = RankingCommonModule.callIf(manager, &"getMyGuildLeagueInfo")
			return _remainByEndTime(float(league.getEndTime())) if RankingCommonModule.hasFn(league, &"getEndTime") else 0.0
		T.EventT1:
			var data = m.getCurrentEventT1RankingData()
			if RankingCommonModule.hasFn(data, &"getTimeLeft"):
				return float(data.getTimeLeft())
			if RankingCommonModule.hasFn(data, &"getEXP"):
				return _remainByEndTime(float(data.getEXP()))
			return 0.0
		T.EndlessBossPower, T.EndlessBossMemberShip:
			var ranking := m._endlessBossRanking(type)
			return _remainByEndTime(ranking.getEXP()) if ranking else 0.0
	return 0.0


static func _remainByEndTime(endTime: float) -> float:
	return endTime - TimeUtil.now() if endTime > 0 else 0.0


func _onClicked() -> void:
	if _callback.is_valid():
		_callback.call(self)
