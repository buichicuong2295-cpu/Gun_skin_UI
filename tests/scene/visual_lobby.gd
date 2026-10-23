## Visual review flow of the lobby on the sandbox (live data): login, each auto popup as it shows up, the bare lobby, then
## every lobby button's popup / layer (settings menu, mail, quest, inventory, medal shop, profile, friends, mini-games,
## wheel, gold / gem shop), closing everything between two steps.
## Run (needs a window + config_env.json on dev / sandbox):
##   RUNNER_WINDOW=450x800 godot --path . res://tests/runner.tscn -- res://tests/scene/visual_lobby.gd <out_dir> [user_id]
## Writes <out_dir>/lobby_<w>x<h>/<step>.png and <step>.jsonl (tests/tools/visual_lint.gd). Headless / live server /
## no config: RESULT OK without doing anything. User 135 by default (120 is the lobby session's probe user).
extends Node

const VisualLint := preload("res://tests/tools/visual_lint.gd")
const DEFAULT_USER := 135
const BUTTONS := ["_btnSetting", "_btnMail", "_btnQuest", "_btnInventory", "_btnMedalShop", "_btnInfo", "_btnFriend",
	"_btnMinigame", "_btnWheel", "_btnEarnGold", "_btnEarnDiamond"]

var _dir := ""
var _lint = null
var _summary := {}
var _fail := 0


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _waitFor(cond: Callable, timeout: float) -> bool:
	var t := 0.0
	while t < timeout:
		if cond.call():
			return true
		await _wait(0.1)
		t += 0.1
	return cond.call()


func _step(step: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_dir.path_join(step + ".png"))
	var out := _dir.path_join(step + ".jsonl")
	if FileAccess.file_exists(out):
		DirAccess.remove_absolute(out)
	var recs: Array = _lint.run(step, out)
	if recs.is_empty():
		FileAccess.open(out, FileAccess.WRITE).close()
	var bugs := recs.filter(func(r): return r["verdict"] == "bug").size()
	_summary[step] = [bugs, recs.size() - bugs]
	print("STEP %-28s bug %d check %d" % [step, bugs, recs.size() - bugs])


## the popups / layers on screen now (PopupBehavior, visible), top first
func _openPopups() -> Array:
	var out := get_tree().root.find_children("*", "PopupBehavior", true, false).filter(
		func(n): return is_instance_valid(n) and n.is_visible_in_tree() and not n.is_queued_for_deletion())
	out.reverse()
	return out


func _closeAll() -> void:
	for i in 10:
		var open := _openPopups()
		if open.is_empty():
			return
		for p in open:
			if is_instance_valid(p) and p.has_method("hide_popup"):
				p.hide_popup()
		await _wait(0.6)


func _stepName(n: Node) -> String:
	var s := String(n.name).replace("@", "_")
	return s if not s.begins_with("_") else s.substr(1)


func run() -> int:
	var args := OS.get_cmdline_user_args()
	if DisplayServer.get_name() == "headless" or args.size() < 2:
		return 0
	if not FileAccess.file_exists("res://config_env.json") or GC.isLocal() or GC.isLive():
		print("SKIP: needs config_env.json pointing to dev / sandbox")
		return 0
	var userId := int(args[2]) if args.size() > 2 else DEFAULT_USER
	var ws := get_window().size
	_dir = args[1].path_join("lobby_%dx%d" % [ws.x, ws.y])
	DirAccess.make_dir_recursive_absolute(_dir)
	_lint = VisualLint.new()
	add_child(load("res://scenes/main.tscn").instantiate())
	if not await _waitFor(func(): return get_tree().current_scene is LoginScene, 30.0):
		print("FAIL login screen")
		return 1
	GC.LOGIN_USER_ID = userId
	LoginManager.loginWithID(userId)
	if not await _waitFor(func(): return get_tree().current_scene is LobbyLayer, 40.0):
		print("FAIL lobby after login")
		return 1
	var lobby: LobbyLayer = get_tree().current_scene
	await _wait(3.0)
	# the auto popups (server-driven queue): one step each, then close it and wait for the next one
	var seen := {}
	for i in 12:
		var open := _openPopups()
		if open.is_empty():
			await _wait(1.5)
			if _openPopups().is_empty():
				break
			continue
		var top: Node = open[0]
		var name := "auto_%02d_%s" % [i, _stepName(top)]
		if seen.has(top.get_instance_id()):
			name += "_again"
		seen[top.get_instance_id()] = true
		await _step(name)
		top.hide_popup()
		await _wait(1.0)
	await _closeAll()
	await _step("lobby")
	for b in BUTTONS:
		if not lobby.hasUi(b) or not (lobby.ui(b) as CanvasItem).is_visible_in_tree():
			print("SKIP %s (not shown)" % b)
			continue
		var before := {}
		for c in lobby.get_children():
			before[c.get_instance_id()] = true
		(lobby.ui(b) as BaseButton).pressed.emit()
		await _wait(2.0)
		await _step("btn_" + b.substr(4).to_snake_case())
		await _closeAll()
		# layers that are not popups (inventory, medal shop): what the button added to the lobby goes
		for c in lobby.get_children():
			if not before.has(c.get_instance_id()):
				c.queue_free()
		# a button may open a screen (wheel) or a menu that is not a PopupBehavior: back to the lobby
		if not get_tree().current_scene is LobbyLayer:
			ScreenMgr.viewScreenById(ScreenMgr.SCREEN_ID.LOBBY)
			await _waitFor(func(): return get_tree().current_scene is LobbyLayer, 20.0)
			await _wait(2.0)
			await _closeAll()
			lobby = get_tree().current_scene
		for c in get_tree().root.find_children("PopupMenu*", "", true, false):
			if is_instance_valid(c):
				c.queue_free()
		await _wait(0.5)
	var total := [0, 0]
	for s in _summary:
		total[0] += _summary[s][0]
		total[1] += _summary[s][1]
	print("VISUAL lobby: %d steps, bug %d, check %d -> %s" % [_summary.size(), total[0], total[1], _dir])
	return _fail
