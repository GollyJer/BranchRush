extends Node3D

enum { LEAVES, RAIN, SNOW, FIREFLIES }

# Authored combinations keep the takeoff arrows readable even in mist and moonlight.
const SKIES = [
	{
		label = "Dawn · Valley mist",
		top = "849bce",
		horizon = "ffd3b0",
		sun = "ffbb79",
		ambient = "dfd6ef",
		energy = 0.76,
		angle = -20,
		visibility = 68.0,
		kind = LEAVES,
		color = "ffbf5c",
		breeze = 0.6,
		count = 155
	},
	{
		label = "Morning · Sun shower",
		top = "489ecb",
		horizon = "b9dfe9",
		sun = "ffe9a6",
		ambient = "d6e8ff",
		energy = 0.89,
		angle = -38,
		visibility = 95.0,
		kind = RAIN,
		color = "dcf6ff",
		breeze = 2.2,
		count = 1250
	},
	{
		label = "Noon · Breezy",
		top = "308ce3",
		horizon = "a6e0ee",
		sun = "ffefc5",
		ambient = "c8e2ff",
		energy = 1.05,
		angle = -65,
		visibility = 125.0,
		kind = LEAVES,
		color = "ffe568",
		breeze = -4.2,
		count = 330
	},
	{
		label = "Afternoon · Rain",
		top = "3c5477",
		horizon = "94acbf",
		sun = "bdd9f6",
		ambient = "b0c8ed",
		energy = 0.68,
		angle = -48,
		visibility = 77.0,
		kind = RAIN,
		color = "c4ecff",
		breeze = -5.5,
		count = 1850
	},
	{
		label = "Sunset · Gusts",
		top = "805799",
		horizon = "ffa46b",
		sun = "ff9352",
		ambient = "ffc4a8",
		energy = 1.0,
		angle = -19,
		visibility = 101.0,
		kind = LEAVES,
		color = "ffad35",
		breeze = 6.3,
		count = 425
	},
	{
		label = "Dusk · Snow flurries",
		top = "484f98",
		horizon = "cac7f7",
		sun = "cae3ff",
		ambient = "b1c4ff",
		energy = 0.71,
		angle = -27,
		visibility = 82.0,
		kind = SNOW,
		color = "f7fcff",
		breeze = -1.65,
		count = 1150
	},
	{
		label = "Moonlight · Fireflies",
		top = "10173c",
		horizon = "435992",
		sun = "a1caff",
		ambient = "91aaff",
		energy = 0.65,
		angle = -44,
		visibility = 94.0,
		kind = FIREFLIES,
		color = "fff06a",
		breeze = 0.0,
		count = 430
	}
]
const PARTICLES = preload("res://game/weather.gdshader")
var rng = RandomNumberGenerator.new()
var choice = -1
var sun = DirectionalLight3D.new()
var particles = MultiMeshInstance3D.new()
var material = ShaderMaterial.new()
var env = Environment.new()
var dome = ProceduralSkyMaterial.new()
var elapsed = 0.0
var lightweight = OS.has_feature("mobile") or OS.has_feature("web")
var foliage = Color.WHITE


func _ready():
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	env.sky.sky_material = dome
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_depth_begin = 6
	env.fog_depth_curve = 1.1
	env.fog_density = 1.0
	env.fog_sun_scatter = 0.04
	sun.shadow_enabled = not lightweight
	sun.directional_shadow_max_distance = 58
	sun.shadow_bias = 0.08
	add_child(sun)
	material.shader = PARTICLES
	var quad = QuadMesh.new()
	quad.material = material
	particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var batch = MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_custom_data = true
	batch.mesh = quad
	batch.custom_aabb = AABB(Vector3(-20, -12, -24), Vector3(40, 24, 48))
	var maximum = 0
	for sky in SKIES:
		maximum = maxi(maximum, sky.count)
	batch.instance_count = maximum
	for i in maximum:
		batch.set_instance_transform(i, Transform3D.IDENTITY)
		batch.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), rng.randf(), rng.randf()))
	particles.multimesh = batch
	add_child(particles)
	hide()


func pick(peers, generation):
	if peers.size() > 1:
		# Both sides know the random connection IDs and the round number.
		var ids = peers.duplicate()
		ids.sort()
		return posmod(hash(ids) + generation, SKIES.size())
	if choice < 0:
		return rng.randi_range(0, SKIES.size() - 1)
	return (choice + rng.randi_range(1, SKIES.size() - 1)) % SKIES.size()


func start(index, trail = null):
	choice = index
	var sky = SKIES[choice]
	var horizon = Color(sky.horizon)
	var ambient = Color(sky.ambient)
	dome.sky_top_color = Color(sky.top)
	dome.sky_horizon_color = horizon
	dome.ground_horizon_color = horizon
	dome.ground_bottom_color = Color("294844") * ambient
	dome.sky_curve = 0.42
	env.ambient_light_color = ambient
	env.ambient_light_energy = 0.84 if trail else 0.45
	env.fog_light_color = horizon
	env.fog_depth_end = sky.visibility if trail else sky.visibility * 1.65
	sun.rotation_degrees = Vector3(sky.angle, -47 if index < 3 else 48, 0)
	sun.light_color = Color(sky.sun)
	sun.light_energy = sky.energy * (1.0 if trail else 0.38)
	# Leaf cards are unshaded. Tint them separately so they follow the light.
	foliage = ambient.lerp(Color(sky.sun), 0.3) * minf(1.0, sky.energy + 0.08)
	foliage.a = 1.0

	var hollows = Vector4(-500, -500, -500, -500)
	if trail:
		var slot = 0
		for section in trail.sections:
			if section.feature == "hollow":
				hollows[slot] = section.start + 8
				hollows[slot + 1] = section.lip - 6
				slot += 2
	material.set_shader_parameter("hollows", hollows)
	material.set_shader_parameter("kind", sky.kind)
	material.set_shader_parameter("breeze", sky.breeze)
	material.set_shader_parameter("tint", Color(sky.color))
	particles.multimesh.visible_instance_count = roundi(sky.count * (0.74 if lightweight else 1.0))
	elapsed = 0
	show()
	return env


func animate(dt, pos):
	elapsed += dt
	particles.position = pos
	material.set_shader_parameter("elapsed", elapsed)
