extends Node3D

const BAR := Vector3(0,4.8,0)
const SAVE := "user://catches.cfg"
var torso: RigidBody3D
var hands: Array[RigidBody3D] = []
var legs: Array[RigidBody3D] = []
var arms: Array[RigidBody3D] = []
var grips: Array[PinJoint3D] = []
var bodies: Array[RigidBody3D] = []
var anchor: StaticBody3D
var counter: Label
var status: Label
var catches := 0
var drive := 0.0
var tuck := false
var pose := ""
var started := false
const RU := {"ARCH":"Прогиб","PIKE":"Складка","LAYOUT":"Прямо","TUCK":"Группировка","SQUAT":"Присед","LET GO":"Отпустить","STICK":"Фиксация","SLOW":"Замедлить","↻":"↻"}
var motors: Array[HingeJoint3D] = []
var targets: Array[float] = []
var follow: Camera3D
var bars: Array[StaticBody3D] = []
var feet: Array[RigidBody3D] = []
var landing: Array[PinJoint3D] = []
var stick := false
var cooldown := 0.0
var held := false
var grab_requested := true

func mesh_part(parent: Node3D, size: Vector3, color: Color, rounded: bool) -> void:
	var m := MeshInstance3D.new()
	if rounded:
		var s := SphereMesh.new()
		s.radius = 0.5
		s.height = 1.0
		m.mesh = s
		m.scale = size
	else:
		var b := BoxMesh.new()
		b.size = size
		m.mesh = b
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	m.material_override = mat
	parent.add_child(m)

func fixed(p: Vector3, size: Vector3, color: Color, solid: bool) -> StaticBody3D:
	var b := StaticBody3D.new()
	add_child(b)
	b.position = p
	mesh_part(b,size,color,false)
	if solid:
		var c := CollisionShape3D.new()
		var s := BoxShape3D.new()
		s.size = size
		c.shape = s
		b.add_child(c)
	return b

func part(p: Vector3, size: Vector3, color: Color, weight: float) -> RigidBody3D:
	var b := RigidBody3D.new()
	b.mass = weight
	b.freeze = true
	b.collision_layer = 2
	b.collision_mask = 1
	b.axis_lock_linear_z = true
	b.axis_lock_angular_x = true
	b.axis_lock_angular_y = true
	b.can_sleep = false
	b.continuous_cd = true
	b.angular_damp = 0.35
	add_child(b)
	b.position = p
	mesh_part(b,size,color,true)
	var c := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = size * 0.92
	c.shape = s
	b.add_child(c)
	bodies.append(b)
	return b

func pin(a: PhysicsBody3D, b: PhysicsBody3D, p: Vector3) -> PinJoint3D:
	var j := PinJoint3D.new()
	add_child(j)
	j.position = p
	j.node_a = j.get_path_to(a)
	j.node_b = j.get_path_to(b)
	return j

func hinge(a: PhysicsBody3D, b: PhysicsBody3D, p: Vector3, lower: float, upper: float) -> void:
	var j := HingeJoint3D.new()
	add_child(j)
	j.position = p
	j.node_a = j.get_path_to(a)
	j.node_b = j.get_path_to(b)
	j.set_flag(HingeJoint3D.FLAG_USE_LIMIT,true)
	j.set_param(HingeJoint3D.PARAM_LIMIT_LOWER,lower)
	j.set_param(HingeJoint3D.PARAM_LIMIT_UPPER,upper)
	motors.append(j)
	targets.append(0.0)
	j.set_flag(HingeJoint3D.FLAG_ENABLE_MOTOR,false)
	j.set_param(HingeJoint3D.PARAM_MOTOR_MAX_IMPULSE,0.65)

func _ready() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE) == OK:
		catches = int(cfg.get_value("score","catches",0))
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.background_mode = Environment.BG_COLOR
	world.environment.background_color = Color("#d9e5ee")
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color = Color.WHITE
	world.environment.ambient_light_energy = 0.8
	add_child(world)
	var sun := DirectionalLight3D.new()
	add_child(sun)
	sun.rotation_degrees = Vector3(-45,-35,0)
	sun.shadow_enabled = true
	fixed(Vector3(0,-0.2,0),Vector3(80,0.4,10),Color("#8598a7"),true)
	for z in [-1.25]:
		fixed(Vector3(0,2.4,z),Vector3(0.13,4.8,0.13),Color("#526779"),false)
	anchor = fixed(BAR,Vector3(0.16,0.16,2.65),Color("#e0a344"),false)
	bars.append(anchor)
	for x in [-9.0,-4.5,4.5,9.0,13.5]:
		bars.append(fixed(Vector3(x,4.8,0),Vector3(0.16,0.16,2.65),Color("#e0a344"),false))
		for z in [-1.25,1.25]:
			fixed(Vector3(x,2.4,z),Vector3(0.13,4.8,0.13),Color("#526779"),false)
	var skin := Color("#e9b18b")
	var shirt := Color("#347cdd")
	var pants := Color("#263951")
	torso = part(Vector3(0,3.35,0),Vector3(0.55,0.8,0.58),shirt,3.0)
	var head := part(Vector3(0,4.0,0),Vector3(0.49,0.5,0.49),skin,0.7)
	hinge(torso,head,Vector3(0,3.77,0),-0.35,0.35)
	var hips := part(Vector3(0,2.8,0),Vector3(0.48,0.4,0.53),pants,1.4)
	hinge(torso,hips,Vector3(0,2.99,0),-0.45,0.45)
	for side in [-1.0,1.0]:
		var z: float = side*0.25
		var upper := part(Vector3(0,3.93,z),Vector3(0.22,0.55,0.22),skin,0.55)
		var fore := part(Vector3(0,4.43,z),Vector3(0.2,0.5,0.2),skin,0.45)
		var hand := part(Vector3(0,4.76,z),Vector3(0.23,0.24,0.23),skin,0.2)
		hinge(torso,upper,Vector3(0,3.68,z),-2.2,2.2)
		hinge(upper,fore,Vector3(0,4.19,z),-2.1,0.2)
		hinge(fore,hand,Vector3(0,4.66,z),-0.5,0.5)
		hands.append(hand)
		arms.append(upper)
		arms.append(fore)
		var lz: float = side*0.15
		var thigh := part(Vector3(0,2.35,lz),Vector3(0.27,0.62,0.27),pants,1.0)
		var shin := part(Vector3(0,1.76,lz),Vector3(0.23,0.58,0.23),pants,0.7)
		var foot := part(Vector3(0.09,1.38,lz),Vector3(0.42,0.23,0.27),Color("#f1f3f5"),0.3)
		hinge(hips,thigh,Vector3(0,2.64,lz),-1.6,1.2)
		hinge(thigh,shin,Vector3(0,2.05,lz),-0.15,2.1)
		hinge(shin,foot,Vector3(0,1.48,lz),-0.5,0.5)
		legs.append(thigh)
		legs.append(shin)
		feet.append(foot)
	attach(false)
	Engine.time_scale = 1.0
	var camera := Camera3D.new()
	add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 6.5
	camera.position = Vector3(0,3.1,14)
	camera.current = true
	follow = camera
	make_ui()
	counter.text = str(catches)
	status.text = "ПЕРЕХВАТЫ"

func attach(count: bool) -> void:
	for hand in hands:
		var p := Vector3(anchor.position.x,anchor.position.y,hand.position.z)
		grips.append(pin(anchor,hand,p))
	held = true
	if count:
		catches += 1
		var cfg := ConfigFile.new()
		cfg.set_value("score","catches",catches)
		cfg.save(SAVE)

func start_motion() -> void:
	if started:
		return
	started = true
	for b in bodies:
		b.freeze = false

func release() -> void:
	start_motion()
	if not held:
		grab_requested = true
		return
	for j in grips:
		j.queue_free()
	grips.clear()
	held = false
	cooldown = 0.35
	grab_requested = true
	

func _physics_process(delta: float) -> void:
	counter.text = str(catches)
	status.text = "ПЕРЕХВАТЫ"
	if not started:
		if Input.is_action_just_pressed("ui_accept"):
			release()
		return
	var desired := [0.0,0.0,0.0,0.0,0.0,0.0,0.0,0.0,0.0,0.0,0.0,0.0,0.0,0.0]
	if pose == "ARCH":
		desired[1] = -0.4
		for i in [5,11]:
			desired[i] = -0.8
	elif pose == "TUCK" or pose == "SQUAT":
		for i in [5,11]:
			desired[i] = 1.1
		for i in [6,12]:
			desired[i] = 1.8
	elif pose == "PIKE":
		for i in [5,11]:
			desired[i] = 1.2
	for i in range(motors.size()):
		var j := motors[i]
		var a := j.get_node(j.node_a) as RigidBody3D
		var b := j.get_node(j.node_b) as RigidBody3D
		var error := wrapf(float(desired[i]) - (b.rotation.z-a.rotation.z),-PI,PI)
		var relative_speed := b.angular_velocity.z - a.angular_velocity.z
		var torque := clampf(error*12.0-relative_speed*2.5,-8.0,8.0)
		b.apply_torque(Vector3(0,0,torque))
		a.apply_torque(Vector3(0,0,-torque))
	if held and pose == "ARCH":
		var offset := torso.position-anchor.position
		var tangent := Vector3(-offset.y,offset.x,0).normalized()
		torso.apply_central_force(tangent*22.0)
	if Input.is_action_just_pressed("ui_accept"):
		release()
	cooldown -= delta
	if not held and grab_requested and cooldown <= 0.0 and pose != "TUCK":
		for bar in bars:
			var near := true
			for hand in hands:
				if hand.position.distance_to(Vector3(bar.position.x,bar.position.y,hand.position.z)) > 0.65:
					near = false
			if near:
				anchor = bar
				attach(true)
				break
	if stick and not held and landing.is_empty():
		for foot in feet:
			if foot.position.y < 0.22:
				var j := PinJoint3D.new()
				add_child(j)
				j.position = foot.position
				j.node_a = j.get_path_to(foot)
				landing.append(j)
	follow.position.x = lerpf(follow.position.x,torso.position.x,1.0-exp(-5.0*delta))
	counter.text = str(catches)
	status.text = "ПЕРЕХВАТЫ"
	if torso.position.y < -3.0 or absf(torso.position.x)>35.0:
		get_tree().reload_current_scene()

func set_pose(value: String) -> void:
	if value != "":
		start_motion()
	pose = value

func pose_button(parent: Control, name_text: String) -> void:
	var b := button(parent,name_text)
	b.button_down.connect(func(): set_pose(name_text))
	b.button_up.connect(func():
		if pose == name_text:
			set_pose("")
	)

func make_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var root := Control.new()
	layer.add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	counter = Label.new()
	root.add_child(counter)
	counter.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	counter.offset_left = -100
	counter.offset_right = 100
	counter.offset_top = 8
	counter.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	counter.add_theme_font_size_override("font_size",48)
	counter.add_theme_color_override("font_color",Color("#20364b"))
	status = Label.new()
	root.add_child(status)
	status.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	status.offset_left = -100
	status.offset_right = 100
	status.offset_top = 66
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status.add_theme_color_override("font_color",Color("#20364b"))
	var left := VBoxContainer.new()
	root.add_child(left)
	left.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT)
	left.offset_left = 20
	left.offset_top = -156
	left.add_theme_constant_override("separation",12)
	var right := VBoxContainer.new()
	root.add_child(right)
	right.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
	right.offset_left = -152
	right.offset_right = -20
	right.offset_top = -156
	right.add_theme_constant_override("separation",12)
	pose_button(left,"ARCH")
	pose_button(left,"PIKE")
	pose_button(left,"LAYOUT")
	pose_button(right,"TUCK")
	pose_button(right,"SQUAT")
	button(right,"LET GO").pressed.connect(release)
	button(right,"STICK").pressed.connect(func():
		stick = not stick
		if not stick:
			for j in landing:
				j.queue_free()
			landing.clear()
	)
	var slow_button := button(root,"SLOW")
	slow_button.position = Vector2(12,12)
	slow_button.button_down.connect(func(): Engine.time_scale = 0.35)
	slow_button.button_up.connect(func(): Engine.time_scale = 1.0)
	var reset := button(root,"↻")
	reset.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	reset.offset_left = -142
	reset.offset_right = -10
	reset.offset_top = 10
	reset.offset_bottom = 68
	reset.pressed.connect(func(): get_tree().reload_current_scene())

func button(parent: Control, glyph: String) -> Button:
	var b := Button.new()
	b.text = str(RU.get(glyph,glyph))
	b.custom_minimum_size = Vector2(132,58)
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size",16)
	for state in ["normal","pressed","hover","focus"]:
		var style := StyleBoxFlat.new()
		style.bg_color = Color(0.12,0.18,0.24,0.72) if state != "pressed" else Color("#347cdd")
		style.set_corner_radius_all(18)
		b.add_theme_stylebox_override(state,style)
	parent.add_child(b)
	return b
