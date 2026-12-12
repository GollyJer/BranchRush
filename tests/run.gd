extends SceneTree


func _init():
	var course = load("res://game/course.gd").new()
	var s = course.rider(Vector3(0, 12, -6))
	for i in 78:
		course.move(s, Vector3.FORWARD, true, false, false, 1.0 / 60)
	assert(s.vel.length() > 14, "Sliding downhill should beat running speed")
	assert(s.pos.y < 8 and s.ground, "The rider should hug a descending branch")
	var game = load("res://game/run.gd").new(course, [1, 2], "Co-op")
	var first = game.players[1]
	first.pos = course.food[0]
	game.tick({}, 0.016)
	assert(first.bag.size() == 1)
	first.pos = course.HOME
	game.tick({}, 0.016)
	assert(first.bag.is_empty() and game.stash == 1 and first.points == 1)
	game.knock(2)
	assert(game.players[2].out == 0, "Spawn protection")
	game.time = 5
	game.knock(2)
	assert(game.players[2].out > game.time)
	first.bag.append(5)
	game.tick({}, 0.016)
	assert(game.players[2].out == 0 and game.stash == 4)
	game.upgrade(1, 0)
	assert(first.points == 1 and first.perks[0] == 1)
	var hidden = load("res://game/run.gd").new(course, [1, 2, 3, 4], "Saboteur")
	hidden.action(1, "bell")
	for id in [1, 2, 3]:
		hidden.action(id, "vote", hidden.hunter)
	assert(hidden.outcome == "Flying squirrel exposed!")
	var cat = load("res://game/run.gd").new(course, [1], "Cat chase")
	for i in 650:
		cat.tick({}, 1.0 / 60)
	assert(cat.players[1].out > cat.time, "The cat must be able to reach the central tree")
	var thrower = load("res://game/run.gd").new(course, [1], "Co-op")
	thrower.players[1].pos = course.food[0]
	thrower.tick({}, 0.016)
	thrower.players[1].face = Vector3.BACK
	thrower.action(1, "throw")
	for i in 60:
		thrower.tick({}, 1.0 / 60)
	assert(thrower.stash == 1, "A throw through the ring should score exactly once")
	var chase = load("res://game/run.gd").new(course, [1, 2, 3], "Tag")
	var crew = chase.players.keys().filter(func(id): return id != chase.hunter)
	chase.time = 6
	chase.knock(crew[0])
	chase.depart(crew[1])
	assert(chase.outcome == "Chaser caught the crew!")
	var chute = load("res://game/run.gd").new(course, [1], "Cat chase")
	chute.players[1].pos = course.paths[2].points[12]
	for i in 480:
		chute.tick({}, 1.0 / 60)
	assert(chute.players[1].out > chute.time, "The cat must follow through a chute")

	# Per-player stats: banked, rescues, knocks
	assert(
		first.banked is int and first.rescues is int and first.knocks is int,
		"Player stats fields must be integers"
	)
	assert(first.banked == 4, "Crew banked should include regular (+1) and golden (+3) acorns")
	assert(first.rescues == 1, "Golden acorn revive should credit a rescue")
	assert(thrower.players[1].banked == 1, "Thrown acorn banking should credit banked")
	var rescues_game = load("res://game/run.gd").new(course, [1, 2], "Co-op")
	rescues_game.time = 6.0
	rescues_game.knock(2)
	rescues_game.players[1].pos = rescues_game.players[2].pos + Vector3(1.5, 0, 0)
	rescues_game.tick({}, 0.016)
	assert(rescues_game.players[2].out == 0.0 and rescues_game.players[1].rescues == 1, "Tag revive should credit rescuer")
	rescues_game.time = 20.0
	rescues_game.knock(2)
	rescues_game.players[1].pos = course.HOME + Vector3(20, 0, 0)
	rescues_game.time = rescues_game.players[2].out + 0.1
	rescues_game.tick({}, 0.016)
	assert(
		rescues_game.players[2].out == 0.0 and rescues_game.players[1].rescues == 1 and rescues_game.players[2].rescues == 0,
		"Self wake-up should not credit any rescue"
	)

	# Saboteur agency: hunter banking never adds to stash, grants perk points, siphons <=2/trip with cooldown, no identity leak
	var sab = load("res://game/run.gd").new(course, [1, 2, 3, 4], "Saboteur")
	var h = sab.hunter
	var sab_crew = sab.players.keys().filter(func(id): return id != h)
	var hp = sab.players[h]
	sab.stash = 10
	sab.time = 10.0
	sab.notice = ""
	hp.bag = [0, 1, 2]
	hp.pos = course.HOME
	sab.tick({}, 0.016)
	assert(sab.stash == 8, "Saboteur bag bank must never add to stash and siphon at most 2 per trip")
	assert(hp.points == 3, "Saboteur should still earn perk points for all banked acorns")
	assert(hp.banked == 0, "Saboteur banking must not increment banked")
	assert(sab.notice == "", "Saboteur siphon must not broadcast identity-disclosing notices")
	# Follow-up bank during siphon cooldown
	sab.time = 14.0
	hp.bag = [3, 4]
	sab.tick({}, 0.016)
	assert(sab.stash == 8, "Siphon must respect cooldown")
	assert(hp.points == 5, "Saboteur still earns perk points while siphon is on cooldown")
	# After cooldown, golden acorn siphons at most 2 and does not revive knocked crew
	sab.time = sab.siphon_ready + 1.0
	hp.next_point = sab.time + 15.0
	sab.players[sab_crew[0]].pos = Vector3(30, 12, 0)
	sab.knock(sab_crew[0])
	assert(hp.knocks == 1 and sab.players[sab_crew[0]].out > sab.time)
	sab.notice = ""
	hp.bag = [5]
	sab.tick({}, 0.016)
	assert(sab.stash == 6, "Golden acorn siphon should cap at 2")
	assert(hp.points == 11, "Golden acorn should give hunter +3 points (5 + 3 knock + 3 golden)")
	assert(sab.players[sab_crew[0]].out > sab.time, "Saboteur golden deposit must not revive knocked crew")
	assert(hp.rescues == 0 and hp.banked == 0 and sab.notice == "")
	# Siphon when stash is empty must clamp at 0 and not burn cooldown
	var sab_empty = load("res://game/run.gd").new(course, [1, 2, 3, 4], "Saboteur")
	var eh = sab_empty.hunter
	sab_empty.time = 10.0
	sab_empty.players[eh].bag = [0, 1]
	sab_empty.players[eh].pos = course.HOME
	sab_empty.tick({}, 0.016)
	assert(sab_empty.stash == 0 and sab_empty.players[eh].points == 2 and sab_empty.siphon_ready == 0.0)
	# Thrown acorn by Saboteur into HOME ring
	var sab_throw = load("res://game/run.gd").new(course, [1, 2, 3, 4], "Saboteur")
	var sth = sab_throw.hunter
	sab_throw.stash = 5
	for id in sab_throw.players:
		if id != sth:
			sab_throw.players[id].pos = Vector3(30, 12, 0)
	sab_throw.players[sth].pos = course.food[0]
	sab_throw.tick({}, 0.016)
	sab_throw.players[sth].face = Vector3.BACK
	sab_throw.action(sth, "throw")
	for i in 60:
		sab_throw.tick({}, 1.0 / 60)
	assert(sab_throw.stash == 4 and sab_throw.players[sth].banked == 0, "Saboteur throw into ring should siphon, not add")
	# Tag hunter banking never adds to crew stash and does not siphon
	var tag_bank = load("res://game/run.gd").new(course, [1, 2, 3], "Tag")
	tag_bank.stash = 10
	tag_bank.time = 10.0
	tag_bank.players[tag_bank.hunter].bag = [0, 1]
	tag_bank.players[tag_bank.hunter].pos = course.HOME
	tag_bank.tick({}, 0.016)
	assert(tag_bank.stash == 10 and tag_bank.players[tag_bank.hunter].points == 2 and tag_bank.players[tag_bank.hunter].banked == 0)

	# Wrong majority vote stash penalty
	var vote_game = load("res://game/run.gd").new(course, [1, 2, 3, 4], "Saboteur")
	var innocent = vote_game.players.keys().filter(func(id): return id != vote_game.hunter)[0]
	vote_game.stash = 10
	vote_game.action(innocent, "bell")
	for id in [1, 2, 3]:
		vote_game.action(id, "vote", innocent)
	assert(vote_game.outcome == "", "Wrong majority vote should not end the run")
	assert(vote_game.stash == 5, "Wrong majority vote should apply modest stash penalty")
	assert(vote_game.vote_time == 0 and vote_game.votes.is_empty())
	assert("Wrong suspect" in vote_game.notice and str(vote_game.hunter) not in vote_game.notice)
	# Wrong majority vote clamps stash at 0
	vote_game.stash = 2
	vote_game.time = 70.0
	vote_game.action(innocent, "bell")
	for id in [1, 2, 3]:
		vote_game.action(id, "vote", innocent)
	assert(vote_game.stash == 0, "Wrong vote penalty must clamp stash at 0")

	# Chaser sweeps for 5-8 players: knockout duration scaling, pounce catch refund, and 8-player sweep feasibility
	var tag4 = load("res://game/run.gd").new(course, [1, 2, 3, 4], "Tag")
	var tag5 = load("res://game/run.gd").new(course, [1, 2, 3, 4, 5], "Tag")
	var tag8 = load("res://game/run.gd").new(course, [1, 2, 3, 4, 5, 6, 7, 8], "Tag")
	assert(is_equal_approx(tag4.knock_duration(), 9.0))
	assert(is_equal_approx(tag5.knock_duration(), 10.25))
	assert(is_equal_approx(tag8.knock_duration(), 14.0))
	assert(tag8.knock_duration() <= 14.0, "Knockout duration must stay modest")
	# Missed pounce gets full cooldown; caught pounce gets faster cooldown; double catch respects floor
	var th = tag8.hunter
	var tcrew = tag8.players.keys().filter(func(id): return id != th)
	tag8.time = 10.0
	tag8.players[th].pos = Vector3(0, 12, -20)
	for id in tcrew:
		tag8.players[id].pos = Vector3(0, 12, 20)
	tag8.action(th, "pounce")
	assert(is_equal_approx(tag8.players[th].cooldown, 13.5), "Missed pounce should take full 3.5s cooldown")
	assert(tag8.players[th].knocks == 0)
	# Trap knock increments knocks without refunding pounce cooldown
	tag8.players[th].ground = true
	tag8.action(th, "trap")
	tag8.players[tcrew[0]].pos = tag8.players[th].pos
	tag8.time = 11.0
	tag8.tick({}, 0.016)
	assert(tag8.players[th].knocks == 1 and is_equal_approx(tag8.players[th].cooldown, 13.5))
	# Full 8-player sweep with pounce catch refunds at perk 0
	var sweep = load("res://game/run.gd").new(course, [1, 2, 3, 4, 5, 6, 7, 8], "Tag")
	var sh = sweep.hunter
	var screw = sweep.players.keys().filter(func(id): return id != sh)
	sweep.time = 10.0
	for id in screw:
		sweep.players[id].pos = Vector3(0, 12, -50)
	for i in screw.size():
		sweep.players[sh].pos = course.HOME + Vector3(i * 6.0, 0, 0)
		sweep.players[screw[i]].pos = sweep.players[sh].pos + Vector3(0, 0, -2.0)
		var t_before = sweep.time
		sweep.action(sh, "pounce")
		assert(sweep.players[screw[i]].out > sweep.time)
		assert(is_equal_approx(sweep.players[sh].cooldown, t_before + 2.0), "Catch should shorten pounce cooldown to 2.0s")
		if i < screw.size() - 1:
			sweep.time = sweep.players[sh].cooldown + 0.05
	assert(sweep.outcome == "Chaser caught the crew!", "Chaser should be able to sweep 8-player group with chained catches")
	assert(sweep.players[sh].knocks == 7, "All 7 crew knocks should be recorded")
	# Double-catch cooldown floor check
	var dbl = load("res://game/run.gd").new(course, [1, 2, 3, 4, 5], "Tag")
	var dh = dbl.hunter
	var dcrew = dbl.players.keys().filter(func(id): return id != dh)
	dbl.time = 10.0
	dbl.players[dh].pos = course.HOME
	dbl.players[dcrew[0]].pos = course.HOME + Vector3(1.5, 0, 0)
	dbl.players[dcrew[1]].pos = course.HOME + Vector3(-1.5, 0, 0)
	dbl.players[dcrew[2]].pos = Vector3(0, 12, -30)
	dbl.players[dcrew[3]].pos = Vector3(0, 12, 30)
	dbl.action(dh, "pounce")
	assert(dbl.players[dh].knocks == 2 and is_equal_approx(dbl.players[dh].cooldown, 11.0), "Multi-catch should respect 1.0s cooldown floor")
	# Mid-lunge catch in tick() also credits knocks and applies pounce refund
	var lunge = load("res://game/run.gd").new(course, [1, 2, 3, 4, 5], "Saboteur")
	var lh = lunge.hunter
	var lcrew = lunge.players.keys().filter(func(id): return id != lh)
	lunge.time = 10.0
	lunge.players[lh].pos = Vector3(0, 12, -10)
	for id in lcrew:
		lunge.players[id].pos = Vector3(0, 12, 30)
	lunge.players[lcrew[0]].pos = Vector3(0, 12, -15)
	lunge.action(lh, "pounce", 0.0)
	assert(lunge.players[lh].knocks == 0 and is_equal_approx(lunge.players[lh].cooldown, 13.5))
	for i in 15:
		lunge.tick({}, 1.0 / 60.0)
	assert(lunge.players[lh].knocks == 1 and lunge.players[lcrew[0]].out > lunge.time, "Mid-lunge contact should knock target")
	assert(lunge.players[lh].cooldown < 12.5, "Mid-lunge catch should refund pounce cooldown")

	# Cat chase escalating sprints: calm opening, pressures pure walking loop, resets after catch
	var walker = load("res://game/run.gd").new(course, [1], "Cat chase")
	var wp = walker.players[1]
	# Walk continuously in a ground loop without sliding
	wp.pos = Vector3(46, 0, 0)
	var saw_calm_opening = false
	var saw_sprint = false
	var saw_sprint_notice = false
	var max_cat_speed = 0.0
	var caught = false
	for i in 2400:
		var dt = 1.0 / 60.0
		var radial = Vector3(wp.pos.x, 0, wp.pos.z)
		var tangent = Vector3(-radial.z, 0, radial.x).normalized()
		var to_ring = radial.normalized() * clampf((46.0 - radial.length()) * 0.25, -0.5, 0.5)
		var wish = (tangent + to_ring).normalized()
		var prev_cat = walker.cat
		walker.tick({1: {wish = wish, slide = false, jump = false, hold = false}}, dt)
		var step_speed = walker.cat.distance_to(prev_cat) / dt
		max_cat_speed = maxf(max_cat_speed, step_speed)
		if walker.time > 4.5 and walker.time < 9.0 and walker.cat_sprints == 0:
			saw_calm_opening = true
		if walker.cat_sprints >= 1 and walker.time < walker.cat_sprint_until:
			saw_sprint = true
			if walker.notice == "The cat is sprinting!":
				saw_sprint_notice = true
		if wp.out > walker.time:
			caught = true
			break
	assert(saw_calm_opening, "Cat should open calmly without immediately sprinting on beginners")
	assert(saw_sprint and saw_sprint_notice and max_cat_speed > 11.5, "Cat should escalate into sprints faster than walking speed")
	assert(caught, "Escalating cat sprints should catch a pure walking loop")
	assert(
		walker.cat_sprints == 0 and walker.cat_chase_time == 0.0 and walker.cat_wait > walker.time,
		"Cat sprint escalation should reset after a catch to give beginners breathing room"
	)
	assert(wp.knocks == 0, "Cat knocks should not credit player knocks")

	# Cat chase escalating sprints also pressure a canopy-only walking loop across multiple tiers
	var canopy_walk = load("res://game/run.gd").new(course, [1], "Cat chase")
	var cp = canopy_walk.players[1]
	var ring_pts = []
	for arc_idx in [1, 4, 7, 10]:
		ring_pts.append_array(course.paths[arc_idx].points)
	var ring_i = 15
	cp.pos = ring_pts[ring_i]
	var canopy_caught = false
	var highest_tier = 0
	var tier1_speed = 0.0
	var tier2_speed = 0.0
	for i in 3000:
		var dt = 1.0 / 60.0
		while cp.pos.distance_to(ring_pts[ring_i]) < 2.2:
			ring_i = (ring_i + 1) % ring_pts.size()
		var delta = ring_pts[ring_i] - cp.pos
		delta.y = 0
		var wish = delta.normalized() if delta.length_squared() > 0.01 else Vector3.FORWARD
		var prev_cat = canopy_walk.cat
		canopy_walk.tick({1: {wish = wish, slide = false, jump = false, hold = false}}, dt)
		var spd = canopy_walk.cat.distance_to(prev_cat) / dt
		if canopy_walk.time < canopy_walk.cat_sprint_until:
			if canopy_walk.cat_sprints == 1:
				tier1_speed = maxf(tier1_speed, spd)
			elif canopy_walk.cat_sprints == 2:
				tier2_speed = maxf(tier2_speed, spd)
		highest_tier = maxi(highest_tier, canopy_walk.cat_sprints)
		if cp.out > canopy_walk.time:
			canopy_caught = true
			break
	assert(highest_tier >= 2 and tier2_speed > tier1_speed, "Sustained canopy walking loop should escalate sprint speed across tiers")
	assert(canopy_caught, "Escalating sprints should catch a pure walking loop on the canopy")

	print("Gameplay checks passed")
	quit()
