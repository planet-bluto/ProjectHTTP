extends CharacterBody3D

const BASICALLY_ZERO = 0.1

@export var WEIGHT = 2.0
@export var ACCEL = 1.3
@export var FRIC = 1.03

@export var MAX_SPEED = 80.0
#@export var TURN_SPEED = 0.15
@export var MAX_TURN = 2.0
@export var TURN_LERP_VALUE = 0.43
@export var TURN_ADJUSTMENT_LERP_VALUE = 0.094
#@export var TURN_FRIC = 1.23

var grounded = false
var motion = Vector3()
var accerlation_progress = 0.0

var target_turn_dir = 0.0
var turn_dir = 0.0
var turn_sign := 1

@export var turn_input_easing_curve: Curve
@export var turn_multiplier_over_acceleration_curve: Curve

var state := ""
var _prev_state := state

@onready var GroundDetection: ShapeCast3D = $GroundDetection
@onready var Pivot: Node3D = $Pivot
@onready var CamPivot: Node3D = $CamPivot
@onready var Cam: Node3D = $CamPivot/Camera3D
@onready var Anims: AnimationPlayer = $Pivot/kero_2/AnimationPlayer

func _physics_process(delta: float) -> void:
	
	if (Input.is_action_pressed("DRIVE")):
		motion.z -= ACCEL
	else:
		motion.z /= FRIC
	
	motion.z = clamp(motion.z, -MAX_SPEED, 0.0)
	
	#if (Input.is_action_pressed("L") or Input.is_action_pressed("R")):
	#	turn_dir += -TURN_SPEED if Input.is_action_pressed("R") else TURN_SPEED
	#	turn_dir = clamp(turn_dir, -1.0, 1.0)
	#else:
	#	if (abs(turn_dir) >= TURN_SPEED):
	#		turn_dir /= TURN_FRIC
	#	else:
	#		turn_dir = 0.0
	
	var joy_dir = Input.get_vector("L", "R", "U", "D")
	target_turn_dir = -joy_dir.x
	
	#if (Input.is_action_pressed("L") or Input.is_action_pressed("R")):
	#	target_turn_dir = -1.0 if Input.is_action_pressed("R") else 1.0
	#else:
	#	target_turn_dir = 0.0
	
	turn_sign = sign(target_turn_dir) if sign(target_turn_dir) != 0.0 else turn_sign
	
	turn_dir = lerp(turn_dir, target_turn_dir, TURN_LERP_VALUE)
	
	#turn_dir = spring(abs(turn_dir), abs(target_turn_dir), 0.2, 0.09, "turn") * turn_sign
	
	var eased_turn_dir = turn_input_easing_curve.sample(abs(turn_dir)) * turn_sign
	
	#var turn_mult = (eased_turn_dir * remap(accerlation_progress, 0.0, 1.0, 3.9, 1.0)) * ease(accerlation_progress, 1.35)
	var turn_mult = turn_multiplier_over_acceleration_curve.sample(accerlation_progress) * eased_turn_dir
	
	#print("turn_dir: ", turn_dir)
	
	#CamPivot.rotation.y = lerp_angle(CamPivot.rotation.y, deg_to_rad((-turn_mult * 15.0)), 0.07)
	#Cam.rotation_degrees.z = lerp(Cam.rotation_degrees.z, (turn_mult * 3.0), 0.05)
	
	Pivot.rotation_degrees.z = lerp(Pivot.rotation_degrees.z, (turn_dir * 8.0), 0.08)
	#Pivot.global_rotation.y = lerp_angle(Pivot.global_rotation.y, deg_to_rad(global_rotation_degrees.y + (turn_mult * 30.0)), 0.1)
	
	if (Anims.current_animation == "DRIVE"): Anims.speed_scale = remap(accerlation_progress, 0.0, 1.0, 1.35, 0.8)
	else: Anims.speed_scale = 1.0
	#
	#print("(post) turn_dir: ", turn_dir)
	#print("turn_mult: ", turn_mult)
	
	#var accerlation_progress = (abs(motion.z) / MAX_SPEED)
	Pivot.global_rotation.y += deg_to_rad((turn_mult * MAX_TURN))
	#global_rotation.y = lerp_angle(global_rotation.y, Pivot.global_rotation.y, TURN_ADJUSTMENT_LERP_VALUE)
	global_rotation.y = lerp_angle(global_rotation.y, Pivot.global_rotation.y, TURN_ADJUSTMENT_LERP_VALUE)
	
	if (GroundDetection.is_colliding()):
		grounded = true
		_grounded_process(delta)
	else:
		grounded = false
		_ungrounded_process(delta)
	
	var delta_mult = (delta / (1.0 / 60.0))
	velocity = ((motion * delta_mult).rotated(Vector3.UP, global_rotation.y))
	move_and_slide()
	
	accerlation_progress = (abs(motion.z) / MAX_SPEED)
	
	#Pivot.global_rotation.y = global_rotation.y
	
	Pivot.global_position = global_position
	
	state = _state_determine()
	_state_process()

func _grounded_process(delta):
	motion.y = 0.0

func _ungrounded_process(delta):
	motion.y -= WEIGHT
	motion.y = clamp(motion.y, -INF, 100.0)

func _state_process():
	if (_prev_state != state):
		_prev_state = state
		
		if (not Anims.has_animation(state)): return
		Anims.play(state, 0.3)

func _state_determine():
	if (not grounded):
		return "IDLE_AIR"
	
	if (Input.is_action_pressed("DRIVE") or accerlation_progress > 0.4):
		return "DRIVE"
	
	return "IDLE"
