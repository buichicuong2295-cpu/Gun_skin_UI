## QuestIcon — ported from src/game/quest/view/QuestIcon.js (layout Ccs.QuestIcon)
## The daily quest icon (room feature column, lobby sub menu): tap = QuestModule.showQuestLayer(); the red dot
## follows QuestModuleData.hasRedDot() (CustomEvent.QUEST_UPDATE_REDDOT). Scale 0.85 as in the JS ctor.
## The node is a Control of the panel's size, scaled from its top-left (GuiRoomLayoutFeature centres it).
## QuestIcon.create(); setVisibleBg(false) hides the background.
class_name QuestIcon
extends BaseNode

var _panelContainer: Control
var _imgBg: Control
var _txtTime: Control
var _imgReddot: Control
var _imgIconQuest: Control


static func create() -> QuestIcon:
	return QuestIcon.new()


func _init() -> void:
	super()
	syncAllChild(Ccs.QuestIcon)
	name = "QuestIcon"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panelContainer = ui("_panelContainer")
	_imgBg = ui("_imgBg")
	_txtTime = ui("_txtTime")
	_imgReddot = ui("_imgReddot")
	_imgIconQuest = ui("_imgIconQuest")
	_initStates()
	_initEvents()


func _initStates() -> void:
	_panelContainer.mouse_filter = Control.MOUSE_FILTER_STOP
	# setContentSize(panel * panel scale), anchor 0.5: the Control keeps the panel's size
	size = size * _panelContainer.scale  # syncAllChild set the layout size (the panel fills it)
	custom_minimum_size = size
	scale = Vector2.ONE * 0.85


func _initEvents() -> void:
	_panelContainer.gui_input.connect(_onIconTouched)


func _onIconTouched(e: InputEvent) -> void:
	if not (e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT):
		return
	_panelContainer.pivot_offset = _panelContainer.size * 0.5
	if e.pressed:
		_panelContainer.scale = Vector2.ONE * 0.95
	else:
		_panelContainer.scale = Vector2.ONE
		if Rect2(Vector2.ZERO, _panelContainer.size).has_point(e.position):
			onIconClicked()


func onIconClicked() -> void:
	QuestModule.getInstance().showQuestLayer()


func _syncData() -> void:
	_updateReddot()


func _updateReddot() -> void:
	_imgReddot.visible = hasReddot()


func hasReddot() -> bool:
	return QuestModuleData.getInstance().hasRedDot()


func setVisibleBg(value: bool) -> void:
	_imgBg.visible = value


func _addListeners() -> void:
	EventBus.addListenerToNode(self, CustomEvent.QUEST_UPDATE_REDDOT, func(_v = null): _syncData())


## onEnter (EventBus drops the node's listeners when it exits the tree)
func _enter_tree() -> void:
	_addListeners()
	_syncData()
