extends RefCounted

const LIMIT = 600.0
const MODES = ["Co-op", "Cat chase", "Tag", "Saboteur"]
const HOME = Vector3(0, 12, 0)
const EMPTY = {wish = Vector3.ZERO, slide = false, jump = false, hold = false}
const SIPHON_CAP = 2
const SIPHON_COOLDOWN = 20.0
const WRONG_VOTE_PENALTY = 5
const POUNCE_CATCH_REFUND = 1.5
const POUNCE_MIN_COOLDOWN = 1.0
const CAT_BASE_SPEED = 8.7
const CAT_LUNGE_SPEED = 11.5
const CAT_SPRINT_DELAY = 5.5
const CAT_SPRINT_REST = 4.0
var course
var players = {}
var mode
var hunter = 0
var goal
var starting_count
var stash = 0
var time = 0.0
var outcome = ""
var fruit = {}
var loose = {}
var cat = Vector3(0, 12, -46)
var cat_waypoint = cat
var cat_wait = 4.0
var cat_target = 0
var cat_chase_time = 0.0
var cat_sprints = 0
var cat_sprint_until = 0.0
var cat_sprint_next = CAT_SPRINT_DELAY
var siphon_ready = 0.0
var siphon_trip_time = -1.0
var siphon_trip_used = 0
var vote_time = 0.0
var bell_ready = 0.0
var votes = {}
var notice = ""
var notice_until = 0.0
var traps = []


func _init(map, ids, kind):
	course = map
	mode = kind
	starting_count = ids.size()
	if mode in ["Saboteur", "Tag"]:
		hunter = ids.pick_random()
	goal = 45 + 20 * (ids.size() - 1 - int(hunter != 0))
	for i in ids.size():
		var spawn = HOME + Vector3.FORWARD.rotated(Vector3.UP, TAU * i / ids.size()) * 2.8
		var player = course.rider(spawn)
		player.merge(
			{
				bag = [],
				points = 0,
				banked = 0,
				rescues = 0,
				knocks = 0,
				out = 0.0,
				safe = 4.0,
				cooldown = 0.0,
				pouncing_until = 0.0,
				slot = i,
				trap_ready = 0.0,
				next_point = 15.0
			}
		)
		players[ids[i]] = player
	for i in course.food.size():
		fruit[i] = 0.0


func announce(message):
	notice = message
	notice_until = time + 3


func golden(i):
	return i % 11 == 5


func capacity(player):
	return 5 + player.perks[2] * 3


func cost(player, index):
	return 3 + player.perks[index] * 3


func upgrade(id, index):
	if not players.has(id) or index < 0 or index > 2:
		return
	var s = players[id]
	var price = cost(s, index)
	if s.perks[index] < 3 and s.points >= price:
		s.points -= price
		s.perks[index] += 1


func knock_duration():
	if not hunter:
		return 9.0
	return 9.0 + clampi(players.size() - 4, 0, 4) * 1.25


func revive(s, rescuer = 0):
	s.out = 0.0
	s.safe = time + 3
	if rescuer and players.has(rescuer) and players[rescuer] != s:
		players[rescuer].rescues += 1
	announce("Back in the chase!")


func deposit(id, item):
	var value = 3 if golden(item) else 1
	players[id].points += value
	fruit[item] = time + 32
	if id == hunter:
		if mode == "Saboteur" and stash > 0:
			if siphon_trip_time != time:
				if time < siphon_ready:
					return
				siphon_trip_time = time
				siphon_trip_used = 0
			var remaining = SIPHON_CAP - siphon_trip_used
			if remaining > 0:
				var drain = mini(stash, mini(value, remaining))
				if drain > 0:
					stash -= drain
					siphon_trip_used += drain
					siphon_ready = time + SIPHON_COOLDOWN
		return
	players[id].banked += value
	stash += value
	if golden(item):
		for s in players.values():
			if s.out > time:
				revive(s, id)
				break
	if stash >= goal:
		outcome = "Winter stash full!"


func fling(id, item, velocity):
	loose[item] = {pos = players[id].pos + Vector3.UP, vel = velocity, owner = id, start = time}


func knock(id, from_pounce = false):
	var s = players[id]
	if s.out > time or s.safe > time or id == hunter:
		return false
	s.out = time + knock_duration()
	s.vel = Vector3.ZERO
	for i in s.bag.size():
		fling(id, s.bag[i], Vector3(4, 6, 0).rotated(Vector3.UP, TAU * i / s.bag.size()))
	s.bag.clear()
	if hunter:
		var h = players[hunter]
		h.points += 3
		h.knocks += 1
		if from_pounce:
			h.cooldown = minf(h.cooldown, maxf(time + POUNCE_MIN_COOLDOWN, h.cooldown - POUNCE_CATCH_REFUND))
		check_crew()
	return true


func check_crew():
	if not hunter or outcome:
		return
	for id in players:
		if id != hunter and players[id].out <= time:
			return
	outcome = "Chaser caught the crew!" if players.size() > 1 else "Crew left the yard"


func action(id, action_name, target = 0):
	if not players.has(id) or outcome:
		return
	var s = players[id]
	if s.out > time:
		return
	# Directional actions carry the camera heading even when strafing or standing still.
	if action_name in ["throw", "pounce"] and target is float:
		s.face = Vector3.FORWARD.rotated(Vector3.UP, target)
	match action_name:
		"upgrade":
			upgrade(id, target)
		"throw":
			if s.bag.size():
				fling(id, s.bag.pop_back(), s.face * 16 + Vector3.UP * 5 + s.vel * 0.45)
		"pounce":
			if id == hunter and time >= s.cooldown:
				s.cooldown = time + 3.5 - s.perks[2] * 0.45
				s.pouncing_until = time + 0.35
				s.vel = s.face * 21 + Vector3.UP * 4
				s.ground = false
				for other in players:
					if other != id and s.pos.distance_to(players[other].pos) < 3.6:
						knock(other, true)
		"trap":
			if id == hunter and time >= s.trap_ready and s.ground:
				s.trap_ready = time + 12 - s.perks[2] * 2
				traps.append({pos = s.pos, expires = time + 18})
		"bell":
			if mode == "Saboteur" and time >= bell_ready and s.pos.distance_to(HOME) < 6:
				vote_time = time + 12
				bell_ready = time + 60
				votes.clear()
		"vote":
			if vote_time > time and players.has(target):
				votes[id] = target
				if votes.values().count(target) > players.size() / 2.0:
					vote_time = 0
					votes.clear()
					if target == hunter:
						outcome = "Flying squirrel exposed!"
					else:
						var lost = mini(stash, WRONG_VOTE_PENALTY)
						stash -= lost
						announce(
							"Wrong suspect! Stash lost %d." % lost
							if lost > 0
							else "Wrong suspect! Keep gathering."
						)


func step_loose(dt):
	for i in loose.keys():
		var food = loose[i]
		food.vel.y -= 23 * dt
		var old = food.pos
		food.pos += food.vel * dt
		var floor_y = course.surface(Vector3(food.pos.x, old.y, food.pos.z)).y
		if food.pos.y < floor_y + 0.3 and food.vel.y < 0:
			food.pos.y = floor_y + 0.3
			food.vel *= Vector3(0.7, -0.32, 0.7)
		if old.distance_to(HOME + Vector3.UP) > 3.2:
			food.can_bank = true
		if (
			food.get("can_bank", false)
			and food.pos.distance_to(HOME + Vector3.UP) < 3.2
			and players.has(food.owner)
		):
			deposit(food.owner, i)
			loose.erase(i)
		elif time - food.start > 14:
			fruit[i] = 0
			loose.erase(i)


func gather(id):
	var s = players[id]
	if s.pos.distance_to(HOME) < 3.5:
		while s.bag.size():
			deposit(id, s.bag.pop_back())
		return
	for i in loose.keys():
		var food = loose[i]
		if food.owner == id and time - food.start < 0.65:
			continue
		if s.bag.size() < capacity(s) and food.pos.distance_to(s.pos + Vector3.UP) < 2:
			s.bag.append(i)
			loose.erase(i)
	for i in fruit:
		if s.bag.size() >= capacity(s):
			break
		if fruit[i] <= time and course.food[i].distance_squared_to(s.pos) < 3.5:
			s.bag.append(i)
			fruit[i] = INF


func chase(dt):
	if time < cat_wait:
		return
	var closest = INF
	var target = 0
	for id in players:
		var s = players[id]
		var dist = cat.distance_to(s.pos)
		if s.out <= time and s.safe <= time and dist < closest:
			closest = dist
			target = id
	if target == 0:
		if cat_chase_time > 0.0:
			cat_chase_time = 0.0
			cat_sprints = 0
			cat_sprint_until = 0.0
			cat_sprint_next = CAT_SPRINT_DELAY
		return
	cat_chase_time += dt
	if time >= cat_sprint_until and cat_chase_time >= cat_sprint_next:
		cat_sprints += 1
		var duration = minf(4.5, 3.0 + cat_sprints * 0.5)
		cat_sprint_until = time + duration
		cat_sprint_next = cat_chase_time + duration + CAT_SPRINT_REST
		announce("The cat is sprinting!")
	var on_floor = cat.y < 1 and players[target].pos.y < 1
	if cat_target != target or on_floor or cat.distance_to(cat_waypoint) < 0.3 or closest < 6:
		cat_target = target
		cat_waypoint = course.pursuit_point(cat, players[target].pos)
	var speed = CAT_BASE_SPEED + mini(cat_sprints, 4) * 0.3
	if time < cat_sprint_until:
		speed = minf(16.0, 10.8 + cat_sprints * 1.4)
	if closest <= 6:
		speed = maxf(speed, CAT_LUNGE_SPEED)
	cat = cat.move_toward(cat_waypoint, dt * speed)
	if cat.distance_to(players[target].pos) < 1.7:
		knock(target)
		cat_wait = time + 4
		cat_chase_time = 0.0
		cat_sprints = 0
		cat_sprint_until = 0.0
		cat_sprint_next = CAT_SPRINT_DELAY


func tick(inputs, dt):
	if outcome:
		return
	time += dt
	if time >= LIMIT:
		outcome = "Chaser ran out the clock!" if hunter else "Winter arrived!"
		return
	step_loose(dt)
	if outcome:
		return
	for id in players:
		var s = players[id]
		if s.out > time:
			continue
		if s.out > 0:
			revive(s)
		var cmd = inputs.get(id, EMPTY)
		course.move(s, cmd.wish, cmd.slide, cmd.jump, id == hunter and cmd.hold, dt)
		if id == hunter:
			if s.next_point <= time:
				s.points += 1
				s.next_point += 15
			if time < s.pouncing_until:
				for other in players:
					if other != id and s.pos.distance_to(players[other].pos) < 2.4:
						knock(other, true)
		else:
			for mate in players.values():
				if mate.out > time and mate.pos.distance_to(s.pos) <= 2.5:
					revive(mate, id)
			for trap in traps.duplicate():
				if trap.expires < time:
					traps.erase(trap)
				elif s.safe <= time and trap.pos.distance_to(s.pos) < 1.6:
					traps.erase(trap)
					knock(id)
		if not outcome and s.out <= time:
			gather(id)
		if outcome:
			return
	if mode == "Cat chase":
		chase(dt)


func depart(id):
	if not players.has(id):
		return
	for item in players[id].bag:
		fruit[item] = 0
	players.erase(id)
	votes.erase(id)
	if id == hunter:
		hunter = 0
		outcome = "Chaser left the yard"
	else:
		check_crew()
