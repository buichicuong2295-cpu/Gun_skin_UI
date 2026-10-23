## EndlessBossEvolveResultPopup — ported from src/game/endless-boss/view/equipment/EndlessBossEvolveResultPopup.js
## (+ EndlessBossEvolveSuccessPopup.js / EndlessBossEvolveFailPopup.js, `isSuccess`) The merge result, placed in the
## evolve tab and kept on hide: success = the new gear (glow, rarity, max level, max stats); fail = the broken gears;
## both: the refund (pearl, kept gear). Tap anywhere closes.
## Success: EffectConfetti.create(0.1, 7000, true) runs on show (EndlessBossEvolveSuccessPopup._initConfetti).
class_name EndlessBossEvolveResultPopup
extends PopupBehavior

var _isSuccess := true
var _inventory: EndlessBossInventoryData = null
var _evolveTab = null
var _gridViewRefundRewards: GridView = null
var _gearItem: EndlessBossGearItem = null
var _gearItems: Array = []
var _statItemMaxLevel: EndlessBossStatItem = null
var _statItems: Array = []
var _effectConfetti: EffectConfetti = null


static func adoptFrom(placeholder: Control, isSuccess: bool) -> EndlessBossEvolveResultPopup:
	var p := EndlessBossEvolveResultPopup.new()
	p._isSuccess = isSuccess
	EventUiUtils.adopt(p, placeholder)
	EndlessBossUi.preferOwnNodes(p)
	p._initResult()
	return p


func _initResult() -> void:
	_initPopup(0)
	setKeepOnHide(true)
	visible = false
	_inventory = EndlessBossManager.getInstance().getData().getInventory()
	_gridViewRefundRewards = GridView.create(6)
	_gridViewRefundRewards.setMargin(25)
	(ui("_layoutRefundRewards") as Control).add_child(_gridViewRefundRewards)
	ActionUtils.fadeIdle(ui("_txtTapAnywhere"))
	if _isSuccess:
		_gearItem = EndlessBossGearItem.adoptFrom(ui("_gearItem"))
		_statItemMaxLevel = EndlessBossStatItem.adoptFrom(ui("_statItemMaxLevel"), 3)
		_statItems = [EndlessBossStatItem.adoptFrom(ui("_statItem1"), 3), EndlessBossStatItem.adoptFrom(ui("_statItem2"), 3)]
		_effectConfetti = EffectConfetti.create(0.1, 7000, true)
		add_child(_effectConfetti)
	else:
		_gearItems = [EndlessBossGearItem.adoptFrom(ui("_gearItem1")), EndlessBossGearItem.adoptFrom(ui("_gearItem2"))]
		for g in _gearItems:
			g.setGlowDarkVisible(true)
	# the whole screen closes it
	mouse_filter = Control.MOUSE_FILTER_STOP
	gui_input.connect(_onTapRelease.bind(_onBtnCloseClicked))


func setEvolveTab(tab) -> void: _evolveTab = tab


func showResult() -> void:
	show_popup()
	if _effectConfetti:
		_effectConfetti.run()


## refund: the gear rewards then the normal rewards
func setRewards(normalRewards: Array, gearRewards: Array = []) -> void:
	var hasReward := not normalRewards.is_empty() or not gearRewards.is_empty()
	(ui("_imgHeaderRefund") as Control).visible = hasReward
	(ui("_layoutRefundRewards") as Control).visible = hasReward
	if not hasReward:
		return
	var cells := []
	for r in gearRewards:
		var c := EndlessBossItemReward.create(2)
		c.setGearData(r)
		cells.append(c)
	for r in normalRewards:
		var c := EndlessBossItemReward.create(2)
		c.setData(r)
		cells.append(c)
	EndlessBossUi.setGridCells(_gridViewRefundRewards, cells)
	EndlessBossUi.centerIn.call_deferred(_gridViewRefundRewards, ui("_layoutRefundRewards"))


## success: the evolved gear
func setSuccessData(data: EndlessBossGearData, pearlReceived: float) -> void:
	if not data:
		return
	var type := data.getType()
	var config = EndlessBossConfig.EBGear.getConfig(type)
	var rarity := data.getRarityType()
	var rarityConfig = EndlessBossConfig.EBRarity.getConfig(rarity)
	if config == null or rarityConfig == null:
		return
	_gearItem.setData(type, data)
	_gearItem.setGlowLightVisible(true)
	UIUtils.loadTexture(ui("_imgHeaderRarity"), "endless-boss-equip/stat/gear_header_rarity_%d.png" % rarity)
	var txtType: Label = ui("_txtType")
	txtType.text = Localization.text(config.txtName)
	Utility.setOutline(txtType, Color(rarityConfig.colorTxtType), 2)
	EndlessBossUi.setShadow(txtType, Color(rarityConfig.colorTxtType), Vector2(0, -2))
	var txtRarity: Label = ui("_txtRarity")
	txtRarity.text = Localization.text("txt_endless_boss_rarity_%d" % rarity)
	Utility.setTextColor(txtRarity, Color(rarityConfig.colorTxtRarity))
	_statItemMaxLevel.setData(EndlessBossConfig.EBStat.getMaxLevelConfig(), data.getMaxLevel())
	for s in _statItems:
		s.visible = false
	var maxBuffs := _inventory.getPreviewedGearMaxBuffs(type, rarity)
	for i in mini(maxBuffs.size(), _statItems.size()):
		_statItems[i].setData(EndlessBossConfig.EBStat.getConfig(maxBuffs[i].type), float(maxBuffs[i].value), 0, true)
		_statItems[i].visible = true
	setRewards(EndlessBossUtils.createPearlAsItemArray(pearlReceived))


## fail: the broken gears (they break 1 s later), the kept gear + pearl back
func setFailData(brokenGears: Array, keptGear: EndlessBossGearData, pearlReceived: float) -> void:
	for i in mini(brokenGears.size(), _gearItems.size()):
		_gearItems[i].setData(brokenGears[i].getType(), brokenGears[i])
		_gearItems[i].setImgBrokenVisible(true)
	setRewards(EndlessBossUtils.createPearlAsItemArray(pearlReceived), [keptGear] if keptGear else [])
