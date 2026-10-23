## NocIndexRankingCheat — ported from src/game/mini-game/menu/nocindex/view/ranking/NocIndexRankingCheat.js
## Dev-build tool of the NocIndex daily ranking (NocIndexRankingTab btnTool, non-live only), naming-request cheats
## (CHEAT_CONFIG.generalCheat): "NOCINDEXRANKADD;<score>" adds a bot (the popup stays open to add more),
## "+100 bot" sends it BULK_ADD_COUNT times with a ";<i>" suffix (the server ignores it, it keeps the requests distinct),
## "NOCINDEXRANKFINISH;<seconds>" settles the day's ranking (the server does not read the time yet) and closes.
## Inputs are sanitized to integers >= 0 (the server's Long.parseLong throws on junk). _txtSendAdd is not relabelled:
## the layout has 2 texts with that name, the member points at the +100 button's.
class_name NocIndexRankingCheat
extends PopupBehavior

const BULK_ADD_COUNT := 110

var _editAdd: LineEdit = null
var _editEnd: LineEdit = null


static func create() -> NocIndexRankingCheat:
	var p := NocIndexRankingCheat.new()
	p.syncAllChild(Ccs.NocIndexRankingCheat)
	p._initPopup()
	p._initView()
	p._initEvents()
	return p


func _initView() -> void:
	if hasUi("_layoutBoxAdd") and hasUi("_txtAdd"):
		_editAdd = CheatMenuUtils.addEditbox(ui("_layoutBoxAdd"), ui("_txtAdd"), "Ex. 100")
	if hasUi("_layoutBoxEnd") and hasUi("_txtEnd"):
		_editEnd = CheatMenuUtils.addEditbox(ui("_layoutBoxEnd"), ui("_txtEnd"), "Ex. 10")
	if hasUi("_txtSendEnd"):
		(ui("_txtSendEnd") as Label).text = "Kết thúc"


func _initEvents() -> void:
	if hasUi("_layoutSendAdd"):
		GameUtils.initPressableWidget(ui("_layoutSendAdd"), _onAdd)
	if hasUi("_layoutSendAdd100"):
		GameUtils.initPressableWidget(ui("_layoutSendAdd100"), _onAdd100)
	if hasUi("_layoutSendEnd"):
		GameUtils.initPressableWidget(ui("_layoutSendEnd"), _onEnd)


## an integer >= 0 from the box (parseInt), else the default
static func _intOr(box: LineEdit, def: int) -> int:
	var m := RegEx.create_from_string("^\\s*[-+]?\\d+").search(box.text if box else "")
	if m == null:
		return def
	var n := m.get_string().strip_edges().to_int()
	return def if n < 0 else n


func _send(cmd: String) -> void:
	CheatModule.getInstance().getHandler().sendCheat(cmd)


## stays open to add more bots
func _onAdd() -> void:
	_send("NOCINDEXRANKADD;%d" % _intOr(_editAdd, 100))


func _onAdd100() -> void:
	var score := _intOr(_editAdd, 100)
	for i in BULK_ADD_COUNT:
		_send("NOCINDEXRANKADD;%d;%d" % [score, i])


func _onEnd() -> void:
	_send("NOCINDEXRANKFINISH;%d" % _intOr(_editEnd, 10))
	_close()
