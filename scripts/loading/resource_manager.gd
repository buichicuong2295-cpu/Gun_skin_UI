## ResourceManager — ported from src/game/loading/ResourceManager.js (+ ScreenMgr.unloadResourcePrevScene)
## getResourcesForScene(screenId): what the LoaderScene loads before a screen runs. The JS lists (ResourceLists: the
## res_* sheets of resource.js, the sound_* of ResourceSound.js) plus the web build's per-screen files of
## res_<mk>/resMg.json (loose images, spines, ccs layouts; "extend" = another screen's entry, the lobby's is not taken).
## LOGIN also takes the first-load resources (res_firstload / sound_firstload): the JS loads them after the login
## (LobbyModule._loadFirstResource), here they come with the boot loading so the login popup and the lobby have them.
##
## Loading: ResourceLoader.load_threaded_request per file (the loading screen keeps animating), the loaded resources
## are kept in a cache (a screen loads once; later load() / ResMgr lookups hit Godot's resource cache). A spine's
## skeleton data is built once its files are in (SpineUtils' shared data cache).
## Memory (unloadUnusedResource, like ScreenMgr.unloadResourcePrevScene): on a screen change only the first-load files,
## the current screen's and the next screen's stay in this cache (lobby <-> room both ways stay loaded).
## `enabled` is off until Main turns it on: tests that build screens directly get them at once, as before.
class_name ResourceManager
extends RefCounted

## Main turns it on (the real game); off: ScreenMgr runs every screen without the LoaderScene
static var enabled := false

## threaded loads at a time (see request)
const MAX_IN_FLIGHT := 4
const PUMP_KEY := "ResourceManager.preload"

static var _instance: ResourceManager = null

var _infos: Dictionary = {}  # screen id -> ResourceInfo
var _cache: Dictionary = {}  # res:// path -> Resource
var _requested: Dictionary = {}  # res:// path -> true (threaded request sent, not taken yet)
var _queue: Array = []  # res:// paths waiting for a loading slot
var _queued: Dictionary = {}  # path -> true (in _queue)
var _failed: Dictionary = {}  # res:// path -> true (could not load: counted as done)
var _spineKeys: Dictionary = {}  # atlas path -> SpineUtils data cache key (built here)
var _resMg: Dictionary = {}
var _resMgLoaded := false


static func getInstance() -> ResourceManager:
	if _instance == null:
		_instance = ResourceManager.new()
	return _instance


# ──────────────────────── resources per screen ────────────────────────

## getResourcesForScene(screenId): an empty info for a screen without resources
func getResourcesForScene(screen_id: int) -> ResourceInfo:
	if screen_id == ScreenMgr.SCREEN_ID.EVENT_27:  # Event27ThemeUtils.getResources: the current theme's sheet
		return _withResMg(ResourceInfo.new(_event27Sheets(), ResourceLists.sound_bubble_shark()), "")
	if _infos.has(screen_id):
		return _infos[screen_id]
	var info := _createResources(screen_id)
	_infos[screen_id] = info
	return info


func _createResources(screen_id: int) -> ResourceInfo:
	var S := ScreenMgr.SCREEN_ID
	if screen_id == S.LOGIN:
		var info := ResourceInfo.new(ResourceLists.res_login() + ResourceLists.res_firstload(),
			ResourceLists.sound_login() + ResourceLists.sound_firstload())
		_addResMg(info, "firstload")
		return info
	if screen_id == S.BAUCUA:
		return _withResMg(ResourceInfo.new(ResourceLists.res_baucua(), ResourceLists.sound_baucua()), "4")
	if screen_id == S.LOBBY:
		return _withResMg(ResourceInfo.new(ResourceLists.res_menu(), ResourceLists.sound_menu()), "2")
	if screen_id == S.ROOM_NORMAL:
		return _withResMg(ResourceInfo.new(ResourceLists.res_freemode(), ResourceLists.sound_freemode()), "22")
	if screen_id == S.ROOM_VIP:
		return _withResMg(ResourceInfo.new(ResourceLists.res_room_vip(), ResourceLists.sound_freemode()), "23")
	if screen_id == S.ROOM_VIP_ROYAL:
		return _withResMg(ResourceInfo.new(ResourceLists.res_room_vip(), ResourceLists.sound_freemode()), "24")
	if screen_id == S.ROOM_AQUARIUM:
		return _withResMg(ResourceInfo.new(ResourceLists.res_room_aquarium(), ResourceLists.sound_aquarium()), "25")
	if screen_id == S.ROOM_DRAGON_PALACE:
		return _withResMg(ResourceInfo.new(ResourceLists.res_room_dragon_palace(),
			ResourceLists.sound_dragon_palace()), "26")
	if screen_id == S.LATCA:
		return _withResMg(ResourceInfo.new(ResourceLists.res_latca(), ResourceLists.sound_latca()), "5")
	if screen_id == S.BINGO:  # ResourceManager ctor: VN adds the bingo number voices
		var sounds := ResourceLists.sound_bingo()
		if GC.DEFAULT_LANGUAGE == LangsConfig.VN:
			sounds += ResourceLists.sound_bingo_number()
		return _withResMg(ResourceInfo.new(ResourceLists.res_bingo(), sounds), "99")
	if screen_id == S.WHEEL:
		return _withResMg(ResourceInfo.new(ResourceLists.res_wheel(), ResourceLists.sound_wheel()), "13")
	if screen_id == S.EVENT_14:
		return _withResMg(ResourceInfo.new(ResourceLists.res_evt14(), ResourceLists.sound_e14()), "20")
	if screen_id == S.POKER:
		return _withResMg(ResourceInfo.new(ResourceLists.res_poker(), ResourceLists.sound_poker()), "21")
	if screen_id == S.EVENT_28:
		return ResourceInfo.new(ResourceLists.res_evt28(), ResourceLists.sound_bubble_shark())
	if screen_id == S.ENDLESS_BOSS:
		return ResourceInfo.new(ResourceLists.res_endless_boss(), ResourceLists.sound_endless_boss())
	return ResourceInfo.new()

func _event27Sheets() -> Array:
	var sheets := [Res.sheet_shark]
	var theme := Event27Manager.getInstance().theme()
	match theme:
		Event27Data.THEME.HappyShark:
			sheets.append(Res.sheet_event27_shark)
		Event27Data.THEME.Samurai:
			sheets.append(Res.sheet_event27_samurai)
		_:
			sheets.append(Res.sheet_event27_galaxy)
	return sheets


func _withResMg(info: ResourceInfo, key: String) -> ResourceInfo:
	if key != "":
		_addResMg(info, key)
	return info


## resMg.json entry of a screen (and the entries it extends, except the lobby's): sheets, png, spine, json layouts
func _addResMg(info: ResourceInfo, key: String, seen: Array = []) -> void:
	if seen.has(key):
		return
	seen.append(key)
	var entry: Dictionary = _getResMg().get(key, {})
	var ext = entry.get("extend", [])
	for e in (ext if ext is Array else [ext]):
		if str(e) != "2":
			_addResMg(info, str(e), seen)
	var sheets: Array = []
	var images: Array = []
	var spines: Array = []
	var layouts: Array = []
	for item in entry.get("sheets", []):
		sheets.append(resolveAsset(item.get("name", "")))
	for item in entry.get("png", []):
		if not str(item.get("name", "")).begins_with("fonts/"):  # bitmap font pages: loaded with their .fnt
			images.append(resolveAsset(item.get("name", "")))
	for item in entry.get("spine", []):
		spines.append(resolveAsset(item.get("name", "")))
	for item in entry.get("json", []):
		layouts.append(layoutOf(item.get("name", "")))
	info.addResource(ResourceInfo.SHEET, sheets)
	info.addResource(ResourceInfo.IMAGE, images)
	info.addResource(ResourceInfo.SPINE, spines)
	info.addResource(ResourceInfo.CCS_JSON, layouts)


func _getResMg() -> Dictionary:
	if not _resMgLoaded:
		_resMgLoaded = true
		var path := GC.marketPath("resMg.json")
		if FileAccess.file_exists(path):
			var data = JSON.parse_string(FileAccess.get_file_as_string(path))
			_resMg = data if data is Dictionary else {}
	return _resMg


# ──────────────────────── path helpers ────────────────────────

## a client path ("texture/sheet/x.png") -> res:// file, market first then common ("" when the build has none)
static func resolveAsset(rel: String) -> String:
	if rel == "":
		return ""
	for p in [GC.marketPath(rel), "res://assets/common/" + rel]:
		if ResourceLoader.exists(p):
			return p
	return ""


## Sound paths are Cocos-relative ("sound/sound/x.mp3"), resolved like Sound._stream
static func resolveSound(rel: String) -> String:
	return resolveAsset(rel)


## "content/inbox/MailPopup.json" -> res://scenes/content/inbox/MailPopup.tscn ("" when not converted)
static func layoutOf(rel: String) -> String:
	if not rel.begins_with("content/") or not rel.ends_with(".json"):
		return ""
	var p := "res://scenes/" + rel.trim_suffix(".json") + ".tscn"
	return p if ResourceLoader.exists(p) else ""


## the skeleton of a spine atlas (<name>.spine-json next to it, build_assets), "" when missing
static func spineSkeletonOf(atlas: String) -> String:
	if atlas == "" or not atlas.ends_with(".atlas"):
		return ""
	var p := atlas.get_basename() + ".spine-json"
	return p if ResourceLoader.exists(p) else ""


## a text sheet png of the build language -> the current language's (Localization.replaceTextSheet)
static func localizeSheet(png: String) -> String:
	if not png.get_file().begins_with("text-"):
		return png
	Localization.getTextSheetLanguage()
	var folder: String = Localization._sheetFramesFolder(png)
	var newFolder: String = Localization._textSheetFolders.get(folder, "")
	if newFolder == "":
		return png
	var p := newFolder.trim_suffix("/").get_base_dir().trim_suffix("/frames") + "/" + newFolder.trim_suffix("/").get_file() + ".png"
	return p if ResourceLoader.exists(p) else png


# ──────────────────────── loading ────────────────────────

## true when a screen's resources still have to be loaded (the LoaderScene is shown)
func needLoading(info: ResourceInfo) -> bool:
	if not enabled or info == null:
		return false
	return not isLoaded(info)


func isLoaded(info: ResourceInfo) -> bool:
	for p in info.getFiles():
		if not isCached(p):
			return false
	for atlas in info.getSpines():
		if not _spineKeys.has(atlas):
			return false
	return true


func isCached(path: String) -> bool:
	return _cache.has(path) or _failed.has(path)


func getCached(path: String) -> Resource:
	return _cache.get(path)


## threaded requests for the files not loaded yet. Only MAX_IN_FLIGHT at a time: every texture is uploaded on the
## main thread when its load ends (gl_compatibility), all of them at once would freeze the screen for seconds.
## front: the loading screen's files go before a background preload's.
func request(files: PackedStringArray, front := false) -> void:
	var add: Array = []
	for p in files:
		if isCached(p) or _requested.has(p):
			continue
		if _queued.has(p):
			if not front:
				continue
			_queue.erase(p)
		_queued[p] = true
		add.append(p)
	_queue = add + _queue if front else _queue + add
	_pump()


## the background loading of a screen's files (the lobby while the player logs in): no loading screen, the GameLoop
## takes the files in as they end
func preloadScreen(screen_id: int) -> void:
	if not enabled:
		return
	request(getResourcesForScene(screen_id).getFiles())
	if not ScreenMgr.hasFunction(PUMP_KEY):
		ScreenMgr.addFunction(PUMP_KEY, func(_dt: float):
			_pump()
			if _queue.is_empty() and _requested.is_empty():
				ScreenMgr.removeFunction(PUMP_KEY))


## the ended loads into the cache, then the next queued files requested
func _pump() -> void:
	for p in _requested.keys():
		match ResourceLoader.load_threaded_get_status(p):
			ResourceLoader.THREAD_LOAD_IN_PROGRESS:
				pass
			ResourceLoader.THREAD_LOAD_LOADED:
				var r := ResourceLoader.load_threaded_get(p)
				_requested.erase(p)
				if r:
					_cache[p] = r
				else:
					_failed[p] = true
			_:
				_requested.erase(p)
				_failed[p] = true
				push_warning("ResourceManager: cannot load %s" % p)
	while _requested.size() < MAX_IN_FLIGHT and not _queue.is_empty():
		var p: String = _queue.pop_front()
		_queued.erase(p)
		if isCached(p):
			continue
		var status := ResourceLoader.load_threaded_get_status(p)
		if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS or status == ResourceLoader.THREAD_LOAD_LOADED:
			_requested[p] = true  # someone else's request: taken like ours
		elif ResourceLoader.load_threaded_request(p) == OK:
			_requested[p] = true
		else:
			_failed[p] = true


## sum of the files' progress (0..files.size()); ended files are taken into the cache
func poll(files: PackedStringArray) -> float:
	_pump()
	var done := 0.0
	var progress := []
	for p in files:
		if isCached(p):
			done += 1.0
		elif _requested.has(p) and ResourceLoader.load_threaded_get_status(p, progress) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			done += float(progress[0]) if not progress.is_empty() else 0.0
		elif not _requested.has(p) and not _queued.has(p):
			request(PackedStringArray([p]), true)
	return done


## a spine's skeleton data (SpineUtils.create shares it): false while its files are still loading
func buildSpine(atlas: String) -> bool:
	if _spineKeys.has(atlas):
		return true
	var skel := spineSkeletonOf(atlas)
	if not isCached(atlas) or not isCached(skel):
		return false
	var key := atlas + "|" + skel
	if not SpineUtils._dataCache.has(key) and _cache.has(atlas) and _cache.has(skel):
		var data := SpineSkeletonDataResource.new()
		data.atlas_res = _cache[atlas]
		data.skeleton_file_res = _cache[skel]
		SpineUtils._dataCache[key] = data
	_spineKeys[atlas] = key
	return true


## ScreenMgr.unloadResourcePrevScene: the files of the screens other than the current one, the next one and the
## first load (and the JS unload_res sheets) leave the cache; their textures are freed once no node uses them
func unloadUnusedResource(current_id: int, next_id: int) -> void:
	if not enabled:
		return
	var keep := {}
	for id in [ScreenMgr.SCREEN_ID.LOGIN, current_id, next_id]:
		if id >= 0:
			for p in getResourcesForScene(id).getFiles():
				keep[p] = true
	for p in ResourceLists.unload_res():
		keep[p] = true
	for p in _cache.keys():
		if not keep.has(p):
			_cache.erase(p)
	for atlas in _spineKeys.keys():
		if not keep.has(atlas):
			SpineUtils._dataCache.erase(_spineKeys[atlas])
			_spineKeys.erase(atlas)


## test helper: forget everything loaded (the next screen change loads again)
func clearCache() -> void:
	for atlas in _spineKeys:
		SpineUtils._dataCache.erase(_spineKeys[atlas])
	_spineKeys.clear()
	_cache.clear()
	_failed.clear()
	_queue.clear()
	_queued.clear()
	_infos.clear()
