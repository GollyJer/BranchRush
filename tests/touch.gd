extends SceneTree

var scene


func _initialize():
	call_deferred("test")


func finger(index, pos, down = true):
	var event = InputEventScreenTouch.new()
	event.position = pos
	event.index = index
	event.pressed = down
	scene._input(event)


func button(name):
	var button_pos = scene.touch.controls(scene.ui.size)[name]
	var pos = Vector2(button_pos.x, button_pos.y)
	finger(3, pos)
	finger(3, pos, false)


func test():
	scene = load("res://main.tscn").instantiate()
	root.add_child(scene)
	var touch = scene.touch
	touch.enabled = true
	scene.race(0)
	var size = scene.ui.size
	var pos = touch.stick(size) + Vector2.UP * 80
	finger(0, pos)
	for i in 10:
		scene._physics_process(1.0 / 60)
	var trail = scene.net.game
	assert(trail.started and trail.players[1].slide and trail.speed > 0)
	finger(1, size / 2)
	var look = InputEventScreenDrag.new()
	look.index = 1
	look.relative = Vector2(42, -17)
	scene._input(look)
	assert(scene.yaw < 0 and touch.axis == Vector2.UP)
	var jump = touch.controls(size).Jump
	finger(2, Vector2(jump.x, jump.y))
	scene._physics_process(1.0 / 60)
	assert(touch.jump_id == 2 and trail.players[1].vel.y > 0)
	finger(2, Vector2.ZERO, false)
	assert(touch.jump_id == -1 and touch.axis == Vector2.UP)
	button("Slide")
	assert(not touch.sliding)
	button("Reset")
	assert(trail.falls == 1 and scene.yaw == 0)
	button("Pause")
	assert(scene.ui.screen == "pause" and touch.axis == Vector2.ZERO and touch.look_id == -1)
	scene.home()
	scene.solo(false)
	var player = scene.net.game.players[1]
	player.points = 5
	finger(0, Vector2(size.x / 2 - 128, size.y - 48))
	assert(player.perks[0] == 1)
	var yaw = scene.yaw
	button("Turn")
	assert(is_equal_approx(scene.yaw, yaw + PI))
	player.bag.append(0)
	button("Throw")
	assert(player.bag.is_empty())
	scene.home()
	print("Touch movement, camera, jump, slide, checkpoint, pause and backyard checks passed")
	quit()
