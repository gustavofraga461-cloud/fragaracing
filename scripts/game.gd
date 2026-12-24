extends Node3D

const TRACK_LENGTH := 1800.0
const ROAD_WIDTH := 13.0
var speed := 0.0
var distance := 0.0
var steering := 0.0
var race_time := 0.0
var started := false
var finished := false
var touch_left := false
var touch_right := false
var touch_gas := false
var touch_brake := false
var car: Node3D
var scenery: Array[Node3D] = []
var camera: Camera3D
var hud: CanvasLayer
var speed_label: Label
var time_label: Label
var status_label: Label
var start_panel: PanelContainer
var gas_button: Button
var brake_button: Button
var left_button: Button
var right_button: Button

func _ready() -> void:
    _build_world()
    _build_hud()
    _show_start()
    NetworkManager.players_changed.connect(_sync_remote_cars)

func _build_world() -> void:
    var world_env := WorldEnvironment.new()
    var env := Environment.new()
    env.background_mode = Environment.BG_SKY
    env.sky = Sky.new()
    env.sky.sky_material = ProceduralSkyMaterial.new()
    env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    env.ambient_light_color = Color(0.55, 0.62, 0.72)
    env.ambient_light_energy = 0.65
    env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
    world_env.environment = env
    add_child(world_env)

    var sun := DirectionalLight3D.new()
    sun.rotation_degrees = Vector3(-48, -28, 0)
    sun.light_energy = 1.35
    sun.shadow_enabled = true
    add_child(sun)

    _make_box("Ground", Vector3(0, -0.35, -210), Vector3(180, 0.5, 520), Color(0.12, 0.25, 0.17))
    _make_box("Road", Vector3(0, -0.06, -210), Vector3(ROAD_WIDTH, 0.12, 430), Color(0.075, 0.085, 0.105))
    for x in [-ROAD_WIDTH / 2.0 - 0.35, ROAD_WIDTH / 2.0 + 0.35]:
        _make_box("Edge line", Vector3(x, 0.015, -210), Vector3(0.16, 0.035, 430), Color(0.95, 0.95, 0.88))
    for z in range(-410, 10, 12):
        scenery.append(_make_box("Lane dash", Vector3(0, 0.025, z), Vector3(0.18, 0.035, 5.5), Color(0.92, 0.82, 0.35)))
    # Simple roadside scenery and track markers.
    for i in range(34):
        var z := -i * 12.0 - 8.0
        for side in [-1.0, 1.0]:
            var px: float = side * (10.0 + float(i % 3) * 1.2)
            var trunk := _make_box("Tree trunk", Vector3(px, 1.0, z), Vector3(0.55, 2.0, 0.55), Color(0.22, 0.12, 0.07))
            var crown := _make_sphere("Tree crown", Vector3(px, 2.65, z), Vector3(2.3, 2.8, 2.3), Color(0.08, 0.32 + float(i % 3) * 0.04, 0.16))
            scenery.append(trunk)
            scenery.append(crown)
    # Start/finish gantry
    var start_gantry := _make_box("Start gantry", Vector3(0, 5.0, -15), Vector3(14.5, 0.45, 0.6), Color(0.95, 0.19, 0.08))
    var gantry_left := _make_box("Gantry left", Vector3(-6.8, 2.5, -15), Vector3(0.45, 5.0, 0.6), Color(0.16, 0.18, 0.23))
    var gantry_right := _make_box("Gantry right", Vector3(6.8, 2.5, -15), Vector3(0.45, 5.0, 0.6), Color(0.16, 0.18, 0.23))
    scenery.append_array([start_gantry, gantry_left, gantry_right])

    car = _build_car()
    add_child(car)
    car.position = Vector3(0, 0.15, 0)
    camera = Camera3D.new()
    camera.position = Vector3(0, 5.2, 10.5)
    camera.rotation_degrees = Vector3(-17, 0, 0)
    camera.current = true
    car.add_child(camera)

func _build_car() -> Node3D:
    var root := Node3D.new()
    root.name = "PlayerCar"
    var body := _make_box_child(root, "Body", Vector3(0, 0.8, 0), Vector3(2.0, 0.62, 3.8), Color(0.82, 0.045, 0.035))
    var cabin := _make_box_child(root, "Cabin", Vector3(0, 1.34, -0.25), Vector3(1.45, 0.58, 1.75), Color(0.055, 0.11, 0.16))
    var hood := _make_box_child(root, "Hood", Vector3(0, 1.08, -1.35), Vector3(1.78, 0.16, 0.95), Color(0.92, 0.08, 0.045))
    for x in [-1.03, 1.03]:
        for z in [-1.25, 1.25]:
            var wheel := _make_cylinder_child(root, "Wheel", Vector3(x, 0.48, z), 0.43, 0.28, Color(0.018, 0.02, 0.025))
            wheel.rotation_degrees.z = 90
    _make_box_child(root, "Rear wing", Vector3(0, 1.48, 1.55), Vector3(2.15, 0.12, 0.35), Color(0.06, 0.065, 0.075))
    return root

func _make_box(n: String, pos: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
    var m := MeshInstance3D.new()
    m.name = n
    var mesh := BoxMesh.new()
    mesh.size = size
    m.mesh = mesh
    m.position = pos
    m.material_override = _mat(color)
    add_child(m)
    return m

func _make_box_child(parent: Node3D, n: String, pos: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
    var m := MeshInstance3D.new()
    m.name = n
    var mesh := BoxMesh.new()
    mesh.size = size
    m.mesh = mesh
    m.position = pos
    m.material_override = _mat(color)
    parent.add_child(m)
    return m

func _make_cylinder_child(parent: Node3D, n: String, pos: Vector3, radius: float, height: float, color: Color) -> MeshInstance3D:
    var m := MeshInstance3D.new()
    m.name = n
    var mesh := CylinderMesh.new()
    mesh.top_radius = radius
    mesh.bottom_radius = radius
    mesh.height = height
    m.mesh = mesh
    m.position = pos
    m.material_override = _mat(color)
    parent.add_child(m)
    return m

func _make_sphere(n: String, pos: Vector3, scale_v: Vector3, color: Color) -> MeshInstance3D:
    var m := MeshInstance3D.new()
    var mesh := SphereMesh.new()
    mesh.radius = 0.8
    mesh.height = 1.6
    m.mesh = mesh
    m.position = pos
    m.scale = scale_v
    m.material_override = _mat(color)
    add_child(m)
    return m

func _mat(color: Color) -> StandardMaterial3D:
    var material := StandardMaterial3D.new()
    material.albedo_color = color
    material.roughness = 0.42
    return material

func _build_hud() -> void:
    hud = CanvasLayer.new()
    add_child(hud)
    var root := Control.new()
    root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    hud.add_child(root)

    var top := HBoxContainer.new()
    top.position = Vector2(24, 18)
    top.add_theme_constant_override("separation", 26)
    root.add_child(top)
    speed_label = _label("000 KM/H", 28)
    time_label = _label("00:00.00", 24)
    top.add_child(speed_label)
    top.add_child(time_label)

    status_label = _label("FRAGA RACING  •  CIRCUIT GP", 18)
    status_label.anchor_left = 0.5
    status_label.anchor_right = 0.5
    status_label.position = Vector2(-180, 20)
    status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    root.add_child(status_label)

    left_button = _button("◀", Vector2(28, -112), Vector2(86, 78), root, "left")
    right_button = _button("▶", Vector2(124, -112), Vector2(86, 78), root, "right")
    brake_button = _button("FREIO", Vector2(-202, -112), Vector2(88, 78), root, "brake")
    gas_button = _button("ACELERAR", Vector2(-104, -112), Vector2(104, 78), root, "gas")
    for b in [left_button, right_button]:
        b.set_anchor(SIDE_TOP, 1.0, true)
        b.set_anchor(SIDE_BOTTOM, 1.0, true)
    for b in [brake_button, gas_button]:
        b.set_anchor(SIDE_LEFT, 1.0, true)
        b.set_anchor(SIDE_RIGHT, 1.0, true)
        b.set_anchor(SIDE_TOP, 1.0, true)
        b.set_anchor(SIDE_BOTTOM, 1.0, true)

func _label(text_value: String, size: int) -> Label:
    var l := Label.new()
    l.text = text_value
    l.add_theme_font_size_override("font_size", size)
    l.add_theme_color_override("font_color", Color(0.95, 0.97, 1))
    l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
    l.add_theme_constant_override("shadow_offset_x", 2)
    l.add_theme_constant_override("shadow_offset_y", 2)
    return l

func _button(caption: String, pos: Vector2, size: Vector2, parent: Control, action: String) -> Button:
    var b := Button.new()
    b.text = caption
    b.position = pos
    b.size = size
    b.add_theme_font_size_override("font_size", 20)
    b.add_theme_color_override("font_color", Color.WHITE)
    var style := StyleBoxFlat.new()
    style.bg_color = Color(0.8, 0.08, 0.045, 0.88)
    style.corner_radius_top_left = 14
    style.corner_radius_top_right = 14
    style.corner_radius_bottom_left = 14
    style.corner_radius_bottom_right = 14
    b.add_theme_stylebox_override("normal", style)
    var pressed_style := style.duplicate()
    pressed_style.bg_color = Color(1.0, 0.35, 0.08, 0.95)
    b.add_theme_stylebox_override("pressed", pressed_style)
    b.button_down.connect(func(): _set_action(action, true))
    b.button_up.connect(func(): _set_action(action, false))
    parent.add_child(b)
    return b

func _set_action(action: String, value: bool) -> void:
    match action:
        "left": touch_left = value
        "right": touch_right = value
        "gas": touch_gas = value
        "brake": touch_brake = value

func _show_start() -> void:
    start_panel = PanelContainer.new()
    start_panel.position = (get_viewport().get_visible_rect().size - Vector2(470, 290)) / 2.0
    start_panel.size = Vector2(470, 290)
    var style := StyleBoxFlat.new()
    style.bg_color = Color(0.025, 0.04, 0.065, 0.96)
    style.border_color = Color(0.95, 0.16, 0.055)
    style.set_border_width_all(3)
    style.corner_radius_top_left = 22
    style.corner_radius_top_right = 22
    style.corner_radius_bottom_left = 22
    style.corner_radius_bottom_right = 22
    start_panel.add_theme_stylebox_override("panel", style)
    hud.add_child(start_panel)
    var v := VBoxContainer.new()
    v.alignment = BoxContainer.ALIGNMENT_CENTER
    v.add_theme_constant_override("separation", 14)
    start_panel.add_child(v)
    var logo := Label.new()
    logo.text = "FRAGA RACING"
    logo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    logo.add_theme_font_size_override("font_size", 38)
    logo.add_theme_color_override("font_color", Color(1, 0.18, 0.06))
    v.add_child(logo)
    var sub := Label.new()
    sub.text = "ACELERE. DOMINE. VENÇA."
    sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    sub.add_theme_font_size_override("font_size", 15)
    sub.add_theme_color_override("font_color", Color(0.75, 0.82, 0.92))
    v.add_child(sub)
    var play := Button.new()
    play.text = "INICIAR CORRIDA"
    play.custom_minimum_size = Vector2(0, 58)
    play.add_theme_font_size_override("font_size", 22)
    play.pressed.connect(_start_race)
    v.add_child(play)
    var help := Label.new()
    help.text = "WASD / setas ou botões na tela"
    help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    help.add_theme_color_override("font_color", Color(0.65, 0.7, 0.78))
    v.add_child(help)
    var online := Button.new()
    online.text = "MULTIPLAYER"
    online.custom_minimum_size = Vector2(0, 48)
    online.pressed.connect(_open_multiplayer)
    v.add_child(online)

func _start_race() -> void:
    started = true
    finished = false
    race_time = 0
    distance = 0
    speed = 0
    start_panel.queue_free()

func _process(delta: float) -> void:
    if not started or finished:
        return
    race_time += delta
    var steer_input := Input.get_action_strength("steer_right") - Input.get_action_strength("steer_left")
    if touch_right: steer_input += 1.0
    if touch_left: steer_input -= 1.0
    steer_input = clampf(steer_input, -1.0, 1.0)
    var accelerating := Input.is_action_pressed("accelerate") or touch_gas
    var braking := Input.is_action_pressed("brake") or touch_brake
    var throttle := 1.0 if accelerating else 0.0
    var brake_value := 1.0 if braking else 0.0
    NetworkManager.submit_drive(throttle, brake_value, steer_input)
    if accelerating:
        speed = move_toward(speed, 220.0, 62.0 * delta)
    elif braking:
        speed = move_toward(speed, 0.0, 150.0 * delta)
    else:
        speed = move_toward(speed, 65.0, 14.0 * delta)
    if braking and speed > 95:
        speed = move_toward(speed, 55.0, 95.0 * delta)
    steering = move_toward(steering, steer_input, 3.8 * delta)
    car.position.x = clampf(car.position.x + steering * (speed / 220.0) * 8.0 * delta, -4.7, 4.7)
    car.rotation.y = -steering * 0.18
    distance += speed / 3.6 * delta
    # Move the scenery/road relative to the car to simulate forward travel.
    for node in scenery:
            node.position.z += speed / 3.6 * delta
            if node.position.z > 12:
                node.position.z -= 420
    if distance >= TRACK_LENGTH:
        finished = true
        status_label.text = "CORRIDA CONCLUÍDA!"
    speed_label.text = "%03d KM/H" % int(speed)
    time_label.text = "%02d:%05.2f" % [int(race_time / 60), fmod(race_time, 60.0)]


func _open_multiplayer() -> void:
    var lobby_script = load("res://scripts/multiplayer_lobby.gd")
    var lobby := Control.new()
    lobby.set_script(lobby_script)
    hud.add_child(lobby)

func _notification(what: int) -> void:
    if what == NOTIFICATION_WM_CLOSE_REQUEST:
        NetworkManager.close_session()


var remote_cars: Dictionary = {}

func _sync_remote_cars(roster: Dictionary) -> void:
    for id in roster.keys():
        if int(id) == multiplayer.get_unique_id():
            continue
        if not remote_cars.has(id):
            var remote := _build_car()
            remote.name = "RemoteCar_%s" % str(id)
            add_child(remote)
            remote_cars[id] = remote
        var data: Dictionary = roster[id]
        var gap := float(data.get("distance", 0.0)) - distance
        var remote_node: Node3D = remote_cars[id]
        remote_node.position = Vector3(float(data.get("lane", 0.0)), 0.15, clampf(-gap * 0.8, -70.0, 25.0))
        remote_node.visible = absf(gap) < 100.0
    for id in remote_cars.keys():
        if not roster.has(id):
            remote_cars[id].queue_free()
            remote_cars.erase(id)
