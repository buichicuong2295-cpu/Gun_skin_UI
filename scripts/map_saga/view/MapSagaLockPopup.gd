## MapSagaLockPopup — ported from src/game/map-saga/view/MapSagaUnlockPopup.js (MapSagaLockPopup extends MapSagaUnlockPopup)
## "Map is locked" notice; the button opens the map saga main popup.
class_name MapSagaLockPopup
extends MapSagaUnlockPopup


func _localize() -> void:
	(ui("_txtPlay") as Label).text = Localization.text("txt_goto")
	Utility.reloadImageTexture(ui("_imgTitle"), "title_map_saga.png")
	Utility.reloadImageTexture(ui("_imgRibbon"), "map_saga_frame_title.png")


func setMapInfo(mapId: int) -> void:
	_mapId = mapId
	Utility.reloadImageTexture(ui("_imgIconMap"), MapSagaUtils.getMapIcon(mapId))
	var s := "<font outline=#000000,2 size=24 color=#ffffff>" + Localization.text("txt_map_saga_lock") + "</font>"
	s = s.replace("{1}", "<font outline=#562F1F,2 size=26 color=#FCCE00> " + "\n" + MapSagaUtils.getMapName(mapId) + "</font>")
	var desc: Control = ui("_txtDescription")
	(desc as HtmlText).setString(s)
	UIUtils.setCocosY(desc, UIUtils.getCocosY(desc) + 20)


func _onHideDone() -> void:
	_isHiding = false
	if not _isKeepOnHide:
		queue_free()
	else:
		visible = false


func _onBtnPlayClicked() -> void:
	hideRelativePopups()
	MapSagaModule.getInstance().showMainPopup()
	hide_popup()


func hideRelativePopups() -> void:
	var parent := PopupManager.getParentForPopup()
	var popupInfo = parent.get_node_or_null("popup_fish_info") if parent else null
	if popupInfo:
		popupInfo.hide_popup()
