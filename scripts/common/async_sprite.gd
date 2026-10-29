## AsyncSprite — fr.AsyncSprite: a picture loaded from a URL, cached on disk (user://image_cache) like the client's
## SocialConfig store path. Calls on_finish(ok) when done. Shows nothing until loaded.
class_name AsyncSprite
extends TextureRect

const CACHE_DIR := "user://image_cache"

static var _memory: Dictionary = {}  # url -> Texture2D
# url -> [task id, WeakRef of the sprites waiting]: a disk cache picture is decoded on a worker thread (a 200 px jpg
# ~3 ms on a Galaxy A10: the 20..40 avatars of the jelly boss gacha were one 130 ms frame), the texture made on the
# main thread
static var _diskPending: Dictionary = {}

var _onFinish: Callable = Callable()
var _url := ""
var _http: HTTPRequest = null
var _reqUrl := ""  # the url of the request in flight ("" none): _url may have changed since


static func create(sz: Vector2, on_finish: Callable = Callable()) -> AsyncSprite:
	var s := AsyncSprite.new()
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	s.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	s.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	s.size = sz
	s.pivot_offset = sz * 0.5
	s._onFinish = on_finish
	return s


## updatePath(url): memory cache -> disk cache -> download. A new url drops the old picture and cancels its download
## (on every branch: a late old picture would show over the new one)
func updatePath(url: String) -> void:
	if url != _url:
		texture = null
	_url = url
	if _http and _reqUrl != "" and _reqUrl != url:
		_http.cancel_request()
		_reqUrl = ""
	if url == "":
		_finish(false)
		return
	if _memory.has(url):
		texture = _memory[url]
		_finish(true)
		return
	var file := _cachePath(url)
	if FileAccess.file_exists(file):
		_loadFromDisk(url, file)
		return
	_download(url)


func _loadFromDisk(url: String, file: String) -> void:
	if _diskPending.has(url):
		_diskPending[url][1].append(weakref(self))
		return
	var entry := [-1, [weakref(self)]]
	_diskPending[url] = entry
	entry[0] = WorkerThreadPool.add_task(AsyncSprite._diskTask.bind(url, file), false, "AsyncSprite decode")


## worker thread (static: the sprite may be freed meanwhile)
static func _diskTask(url: String, file: String) -> void:
	AsyncSprite._onDiskDecoded.call_deferred(url, _decodeImage(FileAccess.get_file_as_bytes(file)))


static func _onDiskDecoded(url: String, img: Image) -> void:
	var entry: Array = _diskPending.get(url, [])
	_diskPending.erase(url)
	if entry.is_empty():
		return
	WorkerThreadPool.wait_for_task_completion(entry[0])  # done (this call was its last step): frees the task
	var tex: Texture2D = ImageTexture.create_from_image(img) if img else null
	if tex:
		_memory[url] = tex
	for ref in entry[1]:
		var s: AsyncSprite = (ref as WeakRef).get_ref()
		if s == null or s._url != url:
			continue
		if tex:
			s.texture = tex
			s._finish(true)
		else:
			s._download(url)  # a broken cache file: downloaded again


func _download(url: String) -> void:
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
	if _reqUrl == url:  # already downloading it
		return
	_http.cancel_request()
	_reqUrl = url
	if _http.request(url) != OK:
		_reqUrl = ""
		_finish(false)


func _onCompleted(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	var url := _reqUrl  # cached and shown under the request's url, not _url
	_reqUrl = ""
	var stale := url != _url
	if result != HTTPRequest.RESULT_SUCCESS or code < 200 or code >= 300:
		if not stale:
			_finish(false)
		return
	var tex := _decode(body)
	if tex == null:
		if not stale:
			_finish(false)
		return
	DirAccess.make_dir_recursive_absolute(CACHE_DIR)
	var f := FileAccess.open(_cachePath(url), FileAccess.WRITE)
	if f:
		f.store_buffer(body)
	_memory[url] = tex
	if stale:
		return
	texture = tex
	_finish(true)


func _finish(ok: bool) -> void:
	if _onFinish.is_valid():
		_onFinish.call(ok)


static func _cachePath(url: String) -> String:
	return CACHE_DIR.path_join(url.md5_text())


## png / jpg / webp by content
static func _decode(bytes: PackedByteArray) -> Texture2D:
	var img := _decodeImage(bytes)
	return ImageTexture.create_from_image(img) if img else null


## the Image of png / jpg / webp bytes (thread safe), null when not a picture
static func _decodeImage(bytes: PackedByteArray) -> Image:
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
	return img
