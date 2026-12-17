extends RefCounted

# The renderer and the simulation share the same sampled branch centerlines.
const HEIGHT = 12.0
const RADIUS = 46.0
const HOME = Vector3(0, HEIGHT, 0)
const DIRECTIONS = [Vector3.FORWARD, Vector3.RIGHT, Vector3.BACK, Vector3.LEFT]
const GRAVITY = 30.0
const EYE_HEIGHT = 1.58
const SLIDE_HEIGHT = 1.06
const LANDING_DIP = 0.13
var racing = false
var paths = []
var trees = [HOME]
var springs = []
var food = []
var cells = {}
var canopy = AStar3D.new()


func _init(trail = false):
	racing = trail
	if trail:
		trees.clear()
		return
	for index in 4:
		var axis = DIRECTIONS[index]
		var tree = axis * RADIUS + HOME
		trees.append(tree)
		springs.append(tree - axis * 11 - HOME)
		springs.append(axis * 10)
		var path = []
		for r in range(6, 43):
			var point = axis * r + HOME
			point.y -= 6.5 * pow(sin(PI * (r - 6) / 36.0), 2)
			# The two side routes have a short break just before the landing.
			if index % 2 and r == 37:
				add_path(path, 2.8)
				break
			path.append(point)
			if r in [10, 17, 24, 31, 35]:
				food.append(point)
		if path.size() == 37:
			add_path(path, 2.8)
		var arc = []
		for step in 65:
			var t = step / 64.0
			var point = axis.rotated(Vector3.UP, -t * PI / 2) * (RADIUS + 5 * sin(TAU * t)) + HOME
			point.y += 4 * sin(2 * TAU * t) * sin(PI * t)
			arc.append(point)
			if step % 6 == 3:
				food.append(point)
		add_path(arc, 2.55)
		food.append(tree)
		# A chute passes through each outer trunk to the garden floor.
		var chute = []
		for i in 23:
			var point = tree + axis * (3 + i)
			point.y *= 0.5 + 0.5 * cos(PI * i / 22.0)
			chute.append(point)
			if i in [7, 14, 21]:
				food.append(point)
		add_path(chute, 2.25)
		springs.append(axis * 73)
		for i in 5:
			food.append(axis.rotated(Vector3.UP, -0.28 * (i + 1)) * 29)
	for i in trees.size():
		canopy.add_point(i, trees[i])
	for path in paths:
		var first = canopy.get_point_count()
		for point in path.points:
			var current = canopy.get_point_count()
			canopy.add_point(current, point)
			if current > first:
				canopy.connect_points(current - 1, current)
		for end in [first, canopy.get_point_count() - 1]:
			for i in trees.size():
				if canopy.get_point_position(end).distance_to(trees[i]) < 11:
					canopy.connect_points(i, end)


func pursuit_point(start, target):
	if start.distance_to(target) < 6:
		return target
	if target.y < 1:
		return Vector3(start.x, 0, start.z) if start.y > 0 else target
	if start.y < 1:
		var nearest = HOME
		for tree in trees:
			if start.distance_to(tree) < start.distance_to(nearest):
				nearest = tree
		var base = nearest - HOME
		if start.distance_to(base) > 3.5:
			return base
		return nearest
	var route = canopy.get_point_path(canopy.get_closest_point(start), canopy.get_closest_point(target))
	# The nearest sample can be behind the cat when it is crossing a gap.
	if start.distance_to(route[0]) > 5.2:
		return route[0]
	for i in range(1, route.size()):
		if start.distance_to(route[i]) > 1.6:
			return route[i]
	return target


func add_path(points, width, landing = false):
	paths.append({points = points, width = width})
	for i in points.size() - 1:
		var a = points[i]
		var b = points[i + 1]
		var dir = b - a
		dir.y = 0
		var segment = {a = a, b = b, dir = dir, inv = 1.0 / dir.length_squared(), width = width}
		segment.landing = landing and i == 0
		var pad = Vector3.ONE * (width + 1.2)
		var lo = cell(a.min(b) - pad)
		var hi = cell(a.max(b) + pad)
		for x in range(lo.x, hi.x + 1):
			for z in range(lo.y, hi.y + 1):
				var key = Vector2i(x, z)
				if not cells.has(key):
					cells[key] = []
				cells[key].append(segment)


func cell(pos):
	return Vector2i(floori(pos.x / 6), floori(pos.z / 6))


func surface(pos, margin = 0.0):
	var best = {y = 0.0, slope = Vector3.ZERO, center = pos}
	for tree in trees:
		var dist = Vector2(pos.x - tree.x, pos.z - tree.z).length()
		if pos.y >= HEIGHT and dist <= (7.5 if tree == HOME else 5.5) + margin:
			best = {y = HEIGHT, slope = Vector3.ZERO, center = tree}
	for edge in cells.get(cell(pos), []):
		var delta = pos - edge.a
		delta.y = 0
		var t = delta.dot(edge.dir) * edge.inv
		# The landing assist also reaches forward to the first edge after a gap.
		# Clamp to the width of the face so a corner catch puts both feet on wood.
		if edge.landing and t < 0 and margin > 0:
			var side = edge.dir.cross(Vector3.UP).normalized()
			var foot = side * clampf(delta.dot(side), -edge.width, edge.width)
			if (
				(delta - foot).length_squared() <= margin * margin
				and best.y < edge.a.y
				and edge.a.y <= pos.y
			):
				# Avoid rounding back outside the surface on the next ground check.
				var catch_point = edge.a + foot.limit_length(edge.width - 0.02)
				best = {y = edge.a.y, slope = Vector3.ZERO, center = catch_point}
			continue
		# Keep adjacent slope samples from forming invisible steps down a hill.
		if t < -0.14 or t > 1.14:
			continue
		t = clampf(t, 0, 1)
		if (delta - edge.dir * t).length_squared() > pow(edge.width + margin, 2):
			continue
		var center = edge.a.lerp(edge.b, t)
		if center.y > pos.y or center.y <= best.y:
			continue
		best = {y = center.y, slope = edge.dir * (edge.b.y - edge.a.y) * edge.inv, center = center}
	return best


func rider(pos):
	return {
		pos = pos,
		vel = Vector3.ZERO,
		face = Vector3.FORWARD,
		ground = true,
		slide = false,
		glide = false,
		grace = 0.12,
		buffer = 0.0,
		perks = [0, 0, 0],
		climb = -1
	}


func move(s, wish, slide, jump, glide, dt):
	var p = s.pos
	var v = s.vel
	if s.climb >= 0:
		s.pos.y += dt * 11
		if s.pos.y >= HEIGHT:
			s.pos.y = HEIGHT
			s.climb = -1
			s.ground = true
		return
	if wish.length_squared() > 0.01:
		s.face = wish.normalized()
	var floor_info = surface(p + Vector3.UP * 0.7)
	var horizontal = Vector3(v.x, 0, v.z)
	s.slide = slide and s.ground
	s.glide = glide and not s.ground and v.y < 0
	var speed = (12.0 if racing else 10.0) + s.perks[0] * 1.8
	if s.slide:
		var slope = floor_info.slope
		horizontal -= slope * (GRAVITY * dt / (1.0 + slope.length_squared()))
		if wish.length_squared() > 0:
			var turn = wish * maxf(speed, horizontal.length())
			horizontal = horizontal.move_toward(turn, dt * (32 if racing else 25))
		if racing:
			horizontal = horizontal.move_toward(
				Vector3.ZERO, maxf(0.0, horizontal.length() - 18.0) * 0.95 * dt
			)
		elif slope.length_squared() < 0.001:
			horizontal = horizontal.move_toward(Vector3.ZERO, 1.6 * dt)
		horizontal = horizontal.limit_length(31.0 if racing else speed * 2.9)
	else:
		var target = wish * speed
		if wish != Vector3.ZERO and horizontal.length() > speed:
			# Running lets you carve while keeping the momentum from a slide.
			var drag = 7.0 if s.ground else (2.0 if racing else 0.0)
			target = wish * maxf(speed, horizontal.length() - drag * dt)
		horizontal = horizontal.move_toward(
			target, dt * (53 if s.ground else (32 if racing and wish != Vector3.ZERO else 10))
		)
	v.x = horizontal.x
	v.z = horizontal.z
	s.grace = 0.12 if s.ground else maxf(0, s.grace - dt)
	s.buffer = 0.14 if jump else maxf(0, s.buffer - dt)
	if s.buffer > 0 and s.grace > 0:
		s.buffer = 0.0
		v.y = 10.7 + maxf(0, horizontal.dot(floor_info.slope)) * 0.56 + s.perks[1] * 1.5
		s.grace = 0
		s.ground = false
	if not s.ground:
		v.y -= GRAVITY * dt
		if s.glide:
			v.y = maxf(v.y, -2.5)
			if wish != Vector3.ZERO:
				v += wish * dt * 10
				v = v.limit_length(22)
	var next = p + v * dt
	var landing = surface(Vector3(next.x, p.y + (0.7 if s.ground else 0.01), next.z))
	if s.ground and p.y - landing.y > 0.8:
		s.ground = false
		v.y = horizontal.dot(floor_info.slope)
	if s.ground or (v.y <= 0 and next.y <= landing.y):
		if racing and not s.ground and slide and v.y < -5.0:
			var downhill = -horizontal.normalized().dot(landing.slope)
			if downhill > 0.12:
				var surge = minf(3.1, -v.y * downhill * 0.46)
				v = (horizontal + horizontal.normalized() * surge).limit_length(32.0)
		next.y = landing.y
		v.y = 0
		s.ground = true
	elif v.y < 0 and (not racing or v.y < -3.5):
		var edge = surface(Vector3(next.x, p.y + 0.01, next.z), 0.85)
		if edge.y > 0 and next.y <= edge.y:
			next = next.move_toward(edge.center, 1.0)
			next.y = edge.y
			v *= 0.58
			v.y = 0
			s.ground = true
	if next.y < 0.35 and v.y <= 0:
		for cap in springs:
			if next.distance_to(cap) < 2.5:
				v = -cap.normalized() * (15 if cap.length() > 60 else 6)
				if cap.length() > 20 and cap.length() < 60:
					v *= -1
				v.y = 31
				s.ground = false
				s.grace = 0
				break
	for tree in trees:
		var offset = next - tree
		offset.y = 0
		if next.y < 10 and offset.length() < 3.3:
			next = tree + offset.normalized() * 3.3
			next.y = maxf(0, p.y + v.y * dt)
			if wish.dot(offset.normalized()) < -0.5:
				s.climb = trees.find(tree)
				v = Vector3.ZERO
	if not racing:
		next.x = clampf(next.x, -78, 78)
		next.z = clampf(next.z, -78, 78)
	s.pos = next
	s.vel = v
