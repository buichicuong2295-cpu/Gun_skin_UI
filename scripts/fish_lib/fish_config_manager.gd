## FishConfigManager — ported from src/game/fish-lib/FishConfigManager.js
## Fish list of the fish library / map info popup (Res.FishConfigFile), filtered by the enabled maps.
## TODO(GĐ3): FishLibLayer (showLayer), Event16 festival fish name (updateE16FishConfig).
class_name FishConfigManager
extends RefCounted

static var _instance: FishConfigManager = null

var _scene = null
var _listConfig: Array = []  # FishConfigData[]
var _sceneScaleFactor = null


static func getInstance() -> FishConfigManager:
	if _instance == null:
		_instance = FishConfigManager.new()
	return _instance


func loadConfig() -> void:
	var f := FileAccess.open(Res.FishConfigFile, FileAccess.READ)
	if f == null:
		push_error("FishConfigManager: cannot read " + Res.FishConfigFile)
		return
	genConfig(JSON.parse_string(f.get_as_text()))


func genConfig(arrayData) -> void:
	if not arrayData is Array:
		return
	_listConfig = []
	for config in arrayData:
		var fishConfig := FishConfigData.new()
		fishConfig.setID(int(config["id"]))
		fishConfig.setType(int(config["type"]))
		fishConfig.setValue(config["value"])
		fishConfig.setInfo(str(config["info"]))
		fishConfig.setFrame(str(config["frame"]))
		fishConfig.setNameKey(str(config["nameKey"]))
		fishConfig.setIcon(str(config["icon"]))
		fishConfig.setSubName(config["subName"])
		fishConfig.setAvatar(str(config["avatar"]))
		fishConfig.setIsVip(bool(config["isVip"]))
		_listConfig.append(fishConfig)


## Drop unique fishes of disabled maps (unless an enabled map has them too)
func filterConfig() -> void:
	var mapFishes := []
	var removeFishes := []
	var module := MapSagaModule.getInstance()
	for mapId in MapSagaUtils.getAllMapIds():
		var mapData := module.getMapData(mapId)
		if mapData:
			if mapData.isEnabled():
				mapFishes.append_array(mapData.getUniqueFishes())
			else:
				removeFishes.append_array(mapData.getUniqueFishes())
	_listConfig = _listConfig.filter(func(config):
		var id: int = config.getID()
		if removeFishes.has(id):
			return mapFishes.has(id)
		return true)


func getListConfig() -> Array:
	return _listConfig


func getConfigByID(id: int) -> FishConfigData:
	for config in _listConfig:
		if config and config.getID() == id:
			return config
	return null


## getExtendInfo: {fish id: {prize, icon, nameKey, frame}} over the fish_config values of the fish-lib cells —
## the festival mermaid's prize sent by the server in the event16 info (0: the fish_config value stays, 0618d4cc0c)
func getExtendInfo() -> Dictionary:
	var info := {}
	var festivalMermaidPrize: float = Event16Data.getInstance().getFestivalMermaidPrize()
	if festivalMermaidPrize > 0:
		info[RoomConstants.FishType.FESTIVAL_FISH] = {"prize": festivalMermaidPrize}
	return info


func getScene():
	return _scene if is_instance_valid(_scene) else null


func setScene(scene) -> void:
	_scene = scene


func getSceneScaleFactor():
	return _sceneScaleFactor


func setSceneScaleFactor(s) -> void:
	_sceneScaleFactor = s
