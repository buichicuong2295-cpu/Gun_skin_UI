## GuildLevelProgressWidget — ported from src/game/guild/view/guild-info/GuildLevelProgressWidget.js (layout
## scenes/ccs/game/guild/info/GuildLevelProgressWidget.tscn; Ccs.GuildLevelProgressWidget is the detail/ one of the
## same name): the guild exp bar "current/next" ("current (MAX)" at the top level). Zero-size node: its origin is
## the bar's centre. adoptFrom(placeholder) when a layout instances it.
class_name GuildLevelProgressWidget
extends BaseNode

const LAYOUT := "res://scenes/ccs/game/guild/info/GuildLevelProgressWidget.tscn"

var _barWidth := 0.0


static func create() -> GuildLevelProgressWidget:
	var w := GuildLevelProgressWidget.new()
	w.syncAllChild(LAYOUT)
	w._init_()
	return w


static func adoptFrom(placeholder: Control) -> GuildLevelProgressWidget:
	var w := GuildLevelProgressWidget.new()
	EventUiUtils.adopt(w, placeholder)
	w._init_()
	return w


func _init_() -> void:
	GuildInfoUi.applyTextures(self, "GuildLevelProgressWidget")
	var bar: Control = ui("_imgProgressBar")
	if bar:
		bar.anchor_right = bar.anchor_left
		_barWidth = (ui("_layoutLevelProgress") as Control).size.x - 4


## level: unused by the JS too; nextExp <= 0: max level
func setData(_level: int, currentExp: float, nextExp: float) -> void:
	var currentExpStr := GuildUtils.formatNumber(currentExp)
	var progressStr := ""
	var percent := 0.0
	if nextExp > 0:
		progressStr = currentExpStr + "/" + GuildUtils.formatNumber(nextExp)
		percent = currentExp / nextExp * 100
	else:
		progressStr = currentExpStr + " (MAX)"
		percent = 100
	percent = clampf(percent, 0, 100)
	var txt = ui("_txtProgressLevel")
	if txt is Label:
		(txt as Label).text = progressStr
	var bar: Control = ui("_imgProgressBar")
	if bar:
		bar.visible = percent > 0
		bar.size.x = _barWidth * percent / 100
