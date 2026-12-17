extends RefCounted

const Course = preload("res://game/course.gd")
const NAMES = ["Sunbreak", "Foxglove Hollow", "Stormcrow Ridge"]
const MEDALS = [[19, 28, 45], [27, 40, 64], [35, 51, 85]]
# Span, lateral drift, descent, sag, open air after the lip, feature.
const TRAILS = [
	[
		[58, 0, 9, 3, 11, "fork"],
		[57, 10, 7, 2, 12, ""],
		[68, -9, 18, 3, 0, "hollow"],
		[46, -13, 4, 3, 11, ""],
		[65, 17, 9, 4, 12, "fork"],
		[53, 9, 9, 3, 13, ""],
		[60, -13, 6, 3, 0, "finish"],
	],
	[
		[60, 8, 10, 4, 10, ""],
		[58, -15, 8, 3, 12, "fork"],
		[55, -12, 11, 2, 9, ""],
		[75, 22, 22, 2, 0, "hollow"],
		[50, -17, 5, 2, 13, ""],
		[54, 11, 10, 4, 11, ""],
		[65, 19, 11, 3, 17, "fork"],
		[63, -20, 14, 3, 0, "hollow"],
		[47, 7, 7, 3, 14, ""],
		[54, -17, 5, 2, 0, "finish"],
	],
	[
		[62, -15, 10, 4, 13, ""],
		[49, 15, 8, 3, 13, ""],
		[58, 21, 10, 3, 15, ""],
		[77, -24, 20, 3, 0, "hollow"],
		[47, 15, 6, 2, 14, ""],
		[53, -17, 10, 4, 16, "fork"],
		[51, -12, 10, 3, 14, ""],
		[47, 14, 7, 3, 12, ""],
		[69, 23, 18, 2, 0, "hollow"],
		[53, -20, 8, 3, 16, ""],
		[55, 19, 11, 3, 18, ""],
		[63, -22, 9, 4, 19, ""],
		[56, -15, 6, 3, 0, "finish"],
	]
]
const GHOST_RATE = 10
const RING_RADIUS = 1.55
var rings = []
var caught = {}
var ring_flash = 0.0
var ring_best = 0
var last_takeoff = -1.0
var takeoff_speed = 0.0
var low_route = false
var fork_takeoff = false
var pop_until = 0.0
var course = Course.new(true)
var index
var mode
var players = {}
var time = 0.0
var outcome = ""
var sections = []
var checkpoints = []
var checkpoint = 0
var splits = []
var best_splits = []
var split_delta = 0.0
var banner = ""
var banner_end = 0.0
var collected = {}
var streak = 0
var boost_end = 0.0
var falls = 0
var distance = 0
var ghost = PackedVector3Array()
var samples = PackedVector3Array()
var speed = 0.0
var fork_side = 0
var previous_best = 0.0
var started = false


func _init(level):
	index = level
	mode = NAMES[index]
	var pos = Vector3(0, 230, 0)
	checkpoints.append(pos)
	for row in TRAILS[index]:
		var path = []
		for i in row[0] + 1:
			var t = float(i) / row[0]
			var ease = smoothstep(0, 1, t)
			var p = pos + Vector3(row[1] * ease, -row[2] * ease - row[3] * pow(sin(PI * t), 2), -i)
			path.append(p)
			if i % 8 == 5 and i < row[0] - 3:
				var line = Vector3.ZERO
				if row[4] and sections.size() > 0 and row[0] - i < 24:
					var side = 1 if rings.size() % 2 else -1
					line.x = side * 1.9 * smoothstep(24, 6, row[0] - i)
				course.food.append(p + Vector3.UP * 0.84 + line)
		var width = [3.5, 2.95, 2.45][index]
		var section = {
			points = path,
			width = width,
			landing = not sections.is_empty() and sections.back().gap > 0,
			feature = row[5],
			gap = row[4],
			start = -pos.z,
			lip = -path.back().z
		}
		sections.append(section)
		if section.gap:
			var side = 1 if rings.size() % 2 else -1
			var offset = 0.0 if rings.is_empty() and index == 0 else [1.85, 2.15, 2.40][index] * side
			section.ring = rings.size()
			rings.append(path.back() + Vector3(offset, 2.77, -section.gap * 0.47))
		course.add_path(path, width, section.landing)
		if sections.size() > 1:
			checkpoints.append(path[5])
		pos = path.back() + Vector3(0, -2.4 if row[4] else 0, -row[4])
	distance = int(-pos.z)
	course.add_path([checkpoints[0] + Vector3.BACK * 10, checkpoints[0]], sections.front().width)
	course.add_path([pos, pos + Vector3.FORWARD * 22], sections.back().width)
	for i in sections.size():
		if sections[i].feature == "fork":
			make_fork(i)
	reset()


func make_fork(i):
	var section = sections[i]
	var path = []
	# A second limb sags below the jump and rejoins the next branch.
	var side = -1 if sections[i + 1].points.back().x > section.points.back().x else 1
	var length = 39 + section.gap
	for step in length + 1:
		var d = section.lip - 18 + step
		var p = center(d)
		var bow = pow(sin(PI * step / length), 2)
		# Move sideways before descending and climb before merging. A sliding
		# rider needs headroom where the two branch shoulders overlap.
		p += Vector3(side * 6.7 * bow, -2.4 * bow * bow, 0)
		path.append(p)
	section.fork = path
	section.fork_width = 2.65
	section.side = side
	for k in range(12, 32, 4):
		course.food.append(path[k] + Vector3.UP * 0.84)
	course.add_path(path, section.fork_width)


func segment(d):
	for section in sections:
		if d < section.lip + section.gap:
			return section
	return sections.back()


func center(d):
	var section = segment(d)
	if d > section.lip and section.gap:
		return section.points.back() + Vector3(0, -2.4 / section.gap, -1) * (d - section.lip)
	var t = clampf(d - section.start, 0, section.points.size() - 1)
	return section.points[floori(t)].lerp(section.points[ceili(t)], fmod(t, 1))


func reset():
	time = 0.0
	outcome = ""
	started = false
	checkpoint = 0
	splits.clear()
	collected.clear()
	caught.clear()
	ring_flash = 0
	samples.clear()
	falls = 0
	banner = ""
	banner_end = 0
	respawn(false)


func respawn(penalty = true):
	last_takeoff = -1.0
	takeoff_speed = 0.0
	low_route = false
	fork_takeoff = false
	fork_side = 0
	pop_until = 0
	ring_flash = 0
	streak = 0
	boost_end = 0
	players[1] = course.rider(checkpoints[checkpoint])
	speed = 0
	if penalty:
		falls += 1
		banner = "Back on the branch"
		banner_end = time + 1.05
		# Restore the line so that a retry can still build enough speed.
		for id in collected.keys():
			if course.food[id].z <= players[1].pos.z:
				collected.erase(id)


func hit_wood(s, before, section):
	if s.ground:
		return false
	# Use the same local deck as the landing solver, even on sloped turns.
	# Stop a short jump at the face. On side falls allow room for a recovery
	# until the airborne camera is near the bark, allowing for its dip and near plane.
	var crossing = section.landing and -before.z < section.start
	var clearance = 0.05 if crossing else Course.EYE_HEIGHT - Course.LANDING_DIP - 0.1
	var deck = course.surface(Vector3(s.pos.x, INF, s.pos.z))
	return deck.y > s.pos.y + clearance


func tick(cmd, dt):
	if outcome or (not started and cmd.wish == Vector3.ZERO and not cmd.jump):
		return
	started = true
	var s = players[1]
	if samples.size() < 18000 and time * GHOST_RATE >= samples.size():
		samples.append(s.pos)
	time += dt
	var before = s.pos
	var can_jump = s.ground or s.grace > 0
	course.move(s, cmd.wish, cmd.slide, cmd.jump, false, dt)
	if can_jump and not s.ground and s.vel.y > 7:
		last_takeoff = -before.z
		fork_takeoff = low_route
		takeoff_speed = speed
		var edge = segment(last_takeoff)
		if edge.gap and edge.lip - last_takeoff <= 3.5 and last_takeoff <= edge.lip + 1.2 and s.vel.z < -5:
			# The last arrow rewards a late jump and helps a slower runner clear Sunbreak.
			var push = maxf(3.6, 18.5 - speed) if index == 0 else 3.6
			var kick = Vector3(s.vel.x, 0, s.vel.z).normalized() * push
			s.vel += kick
			pop_until = time + 0.52
	var d = -s.pos.z
	var p = center(d)
	var section = segment(d)
	low_route = section.has("fork") and absf(s.pos.x - p.x) > 3.6 and s.pos.y < p.y - 0.8
	fork_side = (
		section.side if section.feature == "fork" and d > section.lip - 50 and d < section.lip - 18 else 0
	)
	if section.feature == "hollow" and d > section.start + 8 and d < section.lip - 6 and s.pos.y > p.y - 1:
		# Bank into the curved walls and skim the ceiling on high jumps.
		var offset = clampf(s.pos.x - p.x, -section.width + 0.45, section.width - 0.45)
		if absf(s.pos.x - p.x) > absf(offset):
			s.pos.x = p.x + offset
			var tangent = center(d + 1) - p
			tangent.y = 0
			var sign_z = 1.0 if s.vel.z <= 0 else -1.0
			var skim = tangent.normalized() * sign_z * Vector2(s.vel.x, s.vel.z).length()
			s.vel.x = skim.x
			s.vel.z = skim.z
		if s.pos.y > p.y + 3.7:
			s.pos.y = p.y + 3.7
			s.vel.y = minf(s.vel.y, 0)
	if (
		hit_wood(s, before, section)
		or s.pos.y < p.y - 6.6
		or absf(p.x - s.pos.x) > 14
		or d < -10
		or d > distance + 22
	):
		var hint = "Steer with the mouse"
		if fork_takeoff:
			hint = "Follow the lower limb around"
		elif absf(p.x - s.pos.x) < 4.0 and d >= 0:
			if last_takeoff < 0:
				hint = "Space at the gold arrows"
			elif takeoff_speed < 15:
				hint = "Hold W + Shift downhill"
			else:
				hint = "Jump closer to the edge"
		respawn()
		banner = hint
		banner_end = time + 1.65
		return
	if section.has("ring") and not s.ground and not caught.has(section.ring):
		var ring = rings[section.ring]
		if before.z >= ring.z and s.pos.z < ring.z:
			var at = before.lerp(s.pos, (before.z - ring.z) / (before.z - s.pos.z))
			if (at + Vector3.UP * 1.1).distance_to(ring) <= RING_RADIUS:
				caught[section.ring] = true
				ring_flash = time + 0.7
				boost_end = maxf(boost_end, time) + 0.8
				s.vel += Vector3(s.vel.x, 0, s.vel.z).normalized() * 2.6
	speed = Vector2(s.vel.x, s.vel.z).length()
	for i in course.food.size():
		if collected.has(i) or absf(course.food[i].z - s.pos.z) > 2:
			continue
		if (s.pos + Vector3.UP).distance_to(course.food[i]) < 1.85:
			collected[i] = true
			streak += 1
			if streak == 5:
				streak = 0
				boost_end = maxf(boost_end, time + 1.35)
	if time < boost_end and speed > 0.1 and cmd.wish != Vector3.ZERO:
		var gain = minf(speed + 8 * dt, 35.0) / speed
		s.vel.x *= gain
		s.vel.z *= gain
	if s.ground and checkpoint + 1 < checkpoints.size() and d >= -checkpoints[checkpoint + 1].z:
		last_takeoff = -1.0
		fork_takeoff = false
		split_delta = time - best_splits[checkpoint] if checkpoint < best_splits.size() else 0
		splits.append(time)
		checkpoint += 1
		banner = "Split %d" % checkpoint
		if checkpoint <= best_splits.size():
			banner += "    %+.2f s" % split_delta
		banner_end = time + 1.3
	if d >= distance and s.ground:
		outcome = medal(index, time)


func earned_crown():
	return outcome == "Gold" and not falls and caught.size() == rings.size()


static func ring_count(level):
	return TRAILS[level].filter(func(row): return row[4] > 0).size()


static func medal(level, elapsed):
	for i in 3:
		if elapsed <= MEDALS[level][i]:
			return ["Gold", "Silver", "Bronze"][i]
	return "Finished"


func echo():
	var t = time * GHOST_RATE
	if floori(t) + 1 >= ghost.size():
		return null
	var a = ghost[floori(t)]
	var b = ghost[floori(t) + 1]
	return a.lerp(b, fmod(t, 1)) if a.distance_to(b) < 6 else a
