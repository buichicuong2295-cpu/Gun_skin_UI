## Event16Manager — src/game/event/event16/Event16Manager.js: the festival fruits event — data, theme (CONSTANTS
## EVENT16_THEME), the event layer. The themes share frame names ("fruit_icon_20802.png" is in every theme sheet), so
## getFrame looks in the current theme's sheet first; layouts come from the theme's ccs folder.
class_name Event16Manager
extends RefCounted

const FRAMES_DIR := "res://assets/markets/vn/texture/sheet/event16/frames/"
const CCS_DIR := "res://scenes/ccs/game/event/event16/"
const T := Event16Constants.THEME
## theme -> its sheet folder (event16-<name>)
const SHEETS := {T.FRUIT: "fruit", T.XMAS: "xmas", T.TET: "tet", T.WOMAN: "woman", T.LABOUR: "labour",
	T.SUMMER: "summer", T.MID_AUTUMN: "mid-autumn", T.HALLOWEEN: "halloween", T.FALL: "fall", T.LOVE: "love",
	T.QIXI_FESTIVAL: "qixi", T.LAC_VIET: "lac-viet", T.BLACK_FRIDAY: "black-friday"}

const EVENT16_OPEN_LAYER := "EVENT16_OPEN_LAYER"  # CUSTOM_EVENT
const EVENT16_SHOW_ITEM_TIP := "EVENT16_SHOW_ITEM_TIP"  # {itemId, node}

static var _inst: Event16Manager = null

var _themeConfig := Event16ThemeConfig.new()


static func getInstance() -> Event16Manager:
	if _inst == null:
		_inst = Event16Manager.new()
	return _inst


func getConfig() -> Event16ThemeConfig:
	return _themeConfig


func getData() -> Event16Data:
	return Event16Data.getInstance()


func getNetworkHandler() -> Event16NetworkHandler:
	return Event16NetworkHandler.getInstance()


func resetOnLogin() -> void:
	getData().clearLogin()


## setTheme (LobbyModule.onConstantsResponse EVENT16_THEME): the fish name of the fish lib follows
func setTheme(theme: int) -> void:
	_themeConfig.setTheme(theme)
	var cfg := FishConfigManager.getInstance().getConfigByID(RoomConstants.FishType.FESTIVAL_FISH)
	if cfg and cfg.has_method(&"setNameKey"):
		cfg.setNameKey(_themeConfig.getFishNameKey())


func getTheme() -> int:
	return _themeConfig.getTheme()


func getThemeSheetName() -> String:
	return "event16-" + str(SHEETS.get(getTheme(), "fruit"))


## a frame of the event: the theme sheet, then the common / info sheets, then anywhere
func getFrame(name: String) -> Texture2D:
	for dir in [getThemeSheetName(), "event16-common", "event16-info"]:
		var p: String = FRAMES_DIR + dir + "/" + name + ".tres"
		if ResourceLoader.exists(p):
			return load(p)
	return ResMgr.getFrame(name)


## the layouts were converted with frames whose names several theme sheets share, so some textures point to another
## theme's sheet: point every theme-sheet texture under node to the current theme's (when that frame exists there)
func retheme(node: Node) -> void:
	for c in node.find_children("*", "", true, false):
		for prop in ["texture", "texture_normal", "texture_pressed", "texture_disabled"]:
			if prop in c and c.get(prop) is Texture2D:
				var nt := _themeTexture(c.get(prop))
				if nt:
					c.set(prop, nt)
		if c is Control:
			for st in ["normal", "pressed", "hover", "disabled", "focus", "panel"]:
				if (c as Control).has_theme_stylebox_override(st):
					var sb = (c as Control).get_theme_stylebox(st)
					if sb is StyleBoxTexture and sb.texture:
						var nt := _themeTexture(sb.texture)
						if nt:
							var copy := (sb as StyleBoxTexture).duplicate() as StyleBoxTexture
							copy.texture = nt
							(c as Control).add_theme_stylebox_override(st, copy)


## the same frame in the current theme's sheet, or null when t is not another theme's frame
func _themeTexture(t: Texture2D) -> Texture2D:
	var p := t.resource_path
	var i := p.find("/event16/frames/event16-")
	if i < 0:
		return null
	var rest := p.substr(i + "/event16/frames/".length())
	var folder := rest.get_slice("/", 0)
	var mine := getThemeSheetName()
	if folder == mine or folder in ["event16-common", "event16-info"]:
		return null
	var np := FRAMES_DIR + mine + "/" + rest.get_slice("/", 1)
	return load(np) if ResourceLoader.exists(np) else null


## Event16Utils.getCCSFile: the layout in the theme's ccs folder (the common ones in "common")
func getCCS(layoutName: String) -> String:
	var p := CCS_DIR + _themeConfig.getCCSFolder() + "/" + layoutName + ".tscn"
	if ResourceLoader.exists(p):
		return p
	p = CCS_DIR + _themeConfig.getCCSFolder().replace("_", "-") + "/" + layoutName + ".tscn"  # lac_viet -> lac-viet
	if ResourceLoader.exists(p):
		return p
	p = CCS_DIR + "common/" + layoutName + ".tscn"
	return p if ResourceLoader.exists(p) else CCS_DIR + "fruit/" + layoutName + ".tscn"


## FestivalFish._getSpineAtlas: the festival fish of the theme
func getFishSpineAtlas() -> String:
	return FISH_ATLAS.get(_themeConfig.getFishSpineSuffix(), Res.spine_Tiencalehoi_fruit)


const FISH_ATLAS := {"fruit": Res.spine_Tiencalehoi_fruit, "xmas": Res.spine_Tiencalehoi_xmas, "tet": Res.spine_Tiencalehoi_tet,
	"woman": Res.spine_Tiencalehoi_woman, "labor": Res.spine_Tiencalehoi_labor, "summer": Res.spine_Tiencalehoi_summer,
	"mid_autumn": Res.spine_Tiencalehoi_mid_autumn, "halloween": Res.spine_Tiencalehoi_halloween,
	"fall": Res.spine_Tiencalehoi_fall, "love": Res.spine_Tiencalehoi_love, "qixi": Res.spine_Tiencalehoi_qixi,
	"lac_viet": Res.spine_Tiencalehoi_lac_viet, "black_friday": Res.spine_Tiencalehoi_black_friday}


## the info arrived: the lobby event menu shows / refreshes the event
func onInfoUpdated() -> void:
	EventManager.getInstance().refreshEvent(EventConstant.EVENT_ID.EVENT_16)


## showEventLayer: the exchange layer
func showEventLayer() -> Event16Layer:
	return Event16Layer.showLayer()
