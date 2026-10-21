## GuildItemReward — ported from src/game/guild/view/guild-quest/GuildItemReward.js (GuildItemRewardBehavior +
## GuildItemReward1 / 2 / 3, layouts Ccs.GuildItemReward1..3): a reward item icon and its amount.
##   1: big icon above the amount (popups), 2: small icon + amount side by side (quest items),
##   3: icon + amount (contribute items).
## JS GuildItemRewardN.create() -> GuildItemReward.create(N). UIUtils.setContainer: the node takes the layout's size,
## pivot at the centre; tap = setPressedCallback(callback(self)).
class_name GuildItemReward
extends BaseNode

var _type := 1
var _data: ItemGiftData = null


static func create(type: int = 1) -> GuildItemReward:
	var w := GuildItemReward.new()
	w._type = type
	var layout := "GuildItemReward%d" % type
	w.syncAllChild([Ccs.GuildItemReward1, Ccs.GuildItemReward2, Ccs.GuildItemReward3][clampi(type, 1, 3) - 1])
	GuildQuestUi.applyTextures(w, layout)
	GuildQuestUi.setContainer(w, w.ui("_layoutRoot"))
	w.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return w


func setData(data: ItemGiftData) -> void:
	_data = data
	_updateUI()


func getData() -> ItemGiftData:
	return _data


func _updateUI() -> void:
	if _data == null:
		return
	var img := ui("_imgRewardIcon") as TextureRect
	var config := ItemsManager.getInstance().getItemConfig(_data.getID())
	if config:
		Utility.reloadImageTexture(img, config.getIcon())
	setTextReward(_data.getAmount())
	match _type:
		2:
			img.scale = Vector2.ONE
			EventUiUtils.fitMin(img, 42, 42)
			GuildQuestUi.alignCenterNodes([img, ui("_txtReward")], 15)
		3:
			img.scale = Vector2.ONE
			EventUiUtils.fitMin(img, 42, 42)


func setTextReward(amount: float) -> void:
	if hasUi("_txtReward"):
		(ui("_txtReward") as Label).text = GuildUtils.formatNumber(amount)


func setPressedCallback(callback: Callable) -> void:
	GameUtils.initPressableWidget(ui("_layoutRoot"), func(): callback.call(self))
