## GuildUserApplicationForm — ported from src/game/guild/data/GuildUserApplicationForm.js
## A join request to my guild (form id, user, gold), browsed by the leader / deputies in the guild mail.
class_name GuildUserApplicationForm
extends RefCounted

var _formId := 0
var _guildId := 0
var _userId := 0
var _userName := ""
var _userGold := 0.0


static func create() -> GuildUserApplicationForm:
	return GuildUserApplicationForm.new()


## ica.protocol.guild.GuildApplicationForm (FlatBuf dict)
static func createFromFlatBuffer(b: Dictionary) -> GuildUserApplicationForm:
	var form := GuildUserApplicationForm.create()
	form.setFormID(int(b.get("formID", 0)))
	form.setGuildID(int(b.get("guildID", 0)))
	form.setUserID(int(b.get("userID", 0)))
	form.setUserName(str(b.get("userName", "")))
	form.setUserGold(float(b.get("userGold", 0)))
	return form


func getGuildID() -> int: return _guildId
func setGuildID(id: int) -> void: _guildId = id
func getUserID() -> int: return _userId
func setUserID(id: int) -> void: _userId = id
func getUserName() -> String: return _userName
func setUserName(userName: String) -> void: _userName = userName
func getFormID() -> int: return _formId
func setFormID(id: int) -> void: _formId = id
func getUserGold() -> float: return _userGold
func setUserGold(gold: float) -> void: _userGold = gold
