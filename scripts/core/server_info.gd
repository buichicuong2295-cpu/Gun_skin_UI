## ServerInfo — ported from src/game/loading/logic/ServerInfo.js
## Reads market server_config.json, asks the balancer (HTTP) for ip/port, falls back to static addresses.
class_name ServerInfo
extends RefCounted

const DEFAULT_ADDRESS := {"ip": "127.0.0.1", "port": 1101}
const TIMEOUT_SEC := 30
const MAX_REQUESTS := 1

var balancers: Array = []
var addresses: Array = []
var quickplay: Variant = null
var index: int = 0
var countRequests: int = 0
var _isLoadDataFinished := false
var _lastTimeReload: int = 0
var _onFinish: Callable
var _http: HTTPRequest = null


func loadConfig(http_parent: Node) -> void:
	var data = JSON.parse_string(FileAccess.get_file_as_string(GC.marketPath("config/json/server_config.json")))
	if not (data is Dictionary) or not data.has("servers"):
		push_error("ServerInfo: invalid server_config.json")
		return
	var server: Dictionary = data["servers"][GC.SERVER_ID]
	var web := OS.has_feature("web")
	balancers = server.get("balancersH5" if web else "balancers", [])
	addresses = server.get("addressesH5" if web else "addresses", []).duplicate(true)
	_http = HTTPRequest.new()
	_http.timeout = TIMEOUT_SEC
	http_parent.add_child(_http)
	_http.request_completed.connect(_on_request_completed)


func getAddress() -> Dictionary:
	return addresses[0] if not addresses.is_empty() else DEFAULT_ADDRESS


func isLoadDataFinished() -> bool:
	return _isLoadDataFinished


func expired() -> bool:
	return (Time.get_ticks_msec() / 60000) - _lastTimeReload > GC.SERVER_INFO_EXP


func resetIndex() -> void:
	index = 0


## local server: no balancer
func reloadData(on_finish: Callable = Callable()) -> void:
	_lastTimeReload = Time.get_ticks_msec() / 60000
	_isLoadDataFinished = false
	if on_finish.is_valid():
		_onFinish = on_finish
	if GC.isLocal() or index < 0 or index >= balancers.size():
		_finish()
		return
	countRequests += 1
	var url: String = balancers[index] + "&device=" + OS.get_unique_id()
	print("[ServerInfo] balancer ", url)
	if _http.request(url) != OK:
		_on_failed()


func _on_request_completed(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if result == HTTPRequest.RESULT_SUCCESS and code == 200:
		# balancer may answer with an HTML page (sandbox does) -> treat as failure, like JS's silent catch
		var json := JSON.new()
		var data = json.data if json.parse(body.get_string_from_utf8()) == OK else null
		if data is Dictionary and data.has("ip"):
			print("[ServerInfo] balancer data: ", data)
			addresses.push_front({"ip": data["ip"], "port": int(data["port"])})
			quickplay = data.get("quickplay")
			_finish()
			return
	_on_failed()


func _on_failed() -> void:
	push_warning("[ServerInfo] balancer failed, retry")
	if countRequests >= MAX_REQUESTS:
		index += 1
		countRequests = 0
	reloadData()


func _finish() -> void:
	_isLoadDataFinished = true
	if _onFinish.is_valid():
		var cb := _onFinish
		_onFinish = Callable()
		cb.call()
