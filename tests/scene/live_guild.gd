## Live (dev/sandbox) check of the guild core: login -> GUILD_REQUEST_SERVICE_INFO -> the guild connection ->
## guild login -> my guild / common info / locations / shop / league; prints what came back.
## Run: godot --path . res://tests/runner.tscn -- res://tests/scene/live_guild.gd [shot_dir] [user_id]
extends Node

const DEFAULT_USER := 120

var _fail := 0


func _check(name: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + name)
	if not ok:
		_fail += 1


func _waitFor(cond: Callable, timeout: float) -> bool:
	var t := 0.0
	while t < timeout:
		if cond.call():
			return true
		await get_tree().create_timer(0.1).timeout
		t += 0.1
	return cond.call()


func run() -> int:
	if not FileAccess.file_exists("res://config_env.json") or GC.isLocal() or GC.isLive():
		print("SKIP: needs config_env.json pointing to dev/sandbox")
		return 0
	var args := OS.get_cmdline_user_args()
	var userId := int(args[2]) if args.size() > 2 else DEFAULT_USER
	add_child(load("res://scenes/main.tscn").instantiate())
	_check("login screen", await _waitFor(func(): return get_tree().current_scene is LoginScene, 3.0))
	GC.LOGIN_USER_ID = userId
	LoginManager.loginWithID(userId)
	_check("lobby after login", await _waitFor(func(): return get_tree().current_scene is LobbyLayer, 15.0))
	var gm := GuildManager.getInstance()
	_check("service info", await _waitFor(func(): return not gm.getServiceInfo().is_empty(), 6.0))
	# the first connect sometimes hangs until GsnClient's 10 s timeout, then the 7 s retry (as JS) connects
	var t0 := Time.get_ticks_msec()
	_check("guild connected", await _waitFor(func(): return GuildNetworkClient.getInstance().isConnected(), 30.0))
	print("  connected after %d ms, %d tries" % [Time.get_ticks_msec() - t0, GuildNetworkClient.getInstance().getConnectTime()])
	_check("common info", await _waitFor(func(): return gm.getGuildCommonInfo() != null, 6.0))
	await get_tree().create_timer(2.0).timeout
	var c := gm.getGuildCommonInfo()
	if c:
		print("  unlock in %d days, fee %s (%d), edit %s, helpers %d, levels %s, invites %d, canJoin %s" % [
			c.getNumDayToUnlockFeature(), c.getCreationFee(), c.getCreationUnit(), c.getEditionFee(),
			c.getNumberEachRequestGift(), c.getRangeRequireLevel(), c.getGuildsInvitation().size(), c.canJoinGuild()])
	var g := gm.getMyGuildInfo()
	print("  my guild: ", "none" if g == null else "%d %s lv%d members %d/%s" % [g.getGuildID(), g.getGuildName(),
		g.getLevel(), g.getGuildMembers().size(), g.getGuildNumMember()])
	print("  locations %d default %s, shop items %d, my point %s" % [gm.getLocationList().size(),
		gm.getDefaultLocationCode(), gm.getShopItems().size(), gm.getMyPoint()])
	var l := gm.getMyGuildLeagueInfo()
	print("  league: ", "none" if l == null else "tier %d score %s end %s milestones %d" % [l.getTier(), l.getScore(),
		l.getEndTime(), l.getRewards().size()])
	print("  red dot: ", gm.hasRedDot())
	_check("locations", gm.getLocationList().size() > 0)
	# the guild list (search popup data)
	var got := [false]
	var cb := func(_d = null): got[0] = true
	gm.getNetwork().sendGetListGuildInfoRequest(0, "", GuildConstants.LOCATION_CODE_ALL)
	await _waitFor(func(): return gm.getListGuild().size() > 0, 5.0)
	print("  guild list: %d" % gm.getListGuild().size())
	for guild in gm.getListGuild().slice(0, 3):
		print("    %d %s lv%d %s/%s type %d req %d loc %s" % [guild.getGuildID(), guild.getGuildName(), guild.getLevel(),
			guild.getGuildNumMember()["current"], guild.getGuildNumMember()["max"], guild.getGuildType(),
			guild.getRequireLevel(), guild.getLocationCode()])
	_check("guild list", gm.getListGuild().size() > 0)
	return _fail
