## GuildLobbyButton — ported from src/game/guild/view/guild-lobby/GuildLobbyButton.js (layout Ccs.GuildLobbyButton)
## A building of the guild lobby: picture, name plate, red dot; a tap (building or plate) calls the click callback.
## JS has one subclass per building (GuildLobbyButtonMain / League / Request / Shop / Contribute): here one class
## built for a GuildLobby.BUTTON_TYPE (GuildLobbyButtonType). The league building shows my league tier and my
## guild's rank in the league (syncInfo). The node's origin is the building's centre.
class_name GuildLobbyButton
extends BaseNode

## GuildLobbyButtonType
const TYPE := {MAIN = "MAIN", LEAGUE = "LEAGUE", REQUEST = "REQUEST", SHOP = "SHOP", CONTRIBUTE = "CONTRIBUTE"}

var _type := ""
var _clickCallback: Callable = Callable()
var _txtRank: Label = null


static func create(type: String) -> GuildLobbyButton:
	var b := GuildLobbyButton.new()
	b._type = type
	b.syncAllChild(Ccs.GuildLobbyButton)
	b._init_()
	return b


func _init_() -> void:
	var onClick := func():
		if _clickCallback.is_valid():
			_clickCallback.call(self)
	GameUtils.initPressableWidget(ui("_root"), onClick)
	GameUtils.initPressableWidget(ui("_imgLabel"), onClick)
	# JS UIUtils.loadTexture (withReloadSize defaults to true): the building takes its frame size (the layout is
	# 282 x 348 Contribute_Button; the other frames were stretched into it)
	Utility.reloadImageTexture(ui("_imgBuilding"), getImgBuilding())
	GuildLobbyUtils.setText(ui("_txtLabel"), Localization.text(getTxtLabel()).to_upper())
	TextUtils.fitTextWidth(ui("_txtLabel") as Label, (ui("_txtLabel") as Control).size.x)  # autoFitSingleLine
	adjust()
	enableReddot(false)
	if _type == TYPE.LEAGUE:
		_addLeagueRank()


func setClickCallback(callback: Callable) -> void:
	_clickCallback = callback
	enableReddot(false)


func getType() -> String:
	return _type


func getImgBuilding() -> String:
	match _type:
		TYPE.MAIN:
			return "guild-lobby/Main_Button.png"
		TYPE.LEAGUE:
			var myLeague := GuildManager.getInstance().getMyGuildLeagueInfo()
			if myLeague == null:
				return "guild-lobby/League_Button_1.png"
			return "guild-lobby/League_Button_%d.png" % myLeague.getTier()
		TYPE.REQUEST:
			return "guild-lobby/Request_Button.png"
		TYPE.SHOP:
			return "guild-lobby/Shop_Button.png"
		TYPE.CONTRIBUTE:
			return "guild-lobby/Contribute_Button.png"
	return ""


func getTxtLabel() -> String:
	match _type:
		TYPE.MAIN:
			return "txt_guild_lobby_main_button"
		TYPE.LEAGUE:
			return "txt_guild_lobby_league_button"
		TYPE.REQUEST:
			return "txt_guild_lobby_request_button"
		TYPE.SHOP:
			return "txt_guild_lobby_shop_button"
		TYPE.CONTRIBUTE:
			return "txt_guild_lobby_contribute_button"
	return ""


func enableReddot(enable: bool) -> void:
	(ui("_imgReddot") as Control).visible = enable


func isReddotEnabled() -> bool:
	return (ui("_imgReddot") as Control).visible


## per building offsets (Cocos y up: y -= 50 is down)
func adjust() -> void:
	match _type:
		TYPE.MAIN:
			(ui("_nodeLabel") as Control).position.y += 50
			(ui("_imgBuilding") as Control).position.x -= 10
		TYPE.SHOP:
			(ui("_nodeLabel") as Control).position.x += 30


## the league building: my guild's rank (league index + 1) on a tag at the plate's top-left corner
func _addLeagueRank() -> void:
	var myLeague := GuildManager.getInstance().getMyGuildLeagueInfo()
	if myLeague == null or myLeague.getLeagueIndex() < 0:
		return
	var guildRank := myLeague.getLeagueIndex() + 1
	if _txtRank:
		_txtRank.text = str(guildRank)
		return
	var imgBgrRank := TextureRect.new()
	imgBgrRank.name = "_imgBgrRank"
	imgBgrRank.mouse_filter = Control.MOUSE_FILTER_IGNORE
	imgBgrRank.texture = ResMgr.getTexture("guild-league/tag_level.png")
	if imgBgrRank.texture:
		imgBgrRank.size = imgBgrRank.texture.get_size()
	var txtRank := Utility.createText(str(guildRank), 30)
	txtRank.name = "_txtLabel"
	Utility.setTextColor(txtRank, Color("#ffffff"))
	Utility.setOutline(txtRank, Color("#0d3b10"), 1)
	imgBgrRank.add_child(txtRank)
	Utility.setCenter(txtRank, Vector2(imgBgrRank.size.x * 0.5, imgBgrRank.size.y * 0.55), imgBgrRank.size.y)
	var nodeLabel := ui("_nodeLabel") as Control
	var imgLabel := ui("_imgLabel") as Control
	(ui("_nodeContent") as Control).add_child(imgBgrRank)
	# centre at (nodeLabel.x - imgLabel.width / 2, nodeLabel.y + imgLabel.height / 2) (Cocos y up)
	var c := nodeLabel.position + Vector2(-imgLabel.size.x * 0.5, -imgLabel.size.y * 0.5)
	imgBgrRank.position = c - imgBgrRank.size * 0.5
	_txtRank = txtRank


func syncInfo() -> void:
	_addLeagueRank()
	# JS UIUtils.loadTexture (withReloadSize defaults to true): the building takes its frame size (the layout is
	# 282 x 348 Contribute_Button; the other frames were stretched into it)
	Utility.reloadImageTexture(ui("_imgBuilding"), getImgBuilding())


func getTxtRank() -> Label:
	return _txtRank
