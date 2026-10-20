## NocIndexRankingTotalReward — ported from src/game/mini-game/menu/nocindex/view/ranking/NocIndexRankingTotalReward.js
## (layout Ccs.NocIndexRankingTotalReward, in the header on the ranking tab) "Tổng quà BXH": gold of the whole ranking
## from the reward rules (running number), tap = tips bubble.
class_name NocIndexRankingTotalReward
extends BaseNode

const TIPS_AUTO_HIDE_SEC := 4.0

var _tips: NocIndexUi.Tips = null


static func adoptFrom(placeholder: Control) -> NocIndexRankingTotalReward:
	var w := NocIndexRankingTotalReward.new()
	EventUiUtils.adopt(w, placeholder)
	w._tips = NocIndexUi.Tips.new(w.ui("_tipsBg"), TIPS_AUTO_HIDE_SEC)
	NocIndexUi.pressable(w.ui("_imgBg"), w._tips.toggle)
	EventBus.addListenerToNode(w, NocIndexConstants.Event.InfoLoaded, func(_d): w.refresh())
	EventBus.addListenerToNode(w, NocIndexConstants.Event.RankingUpdated, func(_d): w.refresh())
	w.refresh()
	return w


## hidden with its tab: the tips start closed next time
func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and not visible and _tips:
		_tips.reset()


func showTips() -> void: _tips.show()
func hideTips() -> void: _tips.hide()


func refresh() -> void:
	var label: Label = ui("_txtAmount")
	var total := roundf(NocIndexData.getInstance().getRankingRewardTotal(NocIndexConstants.RewardItemId.GOLD))
	var changed := label.has_meta(&"_nocVal") and roundf(label.get_meta(&"_nocVal")) != total
	NocIndexUtils.tweenLabelNumber(self, label, total, NocIndexUtils.PRICE_ANIM_SEC,
		func(v): return MeowUtils.formatNumber(roundf(v), 7, true))
	if changed:
		NocIndexUtils.popNode(ui("_imgIcon"), 1.2)
