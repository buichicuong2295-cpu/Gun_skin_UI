## GuildLocationWidget — ported from src/game/guild/view/guild-location/GuildLocationWidget.js (layout
## Ccs.GuildLocationWidget, nested in the guild milestones): the province name of a guild.
## GuildLocationWidget.adoptFrom(placeholder): the milestone layouts instance it as a plain node.
class_name GuildLocationWidget
extends BaseNode


static func create() -> GuildLocationWidget:
	var w := GuildLocationWidget.new()
	w.syncAllChild(Ccs.GuildLocationWidget)
	GuildInfoUi.applyTextures(w, "GuildLocationWidget")
	return w


static func adoptFrom(placeholder: Control) -> GuildLocationWidget:
	var w := GuildLocationWidget.new()
	EventUiUtils.adopt(w, placeholder)
	GuildInfoUi.applyTextures(w, "GuildLocationWidget")
	return w


## the province name, "" when unknown
func setLocationCode(code: String) -> void:
	var provinceInfo = GuildManager.getInstance().getLocationInfoByCode(code)
	(ui("_txtLocation") as Label).text = str(provinceInfo.get("name", "")) if provinceInfo != null else ""
