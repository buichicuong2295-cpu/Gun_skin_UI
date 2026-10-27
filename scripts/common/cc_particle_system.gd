## CCParticleSystem — cc.ParticleSystem (CCParticleSystem.js) running the Cocos particle plists as they are:
## same emitter maths (gravity / radius modes, variances, emit counter), square quads of `size` px, colours
## interpolated per particle. Simulation runs in Cocos space (y up, rotation clockwise), drawn y-down.
## Export: *.plist must be in the export include filter (they are copied raw, not imported).
class_name CCParticleSystem
extends Node2D

enum { MODE_GRAVITY = 0, MODE_RADIUS = 1 }
enum { TYPE_FREE = 0, TYPE_RELATIVE = 1, TYPE_GROUPED = 2 }
const DURATION_INFINITY := -1.0
const START_SIZE_EQUAL_TO_END_SIZE := -1.0
const START_RADIUS_EQUAL_TO_END_RADIUS := -1.0

static var _dictCache: Dictionary = {}  # plist path -> parsed dictionary
# CCParticleCore (the patched spine GDExtension, tools/spine): the particles' init + step in C++ (the GDScript loop
# below ~11 us a particle a frame on a Galaxy A10; a star_net hit bursts 200 particles, a big reward 809). Builds
# without it (the official spine libs) run the GDScript loop.
static var _hasCore := ClassDB.class_exists(&"CCParticleCore")
static var _texCache: Dictionary = {}  # plist path -> Texture2D

var plistFile := ""
var autoRemoveOnFinish := false
var positionType := TYPE_FREE
var emitterMode := MODE_GRAVITY
var duration := 0.0
var life := 0.0
var lifeVar := 0.0
var angle := 0.0
var angleVar := 0.0
var startSize := 0.0
var startSizeVar := 0.0
var endSize := 0.0
var endSizeVar := 0.0
var startSpin := 0.0
var startSpinVar := 0.0
var endSpin := 0.0
var endSpinVar := 0.0
var startColor := Color()  # 0..255 per channel, like cc.color
var startColorVar := Color()
var endColor := Color()
var endColorVar := Color()
var sourcePosition := Vector2.ZERO
var posVar := Vector2.ZERO
var emissionRate := 0.0
var totalParticles := 0
# mode A
var gravity := Vector2.ZERO
var speed := 0.0
var speedVar := 0.0
var radialAccel := 0.0
var radialAccelVar := 0.0
var tangentialAccel := 0.0
var tangentialAccelVar := 0.0
var rotationIsDir := false
# mode B
var startRadius := 0.0
var startRadiusVar := 0.0
var endRadius := 0.0
var endRadiusVar := 0.0
var rotatePerSecond := 0.0
var rotatePerSecondVar := 0.0

var texture: Texture2D = null
var blendSrc := 1
var blendDst := 771

var particleCount := 0:
	set(v):
		particleCount = v
		if _mm:
			_mm.visible_instance_count = v  # pool_ingame zeroes it: the old particles are not drawn again
		if _core and _core.get_count() != v:
			_core.set_count(v)
var _core: RefCounted = null  # CCParticleCore when _hasCore (the per-particle arrays below stay empty)
var _isActive := true
var _elapsed := 0.0
var _emitCounter := 0.0
# the particles, one array per field (a Dictionary per particle cost ~18 us a particle a frame on a Galaxy A10);
# Cocos space (y up), index < particleCount alive
var _ttl := PackedFloat32Array()
var _pos := PackedVector2Array()
var _colorP := PackedColorArray()  # 0..255 per channel
var _deltaColorP := PackedColorArray()
var _size := PackedFloat32Array()
var _deltaSize := PackedFloat32Array()
var _rot := PackedFloat32Array()
var _deltaRot := PackedFloat32Array()
var _startPos := PackedVector2Array()
var _dir := PackedVector2Array()  # gravity mode
var _radialAccelP := PackedFloat32Array()
var _tangentialAccelP := PackedFloat32Array()
var _radius := PackedFloat32Array()  # radius mode
var _deltaRadius := PackedFloat32Array()
var _angleP := PackedFloat32Array()
var _degreesPerSecond := PackedFloat32Array()
# drawn as one MultiMesh (a unit quad per particle): the buffer is written once a frame, the node is not redrawn
var _mm: MultiMesh = null
var _mmBuffer := PackedFloat32Array()  # 8 floats of Transform2D + 4 of colour per particle
const MM_STRIDE := 12


## cc.ParticleSystem.create(plistFile); position comes from sourcePositionx/y like initWithDictionary
static func create(file: String) -> CCParticleSystem:
	var p := CCParticleSystem.new()
	p.initWithFile(file)
	return p


func initWithFile(file: String) -> bool:
	plistFile = file
	var dict := _loadDict(file)
	if dict.is_empty():
		push_warning("CCParticleSystem: cannot read %s" % file)
		return false
	return initWithDictionary(dict)


func initWithDictionary(d: Dictionary) -> bool:
	_initWithTotalParticles(int(_f(d, "maxParticles")))
	angle = _f(d, "angle")
	angleVar = _f(d, "angleVariance")
	duration = _f(d, "duration")
	blendSrc = int(_f(d, "blendFuncSource"))
	blendDst = int(_f(d, "blendFuncDestination"))
	startColor = _color(d, "startColor")
	startColorVar = _color(d, "startColorVariance")
	endColor = _color(d, "finishColor")
	endColorVar = _color(d, "finishColorVariance")
	startSize = _f(d, "startParticleSize")
	startSizeVar = _f(d, "startParticleSizeVariance")
	endSize = _f(d, "finishParticleSize")
	endSizeVar = _f(d, "finishParticleSizeVariance")
	setCocosPosition(Vector2(_f(d, "sourcePositionx"), _f(d, "sourcePositiony")))
	posVar = Vector2(_f(d, "sourcePositionVariancex"), _f(d, "sourcePositionVariancey"))
	startSpin = _f(d, "rotationStart")
	startSpinVar = _f(d, "rotationStartVariance")
	endSpin = _f(d, "rotationEnd")
	endSpinVar = _f(d, "rotationEndVariance")
	emitterMode = int(_f(d, "emitterType"))
	if emitterMode == MODE_GRAVITY:
		gravity = Vector2(_f(d, "gravityx"), _f(d, "gravityy"))
		speed = _f(d, "speed")
		speedVar = _f(d, "speedVariance")
		radialAccel = _f(d, "radialAcceleration")
		radialAccelVar = _f(d, "radialAccelVariance")
		tangentialAccel = _f(d, "tangentialAcceleration")
		tangentialAccelVar = _f(d, "tangentialAccelVariance")
		var rd = d.get("rotationIsDir")
		rotationIsDir = rd != null and (str(rd).to_lower() == "true" or str(rd) == "1")
	elif emitterMode == MODE_RADIUS:
		startRadius = _f(d, "maxRadius")
		startRadiusVar = _f(d, "maxRadiusVariance")
		endRadius = _f(d, "minRadius")
		endRadiusVar = 0.0
		rotatePerSecond = _f(d, "rotatePerSecond")
		rotatePerSecondVar = _f(d, "rotatePerSecondVariance")
	else:
		push_warning("CCParticleSystem: invalid emitterType in %s" % plistFile)
		return false
	life = _f(d, "particleLifespan")
	lifeVar = _f(d, "particleLifespanVariance")
	# Cocos divides by a 0 lifespan too: an infinite rate emits every particle at once (fire.plist big-reward burst)
	emissionRate = totalParticles / life if life != 0 else INF
	setTexture(_loadTexture(plistFile, d))
	_updateBlend()
	return true


func _initWithTotalParticles(n: int) -> void:
	totalParticles = 0
	particleCount = 0
	setTotalParticles(n)
	_isActive = true
	positionType = TYPE_FREE
	emitterMode = MODE_GRAVITY
	autoRemoveOnFinish = false


func setTexture(tex: Texture2D) -> void:
	texture = tex
	queue_redraw()


func setAutoRemoveOnFinish(v: bool) -> void:
	autoRemoveOnFinish = v


func setPositionType(t: int) -> void:
	positionType = t


func setCocosPosition(p: Vector2) -> void:
	position = Vector2(p.x, -p.y)


func setTotalParticles(n: int) -> void:
	totalParticles = n
	if _hasCore:
		if _core == null:
			_core = ClassDB.instantiate(&"CCParticleCore")
		_core.set_total(n)
		_setupMultiMesh(n)
		return
	if _ttl.size() >= n:
		return
	_ttl.resize(n)
	_size.resize(n)
	_deltaSize.resize(n)
	_rot.resize(n)
	_deltaRot.resize(n)
	_radialAccelP.resize(n)
	_tangentialAccelP.resize(n)
	_radius.resize(n)
	_deltaRadius.resize(n)
	_angleP.resize(n)
	_degreesPerSecond.resize(n)
	_pos.resize(n)
	_startPos.resize(n)
	_dir.resize(n)
	_colorP.resize(n)
	_deltaColorP.resize(n)
	_setupMultiMesh(n)


func _setupMultiMesh(n: int) -> void:
	if _mm != null and _mm.instance_count >= n:
		return
	if _mm == null:
		_mm = MultiMesh.new()
		_mm.transform_format = MultiMesh.TRANSFORM_2D
		_mm.use_colors = true
		_mm.mesh = QuadMesh.new()  # 1 x 1 around the origin
	_mm.instance_count = n
	_mm.visible_instance_count = particleCount
	if _core == null:
		_mmBuffer.resize(n * MM_STRIDE)


func isActive() -> bool:
	return _isActive


func isFull() -> bool:
	return particleCount >= totalParticles


## stop emitting; living particles run until they die
func stopSystem() -> void:
	_isActive = false
	_elapsed = duration
	_emitCounter = 0.0


## kill every living particle and emit again
func resetSystem() -> void:
	_isActive = true
	_elapsed = 0.0
	if _core:
		_core.kill_all()
		return
	for i in particleCount:
		_ttl[i] = 0.0


func addParticle() -> bool:
	if isFull():
		return false
	if _core:
		particleCount = _core.emit(1, _params(), _emitterPos())
		return true
	_initParticle(particleCount)
	particleCount += 1
	return true


static func _rnd() -> float:
	return randf() * 2.0 - 1.0  # cc.randomMinus1To1


func _initParticle(i: int) -> void:
	var ttl := maxf(0.0, life + lifeVar * _rnd())
	_ttl[i] = ttl
	_pos[i] = sourcePosition + Vector2(posVar.x * _rnd(), posVar.y * _rnd())
	var s := Color(clampf(startColor.r + startColorVar.r * _rnd(), 0, 255), clampf(startColor.g + startColorVar.g * _rnd(), 0, 255),
		clampf(startColor.b + startColorVar.b * _rnd(), 0, 255), clampf(startColor.a + startColorVar.a * _rnd(), 0, 255))
	var e := Color(clampf(endColor.r + endColorVar.r * _rnd(), 0, 255), clampf(endColor.g + endColorVar.g * _rnd(), 0, 255),
		clampf(endColor.b + endColorVar.b * _rnd(), 0, 255), clampf(endColor.a + endColorVar.a * _rnd(), 0, 255))
	_colorP[i] = s
	_deltaColorP[i] = Color((e.r - s.r) / ttl, (e.g - s.g) / ttl, (e.b - s.b) / ttl, (e.a - s.a) / ttl) if ttl > 0 else Color(0, 0, 0, 0)
	var startS := maxf(0.0, startSize + startSizeVar * _rnd())
	_size[i] = startS
	if endSize == START_SIZE_EQUAL_TO_END_SIZE:
		_deltaSize[i] = 0.0
	else:
		var endS := maxf(0.0, endSize + endSizeVar * _rnd())
		_deltaSize[i] = (endS - startS) / ttl if ttl > 0 else 0.0
	var startA := startSpin + startSpinVar * _rnd()
	var endA := endSpin + endSpinVar * _rnd()
	_rot[i] = startA
	_deltaRot[i] = (endA - startA) / ttl if ttl > 0 else 0.0
	_startPos[i] = _emitterPos()
	var a := deg_to_rad(angle + angleVar * _rnd())
	if emitterMode == MODE_GRAVITY:
		var sp := speed + speedVar * _rnd()
		_dir[i] = Vector2(cos(a), sin(a)) * sp
		_radialAccelP[i] = radialAccel + radialAccelVar * _rnd()
		_tangentialAccelP[i] = tangentialAccel + tangentialAccelVar * _rnd()
		if rotationIsDir:
			_rot[i] = -rad_to_deg(_dir[i].angle())
	else:
		var sr := startRadius + startRadiusVar * _rnd()
		var er := endRadius + endRadiusVar * _rnd()
		_radius[i] = sr
		_deltaRadius[i] = 0.0 if endRadius == START_RADIUS_EQUAL_TO_END_RADIUS or ttl <= 0 else (er - sr) / ttl
		_angleP[i] = a
		_degreesPerSecond[i] = deg_to_rad(rotatePerSecond + rotatePerSecondVar * _rnd())


## convertToWorldSpace(0,0) for TYPE_FREE, the node position for TYPE_RELATIVE (both in Cocos y-up)
func _emitterPos() -> Vector2:
	if positionType == TYPE_FREE:
		var g := get_global_transform().origin if is_inside_tree() else position
		return Vector2(g.x, -g.y)
	if positionType == TYPE_RELATIVE:
		return Vector2(position.x, -position.y)
	return Vector2.ZERO


func _process(dt: float) -> void:
	var t0 := Time.get_ticks_usec()
	_step(dt)
	DebugOverlay.addPart(&"particleProc", t0)
	DebugOverlay.addCount(&"particles", particleCount)


## the emitter's settings for CCParticleCore.emit (its Param order)
func _params() -> PackedFloat32Array:
	return PackedFloat32Array([life, lifeVar,
		startColor.r, startColor.g, startColor.b, startColor.a, startColorVar.r, startColorVar.g, startColorVar.b, startColorVar.a,
		endColor.r, endColor.g, endColor.b, endColor.a, endColorVar.r, endColorVar.g, endColorVar.b, endColorVar.a,
		startSize, startSizeVar, endSize, endSizeVar, startSpin, startSpinVar, endSpin, endSpinVar,
		sourcePosition.x, sourcePosition.y, posVar.x, posVar.y, angle, angleVar, emitterMode,
		speed, speedVar, radialAccel, radialAccelVar, tangentialAccel, tangentialAccelVar, 1.0 if rotationIsDir else 0.0,
		startRadius, startRadiusVar, endRadius, endRadiusVar, rotatePerSecond, rotatePerSecondVar])


## _step on CCParticleCore: the same emitter, the particles in C++
func _stepCore(dt: float) -> void:
	if _isActive and emissionRate > 0:
		var rate := 1.0 / emissionRate
		if particleCount < totalParticles:
			_emitCounter += dt
		var n := 0
		while particleCount + n < totalParticles and _emitCounter > rate:
			n += 1
			_emitCounter -= rate
		if n > 0:
			particleCount = _core.emit(n, _params(), _emitterPos())
		_elapsed += dt
		if duration != DURATION_INFINITY and duration < _elapsed:
			stopSystem()
	if not visible:
		return
	var before := particleCount
	particleCount = _core.step(dt, emitterMode, gravity, positionType, _emitterPos())
	if particleCount == 0 and before > 0 and autoRemoveOnFinish:
		queue_free()
		return
	if particleCount > 0:
		_mm.buffer = _core.get_buffer()


func _step(dt: float) -> void:
	if _core:
		_stepCore(dt)
		return
	if _isActive and emissionRate > 0:
		var rate := 1.0 / emissionRate
		if particleCount < totalParticles:
			_emitCounter += dt
		while particleCount < totalParticles and _emitCounter > rate:
			addParticle()
			_emitCounter -= rate
		_elapsed += dt
		if duration != DURATION_INFINITY and duration < _elapsed:
			stopSystem()
	var current := _emitterPos()
	if visible:
		var i := 0
		while i < particleCount:
			var ttl := _ttl[i] - dt
			_ttl[i] = ttl
			if ttl > 0:
				var pos: Vector2
				if emitterMode == MODE_GRAVITY:
					pos = _pos[i]
					var radial := pos.normalized() if pos != Vector2.ZERO else Vector2.ZERO
					var tangential := Vector2(-radial.y, radial.x) * _tangentialAccelP[i]
					radial *= _radialAccelP[i]
					var dir := _dir[i] + (radial + tangential + gravity) * dt
					_dir[i] = dir
					pos += dir * dt
				else:
					var ang := _angleP[i] + _degreesPerSecond[i] * dt
					var rad := _radius[i] + _deltaRadius[i] * dt
					_angleP[i] = ang
					_radius[i] = rad
					pos = Vector2(-cos(ang) * rad, -sin(ang) * rad)
				_pos[i] = pos
				var c := _colorP[i] + _deltaColorP[i] * dt
				_colorP[i] = c
				var size := maxf(0.0, _size[i] + _deltaSize[i] * dt)
				_size[i] = size
				var rot := _rot[i] + _deltaRot[i] * dt
				_rot[i] = rot
				if positionType == TYPE_FREE or positionType == TYPE_RELATIVE:
					pos -= current - _startPos[i]
				# the quad: size px, turned clockwise by rot degrees, at (pos.x, -pos.y); y scale -1 so the QuadMesh's
				# texture is upright in the y-down canvas
				var r := deg_to_rad(rot)
				var cs := cos(r) * size
				var sn := sin(r) * size
				var k := i * MM_STRIDE
				_mmBuffer[k] = cs
				_mmBuffer[k + 1] = sn
				_mmBuffer[k + 2] = 0.0
				_mmBuffer[k + 3] = pos.x
				_mmBuffer[k + 4] = sn
				_mmBuffer[k + 5] = -cs
				_mmBuffer[k + 6] = 0.0
				_mmBuffer[k + 7] = -pos.y
				_mmBuffer[k + 8] = clampf(c.r, 0, 255) / 255.0
				_mmBuffer[k + 9] = clampf(c.g, 0, 255) / 255.0
				_mmBuffer[k + 10] = clampf(c.b, 0, 255) / 255.0
				_mmBuffer[k + 11] = clampf(c.a, 0, 255) / 255.0
				i += 1
			else:
				var last := particleCount - 1
				if i != last:
					_moveParticle(last, i)
				particleCount -= 1
				if particleCount == 0 and autoRemoveOnFinish:
					queue_free()
					return
		if particleCount > 0:
			_mm.buffer = _mmBuffer
		_mm.visible_instance_count = particleCount


## the dying particle `to` takes the last one's place (`from`); its buffer entry is written in this same step
func _moveParticle(from: int, to: int) -> void:
	_ttl[to] = _ttl[from]
	_pos[to] = _pos[from]
	_colorP[to] = _colorP[from]
	_deltaColorP[to] = _deltaColorP[from]
	_size[to] = _size[from]
	_deltaSize[to] = _deltaSize[from]
	_rot[to] = _rot[from]
	_deltaRot[to] = _deltaRot[from]
	_startPos[to] = _startPos[from]
	_dir[to] = _dir[from]
	_radialAccelP[to] = _radialAccelP[from]
	_tangentialAccelP[to] = _tangentialAccelP[from]
	_radius[to] = _radius[from]
	_deltaRadius[to] = _deltaRadius[from]
	_angleP[to] = _angleP[from]
	_degreesPerSecond[to] = _degreesPerSecond[from]


## where particle i (< particleCount) was drawn in the last step, in the node's space (tests)
func getParticlePosition(i: int) -> Vector2:
	if _core:
		return _core.get_particle_position(i)
	return Vector2(_mmBuffer[i * MM_STRIDE + 3], _mmBuffer[i * MM_STRIDE + 7])


func _draw() -> void:
	var t0 := Time.get_ticks_usec()
	if texture and _mm:
		draw_multimesh(_mm, texture)
	DebugOverlay.addPart(&"particleDraw", t0)


## (x, ONE) -> additive; anything else -> normal mix (native Cocos premultiplies PNGs, so ONE / ONE_MINUS_SRC_ALPHA is plain alpha)
func _updateBlend() -> void:
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD if blendDst == 1 else CanvasItemMaterial.BLEND_MODE_MIX
	material = m


static func _f(d: Dictionary, key: String) -> float:
	var v = d.get(key)
	if v == null or (v is String and v == ""):
		return 0.0
	return float(v)


static func _color(d: Dictionary, prefix: String) -> Color:
	return Color(_f(d, prefix + "Red") * 255, _f(d, prefix + "Green") * 255, _f(d, prefix + "Blue") * 255, _f(d, prefix + "Alpha") * 255)


static func _loadDict(file: String) -> Dictionary:
	if _dictCache.has(file):
		return _dictCache[file]
	var d := PlistReader.readFile(file)
	_dictCache[file] = d
	return d


## textureFileName next to the plist (imported png), else the embedded gzip+base64 textureImageData
static func _loadTexture(file: String, d: Dictionary) -> Texture2D:
	if _texCache.has(file):
		return _texCache[file]
	var tex: Texture2D = null
	var name := str(d.get("textureFileName", ""))
	if name != "":
		var path := file.get_base_dir().path_join(name)
		if ResourceLoader.exists(path):
			tex = load(path)
	if tex == null:
		var data := str(d.get("textureImageData", ""))
		if data != "":
			var raw := Marshalls.base64_to_raw(data)
			if raw.size() > 2 and raw[0] == 0x1f and raw[1] == 0x8b:
				raw = raw.decompress_dynamic(-1, FileAccess.COMPRESSION_GZIP)
			var img := Image.new()
			if img.load_png_from_buffer(raw) == OK:
				tex = ImageTexture.create_from_image(img)
			else:
				push_warning("CCParticleSystem: embedded texture of %s is not a png" % file)
	_texCache[file] = tex
	return tex


## cc.ParticleSun (CCParticleExamples): 350 particles, endless, speed 20 +- 5 all around, life 1 +- 0.5, size 30 +- 10,
## orange (194, 64, 31) to black, additive, fire.png
static func createSun(numberOfParticles: int = 350) -> CCParticleSystem:
	var p := CCParticleSystem.new()
	p._initWithTotalParticles(numberOfParticles)
	p.duration = DURATION_INFINITY
	p.emitterMode = MODE_GRAVITY
	p.gravity = Vector2.ZERO
	p.radialAccel = 0
	p.radialAccelVar = 0
	p.speed = 20
	p.speedVar = 5
	p.angle = 90
	p.angleVar = 360
	p.posVar = Vector2.ZERO
	p.life = 1
	p.lifeVar = 0.5
	p.startSize = 30
	p.startSizeVar = 10
	p.endSize = START_SIZE_EQUAL_TO_END_SIZE
	p.emissionRate = numberOfParticles / p.life
	p.startColor = Color(194, 64, 31, 255)
	p.startColorVar = Color(0, 0, 0, 0)
	p.endColor = Color(0, 0, 0, 255)
	p.endColorVar = Color(0, 0, 0, 0)
	p.blendSrc = 770
	p.blendDst = 1  # additive
	p._updateBlend()
	p.setTexture(load(Res.bullet_trail_fire_png))
	return p
