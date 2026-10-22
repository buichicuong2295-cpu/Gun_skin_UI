## EndlessBossStatItem — ported from src/game/endless-boss/view/equipment/EndlessBossStatItem.js
## (EndlessBossStatItemBehavior + EndlessBossStatItem1..8 as `variant`) One stat line: icon, name, value
## (2 / 6: "value > next" in colours; 3 / 6: "up to" name; 5: centred icon + value on a background; 7: the width
## follows the content; 8: icon + value, the offer popup).
class_name EndlessBossStatItem
extends BaseNode

const LAYOUTS := {1: Ccs.EndlessBossStatItem1, 2: Ccs.EndlessBossStatItem2, 3: Ccs.EndlessBossStatItem3,
	4: Ccs.EndlessBossStatItem4, 5: Ccs.EndlessBossStatItem5, 6: Ccs.EndlessBossStatItem6, 7: Ccs.EndlessBossStatItem7,
	8: Ccs.EndlessBossStatItem8}

var _variant := 1
## -1 = the max level line (no buff type)
var _type := -1


static func create(variant: int) -> EndlessBossStatItem:
	var s := EndlessBossStatItem.new()
	s._variant = variant
	s.syncAllChild(LAYOUTS[variant])
	s._initItem()
	return s


static func adoptFrom(placeholder: Control, variant: int) -> EndlessBossStatItem:
	var s := EndlessBossStatItem.new()
	s._variant = variant
	EventUiUtils.adopt(s, placeholder)
	s._initItem()
	return s


func _initItem() -> void:
	EndlessBossUi.setContainer(self, ui("_root"))
	# the _ccs class builds these two values as HtmlText
	if _variant in [2, 6] and ui("_txtStat") is Label:
		_nodes["_txtStat"] = HtmlText.createFromText(ui("_txtStat"))


## config: EndlessBossConfig.EBStat entry
func setData(config, value: float, nextValue: float = 0, isPlus: bool = false) -> void:
	if config == null:
		return
	_type = config.get("type", -1)
	if hasUi("_txtStatPref"):
		(ui("_txtStatPref") as Label).text = _getStrName(config.name)
	if hasUi("_imgStat"):
		if config.get("img"):
			UIUtils.loadTexture(ui("_imgStat"), config.img)
		else:
			(ui("_imgStat") as Control).visible = false
	var s := _getStrFormat(nextValue)
	s = s.replace("{value}", _getStrValue(_type, value, isPlus))
	if nextValue > 0:
		s = s.replace("{nextValue}", _getStrValue(_type, nextValue, isPlus))
	EndlessBossUi._setText(ui("_txtStat"), s)
	relayout()
	if _variant == 5:
		var txt: Control = ui("_txtStat")
		if txt is Label:
			txt.size = txt.get_combined_minimum_size()
		EndlessBossUi.alignCenterNodes([ui("_imgStat"), txt], 5)


func _getStrFormat(nextValue: float) -> String:
	match _variant:
		2:
			if nextValue > 0:
				return HtmlText.richTextStrToHtmlStr("<stroke = 1;#000000><shadow = 0;-1;#000000><color=#FFFFFF>{value}</color>"
					+ "<color=#78FF49> > {nextValue}</color></shadow></stroke>")
			return HtmlText.richTextStrToHtmlStr("<stroke = 1;#000000><shadow = 0;-1;#000000><color=#FFFFFF>{value}</color></shadow></stroke>")
		6:
			if nextValue > 0:
				return HtmlText.richTextStrToHtmlStr("<color=#FFFFFF>{value}</color><color=#76FD47> > {nextValue}</color>")
			return HtmlText.richTextStrToHtmlStr("<color=#76FD47>{value}</color>")
	return "{value}"


func _getStrValue(type: int, value: float, isPlus: bool) -> String:
	return EndlessBossUtils.getStrStatValue(type, value, isPlus)


func _getStrName(statName: String) -> String:
	var s := Localization.text("txt_" + statName)
	if _variant in [3, 6] and _type >= 0:
		return Localization.text("txt_stat_up_to_2").replace("{statName}", s)
	return s


## variant 7: width = icon + name + value + 30, the value at the right edge
func relayout() -> void:
	if _variant != 7:
		return
	var img: Control = ui("_imgStat")
	var pref: Label = ui("_txtStatPref")
	var txt: Label = ui("_txtStat")
	var w := img.size.x + pref.get_minimum_size().x + txt.get_minimum_size().x + 30
	size.x = w
	custom_minimum_size.x = w
	(ui("_root") as Control).size.x = w
	EventUiUtils.setX(txt, w)


## variant 1
func autoFitTextStatWidth(width: float) -> void:
	var txt = ui("_txtStat")
	if txt is Label:
		TextUtils.fitTextWidth(txt, width)


## variant 5
func setImgBgr(filePath: String) -> void:
	UIUtils.loadTexture(ui("_imgBgr"), filePath)
