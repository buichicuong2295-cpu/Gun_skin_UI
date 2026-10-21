## EndlessBossExitButton — ported from src/game/endless-boss/view/main/EndlessBossExitButton.js
## "Bắn cá" back to the lobby; the tip "back here" shown 7 s after the tutorial.
class_name EndlessBossExitButton
extends BaseNode

const TIPS_TIME := 7.0


static func adoptFrom(placeholder: Control) -> EndlessBossExitButton:
	var b := EndlessBossExitButton.new()
	EventUiUtils.adopt(b, placeholder)
	GameUtils.initPressableWidget(b.ui("_layoutRoot"), b._onPressed)
	(b.ui("_txtName") as Label).text = Localization.text("TXT_SHOOT_FISH")
	(b.ui("_txtTips") as Label).text = Localization.text("txt_endless_boss_back")
	b.hideTips()
	return b


func _onPressed() -> void:
	ScreenMgr.viewScreenById(ScreenMgr.SCREEN_ID.LOBBY)


func showTips() -> void:
	(ui("_nodeTips") as Control).visible = true
	playAction("show")
	get_tree().create_timer(TIPS_TIME).timeout.connect(func():
		if is_instance_valid(self):
			hideTips())


func hideTips() -> void:
	(ui("_nodeTips") as Control).visible = false
