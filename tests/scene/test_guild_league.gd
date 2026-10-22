## Guild league views offline: my guild (8 members) + MY_LEAGUE flatbuffer + RANKING_GUILDS protobuf fed to the guild
## network handler -> league popup, detail popup (members / guilds / fishes tabs), guild + member ranking popups,
## fish popup, guide (tutorial / tiers), CLAIM_LEAGUE_REWARD (milestone claimed), CLAIM_LEAGUE_RANK_USER_REWARD
## (the claim reward layer).
## Run: godot --path . --resolution 640x1136 res://tests/runner.tscn -- res://tests/scene/test_guild_league.gd [shot_dir]
extends Node

const C := preload("res://scripts/guild/guild_constants.gd")
const IID := ItemConstants.ITEM_ID
const MY_ID := 777001
const MY_GUILD := 9001

var _fail := 0
var _shots := ""
var _scene: Control = null


func _check(name: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + name)
	if not ok:
		_fail += 1


func _shot(name: String) -> void:
	if _shots == "" or DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_shots.path_join(name + ".png"))


func _wait(t: float) -> void:
	await get_tree().create_timer(t).timeout


static func _header(cmd: int, body: PackedByteArray) -> PackedByteArray:
	var b := PackedByteArray([1, (cmd >> 8) & 0xFF, cmd & 0xFF, 0])
	var n := PackedByteArray()
	n.resize(4)
	n.encode_s32(0, body.size())
	return b + n + body


static func _flat(cmd: int, type: String, msg: Dictionary) -> PackedByteArray:
	return _header(cmd, FlatBuf.encode("guild." + type, msg))


static func _proto(cmd: int, type: String, msg: Dictionary) -> PackedByteArray:
	return _header(cmd, Proto.encode(type, msg))


static func _item(id: int, amount: int) -> Dictionary:
	return {"itemID": id, "itemAmount": amount}


func _setupGuild() -> GuildData:
	var info := LobbyModule.getInstance().getMyUserInfo()
	info["userId"] = MY_ID
	info["userName"] = "TesterLeague"
	var guild := GuildData.createFromProtobufObj({"guildID": MY_GUILD, "guildName": "Làng Chài Vui Vẻ", "guildAvatar": 3,
		"score": 125400, "maxMember": 30, "currentMember": 8, "guildLevel": 5})
	var members := []
	var names := ["Cá Mập", "Bạch Tuộc", "TesterLeague", "Rùa Biển", "Sao Biển", "Cá Heo", "Mực", "Tôm Hùm"]
	var scores := [52000, 31000, 18500, 9000, 7600, 4000, 2500, 800]
	for i in names.size():
		var uid := MY_ID if names[i] == "TesterLeague" else 500100 + i
		members.append(GuildMemberData.createFromProtoObj({"guildID": MY_GUILD, "userID": uid, "userName": names[i],
			"score": scores[i], "userPosition": 1}))
	guild.setGuildMembers(members)
	GuildManager.getInstance().setMyGuildInfo(guild)
	return guild


func _feedLeague(net: GuildNetworkHandler) -> void:
	var league := {"endTime": int(TimeUtil.now()) + 3 * 86400 + 5000, "tier": 3, "score": 18500, "rank": 2,
		"fishIds": [1, 40, 41, 6],
		"milestones": [
			{"id": 1, "status": C.LEAGUE_MILESTONE_STATUS.CAN_CLAIM, "accum": 5000, "reward": [_item(IID.GOLD, 50000)]},
			{"id": 2, "status": C.LEAGUE_MILESTONE_STATUS.BLOCK, "accum": 30000, "reward": [_item(IID.GEM, 20)]}],
		"minScoreToClaimReward": 1000, "hasReward": false,
		"rankUserRewards": [
			{"reward": [_item(IID.GUILD_MEDAL_1_1, 1), _item(IID.GOLD, 300000), _item(IID.GEM, 50)]},
			{"reward": [_item(IID.GUILD_MEDAL_1_2, 1), _item(IID.GOLD, 200000)]},
			{"reward": [_item(IID.GOLD, 100000), _item(IID.GEM, 20)]}]}
	_check("MY_LEAGUE handled", net.onServiceResponse(C.CMD.MY_LEAGUE, _flat(C.CMD.MY_LEAGUE, "MyGuildLeagueResponse", league)))
	var guilds := []
	var gnames := ["Hải Tặc", "Làng Chài Vui Vẻ", "Thủy Thủ", "Rồng Biển", "Sóng Xanh", "Bến Cảng", "Đảo Ngọc", "Cá Voi"]
	var gscores := [210000, 125400, 120000, 99000, 80000, 51000, 32000, 15000]
	for i in gnames.size():
		guilds.append({"guildID": MY_GUILD if i == 1 else 9100 + i, "guildName": gnames[i], "guildAvatar": (i % 6) + 1,
			"score": gscores[i], "maxMember": 30, "currentMember": 10})
	guilds.shuffle()
	var ranking := {"indexRankUp": 2, "indexRankDown": 6, "guilds": guilds}
	_check("RANKING_GUILDS handled", net.onServiceResponse2(ProtoCmd.RANKING_GUILDS,
		_proto(ProtoCmd.RANKING_GUILDS, "guild.ResponseGetGuildLeagueRanking", ranking)))


func run() -> int:
	var args := OS.get_cmdline_user_args()
	_shots = args[1] if args.size() > 1 else ""
	await get_tree().process_frame
	_scene = Control.new()
	_scene.name = "TestScene"
	_scene.mouse_filter = Control.MOUSE_FILTER_IGNORE
	get_tree().root.add_child(_scene)
	_scene.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	get_tree().current_scene = _scene
	var gm := GuildManager.getInstance()
	var net := gm.getNetwork()
	var guild := _setupGuild()
	_feedLeague(net)
	var league := gm.getMyGuildLeagueInfo()
	_check("league parsed: tier 3, 4 fishes, 2 milestones, 3 rank rewards", league != null and league.getTier() == 3
		and league.getFishIds().size() == 4 and league.getRewards().size() == 2 and league.getRankUserRewards().size() == 3)
	var data = gm.getGuildRankingData()
	_check("ranking data: 8 guilds sorted, my guild promoted (index 1)", data != null and data["guilds"].size() == 8
		and data["guilds"][0].getGuildScore() == 210000 and league.getLeagueIndex() == 1
		and league.getLeagueType() == C.LEAGUE_RANK.PROMOTION)

	# ── league popup ──
	var lp := GuildLeaguePopup.showPopup()
	await _wait(0.4)
	_check("league popup", lp != null and is_instance_valid(lp))
	_check("league popup: 4 fishes, my rank 3 rewards (2, promoted -> visible)", lp.getFishIcons().size() == 4
		and lp.getRewards().size() == 2 and lp.getRewards()[0].visible)
	_check("league popup: my rank 3, guild rank 2", (lp.ui("_txtRankUser") as Label).text == "3"
		and (lp.ui("_txtRankGuild") as Label).text == "2" and (lp.ui("_imgIconRankStatusGuild") as Control).visible)
	await _shot("league_popup")

	# ── detail popup: members / guilds / fishes ──
	lp._onBtnWatchMoreMemberClicked()
	await _wait(0.5)
	var dp := _scene.get_node_or_null(GuildLeagueDetailPopup.POPUP_NAME) as GuildLeagueDetailPopup
	_check("detail popup on the members tab", dp != null and dp.getActiveTabIndex() == GuildLeagueDetailPopup.TAB_INDEX.USER)
	var ut = dp.getTabLayout(GuildLeagueDetailPopup.TAB_INDEX.USER) if dp else null
	_check("members tab: 8 rows, top 3 on the board, my row rank 3", ut != null and ut.getTableView().get_item_count() == 8
		and ut.getTopMilestone(1) != null and ut.getTopMilestone(3) != null
		and (ut.getMyRank().ui("_txtRank") as Label).text == "3")
	_check("members tab: top 1 rewards (3 items)", ut != null and ut.getTopMilestone(1).getRewardItems().size() == 3)
	await _shot("league_detail_members")
	dp.setActiveTabIndex(GuildLeagueDetailPopup.TAB_INDEX.GUILD)
	await _wait(0.3)
	var gt = dp.getTabLayout(GuildLeagueDetailPopup.TAB_INDEX.GUILD)
	_check("guilds tab: 8 guilds + rank up + rank down rows", gt != null and gt.getTable().getTableView().get_item_count() == 10)
	_check("guilds tab: my guild rank 2 promoted", gt != null and (gt.getMyRank().ui("_txtRank") as Label).text == "2"
		and (gt.getMyRank().ui("_imgIconRank") as Control).visible)
	await _shot("league_detail_guilds")
	_check("guilds tab: the note shown with data", (gt.ui("_txtNote") as Control).visible)
	# setGuildMilestoneTouchEnabled(false): rows don't open the guild detail
	gt.setGuildMilestoneTouchEnabled(false)
	gt.getTable()._onCellClicked(gt.getTable().getTableView().get_items()[3])
	await _wait(0.2)
	_check("guilds tab: touch disabled -> no guild detail", _scene.get_node_or_null("GuildDetailPopup") == null)
	gt.setGuildMilestoneTouchEnabled(true)
	# a ranking update without guilds: data reset, list emptied, note hidden; then the data back
	var savedData = gm.getGuildRankingData()
	EventBus.dispatchCustomEvent(CustomEvent.UPDATE_GUILD_LEAGUE_RANKING_INFO, {"guilds": [], "indexRankUp": -1, "indexRankDown": -1})
	_check("guilds tab: empty ranking -> no rows, note hidden", gt.getTable().getTableView().get_item_count() == 0
		and not (gt.ui("_txtNote") as Control).visible)
	EventBus.dispatchCustomEvent(CustomEvent.UPDATE_GUILD_LEAGUE_RANKING_INFO, savedData)
	_check("guilds tab: ranking event refills", gt.getTable().getTableView().get_item_count() == 10
		and (gt.ui("_txtNote") as Control).visible)
	dp.setActiveTabIndex(GuildLeagueDetailPopup.TAB_INDEX.FISH)
	await _wait(0.3)
	var ft = dp.getTabLayout(GuildLeagueDetailPopup.TAB_INDEX.FISH)
	_check("fishes tab: a row per map, 4 fishes each", ft != null and ft.getMilestones().size() > 0
		and ft.getMilestones()[0].getIcons().size() == 4)
	_check("only the active tab layout visible", ut.visible == false and gt.visible == false and ft.visible)
	await _shot("league_detail_fishes")
	dp.hide_popup()
	lp.hide_popup()
	await _wait(0.2)

	# ── ranking popups ──
	var rgp := GuildLeagueRankingGuildPopup.showPopup()
	await _wait(0.6)
	_check("guild ranking popup registered", gm.getGuildRankingPopup() == rgp)
	_check("guild ranking popup: 10 rows, rows as wide as the screen", rgp.getTable().getTableView().get_item_count() == 10
		and is_equal_approx(rgp.getTable().getTableView().get_items()[0].get_meta(&"slot").getMilestoneSize().x,
			GameUtils.getWinSize(rgp).x - 25))
	await _shot("league_ranking_guild")
	var tv := rgp.getTable().getTableView()
	rgp.scrollToGuild(9100 + 7)
	await _wait(0.4)
	_check("scroll to the last guild", tv._scroll_offset > 0)
	rgp.getTable()._onCellClicked(tv.get_items()[3])  # Thủy Thủ (after the rank up row)
	await _wait(0.3)
	var detail := _scene.get_node_or_null("GuildDetailPopup")
	_check("a guild row tap opens its detail", detail != null)
	if detail:
		detail.queue_free()
	rgp.hide_popup()
	await _wait(0.5)
	_check("guild ranking popup unregistered", gm.getGuildRankingPopup() == null)
	var rup := GuildLeagueRankingUserPopup.showPopup()
	await _wait(0.6)
	_check("member ranking popup: 8 rows", rup != null and rup.getTableView().get_item_count() == 8)
	await _shot("league_ranking_user")
	rup.hide_popup()
	await _wait(0.5)

	# ── fish popup / guide ──
	var fp := GuildFishPopup.showPopup()
	await _wait(0.6)
	_check("fish popup rows", fp != null and fp.getMilestones().size() > 0)
	await _shot("league_fish_popup")
	fp.hide_popup()
	await _wait(0.5)
	var guide := GuildLeagueGuide.showPopup()
	await _wait(0.6)
	_check("guide on the tutorial tab", guide != null and guide.getActiveTab() == GuildLeagueGuide.TAB.TUTORIAL
		and (guide.ui("_pnlTut") as Control).visible)
	await _shot("league_guide_tutorial")
	guide._activeTab(GuildLeagueGuide.TAB.TIER)
	await _wait(1.6)
	_check("guide on the tiers tab", (guide.ui("_pnlTier") as Control).visible and not (guide.ui("_pnlTut") as Control).visible)
	await _shot("league_guide_tiers")
	guide.hide_popup()
	await _wait(0.5)

	# ── claim a milestone ──
	var claimed := [null]
	EventBus.addListenerToNode(self, CustomEvent.CLAIM_GUILD_LEAGUE_REWARD, func(d): claimed[0] = d)
	_check("CLAIM_LEAGUE_REWARD handled", net.onServiceResponse(C.CMD.CLAIM_LEAGUE_REWARD,
		_flat(C.CMD.CLAIM_LEAGUE_REWARD, "ClaimGuildLeagueRewardResponse", {"ids": [1]})))
	_check("milestone 1 claimed", league.getRewardByMilestoneId(1).checkStatus(C.LEAGUE_MILESTONE_STATUS.CLAIMED)
		and claimed[0] != null and not league.hasReward())
	await _wait(0.5)
	# the claimed items layer (RewardManager) is not ours: close what it opened
	for n in _scene.get_children():
		n.queue_free()
	await _wait(0.2)

	# ── top-3 reward of the last league: the claim reward layer ──
	var queued := [false]
	gm._funcQueue.append(func(): queued[0] = true)
	_check("CLAIM_LEAGUE_RANK_USER_REWARD handled", net.onServiceResponse(C.CMD.CLAIM_LEAGUE_RANK_USER_REWARD,
		_flat(C.CMD.CLAIM_LEAGUE_RANK_USER_REWARD, "ClaimRankUserRewardResponse",
			{"rank": 2, "reward": [_item(IID.GUILD_MEDAL_1_2, 1), _item(IID.GOLD, 200000), _item(IID.GEM, 30)]})))
	var layer := _scene.get_node_or_null("GuildLeagueRewardPopup") as GuildLeagueClaimRewardLayer
	_check("claim reward layer: 3 items, rank 2 art", layer != null and layer.getItems().size() == 3 and layer.isUseArtText())
	await _wait(3.6)
	_check("claim reward layer: animation done, items shown", layer != null and layer.isDoneAnim()
		and layer.getItems()[0].visible and (layer.ui("_btnClaim") as Control).visible)
	await _shot("league_claim_reward")
	(layer.ui("_btnClaim") as BaseButton).pressed.emit()
	await _wait(0.8)
	_check("claim reward layer closed, queue shifted", not is_instance_valid(layer) and queued[0])
	var rankLayer := GuildLeagueClaimRewardLayer.create()
	_scene.add_child(rankLayer)
	rankLayer.setItems([ItemGiftData.create(IID.GOLD, 1000)])
	rankLayer.setRank(7)
	_check("rank 7: TOP 7 text", not rankLayer.isUseArtText() and (rankLayer.ui("_txtRank") as Label).text == "TOP 7")
	rankLayer.queue_free()
	if get_tree().current_scene == _scene:
		get_tree().current_scene = null
	_scene.queue_free()
	return _fail
