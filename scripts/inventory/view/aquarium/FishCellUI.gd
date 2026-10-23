## FishCellUI — ported from src/game/inventory/view/aquarium/FishCellUI.js (layout Res.FishCellUI_CCS)
## One fish type of the aquarium grid: board (normal / selected), fish icon (default or equipped skin, per-type scale /
## height / rotation), name, owned skins progress ("2/4", full bar at 100 %), "new" tag. Tapping the board selects
## the fish (delegate.onSelectedFish); FishSkinTabUI routes the taps of its ScrollList here (_onWidgetTouched).
## The node is the Cocos widget: size = board + 15 px wide, board centred, origin top-left.
class_name FishCellUI
extends BaseNode

const FT := RoomConstants.FishType
const ID := ItemConstants.ITEM_ID

var _imgFishRotation := 0.0
var _totalSkin := 1
var _fishType := -1
var _skinId := -1
var _currentSkinCount := 1
var _delegate = null


func _init() -> void:
	super()
	syncAllChild(Res.FishCellUI_CCS)
	_imgFishRotation = (ui("_imgFish") as Control).rotation_degrees
	_initData()
	_initState()
	_initEvents()
	_loadDefault()
	_localize()


func reset() -> void:
	setStateNone()
	ui("_imgNew").visible = false


func _loadDefault() -> void:
	setStateNone()


func _localize() -> void:
	Utility.reloadImageTexture(ui("_imgNew"), "new.png")
	var txtProgress: Label = ui("_txtProgress")
	if GC.MARKET == LangsConfig.CONFIG[LangsConfig.MM]:  # gc.ismm()
		txtProgress.position.y += 5  # y -= 5 (Cocos y up)
		Utility._settings(txtProgress).font = Utility.getNumberFont()
	elif GC.MARKET == LangsConfig.CONFIG[LangsConfig.TH]:  # gc.isth()
		Utility._settings(txtProgress).font = Utility.getNumberFont()


func _initData() -> void:
	_totalSkin = 1
	_fishType = -1
	_skinId = -1
	_currentSkinCount = 1
	_delegate = null


## width = board + 15, height = board; the board in the middle
func _initState() -> void:
	var board: Control = ui("_imgBoard")
	size = Vector2(board.size.x + 15, board.size.y)
	board.position = size * 0.5 - board.pivot_offset
	ui("_imgNew").visible = false


## the board's touch: taps come from FishSkinTabUI's ScrollList (item_clicked), see _onWidgetTouched
func _initEvents() -> void:
	pass


## TOUCH_ENDED on the board
func _onWidgetTouched() -> void:
	if _delegate:
		_delegate.onSelectedFish(_fishType)


func setDelegate(delegate) -> void:
	_delegate = delegate


func setStateNone() -> void:
	Utility.reloadImageTexture(ui("_imgBoard"), "ui_board_fish.png")
	adjust()


func setStateSelected() -> void:
	Utility.reloadImageTexture(ui("_imgBoard"), "ui_board_fish_selected.png")
	adjust()


func setFishType(fishType: int) -> void:
	_fishType = fishType
	var txtFishName: Label = ui("_txtFishName")
	if fishType < 0:
		txtFishName.text = Localization.text("txt_background_freemode")
	else:
		txtFishName.text = Localization.text("fish_name_%d" % fishType)
	_totalSkin = InventoryManager.getInstance().getFishSkinsWithType(fishType).size()
	setDefaultIcon()
	setDisplayProgressSkin()
	TextUtils.fitTextWidth(txtFishName, (ui("_imgBoard") as Control).size.x * 0.9)  # meow.cc.fixTextWidth


func setDefaultIcon() -> void:
	var defaultSkinId := InventoryManager.getInstance().getSkinDefaultWithType(_fishType)
	Utility.reloadImageTexture(ui("_imgFish"), ItemUtils.getItemImage(defaultSkinId))
	adjust()


func setUsingSkin(skinId: int) -> void:
	var imgFish: Control = ui("_imgFish")
	Utility.reloadImageTexture(imgFish, ItemUtils.getItemImage(skinId))
	_skinId = skinId
	match _skinId:
		ID.FISH_5_CADENLONG_SKIN_2, ID.FISH_5_CADENLONG_SKIN_3, ID.FISH_9_CATENLUA_SKIN_2, ID.FISH_9_CATENLUA_SKIN_3, \
				ID.FISH_10_CADUOI_SKIN_2, ID.FISH_10_CADUOI_SKIN_3, ID.FISH_4_CACHIM_SKIN_0, ID.FISH_6_CAXANHDAI_SKIN_0, \
				ID.FISH_7_RUA_SKIN_0, ID.FISH_8_SAOBIEN_SKIN_0:
			imgFish.rotation_degrees = 0
		_:
			imgFish.rotation_degrees = _imgFishRotation
	adjust()


func setAmountSkinAvailable(amount: int) -> void:
	_currentSkinCount = amount
	setDisplayProgressSkin()


func setDisplayProgressSkin() -> void:
	# GameUtils.formatPercent(count * 100 / total): NaN -> 0, Infinity -> 100
	var percent := 0.0
	if _totalSkin > 0:
		percent = clampf(_currentSkinCount * 100.0 / _totalSkin, 0, 100)
	elif _currentSkinCount > 0:
		percent = 100.0
	var progressBar: Range = ui("_progressBar")
	if percent == 100:
		progressBar.visible = false
		ui("_imgProgressFull").visible = true
	else:
		progressBar.value = percent
		progressBar.visible = true
		ui("_imgProgressFull").visible = false
	(ui("_txtProgress") as Label).text = "%d/%d" % [_currentSkinCount, _totalSkin]


func setNew(isNew: bool) -> void:
	ui("_imgNew").visible = isNew


## the fish's Cocos y in the board (y up): its centre at board height * k
func _setFishY(k: float) -> void:
	var imgFish: Control = ui("_imgFish")
	var board: Control = ui("_imgBoard")
	imgFish.position.y = board.size.y * (1.0 - k) - imgFish.pivot_offset.y


func adjust() -> void:
	var imgFish: Control = ui("_imgFish")
	match _fishType:
		FT.BACKGROUND:
			imgFish.rotation_degrees = 0
			_setFishY(0.52)
		FT.FISH_CABACHTUOC, FT.FISH_CADENLONG, FT.FISH_CAXANHDAI, FT.FISH_CACHIM:
			imgFish.scale = Vector2(0.8, 0.8)
			_setFishY(0.52)
		FT.FISH_RUA, FT.FISH_STARFISH:
			_setFishY(0.53)
		FT.FISH_CADUOI:
			pass
		FT.FISH_TIENCADO, FT.FISH_TIENCAHONG, FT.FISH_TIENCAHOCSINH:
			imgFish.rotation_degrees = 0
			_setFishY(0.5)
		FT.FISH_TIENCAVANG:
			imgFish.rotation_degrees = 0
			_setFishY(0.5)
		FT.FISH_CADENPIN, FT.FISH_GA, FT.FISH_FOX:
			imgFish.rotation_degrees = 0
			_setFishY(0.52)
		FT.FISH_COC, FT.FISH_CATHANTAI:
			imgFish.scale = Vector2(1.15, 1.15)
			imgFish.rotation_degrees = 0
			_setFishY(0.52)
		FT.DRAGON:
			imgFish.scale = Vector2(1.3, 1.3)
			imgFish.rotation_degrees = 0
			_setFishY(0.52)
		FT.JACKPOT:
			imgFish.scale = Vector2(0.9, 0.9)
			imgFish.rotation_degrees = 0
			_setFishY(0.515)
		FT.MINI_JACKPOT:
			imgFish.scale = Vector2(1.25, 1.25)
			imgFish.rotation_degrees = 0
			_setFishY(0.53)


func getContentSize() -> Vector2:
	return (ui("_imgBoard") as Control).size


func getFishType() -> int:
	return _fishType


func isBackground() -> bool:
	return _fishType < 0
