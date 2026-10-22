## GuildNewsDateWidget — ported from src/game/guild/view/guild-news/GuildNewsComponentWidget.js (GuildNewsDateWidget)
## The date line (dd/MM/yyyy) above a daily news group.
class_name GuildNewsDateWidget
extends GuildMessageMilestone


func _initCCS() -> void:
	syncAllChild(Ccs.GuildNewsDateWidget)
	GuildMessageMilestone.restoreCcsTexture(ui("_imgMilestone"), "guild-news/frame.png")


func getMilestoneSize() -> Vector2:
	return (ui("_root") as Control).size


func setInfo(info) -> void:
	if info == null:
		return
	_info = info
	(ui("_txtDate") as Label).text = formatUnixTime(info.getTime(), "dd/MM/yyyy")


## TimeUtil.formatUnixTime(unixTimeSeconds, format): local time, yyyy MM dd hh mm ss
static func formatUnixTime(unixSeconds: float, format: String) -> String:
	var bias := int(Time.get_time_zone_from_system()["bias"])
	var d := Time.get_datetime_dict_from_unix_time(int(unixSeconds) + bias * 60)
	return format.replace("yyyy", str(d["year"])).replace("MM", "%02d" % d["month"]).replace("dd", "%02d" % d["day"]) \
		.replace("hh", "%02d" % d["hour"]).replace("mm", "%02d" % d["minute"]).replace("ss", "%02d" % d["second"])
