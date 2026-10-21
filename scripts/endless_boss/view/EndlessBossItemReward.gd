## EndlessBossItemReward — ported from src/game/endless-boss/view/EndlessBossItemReward.js
## (EndlessBossItemRewardBehavior + EndlessBossItemReward1 / EndlessBossItemReward2 as `variant`) A reward cell:
## item icon + amount; variant 2 can show a gear cell instead.
class_name EndlessBossItemReward
extends BaseNode

var _variant := 1
var _data: ItemGiftData = null
var _gearItem: EndlessBossGearItem = null


static func create(variant: int) -> EndlessBossItemReward:
	var r := EndlessBossItemReward.new()
	r._variant = variant
	r.syncAllChild(Ccs.EndlessBossItemReward1 if variant == 1 else Ccs.EndlessBossItemReward2)
	EndlessBossUi.preferOwnNodes(r)
	EndlessBossUi.setContainer(r, r.ui("_layoutRoot"))
	if variant == 2:
		r._gearItem = EndlessBossGearItem.adoptFrom(r.ui("_gearItem"))
	return r


func setData(data: ItemGiftData) -> void:
	_data = data
	_updateUI()
	if _variant == 2:
		(ui("_layoutNormal") as Control).visible = true
		_gearItem.visible = false


func getData() -> ItemGiftData: return _data
func getID() -> int: return _data.getID()


func _updateUI() -> void:
	if not _data:
		return
	var config := ItemsManager.getInstance().getItemConfig(_data.getID())
	if not config:
		return
	UIUtils.loadTexture(ui("_imgRewardIcon"), config.getIcon())
	setTextReward(_data.getAmount())


func setTextReward(amount: float) -> void:
	if hasUi("_txtReward"):
		(ui("_txtReward") as Label).text = MeowUtils.formatNumber(amount, 4)


func setPressedCallback(callback: Callable) -> void:
	GameUtils.initPressableWidget(ui("_layoutRoot"), func(): callback.call(self))


## variant 2: a gear instead of the item
func setGearData(gearData: EndlessBossGearData) -> void:
	if not gearData or _variant != 2:
		return
	_gearItem.setData(gearData.getType(), gearData)
	_gearItem.visible = true
	(ui("_layoutNormal") as Control).visible = false
