extends Node2D

const BANK := 310.0
const CITY := 940.0
const BOUNDS := Rect2(-1550, -950, 3100, 1900)
const CAR_MASS := 65
const TRUCK_MASS := 160

class Target:
	var point: Vector2
	var direction: Vector2
	var kind: int
	var color: Color

var targets: Array[Target] = []
var splashes: Array[Vector4] = []
var buildings: Array[Rect2] = []
var ground_details: PackedVector2Array
var player := Vector2(160, 0)
var heading := 0.0
var body := 1.0
var mass := 18
var bite_time := 0.0
var moving := false
var left_touch := -1
var touch_start := Vector2.ZERO
var touch_offset := Vector2.ZERO
var clock := 0.0
var camera := Camera2D.new()
var hud := Label.new()
var creature: Texture2D

func _ready() -> void:
	if ResourceLoader.exists("res://crocodile.webp"):
		creature = load("res://crocodile.webp")
	var rng := RandomNumberGenerator.new()
	rng.seed = 7409
	for i in 1900:
		ground_details.append(Vector2(rng.randf_range(-1600, 1600), rng.randf_range(-1000, 1000)))
	for y in range(-830, 860, 240):
		buildings.append(Rect2(1040, y, 150, 98))
		buildings.append(Rect2(1315, y + 55, 154, 118))
	for i in 48:
		spawn_target(0)
	for i in 23:
		spawn_target(1 if i < 17 else 2)
	add_child(camera)
	camera.position = player
	var interface := CanvasLayer.new()
	add_child(interface)
	interface.add_child(hud)
	hud.position = Vector2(22, 17)
	hud.add_theme_font_size_override("font_size", 22)
	hud.add_theme_color_override("font_shadow_color", Color.BLACK)
	hud.add_theme_constant_override("shadow_offset_x", 2)
	hud.add_theme_constant_override("shadow_offset_y", 2)
	update_hud()

func spawn_target(kind: int) -> void:
	var target := Target.new()
	target.kind = kind
	target.point = Vector2(randf_range(-180, 725), randf_range(-850, 850))
	target.direction = Vector2.from_angle(randf() * TAU)
	if kind > 0:
		target.point.x = [765.0, 825.0, 885.0].pick_random()
		target.direction = Vector2(0, [-1, 1].pick_random())
	target.color = Color.from_hsv(randf(), 0.58, 0.78)
	targets.append(target)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed and event.position.x < get_viewport_rect().size.x * 0.5 and left_touch == -1:
			left_touch = event.index
			touch_start = event.position
		elif event.pressed and event.position.x >= get_viewport_rect().size.x * 0.5:
			bite()
		elif not event.pressed and event.index == left_touch:
			left_touch = -1
			touch_offset = Vector2.ZERO
	elif event is InputEventScreenDrag and event.index == left_touch:
		touch_offset = event.position - touch_start
	elif event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_SPACE:
		bite()

func _physics_process(delta: float) -> void:
	clock += delta
	bite_time = maxf(0, bite_time - delta)
	var axis := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	axis += Vector2(
		float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)),
		float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W)))
	axis = (axis + touch_offset / 58.0).limit_length()
	moving = axis.length() > 0.08
	if moving:
		heading = lerp_angle(heading, axis.angle() + PI / 2.0, 1.0 - exp(-15.0 * delta))
		var next := player + axis * (205.0 + minf(95, mass * 0.35)) * delta
		next = next.clamp(BOUNDS.position, BOUNDS.end)
		if not hits_building(next):
			player = next
	for target in targets:
		if target.kind == 0:
			var away := target.point - player
			if away.length() < 125.0 * body:
				target.direction = away.normalized()
			target.point += target.direction * (108 if away.length() < 125.0 * body else 34) * delta
			if target.point.x < -240 or target.point.x > 720:
				target.direction.x *= -1
			if absf(target.point.y) > 865:
				target.direction.y *= -1
			target.point = target.point.clamp(Vector2(-240, -865), Vector2(720, 865))
		else:
			target.point.y = wrapf(target.point.y + target.direction.y * 116 * delta, -940, 940)
	for i in range(splashes.size() - 1, -1, -1):
		splashes[i].w -= delta
		if splashes[i].w <= 0:
			splashes.remove_at(i)
	var desired := 1.0 + log(float(mass) / 18.0) * 0.48
	body = lerpf(body, desired, 1.0 - exp(-6.0 * delta))
	camera.position = camera.position.lerp(player, 1.0 - exp(-8.0 * delta))
	camera.zoom = Vector2.ONE / (0.84 + body * 0.16)
	queue_redraw()

func hits_building(point: Vector2) -> bool:
	for building in buildings:
		if building.grow(14.0 * body).has_point(point):
			return true
	return false

func bite() -> void:
	if bite_time > 0:
		return
	bite_time = 0.34
	var mouth := player + Vector2.UP.rotated(heading) * 60.0 * body
	var candidate: Target
	var nearest := 64.0 * body
	for target in targets:
		var threshold: int = [0, CAR_MASS, TRUCK_MASS][target.kind]
		var distance := mouth.distance_to(target.point)
		if mass >= threshold and distance < nearest:
			candidate = target
			nearest = distance
	if candidate == null:
		return
	var kind := candidate.kind
	mass += [9, 33, 70][kind]
	for i in 15:
		var point := candidate.point + Vector2.from_angle(randf() * TAU) * randf_range(0, 35) * body
		splashes.append(Vector4(point.x, point.y, randf_range(2, 8) * body * (1 if kind == 0 else -1), 2.4))
	targets.erase(candidate)
	spawn_target(kind)
	update_hud()

func update_hud() -> void:
	var next_goal := "كل المشاة حتى توصل إلى 65 كغم وتفتح السيارات"
	if mass >= CAR_MASS:
		next_goal = "السيارات مفتوحة • الشاحنات عند 160 كغم"
	if mass >= TRUCK_MASS:
		next_goal = "الشاحنات مفتوحة • استمر بالنمو"
	hud.text = "IBRA CROCODILE   |   %d كغم\n%s\nWASD / الأسهم للحركة  •  Space للعضّ" % [mass, next_goal]
	if DisplayServer.is_touchscreen_available():
		hud.text = "IBRA CROCODILE   |   %d كغم\n%s\nاسحب يسار للحركة  •  المس يمين للعضّ" % [mass, next_goal]

func _draw() -> void:
	draw_rect(Rect2(-2300, -1700, 4600, 3400), Color("#142522"))
	draw_rect(Rect2(-1700, -1000, 1740, 2000), Color("#294c44"))
	draw_rect(Rect2(40, -1000, 282, 2000), Color("#756c48"))
	draw_rect(Rect2(BANK, -1000, 1440, 2000), Color("#52594b"))
	draw_rect(Rect2(730, -1000, 190, 2000), Color("#323638"))
	draw_rect(Rect2(715, -1000, 15, 2000), Color("#a9a496"))
	draw_rect(Rect2(920, -1000, 20, 2000), Color("#a9a496"))
	for y in range(-970, 990, 74):
		draw_rect(Rect2(822, y, 5, 32), Color("#b7a068"))
	for point in ground_details:
		if point.x < 40:
			draw_line(point, point + Vector2(12 + 4 * sin(clock + point.y), 1), Color(0.56, 0.75, 0.66, 0.17), 1)
		elif point.x < 720 or point.x > CITY:
			draw_circle(point, 2.5 + absf(sin(point.y)) * 3, Color(0.18, 0.23, 0.12, 0.4))
	for building in buildings:
		draw_rect(Rect2(building.position + Vector2(12, 12), building.size), Color(0, 0, 0, 0.32))
		draw_rect(building, Color("#a29780"))
		draw_rect(building.grow(-8), Color("#706d60"))
		draw_rect(Rect2(building.position + Vector2(18, 18), Vector2(26, 31)), Color("#b1a68e"))
	for splash in splashes:
		var tint := Color("#891b1c") if splash.z > 0 else Color("#df912e")
		tint.a = minf(splash.w, 1.0)
		draw_circle(Vector2(splash.x, splash.y), absf(splash.z), tint)
	for target in targets:
		draw_set_transform(target.point, target.direction.angle() + PI / 2.0)
		if target.kind == 0:
			var steps := sin(clock * 13 + target.point.y) * 5
			draw_line(Vector2(-4, 2), Vector2(-4, 11 + steps), Color("#232b2e"), 4)
			draw_line(Vector2(4, 2), Vector2(4, 11 - steps), Color("#232b2e"), 4)
			draw_rect(Rect2(-8, -4, 16, 11), target.color)
			draw_circle(Vector2(0, -7), 5.5, Color("#cb9871"))
		else:
			var length := 53 if target.kind == 1 else 83
			draw_rect(Rect2(-17, -length / 2.0, 34, length), Color("#181d1f"))
			draw_rect(Rect2(-14, -length / 2.0 + 2, 28, length - 4), target.color)
			draw_rect(Rect2(-12, -length / 2.0 + 10, 24, 9), Color("#a1b5bd"))
			draw_rect(Rect2(-12, length / 2.0 - 12, 24, 6), Color("#536065"))
	draw_set_transform(player, heading + (sin(clock * 11) * 0.06 if moving else 0.0), Vector2(body * (1.0 + 0.05 * log(float(mass) / 18.0)), body))
	draw_circle(Vector2(5, 7), 25, Color(0, 0, 0, 0.26))
	if creature != null:
		var width := 156.0 * float(creature.get_width()) / creature.get_height()
		draw_texture_rect(creature, Rect2(-width / 2, -76, width, 156), false)
	else:
		draw_colored_polygon(PackedVector2Array([Vector2(-15,-13),Vector2(15,-13),Vector2(21,14),Vector2(12,40),Vector2(4,74),Vector2(-4,53),Vector2(-20,23)]), Color("#465832"))
		draw_rect(Rect2(-11,-64,22,50), Color("#617345"))
		for side in [-1,1]:
			draw_line(Vector2(side * 11,-9),Vector2(side * 29,-2),Color("#52663e"),9)
			draw_line(Vector2(side * 12,18),Vector2(side * 28,30),Color("#52663e"),11)
			draw_circle(Vector2(side * 9,-32),3,Color("#bd8a38"))
	if bite_time > 0.19:
		draw_arc(Vector2(0,-65), 23 + (0.34 - bite_time) * 82, PI * 1.12, PI * 1.88, 18, Color(1, 0.82, 0.58, 0.64), 2)
	draw_set_transform(Vector2.ZERO)
