## RebornInfoLayer — ported from src/game/profile/reborn/view/RebornInfoLayer.js (layout Res.REBORN_INFO_LAYER_CCS)
## Badge info: every rank with its name (scrolling list, the layout's scroll content moved into a ScrollList), the
## three reborn benefits and the rich-text note.
class_name RebornInfoLayer
extends PopupBehavior

const RANKS := ["Iron", "Bronze", "Silver", "Gold", "Platinum", "Crystal", "Ruby", "Diamond", "Elite", "Master",
	"GrandMaster", "SuperMaster", "Challenger", "SuperChallenger", "SuperStar", "Champion", "Legend", "Suzerain",
	"Immortal", "Eternal", "Mythology"]
const TXT_REBORN_NOTE := "<stroke = 1;#0000><color = #FFFFFF>%s</color></stroke> <stroke = 1;#0000><color = #FFFF00> %s \n</color></stroke> <stroke = 1;#0000><color = #FFFFFF>%s</color></stroke>"

var _scroll: ScrollList = null
var _txtNote: CustomRichText = null


func _init() -> void:
	super()
	syncAllChild(Res.REBORN_INFO_LAYER_CCS)
	_initPopup()
	(ui("_imgPopup") as Control).mouse_filter = Control.MOUSE_FILTER_STOP
	_initScroll()
	_localize()
	_setData()


func _ready() -> void:
	super()
	var content: Control = _scroll.get_meta(&"content")
	if content and _scroll.get_item_count() == 0:
		_scroll.add_item(content)


## the converted ScrollContainer keeps its node; its content becomes the one ScrollList item
func _initScroll() -> void:
	var sv: ScrollContainer = ui("_scrollView")
	sv.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	sv.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	var content: Control = ui("_scrollView_Content")
	sv.remove_child(content)
	content.owner = null
	content.size = content.custom_minimum_size
	_scroll = ScrollList.new()
	_scroll.separation = 0
	_scroll.size = sv.size
	_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.set_meta(&"content", content)
	sv.add_child(_scroll)


func _localize() -> void:
	InventoryItemUI._setText(ui("_txtTitle"), Localization.text("txt_badge").to_upper())
	var content: Control = _scroll.get_meta(&"content")
	for i in RANKS.size():
		var t := content.find_child("_txt" + RANKS[i], true, false) as Control
		if t:
			InventoryItemUI._setText(t, Localization.text("txt_signification_%d" % (i + 1)))
	for i in 3:
		InventoryItemUI._setText(ui("_txtBenefit%d" % (i + 1)), Localization.text("txt_reborn_subnote_%d" % (i + 1)))
	Utility.reloadImageTexture(ui("_imgTitle"), "title_reborn.png")
	var L := GC.DEFAULT_LANGUAGE
	if L == LangsConfig.IN:
		_setTextBenefitFontSize(17)
	elif L in [LangsConfig.RU, LangsConfig.ID, LangsConfig.MM, LangsConfig.TH]:
		for i in 3:
			var n: Control = ui("_nodeNote%d" % (i + 1))
			n.anchor_left = 0.4
			n.anchor_right = 0.4
		_setTextBenefitFontSize(16 if L == LangsConfig.RU else 19, 19, 19)


func _setTextBenefitFontSize(size1: int, size2: int = 0, size3: int = 0) -> void:
	var sizes := [size1, size2 if size2 else size1, size3 if size3 else size1]
	for i in 3:
		var t = ui("_txtBenefit%d" % (i + 1))
		if t is Label:
			Utility._settings(t).font_size = sizes[i]


func _setData() -> void:
	var fontSize := 19 if GC.DEFAULT_LANGUAGE == LangsConfig.MM else 22
	var s := TXT_REBORN_NOTE % [Localization.text("txt_reborn_note_1"), Localization.text("txt_reborn_note_2"),
		Localization.text("txt_reborn_note_3")]
	var box: Control = ui("_imgBox")
	var sz := Vector2(450, 60)
	_txtNote = CustomRichText.create(s, sz, Utility.getDefaultFont(), fontSize)
	box.add_child(_txtNote)
	_txtNote.position = Vector2(box.size.x * 0.5, box.size.y * (1 - 0.81)) - sz * 0.5
