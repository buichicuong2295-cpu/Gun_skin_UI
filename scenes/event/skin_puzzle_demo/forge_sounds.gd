## The sounds of the forging board, taken from the game's own sound files: the unlock chime for a piece opened (it rises
## in pitch with every piece) and the soft "lose" for a miss. They were picked in the CHEAT menu during testing and are
## fixed now; there is no choice to make or to store.
extends RefCounted

const SUCCESS_SOUND := SoundEffects.unlock
const FAIL_SOUND := SoundEffects.lose
const FAIL_PITCH := 0.8


## Piece opened: pitch rises from low (1st piece) to high (9th).
static func play_success(opened: int) -> void:
	var pitch := 0.85 + 0.45 * float(clampi(opened, 1, 9) - 1) / 8.0
	Sound.playSoundEffect(SUCCESS_SOUND, false, pitch)


static func play_fail() -> void:
	Sound.playSoundEffect(FAIL_SOUND, false, FAIL_PITCH)
