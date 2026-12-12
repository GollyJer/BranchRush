extends RefCounted

# Batch a whole model in one vertex-coloured mesh. Coordinates are local to its pivot.
var tool = SurfaceTool.new()


func _init():
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)


func finish():
	var mesh = tool.commit()
	var material = StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.roughness = 0.93
	mesh.surface_set_material(0, material)
	return mesh


func tri(a, b, c, color):
	var normal = (c - a).cross(b - a).normalized()
	tool.set_color(color)
	tool.set_normal(normal)
	tool.add_vertex(a)
	tool.add_vertex(b)
	tool.add_vertex(c)


func quad(a, b, c, d, color):
	tri(a, b, c, color)
	tri(a, c, d, color)


func ball(p, scale, color, sides = 9, tilt = 0.0):
	var last = []
	var bands = maxi(4, ceili(sides * 0.56))
	for j in bands + 1:
		var phi = PI * (float(j) / bands - 0.5)
		var ring = []
		for i in sides:
			var t = TAU * i / sides + (j % 2) * 0.24
			var v = Vector3(cos(t) * cos(phi), sin(phi), sin(t) * cos(phi)) * scale
			ring.append(p + v.rotated(Vector3.FORWARD, tilt))
		if j > 0:
			for i in sides:
				var k = (i + 1) % sides
				if j > 1:
					tri(last[i], last[k], ring[i], color)
				if j < bands:
					tri(ring[i], last[k], ring[k], color)
		last = ring


func rod(a, b, r, top, color, sides = 9, caps = true):
	var up = (b - a).normalized()
	var side = up.cross(Vector3.BACK if absf(up.z) < 0.95 else Vector3.RIGHT).normalized()
	var back = side.cross(up)
	var prev = side
	for i in range(1, sides + 1):
		var dir = side * cos(TAU * i / sides) + back * sin(TAU * i / sides)
		quad(a + prev * r, a + dir * r, b + dir * top, b + prev * top, color)
		if caps:
			tri(a, a + dir * r, a + prev * r, color)
			tri(b, b + prev * top, b + dir * top, color)
		prev = dir


func box(center, size, color, rot = Basis.IDENTITY):
	var points = []
	for i in 8:
		var p = Vector3(i & 1, (i >> 1) & 1, (i >> 2) & 1) - Vector3.ONE * 0.5
		points.append(center + rot * (size * p))
	for f in [[0, 1, 3, 2], [4, 6, 7, 5], [0, 4, 5, 1], [2, 3, 7, 6], [1, 5, 7, 3], [0, 2, 6, 4]]:
		quad(points[f[0]], points[f[1]], points[f[2]], points[f[3]], color)


func leaf(p, length, color, angle):
	var along = Vector3.RIGHT.rotated(Vector3.UP, angle) * length
	var side = along.cross(Vector3.UP) * 0.39
	var mid = p + along * 0.47 + Vector3.UP * length * 0.12
	tri(p, mid + side, p + along, color)
	tri(p, p + along, mid - side, color.darkened(0.15))
