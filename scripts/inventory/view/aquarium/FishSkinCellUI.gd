## FishSkinCellUI — ported from src/game/inventory/view/aquarium/FishSkinCellUI.js (layout Res.FishSkinCellUI_CCS)
## One skin of the skin bar: board by state (normal / selected + tick / not owned + find-more "+" button), skin icon
## fitted in the board, exp bonus ("+20% EXP", inventory item val1), time left or "eternal" for the default skin,
## "new" tag. Tapping a normal skin selects it (delegate.onSelectSkin); FishSkinTabUI routes the taps of its
## ScrollList here (onChooseSkin). The node is the Cocos widget: size = board, board centred, origin top-left.
class_name FishSkinCellUI
extends BaseNode

const FT := RoomConstants.FishType
const ID := ItemConstants.ITEM_ID

## FishSkinCellUI.STATE
const STATE := {"NORMAL": 0, "SELECTED": 1, "UNAVAILABLE": 2}

var _imgFishRotation := 0.0
var _exp := 0.0
var _fishType := 0
var _skinId := 0
var _tip := ""
var _delegate = null
var _state := 0


func _init() -> void:
	super()
	_parseCCS()
	_initData()
	_initState()
	_initEvents()
	_loadDefault()
	_localize()


func _loadDefault() -> void:
	setStateUnavailable()


func _localize() -> void:
	Utility.reloadImageTexture(ui("_imgNew"), "new.png")


func _parseCCS() -> void:
	_initCCS()
	ui("_imgCheck").visible = false
	_setLocalZOrder(ui("_imgCheck"), 1)


func _initCCS() -> void:
	syncAllChild(Res.FishSkinCellUI_CCS)
	_imgFishRotation = (ui("_imgFish") as Control).rotation_degrees


func _initData() -> void:
	_exp = 0
	_fishType = 0
	_skinId = 0
	_tip = ""
	_delegate = null
	_state = 0


## width / height = board, the board in the middle
func _initState() -> void:
	var board: Control = ui("_imgBoard")
	size = board.size
	board.position = size * 0.5 - board.pivot_offset
	ui("_imgNew").visible = false
	_setLocalZOrder(ui("_imgNew"), 1)


## the board's touch: taps come from FishSkinTabUI's ScrollList (item_clicked -> onChooseSkin); "+" is a Button
func _initEvents() -> void:
	(ui("_btnPlus") as BaseButton).button_up.connect(hideTip)  # TOUCH_ENDED / TOUCH_CANCELED


## onChooseSkin: an owned skin that is not the selected one (TOUCH_BEGAN only takes NORMAL) -> delegate.onSelectSkin
func onChooseSkin() -> void:
	if _state != STATE.NORMAL:
		return
	if _delegate:
		_delegate.onSelectSkin(_fishType, _skinId)


## onBtnPlusTouched TOUCH_BEGAN: click sound + find more
func onTouchBeganEvent(sender: Control) -> void:
	super(sender)
	if sender == ui("_btnPlus"):
		findMore()


func showTip() -> void:
	var inv := InventoryLayer.getCurrent()
	if inv and _tip != "":
		inv.showTip(GameUtils.getWorldPosition(ui("_btnPlus")), _tip, 255)


func hideTip() -> void:
	var inv := InventoryLayer.getCurrent()
	if inv:
		inv.hideTip()


func findMore() -> void:
	var fromFeature := ItemsManager.getInstance().getItemFromFeature(_skinId)
	if fromFeature == ItemConstants.FROM_FEATURE.NONE:
		_tip = Localization.text("txt_item_from_event_hint")
		showTip()
	else:
		var findMoreFunc := ItemsManager.getFindMoreFunc(fromFeature, _skinId)
		var inv := InventoryLayer.getCurrent()
		if inv and findMoreFunc.is_valid():
			inv.hide_layer(findMoreFunc)


## node.setLocalZOrder(z): nothing when the z does not change (Cocos keeps the arrival order then); a negative z
## draws the node behind its parent (the not owned skin's picture under the board)
static func _setLocalZOrder(n: CanvasItem, z: int) -> void:
	n.show_behind_parent = z < 0
	if CCZOrder.getLocalZOrder(n) != z:
		CCZOrder.setLocalZOrder(n, z)


func setDelegate(delegate) -> void:
	_delegate = delegate


func updateInfo(fishType: int, id: int) -> void:
	# update data
	_fishType = fishType
	_skinId = id
	Utility.reloadImageTexture(ui("_imgFish"), ItemUtils.getItemImage(id))
	var itemConfig: Dictionary = LobbyModule.getInstance().getInventoryItem(id)  # DataLobbyModule.getInventoryItem
	var val1 := float(itemConfig.get("val1", 0)) if not itemConfig.is_empty() else 0.0
	(ui("_txtAttribute") as Label).text = ("+" + StrUtils._str(val1) + "% EXP") if val1 > 0 else ""
	adjust()


func adjust() -> void:
	var imgFish: Control = ui("_imgFish")
	var board: Control = ui("_imgBoard")
	# reset
	imgFish.scale = Vector2.ONE
	var targetSize := board.size * 0.9
	var currentSize := imgFish.size
	if currentSize.x > 0 and currentSize.y > 0:
		var s := minf(targetSize.x / currentSize.x, targetSize.y / currentSize.y)
		if s < 1:
			imgFish.scale = Vector2(s, s)
	# adjust y position
	match _fishType:
		FT.FISH_TIENCADO, FT.FISH_TIENCAHONG, FT.FISH_TIENCAHOCSINH:
			imgFish.scale = Vector2.ONE
		FT.FISH_TIENCAVANG:
			var s := 0.75 if InventoryUtils.checkItemIsFishSkinDefault(_skinId) else 0.85
			imgFish.scale = Vector2(s, s)
		FT.DRAGON, FT.MINI_JACKPOT:
			imgFish.scale = Vector2(1.2, 1.2)
		FT.JACKPOT:
			imgFish.scale = Vector2(0.85, 0.85)

	var config := ItemsManager.getInstance().getItemConfig(_skinId)
	var txtTime: Label = ui("_txtTime")
	if config and config.isSkinDefault():
		setStateNormal()
		txtTime.text = Localization.text("txt_eternal")
		Utility.setTextColor(txtTime, Color("#50220f"))
		Utility.reloadImageTexture(ui("_imgFrameTime"), "ui_frame_time_yellow.png")
	else:
		Utility.setTextColor(txtTime, Color("#103069"))
		Utility.reloadImageTexture(ui("_imgFrameTime"), "ui_frame_time_blue.png")

	match _skinId:
		ID.FISH_5_CADENLONG_SKIN_2, ID.FISH_5_CADENLONG_SKIN_3, ID.FISH_9_CATENLUA_SKIN_2, ID.FISH_9_CATENLUA_SKIN_3, \
				ID.FISH_10_CADUOI_SKIN_2, ID.FISH_10_CADUOI_SKIN_3:
			imgFish.rotation_degrees = -35
		_:
			imgFish.rotation_degrees = _imgFishRotation


func reset() -> void:
	setStateUnavailable()
	ui("_imgNew").visible = false


func getContentSize() -> Vector2:
	return (ui("_imgBoard") as Control).size


func setStateNormal() -> void:
	ui("_btnPlus").visible = false
	_setLocalZOrder(ui("_imgFrameTime"), 1)
	_setLocalZOrder(ui("_imgFish"), 0)
	ui("_imgFrameTime").visible = true
	_setLocalZOrder(ui("_txtAttribute"), 1)
	Utility.setTextColor(ui("_txtAttribute"), Color("#fce9b6"))
	_state = STATE.NORMAL
	Utility.reloadImageTexture(ui("_imgBoard"), "ui_board_skin.png")
	ui("_imgCheck").visible = false


func setStateSelected() -> void:
	ui("_btnPlus").visible = false
	_setLocalZOrder(ui("_imgFish"), 0)
	_setLocalZOrder(ui("_imgFrameTime"), 1)
	ui("_imgFrameTime").visible = true
	_setLocalZOrder(ui("_txtAttribute"), 1)
	Utility.setTextColor(ui("_txtAttribute"), Color("#50220f"))
	_state = STATE.SELECTED
	Utility.reloadImageTexture(ui("_imgBoard"), "ui_board_skin_selected.png")
	ui("_imgCheck").visible = true


func setStateUnavailable() -> void:
	ui("_btnPlus").visible = true
	_setLocalZOrder(ui("_imgFish"), -1)
	_setLocalZOrder(ui("_imgFrameTime"), 1)
	ui("_imgFrameTime").visible = false
	_setLocalZOrder(ui("_txtAttribute"), 1)
	Utility.setTextColor(ui("_txtAttribute"), Color("#fce9b6"))
	_state = STATE.UNAVAILABLE
	Utility.reloadImageTexture(ui("_imgBoard"), "ui_board_fish_available.png")
	ui("_imgCheck").visible = false


func setExpireTime(seconds: float) -> void:
	_exp = seconds
	if seconds > 0:
		(ui("_txtTime") as Label).text = InventoryUtils.second2Exp(seconds)


func isUnavailable() -> bool:
	return _state == STATE.UNAVAILABLE


func getId() -> int:
	return _skinId


func setNew(isNew: bool) -> void:
	ui("_imgNew").visible = isNew
