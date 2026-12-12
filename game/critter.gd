extends Node3D

const Model = preload("res://game/mesh.gd")
const SCARVES = ["1aa99c", "fa4d51", "6f72ed", "f6b522", "f071ba", "438ee2", "95c941", "d65325"]
const CREAM = Color("ffdfaa")
const DARK = Color("392334")
var body = Node3D.new()
var tail = MeshInstance3D.new()
var feet = []
var wings = MeshInstance3D.new()
var cargo = MeshInstance3D.new()
var clock = 0.0
var is_cat = false


func setup(slot, cat = false):
	is_cat = cat
	add_child(body)
	var fur = Color("515268") if cat else Color("ce5925")
	var gold = Color("858198") if cat else Color("ec8033")
	var accent = Color(SCARVES[slot])
	var m = Model.new()
	m.ball(Vector3(0, 0.71, 0), Vector3(0.49, 0.62, 0.49), fur, 13)
	m.ball(Vector3(0, 0.72, -0.18), Vector3(0.42, 0.55, 0.39), CREAM, 12)
	m.ball(Vector3(0, 1.49, -0.21), Vector3(0.66, 0.59, 0.59), gold, 16)
	for side in [-1, 1]:
		var x = float(side)
		m.ball(Vector3(0.43 * x, 1.93, -0.13), Vector3(0.21, 0.38, 0.16), fur, 10, x * 0.28)
		m.ball(Vector3(0.43 * x, 1.94, -0.213), Vector3(0.137, 0.26, 0.103), Color("ffad86"), 9, x * 0.28)
		m.ball(Vector3(0.25 * x, 1.33, -0.55), Vector3(0.32, 0.265, 0.27), CREAM, 12)
		m.ball(Vector3(0.32 * x, 1.58, -0.70), Vector3(0.113, 0.146, 0.095), DARK, 11)
		m.ball(Vector3(0.32 * x - 0.022, 1.63, -0.782), Vector3.ONE * 0.037, Color.WHITE, 8)
		m.ball(Vector3(0.414 * x, 0.68, -0.31), Vector3(0.14, 0.23, 0.155), gold, 10, x * 0.4)
		m.ball(Vector3(0.385 * x, 0.58, -0.406), Vector3.ONE * 0.133, fur, 9)
		var leg = Model.new()
		leg.ball(Vector3(0, 0.2, 0), Vector3(0.22, 0.23, 0.24), fur, 10)
		leg.ball(Vector3(0, 0.125, -0.13), Vector3(0.2, 0.125, 0.31), gold, 11)
		var foot = MeshInstance3D.new()
		foot.mesh = leg.finish()
		body.add_child(foot)
		foot.position.x = side * 0.303
		feet.append(foot)
	m.ball(Vector3(0, 1.401, -0.815), Vector3(0.115, 0.084, 0.08), DARK, 10)
	m.box(Vector3(0, 1.19, -0.792), Vector3(0.14, 0.137, 0.06), Color.FLORAL_WHITE)
	m.rod(Vector3(0, 1.0, -0.04), Vector3(0, 1.18, -0.04), 0.51, 0.55, accent, 14)
	m.ball(Vector3(-0.385, 1.067, 0.32), Vector3.ONE * 0.164, accent, 8)
	m.rod(Vector3(-0.37, 1.08, 0.33), Vector3(-0.75, 0.85, 0.74), 0.104, 0.154, accent, 6)
	if cat:
		m.ball(Vector3(0, 1.02, -0.565), Vector3.ONE * 0.12, Color.GOLD)
	else:
		m.rod(Vector3(-0.1, 1.96, -0.36), Vector3(0.17, 2.21, -0.26), 0.147, 0.013, fur)
	var head = MeshInstance3D.new()
	head.mesh = m.finish()
	body.add_child(head)
	var plume = Model.new()
	if cat:
		plume.rod(Vector3.ZERO, Vector3(0.4, 0.8, 0.77), 0.11, 0.13, fur)
		plume.rod(Vector3(0.4, 0.8, 0.77), Vector3(0.68, 1.26, 0.91), 0.13, 0.09, CREAM)
	else:
		plume.ball(Vector3(0.23, 0.41, 0.47), Vector3(0.35, 0.61, 0.41), fur, 12, 0.4)
		plume.ball(Vector3(0.55, 1.01, 0.62), Vector3(0.57, 0.87, 0.48), fur, 14, 0.29)
		plume.ball(Vector3(0.62, 1.49, 0.58), Vector3(0.57, 0.64, 0.49), gold, 14, -0.38)
		plume.ball(Vector3(0.34, 1.77, 0.51), Vector3(0.54, 0.39, 0.46), Color("ffbc69"), 12, -0.29)
		plume.rod(Vector3(0.20, 1.78, 0.52), Vector3(-0.26, 1.37, 0.38), 0.32, 0.025, Color("ffcf86"), 12)
	tail.mesh = plume.finish()
	body.add_child(tail)
	tail.position = Vector3(0, 0.31, 0.24)
	var flap = Model.new()
	for x in [-1, 1]:
		flap.tri(
			Vector3(x * 0.25, 0.9, -0.5),
			Vector3(x * 1.84, 1.0, -0.3),
			Vector3(x * 0.25, 0.6, 0.95),
			Color("ffc693")
		)
		flap.rod(Vector3(0, 0.9, -0.5), Vector3(x * 1.84, 1.0, -0.3), 0.11, 0.065, fur)
	wings.mesh = flap.finish()
	body.add_child(wings)
	wings.hide()
	body.add_child(cargo)
	cargo.position = Vector3(0, 0.68, -0.71)
	cargo.scale = Vector3.ONE * 0.67
	cargo.hide()
	if cat:
		scale = Vector3.ONE * 1.42


func animate(dt, speed, ground = true, sliding = false, flying = false, knocked = false):
	clock += dt * (2.8 + speed * 0.96)
	var stride = minf(speed * 0.13, 1.0) if ground and not sliding and not knocked else 0.0
	body.position.y = absf(sin(clock)) * 0.14 * stride + 0.02 * sin(clock)
	body.rotation.x = lerp_angle(
		body.rotation.x, -0.84 if flying else (-0.44 if sliding else -stride * 0.19), minf(dt * 13, 1)
	)
	body.rotation.z = lerp_angle(body.rotation.z, 1.15 if knocked else 0.045 * cos(clock), minf(dt * 9, 1))
	body.scale.y = lerpf(body.scale.y, 0.67 if sliding else 1.0, minf(dt * 12, 1))
	tail.rotation.z = -0.20 + sin(clock * 0.55) * 0.145
	tail.rotation.x = (1.08 if sliding or flying else 0.14) + sin(clock) * 0.08
	feet[0].position.z = stride * sin(clock) * 0.32
	feet[1].position.z = -feet[0].position.z
	wings.visible = flying
