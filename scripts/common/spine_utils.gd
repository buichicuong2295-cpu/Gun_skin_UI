## SpineUtils — create SpineSprite with ICA blend fixes (ported usage of sp.SkeletonAnimation)
class_name SpineUtils
extends RefCounted

static var _multiply_mat: ShaderMaterial = null
static var _screen_mat: CanvasItemMaterial = null
## skeleton data shared by every SpineSprite of the same files (fish spawn all the time)
static var _dataCache: Dictionary = {}

static func create(atlas_path: String, skeleton_path: String) -> SpineSprite:
	var key := atlas_path + "|" + skeleton_path
	var data: SpineSkeletonDataResource = _dataCache.get(key)
	if data == null:
		if not ResourceLoader.exists(atlas_path) or not ResourceLoader.exists(skeleton_path):
			push_warning("SpineUtils: missing %s / %s" % [atlas_path, skeleton_path])
			return null
		data = SpineSkeletonDataResource.new()
		data.atlas_res = load(atlas_path)
		data.skeleton_file_res = load(skeleton_path)
		_dataCache[key] = data
	var sp := SpineSprite.new()
	sp.skeleton_data_res = data
	sp.multiply_material = _get_multiply_material()
	sp.screen_material = _get_screen_material()
	return sp

## UIUtils.createSpine(atlasFile): skeleton next to the atlas (<name>.spine-json from build_assets)
static func createFromAtlas(atlas_path: String) -> SpineSprite:
	return create(atlas_path, atlas_path.get_basename() + ".spine-json")


## res path of a client "texture/spine/..." atlas: market folder first, then common
static func resolveAtlas(rel: String) -> String:
	for base in ["res://assets/markets/%s/" % GC.MARKET, "res://assets/common/"]:
		if ResourceLoader.exists(base + rel):
			return base + rel
	return ""


static func _get_multiply_material() -> ShaderMaterial:
	if _multiply_mat == null:
		_multiply_mat = ShaderMaterial.new()
		_multiply_mat.shader = load("res://shaders/spine_multiply.gdshader")
	return _multiply_mat


## "screen" blend slots render black with the default material (gl_compatibility); Cocos screen
## (ONE, ONE_MINUS_SRC_COLOR) is close to additive: lights / glows of jackpots, wings, gun skins, VIP avatars
static func _get_screen_material() -> CanvasItemMaterial:
	if _screen_mat == null:
		_screen_mat = CanvasItemMaterial.new()
		_screen_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	return _screen_mat
