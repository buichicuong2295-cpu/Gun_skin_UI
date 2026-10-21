## GuildQuestFailedPopup — ported from src/game/guild/view/guild-quest/GuildQuestFailedPopup.js
## (layout Ccs.GuildQuestFailedPopup): "quest failed, time is out"; "touch to close" blinks once shown.
class_name GuildQuestFailedPopup
extends PopupBehavior


static func create() -> GuildQuestFailedPopup:
	return GuildQuestFailedPopup.new()


static func showLayer() -> GuildQuestFailedPopup:
	var popup := GuildQuestFailedPopup.create()
	PopupManager.showLayer(popup)
	return popup


func _init() -> void:
	super()
	syncAllChild(Ccs.GuildQuestFailedPopup)
	GuildQuestUi.applyTextures(self, "GuildQuestFailedPopup")
	_initPopup()


func ovr_rootNode() -> Control:
	return ui("_layoutPopup")


func _onShowDone() -> void:
	super()
	ActionUtils.fadeIdle(ui("_txtTouchToClose"))
