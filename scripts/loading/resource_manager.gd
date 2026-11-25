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
## (2: test_perf boot, 3 runs each: frames > 33 ms 4-11 -> 1, p99 25-70 -> 9-12 ms, the loading ~300 ms longer;
## every texture ends with an upload on the main thread, fewer loads in flight = fewer uploads in the same frame)
const MAX_IN_FLIGHT := 2
const PUMP_KEY := "ResourceManager.preload"

static var _instance: ResourceManager = null

var _infos: Dictionary = {}  # screen id -> ResourceInfo
var _cache: Dictionary = {}  # res:// path -> Resource
var _requested: Dictionary = {}  # res:// path -> true (threaded request sent, not taken yet)
var _queue: Array = []  # res:// paths waiting for a loading slot
var _queued: Dictionary = {}  # path -> true (in _queue)
## spine atlases waiting for their page pngs: atlas path -> true. An atlas is loaded on the main thread once its
## pages are in: spine-godot's atlas loader run in a worker thread (load_threaded_request) leaves its page textures
## referenced after the atlas is freed (~19 MB of room / baucua spine pages stayed in VRAM for the app's life);
## the pages themselves load threaded, the main-thread load(atlas) then only parses the atlas text.
var _atlasWaiting: Dictionary = {}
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
	if PrototypeQA.enabled() and screen_id in [ScreenMgr.SCREEN_ID.LOGIN, ScreenMgr.SCREEN_ID.LOBBY]:
		return ResourceInfo.new()
	if screen_id == ScreenMgr.SCREEN_ID.EVENT_27:  # Event27ThemeUtils.getResources: the current theme's sheet
		return _withResMg(ResourceInfo.new(_event27Sheets(), ResourceLists.sound_bubble_shark()), "")
	if _infos.has(screen_id):
		return _infos[screen_id]
	var info := _createResources(screen_id)
	_dropForeignLayouts(info, screen_id)
	_infos[screen_id] = info
	return info


## The layouts (CCS_JSON) of a group that use another screen's sheets are not preloaded: a loaded PackedScene keeps
## every texture it uses, so the first load's content/room/RoomScreen.tscn + GuiLevelUp.tscn would keep the room boards
## (board-0/1/2, pegasus: ~67 MB of VRAM) loaded in every screen, the lobby's JackpotCrab the room's tornado sheet
## (in the JS a json layout holds no texture: the sheets go with their screen). They load when shown.
## "Another screen's sheet": in some screen group's sheets but neither in this group nor in the first load.
func _dropForeignLayouts(info: ResourceInfo, screen_id: int) -> void:
	var layouts := info.getResources(ResourceInfo.CCS_JSON)
	if layouts.is_empty():
		return
	var own := {}
	for sheet in info.getSheets():
		own[sheet] = true
	if screen_id != ScreenMgr.SCREEN_ID.LOGIN:
		for sheet in _rawSheets(ScreenMgr.SCREEN_ID.LOGIN):
			own[sheet] = true
	var groupSheets := _allGroupSheets()
	var kept: Array = []
	for layout in layouts:
		var foreign := false
		for sheet in layoutSheets(layout):
			if groupSheets.has(sheet) and not own.has(sheet):
				foreign = true
				break
		if not foreign:
			kept.append(layout)
	info.setResource(ResourceInfo.CCS_JSON, kept)


var _rawSheetsById: Dictionary = {}  # screen id -> sheets of its group (before the layout filter)
var _groupSheets: Dictionary = {}  # sheet png -> true: the sheets of every screen group
var _layoutSheets: Dictionary = {}  # layout path -> Array of sheet pngs


func _rawSheets(screen_id: int) -> Array:
	if not _rawSheetsById.has(screen_id):
		_rawSheetsById[screen_id] = _createResources(screen_id).getSheets() if screen_id != ScreenMgr.SCREEN_ID.EVENT_27 else []
	return _rawSheetsById[screen_id]


func _allGroupSheets() -> Dictionary:
	if _groupSheets.is_empty():
		for id in ScreenMgr.SCREEN_ID.values():
			for sheet in _rawSheets(id):
				_groupSheets[sheet] = true
	return _groupSheets


## the sheet pngs a layout's frames come from (<dir>/frames/<sheet>/<frame>.tres -> <dir>/<sheet>.png), sub-scenes
## included; read from the .tscn's ext_resource lines (nothing loaded)
func layoutSheets(layout: String, seen: Dictionary = {}) -> Array:
	if _layoutSheets.has(layout):
		return _layoutSheets[layout]
	if seen.has(layout):
		return []
	seen[layout] = true
	var out := {}
	var text := FileAccess.get_file_as_string(layout)
	var re := RegEx.create_from_string("\\[ext_resource[^\\]]*path=\"([^\"]+)\"")
	for m in re.search_all(text):
		var path := m.get_string(1)
		if path.ends_with(".tscn"):
			for sheet in layoutSheets(path, seen):
				out[sheet] = true
			continue
		var i := path.rfind("/frames/")
		if i < 0:
			continue
		var stem := path.substr(i + 8).get_slice("/", 0)
		out[path.substr(0, i) + "/" + stem + ".png"] = true
	_layoutSheets[layout] = out.keys()
	return _layoutSheets[layout]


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
		var lobby := _withResMg(ResourceInfo.new(ResourceLists.res_menu(), ResourceLists.sound_menu()), "2")
		lobby.addResource(ResourceInfo.CCS_JSON, [Ccs.MenuLayer])  # LobbyLayer's own layout (not in resMg.json)
		return lobby
	if screen_id == S.ROOM_NORMAL:
		return _withRoomUi(_withResMg(ResourceInfo.new(ResourceLists.res_freemode(), ResourceLists.sound_freemode()), "22"))
	if screen_id == S.ROOM_VIP:
		return _withRoomUi(_withResMg(ResourceInfo.new(ResourceLists.res_room_vip(), ResourceLists.sound_freemode()), "23"))
	if screen_id == S.ROOM_VIP_ROYAL:
		return _withRoomUi(_withResMg(ResourceInfo.new(ResourceLists.res_room_vip(), ResourceLists.sound_freemode()), "24"))
	if screen_id == S.ROOM_AQUARIUM:
		return _withRoomUi(_withResMg(ResourceInfo.new(ResourceLists.res_room_aquarium(), ResourceLists.sound_aquarium()), "25"))
	if screen_id == S.ROOM_DRAGON_PALACE:
		return _withRoomUi(_withResMg(ResourceInfo.new(ResourceLists.res_room_dragon_palace(),
			ResourceLists.sound_dragon_palace()), "26"))
	if screen_id == S.LATCA:
		return _withResMg(ResourceInfo.new(ResourceLists.res_latca(), ResourceLists.sound_latca()), "5")
	if screen_id == S.BINGO:  # ResourceManager ctor: VN adds the bingo number voices
		var sounds := ResourceLists.sound_bingo()
		if GC.DEFAULT_LANGUAGE == LangsConfig.VN:
			sounds += ResourceLists.sound_bingo_number()
		return _withResMg(ResourceInfo.new(ResourceLists.res_bingo(), sounds), "99")
	if screen_id == S.WHEEL:
		return _withResMg(ResourceInfo.new(ResourceLists.res_wheel(), ResourceLists.sound_wheel()), "13")
	if screen_id == S.POKER:
		return _withResMg(ResourceInfo.new(ResourceLists.res_poker(), ResourceLists.sound_poker()), "21")
	if screen_id == S.EVENT_28 or screen_id == S.EVENT_37:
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


## a room's level-up UI (GuiLevelUp, UnlockGunPopup + its gun, the popup's local pngs): loaded with the room, not on
## the first level up in the middle of play (~30 ms on a PC, a visible hitch on a phone)
func _withRoomUi(info: ResourceInfo) -> ResourceInfo:
	info.addResource(ResourceInfo.CCS_JSON, [Res.GLevelUp, UnlockGunPopup.CCS, UnlockGunPopup.GUN_CCS])
	info.addResource(ResourceInfo.IMAGE, [Res.popup_unlock_gun_1, Res.popup_unlock_gun_2])
	# the jelly boss (Megalot): its board layout and spines were loaded when it swam in (~60 ms on a PC, 150-220 ms on
	# a Galaxy A10, the 617 KB skeleton the most of it)
	info.addResource(ResourceInfo.CCS_JSON, [Megalot.CCS])
	info.addResource(ResourceInfo.SPINE, [Res.spine_Megalot, Res.spine_MegalotGacha])
	return info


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
		layouts.append(ccsLayoutOf(item.get("name", "")))  # the converted layout the views build (Ccs.X)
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


## "content/inbox/MailPopup.json" -> res://scenes/ccs/game/inbox/MailPopup.tscn: the Ccs.X twin of layoutOf, the one
## BaseNode.syncAllChild(Ccs.X) loads ("" when there is none)
static func ccsLayoutOf(rel: String) -> String:
	if not rel.begins_with("content/") or not rel.ends_with(".json"):
		return ""
	var p := "res://scenes/ccs/game/" + rel.trim_prefix("content/").trim_suffix(".json") + ".tscn"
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
		if isCached(p) or _requested.has(p) or _atlasWaiting.has(p):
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
			if _queue.is_empty() and _requested.is_empty() and _atlasWaiting.is_empty():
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
	for atlas in _atlasWaiting.keys():
		if _atlasPages(atlas).all(func(x): return isCached(x)):
			_atlasWaiting.erase(atlas)
			_loadAtlas(atlas)
	while _requested.size() < MAX_IN_FLIGHT and not _queue.is_empty():
		var p: String = _queue.pop_front()
		_queued.erase(p)
		if isCached(p):
			continue
		if p.ends_with(".atlas"):  # the pages threaded first, the atlas on the main thread (see _atlasWaiting)
			var pending: Array = _atlasPages(p).filter(func(x): return not isCached(x))
			if pending.is_empty():
				_loadAtlas(p)
				continue
			_atlasWaiting[p] = true
			var add: Array = []
			for page in pending:
				if not _requested.has(page) and not _queued.has(page):
					_queued[page] = true
					add.append(page)
			_queue = add + _queue
			continue
		var status := ResourceLoader.load_threaded_get_status(p)
		if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS or status == ResourceLoader.THREAD_LOAD_LOADED:
			_requested[p] = true  # someone else's request: taken like ours
		elif ResourceLoader.load_threaded_request(p) == OK:
			_requested[p] = true
		else:
			_failed[p] = true


## the page pngs a spine atlas uses (its lines ending in .png), next to it
static var _atlasPagesCache: Dictionary = {}  # atlas path -> its page pngs


static func _atlasPages(atlas: String) -> Array:
	if _atlasPagesCache.has(atlas):
		return _atlasPagesCache[atlas]
	var out: Array = []
	for line in FileAccess.get_file_as_string(atlas).split("\n"):
		var name := line.strip_edges()
		if name.ends_with(".png"):
			var page := atlas.get_base_dir().path_join(name)
			if ResourceLoader.exists(page):
				out.append(page)
	_atlasPagesCache[atlas] = out
	return out


func _loadAtlas(atlas: String) -> void:
	var r := load(atlas)
	if r:
		_cache[atlas] = r
	else:
		_failed[atlas] = true


## sum of the files' progress (0..files.size()); ended files are taken into the cache. A file still loading counts
## below 1: its progress is already 1.0 while the loader ends it (busy CPU: for frames), and the loading screen
## ends at files.size() = every file cached
func poll(files: PackedStringArray) -> float:
	_pump()
	var done := 0.0
	var progress := []
	for p in files:
		if isCached(p):
			done += 1.0
		elif _requested.has(p) and ResourceLoader.load_threaded_get_status(p, progress) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			done += minf(float(progress[0]), 0.99) if not progress.is_empty() else 0.0
		elif not _requested.has(p) and not _queued.has(p) and not _atlasWaiting.has(p):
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
	releaseStaticCaches()


# ──────────────────────── static caches ────────────────────────

## caches registered by their owners (addReleasableCache): key -> RefCounted, emptied of the unused entries on a
## screen change like the built-in ones (SpineUtils / CCParticleSystem / AsyncSprite / Sound)
static var _releasable: Array = []


## a static cache (Dictionary of key -> Resource / RefCounted) whose entries nothing else uses are dropped on each
## screen change (the LoaderScene). One call per dictionary, e.g. in the owner's loadConfig.
static func addReleasableCache(cache: Dictionary) -> void:
	for c in _releasable:
		if is_same(c, cache):
			return
	_releasable.append(cache)


## the static caches' entries that only the cache still holds leave it (their textures / skeletons / streams are
## freed); the ones in use (a node of the screen, another cache) stay. `keep`: keys never dropped.
## Returns the number of entries dropped.
static func releaseUnused(cache: Dictionary, keep: Dictionary = {}) -> int:
	var refs := {}
	for k in cache.keys():
		if keep.has(k):
			continue
		var v = cache[k]
		if v is RefCounted:
			refs[k] = weakref(v)
		elif v != null:  # a plain value (no memory behind it): stays
			continue
		v = null  # no local reference left behind
		cache.erase(k)  # a null (missing file) goes too: looked up again on the next use
	var dropped := 0
	for k in refs:
		var o = (refs[k] as WeakRef).get_ref()
		if o != null:
			cache[k] = o
		else:
			dropped += 1
	return dropped


## SpineUtils' skeleton data (except the screen groups' ones built here), particle textures, URL pictures, sound
## streams and the registered caches: the entries no node uses any more are dropped (ScreenMgr.unloadResourcePrevScene
## frees the previous screen's textures the same way in the JS)
func releaseStaticCaches() -> void:
	var spineKeep := {}
	for atlas in _spineKeys:
		spineKeep[_spineKeys[atlas]] = true
	var n := releaseUnused(SpineUtils._dataCache, spineKeep)
	n += releaseUnused(CCParticleSystem._texCache)
	n += releaseUnused(AsyncSprite._memory)
	var sound := (Engine.get_main_loop() as SceneTree).root.get_node_or_null("Sound")
	if sound and "_streams" in sound:
		n += releaseUnused(sound._streams)
	for c in _releasable:
		n += releaseUnused(c)
	if n > 0:
		print("[ResourceManager] released %d unused cached resources" % n)


## test helper: forget everything loaded (the next screen change loads again)
func clearCache() -> void:
	for atlas in _spineKeys:
		SpineUtils._dataCache.erase(_spineKeys[atlas])
	_spineKeys.clear()
	_cache.clear()
	_failed.clear()
	_queue.clear()
	_queued.clear()
	_atlasWaiting.clear()
	_infos.clear()
	_rawSheetsById.clear()
	_groupSheets.clear()
