extends Node3D

const LENGTH := 1800.0
const MAX_KMH := 230.0
var speed := 0.0
var distance := 0.0
var lane := 0.0
var steer := 0.0
var race_time := 0.0
var started := false
var finished := false
var car: Node3D
var camera: Camera3D
var hud: CanvasLayer
var menu: Control
var lobby: Control
var speed_label: Label
var time_label: Label
var status_label: Label
var pads: Dictionary = {}
var touches: Dictionary = {}
var remote_cars: Dictionary = {}

func _ready() -> void:
    _build_world()
    _build_hud()
    car = _build_car(Color(0.55, 0.01, 0.02))
    add_child(car)
    camera = Camera3D.new()
    camera.fov = 68.0
    camera.far = 900.0
    add_child(camera)
    camera.current = true
    _place(car, 0.0, 0.0)
    camera.position = Vector3(0, 3.0, 7.5)
    camera.look_at(Vector3(0, 1.0, -6))
    NetworkManager.players_changed.connect(_sync_remote_cars)
    NetworkManager.race_started.connect(_on_net_start)

func _cx(s: float) -> float:
    var ramp := smoothstep(30.0, 200.0, s)
    return ramp * (28.0 * sin(s / 95.0) + 14.0 * sin(s / 53.0))

func _point(s: float, off: float, y: float) -> Vector3:
    var dir := Vector3(_cx(s + 1.0) - _cx(s - 1.0), 0, -2.0).normalized()
    var right := Vector3(-dir.z, 0, dir.x)
    return Vector3(_cx(s), y, -s) + right * off

func _mat(c: Color, metal: float = 0.0, rough: float = 0.85) -> StandardMaterial3D:
    var m := StandardMaterial3D.new()
    m.albedo_color = c
    m.metallic = metal
    m.roughness = rough
    return m

func _ribbon(a: float, b: float, ya: float, yb: float, c1: Color, c2: Color) -> void:
    var st := SurfaceTool.new()
    st.begin(Mesh.PRIMITIVE_TRIANGLES)
    var s := -60.0
    var n := 0
    while s < LENGTH + 250.0:
        var p := [_point(s, a, ya), _point(s + 4.0, a, ya), _point(s + 4.0, b, yb), _point(s, b, yb)]
        st.set_color(c1 if n % 2 == 0 else c2)
        for i in [0, 1, 2, 0, 2, 3]:
            st.add_vertex(p[i])
        s += 4.0
        n += 1
    st.generate_normals()
    var mi := MeshInstance3D.new()
    mi.mesh = st.commit()
    var m := _mat(Color.WHITE)
    m.vertex_color_use_as_albedo = true
    m.cull_mode = BaseMaterial3D.CULL_DISABLED
    mi.material_override = m
    add_child(mi)

func _scatter(mesh: Mesh, mat: Material, list: Array) -> void:
    var mm := MultiMesh.new()
    mm.transform_format = MultiMesh.TRANSFORM_3D
    mm.mesh = mesh
    mm.instance_count = list.size()
    for i in list.size():
        mm.set_instance_transform(i, list[i])
    var node := MultiMeshInstance3D.new()
    node.multimesh = mm
    node.material_override = mat
    add_child(node)

func _build_world() -> void:
    var env := Environment.new()
    var sky_mat := ProceduralSkyMaterial.new()
    sky_mat.sky_top_color = Color(0.12, 0.25, 0.5)
    sky_mat.sky_horizon_color = Color(0.95, 0.65, 0.45)
    sky_mat.ground_horizon_color = Color(0.6, 0.45, 0.38)
    env.background_mode = Environment.BG_SKY
    env.sky = Sky.new()
    env.sky.sky_material = sky_mat
    env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
    env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
    env.fog_enabled = true
    env.fog_light_color = Color(0.75, 0.55, 0.45)
    env.fog_density = 0.0028
    env.fog_sky_affect = 0.1
    var we := WorldEnvironment.new()
    we.environment = env
    add_child(we)
    var sun := DirectionalLight3D.new()
    sun.rotation_degrees = Vector3(-28, -40, 0)
    sun.light_color = Color(1.0, 0.86, 0.68)
    sun.light_energy = 1.4
    sun.shadow_enabled = true
    add_child(sun)

    var ground := MeshInstance3D.new()
    var plane := PlaneMesh.new()
    plane.size = Vector2(1200, 2600)
    ground.mesh = plane
    ground.position = Vector3(0, -0.1, -1000)
    ground.material_override = _mat(Color(0.09, 0.15, 0.06), 0.0, 1.0)
    add_child(ground)

    var asphalt := Color(0.045, 0.047, 0.052)
    var white := Color(0.85, 0.85, 0.85)
    _ribbon(-7.0, 7.0, 0.0, 0.0, asphalt, asphalt)
    for side in [-1.0, 1.0]:
        _ribbon(side * 6.6, side * 6.4, 0.015, 0.015, white, white)
        _ribbon(side * 7.0, side * 8.0, 0.02, 0.02, Color(0.6, 0.02, 0.02), white)
        _ribbon(side * 9.5, side * 9.5, 0.45, 0.85, Color(0.45, 0.47, 0.5), Color(0.38, 0.4, 0.43))
    _ribbon(-0.09, 0.09, 0.02, 0.02, white, asphalt)

    var trunks: Array = []
    var crowns: Array = []
    var rng := RandomNumberGenerator.new()
    rng.seed = 7
    for i in 520:
        var s := rng.randf_range(-20.0, LENGTH + 200.0)
        var side := 1.0 if i % 2 == 0 else -1.0
        var k := rng.randf_range(0.7, 1.5)
        var p := _point(s, side * rng.randf_range(13.0, 45.0), 0.0)
        var basis := Basis.IDENTITY.scaled(Vector3(k, k, k))
        trunks.append(Transform3D(basis, p + Vector3(0, 0.8 * k, 0)))
        crowns.append(Transform3D(basis, p + Vector3(0, 3.6 * k, 0)))
    var trunk := CylinderMesh.new()
    trunk.top_radius = 0.18
    trunk.bottom_radius = 0.28
    trunk.height = 1.6
    var crown := CylinderMesh.new()
    crown.top_radius = 0.0
    crown.bottom_radius = 1.5
    crown.height = 4.6
    crown.radial_segments = 9
    _scatter(trunk, _mat(Color(0.12, 0.07, 0.04)), trunks)
    _scatter(crown, _mat(Color(0.03, 0.11, 0.06), 0.0, 1.0), crowns)

    for s in [12.0, LENGTH]:
        var arch := Node3D.new()
        add_child(arch)
        arch.position = _point(s, 0.0, 0.0)
        _box(arch, Vector3(0, 5.6, 0), Vector3(17, 0.8, 0.5), _mat(Color(0.7, 0.02, 0.02), 0.3, 0.4))
        for x in [-8.3, 8.3]:
            _box(arch, Vector3(x, 2.8, 0), Vector3(0.4, 5.6, 0.4), _mat(Color(0.1, 0.1, 0.12), 0.7, 0.4))

func _box(parent: Node3D, pos: Vector3, size: Vector3, mat: Material) -> void:
    var mi := MeshInstance3D.new()
    var mesh := BoxMesh.new()
    mesh.size = size
    mi.mesh = mesh
    mi.position = pos
    mi.material_override = mat
    parent.add_child(mi)

# Cada seção: z, meia largura, altura de baixo, altura de cima, largura do topo
func _loft(parent: Node3D, sections: Array, mat: Material) -> void:
    var rings: Array = []
    for c in sections:
        var z: float = c[0]
        var w: float = c[1]
        var lo: float = c[2]
        var hi: float = c[3]
        var t: float = c[4]
        var mid := lerpf(lo, hi, 0.65)
        rings.append([Vector3(-w * 0.85, lo, z), Vector3(-w, mid, z), Vector3(-w * t, hi, z), Vector3(0, hi + 0.04, z), Vector3(w * t, hi, z), Vector3(w, mid, z), Vector3(w * 0.85, lo, z)])
    var st := SurfaceTool.new()
    st.begin(Mesh.PRIMITIVE_TRIANGLES)
    for r in rings.size() - 1:
        var a: Array = rings[r]
        var b: Array = rings[r + 1]
        for i in 7:
            var j := (i + 1) % 7
            for v in [b[i], a[i], a[j], b[i], a[j], b[j]]:
                st.add_vertex(v)
    st.set_smooth_group(0xFFFFFFFF)
    for i in range(1, 6):
        var f: Array = rings[0]
        var e: Array = rings[rings.size() - 1]
        for v in [f[0], f[i + 1], f[i], e[0], e[i], e[i + 1]]:
            st.add_vertex(v)
    st.generate_normals()
    var mi := MeshInstance3D.new()
    mi.mesh = st.commit()
    mi.material_override = mat
    parent.add_child(mi)

func _build_car(color: Color) -> Node3D:
    var root := Node3D.new()
    var paint := _mat(color, 0.65, 0.22)
    var black := _mat(Color(0.012, 0.012, 0.015), 0.2, 0.55)
    _loft(root, [[-2.3, 0.7, 0.35, 0.58, 0.7], [-1.9, 0.98, 0.3, 0.74, 0.75], [-1.0, 1.02, 0.3, 0.88, 0.7], [0.3, 0.96, 0.3, 0.92, 0.75], [1.4, 1.07, 0.32, 1.02, 0.72], [2.2, 0.95, 0.45, 0.95, 0.8]], paint)
    _loft(root, [[-0.85, 0.82, 0.85, 0.9, 0.7], [-0.1, 0.8, 0.85, 1.34, 0.62], [0.65, 0.76, 0.85, 1.34, 0.62], [1.6, 0.72, 0.9, 1.03, 0.7]], _mat(Color(0.02, 0.04, 0.07), 0.9, 0.08))
    _box(root, Vector3(0, 0.34, 0), Vector3(1.85, 0.18, 4.3), black)
    _box(root, Vector3(0, 1.2, 2.05), Vector3(1.9, 0.06, 0.38), black)
    for x in [-0.65, 0.65]:
        _box(root, Vector3(x, 1.08, 2.05), Vector3(0.06, 0.24, 0.2), black)
        var lamp := _mat(Color(1.0, 0.03, 0.02))
        lamp.emission_enabled = true
        lamp.emission = Color(1.0, 0.02, 0.01)
        _box(root, Vector3(x, 0.78, 2.22), Vector3(0.48, 0.09, 0.05), lamp)
        _box(root, Vector3(x * 0.85, 0.54, -2.31), Vector3(0.32, 0.08, 0.04), _mat(Color(0.95, 0.97, 1.0), 0.6, 0.1))
    for x in [-1.0, 1.0]:
        for z in [-1.45, 1.45]:
            for part in [[0.44, 0.36, black], [0.29, 0.39, _mat(Color(0.6, 0.62, 0.65), 1.0, 0.25)], [0.08, 0.42, black]]:
                var mesh := CylinderMesh.new()
                mesh.top_radius = part[0]
                mesh.bottom_radius = part[0]
                mesh.height = part[1]
                mesh.radial_segments = 24
                var w := MeshInstance3D.new()
                w.mesh = mesh
                w.position = Vector3(x, 0.44, z)
                w.rotation_degrees.z = 90
                w.material_override = part[2]
                root.add_child(w)
    return root

func _place(node: Node3D, s: float, off: float) -> void:
    node.position = _point(s, off, 0.02)
    node.rotation.y = -atan((_cx(s + 2.0) - _cx(s - 2.0)) / 4.0)

func _label(text_value: String, size: int, pos: Vector2) -> Label:
    var l := Label.new()
    l.text = text_value
    l.position = pos
    l.add_theme_font_size_override("font_size", size)
    l.add_theme_constant_override("outline_size", 6)
    l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
    hud.add_child(l)
    return l

func _pad(id: String, text_value: String, rect: Rect2) -> void:
    var p := Panel.new()
    p.position = rect.position
    p.size = rect.size
    p.mouse_filter = Control.MOUSE_FILTER_IGNORE
    var st := StyleBoxFlat.new()
    st.bg_color = Color(0.03, 0.04, 0.06, 0.5)
    st.border_color = Color(1, 1, 1, 0.6)
    st.set_border_width_all(3)
    st.set_corner_radius_all(90)
    p.add_theme_stylebox_override("panel", st)
    var l := Label.new()
    l.text = text_value
    l.add_theme_font_size_override("font_size", 30)
    l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    l.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    p.add_child(l)
    hud.add_child(p)
    pads[id] = p

func _button(text_value: String, box: Node, action: Callable) -> void:
    var b := Button.new()
    b.text = text_value
    b.custom_minimum_size = Vector2(420, 72)
    b.add_theme_font_size_override("font_size", 28)
    b.pressed.connect(action)
    box.add_child(b)

func _build_hud() -> void:
    hud = CanvasLayer.new()
    add_child(hud)
    var v := get_viewport().get_visible_rect().size
    speed_label = _label("0 KM/H", 46, Vector2(36, 20))
    time_label = _label("00:00.00", 28, Vector2(38, 82))
    status_label = _label("FRAGA RACING", 26, Vector2(v.x / 2.0 - 150, 24))
    _pad("left", "◀", Rect2(40, v.y - 210, 180, 170))
    _pad("right", "▶", Rect2(250, v.y - 210, 180, 170))
    _pad("brake", "FREIO", Rect2(v.x - 420, v.y - 190, 160, 150))
    _pad("gas", "ACELERA", Rect2(v.x - 230, v.y - 260, 190, 220))
    var box := VBoxContainer.new()
    box.position = v / 2.0 - Vector2(210, 90)
    box.add_theme_constant_override("separation", 16)
    hud.add_child(box)
    menu = box
    _button("CORRER", box, _start_race)
    _button("MULTIPLAYER", box, _open_multiplayer)

func _input(event: InputEvent) -> void:
    if event is InputEventScreenTouch:
        if event.pressed:
            touches[event.index] = event.position
        else:
            touches.erase(event.index)
    elif event is InputEventScreenDrag:
        touches[event.index] = event.position

func _held(id: String) -> bool:
    var p: Panel = pads[id]
    var area := p.get_global_rect().grow(14.0)
    var held := false
    for pos in touches.values():
        if area.has_point(pos):
            held = true
    p.modulate = Color(1.0, 0.45, 0.2) if held else Color.WHITE
    return held

func _start_race() -> void:
    started = true
    finished = false
    speed = 0.0
    distance = 0.0
    lane = 0.0
    race_time = 0.0
    menu.hide()

func _on_net_start(_msec: int) -> void:
    if lobby:
        lobby.hide()
    _start_race()

func _open_multiplayer() -> void:
    lobby = Control.new()
    lobby.set_script(load("res://scripts/multiplayer_lobby.gd"))
    hud.add_child(lobby)

func _process(delta: float) -> void:
    var left := _held("left") or Input.is_action_pressed("steer_left")
    var right := _held("right") or Input.is_action_pressed("steer_right")
    var gas := _held("gas") or Input.is_action_pressed("accelerate")
    var brake := _held("brake") or Input.is_action_pressed("brake")
    if started:
        var input := float(right) - float(left)
        steer = move_toward(steer, input, (3.5 if input != 0.0 else 6.0) * delta)
        if finished or brake:
            speed = move_toward(speed, 0.0, 120.0 * delta)
        elif gas:
            speed = move_toward(speed, MAX_KMH, 48.0 * delta)
        else:
            speed = move_toward(speed, 0.0, 30.0 * delta)
        var v := speed / 3.6
        var curve := (_cx(distance + 5.0) - 2.0 * _cx(distance) + _cx(distance - 5.0)) / 25.0
        lane += (steer * minf(v / 20.0, 1.0) * 9.0 - curve * v * v * 0.3) * delta
        if absf(lane) > 7.0:
            speed = move_toward(speed, 60.0, 90.0 * delta)
        lane = clampf(lane, -8.4, 8.4)
        distance = minf(distance + v * delta, LENGTH + 150.0)
        NetworkManager.submit_drive(float(gas), float(brake), steer)
        if not finished:
            race_time += delta
            if distance >= LENGTH:
                finished = true
                status_label.text = "CORRIDA CONCLUÍDA!"
                menu.show()
                (menu.get_child(0) as Button).text = "CORRER DE NOVO"
    _place(car, distance, lane)
    car.rotation.y -= steer * 0.12
    var target := _point(distance - 7.5, lane * 0.8, 3.0)
    camera.position = camera.position.lerp(target, 1.0 - exp(-14.0 * delta))
    camera.look_at(_point(distance + 8.0, lane * 0.6, 0.9))
    speed_label.text = "%d KM/H" % int(speed)
    time_label.text = "%02d:%05.2f" % [int(race_time / 60.0), fmod(race_time, 60.0)]

func _sync_remote_cars(roster: Dictionary) -> void:
    for id in roster.keys():
        if int(id) == multiplayer.get_unique_id():
            continue
        if not remote_cars.has(id):
            var remote := _build_car(Color(0.02, 0.12, 0.5))
            add_child(remote)
            remote_cars[id] = remote
        var data: Dictionary = roster[id]
        _place(remote_cars[id], float(data.get("distance", 0.0)), float(data.get("lane", 0.0)))
    for id in remote_cars.keys():
        if not roster.has(id):
            remote_cars[id].queue_free()
            remote_cars.erase(id)

func _notification(what: int) -> void:
    if what == NOTIFICATION_WM_CLOSE_REQUEST:
        NetworkManager.close_session()
