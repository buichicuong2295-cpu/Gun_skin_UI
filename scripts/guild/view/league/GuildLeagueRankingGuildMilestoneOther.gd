## GuildLeagueRankingGuildMilestoneOther — ported from src/game/guild/view/guild-league/GuildLeagueRankingGuildMilestone.js
## (GuildLeagueRankingGuildMilestoneOther) A guild of my league: rank (gold / silver / bronze box for the top 3),
## badge (+ rank up / down icon), name, league score. A tap opens the guild detail (the list's item_clicked calls
## onClicked; my row has a touch callback instead: scroll to my guild).
class_name GuildLeagueRankingGuildMilestoneOther
extends GuildLeagueRankingGuildMilestone

const SCORE_ICON := "icon_guild_league_score.png"

var _info: GuildData = null
var _touchCb: Callable = Callable()
var _clickDisabled := false
## GuildLeagueRankingGuildPopup / GuildLeagueDetailGuildTab (isScrolling)
var _delegate = null
var _txtScore: TextWithIcon = null
var _imgMilestone: Control = null
var _imgScoreBox: Control = null
var _imgRankBox: Control = null
var _imgBadge: Control = null
var _imgIconRank: Control = null
var _txtRank: Label = null
var _txtGuildName: Label = null


static func create() -> GuildLeagueRankingGuildMilestoneOther:
	var m := GuildLeagueRankingGuildMilestoneOther.new()
	m.syncAllChild(Ccs.GuildLeagueGuildMilestone)
	m._initRow()
	return m


func _initRow() -> void:
	LayoutUtils.freezeAnchors(getRootNode())  # laid out before entering the tree
	GuildLeagueUi.loadMissingTextures(self, {"_imgRankBox": "guild-league/Box_Rank_1.png"})
	_imgMilestone = ui("_imgMilestone")
	_imgScoreBox = ui("_imgScoreBox")
	_imgRankBox = ui("_imgRankBox")
	_imgBadge = ui("_imgBadge")
	_imgIconRank = ui("_imgIconRank")
	_txtRank = ui("_txtRank")
	_txtGuildName = ui("_txtGuildName")
	_initData()
	_initTxtScore()
	_initStates()
	_initEvents()


func _initData() -> void:
	_info = null
	_touchCb = Callable()
	_delegate = null


func _initTxtScore() -> void:
	_txtScore = TextWithIcon.createIconFirst("", SCORE_ICON, 34, Utility.getNumberFont())
	_txtScore.name = "_txtScore"
	_txtScore.enableOutline(Color("#886754"), 2)
	_imgMilestone.add_child(_txtScore)
	_placeTxtScore()


## at the score box's anchor point (Cocos: the box position)
func _placeTxtScore() -> void:
	_txtScore.position = _imgScoreBox.position + _imgScoreBox.pivot_offset


## enableTouched(_imgMilestone, true, false): the row does not swallow (the list scrolls under it)
func _initStates() -> void:
	_imgMilestone.mouse_filter = Control.MOUSE_FILTER_PASS


func _initEvents() -> void:
	_imgMilestone.gui_input.connect(_onMilestoneTouched)


func disableClickEvent() -> void:
	_imgMilestone.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_clickDisabled = true


## began: 0.98, ended: the touch callback (my row), canceled: back to 1. A list row's tap is the list's
## item_clicked (drag-aware) -> onClicked
func _onMilestoneTouched(e: InputEvent) -> void:
	if not (e is InputEventMouseButton and (e as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT):
		return
	_imgMilestone.pivot_offset = _imgMilestone.size * 0.5
	if e.pressed:
		_imgMilestone.scale = Vector2.ONE * 0.98
		return
	_imgMilestone.scale = Vector2.ONE
	if _touchCb.is_valid() and _info and Rect2(Vector2.ZERO, _imgMilestone.size).has_point(e.position):
		_touchCb.call(_info.getGuildID())


## TOUCH_ENDED without a touch callback: the guild detail (not while the list scrolls)
func onClicked() -> void:
	if _touchCb.is_valid() or _clickDisabled:
		return
	if _delegate != null and is_instance_valid(_delegate) and _delegate.isScrolling():
		return
	if _info:
		GuildDetailPopup.showPopup(null, _info)


func setDelegate(delegate) -> void:
	_delegate = delegate


func getInfo() -> GuildData:
	return _info


func setInfo(info: GuildData, rank: int, status: int) -> void:
	if not info:
		return
	_info = info
	# common info
	_txtRank.text = str(rank)
	_txtGuildName.text = info.getGuildName()
	LabelStyle.setFontSize(_txtGuildName, 27)
	_txtGuildName.set_meta(&"_defaultFontSize", 27)
	TextUtils.fitTextWidth(_txtGuildName, 190)
	Utility.reloadImageTexture(_imgBadge, GuildUtils.getGuildBadgeFile(info.getGuildAvatar()))
	# score
	_txtScore.setString(MeowUtils.formatNumber(info.getGuildScore(), 7, true))
	var w := _txtScore.getWidth()
	_txtScore.scale = Vector2.ONE * (minf(1, _imgScoreBox.size.x * 0.95 / w) if w > 0 else 1.0)
	# adjust
	_adjust(rank)
	_updateRank(status)


func _updateRank(status: int) -> void:
	setRankStatusIcon(_imgIconRank, status)


## STAND_STILL: hidden, PROMOTION: rank up icon, RELEGATION: rank down icon
static func setRankStatusIcon(img: Control, status: int) -> void:
	if status == RANK.STAND_STILL:
		img.visible = false
	elif status == RANK.PROMOTION:
		img.visible = true
		Utility.reloadImageTexture(img, "icon_rank_up_1.png")
	elif status == RANK.RELEGATION:
		img.visible = true
		Utility.reloadImageTexture(img, "icon_rank_down_1.png")


func _adjust(rank: int) -> void:
	var box := "guild_rank_normal.png"
	var txtOutline := Color("#000000")
	var txtColor := Color("#785114")
	var milestone := "guild_league_user_milestone.png"
	match rank:
		1:
			box = "guild_rank_gold.png"
			txtColor = Color("#713e07")
			txtOutline = Color("#c8650d")
			milestone = "guild_league_user_milestone_1st.png"
		2:
			box = "guild_rank_silver.png"
			txtColor = Color("#155da1")
			txtOutline = Color("#487b91")
			milestone = "guild_league_user_milestone_2nd.png"
		3:
			box = "guild_rank_bronze.png"
			txtColor = Color("#722a0c")
			txtOutline = Color("#8a4545")
			milestone = "guild_league_user_milestone_3rd.png"
	Utility.setOutline(_txtRank, txtOutline, 2)
	Utility.setTextColor(_txtGuildName, txtColor)
	Utility.reloadImageTexture(_imgRankBox, box)
	EventUiUtils.fitMin(_imgRankBox, 65, 65)
	UIUtils.loadTexture(_imgMilestone, milestone)
	UIUtils.setPositionByPercent(_txtRank, 0.5, 0.55)


func getMilestoneSize() -> Vector2:
	return _imgMilestone.size


func setTouchCallback(cb: Callable) -> void:
	_touchCb = cb


## the row as wide as the ranking popup (611 otherwise), children at their percent positions
func reset() -> void:
	_imgMilestone.scale = Vector2.ONE
	UIUtils.setCocosWidth(_imgMilestone, _rowWidth(611))
	var w := _imgMilestone.size.x
	var h := _imgMilestone.size.y
	UIUtils.setCocosPosition(_imgRankBox, Vector2(w * 0.0738, h * 0.5))
	UIUtils.setCocosPosition(_imgScoreBox, Vector2(w * 0.8210, h * 0.5348))
	UIUtils.setCocosPosition(_txtGuildName, Vector2(w * 0.3142, h * 0.6))
	UIUtils.setCocosPosition(_imgBadge, Vector2(w * 0.225, h * 0.53))
	# the score text follows its box (in Cocos it stays where the 500 px layout put it)
	_placeTxtScore()
