extends Node3D

const Model = preload("res://game/mesh.gd")
const LEAVES = ["ffe068", "ef8b2f", "d84b30", "ffad37", "c55526", "9cab41", "ee6730"]
const BARK = Color("824334")
const WOOD = Color("b9693d")
const LIGHT = Color("eea254")
const TEAL = Color("177a75")
var rng = RandomNumberGenerator.new()
var map
var nuts = []
var acorns = []
var motes = []
var traps = []
var clock = 0.0
var pile = []


func model(mesh, pos):
	var node = MeshInstance3D.new()
	node.mesh = mesh
	add_child(node)
	node.position = pos
	return node


func shade():
	return Color(LEAVES[rng.randi_range(0, LEAVES.size() - 1)])


func setup(course):
	rng.seed = 526
	map = course
	var env = Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	var sky = ProceduralSkyMaterial.new()
	sky.sky_top_color = Color("4ab4dd")
	sky.sky_horizon_color = Color("bde5ec")
	sky.sky_curve = 0.28
	sky.ground_horizon_color = sky.sky_horizon_color
	env.sky.sky_material = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("ffefed")
	env.ambient_light_energy = 0.42
	env.fog_enabled = true
	env.fog_light_color = Color("f4ded1")
	env.fog_density = 0.0036
	var world = WorldEnvironment.new()
	world.environment = env
	add_child(world)
	var sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52, -32, 0)
	sun.light_energy = 0.32
	sun.light_color = Color("fff2db")
	sun.shadow_enabled = not (OS.has_feature("mobile") or OS.has_feature("web"))
	sun.directional_shadow_max_distance = 65
	sun.shadow_bias = 0.06
	add_child(sun)
	var garden = Model.new()
	garden.box(Vector3.DOWN * 0.5, Vector3(260, 0.9, 260), Color("70a453"))
	for i in 4:
		var rot = Basis(Vector3.UP, i * PI / 2)
		for j in range(-20, 21):
			garden.box(
				rot * Vector3(j * 4, 4, -81),
				Vector3(3.92, rng.randf_range(7.7, 9.1), 0.7),
				WOOD.lightened(rng.randf_range(0, 0.18)),
				rot
			)
			if j % 3 == 0:
				garden.rod(rot * Vector3(j * 4, 0, -80), rot * Vector3(j * 4, 9, -80), 0.78, 0.68, BARK)
		for j in [2, 6]:
			garden.box(rot * Vector3(0, j, -80), Vector3(162, 0.7, 0.6), BARK, rot)
		for j in range(-3, 4):
			var base = rot * Vector3(j * 32, 0, -105)
			var h = rng.randf_range(14, 24)
			garden.box(
				base + Vector3.UP * h / 2,
				Vector3(28, h, 24),
				[Color("498882"), Color("df8660"), Color("f7c985")][abs(j + i) % 3],
				rot
			)
			garden.rod(base + Vector3.UP * h, base + Vector3.UP * (h + 10), 21, 1, Color("724458"), 4)
			for k in [-7, 7]:
				garden.box(base + rot * Vector3(k, h - 5, 12), Vector3(4, 5, 0.6), Color("fff0af"), rot)
		for j in 15:
			var p = rot * Vector3(rng.randf_range(-83, 83), 0, -rng.randf_range(74, 93))
			var h = rng.randf_range(9, 27)
			garden.rod(p, p + Vector3.UP * h, 2.1, 0.9, BARK, 7)
			garden.ball(p + Vector3.UP * h, Vector3(8, 11, 8), shade(), 8)
		for j in 3:
			var p = rot * Vector3(rng.randf_range(-90, 90), rng.randf_range(32, 56), -115)
			for k in 5:
				garden.ball(
					p + Vector3(k * 6, rng.randf_range(0, 5), 0), Vector3(10, 5, 7), Color("fffcdf"), 8
				)
	for i in 590:
		var p = Vector3(rng.randf_range(-78, 78), 0.07, rng.randf_range(-78, 78))
		garden.leaf(p, rng.randf_range(0.5, 1.9), shade(), rng.randf() * TAU)
		if i % 5 == 0:
			for j in 5:
				garden.tri(
					p + Vector3.RIGHT * 0.2,
					p - Vector3.RIGHT * 0.2,
					p + Vector3(rng.randf_range(-1, 1), rng.randf_range(0.5, 1.3), rng.randf_range(-1, 1)),
					Color("769448")
				)
	model(garden.finish(), Vector3.ZERO)
	for path in course.paths:
		branch(path)
	for tree in course.trees:
		oak(tree)
	for p in course.springs:
		mushroom(p)
	for golden in [false, true]:
		acorns.append(acorn(golden))
	for i in map.food.size():
		nuts.append(model(acorns[int(i % 11 == 5)], map.food[i] + Vector3.UP))
	for i in 24:
		var nut = model(
			acorns[int(i % 6 == 0)],
			Vector3(rng.randf_range(-1, 1), 12.25 + i * 0.055, rng.randf_range(-1, 1))
		)
		nut.rotation.z = rng.randf() * PI
		pile.append(nut)
		nut.hide()
	for i in 4:
		var trap = model(acorns[0], Vector3.ZERO)
		trap.scale = Vector3.ONE * 1.3
		traps.append(trap)
		trap.hide()
	var confetti = Model.new()
	for i in 135:
		confetti.leaf(
			Vector3(rng.randf_range(-47, 47), rng.randf_range(0, 28), rng.randf_range(-47, 47)),
			0.45,
			shade(),
			rng.randf() * TAU
		)
	for i in 5:
		motes.append(model(confetti.finish() if i == 0 else motes[0].mesh, Vector3.ZERO))


func branch(path):
	var m = Model.new()
	var w = path.width
	var pts = path.points
	var prev = []
	var colors = [
		Color("ecaa56"),
		Color("ce8142"),
		Color("de914a"),
		Color("efad5c"),
		Color("a65733"),
		BARK,
		Color("603436"),
		BARK,
		Color("a65733")
	]
	var section = [
		Vector2(-1, -0.05),
		Vector2(-0.86, 0),
		Vector2(-0.31, 0),
		Vector2(0.48, 0),
		Vector2(0.86, 0),
		Vector2(1, -0.05),
		Vector2(0.77, -0.56),
		Vector2(0, -0.83),
		Vector2(-0.77, -0.56)
	]
	for i in pts.size():
		var p = pts[i]
		var dir = (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]).normalized()
		var side = dir.cross(Vector3.UP).normalized()
		var ring = []
		for v in section:
			ring.append(p + side * v.x * w + Vector3.UP * (v.y * w - 0.02))
		for j in ring.size():
			var k = (j + 1) % ring.size()
			if i:
				m.quad(prev[j], ring[j], ring[k], prev[k], colors[j])
			if i == 0 or i == pts.size() - 1:
				m.tri(p - Vector3.UP, ring[j], ring[k], LIGHT)
		if i % 3 == 0:
			var sign_x = 1 if rng.randf() > 0.5 else -1
			var start = p + side * sign_x * w * 0.82
			m.leaf(start + Vector3.UP * 0.045, 0.57, shade(), rng.randf() * TAU)
			if i % 9 == 0:
				var tip = start + side * sign_x * 2.1 - Vector3.UP * 0.35
				m.rod(start - Vector3.UP * 0.63, tip, 0.38, 0.12, BARK, 7)
				m.ball(tip, Vector3(1.7, 0.93, 1.4), shade(), 7)
		prev = ring
	model(m.finish(), Vector3.ZERO)


func oak(p):
	var is_great_hollow = p == map.HOME
	var radius = 7.5 if is_great_hollow else 5.5
	var m = Model.new()
	m.rod(Vector3.DOWN * 13, Vector3.DOWN, 3.38, 3.15, BARK, 15)
	for j in 12:
		var d = Vector3.RIGHT.rotated(Vector3.UP, j * TAU / 12)
		m.rod(d * 2.8 - Vector3.UP * 12, d * 3.0, 0.68, 0.49, WOOD if j % 3 else BARK)
		m.rod(d * 2 - Vector3.UP * 9, d * 7 - Vector3.UP * 12, 1.55, 0.25, BARK)
	m.rod(Vector3.DOWN * 2.8, Vector3.DOWN * 0.3, 3.3, radius, BARK, 24)
	m.rod(Vector3.DOWN * 0.32, Vector3.ZERO, radius, radius, LIGHT, 36)
	for r in [radius * 0.71, radius * 0.87, radius * 0.98]:
		for i in 36:
			var a = Vector3.RIGHT.rotated(Vector3.UP, i * TAU / 36) * r
			m.rod(a, a.rotated(Vector3.UP, TAU / 36), 0.055, 0.055, WOOD, 5)
	if is_great_hollow:
		m.rod(Vector3.UP * 0.01, Vector3.UP * 0.06, 2.6, 2.6, Color("573238"), 28)
		for i in 32:
			var a = Vector3.RIGHT.rotated(Vector3.UP, i * TAU / 32) * 2.6
			m.rod(a, a + Vector3.UP * 0.43, 0.29, 0.28, TEAL if i % 2 else Color("22988b"), 8)
		for i in 4:
			var d = Vector3(1, 0, 1).rotated(Vector3.UP, i * PI / 2)
			var post = d * 4
			m.rod(post, post + Vector3.UP * 4, 0.19, 0.15, BARK)
			m.ball(post + Vector3.UP * 4, Vector3.ONE * 0.29, Color("ffdf70"))
			var last = post + Vector3.UP * 3.8
			for j in range(1, 9):
				var t = j / 8.0
				var next = (
					post.lerp(post.rotated(Vector3.UP, PI / 2), t) + Vector3.UP * (3.8 - sin(t * PI) * 0.48)
				)
				m.rod(last, next, 0.027, 0.027, BARK, 5)
				m.tri(
					last,
					next,
					(last + next) * 0.5 - Vector3.UP * 0.63,
					[TEAL, Color("f95136"), Color("ffe9a0")][j % 3]
				)
				last = next
		m.rod(Vector3(2.6, 0, 0), Vector3(2.6, 1.4, 0), 0.13, 0.13, BARK)
		m.rod(Vector3(2.6, 1, 0), Vector3(2.6, 1.6, 0), 0.44, 0.22, Color.GOLD)
	else:
		var axis = Vector3(p.x, 0, p.z).normalized()
		var trunk = axis * 8
		var side = axis.cross(Vector3.UP)
		for x in [-1, 1]:
			m.rod(
				trunk + side * x * 3.8 - Vector3.UP * 11,
				trunk + side * x * 3.8 + Vector3.UP * 5,
				1.55,
				1.72,
				BARK
			)
		m.rod(trunk + Vector3.UP * 3.8, trunk + Vector3.UP * 17, 5.15, 2.7, BARK, 12)
		for i in 11:
			var d = Vector3.RIGHT.rotated(Vector3.UP, i * TAU / 11)
			var tip = trunk + d * rng.randf_range(5, 12) + Vector3.UP * rng.randf_range(9, 17)
			m.rod(trunk + Vector3.UP * 6, tip, 1.64, 0.45, BARK)
			m.ball(tip, Vector3(7.4, 4.8, 6.5), shade(), 10)
			m.ball(tip + Vector3.UP * 3, Vector3(5.8, 4.5, 6.4), shade(), 9)
		for i in 3:
			var top = axis * (4.6 + i * 2.5) + Vector3.UP * (3.4 - i * 0.56)
			m.rod(top - side * 2.7, top + side * 2.7, 0.27, 0.24, WOOD)
			for x in [-1, 1]:
				m.ball(top + side * x * 1.83 - Vector3.UP * 0.27, Vector3.ONE * 0.26, Color("fff192"))
	model(m.finish(), p)


func mushroom(p):
	var m = Model.new()
	m.rod(Vector3.ZERO, Vector3.UP, 0.65, 0.42, Color("fff0b0"))
	m.ball(Vector3.UP * 0.79, Vector3(2.35, 0.69, 2.35), Color("e84a36"), 14)
	for i in 8:
		m.ball(
			Vector3(1.5, 1.29, 0).rotated(Vector3.UP, i * PI / 4),
			Vector3(0.29, 0.07, 0.29),
			Color("fff2bf"),
			8
		)
	m.ball(Vector3.UP * 1.45, Vector3(0.43, 0.05, 0.43), Color("fff2bf"))
	model(m.finish(), p)


func acorn(golden):
	var m = Model.new()
	m.ball(Vector3.ZERO, Vector3(0.46, 0.57, 0.46), Color("fff139") if golden else Color("ffb54a"), 12)
	m.rod(Vector3.DOWN * 0.49, Vector3.DOWN * 0.65, 0.18, 0.02, WOOD)
	m.ball(Vector3.UP * 0.31, Vector3(0.56, 0.3, 0.56), Color("f39f11") if golden else Color("81402b"), 12)
	m.rod(Vector3.UP * 0.51, Vector3(0.14, 0.83, 0), 0.085, 0.058, BARK)
	m.leaf(Vector3.UP * 0.62, 0.65, Color("98c945"), 2.8)
	if golden:
		for i in 4:
			var a = Vector3.RIGHT.rotated(Vector3.UP, PI / 2 * i)
			m.ball(a * 0.84 + Vector3.UP * 0.22, Vector3(0.095, 0.24, 0.095), Color("fff59c"), 6)
	return m.finish()


func animate(dt, game):
	clock += dt
	for i in motes.size():
		motes[i].position = Vector3(
			sin(clock * 0.38 + i) * 5, fposmod(28 + i * 5.6 - clock * 1.4, 28) - 14, i * 13 - 26
		)
	for i in nuts.size():
		var nut = nuts[i]
		var flying = game and game.loose.has(i)
		nut.visible = not game or flying or game.fruit[i] <= game.time
		if nut.visible:
			nut.position = (
				game.loose[i].pos
				if flying
				else map.food[i] + Vector3.UP * (0.87 + sin(i + clock * 3.5) * 0.12)
			)
			nut.rotation.y = clock * 1.6 + i
			nut.rotation.z = sin(i + clock * 2) * 0.19
	for i in pile.size():
		pile[i].visible = not game or game.stash * 24 > i * game.goal
	for i in traps.size():
		traps[i].visible = game and i < game.traps.size()
		if traps[i].visible:
			traps[i].position = game.traps[i].pos + Vector3.UP * 0.6
			traps[i].rotation.z = PI
