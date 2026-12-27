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
	for z in [-1.25,1.25]:
		fixed(Vector3(0,2.4,z),Vector3(0.13,4.8,0.13),Color("#526779"),false)
	anchor = fixed(BAR,Vector3(0.16,0.16,2.65),Color("#e0a344"),false)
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
	attach(false)
	torso.apply_central_impulse(Vector3(3.0,0,0))
	var camera := Camera3D.new()
	add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 6.5
	camera.position = Vector3(0,3.1,14)
	camera.current = true
	make_ui()

func attach(count: bool) -> void:
	for hand in hands:
		var p := Vector3(BAR.x,BAR.y,hand.position.z)
		grips.append(pin(anchor,hand,p))
	held = true
	if count:
		catches += 1
		var cfg := ConfigFile.new()
		cfg.set_value("score","catches",catches)
		cfg.save(SAVE)

func release() -> void:
	if not held:
		grab_requested = true
		return
	for j in grips:
		j.queue_free()
	grips.clear()
	held = false
	cooldown = 0.35
	grab_requested = true
	for b in bodies:
		b.apply_central_impulse(Vector3(0,1.6,0)*b.mass)

func _physics_process(delta: float) -> void:
	var d := drive + Input.get_axis("ui_left","ui_right")
	torso.apply_central_force(Vector3(d*25.0,0,0))
	torso.apply_torque(Vector3(0,0,-d*10.0))
	for leg in legs:
		leg.apply_torque(Vector3(0,0,-d*3.0 + (5.0 if tuck else 0.0)))
	if Input.is_action_just_pressed("ui_accept"):
		release()
	cooldown -= delta
	if not held and grab_requested and cooldown <= 0.0:
		var near := true
		for hand in hands:
			var target := Vector3(BAR.x,BAR.y,hand.position.z)
			if hand.position.distance_to(target) > 0.55:
				near = false
		if near:
			attach(true)
	counter.text = str(catches)
	status.text = "HOLDING" if held else "FLYING"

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
	left.offset_top = -95
	left.add_theme_constant_override("separation",12)
	var right := VBoxContainer.new()
	root.add_child(right)
	right.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
	right.offset_left = -112
	right.offset_right = -20
	right.offset_top = -95
	right.add_theme_constant_override("separation",12)
	var a := button(left,"↶")
	a.button_down.connect(func(): drive = -1.0)
	a.button_up.connect(func(): drive = 0.0)
	var b := button(left,"↷")
	b.button_down.connect(func(): drive = 1.0)
	b.button_up.connect(func(): drive = 0.0)
	button(right,"↥").pressed.connect(release)
	var t := button(right,"●")
	t.button_down.connect(func(): tuck = true)
	t.button_up.connect(func(): tuck = false)
	var reset := button(root,"↻")
	reset.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	reset.offset_left = -78
	reset.offset_right = -10
	reset.offset_top = 10
	reset.offset_bottom = 78
	reset.pressed.connect(func(): get_tree().reload_current_scene())

func button(parent: Control, glyph: String) -> Button:
	var b := Button.new()
	b.text = glyph
	b.custom_minimum_size = Vector2(92,92)
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size",40)
	for state in ["normal","pressed","hover","focus"]:
		var style := StyleBoxFlat.new()
		style.bg_color = Color("#34485e") if state != "pressed" else Color("#347cdd")
		style.set_corner_radius_all(46)
		b.add_theme_stylebox_override(state,style)
	parent.add_child(b)
	return b
