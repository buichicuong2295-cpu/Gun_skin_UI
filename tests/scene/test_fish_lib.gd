## Fish library offline: FishLibLayer.showLayer(tutorial) -> the guide tab (3 pages, right arrow slides), then the fish
## library tab (every fish in rows of 3), exit.
## Run: godot --path . res://tests/runner.tscn -- res://tests/scene/test_fish_lib.gd [shot_dir]
extends Node

var _fail := 0
var _shots := ""


func _check(name: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + name)
	if not ok:
		_fail += 1


func _shot(name: String) -> void:
	if _shots == "" or DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_shots.path_join(name + ".png"))


func run() -> int:
	var args := OS.get_cmdline_user_args()
	_shots = args[1] if args.size() > 1 else ""
	var scene := Control.new()
	scene.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	await get_tree().process_frame
	get_tree().root.add_child(scene)
	get_tree().current_scene = scene
	var layer := FishLibLayer.showLayer(scene, FishConstant.FishLibTabIndex["Tutorial"])
	await get_tree().create_timer(1.2).timeout
	_check("guide tab", layer.getActiveTab() == FishConstant.FishLibTabIndex["Tutorial"] and layer.getTutorialTab().visible)
	_check("page 1/3", layer.getTutorialTab().getPageIndex() == 1)
	await _shot("fishlib_tut1")
	layer.getTutorialTab().onBtnRightClicked()
	await get_tree().create_timer(0.7).timeout
	_check("page 2", layer.getTutorialTab().getPageIndex() == 2)
	await _shot("fishlib_tut2")
	layer.getTutorialTab().onBtnRightClicked()
	await get_tree().create_timer(0.7).timeout
	await _shot("fishlib_tut3")
	layer.activeTab(FishConstant.FishLibTabIndex["FishLib"])
	await get_tree().create_timer(0.6).timeout
	var cells := layer.getFishLibTab().getCells()
	_check("fish library: cells", cells.size() > 10 and cells.size() == FishConfigManager.getInstance().getListConfig().size())
	await _shot("fishlib_list")
	# the festival mermaid's prize sent by the server (event16 info, 0618d4cc0c) over the fish_config value
	var FT := RoomConstants.FishType
	Event16Data.getInstance().setFestivalMermaidPrize(0)
	_check("no festival prize: no extend info", not FishConfigManager.getInstance().getExtendInfo().has(FT.FESTIVAL_FISH))
	Event16Data.getInstance().setFestivalMermaidPrize(120)
	var ext := FishConfigManager.getInstance().getExtendInfo()
	_check("festival prize extend info", ext.get(FT.FESTIVAL_FISH, {}).get("prize", 0) == 120)
	var festCfg := FishConfigManager.getInstance().getConfigByID(FT.FESTIVAL_FISH)
	if festCfg:
		var info := FishInfoLayer.showForFish(festCfg)
		await get_tree().create_timer(0.3).timeout
		_check("festival fish info: {prize} / {item} / {eventName} filled", info != null
			and not info.customTextInfo("{prize}|{item}|{eventName}").contains("{") and info.customTextInfo("{prize}") == "120")
		if info:
			info.queue_free()
	Event16Data.getInstance().setFestivalMermaidPrize(0)
	layer.onBtnExitClicked()
	await get_tree().create_timer(0.2).timeout
	_check("closed", scene.get_node_or_null(FishLibLayer.NODE_NAME) == null)
	return _fail
