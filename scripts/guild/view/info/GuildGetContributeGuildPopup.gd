## GuildGetContributeGuildPopup — ported from src/game/guild/view/guild-info/GuildGetContributeGuildPopup.js (layout
## Ccs.GuildGetContributeGuildPopup): "not enough contribute points": go to the guild quests or to the contribute
## popup (the guild shop opens it).
class_name GuildGetContributeGuildPopup
extends PopupBehavior


static func create() -> GuildGetContributeGuildPopup:
	return GuildGetContributeGuildPopup.new()


func _init() -> void:
	super()
	syncAllChild(Ccs.GuildGetContributeGuildPopup)
	GuildInfoUi.applyTextures(self, "GuildGetContributeGuildPopup")
	_initPopup()
	_initUI.call_deferred()
	_initEvents()


func ovr_rootNode() -> Control:
	return ui("_layoutRoot")


## UIUtils.alignCenterNodes([icon, text], 5) in each button
func _initUI() -> void:
	_alignCenterNodes([ui("_imgContributeIcon"), ui("_txtContribute")], 5)
	_alignCenterNodes([ui("_imgQuestIcon"), ui("_txtGuildQuest")], 5)


func _initEvents() -> void:
	GameUtils.initPressableWidget(ui("_btnGoToQuest"), goToQuest)
	GameUtils.initPressableWidget(ui("_btnGoToContribute"), goToContribute)


func goToQuest() -> void:
	GuildManager.getInstance().guideToQuest()
	hide_popup()


func goToContribute() -> void:
	GuildManager.getInstance().guideToContributePopup()
	hide_popup()


## the nodes side by side (a text takes its text width), centred in their parent
static func _alignCenterNodes(nodes: Array, margin: float) -> void:
	nodes = nodes.filter(func(n): return n is Control and is_instance_valid(n) and n.visible)
	if nodes.is_empty():
		return
	var widths := []
	var total := 0.0
	for n in nodes:
		var w: float = (n as Control).size.x * (n as Control).scale.x
		if n is Label:
			var s := Utility._settings(n)
			var font: Font = s.font if s.font else (n as Label).get_theme_font(&"font")
			w = font.get_string_size((n as Label).text, HORIZONTAL_ALIGNMENT_LEFT, -1, s.font_size).x + s.outline_size * 2
		widths.append(w)
		total += w
	total += margin * (nodes.size() - 1)
	var parent := (nodes[0] as Control).get_parent() as Control
	var x := (parent.size.x - total) * 0.5
	for i in nodes.size():
		var n: Control = nodes[i]
		var w: float = widths[i]
		if n is Label:
			(n as Label).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			n.position.x = x + (w - n.size.x) * 0.5
		else:
			n.position.x = x - n.pivot_offset.x * (1 - n.scale.x)  # the scaled box's left edge at x
		x += w + margin
