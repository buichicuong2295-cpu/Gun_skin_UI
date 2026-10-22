## GuildFishMapMilestone — ported from src/game/guild/view/guild-league/GuildFishPopup.js (GuildFishMapMilestone)
## A map row of the league fish list: the map button (review mode) and the league fishes of that map (each default
## league fish replaced by its map variant). Zero-size node, origin = the row's left middle (layout GuildMapFishWidget).
class_name GuildFishMapMilestone
extends BaseNode

const HEIGHT := 125.0

var _pnl: Control = null
var _nodeFish: Control = null
var _imgMapIcon: Control = null
var _icons: Array = []  # GuildLeagueTabFish
var _btnMap: MapSagaButton = null
var _mapId := 0


static func create() -> GuildFishMapMilestone:
	var m := GuildFishMapMilestone.new()
	m._initCCS()
	return m


func _initCCS() -> void:
	syncAllChild(Ccs.GuildMapFishWidget)
	LayoutUtils.freezeAnchors(getRootNode())
	_pnl = ui("_pnl")
	_nodeFish = ui("_nodeFish")
	_imgMapIcon = ui("_imgMapIcon")
	_pnl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_icons = []


func getMapId() -> int:
	return _mapId


func getIcons() -> Array:
	return _icons


func setMapId(mapId: int) -> void:
	_mapId = mapId
	UIUtils.loadTexture(_imgMapIcon, MapSagaUtils.getMapIcon(mapId))
	var mapSagaModule := MapSagaModule.getInstance()
	var info := GuildManager.getInstance().getMyGuildLeagueInfo()
	var defaultIds: Array = info.getFishIds() if info else []
	var ids := []
	for id in defaultIds:
		ids.append(mapSagaModule.getSuitableMapUniqueFish(int(id), mapId))
	_icons = []
	for c in _nodeFish.get_children():
		c.queue_free()
	var bx := 0.0
	for id in ids:
		var icon := GuildLeagueTabFish.new()
		icon.setFish(id)
		icon.scale = Vector2.ONE * 0.75
		icon.position = Vector2(bx, 0)
		_icons.append(icon)
		_nodeFish.add_child(icon)
		bx += 90
	# the map button 60 px over the map icon's position
	var pos := EventUiUtils.getPos(_imgMapIcon) + Vector2(0, 60)
	_btnMap = MapSagaButton.create(mapId)
	_btnMap.scale = Vector2.ONE * 0.5
	_pnl.add_child(_btnMap)
	EventUiUtils.setPos(_btnMap, pos)
	_btnMap.setAsReview()
	_imgMapIcon.visible = false


## GuildFishPopup / GuildLeagueDetailFishTab _syncData: a row per available map (from the top, 125 px apart, the
## first row's centre 55 px under the top) in a ScrollList over the ccs scroll view
static func syncScrollView(scrollView: Control) -> Array:
	var milestones := []
	var list: ScrollList = scrollView.get_meta(&"list") if scrollView.has_meta(&"list") else null
	if list == null:
		if scrollView is ScrollContainer:
			(scrollView as ScrollContainer).horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
			(scrollView as ScrollContainer).vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		list = ScrollList.new()
		list.name = "_list"
		list.separation = 0
		list.size = scrollView.size
		list.custom_minimum_size = scrollView.size
		scrollView.add_child(list)
		scrollView.set_meta(&"list", list)
	list.clear_items()
	for mapId in MapSagaModule.getInstance().getAvailableMapIds():
		var holder := Control.new()
		holder.size = Vector2(scrollView.size.x, HEIGHT)
		holder.custom_minimum_size = holder.size
		holder.mouse_filter = Control.MOUSE_FILTER_PASS
		var milestone := GuildFishMapMilestone.create()
		milestone.position = Vector2(0, 55)
		holder.add_child(milestone)
		milestone.setMapId(mapId)
		milestones.append(milestone)
		list.add_item(holder)
	return milestones
