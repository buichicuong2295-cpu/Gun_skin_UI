## The sounds of the forging board: a few choices for a successful piece (rises in pitch with every piece opened) and for a
## miss, all taken from the game's own sound files. The choice is kept in user://forge_sounds.cfg and picked in the CHEAT
## menu ("ÂM THANH GHÉP"), which plays each one when tapped.
extends RefCounted

const FILE := "user://forge_sounds.cfg"
## [label, sound path, pitch used for a miss (success ignores it)]
const SUCCESS := [
	["Mở khoá (hiện tại)", SoundEffects.unlock],
	["Ting chuông", SoundEffects.bingo_ting],
	["Bong bóng", SoundEffects.pop_1],
	["Nhận quà vòng quay", SoundEffects.wheel_get_item],
	["Gom mảnh ghép", SoundEffects.penalty_combine_piece],
	["Xu rơi", SoundEffects.coin_01],
]
const FAIL := [
	["Thua nhẹ (hiện tại)", SoundEffects.lose, 0.8],
	["Boing", SoundEffects.boing, 1.0],
	["Bingo hụt", SoundEffects.bingo_lose_sound, 1.0],
	["Đập trầm", SoundEffects.penalty_body_hit_low, 1.0],
	["Thả rơi", SoundEffects.sfx_drop, 0.9],
]


static func _load(key: String) -> int:
	var file := ConfigFile.new()
	return int(file.get_value("sound", key, 0)) if file.load(FILE) == OK else 0


static func _save(key: String, index: int) -> void:
	var file := ConfigFile.new()
	file.load(FILE)
	file.set_value("sound", key, index)
	file.save(FILE)


static func success_index() -> int:
	return clampi(_load("success"), 0, SUCCESS.size() - 1)


static func fail_index() -> int:
	return clampi(_load("fail"), 0, FAIL.size() - 1)


static func choose_success(index: int) -> void:
	_save("success", index)


static func choose_fail(index: int) -> void:
	_save("fail", index)


## Piece opened: pitch rises from low (1st piece) to high (9th).
static func play_success(opened: int) -> void:
	var pitch := 0.85 + 0.45 * float(clampi(opened, 1, 9) - 1) / 8.0
	Sound.playSoundEffect(SUCCESS[success_index()][1], false, pitch)


static func play_fail() -> void:
	var option: Array = FAIL[fail_index()]
	Sound.playSoundEffect(option[1], false, float(option[2]))
