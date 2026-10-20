## FishConfigData — ported from src/game/fish-lib/data/FishConfigData.js (one entry of config/common/fish_config.json)
class_name FishConfigData
extends RefCounted

var _id := 0
var _type := 0
var _value = 0  # "x22" string in the config
var _icon := ""
var _nameKey := ""
var _frame := ""
var _info := ""
var _subName = ""
var _avatar := ""
var _isVip := false


func getID() -> int: return _id
func getType() -> int: return _type
func getValue(): return _value
func getNameKey() -> String: return _nameKey
func getFrame() -> String: return _frame
func getInfo() -> String: return _info
func getIcon() -> String: return _icon
func getSubName(): return _subName
func getAvatar() -> String: return _avatar
func isVip() -> bool: return _isVip

func setID(id: int) -> void: _id = id
func setType(type: int) -> void: _type = type
func setValue(value) -> void: _value = value
func setNameKey(nameKey: String) -> void: _nameKey = nameKey
func setFrame(frame: String) -> void: _frame = frame
func setInfo(info: String) -> void: _info = info
func setIcon(icon: String) -> void: _icon = icon
func setSubName(subName) -> void: _subName = subName
func setAvatar(avatar: String) -> void: _avatar = avatar
func setIsVip(b: bool) -> void: _isVip = b
