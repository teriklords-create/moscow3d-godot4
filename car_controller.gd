extends VehicleBody3D

@export var max_engine_force := 2600.0
@export var max_brake_force := 75.0
@export var max_steer := 0.42

var engine_running := false
var ign_on := false
var cranking := false
var booster_on := false

var weather_temp := -18.0
var engine_temp := -15.0
var fuel_pressure := 0.0
var battery_v := 12.4
var oil_pressure := 0.0
var rpm := 0.0
var redline := 6400.0
var gear := 1 # -1=R, 0=N, 1..5
var crank_progress := 0.0
var money := 900000

var touch_gas := false
var touch_brake := false
var touch_left := false
var touch_right := false
var cam_mode := 0

var cam_yaw := 0.0
var cam_pitch := 0.24
var cam_dist := 7.2
var dragging_cam := false
var drag_touch_idx := -1
var last_drag_pos := Vector2.ZERO

@onready var cam: Camera3D = get_node("../ChaseCamera")
@onready var world: Node3D = get_parent()

@onready var lbl_stats: Label = get_node("../HUD/TopBar/StatsLabel")
@onready var lbl_msg: Label = get_node("../HUD/MsgLabel")
@onready var lbl_temp: Label = get_node("../HUD/TopBar/TempLabel")
@onready var slider_temp: HSlider = get_node("../HUD/TopBar/TempSlider")

func _ready() -> void:
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = Vector3(0.0, -0.35, 0.0)
	_connect_hud()
	_show_msg("Lacetti готова! Свайп по центру экрана крутит камеру. Зажигание -> Стартер -> Газ!")

func _is_over_control(pos: Vector2) -> bool:
	var hud = get_node("../HUD")
	for child in hud.get_children():
		if child is Control and child.visible and child.get_rect().has_point(pos):
			return true
	var topbar = hud.get_node("TopBar")
	if topbar.get_rect().has_point(pos):
		return true
	return false

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed and not _is_over_control(event.position) and not dragging_cam:
			dragging_cam = true
			drag_touch_idx = event.index
			last_drag_pos = event.position
		elif not event.pressed and event.index == drag_touch_idx:
			dragging_cam = false
			drag_touch_idx = -1
	elif event is InputEventScreenDrag and dragging_cam and event.index == drag_touch_idx:
		var delta_pos: Vector2 = event.position - last_drag_pos
		last_drag_pos = event.position
		cam_yaw -= delta_pos.x * 0.006
		cam_pitch = clampf(cam_pitch + delta_pos.y * 0.005, -0.15, 1.15)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT:
		dragging_cam = event.pressed
		last_drag_pos = event.position
	elif event is InputEventMouseMotion and dragging_cam:
		var delta_pos: Vector2 = event.position - last_drag_pos
		last_drag_pos = event.position
		cam_yaw -= delta_pos.x * 0.006
		cam_pitch = clampf(cam_pitch + delta_pos.y * 0.005, -0.15, 1.15)

func _connect_hud() -> void:
	var hud = get_node("../HUD")
	slider_temp.value = weather_temp
	slider_temp.value_changed.connect(func(v):
		weather_temp = v
		if not engine_running and not cranking:
			engine_temp = weather_temp + 3.0 if weather_temp < 0 else weather_temp
		lbl_temp.text = "❄️ %d°C" % int(weather_temp)
	)
	hud.get_node("TopBar/BtnIgn").pressed.connect(_on_ign_pressed)
	hud.get_node("TopBar/BtnStart").button_down.connect(func(): _set_crank(true))
	hud.get_node("TopBar/BtnStart").button_up.connect(func(): _set_crank(false))
	hud.get_node("TopBar/BtnBooster").pressed.connect(func():
		booster_on = not booster_on
		_show_msg("⚡ Бустер подключён!" if booster_on else "Бустер отключён.")
	)
	hud.get_node("TopBar/BtnCam").pressed.connect(func():
		cam_mode = (cam_mode + 1) % 3
		cam_yaw = 0.0
		if cam_mode == 0:
			cam_dist = 7.2
			cam_pitch = 0.24
		elif cam_mode == 1:
			cam_dist = 0.3
			cam_pitch = 0.06
		else:
			cam_dist = 15.0
			cam_pitch = 0.55
	)
	hud.get_node("TopBar/BtnGarage").pressed.connect(_reset_to_garage)

	hud.get_node("TouchLeft").button_down.connect(func(): touch_left = true)
	hud.get_node("TouchLeft").button_up.connect(func(): touch_left = false)
	hud.get_node("TouchRight").button_down.connect(func(): touch_right = true)
	hud.get_node("TouchRight").button_up.connect(func(): touch_right = false)
	hud.get_node("TouchGas").button_down.connect(func(): touch_gas = true)
	hud.get_node("TouchGas").button_up.connect(func(): touch_gas = false)
	hud.get_node("TouchBrake").button_down.connect(func(): touch_brake = true)
	hud.get_node("TouchBrake").button_up.connect(func(): touch_brake = false)
	hud.get_node("TouchGearUp").pressed.connect(func(): gear = mini(5, gear + 1))
	hud.get_node("TouchGearDn").pressed.connect(func(): gear = maxi(-1, gear - 1))

func _reset_to_garage() -> void:
	global_transform = Transform3D(Basis.IDENTITY, Vector3(0, 1.0, 18))
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	engine_force = 0.0
	brake = 0.0
	steering = 0.0
	_show_msg("🏠 Машина возвращена к гаражу!")

func _on_ign_pressed() -> void:
	if engine_running:
		engine_running = false
		ign_on = false
		rpm = 0.0
		oil_pressure = 0.0
		_show_msg("Зажигание выключено.")
	else:
		ign_on = true
		fuel_pressure = minf(4.0, fuel_pressure + 1.6)
		_show_msg("Бензонасос накачал %.1f бар! Удерживайте СТАРТЕР." % fuel_pressure)

func _set_crank(active: bool) -> void:
	if engine_running:
		cranking = false
		return
	if active:
		ign_on = true
		if battery_v <= 9.0 and not booster_on:
			_show_msg("АКБ сел! Нажми ⚡ Бустер!")
			cranking = false
			return
		cranking = true
	else:
		cranking = false

func _show_msg(t: String) -> void:
	if lbl_msg:
		lbl_msg.text = t

func _physics_process(delta: float) -> void:
	var gas_in := 1.0 if (touch_gas or Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP)) else 0.0
	var brk_in := 1.0 if (touch_brake or Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN)) else 0.0
	var steer_in := 0.0
	if touch_left or Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		steer_in += 1.0
	if touch_right or Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		steer_in -= 1.0

	var speed_kmh := linear_velocity.length() * 3.6
	var speed_steer_factor := clampf(1.0 - (speed_kmh / 140.0), 0.35, 1.0)
	steering = move_toward(steering, steer_in * max_steer * speed_steer_factor, delta * 3.2)

	if engine_running:
		var idle_rpm := 700.0 if engine_temp >= 70.0 else 700.0 + clampf((70.0 - engine_temp) / 70.0, 0.0, 1.0) * 580.0
		var target_rpm := idle_rpm + gas_in * (redline - idle_rpm)
		if gear != 0:
			target_rpm = maxf(idle_rpm, speed_kmh * (110.0 / float(abs(gear))) + gas_in * 1300.0)
		rpm = lerpf(rpm, minf(redline, target_rpm), delta * 6.0)
		engine_temp = minf(90.0, engine_temp + (0.6 + gas_in * 1.5) * delta)
		fuel_pressure = lerpf(fuel_pressure, 3.8, delta * 2.0)
		oil_pressure = minf(100.0, oil_pressure + 45.0 * delta)
		battery_v = minf(14.4, battery_v + 0.3 * delta)
	elif cranking:
		var cold_pen := maxf(0.25, 1.0 - maxf(0.0, -engine_temp) * 0.022)
		var fuel_mult := clampf(fuel_pressure / 2.5, 0.2, 1.4)
		var bst_mult := 1.6 if booster_on else 1.0
		rpm = 180.0 * cold_pen * bst_mult
		if not booster_on:
			battery_v = maxf(8.5, battery_v - 0.35 * delta)
		crank_progress += 55.0 * cold_pen * fuel_mult * bst_mult * delta
		if crank_progress >= 100.0:
			engine_running = true
			cranking = false
			crank_progress = 0.0
			rpm = 1700.0
			_show_msg("Двигатель завёлся! Цель: %s (+%d ₽)" % [world.current_target_name, world.current_pay])
	else:
		rpm = lerpf(rpm, 0.0, delta * 5.0)
		crank_progress = maxf(0.0, crank_progress - 20.0 * delta)

	if engine_running and gear != 0:
		var gear_mult := 1.35 - float(abs(gear)) * 0.14
		var dir_sign := 1.0 if gear == -1 else -1.0
		var max_gear_spd := 38.0 * float(abs(gear))
		if speed_kmh < max_gear_spd:
			engine_force = gas_in * max_engine_force * gear_mult * dir_sign
		else:
			engine_force = 0.0
	else:
		engine_force = 0.0
	brake = brk_in * max_brake_force

	apply_central_force(Vector3(0, -speed_kmh * 18.0, 0))

	if global_position.y < -5.0:
		_reset_to_garage()

	var dist := Vector2(global_position.x - world.current_target.x, global_position.z - world.current_target.z).length()
	if dist < 16.0 and linear_velocity.length() < 12.0:
		money += world.current_pay
		var done_name: String = world.current_target_name
		var earned: int = world.current_pay
		world.pick_next_order()
		_show_msg("✅ Доставлено (%s): +%d ₽! Новая цель: %s" % [done_name, earned, world.current_target_name])

	if cam:
		var focus := global_position + Vector3(0, 1.15, 0)
		var car_yaw := rotation.y
		var total_yaw := car_yaw + cam_yaw
		var horiz_dist := cam_dist * cos(cam_pitch)
		var vert_dist := cam_dist * sin(cam_pitch)
		var offset := Vector3(
			sin(total_yaw) * horiz_dist,
			maxf(0.45, vert_dist),
			cos(total_yaw) * horiz_dist
		)
		var desired_pos := focus + offset
		if cam_mode == 1:
			var fwd := -global_transform.basis.z.normalized()
			desired_pos = global_position + Vector3(0, 1.55, 0) + fwd * 0.35
			focus = desired_pos + fwd * 20.0
		cam.global_position = cam.global_position.lerp(desired_pos, delta * 10.0)
		cam.look_at(focus, Vector3.UP)

	if lbl_stats:
		var g_str := "R" if gear == -1 else ("N" if gear == 0 else str(gear))
		if engine_running:
			lbl_stats.text = "💰 %d ₽ | %d км/ч | КПП: %s | %d об/м | Мотор: %d°C | Цель: %dм" % [
				money, int(speed_kmh), g_str, int(rpm), int(engine_temp), int(dist)
			]
		else:
			lbl_stats.text = "💰 %d ₽ | %d км/ч | КПП: %s | %d об/м | Мотор: %d°C | Топл: %.1fб | АКБ: %.1fВ | Цель: %dм" % [
				money, int(speed_kmh), g_str, int(rpm), int(engine_temp), fuel_pressure, battery_v, int(dist)
			]
