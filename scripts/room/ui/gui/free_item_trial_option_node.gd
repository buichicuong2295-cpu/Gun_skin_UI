## FreeItemTrialOptionNode — ported from src/game/room/ui/gui/FreeItemTrialOptionNode.js (_ccs.FreeItemTrialOptionNode):
## one gun / item option of the trial choice popup (gun + super mode aura, "Súng N", the item and its trial minutes,
## the selected frame + check). Wraps the nested layout instance of the popup (see FreeItemTrialItemNode).
class_name FreeItemTrialOptionNode
extends RefCounted

var node: Control
var _root: Control
var _imgBackground: Control
var _imgGun: Control
var _imgGunAura: Control
var _txtGun: Label
var _imgCheck: Control
var _itemInfo: FreeItemTrialItemNode
var _pressedCallback := Callable()


static func create() -> FreeItemTrialOptionNode:
	var n := (load(Ccs.FreeItemTrialOptionNode) as PackedScene).instantiate() as Control
	n.name = "FreeItemTrialOptionNode"
	return fromNode(n)


static func fromNode(n: Control) -> FreeItemTrialOptionNode:
	var w := FreeItemTrialOptionNode.new()
	w.node = n
	w._root = FreeItemTrialUIUtils.find(n, "_root")
	w._imgBackground = FreeItemTrialUIUtils.find(n, "_imgBackground")
	w._imgGun = FreeItemTrialUIUtils.find(n, "_imgGun")
	w._imgGunAura = FreeItemTrialUIUtils.find(n, "_imgGunAura")
	w._txtGun = FreeItemTrialUIUtils.find(n, "_txtGun")
	w._imgCheck = FreeItemTrialUIUtils.find(n, "_imgCheck")
	w._itemInfo = FreeItemTrialItemNode.fromNode(FreeItemTrialUIUtils.find(n, "_itemInfo"))
	w.setSelected(false)
	GameUtils.initPressableWidget(w._root, w._onPressed)
	return w


## the option width (the _root layout: UIUtils.setContainer)
func getWidth() -> float:
	return _root.size.x if _root else 0.0


## setInfo(option, itemId): option = FreeItemTrialOption {gunPower, durationSeconds}
func setInfo(option: Dictionary, itemId: int) -> void:
	var gunPower := int(option.get("gunPower", 0))
	var room := RoomModule.getInstance()
	var gunInfo := room.gunPowerToGunInfo(gunPower)
	Utility.reloadImageTexture(_imgGun, RoomUtil.GUN_NAME + str(room.getGunIdImage(int(gunInfo["normalizeGunPower"]))) + ".png")
	var auraImage := RoomUtil.getGunAuraBySupermode(gunInfo["gunModeId"])
	_imgGunAura.visible = auraImage != ""
	if auraImage != "":
		Utility.reloadImageTexture(_imgGunAura, auraImage)
	_txtGun.text = Localization.text(FreeItemTrialUIUtils.TEXT_KEY.GUN_FORMAT) \
		.replace("@gunPower@", MeowUtils.formatNumber(gunPower, 4, true))
	_itemInfo.setItem(itemId)
	_itemInfo.setDurationSeconds(float(option.get("durationSeconds", 0)))


func setSelected(selected: bool) -> void:
	UIUtils.loadTexture(_imgBackground,
		"free_item_trial_option_selected.png" if selected else "free_item_trial_option_normal.png")
	_imgCheck.visible = selected


func setPressedCallback(callback: Callable) -> void:
	_pressedCallback = callback


func setInteractionEnabled(enabled: bool) -> void:
	_root.mouse_filter = Control.MOUSE_FILTER_STOP if enabled else Control.MOUSE_FILTER_IGNORE


## the flight start (Cocos world), kept before the ACTIVE response hides the popup
func getTrialEffectSource() -> Dictionary:
	return {"gunWorldPos": GameUtils.getWorldPosition(_imgGun)}


func _onPressed() -> void:
	if _pressedCallback.is_valid():
		_pressedCallback.call()
