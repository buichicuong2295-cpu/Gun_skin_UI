## EndlessBossSkillClock — ported from SkillClock in src/game/endless-boss/view/play/EndlessBossSkill.js
## One phase of a skill: duration / elapsed in play ms, start / tick / finish callbacks.
class_name EndlessBossSkillClock
extends RefCounted

## ms
var duration := 0.0
var elapsedTime := 0.0
var startTime := 0.0
var endTime := 0.0
var isRunning := false
var isFinished := false
var onStartCallback: Callable = Callable()
var onFinishCallback: Callable = Callable()
var onTickCallback: Callable = Callable()

## (a 0 start falls back to the clock time, like the JS: only end - start = duration matters)
func start(startTimestamp: float = 0, elapsed: float = 0) -> void:
	startTime = startTimestamp if startTimestamp else float(Time.get_ticks_msec())
	endTime = startTime + duration
	elapsedTime = elapsed
	isRunning = true
	isFinished = false
	if onStartCallback.is_valid():
		onStartCallback.call()

## dt: seconds
func tick(dt: float) -> void:
	if not isRunning:
		return
	if onTickCallback.is_valid():
		onTickCallback.call(dt)
	elapsedTime += dt * 1000
	if startTime + elapsedTime >= endTime:
		finish()

func finish() -> void:
	isFinished = true
	isRunning = false
	startTime = 0
	endTime = 0
	elapsedTime = 0
	if onFinishCallback.is_valid():
		onFinishCallback.call()
