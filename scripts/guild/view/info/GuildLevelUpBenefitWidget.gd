## GuildLevelUpBenefitWidget — ported from src/game/guild/view/guild-info/GuildLevelUpBenefitWidget.js (layout
## Ccs.GuildLevelUpBenefitWidget): one benefit of a guild level-up: the new max members, or a shop item unlocked.
## Zero-size node: its origin is the row's centre.
class_name GuildLevelUpBenefitWidget
extends BaseNode

var _unlockedItemIds: Array = []


static func create() -> GuildLevelUpBenefitWidget:
	var w := GuildLevelUpBenefitWidget.new()
	w.syncAllChild(Ccs.GuildLevelUpBenefitWidget)
	GuildInfoUi.applyTextures(w, "GuildLevelUpBenefitWidget")
	return w


## "max members: <new>" (green, outlined)
func setMemberChange(newValue, oldValue = "") -> void:
	setIcon("guild-level-up/benefit-member-icon.png")
	var newValueStr := "<font color=#B1EE0A outline=#A45D34,1> %s</font>" % str(newValue)
	var txt := Localization.text("txt_guild_max_member_change").replace("{value}", newValueStr) \
		.replace("{oldValue}", str(oldValue))
	_setContent(txt)


func setUnlockedItemIds(itemIds: Array) -> void:
	_unlockedItemIds = itemIds
	setIcon(ItemUtils.getItemImage(int(itemIds[0])))
	_setContent(Localization.text("txt_guild_unlock_shop_item"))


func _setContent(s: String) -> void:
	var t = ui("_txtContent")
	if t and t.has_method(&"setString"):
		t.setString(s)
	elif t is Label:
		(t as Label).text = s


func setIcon(icon: String) -> void:
	if icon == "":
		return
	var img: Control = ui("_imgIcon")
	Utility.reloadImageTexture(img, icon)
	EventUiUtils.fitMin(img, 55, 55)
