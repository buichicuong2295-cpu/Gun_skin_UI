## ResourceLists — ported from src/resource.js (res.reloadSheet: res_firstload, res_menu, res_freemode...) and
## src/game/loading/logic/ResourceSound.js (sound_login, sound_menu, sound_freemode...): the sheets (png of a plist, by
## Res constant) and the sounds (Cocos-relative path, by SoundEffects constant) the LoaderScene loads per screen.
## Generated from the JS lists (scratchpad gen_lists.py); entries without a Res / SoundEffects constant are left out
## (listed at the bottom).
class_name ResourceLists
extends RefCounted


static func res_login() -> Array:
	return []

static func res_firstload() -> Array:
	return [
		Res.sheet_button,
		Res.sheet_chest,
		Res.sheet_container,
		Res.sheet_currency,
		Res.sheet_emoticon,
		Res.sheet_glow,
		Res.sheet_hud,
		Res.sheet_icon,
		Res.sheet_item_0,
		Res.sheet_item_1,
		Res.sheet_logo,
		Res.sheet_mascot,
		Res.sheet_popup,
		Res.sheet_quest,
		Res.sheet_text_0,
		Res.sheet_text_1,
		Res.sheet_text_2,
		Res.sheet_ui,
		Res.sheet_gun_n_bullet,
		Res.sheet_invite_friend_to_board,
		Res.sheet_vip,
		Res.sheet_gift_voucher,
		Res.sheet_offer_coupon,
		Res.sheet_inventory,
		Res.sheet_streak,
		Res.sheet_card_collection,
	]

static func res_menu() -> Array:
	return [
		Res.sheet_menu,
		Res.sheet_shortcut,
		Res.sheet_firework,
		Res.sheet_pet,
		Res.sheet_reborn_0,
		Res.sheet_reborn_1,
		Res.sheet_card,
		Res.sheet_personal_record,
		Res.sheet_guild_1,
		Res.sheet_guild_2,
		Res.sheet_guild_3,
		Res.sheet_channel_mission,
		Res.sheet_map_saga,
		Res.sheet_member_ship_0,
		Res.sheet_member_ship_1,
		Res.sheet_gift_voucher,
		Res.sheet_exchange_skin,
		Res.sheet_endless_boss,
		Res.sheet_endless_boss2,
		Res.sheet_endless_boss3,
		Res.sheet_event_news,
	]

static func res_freemode() -> Array:
	return [
		Res.sheet_big_fish_1,
		Res.sheet_big_fish_2,
		Res.sheet_board_0,
		Res.sheet_board_1,
		Res.sheet_board_2,
		Res.sheet_pegasus_board,
		Res.sheet_bomb_start,
		Res.sheet_bubble,
		Res.sheet_canoc_ingame,
		Res.sheet_crab_1,
		Res.sheet_crab_2,
		Res.sheet_dragon_1,
		Res.sheet_dragon_2,
		Res.sheet_explode,
		Res.sheet_fire,
		Res.sheet_fox_1,
		Res.sheet_fox_2,
		Res.sheet_freemode,
		Res.sheet_golden_mermaid_1,
		Res.sheet_golden_mermaid_2,
		Res.sheet_wheel_boss,
		Res.sheet_lighting,
		Res.sheet_net,
		Res.sheet_pet,
		Res.sheet_piranha_1,
		Res.sheet_phoenix_1,
		Res.sheet_phoenix_2,
		Res.sheet_phoenix_effect,
		Res.sheet_reborn_0,
		Res.sheet_reborn_1,
		Res.sheet_small_fish_1,
		Res.sheet_small_fish_2,
		Res.sheet_small_mermaid_1,
		Res.sheet_start_effect,
		Res.sheet_stun,
		Res.sheet_super_mode,
		Res.sheet_throwing_cash,
		Res.sheet_toad_1,
		Res.sheet_toad_2,
		Res.sheet_tornado,
		Res.sheet_trail_0,
		Res.sheet_trail_1,
		Res.sheet_tutorial,
		Res.sheet_wealth_fish_1,
		Res.sheet_wealth_fish_2,
		Res.sheet_wing,
		Res.sheet_personal_record,
		Res.sheet_electric_eel,
		Res.sheet_electric_fx,
		Res.sheet_map_saga,
		Res.sheet_member_ship_0,
		Res.sheet_member_ship_1,
		Res.sheet_sticker,
		Res.sheet_interact,
		Res.sheet_pegasus,
		Res.sheet_pegasus_effect,
		Res.sheet_gift_voucher,
		Res.sheet_megalot,
	]

static func res_room_vip() -> Array:
	return res_freemode() + [
		Res.sheet_lion_swim,
		Res.sheet_lion_roar,
		Res.sheet_kylin_cave_fish,
		Res.sheet_dragon_effect,
	]

static func res_room_aquarium() -> Array:
	return res_freemode() + [
		Res.sheet_aquarium_fish,
	]

static func res_room_dragon_palace() -> Array:
	return res_freemode() + [
		Res.sheet_dragon_palace_fish,
		Res.sheet_board_dragon_0,
		Res.sheet_board_dragon_1,
		Res.sheet_board_dragon_2,
		Res.sheet_board_dragon_3,
		Res.sheet_aquarium_fish,
	]

static func res_baucua() -> Array:
	return [
		Res.sheet_gachanimal,
		Res.sheet_firework,
		Res.sheet_startfirework,
		Res.sheet_freemode,
		Res.sheet_super_mode,
		Res.sheet_personal_record,
	]

static func res_latca() -> Array:
	return [
		Res.sheet_card,
		Res.sheet_latca,
		Res.sheet_freemode,
		Res.sheet_super_mode,
		Res.sheet_personal_record,
	]

static func res_bingo() -> Array:
	return [
		Res.sheet_latca,
		Res.sheet_hotpot,
		Res.sheet_freemode,
		Res.sheet_super_mode,
		Res.sheet_personal_record,
	]

static func res_poker() -> Array:
	return [
		Res.sheet_poker,
		Res.sheet_freemode,
	]

static func res_wheel() -> Array:
	return [
		Res.sheet_menu,
		Res.sheet_wheel,
		Res.sheet_event33_wheel,
	]

static func res_evt14() -> Array:
	return [
		Res.sheet_dice,
		Res.sheet_event14,
		Res.sheet_bubble,
		Res.sheet_event14_character,
		Res.sheet_small_fish_1,
		Res.sheet_small_fish_2,
	]

static func res_evt28() -> Array:
	return [
		Res.sheet_event28,
		Res.sheet_event_ranking,
		Res.sheet_event15,
	]

static func res_slot3() -> Array:
	return [
		Res.sheet_slot3_0,
		Res.sheet_slot3_1,
		Res.sheet_slot3_2,
		Res.sheet_event33_wheel,
		Res.sheet_firework,
		Res.sheet_startfirework,
		Res.sheet_wheel,
	]

static func res_endless_boss() -> Array:
	return [
		Res.sheet_endless_boss,
		Res.sheet_endless_boss2,
		Res.sheet_endless_boss3,
		Res.sheet_small_fish_1,
		Res.sheet_small_fish_2,
		Res.sheet_big_fish_1,
		Res.sheet_big_fish_2,
		Res.sheet_trail_0,
		Res.sheet_trail_1,
		Res.sheet_bubble,
		Res.sheet_wing,
	]

static func unload_res() -> Array:
	return [
		Res.sheet_electric_fx,
	]

static func sound_login() -> Array:
	return [
		SoundEffects.button_click,
	]

static func sound_menu() -> Array:
	return [
		SoundEffects.soundMusic_bgm_ocean,
		SoundEffects.soundMusic_bgm_oracle_sphere,
		SoundEffects.coin_collect_jackpot,
		SoundEffects.coin,
		SoundEffects.victory_1,
		SoundEffects.slot3_3matched,
		SoundEffects.slot3_big_win,
		SoundEffects.slot3_epic_win,
		SoundEffects.slot3_many_gold,
		SoundEffects.slot3_mega_win,
		SoundEffects.slot3_reel,
		SoundEffects.slot3_reel_stop,
		SoundEffects.slot3_scroll,
		SoundEffects.oracle_sphere_fail,
		SoundEffects.oracle_sphere_match,
		SoundEffects.oracle_sphere_random,
		SoundEffects.event22_bomb,
		SoundEffects.blindbox_open,
		SoundEffects.blindbox_gacha,
		SoundEffects.blindbox_reward,
	]

static func sound_firstload() -> Array:
	return [
		SoundEffects.button_click,
		SoundEffects.vao_game,
		SoundEffects.gold,
		SoundEffects.wheel_get_item,
		SoundEffects.wheel_sound,
		SoundEffects.countdown,
		SoundEffects.penalty_reward,
		SoundEffects.penalty_collect_gift,
		SoundEffects.wave,
		SoundEffects.bc_bet_btn_jump,
	]

static func sound_freemode() -> Array:
	return [
		SoundEffects.thoat_choi_ngay,
		SoundEffects.bomb_explosion,
		SoundEffects.explosion_phoenix,
		SoundEffects.waiting_bomb,
		SoundEffects.an_ca,
		SoundEffects.coin_eat,
		SoundEffects.hit,
		SoundEffects.wheel_spin,
		SoundEffects.an_ca_ho,
		SoundEffects.an_rua_vang,
		SoundEffects.an_tien_ca_vang,
		SoundEffects.choi_gach,
		SoundEffects.choi_mam_ruoc,
		SoundEffects.tang_nhan,
		SoundEffects.tang_hoa_hong,
		SoundEffects.tang_trai_tim,
		SoundEffects.fox_dead,
		SoundEffects.dragon_captured_01,
		SoundEffects.dragon_captured_02,
		SoundEffects.dragon_captured_03,
		SoundEffects.wind_and_wave,
		SoundEffects.torado,
		SoundEffects.boing,
		SoundEffects.coin_01,
		SoundEffects.coin_collect_jackpot,
		SoundEffects.shock,
		SoundEffects.roar,
	]

static func sound_aquarium() -> Array:
	return sound_freemode() + [
		SoundEffects.electric_hit,
		SoundEffects.electric_popup,
		SoundEffects.golden_carp_board,
		SoundEffects.octopus_mermaid_board,
	]

static func sound_dragon_palace() -> Array:
	return sound_freemode() + [
		SoundEffects.dragon_king,
		SoundEffects.dragon_jackpot,
		SoundEffects.dragon_five_elements_1,
		SoundEffects.dragon_five_elements_2,
		SoundEffects.dragon_five_elements_3,
	]

static func sound_baucua() -> Array:
	return [
		SoundEffects.bc_dat_de,
		SoundEffects.bc_khui,
		SoundEffects.bc_x2,
		SoundEffects.bc_x3,
		SoundEffects.bc_close_box,
		SoundEffects.bc_shake,
		SoundEffects.bc_bet_btn_jump,
		SoundEffects.bc_bet_btn_take_result,
		SoundEffects.bc_win,
		SoundEffects.bc_lose,
		SoundEffects.bc_coin_win,
		SoundEffects.penalty_combine_piece,
		SoundEffects.gachanimal_win,
		SoundEffects.gachanimal_pick,
		SoundEffects.gachanimal_lose,
	]

static func sound_latca() -> Array:
	return [
		SoundEffects.latca_win,
		SoundEffects.latca_lose,
		SoundEffects.latca_deal_card,
		SoundEffects.latca_open_card,
		SoundEffects.latca_bet,
		SoundEffects.penalty_combine_piece,
	]

static func sound_poker() -> Array:
	return [
		SoundEffects.Poker_CardDeal,
		SoundEffects.Poker_Bet,
		SoundEffects.Poker_Win,
		SoundEffects.Poker_Lose,
		SoundEffects.Poker_AddCoin,
		SoundEffects.Poker_Bgm,
	]

static func sound_wheel() -> Array:
	return [
		SoundEffects.pinball_peg_collision,
		SoundEffects.pinball_reach_reward,
	]

static func sound_bubble_shark() -> Array:
	return [
		SoundEffects.sfx_drop,
		SoundEffects.penalty_reward,
		SoundEffects.penalty_collect_gift,
		SoundEffects.coin,
		SoundEffects.pop_1,
		SoundEffects.victory_1,
	]

static func sound_bingo_number() -> Array:
	return [
		SoundEffects.bingo_number_1,
		SoundEffects.bingo_number_2,
		SoundEffects.bingo_number_3,
		SoundEffects.bingo_number_4,
		SoundEffects.bingo_number_5,
		SoundEffects.bingo_number_6,
		SoundEffects.bingo_number_7,
		SoundEffects.bingo_number_8,
		SoundEffects.bingo_number_9,
		SoundEffects.bingo_number_10,
		SoundEffects.bingo_number_11,
		SoundEffects.bingo_number_12,
		SoundEffects.bingo_number_13,
		SoundEffects.bingo_number_14,
		SoundEffects.bingo_number_15,
		SoundEffects.bingo_number_16,
		SoundEffects.bingo_number_17,
		SoundEffects.bingo_number_18,
		SoundEffects.bingo_number_19,
		SoundEffects.bingo_number_20,
	]

static func sound_bingo() -> Array:
	return [
		SoundEffects.bingo_ting,
		SoundEffects.bingo_wait,
		SoundEffects.bingo_start,
		SoundEffects.bingo_kinh_ne,
		SoundEffects.bingo_kinh_roi,
		SoundEffects.bingo_buy_ticket,
		SoundEffects.latca_win,
		SoundEffects.latca_lose,
		SoundEffects.latca_deal_card,
		SoundEffects.latca_open_card,
		SoundEffects.latca_bet,
		SoundEffects.bc_bet_btn_jump,
		SoundEffects.penalty_combine_piece,
	]

static func sound_e14() -> Array:
	return [
		SoundEffects.coin,
		SoundEffects.pop_1,
		SoundEffects.win,
		SoundEffects.lose,
		SoundEffects.swoosh,
		SoundEffects.slot3_big_win,
		SoundEffects.victory_1,
		SoundEffects.coin_collect_jackpot,
	]

static func sound_endless_boss() -> Array:
	return []

# not in Res / SoundEffects (no Godot asset): 
