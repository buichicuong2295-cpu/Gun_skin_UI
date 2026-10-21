## EndlessBossRankingTut — ported from src/game/endless-boss/view/ranking/EndlessBossRankingTut.js
## (+ EndlessBossRankingTutPower, isPower) How the ranking works: the title drops in, then the 3 steps and the OK
## button pop in one by one.
class_name EndlessBossRankingTut
extends PopupBehavior

var _isPower := false
var _steps: Array = []


static func showPopup(isPower: bool) -> EndlessBossRankingTut:
	var p := EndlessBossRankingTut.new()
	p._isPower = isPower
	p.syncAllChild(Ccs.EndlessBossRankingTutPower if isPower else Ccs.EndlessBossRankingTut)
	p._initBgr()
	p._initPopup()
	GameUtils.initPressableWidget(p.ui("_imgBtnOk"), p._onBtnCloseClicked)
	p._steps = [p.ui("_nodeStep1"), p.ui("_nodeStep2"), p.ui("_nodeStep3"), p.ui("_imgBtnOkBgr")]
	for n in p._steps:
		(n as CanvasItem).visible = false
	p._localize()
	PopupManager.showLayer(p, "EndlessBossRankingTut", null)
	return p


static func _highlight(s: String) -> String:
	return s.replace("<a>", "<font color='#FEF600'> ").replace("</a>", "</font>")


func _localize() -> void:
	var str1 := _highlight(Localization.text("txt_endless_boss_ranking_tut_1"))
	if _isPower:
		str1 = str1.replace("<image>", "<img src=#endless-boss-play/icon_ranking_power_score.png scale=0.5>")
	else:
		str1 = str1.replace("<image>", "<img src=#endless-boss-play/icon_ranking_score.png scale=0.75>")
	EndlessBossUi._setText(ui("_txtCallout01"), str1)
	EndlessBossUi._setText(ui("_txtCallout02"), _highlight(Localization.text(
		"txt_endless_boss_ranking_tut_power_2" if _isPower else "txt_endless_boss_ranking_tut_2")))
	EndlessBossUi._setText(ui("_txtCallout03"), Localization.text("txt_endless_boss_ranking_tut_3"))
	if not _isPower:
		EndlessBossUi._setText(ui("_txtNote02"), Localization.text("txt_endless_boss_ranking_score_tips"))  # (an HtmlText)


func showNodes() -> void:
	var time := 0.0
	for n in _steps:
		(n as CanvasItem).visible = true
		EndlessBossUi.popIn(n, 0.3, Callable(), time)
		time += 0.5


## the title from above the top (y 1.05 h) to 0.9 h, then the steps
func playShowAnimation(callback: Callable) -> void:
	var title: Control = ui("_imgTitleBG")
	var h := size.y
	EventUiUtils.setPos(title, Vector2(size.x * 0.5, h * 1.05))
	var from := title.position
	EventUiUtils.setPos(title, Vector2(size.x * 0.5, h * 0.9))
	var to := title.position
	title.position = from
	var t := title.create_tween()
	t.tween_property(title, "position", to, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_callback(func():
		if callback.is_valid():
			callback.call()
		showNodes())
