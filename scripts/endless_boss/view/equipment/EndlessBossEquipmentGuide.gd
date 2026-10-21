## EndlessBossEquipmentGuide — ported from src/game/endless-boss/view/equipment/EndlessBossEquipmentGuide.js
## The equipment "how to" popup: the title drops in, then step 1, step 2 and OK pop in one after the other.
class_name EndlessBossEquipmentGuide
extends PopupBehavior

var _guideNodes: Array = []


static func showPopup() -> EndlessBossEquipmentGuide:
	var p := EndlessBossEquipmentGuide.new()
	p.syncAllChild(Ccs.EndlessBossEquipmentGuide)
	p._initPopup()
	GameUtils.initPressableWidget(p.ui("_imgBtnOk"), p._onBtnCloseClicked)
	p._guideNodes = [p.ui("_nodeStep1"), p.ui("_nodeStep2"), p.ui("_imgBtnOkBgr")]
	for n in p._guideNodes:
		n.visible = false
	PopupManager.showLayer(p, "EndlessBossEquipmentGuide")
	return p


func showNodes() -> void:
	var time := 0.0
	for n in _guideNodes:
		n.visible = true
		EndlessBossUi.popIn(n, 0.3, Callable(), time)
		time += 0.5


## the title drops from above the screen to 90 % of its height (back out), then the steps
func playShowAnimation(callback: Callable) -> void:
	var title: Control = ui("_imgTitleBG")
	var h := size.y if size.y > 0 else get_viewport_rect().size.y
	EventUiUtils.setPos(title, Vector2(size.x * 0.5, h * 1.05))
	var to := UIUtils.cocosToLocal(title.get_parent(), Vector2(size.x * 0.5, h * 0.9)) - title.pivot_offset
	var t := title.create_tween()
	t.tween_property(title, "position", to, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_callback(func():
		if callback.is_valid():
			callback.call()
		showNodes())
