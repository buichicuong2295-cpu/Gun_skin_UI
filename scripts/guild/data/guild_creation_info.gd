## GuildCreationInfo — ported from src/game/guild/data/GuildCreationInfo.js
## What the create / edit popup sends: name, description, badge, required level, type, location.
class_name GuildCreationInfo
extends RefCounted

var _guildName := ""
var _guildDescription := ""
var _guildAvatar := 0
var _requireLevel := 1
var _type := 0
var _locationCode := ""


static func create() -> GuildCreationInfo:
	return GuildCreationInfo.new()


func getGuildName() -> String: return _guildName
func setGuildName(name_: String) -> void: _guildName = name_
func getGuildDescription() -> String: return _guildDescription
func setGuildDescription(description: String) -> void: _guildDescription = description
func getGuildAvatar() -> int: return _guildAvatar
func setGuildAvatar(avatar: int) -> void: _guildAvatar = avatar
func getRequireLevel() -> int: return _requireLevel
func setRequireLevel(level: int) -> void: _requireLevel = level
func getGuildType() -> int: return _type
func setGuildType(type: int) -> void: _type = type
func getLocationCode() -> String: return _locationCode
func setLocationCode(value: String) -> void: _locationCode = value
