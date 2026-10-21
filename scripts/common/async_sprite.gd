## AsyncSprite — fr.AsyncSprite: a picture loaded from a URL, cached on disk (user://image_cache) like the client's
## SocialConfig store path. Calls on_finish(ok) when done. Shows nothing until loaded.
class_name AsyncSprite
extends TextureRect

const CACHE_DIR := "user://image_cache"

static var _memory: Dictionary = {}  # url -> Texture2D

var _onFinish: Callable = Callable()
var _url := ""
var _http: HTTPRequest = null


static func create(sz: Vector2, on_finish: Callable = Callable()) -> AsyncSprite:
	var s := AsyncSprite.new()
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	s.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	s.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	s.size = sz
	s.pivot_offset = sz * 0.5
	s._onFinish = on_finish
	return s


## updatePath(url): memory cache -> disk cache -> download
func updatePath(url: String) -> void:
	_url = url
	if url == "":
		_finish(false)
		return
	if _memory.has(url):
		texture = _memory[url]
		_finish(true)
		return
	var file := _cachePath(url)
	if FileAccess.file_exists(file):
		var tex := _decode(FileAccess.get_file_as_bytes(file))
		if tex:
			_memory[url] = tex
			texture = tex
			_finish(true)
			return
	if not is_inside_tree():  # an HTTPRequest needs the tree: load once added (the latest url only)
		tree_entered.connect(func():
			if _url == url:
				updatePath(url), CONNECT_ONE_SHOT)
		return
	if _http == null:
		_http = HTTPRequest.new()
		_http.timeout = 25
		add_child(_http)
		_http.request_completed.connect(_onCompleted)
	_http.cancel_request()
	if _http.request(url) != OK:
		_finish(false)


func _onCompleted(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS or code < 200 or code >= 300:
		_finish(false)
		return
	var tex := _decode(body)
	if tex == null:
		_finish(false)
		return
	DirAccess.make_dir_recursive_absolute(CACHE_DIR)
	var f := FileAccess.open(_cachePath(_url), FileAccess.WRITE)
	if f:
		f.store_buffer(body)
	_memory[_url] = tex
	texture = tex
	_finish(true)


func _finish(ok: bool) -> void:
	if _onFinish.is_valid():
		_onFinish.call(ok)


static func _cachePath(url: String) -> String:
	return CACHE_DIR.path_join(url.md5_text())


## png / jpg / webp by content
static func _decode(bytes: PackedByteArray) -> Texture2D:
	if bytes.size() < 4:
		return null
	var img := Image.new()
	var err := ERR_FILE_UNRECOGNIZED
	if bytes[0] == 0x89 and bytes[1] == 0x50:
		err = img.load_png_from_buffer(bytes)
	elif bytes[0] == 0xFF and bytes[1] == 0xD8:
		err = img.load_jpg_from_buffer(bytes)
	elif bytes[0] == 0x52 and bytes[1] == 0x49:
		err = img.load_webp_from_buffer(bytes)
	if err != OK:
		return null
	return ImageTexture.create_from_image(img)
