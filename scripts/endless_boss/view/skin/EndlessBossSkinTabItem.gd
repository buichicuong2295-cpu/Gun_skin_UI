## EndlessBossSkinTabItem — ported from src/game/endless-boss/view/skin/EndlessBossSkinTabItem.js
## An inventory cell of the skin tab: the boss mode stats of the skin (frame by item type), the equipped state from the
## boss mode skin set, tap = pressed callback (owned only), find more = the shop skin pack or a hint.
## TODO(GĐ3): ItemsManager.getItemFromFeature (the inventory find-more targets stand in)
class_name EndlessBossSkinTabItem
extends InventoryItemUI

## InventoryItemUI.Config.Type.*.frameEndlessBoss (by InventoryUtils.BUTTON_TYPE key)
const FRAME_ENDLESS_BOSS := {
	"Normal": "endless-boss-skin/frame_stat_xanhduong.png",
	"BonusGold": "endless-boss-skin/frame_stat_xanhduong.png",
	"TimeExp": "endless-boss-skin/frame_stat_xanhduong.png",
	"TimeItemBuff": "endless-boss-skin/frame_stat_xanhla.png",
	"Eternal": "endless-boss-skin/frame_stat_vang.png",
	"Secret": "endless-boss-skin/frame_stat_tim.png",
}

var _manager: EndlessBossManager = null
var _inventory: EndlessBossInventoryData = null
var _shop: EndlessBossShopData = null
var _data: ItemData = null
var _skinTab = null
var _gridViewEndlessBossStats: GridView = null
var _pressedCallback: Callable = Callable()


func _init() -> void:
	super()
	_manager = EndlessBossManager.getInstance()
	_inventory = _manager.getData().getInventory()
	_shop = _manager.getData().getShop()
	var layout: Control = ui("_layoutEndlessBossStats")
	layout.visible = true
	_gridViewEndlessBossStats = GridView.create(1)
	_gridViewEndlessBossStats.setMargin(5)
	layout.add_child(_gridViewEndlessBossStats)


func setSkinTab(skinTab) -> void: _skinTab = skinTab


func setInfo(info: ItemData, idx: int = 0, delegate = null) -> void:
	super(info, idx, delegate)
	_data = info
	_updateEndlessBossStats()
	updateEquippedState()


func getData() -> ItemData: return _data


## _useTxtATT: false — no attribute line ("+1% vàng" under the name): the boss mode stats take its place
func setAttDescription(_att: String) -> void:
	(ui("_txtATT") as Control).visible = false


func updateEquippedState() -> void:
	var isSelected := _inventory.isSelectedSkin(getId())
	select(isSelected)
	if isSelected:
		setEquipped()
	else:
		setUnEquipped()


func showTip() -> void:
	if is_instance_valid(_skinTab):
		_skinTab.showTip(GameUtils.getWorldPosition(ui("_btnItem")), _tip)


func hideTip() -> void:
	if is_instance_valid(_skinTab):
		_skinTab.hideTip()


func findMore() -> void:
	if _shop.hasSkinID(getId()):
		_manager.getLayer().gotoShopSkinTab(getId())
	elif not InventoryLayer.getFindMoreFunc(_id).is_valid():
		setTip(Localization.text("txt_item_from_event_hint"))
		showTip()
	else:
		setTip(Localization.text("txt_get_from_features"))
		showTip()


func onClicked() -> void:
	if _exp > 0 and _pressedCallback.is_valid():
		_pressedCallback.call(self)


func _updateEndlessBossStats() -> void:
	var id := getId()
	var itemConfig := ItemsManager.getInstance().getItemConfig(id)
	if not itemConfig:
		return
	(ui("_txtAttrEndlessBoss") as Control).visible = false
	var skinStat = _inventory.getSkinStatByItemID(id)
	var frame := ""
	for k in InventoryUtils.BUTTON_TYPE:
		if InventoryUtils.BUTTON_TYPE[k] == _buttonConfig:
			frame = FRAME_ENDLESS_BOSS.get(k, "")
	var cells := []
	if skinStat:
		for buff in skinStat.buffs:
			var cell := EndlessBossStatItem.create(5)
			cell.setData(EndlessBossConfig.EBStat.getConfig(buff.type), float(buff.value), 0, true)
			if frame != "":
				cell.setImgBgr(frame)
			cells.append(cell)
	EndlessBossUi.setGridCells(_gridViewEndlessBossStats, cells)
	_alignStatsTop.call_deferred()


## anchor (0.5, 1) at the normalized (0.5, 1) of the stats layout
func _alignStatsTop() -> void:
	var host: Control = ui("_layoutEndlessBossStats")
	_gridViewEndlessBossStats.position = Vector2((host.size.x - _gridViewEndlessBossStats.size.x) * 0.5, 0)


func setPressedCallback(callback: Callable) -> void: _pressedCallback = callback
