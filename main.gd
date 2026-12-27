extends Node3D

const BAR := Vector3(0, 4.8, 0)
const REACH := 1.65
var actor: Node3D
var camera: Camera3D
var counter: Label
var status: Label
var arm_nodes: Array[Node3D] = []
var leg_nodes: Array[Node3D] = []
var angle := -0.75
var spin := 1.4
var velocity := Vector3.ZERO
var held := true
var drive := 0.0
var catches := 0
var cooldown := 0.0
var wants_grab := true
var flight_time := 0.0

func piece(parent: Node3D, p: Vector3, size: Vector3, color: Color, rounded := false) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	if rounded:
		var sphere := SphereMesh.new()
		sphere.radius = 0.5
		sphere.height = 1.0
		m.mesh = sphere
		m.scale = size
	else:
		var box := BoxMesh.new()
		box.size = size
		m.mesh = box
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	m.material_override = mat
	parent.add_child(m)
	m.position = p
	return m

func pivot(parent: Node3D, p: Vector3) -> Node3D:
	var n := Node3D.new()
	parent.add_child(n)
	n.position = p
	return n

func _ready() -> void:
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
	piece(self, Vector3(0,-0.2,0), Vector3(40,0.4,10), Color("#8598a7"))
	for z in [-1.25,1.25]:
		piece(self, Vector3(0,2.4,z), Vector3(0.13,4.8,0.13), Color("#526779"))
	piece(self, BAR, Vector3(0.16,0.16,2.65), Color("#e0a344"))
	actor = pivot(self, BAR)
	var skin := Color("#e9b18b")
	var shirt := Color("#347cdd")
	var pants := Color("#263951")
	piece(actor, Vector3(0,-1.65,0), Vector3(0.58,0.9,0.58), shirt, true)
	piece(actor, Vector3(0,-0.99,0), Vector3(0.51,0.54,0.51), skin, true)
	piece(actor, Vector3(-0.02,-0.82,0), Vector3(0.52,0.25,0.52), pants, true)
	for side in [-1.0,1.0]:
		var arm := pivot(actor, Vector3(0,-1.32,side*0.25))
		piece(arm, Vector3(0,0.37,0), Vector3(0.21,0.78,0.21), skin, true)
		piece(arm, Vector3(0,1.0,0), Vector3(0.19,0.68,0.19), skin, true)
		piece(arm, Vector3(0,1.31,0), Vector3(0.22,0.23,0.22), skin, true)
		arm_nodes.append(arm)
		var leg := pivot(actor, Vector3(0,-2.04,side*0.15))
		piece(leg, Vector3(0,-0.43,0), Vector3(0.25,0.9,0.25), pants, true)
		piece(leg, Vector3(0.09,-0.9,0), Vector3(0.42,0.24,0.27), Color("#f1f3f5"), true)
		leg_nodes.append(leg)
	camera = Camera3D.new()
	add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 6.8
	camera.position = Vector3(0,3.3,14)
	camera.current = true
	make_ui()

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
	counter.offset_left = -160
	counter.offset_right = 160
	counter.offset_top = 12
	counter.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	counter.add_theme_font_size_override("font_size", 32)
	counter.add_theme_color_override("font_color", Color("#20364b"))
	status = Label.new()
	root.add_child(status)
	status.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	status.offset_left = -160
	status.offset_right = 160
	status.offset_top = 55
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status.add_theme_color_override("font_color", Color("#20364b"))
	var left := VBoxContainer.new()
	root.add_child(left)
	left.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT)
	left.offset_left = 18
	left.offset_top = -80
	var right := VBoxContainer.new()
	root.add_child(right)
	right.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
	right.offset_left = -146
	right.offset_right = -18
	right.offset_top = -80
	var back := make_button(left, "◀")
	back.button_down.connect(func(): drive = -1.0)
	back.button_up.connect(func(): drive = 0.0)
	var forward := make_button(left, "▶")
	forward.button_down.connect(func(): drive = 1.0)
	forward.button_up.connect(func(): drive = 0.0)
	make_button(right, "RELEASE").pressed.connect(release)
	make_button(right, "GRAB").pressed.connect(func(): wants_grab = true)
	make_button(right, "RESTART").pressed.connect(func(): get_tree().reload_current_scene())
	update_ui()

func make_button(parent: Control, title: String) -> Button:
	var b := Button.new()
	b.text = title
	b.custom_minimum_size = Vector2(128,70)
	b.add_theme_font_size_override("font_size", 20)
	b.focus_mode = Control.FOCUS_NONE
	parent.add_child(b)
	return b

func update_ui() -> void:
	counter.text = "CATCHES: %d" % catches
	status.text = "HOLDING" if held else ("READY TO GRAB" if wants_grab else "FLYING")

func release() -> void:
	if not held:
		return
	held = false
	wants_grab = false
	cooldown = 0.25
	flight_time = 0.0
	var center := actor.position + Vector3(0,-REACH,0).rotated(Vector3.BACK,angle)
	velocity = Vector3(cos(angle),sin(angle),0) * spin * REACH + Vector3(0,2.6,0)
	actor.position = center
	update_ui()

func _physics_process(delta: float) -> void:
	var input_drive := drive + Input.get_axis("ui_left","ui_right")
	if Input.is_action_just_pressed("ui_accept"):
		if held:
			release()
		else:
			wants_grab = true
	if held:
		spin += (-5.8*sin(angle) + input_drive*5.0)*delta
		spin = clampf(spin*pow(0.995,delta*60),-7.5,7.5)
		angle += spin*delta
		actor.position = BAR
	else:
		cooldown -= delta
		flight_time += delta
		if flight_time > 0.45:
			wants_grab = true
		velocity.y -= 9.8*delta
		velocity.x += input_drive*2.0*delta
		actor.position += velocity*delta
		spin += input_drive*2.5*delta
		angle += spin*delta
		var hands := actor.position + Vector3(0,REACH,0).rotated(Vector3.BACK,angle)
		if wants_grab and cooldown <= 0.0 and hands.distance_to(BAR) < 0.65:
			held = true
			catches += 1
			actor.position = BAR
			spin = clampf(spin,-7.5,7.5)
		elif actor.position.y < 0.7:
			actor.position.y = 0.7
			velocity = Vector3.ZERO
			spin = 0.0
			status.text = "LANDED — RESTART"
			return
	actor.rotation.z = angle
	for i in range(arm_nodes.size()):
		arm_nodes[i].position.y = -1.32 if held else -1.32 + REACH
		leg_nodes[i].position.y = -2.04 if held else -2.04 + REACH
		leg_nodes[i].rotation.z = sin(angle*1.5 + float(i)*0.3)*0.22
	update_ui()
