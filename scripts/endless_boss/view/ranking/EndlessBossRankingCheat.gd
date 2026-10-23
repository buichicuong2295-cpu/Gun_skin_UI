## EndlessBossRankingCheat — ported from src/game/endless-boss/view/ranking/EndlessBossRankingCheat.js
## Dev-server tool of the boss ranking (EndlessBossRankingPopup btnTool, non-live only): "ENDLESSBOSSRANKADD;<n>;<type>"
## adds bots, "ENDLESSBOSSRANKEND;<n>;<type>" ends the current ranking table (type = the ranking tab shown), both as a
## naming request (LobbyModule.sendNamingRequest = CheatHandler.sendCheat).
## (The JS binds _layoutSendEnd twice, addClickEventListener + initPressableWidget, so one tap sends the end command
## twice; the port sends it once.)
class_name EndlessBossRankingCheat
extends PopupBehavior

var _editBoxCmd: LineEdit = null
var _editBoxAddCmd: LineEdit = null


static func create() -> EndlessBossRankingCheat:
	var p := EndlessBossRankingCheat.new()
	p.syncAllChild(Ccs.EndlessBossRankingCheat)
	p._initPopup()
	p._initEvents()
	p._initCmd()
	return p


func _initCmd() -> void:
	_editBoxCmd = CheatMenuUtils.addEditbox(ui("_layoutBoxEnd"), ui("_txtEnd"), "Ex. 10")
	_editBoxAddCmd = CheatMenuUtils.addEditbox(ui("_layoutBoxAdd"), ui("_txtAdd"), "Ex. 100")


func _initEvents() -> void:
	GameUtils.initPressableWidget(ui("_layoutSendAdd"), _onAdd)
	GameUtils.initPressableWidget(ui("_layoutSendEnd"), _onEnd)


func _onAdd() -> void:
	var currentType := EndlessBossManager.getInstance().getCurrentRankingType()
	var cmd := _editBoxAddCmd.text
	CheatModule.getInstance().getHandler().sendCheat("ENDLESSBOSSRANKADD;" + (cmd if cmd != "" else "100") + ";" + str(currentType))


func _onEnd() -> void:
	var currentType := EndlessBossManager.getInstance().getCurrentRankingType()
	var cmd := _editBoxCmd.text
	CheatModule.getInstance().getHandler().sendCheat("ENDLESSBOSSRANKEND;" + (cmd if cmd != "" else "10") + ";" + str(currentType))
	_close()
