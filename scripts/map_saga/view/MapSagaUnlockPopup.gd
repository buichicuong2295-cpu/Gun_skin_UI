## MapSagaUnlockPopup — ported from src/game/map-saga/view/MapSagaUnlockPopup.js (layout Ccs.MapSagaCongratPopup)
## "Map unlocked" congratulation; Play joins the map. After it hides, the next unlocked map (if any) shows its popup.
## The layout holds two overlapping copies (_imgPopup, _imgPopup_0); like the generated _ccs code the second one
## wins every name (BaseNode keeps the last node per name).
class_name MapSagaUnlockPopup
extends PopupBehavior

var _mapId: int = RoomConstants.ROOM_TYPE.NONE


static func create() -> MapSagaUnlockPopup:
	return MapSagaUnlockPopup.new()


func _init() -> void:
	super()
	syncAllChild(Ccs.MapSagaCongratPopup)
	_initPopup()
	_initState()
	_localize()


func _localize() -> void:
	(ui("_txtPlay") as Label).text = Localization.text("LOGIN_PLAY_NOW")
	Utility.reloadImageTexture(ui("_imgTitle"), "ChucMung_5.png")


func _initState() -> void:
	for n in ["_imgPopup", "_imgPopup_0"]:
		if hasUi(n):
			(ui(n) as Control).mouse_filter = Control.MOUSE_FILTER_STOP  # enableTouched(_imgPopup, true, true)


func onTouchEndEvent(sender: Control) -> void:
	if sender == ui("_btnPlay"):
		_onBtnPlayClicked()


func _onBtnPlayClicked() -> void:
	var mapData := MapSagaModule.getInstance().getMapData(_mapId)
	if mapData:
		mapData.checkAndSendJoinRoomRequest()
	hide_popup()


func setInfo(mapId: int) -> void:
	_mapId = mapId
	Utility.reloadImageTexture(ui("_imgIconMap"), MapSagaUtils.getMapIcon(mapId))
	var s := "<font outline=#000000,2 size=24 color=#ffffff>" + Localization.text("txt_map_saga_unlock") + "</font>"
	s = s.replace("{1}", "<font outline=#562F1F,2 size=26 color=#FCCE00> " + MapSagaUtils.getMapName(mapId) + "</font>")
	(ui("_txtDescription") as HtmlText).setString(s)


func _onHideDone() -> void:
	super()
	MapSagaModule.getInstance().checkAndShowPopupUnlock()
