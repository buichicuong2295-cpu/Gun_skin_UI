## ItemConfigData — src/game/item/data/ItemConfigData.js: static config of an item (items_config.json) + server attributes
## Fish skin fields (ItemFishSkinConfigData) are read for every item, set only for FISH_SKIN.
## TODO(GĐ3): category subclasses (HUD, vip / offer coupon, auto shoot, buff, event tokens, blind box)
class_name ItemConfigData
extends RefCounted

var _id := 0
var _group := ItemConstants.GROUP.NONE
var _category := ItemConstants.CATEGORY.NONE
var _name := ""
var _description := ""
var _icon := ""
var _iconScale := 1.0
var _iconBox := ""
var _iconFreemode := ""
var _animation: Array = []
var _attributes: Array = []  # [{type, value}]
var data: Dictionary = {}  # the raw json entry
var _fishType := 0
var _isSkinDefault := false
var _spineFile := ""
var _backgroundIndex := 0  # ItemBackgroundSkinConfigData (fishType BACKGROUND): 1-based Background.NORMAL_BACKGROUNDS


static func create(id: int, d: Dictionary) -> ItemConfigData:
	var c := ItemConfigData.new()
	c._id = id
	c.data = d
	c._group = str(d.get("group", ItemConstants.GROUP.NONE))
	c._category = str(d.get("category", ItemConstants.CATEGORY.NONE))
	c._name = str(d.get("name", ""))
	c._description = str(d.get("description", ""))
	c._icon = str(d.get("icon", ""))
	c._iconScale = float(d.get("iconScale", 1.0)) if d.get("iconScale") else 1.0
	c._iconBox = str(d.get("iconBox", ""))
	c._iconFreemode = str(d.get("iconFreemode", ""))
	c._animation = d.get("animation", [])
	if c._category == ItemConstants.CATEGORY.FISH_SKIN:
		c._fishType = int(d.get("fishType", 0))
		c._isSkinDefault = bool(d.get("isSkinDefault", false))
		c._spineFile = str(d.get("spine", "")) if d.get("spine") else ""
		if c._fishType == RoomConstants.FishType.BACKGROUND:
			c._backgroundIndex = int(d.get("backgroundIndex", 1)) if d.get("backgroundIndex") != null else 1
	return c


func getId() -> int: return _id
func getGroup() -> String: return _group
func getCategory() -> String: return _category
func getName() -> String: return Localization.text(_name)
func getDescription() -> String: return Localization.text(_description)
func getIcon() -> String: return _icon
func getIconScale() -> float: return _iconScale
func getIconBox() -> String: return _iconBox
func getIconFreemode() -> String: return _iconFreemode
func getAnimation() -> Array: return _animation
func getFishType() -> int: return _fishType
func isSkinDefault() -> bool: return _isSkinDefault
func getSpineFile() -> String: return _spineFile
func getBackgroundIndex() -> int: return _backgroundIndex
## the secret skin item of this skin (-1 = none)
func getSecretId() -> int: return int(data.get("secretId", -1)) if data.get("secretId") != null else -1
func hasSecretSkin() -> bool: return getSecretId() > 0


func addAttribute(type: int, value: float) -> void:
	_attributes.append({"type": type, "value": value})


func clearAttributes() -> void:
	_attributes.clear()


func getAttributes() -> Array:
	return _attributes
