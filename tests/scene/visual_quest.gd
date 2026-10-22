## Visual review flow of the daily quest layer (offline, test_quest.gd's packets): the list with processing /
## finished / special rows, the gift hint, a claim in progress (the row pressed, before the answer), the claim
## answer (row removed + weekly gift effect), the empty list with the renew button, the renew sent.
## Run (needs a window): RUNNER_WINDOW=450x800 godot --path . res://tests/runner.tscn -- res://tests/scene/visual_quest.gd <out_dir>
## Writes <out_dir>/quest_<w>x<h>/<step>.png and <step>.jsonl (tests/tools/visual_lint.gd). Headless runs return OK.
extends Node

const VisualLint := preload("res://tests/tools/visual_lint.gd")
const A := QuestConstants.QUEST_ACTION
const S := QuestConstants.QUEST_STATUS

var _dir := ""
var _lint = null
var _summary := {}


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _step(step: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_dir.path_join(step + ".png"))
	var out := _dir.path_join(step + ".jsonl")
	if FileAccess.file_exists(out):
		DirAccess.remove_absolute(out)
	var recs: Array = _lint.run(step, out)
	if recs.is_empty():
		FileAccess.open(out, FileAccess.WRITE).close()
	var at := OS.get_environment("VISUAL_AT")
	if at != "":
		var f := FileAccess.open(_dir.path_join(step + ".at.txt"), FileAccess.WRITE)
		var k := 640.0 / get_window().size.x
		for p in at.split(";", false):
			var xy := p.split(",")
			var pt := Vector2(float(xy[0]), float(xy[1])) * k
			f.store_line("== %s (canvas %s)" % [p, pt])
			for row in _lint.describeAt(pt):
				f.store_line(str(row))
		f.close()
	var bugs := recs.filter(func(r): return r["verdict"] == "bug").size()
	_summary[step] = [bugs, recs.size() - bugs]
	print("STEP %-22s bug %d check %d" % [step, bugs, recs.size() - bugs])


func run() -> int:
	var args := OS.get_cmdline_user_args()
	if DisplayServer.get_name() == "headless" or args.size() < 2:
		return 0
	var ws := get_window().size
	_dir = args[1].path_join("quest_%dx%d" % [ws.x, ws.y])
	DirAccess.make_dir_recursive_absolute(_dir)
	_lint = VisualLint.new()
	var tq: Node = load("res://tests/scene/test_quest.gd").new()  # its packet builders
	SystemModule.GAME_FUNCTION["QUEST_WEEKLY"] = true
	LobbyModule.getInstance().myUserInfo = {"userId": 1, "gold": 50000, "avatar": "", "level": 12, "ticket": 50}
	var data := QuestModuleData.getInstance()
	data.reset()
	var GOLD := ItemConstants.ITEM_ID.GOLD
	var GEM := ItemConstants.ITEM_ID.GEM
	var EXP := ItemConstants.ITEM_ID.EXP
	var FT := RoomConstants.FishType
	var quests := [
		[1, S.PROCESSING, A.FREEMODE_PLAY, 0, 10, 3, [[GOLD, 5000]]],
		[2, S.FINISHED, A.FISH_CATCH, FT.GOLDFISH, 20, 20, [[GOLD, 10000], [EXP, 300]]],
		[3, S.PROCESSING, A.FINISH_ALL, 0, 5, 1, [[GEM, 10], [GOLD, 20000], [EXP, 1000]]],
		[4, S.PROCESSING, A.GUN_CATCH, 100, 15, 7, [[GOLD, 0], [EXP, 200]]],
		[5, S.PROCESSING, A.WHEEL_TURN, 0, 2, 0, [[GOLD, 3000]]],
		[6, S.FINISHED, A.FISH_CATCH, FT.FISH_TIENCAVANG, 1, 1, [[GEM, 5]]],
		[7, S.CLAIMED, A.FREEMODE_PLAY, 0, 3, 3, [[GOLD, 1000]]],
	]
	tq._send(tq._questList(QuestConstants.QUEST_LIST_RESPONSE_TYPE.FULL, quests, [5], 20, [3, 10, 20],
		[[GOLD, 50000], [GEM, 30], [ItemConstants.ITEM_ID.MEDAL, 100]]))

	# the quest layer as a popup of the current scene (a bare screen: the lobby layout without LobbyLayer's code would
	# only add its own noise)
	var scene := Control.new()
	scene.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	get_tree().root.add_child.call_deferred(scene)
	await get_tree().process_frame
	get_tree().current_scene = scene
	var layer := QuestModule.getInstance().showQuestLayer()
	await _wait(1.0)
	await _step("01_list")
	layer.showHintGift()
	await _wait(0.5)
	await _step("02_hint_gift")
	layer.ui("nodeHintGift").visible = false

	# a claim in progress: the finished row pressed (the request is out, no answer yet)
	var row: QuestItemWidget = layer.getItem(2)
	if row:
		data.setClaimingQuestId(2)
		row.playPressAnimation()
	await _wait(0.08)
	await _step("03_claim_pressed")
	var pw: OutPacket = tq._packet(PacketId.QUEST_WEEKLY)
	pw.putByte(2)
	pw.putInt(GOLD)
	pw.putInt(50000)
	pw.putInt(GEM)
	pw.putInt(30)
	tq._send(pw)
	var pc: OutPacket = tq._packet(PacketId.QUEST_CLAIM)
	pc.putByte(1)
	pc.putInt(10)
	pc.putInt(10)
	pc.putInt(20)
	pc.putShort(0)
	pc.putInt(0)
	tq._send(pc)
	await _wait(0.5)
	await _step("04_claim_answer")
	await _wait(1.6)
	await _step("05_weekly_gift")
	await _wait(5.5)

	# everything claimed: the empty state + renew (20 gems, 2/3 left), then the renew sent
	tq._send(tq._questList(QuestConstants.QUEST_LIST_RESPONSE_TYPE.FULL, [], [], 20, [10, 10, 20], []))
	await _wait(0.5)
	await _step("06_empty_renew")
	layer.onBtnRenew()
	await _wait(0.3)
	await _step("07_renew_sent")

	print("SUMMARY ", JSON.stringify(_summary))
	tq.free()
	_lint.dispose()
	layer.onBtnCloseClicked()
	await _wait(0.5)
	scene.queue_free()
	return 0
