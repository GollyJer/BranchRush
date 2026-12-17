extends SceneTree

const QA = preload("res://tests/rally.gd")
const Trial = preload("res://game/trial.gd")
const Forest = preload("res://game/forest.gd")
const Model = preload("res://game/mesh.gd")
const Course = preload("res://game/course.gd")
const DT = 1.0 / 60


# Follow a short look-ahead point using ordinary inputs. No position or velocity
# edits during a run. This catches broken joins, unreachable gaps and medal drift.
func steer(g):
	var s = g.players[1]
	var d = -s.pos.z
	var section = g.segment(d)
	var target = g.center(d + clampf(g.speed * 0.26, 3, 9)) - s.pos
	target.y = 0
	var jump = section.gap and section.lip - d <= 2.0 and s.ground
	g.tick({wish = target.normalized(), slide = true, jump = jump}, DT)


func _initialize():
	for i in Trial.NAMES.size():
		var g = Trial.new(i)
		check_landings(g)
		g.tick({wish = Vector3.ZERO, jump = false, slide = false}, DT)
		assert(not g.started and not g.time)
		for step in 3600:
			steer(g)
			if g.outcome:
				break
		print("%s   %.2fs   %s" % [g.mode, g.time, g.outcome])
		assert(g.outcome == "Gold" and not g.falls)
		assert(g.checkpoint == g.checkpoints.size() - 1 and g.splits.size() == g.checkpoint)
		assert(g.collected.size() > 20)
		var centerline = g.time
		g.reset()
		for step in 3600:
			g.tick(QA.race_input(g), DT)
			if g.outcome:
				break
		assert(g.earned_crown() and g.rings.size() == Trial.ring_count(i))
		assert(g.time < centerline, "A precise ring line should beat a plain run")
		print("Crown %s   %d rings   %.2fs" % [g.mode, g.caught.size(), g.time])
		g.ghost = g.samples.duplicate()
		g.reset()
		assert(g.echo() == g.players[1].pos and g.samples.is_empty())
		for step in 200:
			g.tick({wish = Vector3.RIGHT, jump = false, slide = true}, DT)
			if g.falls:
				break
		assert(g.falls == 1 and g.players[1].pos == g.checkpoints[0])
		for j in g.checkpoints.size() - 1:
			g.reset()
			g.checkpoint = j
			g.respawn(false)
			for step in 480:
				steer(g)
				if g.checkpoint > j:
					break
			assert(g.checkpoint > j and not g.falls, "Cannot recover on %s split %d" % [g.mode, j])
		for j in g.sections.size():
			if g.sections[j].has("fork"):
				check_fork(g, j)
	var beginner = Trial.new(0)
	for step in 3600:
		var cmd = QA.race_input(beginner)
		cmd.slide = false
		var s = beginner.players[1]
		var target = beginner.center(-s.pos.z + 4) - s.pos
		target.y = 0
		cmd.wish = target.normalized()
		beginner.tick(cmd, DT)
		if beginner.outcome:
			break
	assert(beginner.outcome == "Bronze" and not beginner.falls)
	var coast = Trial.new(0)
	coast.players[1].vel = Vector3.FORWARD * 24
	for i in 15:
		coast.tick({wish = Vector3.FORWARD, jump = false, slide = false}, DT)
	assert(coast.speed > 21 and coast.speed < 24)
	var trail = Trial.new(0)
	var rider = trail.players[1]
	rider.pos.y += 0.1
	rider.ground = false
	rider.vel.y = -6
	rider.grace = 0
	trail.tick({wish = Vector3.FORWARD, jump = true, slide = false}, DT)
	trail.tick({wish = Vector3.FORWARD, jump = false, slide = false}, DT)
	assert(rider.vel.y > 9, "A jump pressed just before landing should be buffered")
	print("Trails, all checkpoint starts, replay, reset and buffered jump passed")
	quit()


func check_landings(g):
	var cmd = {wish = Vector3.FORWARD, jump = false, slide = true}
	for i in range(1, g.sections.size()):
		if not g.sections[i - 1].gap:
			continue
		var section = g.sections[i]
		var start = section.points[0]
		# Clear the cut face but end the tick just under its original height.
		# The sloping surface below the rider is the source of truth.
		g.reset()
		var skim = g.players[1]
		skim.pos = start + Vector3(0, 0.19, 0.02)
		skim.ground = false
		skim.vel = Vector3(0, -11, -12)
		g.tick(cmd, DT)
		g.tick(cmd, DT)
		assert(not g.falls and skim.ground, "Valid jump reset on %s section %d" % [g.mode, i])
		# Re-entering from the side while falling should allow a shallow recovery
		# but reset before the eye crosses the bark.
		var side = section.points[3]
		skim.ground = false
		skim.pos = side + Vector3.DOWN * 0.5
		assert(not g.hit_wood(skim, skim.pos, section))
		skim.pos.y = side.y - Course.EYE_HEIGHT
		assert(g.hit_wood(skim, skim.pos, section))
		# The feet cross deck height a quarter metre before the cut face.
		for x in [0.0, -section.width, section.width]:
			g.reset()
			var rider = g.players[1]
			rider.pos = start + Vector3(x, 0.1, 0.55)
			rider.ground = false
			rider.vel = Vector3(0, -13, -18)
			g.tick(cmd, DT)
			assert(rider.ground and not g.falls, "Missed landing on %s section %d" % [g.mode, i])
			assert(is_equal_approx(rider.pos.y, start.y))
			assert(g.course.surface(rider.pos + Vector3.UP * 0.01).y > 0)
			assert(absf(rider.pos.x - start.x - x) < 0.05)
		# Well outside the catch range, hitting the wood must count as a fall.
		g.reset()
		g.checkpoint = i - 1
		var short_jump = g.players[1]
		short_jump.pos = start + Vector3(0, 0.1, 1.6)
		short_jump.ground = false
		short_jump.vel = Vector3(0, -13, -18)
		for step in 8:
			g.tick(cmd, DT)
			if g.falls:
				break
			assert(short_jump.pos.z > start.z, "Entered the branch on %s section %d" % [g.mode, i])
		assert(g.falls == 1 and g.players[1].pos == g.checkpoints[i - 1])
	g.reset()


func check_fork(g, index):
	var forest = Forest.new()
	forest.wood = forest.begin(StandardMaterial3D.new())
	forest.props = Model.new()
	forest.main_limb(g.sections[index])
	forest.main_limb(g.sections[index + 1])
	var bark = TriangleMesh.new()
	bark.create_from_faces(forest.wood.commit().get_faces())
	forest.wood_count = 0
	forest.wood = forest.begin(StandardMaterial3D.new())
	forest.lower_limb(g.sections[index])
	var vertices = forest.wood.commit_to_arrays()[Mesh.ARRAY_VERTEX]
	forest.free()
	# Each open end of the fork must be completely inside the main branch.
	var stride = Forest.LIMB_SIDES + 1
	for offset in [0, vertices.size() - stride]:
		for i in Forest.LIMB_SIDES:
			var p = vertices[offset + i]
			assert(not bark.intersect_ray(p, Vector3.UP).is_empty(), "Fork pokes above branch")
			assert(not bark.intersect_ray(p, Vector3.DOWN).is_empty(), "Fork pokes below branch")
	for slide in [false, true]:
		check_detour(g, index, bark, slide)


func check_detour(g, index, bark, slide):
	g.reset()
	g.checkpoint = index
	g.respawn(false)
	var section = g.sections[index]
	var path = section.fork
	var used = false
	for i in 600:
		var s = g.players[1]
		var d = -s.pos.z
		var ahead = d + clampf(g.speed * 0.23, 3, 7)
		var step = roundi(ahead + path.front().z)
		var target = path[step] if step >= 0 and step < path.size() else g.center(ahead)
		var wish = target - s.pos
		wish.y = 0
		if d > section.lip and d < section.lip + section.gap and s.ground:
			used = true
		g.tick({wish = wish.normalized(), slide = slide, jump = false}, DT)
		var eye = s.pos + Vector3.UP * (Course.SLIDE_HEIGHT if s.slide else Course.EYE_HEIGHT)
		assert(bark.intersect_ray(eye, Vector3.UP).is_empty(), "Camera inside %s fork %d" % [g.mode, index])
		if d > -path.back().z + 2:
			break
	assert(used and not g.falls and g.checkpoint > index)
