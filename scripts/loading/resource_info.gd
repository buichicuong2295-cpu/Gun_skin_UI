## ResourceInfo — ported from src/game/loading/logic/ResourceInfo.js
## The resources a screen loads before it runs (LoaderScene): sheets (res:// png of a plist sheet), sounds (Cocos-relative
## "sound/..." paths, resolved like Sound: market first, then common), and the web build's extra file types that
## res_<mk>/resMg.json lists per screen (loose images, spines, ccs layouts). getFiles() gives the res:// files to load.
## The LoaderJS group of the JS (lazy script files) has no Godot counterpart: scripts are always loaded.
class_name ResourceInfo
extends RefCounted

const SHEET := "sheet"
const IMAGE := "image"
const CCS_JSON := "ccs_json"
const SPINE := "spine"
const SOUND := "sound"

## type -> Array of names (SHEET / IMAGE / SPINE / CCS_JSON: res:// paths, SOUND: Cocos-relative)
var _resourcesByType: Dictionary = {}


func _init(sheets: Array = [], sounds: Array = []) -> void:
	if not sheets.is_empty():
		setResource(SHEET, sheets)
	if not sounds.is_empty():
		setResource(SOUND, sounds)


func setResource(type: String, names: Array) -> void:
	var list: Array = []
	for n in names:
		if n is String and n != "" and not list.has(n):
			list.append(n)
	_resourcesByType[type] = list


func addResource(type: String, names: Array) -> void:
	var list: Array = _resourcesByType.get(type, [])
	for n in names:
		if n is String and n != "" and not list.has(n):
			list.append(n)
	_resourcesByType[type] = list


## concatResources: the other info's resources added (no duplicates)
func concatResources(other: ResourceInfo) -> ResourceInfo:
	if other:
		for type in other._resourcesByType:
			addResource(type, other._resourcesByType[type])
	return self


func getResources(type: String) -> Array:
	return _resourcesByType.get(type, [])


func getSheets() -> Array:
	return getResources(SHEET)


func getSounds() -> Array:
	return getResources(SOUND)


func getLength() -> int:
	return getFiles().size()


## every res:// file to load: the sheet pngs (a text sheet: the current language's), the sounds, the images, both files
## of a spine (atlas + skeleton) and the layouts; files missing from the build are left out
func getFiles() -> PackedStringArray:
	var out := PackedStringArray()
	for p in getSheets():
		_addFile(out, ResourceManager.localizeSheet(p))
	for p in getResources(IMAGE):
		_addFile(out, p)
	for p in getSounds():
		_addFile(out, ResourceManager.resolveSound(p))
	for p in getResources(SPINE):
		var skel := ResourceManager.spineSkeletonOf(p)
		if skel != "":
			_addFile(out, p)
			_addFile(out, skel)
	for p in getResources(CCS_JSON):
		_addFile(out, p)
	return out


## the spines' atlas files (each one's skeleton data is built after its files are loaded)
func getSpines() -> Array:
	return getResources(SPINE).filter(func(p): return ResourceManager.spineSkeletonOf(p) != "")


static func _addFile(out: PackedStringArray, p: String) -> void:
	if p != "" and not out.has(p) and ResourceLoader.exists(p):
		out.append(p)
