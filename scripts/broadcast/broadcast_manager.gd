## BroadcastManager — ported from src/game/broadcast/BroadcastManager.js
## Queue of BroadcastData; the BroadcastLayer on screen pulls one every `interval` seconds.
class_name BroadcastManager
extends RefCounted

static var _inst: BroadcastManager = null

var _broadcastLayer: Node = null
var _broadcasts: Array = []
var _interval := 5.0
var _lastBroadCastTime := 0.0


static func getInstance() -> BroadcastManager:
	if _inst == null:
		_inst = BroadcastManager.new()
	return _inst


func setBroadcastLayer(layer: Node) -> void:
	_broadcastLayer = layer


func getBroadcastLayer() -> Node:
	return _broadcastLayer if is_instance_valid(_broadcastLayer) else null


func addBroadcast(broadcast: BroadcastData) -> void:
	if broadcast:
		_broadcasts.append(broadcast)


func getBroadcast() -> BroadcastData:
	return _broadcasts.pop_front() if not _broadcasts.is_empty() else null


func setInterval(interval: float) -> void:
	_interval = interval


func getInterval() -> float:
	return _interval


func canBroadcast() -> bool:
	return Time.get_unix_time_from_system() - _lastBroadCastTime > _interval


func broadcast() -> void:
	_lastBroadCastTime = Time.get_unix_time_from_system()


func broadcast_msg(msg: String) -> void:
	var layer := getBroadcastLayer()
	if layer:
		layer.broadcast(msg, -1)
