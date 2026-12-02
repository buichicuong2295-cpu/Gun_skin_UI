## Sound (autoload) — ported from src/base/Sound.js (Sound.music / Sound.sfx controllers)
## JS Sound.playSoundEffect(soundEffects.button_click) -> Sound.playSoundEffect(SoundEffects.button_click)
## Paths are Cocos-relative ("sound/sound/x.mp3"), resolved market-first (res_<mk>/ then res/) like the search paths.
## Settings: SFX_VOL_SCALE / SFX_ENABLED, BGM_VOL_SCALE / BGM_ENABLED in UserData (same keys as JS).
extends Node

const SFX_POOL := 12

class Controller:
	var prefix := ""
	var volume := 1.0
	var volumeScale := 1.0
	var isEnabled := true
	var currMusic := ""

	func _init(p: String) -> void:
		prefix = p

	func finalVolume() -> float:
		return volumeScale * volume

	func loadSetting() -> void:
		volumeScale = UserData.getNumberFromKey(prefix + "VOL_SCALE", volumeScale)
		isEnabled = UserData.getBoolFromKey(prefix + "ENABLED", isEnabled)

	func saveSetting() -> void:
		UserData.setNumberFromKey(prefix + "VOL_SCALE", volumeScale)
		UserData.setBoolFromKey(prefix + "ENABLED", isEnabled)

var music := Controller.new("BGM_")
var sfx := Controller.new("SFX_")
var _lastMusic := ""

var _musicPlayer: AudioStreamPlayer
var _sfxPlayers: Array[AudioStreamPlayer] = []
var _streams: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_musicPlayer = AudioStreamPlayer.new()
	add_child(_musicPlayer)
	for i in SFX_POOL:
		var p := AudioStreamPlayer.new()
		add_child(p)
		# a finished effect lets its stream go (ResourceManager.releaseStaticCaches can free the previous screen's sounds)
		p.finished.connect(func(): p.stream = null)
		_sfxPlayers.append(p)
	loadSetting()


## Sound.playSoundEffect: skipped when the SFX volume is <= 5%. Returns the player id or -1.
func playSoundEffect(sound_path: String, is_loop: bool = false, pitch: float = 1.0) -> int:
	if sfx.volumeScale <= 0.05 or not sfx.isEnabled:
		return -1
	var stream := _stream(sound_path, is_loop)
	if stream == null:
		return -1
	var idx := _freeSfxPlayer()
	var p := _sfxPlayers[idx]
	p.stream = stream
	p.pitch_scale = pitch  # players are reused: always set it, the normal 1.0 included
	p.volume_db = linear_to_db(maxf(sfx.finalVolume(), 0.0001))
	p.play()
	return idx


func stopEffect(id: int) -> void:
	if id >= 0 and id < _sfxPlayers.size():
		_sfxPlayers[id].stop()


func stopAllEffects() -> void:
	for p in _sfxPlayers:
		p.stop()
		p.stream = null


## Sound.playMusic: remembers the previous track for playLastMusic
func playMusic(music_path: String, is_loop: bool = true) -> void:
	_lastMusic = music.currMusic
	stopMusic()
	music.currMusic = music_path
	if music.volumeScale <= 0 or not music.isEnabled:
		return
	var stream := _stream(music_path, is_loop)
	if stream == null:
		return
	_musicPlayer.stream = stream
	_musicPlayer.volume_db = linear_to_db(maxf(music.finalVolume(), 0.0001))
	_musicPlayer.play()


func playLastMusic() -> void:
	if _lastMusic != "":
		stopMusic()
		playMusic(_lastMusic, true)


func stopMusic() -> void:
	_musicPlayer.stop()


func loadSetting() -> void:
	music.loadSetting()
	sfx.loadSetting()
	_applyVolumes()


## setVolumeScale(value): 0 disables, saved immediately
func setSFXVolumeScale(value: float) -> void:
	sfx.volumeScale = value
	sfx.isEnabled = value > 0
	sfx.saveSetting()
	_applyVolumes()


func setBGMVolumeScale(value: float) -> void:
	music.volumeScale = value
	music.isEnabled = value > 0
	music.saveSetting()
	_applyVolumes()
	if music.isEnabled and not _musicPlayer.playing and music.currMusic != "":
		playMusic(music.currMusic)
	elif not music.isEnabled:
		stopMusic()


# ──────────────────────── Private ────────────────────────

func _applyVolumes() -> void:
	if _musicPlayer:
		_musicPlayer.volume_db = linear_to_db(maxf(music.finalVolume(), 0.0001))


func _freeSfxPlayer() -> int:
	for i in _sfxPlayers.size():
		if not _sfxPlayers[i].playing:
			return i
	return 0


func _stream(sound_path: String, is_loop: bool) -> AudioStream:
	var key := sound_path + ("|loop" if is_loop else "")
	if _streams.has(key):
		return _streams[key]
	var res_path := ""
	for p in [GC.marketPath(sound_path), "res://assets/common/" + sound_path]:
		if ResourceLoader.exists(p):
			res_path = p
			break
	if res_path == "":
		return null
	var s := (load(res_path) as AudioStream)
	if s and is_loop:
		s = s.duplicate()
		if s is AudioStreamMP3:
			(s as AudioStreamMP3).loop = true
		elif s is AudioStreamOggVorbis:
			(s as AudioStreamOggVorbis).loop = true
	_streams[key] = s
	return s
