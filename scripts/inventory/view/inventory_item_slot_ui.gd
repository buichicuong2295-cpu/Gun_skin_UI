## InventoryItemSlotUI — ported from InventoryItemSlotUI in src/game/inventory/view/InventoryEquipableTabUI.js
## Drives one `_xxxSlot` instance (Ccs.InventoryItemSlotUI) of the fitting room: equipped item icon + frame by item
## type (InventoryItemUI.Config frame), or the empty icon; tap = unequip (callback).
## The slots are nested instances with identical child names, so their children are reached through the instance.
class_name InventoryItemSlotUI
extends RefCounted

const SLOT_GEM_00 := 0
const SLOT_GEM_01 := 1
const SLOT_GEM_02 := 2

var _root: Control = null
var _imgSlot: Control = null
var _imgFrame: TextureRect = null
var _imgIcon: TextureRect = null
var _txtSkinName: Control = null
var _iconEmptyFile := ""
var _isEmpty := true
var _id := -1


func _init(root: Control) -> void:
	_root = root
	_imgSlot = root.get_node("_imgSlot")
	_imgFrame = _imgSlot.get_node("_imgFrame")
	_imgIcon = _imgSlot.get_node("_imgIcon")
	_txtSkinName = _imgSlot.get_node("_txtSkinName")


func setIconEmpty() -> void:
	_isEmpty = true
	_imgIcon.scale = Vector2.ONE
	_imgFrame.visible = false
	if _iconEmptyFile != "":
		Utility.reloadImageTexture(_imgIcon, _iconEmptyFile)


## setIcon(icon, id): "" = empty
func setIcon(icon: String, id: int = -1, displayName := "") -> void:
	_id = id
	if icon != "":
		_isEmpty = false
		_imgFrame.visible = true
		InventoryItemUI._setText(_txtSkinName, QuestUtils.getItemName(id) if displayName.is_empty() else displayName)
		InventoryItemUI._fitWidth(_txtSkinName, _imgSlot.size.x)
		Utility.reloadImageTexture(_imgIcon, icon)
		_adjustIconScale()
	else:
		setIconEmpty()
		InventoryItemUI._setText(_txtSkinName, "")
	if id >= 0:
		var c := InventoryUtils.getButtonType(ItemsManager.getInstance().getItemConfig(id))
		Utility.reloadImageTexture(_imgFrame, c["frame"])


func setIconEmptyFile(icon: String) -> void:
	_iconEmptyFile = icon


func setTouchedCallback(callback: Callable) -> void:
	_imgSlot.mouse_filter = Control.MOUSE_FILTER_STOP
	_imgSlot.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
			if e.pressed:
				Sound.playSoundEffect(SoundEffects.button_click)
			else:
				callback.call())


func _adjustIconScale() -> void:
	if _imgIcon.size.x > 0 and _imgIcon.size.y > 0:
		_imgIcon.scale = Vector2.ONE * minf(_imgSlot.size.x * 0.9 / _imgIcon.size.x, _imgSlot.size.y * 0.9 / _imgIcon.size.y)


func isEmpty() -> bool:
	return _isEmpty


func getId() -> int:
	return _id


func setSkinNameVisible(b: bool) -> void:
	_txtSkinName.visible = b
