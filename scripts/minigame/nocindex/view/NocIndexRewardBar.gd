## NocIndexRewardBar — ported from src/game/mini-game/menu/nocindex/view/reward/NocIndexRewardBar.js
## (layout Ccs.NocIndexRewardBar) "Quà thưởng hiện tại": estimate of the end-of-session reward of the chosen type
## (icon + running number) from the total candle assets, shown in the box beside it (tap = explaining tips, pops in,
## hides after 4 s). The bar / button opens the embedded change-reward popup.
class_name NocIndexRewardBar
extends BaseNode

const TIPS_AUTO_HIDE_SEC := 4.0

var _chooseRewards: NocIndexChangeRewardPopup = null
var _tips: NocIndexUi.Tips = null


static func adoptFrom(placeholder: Control) -> NocIndexRewardBar:
	var b := NocIndexRewardBar.new()
	EventUiUtils.adopt(b, placeholder)
	NocIndexUi.preferOwnNodes(b)
	b._initBar()
	return b


func _initBar() -> void:
	NocIndexUi.pressable(ui("_imgBg"), _onOpen)
	_tips = NocIndexUi.Tips.new(ui("_tipsBg"), TIPS_AUTO_HIDE_SEC)
	NocIndexUi.pressable(ui("_imgBgCandle"), _tips.toggle)
	_chooseRewards = NocIndexChangeRewardPopup.adoptFrom(ui("_chooseRewards"))
	_chooseRewards.visible = false
	refresh()


func _exit_tree() -> void:
	_tips.reset()


func onTouchEndEvent(sender: Control) -> void:
	if sender == ui("_btnOpen"):
		_onOpen()


# ──────────────────────── Tips ────────────────────────

func showTips() -> void: _tips.show()
func hideTips() -> void: _tips.hide()


# ──────────────────────── Data ────────────────────────

func refresh() -> void:
	var data := NocIndexData.getInstance()
	var itemId := data.getSelectedRewardItemId()
	var candle := _candle(data)
	_refreshCandle(candle)
	var est := NocIndexUtils.estimateRewardByRate(candle, data.getConversionRate(itemId))
	var label: Label = ui("_txtAmount")
	var changed := label.has_meta(&"_nocVal") and roundi(label.get_meta(&"_nocVal")) != est
	NocIndexUtils.tweenLabelNumber(self, label, est, NocIndexUtils.PRICE_ANIM_SEC,
		func(v): return MeowUtils.formatNumber(roundf(v), 7, true))
	if changed:
		NocIndexUtils.popNode(ui("_imgIcon"), 1.2)
	_applyIcon(itemId)


## total candle assets (unspent + in the commodities held)
func _refreshCandle(candle: float) -> void:
	var label: Label = ui("_txtAmountCandle")
	var t := roundf(candle)
	var changed := label.has_meta(&"_nocVal") and roundf(label.get_meta(&"_nocVal")) != t
	NocIndexUtils.tweenLabelNumber(self, label, t, NocIndexUtils.PRICE_ANIM_SEC,
		func(v): return MeowUtils.formatNumber(roundf(v), 7, true))
	if changed:
		NocIndexUtils.popNode(ui("_imgIconCandle"), 1.2)


func _candle(data: NocIndexData) -> float:
	var rp = data.getRewardPreview()
	if rp and rp.totalAssetCandle:
		return rp.totalAssetCandle
	return data.getTotalAsset()


func _applyIcon(itemId: int) -> void:
	var file := ItemUtils.getItemImage(itemId)
	if file != "":
		Utility.reloadImageTexture(ui("_imgIcon"), file)


## in the tutorial the manager drives the same embedded popup
func _onOpen() -> void:
	hideTips()
	if NocIndexData.getInstance().isTutorialActive():
		NocIndexTutorialManager.getInstance().handleRewardButton(_chooseRewards)
		return
	_chooseRewards.showPopup()
