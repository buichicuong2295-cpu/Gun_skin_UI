## StreakNotifyItemWidget — ported from src/game/streak/ui/StreakNotifyItemWidget.js (layout Ccs.StreakNotifyItemWidget)
## The streak quest completed notification (NotificationLayer.notifyStreakComplete): the fire icon with the current
## streak and "txt_streak_complete_notify" with the quest description. UIUtils.setContainer(this, _layoutRoot): the
## node takes the layout's size (445 x 115) and its origin is the top-left (the layout fills it).
class_name StreakNotifyItemWidget
extends BaseNode


static func create() -> StreakNotifyItemWidget:
	return StreakNotifyItemWidget.new()


func _init() -> void:
	super()
	syncAllChild(Ccs.StreakNotifyItemWidget)
	name = "StreakNotifyItemWidget"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var root: Control = ui("_layoutRoot")
	# the layout centres _layoutRoot on the (0 x 0) root's bottom-left: put it at this node's top-left
	var sz := root.size
	root.set_anchors_preset(Control.PRESET_TOP_LEFT)
	root.position = Vector2.ZERO
	root.size = sz
	size = sz
	custom_minimum_size = sz


## setInfo(questInfo: StreakData.QuestInfo, currentStreak)
func setInfo(questInfo, currentStreak: int) -> void:
	var questDesc := Localization.text("txt_streak_quest_%d" % questInfo.getQuestAction()) \
		.replace("{num}", str(questInfo.getTargetValue()))
	(ui("_txtComplete") as Label).text = Localization.text("txt_streak_complete_notify").replace("{quest}", questDesc)
	(ui("_txtStreakValue") as Label).text = str(currentStreak)


## _txtComplete is stretched by anchors (85 % of the height), which only apply in the tree: fit its font again there
## (setInfo runs before the widget is added, when the label is one line tall)
func _ready() -> void:
	var l := ui("_txtComplete") as Label
	l.text = l.text


func getContentSize() -> Vector2:
	return size
