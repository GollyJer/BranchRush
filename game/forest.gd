extends Node3D

const Model = preload("res://game/mesh.gd")
const Critter = preload("res://game/critter.gd")
const BARK = preload("res://assets/bark.png")
const LEAVES = preload("res://assets/bough.png")
const HAZE = ["a8c6bd", "81b2b0", "cbadbd"]
const LIGHT = ["ffdf9d", "fff0b8", "ffc596"]
const SKY = ["6dbdde", "669baf", "71528d"]
var rng = RandomNumberGenerator.new()
var trial
var paws = []
var reach = 0.0
var sun
var wood_count = 0
var leaf_count = 0
var wood
var leaves
var props
var nuts = []
var hoops = []
var phantom
var sparks = []
var clock = 0.0


func instance(mesh, at = Vector3.ZERO):
	var node = MeshInstance3D.new()
	node.mesh = mesh
	node.position = at
	add_child(node)
	return node


func material(texture):
	var mat = StandardMaterial3D.new()
	mat.albedo_texture = texture
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if texture == LEAVES:
		mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		mat.alpha_scissor_threshold = 0.47
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return mat


func begin(mat):
	var batch = SurfaceTool.new()
	batch.begin(Mesh.PRIMITIVE_TRIANGLES)
	batch.set_material(mat)
	return batch


func setup(g):
	var lightweight = OS.has_feature("mobile") or OS.has_feature("web")
	trial = g
	rng.seed = 8347 + g.index
	var env = Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	var sky = ProceduralSkyMaterial.new()
	sky.sky_top_color = Color(SKY[g.index])
	sky.sky_horizon_color = Color(HAZE[g.index])
	sky.ground_horizon_color = sky.sky_horizon_color
	sky.ground_bottom_color = Color("294844")
	sky.sky_curve = 0.42
	env.sky.sky_material = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("c1d1e2")
	env.ambient_light_energy = 0.84
	env.fog_enabled = true
	env.fog_light_color = Color(HAZE[g.index])
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_depth_begin = 5
	env.fog_depth_end = 94
	env.fog_depth_curve = 0.96
	env.fog_density = 1.0
	env.fog_sun_scatter = 0.04
	sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-39, -47, 0)
	sun.light_color = Color(LIGHT[g.index])
	sun.light_energy = 0.94
	sun.shadow_enabled = not lightweight
	sun.directional_shadow_max_distance = 58
	sun.shadow_bias = 0.08
	add_child(sun)
	var bark = material(BARK)
	var leaf = material(LEAVES)
	for section in g.sections:
		wood_count = 0
		leaf_count = 0
		wood = begin(bark)
		leaves = begin(leaf)
		props = Model.new()
		var path = section.points
		limb(path, section.width, section.landing, section.gap > 0)
		if section.has("fork"):
			limb(section.fork, 2.65)
			var marker = section.fork[18]
			var start = marker + Vector3.RIGHT * section.side * 1.6
			stick(start + Vector3.DOWN, start + Vector3.UP * 5, 0.19, 0.09)
			for k in 3:
				var tip = start + Vector3.UP * (5 - k * 0.79)
				props.tri(
					tip,
					tip + Vector3(-section.side * 1.7, -0.38, 0),
					tip + Vector3.DOWN * 0.8,
					Color("ffb622")
				)
		if section.feature == "hollow":
			hollow(path, section.width)
		if section.gap:
			launch(path, section.width)
		if section == g.sections.front():
			limb([path[0] + Vector3.BACK * 10, path[0]], section.width, true, false)
		if section.feature == "finish":
			limb([path.back(), path.back() + Vector3.FORWARD * 22], section.width, false, true)
			gate(path.back(), section.width, true)
		else:
			gate(path[5], section.width, false)
		# Leave the cut ends clear of both twigs and the large supporting boughs.
		var first_anchor = 5 if section.landing else 0
		var last_anchor = path.size() - 1 - (5 if section.gap else 0)
		for i in range(0, path.size(), 10):
			var side = 1 if i % 20 == 0 else -1
			var p = path[clampi(i, first_anchor, last_anchor)]
			if section.feature != "hollow" or i < 8 or i > path.size() - 7:
				var base = p + Vector3(side * section.width * 0.74, -1.4, 0)
				var tip = p + Vector3(side * rng.randf_range(6, 10), rng.randf_range(-3, 1), -3)
				stick(base, tip, 0.94, 0.16)
				spray(tip, 3.6)
				spray(base + Vector3(side * 1.7, 0.32, 0), 1.4)
			for j in 3 if lightweight else 5:
				var dir = side if j % 2 == 0 else -side
				var x = dir * (rng.randf_range(12, 19) if j == 0 else rng.randf_range(21, 65))
				var root = p + Vector3(x, rng.randf_range(-5, 5), rng.randf_range(-7, 7))
				tree(root, -dir, j == 0, p)
			# A second layer of crowns keeps the forest floor out of view.
			for j in 3 if lightweight else 5:
				spray(
					(
						p
						+ Vector3(
							rng.randf_range(-24, 24), rng.randf_range(-32, -16), rng.randf_range(-9, 9)
						)
					),
					10.5,
					true
				)
		for mesh in [wood.commit(), leaves.commit(), props.finish()]:
			var chunk = instance(mesh)
			chunk.visibility_range_end = 123 if lightweight else 145
			chunk.visibility_range_end_margin = 10
	var hoop_mesh = make_hoop(g.RING_RADIUS)
	for p in g.rings:
		var hoop = instance(hoop_mesh, p)
		hoop.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		hoop.visibility_range_end = 84
		hoops.append(hoop)
	var nut_mesh = seed_mesh()
	for p in g.course.food:
		var nut = instance(nut_mesh, p)
		nut.scale = Vector3.ONE * 0.56
		nut.visibility_range_end = 65
		nuts.append(nut)
	var flake = Model.new()
	flake.leaf(Vector3.ZERO, 0.12, Color("ffcc55"), 0)
	var flake_mesh = flake.finish()
	for i in 42 if lightweight else 86:
		var mote = instance(flake_mesh)
		mote.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sparks.append(mote)
	for side in [-1, 1]:
		var paw = Model.new()
		paw.rod(Vector3(side * 0.065, -0.14, 0.23), Vector3.ZERO, 0.074, 0.051, Color("ab4b21"), 14)
		paw.ball(Vector3.ZERO, Vector3(0.066, 0.044, 0.093), Color("d67532"), 14)
		for digit in 4:
			var offset = Vector3((digit - 1.5) * 0.029, 0, -0.072 + absf(digit - 1.5) * 0.014)
			paw.ball(offset, Vector3(0.017, 0.022, 0.055), Color("9f4729"), 10)
			paw.rod(
				offset + Vector3.FORWARD * 0.04,
				offset + Vector3(0, -0.009, -0.071),
				0.011,
				0.002,
				Color("4d2c22")
			)
		var foot = instance(paw.finish())
		foot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		foot.hide()
		paws.append(foot)
	phantom = Critter.new()
	add_child(phantom)
	phantom.setup(3)
	var tint = StandardMaterial3D.new()
	tint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	tint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	tint.albedo_color = Color("88ffee70")
	for node in phantom.find_children("*", "MeshInstance3D", true, false):
		node.material_override = tint
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	phantom.hide()
	return env


func vertex(batch, p, normal, uv, color):
	batch.set_normal(normal)
	batch.set_uv(uv)
	batch.set_color(color)
	batch.add_vertex(p)
	if batch == wood:
		wood_count += 1
	else:
		leaf_count += 1


func strip(batch, sides):
	var a = wood_count - 2 * (sides + 1)
	for i in sides:
		var b = a + sides + 1
		for j in [a, b, b + 1, a, b + 1, a + 1]:
			batch.add_index(j)
		a += 1


# The walkable crown is nearly flat, with weathered ridges rolling into the sides.
func limb(points, width, cap_start = true, cap_end = true):
	var sides = 24
	var length = 0.0
	for i in points.size():
		var p = points[i]
		if i:
			length += p.distance_to(points[i - 1])
		var dir = points[mini(i + 1, points.size() - 1)] - points[maxi(0, i - 1)]
		var first = i == 0
		var last = i == points.size() - 1
		var cap = (first and cap_start) or (last and cap_end)
		# Both halves of a continuous join must generate the same ring.
		var join = (first or last) and not cap
		var phase = 0.0 if join else length
		if join:
			dir = Vector3.FORWARD
		var side = dir.cross(Vector3.UP).normalized()
		var up = side.cross(dir).normalized()
		var girth = width * (1.10 + 0.057 * sin(phase * 0.47))
		var rim = []
		for j in sides + 1:
			var a = TAU * (j % sides) / sides
			var ridge = 1 + 0.05 * sin(7 * a + phase * 0.5) + 0.045 * cos(5 * a - phase * 0.26)
			var x = sin(a) * girth * ridge
			var y = (cos(a) - 1) * width * 0.8
			if cos(a) > 0:
				y *= 0.045 + 0.95 * pow(1.0 - cos(a), 4)
			var normal = (side * pow(sin(a), 3) + up * cos(a)).normalized()
			var color = Color("ffdfb3").lerp(
				Color("749850"), smoothstep(0.53, 0.94, absf(sin(a)) + 0.08 * sin(phase))
			)
			color = color.darkened(0.39 * (1 - cos(a)))
			var point = p + side * x + Vector3.UP * y
			vertex(wood, point, normal, Vector2(float(j) * 4 / sides, length / 6), color)
			if cap:
				rim.append(point)
		if i:
			strip(wood, sides)
		if cap:
			if last:
				rim.reverse()
			end_grain(p - Vector3.UP * width * 0.78, rim)


func end_grain(center, rim):
	# Follow the actual bark outline, including its flattened top and ridges.
	var radii = [0.89, 0.69, 0.64, 0.42, 0.37]
	for i in rim.size() - 1:
		var a = rim[i]
		var b = rim[i + 1]
		var outer_a = a
		var outer_b = b
		for band in radii.size():
			var inner_a = center.lerp(a, radii[band])
			var inner_b = center.lerp(b, radii[band])
			var color = Color("bd8151") if band % 2 else Color("915332")
			props.quad(outer_a, outer_b, inner_b, inner_a, color)
			outer_a = inner_a
			outer_b = inner_b
		props.tri(center, outer_a, outer_b, Color("b47446"))


func stick(a, b, r1, r2):
	var axis = (b - a).normalized()
	var side = axis.cross(Vector3.FORWARD if absf(axis.z) < 0.92 else Vector3.UP).normalized()
	var up = side.cross(axis)
	var sides = 10 if r1 > 1 else 6
	var shift = rng.randf_range(0, 6)
	for k in 3:
		var t = k * 0.5
		var p = a.lerp(b, t)
		if k == 1:
			p += side * (r1 * 0.35)
		var r = lerpf(r1, r2, t)
		for i in sides + 1:
			var angle = TAU * i / sides
			var n = side * cos(angle) + up * sin(angle)
			var dir = n * r * (1.0 + 0.095 * sin(3 * angle + shift))
			vertex(
				wood,
				p + dir,
				n,
				Vector2(float(i) * ceilf(r1) / sides, a.distance_to(b) * t / 8),
				Color("b5b58e")
			)
		if k:
			strip(wood, sides)


func tree(p, side, near, track):
	var r = rng.randf_range(1.3, 3.8)
	var crown = p + Vector3(rng.randf_range(-4, 4), rng.randf_range(18, 40), 0)
	stick(p + Vector3.DOWN * 52, crown, r * 1.6, r * 0.35)
	if near:
		stick(p + Vector3.DOWN * 9, track + Vector3.DOWN * 2.7, r * 0.95, 1.25)
	for j in 6 if near else 3:
		var trunk = p + Vector3.UP * rng.randf_range(-13, 17)
		var end = (
			trunk + Vector3(side * rng.randf_range(5, 12), rng.randf_range(3, 8), rng.randf_range(-6, 6))
		)
		if absf(end.x - track.x) < 8 and absf(end.y - track.y) < 8:
			end.y = track.y + 10 if j % 2 else track.y - 10
		stick(trunk, end, r * 0.41, 0.25)
		spray(end, rng.randf_range(6, 11))
	spray(crown, 12)


func spray(origin, radius, low = false):
	var route = trial.center(-origin.z)
	var dy = origin.y - route.y
	var lateral = absf(route.x - origin.x)
	if dy < 7 and dy + radius > -2 and lateral < radius * 1.3 + 3.7:
		radius = (lateral - 3.7) * 0.71
		if radius < 0.65:
			return
	var hue = [Color("ffe478"), Color("aac981"), Color("ffa458")][trial.index]
	for j in 4:
		var a = j * PI / 2 + rng.randf_range(-0.55, 0.55)
		var across = Vector3(cos(a), 0, sin(a)) * radius
		var rise = (
			Vector3.UP * rng.randf_range(0.15, 0.97) * radius + across.rotated(Vector3.UP, PI / 2) * 0.77
		)
		var color = Color("437b54").lerp(hue, rng.randf())
		if low:
			color = color.darkened(0.5)
		var start = leaf_count
		for v in [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]:
			vertex(leaves, origin + across * (v.x - 0.5) * 2 + rise * (1 - v.y), Vector3.UP, v, color)
		for k in [0, 1, 2, 0, 2, 3]:
			leaves.add_index(start + k)


func hollow(path, width):
	var rim = []
	var sides = 20
	var last = path.size() - 7
	for i in range(8, last + 1):
		var p = path[i] + Vector3.UP * 2.8
		var side = (path[i + 1] - path[i - 1]).cross(Vector3.UP).normalized()
		for j in sides + 1:
			var a = TAU * j / sides
			var n = side * sin(a) + Vector3.UP * cos(a)
			var radial = side * sin(a) * (width + 1.1) + Vector3.UP * cos(a) * 3.84
			var pos = p + radial * (1 + 0.059 * sin(4 * a + i * 0.6))
			var light = maxf(0, 1 - minf(i - 8, last - i) * 0.1)
			vertex(
				wood, pos, -n, Vector2(4.0 * j / sides, i / 8.0), Color("927968").lightened(light * 0.42)
			)
			if i in [8, last]:
				rim.append([pos, p + n * 5.4])
			if i % 3 == 0 and j in [5, 6, 14, 15]:
				var shelf = pos - n * 0.23
				props.ball(shelf, Vector3(0.68, 0.17, 0.57), Color("e88121"), 8)
		if i > 8:
			strip(wood, sides)
		if i % 11 == 0:
			var glow = OmniLight3D.new()
			glow.position = p
			glow.omni_range = 9
			glow.light_color = Color("ffbc55")
			glow.light_energy = 1.6
			add_child(glow)

	for pair in rim:
		stick(pair[0], pair[1], 0.81, 1.18)


func launch(path, width):
	for offset in [2, 4, 6]:
		var p = path[-offset] + Vector3.UP * 0.11
		for side in [-1, 1]:
			var a = p + Vector3.RIGHT * side * width * 0.57
			var b = p + Vector3.FORWARD * 0.84
			props.quad(a, b, b + Vector3.BACK * 0.43, a + Vector3.BACK * 0.43, Color("ffe562"))


func gate(p, width, finish):
	for side in [-1, 1]:
		var a = p + Vector3.RIGHT * side * width * 0.97
		var b = a + Vector3.UP * (6 if finish else 3.6) + Vector3.RIGHT * side * 0.38
		stick(a - Vector3.UP * 2, b, 0.27, 0.09)
		var tip = b + Vector3(-side * 1.52, -0.52, 0.4)
		for j in 3:
			var knot = b - Vector3.UP * j * 0.65
			props.tri(
				knot,
				tip - Vector3.UP * j * 0.65,
				knot - Vector3.UP * 0.74,
				Color("31f6cf") if j != 1 else Color("fff7cb")
			)
	if finish:
		var left = p + Vector3(-width - 0.3, 5.75, 0)
		for i in 14:
			var a = left + Vector3.RIGHT * (width + 0.3) * i / 7.0
			var b = a + Vector3.RIGHT * (width + 0.3) / 7.0
			props.tri(a, b, (a + b) * 0.5 - Vector3.UP, Color("ffcb34") if i % 2 else Color("26dabe"))


func make_hoop(radius):
	var m = Model.new()
	for i in 64:
		var a = TAU * i / 64
		var n = Vector3(cos(a), sin(a), 0)
		var b = Vector3(cos(a + TAU / 64), sin(a + TAU / 64), 0)
		var taper = 0.075 if i % 16 in [0, 1, 14, 15] else 0.052
		m.rod(n * radius, b * radius, taper, taper, Color("ffcc37"), 6, false)
		m.rod(n * (radius + 0.16), b * (radius + 0.16), 0.018, 0.018, Color("ffe584"), 4, false)
		if i % 16 == 0:
			var tangent = n.cross(Vector3.BACK) * 0.135
			var p = n * (radius + 0.08)
			m.quad(p + tangent, p + n * 0.29, p - tangent, p - n * 0.24, Color("ffffd6"))
	var mesh = m.finish()
	var mat = mesh.surface_get_material(0)
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return mesh


func seed_mesh():
	var m = Model.new()
	m.ball(Vector3.ZERO, Vector3(0.41, 0.55, 0.41), Color("ffb128"), 18)
	m.rod(Vector3.DOWN * 0.45, Vector3.DOWN * 0.61, 0.21, 0.025, Color("c0641d"))
	m.ball(Vector3.UP * 0.35, Vector3(0.47, 0.25, 0.47), Color("743315"), 16)
	for i in 14:
		var a = TAU * i / 14.0
		m.ball(Vector3(sin(a) * 0.4, 0.32, cos(a) * 0.4), Vector3(0.091, 0.13, 0.091), Color("a3521d"), 7)
	m.rod(Vector3.UP * 0.53, Vector3(0.12, 0.78, 0), 0.069, 0.048, Color("663622"))
	m.leaf(Vector3.UP * 0.63, 0.7, Color("a2ee68"), 2.8)
	var mesh = m.finish()
	var mat = mesh.surface_get_material(0)
	mat.emission_enabled = true
	mat.emission = Color("ffbc36")
	mat.emission_energy_multiplier = 0.09
	return mesh


func animate(dt):
	clock += dt
	var player = trial.players[1]
	for i in hoops.size():
		var hoop = hoops[i]
		hoop.visible = not trial.caught.has(i)
		hoop.rotation.z = clock * 0.45 + i
	var camera = get_viewport().get_camera_3d()
	if camera:
		reach = move_toward(reach, 0.0 if player.ground else 1.0, dt * 6.5)
		for i in 2:
			var paw = paws[i]
			var side = i * 2 - 1
			paw.visible = reach > 0
			var offset = Vector3(side * 0.48, -0.83 + reach * 0.41 + side * 0.016 * sin(clock * 9), -0.61)
			paw.global_transform = (
				camera.global_transform * Transform3D(Basis(Vector3.UP, side * 0.21), offset)
			)
	for i in nuts.size():
		var nut = nuts[i]
		nut.visible = (
			not trial.collected.has(i)
			and absf(nut.position.z - player.pos.z) < 66
			and (nut.position - player.pos - Vector3.UP).length_squared() > 1.2
		)
		if nut.visible:
			nut.rotation.y = 2.3 * clock + i
			nut.position.y = trial.course.food[i].y + sin(3 * clock + i) * 0.12
	for i in sparks.size():
		var flake = sparks[i]
		flake.position = Vector3(
			sin(0.7 * clock + i * 57) * 12,
			fposmod(i * 17.1 - clock * 1.83 - player.pos.y, 15) - 6,
			fposmod(13.45 * i + clock * 1.2 - player.pos.z, 36) - 32
		)
		flake.position += player.pos
		flake.rotation = Vector3(clock * 2.1 + i, i + clock, clock * 1.3)
	var echo = trial.echo()
	phantom.visible = echo != null and echo.distance_to(player.pos) > 2.2
	if phantom.visible:
		var delta = echo - phantom.position
		phantom.position = echo
		if delta.length_squared() > 0.001:
			phantom.rotation.y = atan2(-delta.x, -delta.z)
		phantom.animate(dt, 20)
