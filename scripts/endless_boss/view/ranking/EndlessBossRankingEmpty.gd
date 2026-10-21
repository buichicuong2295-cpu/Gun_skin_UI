## EndlessBossRankingEmpty — ported from src/game/endless-boss/view/ranking/EndlessBossRankingEmpty.js
## No ranking yet: the boss and the island spines, the play button with its energy cost (back home + play).
class_name EndlessBossRankingEmpty
extends PopupBehavior

var _txtBtnPlayCost = null


static func adoptFrom(placeholder: Control) -> EndlessBossRankingEmpty:
	var e := EndlessBossRankingEmpty.new()
	EventUiUtils.adopt(e, placeholder)
	e._initEmpty()
	return e


## an adopted part of the ranking layout: not stretched to the screen (PopupBehavior._ready), no black layer
func _ready() -> void:
	pass


func _initEmpty() -> void:
	removeEventListeners()
	_addSpine.call_deferred()
	GameUtils.initPressableWidget(ui("_imgBtnPlay"), _onBtnPlay)
	var btn: Control = ui("_imgBtnPlay")
	btn.visible = false
	var data := EndlessBossManager.getInstance().getData()
	if data and data.getInventory():
		btn.visible = true
		_initCost.call_deferred(data.getInventory().getEnergyData().getEnergyCostToPlay())


## the cost text with the energy icon: the label has its place once in the tree
func _initCost(energyCost: float) -> void:
	var lbl: Label = ui("_txtBtnPlayCost")
	lbl.text = MeowUtils.formatNumber(energyCost, 13)
	var t := EndlessBossUi.textWithIconFromLabel(lbl, EndlessBossUtils.getEnergyImgPath())
	EndlessBossUi.fitIconHeight(t)
	_txtBtnPlayCost = t
	t.visible = not EndlessBossManager.getInstance().isPlayInProgress()


func _close() -> void:
	pass


func _onBtnPlay() -> void:
	var mgr := EndlessBossManager.getInstance()
	mgr.getLayer().gotoHomeTab()
	mgr.play()


func show_popup() -> void:
	super()
	if _txtBtnPlayCost:
		_txtBtnPlayCost.visible = not EndlessBossManager.getInstance().isPlayInProgress()


func _onShowDone() -> void:
	pass


## the boss and the island in the middle, 130 / 140 px down, scale 0.25
func _addSpine() -> void:
	var c := size * 0.5
	var boss := EventSpine.create(Res.spine_endless_boss_lobby_boss_octopus, "idle", true)
	add_child(boss)
	boss.position = c + Vector2(0, 130)
	boss.scale = Vector2.ONE * 0.25
	var land := EventSpine.create(Res.spine_endless_boss_lobby_land, "idle", true)
	add_child(land)
	land.position = c + Vector2(0, 140)
	land.scale = Vector2.ONE * 0.25
