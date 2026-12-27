extends Node3D
var torso: RigidBody3D
var limbs: Array[RigidBody3D] = []
var camera: Camera3D
var drive := 0.0
var slow := false
func body_at(p: Vector3, s: Vector3, c: Color, fixed := false) -> PhysicsBody3D:
	var b: PhysicsBody3D
	if fixed:
		b = StaticBody3D.new()
	else:
		b = RigidBody3D.new()
	add_child(b)
	b.position = p
	var mesh = MeshInstance3D.new()
	var shape = BoxMesh.new()
	shape.size = s
	mesh.mesh = shape
	var mat = StandardMaterial3D.new()
	mat.albedo_color = c
	mesh.material_override = mat
	b.add_child(mesh)
	var col = CollisionShape3D.new()
	var box = BoxShape3D.new()
	box.size = s
	col.shape = box
	b.add_child(col)
	return b
func joint(a: PhysicsBody3D,b: PhysicsBody3D,p: Vector3):
	var j = PinJoint3D.new()
	add_child(j)
	j.position = p
	j.node_a = j.get_path_to(a)
	j.node_b = j.get_path_to(b)
func _ready():
	var env = WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("#a6c8e8")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color.WHITE
	env.environment.ambient_light_energy = 0.7
	add_child(env)
	var sun = DirectionalLight3D.new()
	add_child(sun)
	sun.rotation_degrees = Vector3(-55,-35,0)
	sun.shadow_enabled = true
	body_at(Vector3(0,-0.25,0),Vector3(24,0.5,12),Color("#39465b"),true)
	for x in [-2.0,2.0]:
		body_at(Vector3(x,2,0),Vector3(0.18,4,0.18),Color("#e6b454"),true)
	body_at(Vector3(0,4,0),Vector3(4.2,0.15,0.15),Color("#dce4ec"),true)
	torso = body_at(Vector3(0,2.5,0),Vector3(0.55,0.8,0.35),Color("#49a6ef")) as RigidBody3D
	var head = body_at(Vector3(0,3.15,0),Vector3(0.42,0.42,0.42),Color("#efc3a0"))
	joint(torso,head,Vector3(0,2.95,0))
	for side in [-1.0,1.0]:
		var arm = body_at(Vector3(side*0.48,2.75,0),Vector3(0.22,0.75,0.22),Color("#efc3a0")) as RigidBody3D
		joint(torso,arm,Vector3(side*0.28,2.85,0))
		limbs.append(arm)
		var leg = body_at(Vector3(side*0.16,1.8,0),Vector3(0.25,0.65,0.25),Color("#26364f")) as RigidBody3D
		joint(torso,leg,Vector3(side*0.16,2.1,0))
		limbs.append(leg)
	camera = Camera3D.new()
	add_child(camera)
	camera.position = Vector3(6,4,9)
	camera.look_at(torso.position)
	var layer = CanvasLayer.new()
	add_child(layer)
	var ui = VBoxContainer.new()
	layer.add_child(ui)
	ui.position = Vector2(16,16)
	var label = Label.new()
	label.text = "FlipMotion 3D | 0.1.0"
	ui.add_child(label)
	var row = HBoxContainer.new()
	ui.add_child(row)
	for pair in [["Left",-1.0],["Right",1.0]]:
		var btn = Button.new()
		btn.text = pair[0]
		btn.custom_minimum_size = Vector2(110,65)
		row.add_child(btn)
		var direction: float = pair[1]
		btn.button_down.connect(func(): drive = direction)
		btn.button_up.connect(func(): drive = 0.0)
	var jump = Button.new()
	jump.text = "Bounce"
	row.add_child(jump)
	jump.pressed.connect(func(): torso.apply_central_impulse(Vector3(0,4,0)))
	var time = Button.new()
	time.text = "Slow motion"
	ui.add_child(time)
	time.pressed.connect(func():
		slow = not slow
		Engine.time_scale = 0.35 if slow else 1.0
	)
	var reset = Button.new()
	reset.text = "Restart"
	ui.add_child(reset)
	reset.pressed.connect(func():
		Engine.time_scale = 1.0
		get_tree().reload_current_scene()
	)
func _physics_process(delta):
	var d = drive + Input.get_axis("ui_left","ui_right")
	torso.apply_central_force(Vector3(d*18,0,0))
	torso.apply_torque(Vector3(0,0,-d*8))
	camera.position = camera.position.lerp(torso.position + Vector3(6,3,9),minf(delta*3,1))
	camera.look_at(torso.position)
