## GuildLeagueTabFish — ported from src/game/guild/view/guild-league/GuildLeagueRankingUserPopup.js (GuildLeagueTabFish)
## A league fish: its icon fitted in the fish frame. Zero-size node, origin = the frame centre.
class_name GuildLeagueTabFish
extends Control

var _imgFrame: TextureRect = null
var _imgFish: TextureRect = null
var _fishId := 0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_imgFrame = TextureRect.new()
	_imgFrame.name = "_imgFrame"
	_imgFrame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_imgFrame.texture = ResMgr.getTexture("guild_league_frame_fish.png")
	if _imgFrame.texture:
		_imgFrame.size = _imgFrame.texture.get_size()
	_imgFrame.position = -_imgFrame.size * 0.5
	add_child(_imgFrame)
	_imgFish = TextureRect.new()
	_imgFish.name = "_imgFish"
	_imgFish.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_imgFrame.add_child(_imgFish)


func getFishId() -> int:
	return _fishId


func setFish(fishId: int) -> void:
	_fishId = fishId
	var tex := ResMgr.getTexture(ItemUtils.getIconLuckyStar(fishId))
	_imgFish.texture = tex
	if tex:
		_imgFish.size = tex.get_size()
	_adjust()


## the fish fitted in the frame, centred
func _adjust() -> void:
	var targetSize := _imgFrame.size
	var currentSize := _imgFish.size
	if currentSize.x <= 0 or currentSize.y <= 0:
		return
	var s := minf(targetSize.x / currentSize.x, targetSize.y / currentSize.y)
	_imgFish.pivot_offset = currentSize * 0.5
	_imgFish.scale = Vector2(s, s)
	_imgFish.position = targetSize * 0.5 - currentSize * 0.5
