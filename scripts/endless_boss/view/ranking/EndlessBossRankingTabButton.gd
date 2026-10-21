## EndlessBossRankingTabButton — ported from src/game/endless-boss/view/ranking/EndlessBossRankingTabButton.js
## (+ timerBehavior) A ranking type tab of the ranking popup (power / membership): icon, title, time left, red dot;
## selected = the popup switches to its ranking.
class_name EndlessBossRankingTabButton
extends EndlessBossTabButton

var _ranking_type: int = ProtoEnum.common.RankingType.RankingTypeNone
var _rankingData: RankingDataBehavior = null
var _iconSize := Vector2.ZERO
var _exp := 0.0
var _timer: Timer = null


static func adoptFrom(placeholder: Control) -> EndlessBossTabButton:
	var b := EndlessBossRankingTabButton.new()
	EventUiUtils.adopt(b, placeholder)
	b._iconSize = (b.ui("_imgIcon") as Control).size
	b._txtName = b.ui("_txtName")
	GameUtils.initPressableWidget(b.ui("_layoutRoot"), b.onPressed)
	(b.ui("_imgRedDot") as Control).visible = false
	b._selectTab(false)
	return b


func setRankingData(data: RankingDataBehavior) -> void:
	_rankingData = data
	_ranking_type = data.getType()
	var icon: Control = ui("_imgIcon")
	Utility.reloadImageTexture(icon, EndlessBossUtils.getImgIconRanking(_ranking_type))
	var tex: Texture2D = (icon as TextureRect).texture if icon is TextureRect else null
	if tex:
		var ts := tex.get_size()
		icon.scale = Vector2.ONE * minf(_iconSize.x / ts.x, _iconSize.y / ts.y)
	var txt: Label = ui("_txtName")
	txt.clip_text = false  # Cocos text grows with its string
	txt.text = EndlessBossUtils.getTitleRanking(_ranking_type)


## ck.TabSelectorItem.setSelected (the backgrounds)
func _selectTab(isSelected: bool) -> void:
	(ui("_imgBgrSelected") as Control).visible = isSelected
	(ui("_imgBgrNormal") as Control).visible = not isSelected


func setSelected(isSelected: bool) -> void:
	if not is_instance_valid(self):
		return
	_selectTab(isSelected)
	var popup = EndlessBossManager.getInstance().getRankingPopup()
	if isSelected and is_instance_valid(popup):
		popup.setRankingType(_ranking_type)
	if not isSelected:
		updateReddot()


func getRankingType() -> int: return _ranking_type


func updateReddot() -> void:
	if _rankingData:
		(ui("_imgRedDot") as Control).visible = _rankingData.hasReddot()


# ──────────────────────── timerBehavior ────────────────────────

func setEXP(expSecond: float) -> void:
	_exp = expSecond
	var lbl: Label = ui("_labelTimeRemain")
	if _exp <= 0:
		lbl.visible = false
		return
	var t := _exp - Time.get_unix_time_from_system()
	if t <= 0:
		onTimeExpired()
		return
	lbl.visible = true
	lbl.text = TimeUtil.formatCountdownTime(t)
	if not is_instance_valid(_timer):
		_timer = Timer.new()
		_timer.wait_time = 0.5
		_timer.timeout.connect(_updateRemainTime)
		add_child(_timer)
	if _timer.is_inside_tree():
		_timer.start()
	else:
		_timer.autostart = true  # starts when it enters the tree


func _updateRemainTime() -> void:
	var t := _exp - Time.get_unix_time_from_system()
	if t <= 0:
		onTimeExpired()
	else:
		(ui("_labelTimeRemain") as Label).text = TimeUtil.formatCountdownTime(t)


func onTimeExpired() -> void:
	if is_instance_valid(_timer):
		_timer.stop()
	(ui("_labelTimeRemain") as Label).text = Localization.text("TXT_ENDED")
