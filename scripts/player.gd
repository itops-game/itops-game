extends CharacterBody3D

signal prompt_changed(text: String)

const SPEED := 4.5
const SPRINT := 7.0
const JUMP_VELOCITY := 4.6
const GRAVITY := 13.0
const MOUSE_SENS := 0.0025
const INTERACT_RANGE := 3.0
const CROUCH_SPEED := 2.2
const STAND_H := 1.8
const CROUCH_H := 1.05

var field: Node
var cam: Camera3D
var ray: RayCast3D
var _pitch := 0.0
var _interact_held := false
var _remove_held := false
var _last_prompt := ""
var input_locked := false
var _crouching := false
var _cap: CapsuleShape3D
var _col: CollisionShape3D
var _stand_eye := 1.6
var _crouch_eye := 0.88
var _wheel_held := false
const WALK_FOV := 75.0
var look_zoom := 1.0

func _ready() -> void:
	# Player collision (capsule, origin at feet)
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.32
	cap.height = STAND_H
	col.shape = cap
	col.position.y = STAND_H * 0.5
	add_child(col)
	_cap = cap
	_col = col

	# First person camera
	cam = Camera3D.new()
	cam.position = Vector3(0, 1.6, 0)
	cam.current = true
	cam.fov = WALK_FOV
	add_child(cam)

	# Interaction ray
	ray = RayCast3D.new()
	ray.target_position = Vector3(0, 0, -INTERACT_RANGE)
	ray.collision_mask = 1
	ray.enabled = true
	ray.add_exception(self)
	cam.add_child(ray)

	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)

func _unhandled_input(event: InputEvent) -> void:
	if input_locked:
		return
	if event is InputEventMouseButton and event.pressed and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED:
		if _zoom(event.button_index):
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
		rotate_y(-event.relative.x * MOUSE_SENS / look_zoom)
		_pitch = clamp(_pitch - event.relative.y * MOUSE_SENS / look_zoom, deg_to_rad(-85.0), deg_to_rad(85.0))
		cam.rotation.x = _pitch
	elif event is InputEventKey and event.pressed and not event.echo and (event.keycode == KEY_C or event.keycode == KEY_CTRL):
		_crouching = not _crouching
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		if Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
			Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
		else:
			Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)

func _zoom(button: MouseButton) -> bool:
	match button:
		MOUSE_BUTTON_WHEEL_UP: look_zoom = minf(5.0,look_zoom*1.25)
		MOUSE_BUTTON_WHEEL_DOWN: look_zoom = maxf(1.0,look_zoom/1.25)
		MOUSE_BUTTON_MIDDLE: look_zoom = 1.0
		_: return false
	cam.fov = rad_to_deg(2*atan(tan(deg_to_rad(WALK_FOV/2))/look_zoom))
	return true

func _physics_process(delta: float) -> void:
	if input_locked:
		return
	if not is_on_floor():
		velocity.y -= GRAVITY * delta

	var input_dir := Vector2.ZERO
	if Input.is_key_pressed(KEY_W):
		input_dir.y -= 1.0
	if Input.is_key_pressed(KEY_S):
		input_dir.y += 1.0
	if Input.is_key_pressed(KEY_A):
		input_dir.x -= 1.0
	if Input.is_key_pressed(KEY_D):
		input_dir.x += 1.0
	input_dir = input_dir.normalized()

	var dir := (transform.basis * Vector3(input_dir.x, 0.0, input_dir.y)).normalized()
	var speed := CROUCH_SPEED if _crouching else (SPRINT if Input.is_key_pressed(KEY_SHIFT) else SPEED)
	var target_h := CROUCH_H if _crouching else STAND_H
	_cap.height = move_toward(_cap.height, target_h, delta * 4.5)
	_col.position.y = _cap.height * 0.5
	cam.position.y = move_toward(cam.position.y, _crouch_eye if _crouching else _stand_eye, delta * 4.5)
	if dir != Vector3.ZERO:
		velocity.x = dir.x * speed
		velocity.z = dir.z * speed
	else:
		velocity.x = move_toward(velocity.x, 0.0, speed * 8.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, speed * 8.0 * delta)

	if Input.is_key_pressed(KEY_SPACE) and is_on_floor() and not _crouching:
		velocity.y = JUMP_VELOCITY

	move_and_slide()
	_update_interaction()

func _update_interaction() -> void:
	var collider := ray.get_collider()
	var want := Input.is_key_pressed(KEY_E)
	var remove := Input.is_key_pressed(KEY_R)
	var secondary := Input.is_key_pressed(KEY_F)
	var text: String = field.context(collider, want and not _interact_held) if field else ""
	if text == "" and collider and collider.has_method("get_prompt"):
		text = collider.get_prompt()
		if want and not _interact_held and collider.has_method("interact"):
			collider.interact(self)
		if remove and not _remove_held and collider.has_method("remove_item"):
			collider.remove_item(self)
		if secondary and not _wheel_held:
			if collider.has_method("secondary_action"):
				collider.secondary_action()
			elif collider.has_method("toggle_wheels"):
				collider.toggle_wheels()
	_interact_held = want
	_remove_held = remove
	_wheel_held = secondary

	if text != _last_prompt:
		_last_prompt = text
		prompt_changed.emit(text)
