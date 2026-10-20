## NocIndexSellSucessPopup — ported from src/game/mini-game/menu/nocindex/view/market/NocIndexSellSucessPopup.js
## (layout Ccs.NocIndexSellSucessPopup; the "Sucess" typo is the layout's) "Giao dịch thành công" after a sale: item
## icon, "Bán thành công N <name>, bạn nhận được" + candles (+ RP outside the tutorial), the Noc character happy on a
## profit. Closing flies the candles / RP / mRP to the HUD.
class_name NocIndexSellSucessPopup
extends PopupBehavior

const SCENE_NAME := "NocIndexSellSucessPopup"
const REWARD_CELL_SIZE := Vector2(96, 96)
const REWARD_CELL_GAP := 110.0
const HINT_OFFSET_Y := 60.0

var _info: Dictionary = {}
var _rewardCells: Array = []
var _collectPlayed := false
var _char: SpineSprite = null
var _hintDelegate: ItemHintDelegate = null


static func create() -> NocIndexSellSucessPopup:
	var p := NocIndexSellSucessPopup.new()
	p.syncAllChild(Ccs.NocIndexSellSucessPopup)
	p._initPopup(180)
	p._hintDelegate = ItemHintDelegate.new(p)
	p._addChar()
	NocIndexUi.pressable(p.ui("_btnConfirm"), p.hidePopup)
	(p.ui("_txtConfirm") as Label).text = p._text("txt_claim", "Nhận")
	p._refresh()
	return p


func _addChar() -> void:
	var sp := SpineUtils.createFromAtlas(Res.spine_noc_char_atlas)
	if sp:
		(ui("_nodeChar") as Control).add_child(sp)
		_char = sp


## profit -> "happy", else "idle"
func _refreshChar() -> void:
	if is_instance_valid(_char):
		_char.get_animation_state().set_animation("happy" if float(_info.get("pnl", 0)) > 0 else "idle", true, 0)


func setInfo(info: Dictionary) -> void:
	_info = info
	_collectPlayed = false
	_refresh()


func _refresh() -> void:
	if _info.get("itemIcon", "") != "":
		Utility.reloadImageTexture(ui("_imgIcon"), _info.itemIcon)
	var qty := int(_info.get("qty", 0))
	var tpl := _text("txt_noc_index_sell_success_desc", "Bán thành công <font color=#FFDC50> %s </font>, bạn nhận được")
	ui("_txtDesc").setString(StrUtils.formatStr(tpl, [str(qty) + " " + str(_info.get("itemName", ""))]))
	_refreshChar()
	_renderRewards()


## candles (+ RP, not in the tutorial) side by side around _nodeRewards
func _renderRewards() -> void:
	for c in _rewardCells:
		if is_instance_valid(c):
			c.queue_free()
	_rewardCells = []
	var candle := float(_info.get("candleAmount", 0))
	if not (candle > 0):
		candle = float(_info.get("qty", 0)) * float(_info.get("price", 0))
	var rp := roundi(float(_info.get("scoreDelta", 0)))
	var specs := []
	if candle > 0:
		specs.append({itemId = NocIndexConstants.CandleItemId, amount = candle})
	if rp > 0 and not NocIndexData.getInstance().isTutorialActive():
		specs.append({itemId = NocIndexConstants.RankingPointItemId, amount = rp})
	for s in specs:
		_rewardCells.append(_makeRewardCell(s))
	EventUiUtils.layoutHorizontal(_rewardCells, Vector2.ZERO, REWARD_CELL_GAP)


func _makeRewardCell(spec: Dictionary) -> ItemCell:
	var cell := ItemCell.create()
	cell.setItemSize(REWARD_CELL_SIZE)
	cell.setItemTouched(false)
	cell.setID(spec.itemId)
	var id: int = spec.itemId
	cell.setItemClickedCallback(func(c): _hintDelegate.showItemHintAtNode(id, 0, c, HINT_OFFSET_Y))
	cell.setAmount(spec.amount)
	(ui("_nodeRewards") as Control).add_child(cell)
	return cell


func _text(key: String, fallback: String) -> String:
	var t := Localization.text(key)
	return fallback if t == "" or t == key else t


func _playCloseCollectEffects() -> void:
	if _collectPlayed:
		return
	_collectPlayed = true
	var scene = NocIndexManager.getInstance().getScene()
	if not scene:
		return
	var candle := float(_info.get("candleAmount", 0))
	if not (candle > 0):
		candle = float(_info.get("qty", 0)) * float(_info.get("price", 0))
	var candlePos = _worldPos(_rewardCells[0] if _rewardCells.size() > 0 else null)
	if candlePos == null:
		candlePos = _worldPos(ui("_nodeRewards"))
	var rewardPos = _worldPos(_rewardCells[1] if _rewardCells.size() > 1 else null)
	if rewardPos == null:
		rewardPos = candlePos
	scene.playCandleCollect(candlePos, candle)
	if not NocIndexData.getInstance().isTutorialActive():
		scene.playRankingPointCollect(rewardPos, roundi(float(_info.get("scoreDelta", 0))))
	scene.playMilestonePointCollect(rewardPos, roundi(float(_info.get("deltaMrp", 0))))


func _worldPos(node):
	if not is_instance_valid(node):
		return null
	return GameUtils.getWorldPosition(node)


func hidePopup() -> void:
	_isShowing = false
	_playCloseCollectEffects()
	hide_popup()


func _onBtnCloseClicked() -> void:
	hidePopup()


func playHideAnimation(callback: Callable) -> void:
	callback.call()


func showPopup() -> void:
	var parent := NocIndexManager.getInstance().getScene()
	if not is_instance_valid(parent):
		return
	var old := parent.get_node_or_null(SCENE_NAME)
	if old:
		old.name = SCENE_NAME + "_old"
		old.queue_free()
	name = SCENE_NAME
	z_index = 102
	parent.add_child(self)
	show_popup()
