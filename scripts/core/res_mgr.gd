## ResMgr — name-based texture lookup, replacing cc.spriteFrameCache / cc.textureCache lookups by file name
## (UIUtils.loadTexture(img, "emo_11.png", PLIST_TEXTURE), Utility.setSpriteFrame...).
## Index: assets/markets/<mk>/frame_index.json, written by tools/pipeline/build_ui.py:
##   frames: sprite-frame name -> AtlasTexture .tres     files: loose image/font file name -> path
## Market files win over common ones (same order as Cocos search paths res_<mk>/ then res/).
## Text sheet frames (images with text) follow the language: Localization.localizeTexturePath (replaceTextSheet).
class_name ResMgr
extends RefCounted

static var _frames: Dictionary = {}
static var _files: Dictionary = {}
static var _loaded := false
# path -> Texture2D: load() is a cache hit only while something holds the texture. An HtmlText clear()s before it adds
# its <img> again, so the gold icon of a counting board was read from disk every frame (2.5 ms on PC). Entries no
# node uses leave on a screen change (ResourceManager.releaseStaticCaches).
static var _texCache: Dictionary = {}


static func _load() -> void:
	if _loaded:
		return
	_loaded = true
	ResourceManager.addReleasableCache(_texCache)
	var path := GC.marketPath("frame_index.json")
	if not FileAccess.file_exists(path):
		push_error("ResMgr: missing %s (run tools/pipeline/run_all.py)" % path)
		return
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	_frames = data.get("frames", {})
	_files = data.get("files", {})


## cc.spriteFrameCache.getSpriteFrame(name): null when unknown (a text sheet frame: the current language's)
static func getFrame(name: String) -> Texture2D:
	_load()
	var p: String = _frames.get(name, "")
	return _loadTexture(Localization.localizeTexturePath(p)) if p != "" else null


## the build sheet path of a sprite frame (not localized: Localization.localizeTexturePath maps it), fallback if unknown
static func getFrameSourcePath(name: String, fallback: String = "") -> String:
	_load()
	return _frames.get(name, fallback)


static func hasFrame(name: String) -> bool:
	_load()
	return _frames.has(name)


## res:// path of a texture by frame name / file name / path ("" when unknown) — for BBCode [img]
static func getTexturePath(name_or_path: String) -> String:
	if name_or_path.begins_with("res://"):
		return Localization.localizeTexturePath(name_or_path) if ResourceLoader.exists(name_or_path) else ""
	_load()
	var base := name_or_path.get_file()
	return Localization.localizeTexturePath(_frames.get(base, _files.get(base, "")))


## Texture by sprite-frame name, loose file name, or res:// path (PLIST_TEXTURE and LOCAL_TEXTURE alike)
static func getTexture(name_or_path: String) -> Texture2D:
	if name_or_path == "":
		return null
	if name_or_path.begins_with("res://"):
		var lp := Localization.localizeTexturePath(name_or_path)
		if _texCache.has(lp):
			return _texCache[lp]
		return _loadTexture(lp) if ResourceLoader.exists(name_or_path) else null
	# frames with a folder in their name ("latca/fish/17.png") are keyed by the full name, like cc.spriteFrameCache
	var tex := getFrame(name_or_path) if name_or_path.contains("/") else null
	if tex:
		return tex
	var base := name_or_path.get_file()
	tex = getFrame(base)
	if tex:
		return tex
	var p: String = _files.get(base, "")
	return _loadTexture(p) if p != "" else null


static func _loadTexture(path: String) -> Texture2D:
	var tex = _texCache.get(path)
	if tex == null:
		tex = load(path) as Texture2D
		if tex:
			_texCache[path] = tex
	return tex


## Font by file name ("font_default_bold.ttf"), market first
static func getFont(name: String) -> Font:
	_load()
	var p: String = _files.get(name.get_file(), "")
	return load(p) as Font if p != "" else null
