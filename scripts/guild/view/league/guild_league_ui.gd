## GuildLeagueUi — layout fix-ups for the converted guild league layouts (no JS counterpart): the converter left the
## textures of sprite frames named with a folder ("guild-league/Button_More.png", "guild-info/...") out of the .tscn;
## the _ccs layout classes (client_master/src/game/_ccs/guild/league.js) set them, so they are loaded here, keeping the
## node's size (UIUtils.setImageTexture on a sized widget).
class_name GuildLeagueUi
extends RefCounted


## frames: {node name: sprite frame}; only nodes that have no texture are filled
static func loadMissingTextures(view: BaseNode, frames: Dictionary) -> void:
	for n in frames:
		var node = view._nodes.get(n)
		if node == null:
			continue
		var has := false
		if node is TextureRect:
			has = (node as TextureRect).texture != null
		elif node is NinePatchRect:
			has = (node as NinePatchRect).texture != null
		if not has:
			UIUtils.loadTexture(node, frames[n])
