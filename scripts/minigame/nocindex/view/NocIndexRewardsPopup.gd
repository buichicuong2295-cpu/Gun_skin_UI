## NocIndexRewardsPopup — ported from src/game/mini-game/menu/nocindex/view/reward/NocIndexRewardsPopup.js
## (layout Ccs.NocIndexRewardsPopup) Session result "CHỐT LỜI" / "HOÀ VỐN" / "LỖ RỒI": the whole popup reskins
## (title + mascot, glow, flying candle, profit frame, colours), a random title by the profit tier, profit-loss
## line "+N (x.xx%)", candles left, the rewards. Closing gives the rewards position to the scene callback.
class_name NocIndexRewardsPopup
extends NocIndexPopup

const SCENE_NAME := "NocIndexRewardsPopup"
const SIZE_KEEP := "keep"
const SIZE_NATIVE := "native"
const SIZE_FIT_HEIGHT := "fitHeight"
const SKIN_PROFIT := {titleBg = "other/result_title_chotloi.png", title = "txt_chotloi.png",
	congratBg = "other/loi_frame_title.png", glow = "other/loi_glow.png", glowCandle = "other/loi_particle_candle.png",
	pnlBg = "other/loi_frame.png", pnlColor = Color8(10, 210, 0), titleColor = Color8(255, 240, 0),
	titleOutline = Color8(154, 75, 13)}
const SKIN_DRAW := {titleBg = "other/result_title_hoavon.png", title = "txt_hoavon.png",
	congratBg = "other/hoa_frame_title.png", glow = "other/hoa_glow.png", glowCandle = "other/hoa_particle_candle.png",
	pnlBg = "other/hoa_frame.png", pnlColor = Color8(255, 240, 0), titleColor = Color8(255, 240, 0),
	titleOutline = Color8(154, 75, 13)}
const SKIN_LOSS := {titleBg = "other/result_title_thualo.png", title = "txt_lorui.png",
	congratBg = "", glow = "other/thua_glow.png", glowCandle = "other/thua_candle_particle_candle.png",
	pnlBg = "other/thua_frame.png", pnlColor = Color8(255, 65, 55), titleColor = Color8(0, 234, 255),
	titleOutline = Color8(88, 0, 178)}
const CONGRAT_OUTLINE_SIZE := 3
const REWARD_CELL_SIZE := Vector2(150, 150)
const REWARD_CELL_GAP := 180.0
const AMOUNT_FONT_SIZE := 42
const TITLE_HIGH := {prefix = "txt_noc_index_title_high_", count = 8}
const TITLE_MID := {prefix = "txt_noc_index_title_mid_", count = 5}
const TITLE_LOSS := {prefix = "txt_noc_index_title_loss_", count = 6}
const RATE_BPS_HIGH := 8000
const RATE_BPS_MID := 3000
const RATE_BPS_LOSS := -1000
const TITLE_PANEL_DROP := 70.0

var _rewardCells: Array = []
var _titleBaseOffsets := Vector2.ZERO
## the skin applied once the popup is in the tree (stretched anchors: the real sizes)
var _skin: Dictionary = SKIN_PROFIT


static func create() -> NocIndexRewardsPopup:
	var p := NocIndexRewardsPopup.new()
	p.syncAllChild(Ccs.NocIndexRewardsPopup)
	p._initPopup(220)
	var pt: Control = p.ui("_panelTitle")
	p._titleBaseOffsets = Vector2(pt.offset_top, pt.offset_bottom)
	NocIndexUi.pressable(p.ui("_layoutClaim"), p.hidePopup)
	return p


## random title key of the profit tier (none between -10 % and +30 %)
static func pickTitleKey(rateBps: float):
	var tier = null
	if rateBps > RATE_BPS_HIGH:
		tier = TITLE_HIGH
	elif rateBps >= RATE_BPS_MID:
		tier = TITLE_MID
	elif rateBps < RATE_BPS_LOSS:
		tier = TITLE_LOSS
	if tier == null:
		return null
	return tier.prefix + str(1 + randi() % int(tier.count))


## profit / draw / loss from the settlement (100 bps = 1 %)
## (pnl / rate left out = derived from the opening / final assets: the tutorial)
func setSessionSummary(openingCandleCapital: float, finalAssetCandle: float, settlementPnlCandle: float = NAN,
		settlementPnlRateBps: float = NAN) -> void:
	var opening := 0.0 if is_nan(openingCandleCapital) else openingCandleCapital
	var finalAsset := opening if is_nan(finalAssetCandle) else finalAssetCandle
	var pnl := finalAsset - opening if is_nan(settlementPnlCandle) else settlementPnlCandle
	var rateBps := (pnl * 10000 / opening if opening else 0.0) if is_nan(settlementPnlRateBps) else settlementPnlRateBps
	var isDraw := roundi(pnl) == 0
	var isLoss := not isDraw and pnl < 0
	var skin: Dictionary = SKIN_DRAW if isDraw else (SKIN_LOSS if isLoss else SKIN_PROFIT)
	_applySkin(skin)
	_applyCongrat(skin, rateBps)
	_applyPnl(pnl, rateBps, isLoss)


func _applySkin(skin: Dictionary) -> void:
	_skin = skin
	if not is_inside_tree():
		return
	_swapTexture(ui("_imgTitleBG"), skin.titleBg, SIZE_FIT_HEIGHT)
	_swapTexture(ui("_imgTitle"), skin.title, SIZE_FIT_HEIGHT)
	_swapTexture(ui("_imgResult"), skin.pnlBg, SIZE_KEEP)
	_swapTexture(ui("_imgGlow"), skin.glow, SIZE_NATIVE)
	_swapTexture(ui("_imgGlowCandle"), skin.glowCandle, SIZE_NATIVE)
	_applyCongratBg(skin.congratBg)
	Utility.setTextColor(ui("_txtPnl"), skin.pnlColor)


## the loss skin has no title strip: hide only the picture (its two texts stay)
func _applyCongratBg(key: String) -> void:
	var img: TextureRect = ui("_imgTitleBg")
	if key != "":
		_swapTexture(img, key, SIZE_KEEP)
		img.self_modulate.a = 1
	else:
		img.self_modulate.a = 0


## keep the size / the frame's own size / keep the height (width from the frame ratio); the anchor stays
func _swapTexture(img: Control, key: String, mode: String) -> void:
	if not is_instance_valid(img):
		return
	var sz := img.size
	UIUtils.loadTexture(img, key)
	# the converter hides a layout image without a texture (setImageTexture shows it in the JS)
	img.self_modulate.a = 1
	if mode == SIZE_KEEP:
		return
	var tex := ResMgr.getTexture(key)
	if not tex:
		return
	var native := tex.get_size()
	if mode == SIZE_FIT_HEIGHT and native.y > 0 and sz.y > 0:
		if img is NinePatchRect:
			var np := img as NinePatchRect
			np.patch_margin_left = 0
			np.patch_margin_right = 0
			np.patch_margin_top = 0
			np.patch_margin_bottom = 0
		_setAxisSize(img, 0, sz.y * native.x / native.y)
	else:
		_setAxisSize(img, 0, native.x)
		_setAxisSize(img, 1, native.y)


## width (axis 0) / height (axis 1) keeping the anchor point, through the offsets when that axis has one anchor
## (setting `size` on a node stretched on the other axis is undone at the next layout)
static func _setAxisSize(c: Control, axis: int, v: float) -> void:
	if axis == 0 and c.anchor_left != c.anchor_right:
		UIUtils.setCocosWidth(c, v)
		return
	if axis == 1 and c.anchor_top != c.anchor_bottom:
		UIUtils.setCocosHeight(c, v)
		return
	var old: float = c.size[axis]
	var ratio: float = c.pivot_offset[axis] / old if old > 0 else 0.0
	if axis == 0:
		var ax := c.offset_left + c.pivot_offset.x
		c.offset_left = ax - ratio * v
		c.offset_right = c.offset_left + v
		c.pivot_offset.x = ratio * v
	else:
		var ay := c.offset_top + c.pivot_offset.y
		c.offset_top = ay - ratio * v
		c.offset_bottom = c.offset_top + v
		c.pivot_offset.y = ratio * v


func _applyCongrat(skin: Dictionary, rateBps: float) -> void:
	var key = pickTitleKey(rateBps)
	(ui("_imgTitleBg") as Control).visible = key != null
	_lowerTitlePanel(key == null)
	if key == null:
		return
	var txt: Label = ui("_txtCongrats")
	txt.text = Localization.text(key)
	Utility.setTextColor(txt, skin.titleColor)
	Utility.setOutline(txt, skin.titleOutline, CONGRAT_OUTLINE_SIZE)


## no title strip: the title panel drops into its place
func _lowerTitlePanel(lowered: bool) -> void:
	var pt: Control = ui("_panelTitle")
	var drop := TITLE_PANEL_DROP if lowered else 0.0
	pt.offset_top = _titleBaseOffsets.x + drop
	pt.offset_bottom = _titleBaseOffsets.y + drop


func _applyPnl(pnl: float, rateBps: float, isLoss: bool) -> void:
	(ui("_txtPnlLabel") as Label).text = Localization.text("txt_noc_index_loss" if isLoss else "txt_noc_index_profit")
	var sign := "-" if isLoss else "+"
	var amount := MeowUtils.formatNumber(absf(roundf(pnl)), 7, true)
	(ui("_txtPnl") as Label).text = sign + amount + " (" + sign + String.num(absf(rateBps) / 100, 2).pad_decimals(2) + "%)"


func setFinalCandle(candle: float) -> void:
	(ui("_txtCandle") as Label).text = MeowUtils.formatNumber(candle, 7, true)


func setRewards(rewards: Array) -> void:
	for c in _rewardCells:
		if is_instance_valid(c):
			c.queue_free()
	_rewardCells = []
	for r in rewards:
		var cell := ItemCell.create()
		cell.setTxtAmountFontSize(AMOUNT_FONT_SIZE)
		cell.setID(r.getID())
		cell.setAmount(r.getAmount())
		cell.setItemSize(REWARD_CELL_SIZE)
		cell.setItemTouched(false)
		(ui("_nodeRewards") as Control).add_child(cell)
		_rewardCells.append(cell)
	EventUiUtils.layoutHorizontal(_rewardCells, Vector2.ZERO, REWARD_CELL_GAP)


func showPopup(parent: Node = null) -> void:
	_showIn(SCENE_NAME, 102, parent)
	_applySkin(_skin)


## the callback gets where the rewards are (start of the RP collect)
func _fireDone() -> void:
	if _doneFired:
		return
	_doneFired = true
	if _doneCb.is_valid():
		_doneCb.call(GameUtils.getWorldPosition(ui("_nodeRewards")))
