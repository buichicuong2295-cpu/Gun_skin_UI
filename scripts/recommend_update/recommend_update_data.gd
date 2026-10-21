## RecommendUpdateData — ported from src/game/recommend-update/data/RecommendUpdateData.js
## The server's answer to RECOMMEND_UPDATE (DETECT after login): a newer client exists, the store link, forced or not.
class_name RecommendUpdateData
extends RefCounted

static var _instance: RecommendUpdateData = null

var _hasNewVersion := false
var _deepLinkUpdate := ""
var _isForce := false


static func getInstance() -> RecommendUpdateData:
	if _instance == null:
		_instance = RecommendUpdateData.new()
	return _instance


func _init() -> void:
	reset()


func clearOnLogin() -> void:
	reset()


func reset() -> void:
	_hasNewVersion = false
	_deepLinkUpdate = ""
	_isForce = false


func hasNewVersion() -> bool:
	return _hasNewVersion


func getDeepLinkUpdate() -> String:
	return _deepLinkUpdate


func setNewVersion(b: bool) -> void:
	_hasNewVersion = b


func setDeepLinkUpdate(link: String) -> void:
	_deepLinkUpdate = link


func setIsForce(b: bool) -> void:
	_isForce = b


func isForced() -> bool:
	return _isForce
