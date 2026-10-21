## RankingIcon — ported from src/game/ranking/view/RankingIcon.js (layout Res.new_ranking_icon)
## The lobby's ranking button (offer column): my rank (top 3 as a medal number), the time left (last day counts down),
## the red dot (gifts to claim). Tap = RankingNewModule.showFeature(). Zero-size node, origin = the button centre
## (content 100 x 80 in the column).
class_name RankingIcon
extends BaseNode

const SIZE := Vector2(100, 80)

var _remainTime := 0.0


func _init() -> void:
	super()
	syncAllChild(Res.new_ranking_icon)
	name = "_iconRanking"
	ui("_imgReddot").visible = false
	ui("_labelRank").visible = false
	ui("_labelTimeRemain").visible = false
	var lr := ui("_labelRank") as Label
	Utility._settings(lr).font = Utility.getNumberFont()
	(ui("_btnRanking") as BaseButton).pressed.connect(onBtnRankingClicked)
	set_process(false)


func _enter_tree() -> void:
	EventBus.addListenerToNode(self, CustomEvent.UPDATE_RANKING_ICON_INFO, func(_v = null): updateInfo())
	EventBus.addListenerToNode(self, CustomEvent.UPDATE_RANKING_REDDOT, func(v = null): setReddotVisible(bool(v)))


func _ready() -> void:
	updateInfo()
	setReddotVisible(RankingNewModule.getInstance().hasReward())
	# showIcon: pops in at 0.8
	scale = Vector2.ONE * 0.4
	create_tween().tween_property(self, "scale", Vector2.ONE * 0.8, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func onBtnRankingClicked() -> void:
	RankingNewModule.getInstance().showFeature()
	setReddotVisible(false)


func updateInfo() -> void:
	var m := RankingNewModule.getInstance()
	_remainTime = m.getRemainTime()
	var time := ui("_labelTimeRemain") as Label
	time.visible = _remainTime > 0
	if _remainTime > 0:
		_setTimeLeft(_remainTime)
		set_process(_remainTime <= 86400)
	var rank := m.getMyRank()
	var img: Control = ui("_imgRank")
	var lbl := ui("_labelRank") as Label
	if rank >= 1 and rank <= 3:
		img.visible = true
		lbl.visible = false
		Utility.reloadImageTexture(img, m.getRankNumImage(rank))
	elif rank >= 1:
		img.visible = false
		lbl.visible = true
		lbl.text = str(rank)
	else:
		img.visible = false
		lbl.visible = false


func _process(dt: float) -> void:
	_remainTime -= dt
	if _remainTime <= 0:
		_remainTime = 0
		set_process(false)
		ui("_labelTimeRemain").visible = false
	else:
		_setTimeLeft(_remainTime)


func _setTimeLeft(t: float) -> void:
	(ui("_labelTimeRemain") as Label).text = TimeUtil.formatCountdownTime(t)


func getIconReddot() -> Control:
	return ui("_imgReddot")


func setReddotVisible(v: bool) -> void:
	ui("_imgReddot").visible = v
