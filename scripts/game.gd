extends Node3D

var track := Curve3D.new()
var LAP := 1000.0
var total_laps := 3
var heading := 0.0
var spin := 0.0
var hit_wait := 0.0
var wheels: Array = []
var laps_label: Label
var garage: Control
var car_label: Label
var lap_shown := 1
var banner: Label
var overlay: Control
const COLORS := [Color(0, 0, 0), Color(0.8, 0.02, 0.02), Color(0.02, 0.15, 0.8), Color(1.0, 0.65, 0.0), Color(0.02, 0.5, 0.12), Color(1.0, 0.22, 0.0), Color(0.35, 0.02, 0.6), Color(0.85, 0.87, 0.9)]
const PAINT := """
shader_type spatial;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap;
uniform vec3 tint : source_color;
uniform float ref_value;
void fragment() {
    vec3 c = texture(albedo_tex, UV).rgb;
    float mx = max(c.r, max(c.g, c.b));
    float sat = (mx - min(c.r, min(c.g, c.b))) / max(mx, 0.0001);
    ALBEDO = mix(c, tint * min(mx / ref_value, 1.2), smoothstep(0.35, 0.6, sat));
    METALLIC = 0.35;
    ROUGHNESS = 0.3;
}
"""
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
var car_cache: Dictionary = {}
var graphics_high := true
var world_environment: WorldEnvironment
var sun_light: DirectionalLight3D
var graphics_button: Button

func _ready() -> void:
    _build_track()
    _build_world()
    var video_cfg := ConfigFile.new()
    if video_cfg.load("user://settings.cfg") == OK:
        graphics_high = bool(video_cfg.get_value("video", "high", true))
    _apply_graphics_state()
    _build_hud()
    _apply_graphics_state()
    var cfg := ConfigFile.new()
    if cfg.load("user://garage.cfg") == OK:
        NetworkManager.car_id = clampi(int(cfg.get_value("g", "car", 0)), 0, NetworkManager.CARS.size() - 1)
        NetworkManager.color_id = clampi(int(cfg.get_value("g", "color", 0)), 0, COLORS.size() - 1)
    car = _build_car(NetworkManager.car_id, NetworkManager.color_id)
    add_child(car)
    car_cache[NetworkManager.car_id] = car
    call_deferred("_warm_car_cache")
    camera = Camera3D.new()
    camera.fov = 68.0
    camera.far = 900.0
    add_child(camera)
    camera.current = true
    _setup_wheels()
    _place(car, 0.0, 0.0)
    NetworkManager.track_len = LAP
    _show_menu()
    NetworkManager.players_changed.connect(_sync_remote_cars)
    NetworkManager.race_started.connect(_on_net_start)

func _build_track() -> void:
    for i in 181:
        var a := TAU * float(i % 180) / 180.0
        var r := 230.0 * (1.0 + 0.2 * sin(2.0 * a) + 0.11 * cos(3.0 * a))
        track.add_point(Vector3(cos(a) * r, 0, sin(a) * r))
    LAP = track.get_baked_length()

func _at(s: float) -> Vector3:
    return track.sample_baked(fposmod(s, LAP))

func _dir(s: float) -> Vector3:
    return (_at(s + 3.0) - _at(s - 3.0)).normalized()

func _yaw(s: float) -> float:
    var d := _dir(s)
    return atan2(-d.x, -d.z)

func _point(s: float, off: float, y: float) -> Vector3:
    var d := _dir(s)
    return _at(s) + Vector3(-d.z, 0, d.x) * off + Vector3(0, y, 0)

func _mat(c: Color, metal: float = 0.0, rough: float = 0.85) -> StandardMaterial3D:
    var m := StandardMaterial3D.new()
    m.albedo_color = c
    m.metallic = metal
    m.roughness = rough
    return m

func _ribbon(a: float, b: float, ya: float, yb: float, c1: Color, c2: Color) -> void:
    var st := SurfaceTool.new()
    st.begin(Mesh.PRIMITIVE_TRIANGLES)
    var s := 0.0
    var n := 0
    while s < LAP:
        var e := minf(s + 4.0, LAP)
        var p := [_point(s, a, ya), _point(e, a, ya), _point(e, b, yb), _point(s, b, yb)]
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
    world_environment = WorldEnvironment.new()
    world_environment.environment = env
    add_child(world_environment)
    sun_light = DirectionalLight3D.new()
    sun_light.rotation_degrees = Vector3(-28, -40, 0)
    sun_light.light_color = Color(1.0, 0.86, 0.68)
    sun_light.light_energy = 1.4
    sun_light.shadow_enabled = true
    add_child(sun_light)

    var ground := MeshInstance3D.new()
    var plane := PlaneMesh.new()
    plane.size = Vector2(1400, 1400)
    ground.mesh = plane
    ground.position = Vector3(0, -0.1, 0)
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
        var s := rng.randf_range(0.0, LAP)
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

    var dark := _mat(Color(0.02, 0.02, 0.02))
    var light := _mat(Color(0.95, 0.95, 0.95))
    var line := Node3D.new()
    add_child(line)
    line.position = _point(0.0, 0.0, 0.035)
    line.rotation.y = _yaw(0.0)
    for x in 14:
        for z in 3:
            _box(line, Vector3(x - 6.5, 0, z - 1.0), Vector3(1, 0.02, 1), dark if (x + z) % 2 == 0 else light)
    for s in [0.0]:
        var arch := Node3D.new()
        add_child(arch)
        arch.position = _point(s, 0.0, 0.0)
        arch.rotation.y = _yaw(s)
        _box(arch, Vector3(0, 5.6, 0), Vector3(17, 0.8, 0.5), _mat(Color(0.7, 0.02, 0.02), 0.3, 0.4))
        var sign_text := Label3D.new()
        sign_text.text = "🏁 CHEGADA 🏁"
        sign_text.font_size = 160
        sign_text.pixel_size = 0.008
        sign_text.position = Vector3(0, 4.5, 0.4)
        arch.add_child(sign_text)
        for i in 34:
            _box(arch, Vector3(i * 0.5 - 8.25, 6.2, 0), Vector3(0.5, 0.4, 0.3), dark if i % 2 == 0 else light)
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

# Modelos: Generic passenger car pack, de Comrade1280 (CC BY 4.0)
func _build_car(id: int, color: int) -> Node3D:
    var info: Array = NetworkManager.CARS[id]
    var root := Node3D.new()
    var model: Node3D = (load("res://assets/cars/%s.glb" % info[0]) as PackedScene).instantiate()
    root.add_child(model)
    if color > 0:
        var shader := Shader.new()
        shader.code = PAINT
        for node in model.find_children("*", "MeshInstance3D", true, false):
            var mi := node as MeshInstance3D
            for i in mi.mesh.get_surface_count():
                var old := mi.mesh.surface_get_material(i) as BaseMaterial3D
                if old and old.resource_name.begins_with("Body"):
                    var paint := ShaderMaterial.new()
                    paint.shader = shader
                    paint.set_shader_parameter("albedo_tex", old.albedo_texture)
                    paint.set_shader_parameter("tint", COLORS[color])
                    paint.set_shader_parameter("ref_value", info[2])
                    mi.set_surface_override_material(i, paint)
    return root

func _place(node: Node3D, s: float, off: float) -> void:
    node.position = _point(s, off, 0.02)
    node.rotation.y = _yaw(s)

func _setup_wheels() -> void:
    wheels.clear()
    var list := car.find_children("Wheel*", "Node3D", true, false)
    var mid := 0.0
    for w in list:
        mid += (w as Node3D).position.z / list.size()
    for w in list:
        var n := w as Node3D
        wheels.append([n, n.basis, n.position.z < mid])

func _turn_wheels(v: float, delta: float) -> void:
    spin = fposmod(spin + v / 0.34 * delta, TAU)
    for w in wheels:
        var n: Node3D = w[0]
        var base: Basis = w[1]
        var angle := -steer * 0.45 if w[2] else 0.0
        n.basis = Basis(Vector3.UP, angle) * Basis(Vector3.RIGHT, -spin) * base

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

func _button(text_value: String, box: Node, action: Callable, width: int) -> void:
    var b := Button.new()
    b.text = text_value
    b.custom_minimum_size = Vector2(width, 72)
    b.add_theme_font_size_override("font_size", 30)
    for state in ["normal", "hover", "pressed"]:
        var st := StyleBoxFlat.new()
        st.bg_color = Color(1.0, 0.3, 0.08) if state == "pressed" else Color(0.75, 0.05, 0.03)
        st.set_corner_radius_all(14)
        b.add_theme_stylebox_override(state, st)
    b.pressed.connect(action)
    box.add_child(b)

func _build_hud() -> void:
    hud = CanvasLayer.new()
    add_child(hud)
    var v := get_viewport().get_visible_rect().size
    speed_label = _label("0 KM/H", 46, Vector2(36, 20))
    time_label = _label("00:00.00", 28, Vector2(38, 82))
    status_label = _label("FRAGA RACING", 26, Vector2(v.x / 2.0 - 150, 24))
    laps_label = _label("", 30, Vector2(v.x - 260, 24))
    _pad("left", "◀", Rect2(40, v.y - 210, 180, 170))
    _pad("right", "▶", Rect2(250, v.y - 210, 180, 170))
    _pad("brake", "FREIO", Rect2(v.x - 420, v.y - 190, 160, 150))
    _pad("gas", "ACELERA", Rect2(v.x - 230, v.y - 260, 190, 220))
    menu = Control.new()
    menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    hud.add_child(menu)
    var shade := ColorRect.new()
    shade.color = Color(0.015, 0.02, 0.035, 0.82)
    shade.size = Vector2(v.x * 0.46, v.y)
    menu.add_child(shade)
    var stripe := ColorRect.new()
    stripe.color = Color(0.9, 0.06, 0.03)
    stripe.position = Vector2(v.x * 0.46, 0)
    stripe.size = Vector2(8, v.y)
    menu.add_child(stripe)
    var box := VBoxContainer.new()
    box.position = Vector2(70, 20)
    box.add_theme_constant_override("separation", 10)
    menu.add_child(box)
    var logo := TextureRect.new()
    logo.texture = load("res://assets/branding/fr_logo.png")
    logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
    logo.custom_minimum_size = Vector2(230, 150)
    logo.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
    box.add_child(logo)
    graphics_button = Button.new()
    graphics_button.text = "GRÁFICOS: ALTO"
    graphics_button.position = Vector2(v.x - 280.0, 22.0)
    graphics_button.custom_minimum_size = Vector2(250, 54)
    graphics_button.add_theme_font_size_override("font_size", 20)
    graphics_button.pressed.connect(_toggle_graphics)
    menu.add_child(graphics_button)
    _title("ACELERE. DOMINE. VENÇA.", 22, Color(0.7, 0.76, 0.86), box)
    var row := HBoxContainer.new()
    row.add_theme_constant_override("separation", 18)
    box.add_child(row)
    _button("−", row, _change_laps.bind(-1), 80)
    var count := _title("3 VOLTAS", 30, Color.WHITE, row)
    count.name = "Count"
    count.custom_minimum_size.x = 224
    count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    _button("+", row, _change_laps.bind(1), 80)
    _button("CORRER", box, _solo, 420)
    _button("MULTIPLAYER", box, _open_multiplayer, 420)
    _button("GARAGEM", box, _open_garage, 420)
    _title("Carros: Comrade1280 (CC BY 4.0)", 16, Color(0.6, 0.65, 0.72), box)

func _title(text_value: String, size: int, color: Color, box: Node) -> Label:
    var l := Label.new()
    l.text = text_value
    l.add_theme_font_size_override("font_size", size)
    l.add_theme_color_override("font_color", color)
    var font := FontVariation.new()
    font.base_font = ThemeDB.fallback_font
    font.variation_embolden = 0.9
    font.variation_transform = Transform2D(Vector2(1, 0), Vector2(-0.18, 1), Vector2.ZERO)
    l.add_theme_font_override("font", font)
    box.add_child(l)
    return l

func _change_laps(step: int) -> void:
    total_laps = clampi(total_laps + step, 1, 20)
    (menu.find_child("Count", true, false) as Label).text = "%d VOLTA%s" % [total_laps, "S" if total_laps > 1 else ""]

func _show_menu() -> void:
    menu.show()
    for p in pads.values():
        p.hide()

func _solo() -> void:
    NetworkManager.close_session()
    _start_race()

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
    heading = 0.0
    steer = 0.0
    race_time = 0.0
    lap_shown = 1
    var ids: Array = NetworkManager.players.keys()
    ids.sort()
    var slot := maxi(ids.find(multiplayer.get_unique_id()), 0) if ids.size() > 1 else 0
    lane = -3.0 if slot % 2 == 0 else 3.0
    distance = -6.0 - 7.0 * floorf(slot / 2.0)
    status_label.text = "FRAGA RACING"
    if is_instance_valid(overlay):
        overlay.queue_free()
    menu.hide()
    for p in pads.values():
        p.show()
    _announce_lap("%d VOLTA%s  •  VAI!" % [total_laps, "S" if total_laps > 1 else ""], Color.WHITE)

func _announce_lap(text_value: String, color: Color) -> void:
    if is_instance_valid(banner):
        banner.queue_free()
    var v := get_viewport().get_visible_rect().size
    banner = _label(text_value, 72, Vector2(0, v.y * 0.2))
    banner.size = Vector2(v.x, 110)
    banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    banner.add_theme_color_override("font_color", color)
    banner.pivot_offset = banner.size / 2.0
    banner.scale = Vector2(2.2, 2.2)
    banner.modulate.a = 0.0
    var t := banner.create_tween()
    t.tween_property(banner, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
    t.parallel().tween_property(banner, "modulate:a", 1.0, 0.2)
    t.tween_interval(1.4)
    t.tween_property(banner, "modulate:a", 0.0, 0.4)
    t.tween_callback(banner.queue_free)

func _finish() -> void:
    finished = true
    var total := race_time
    await get_tree().create_timer(0.6).timeout
    if not finished:
        return
    var me: Dictionary = NetworkManager.players.get(multiplayer.get_unique_id(), {}) if NetworkManager.players.size() > 1 else {}
    var place := int(me.get("position", 1))
    var v := get_viewport().get_visible_rect().size
    overlay = Control.new()
    overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    hud.add_child(overlay)
    var shade := ColorRect.new()
    shade.color = Color(0, 0, 0, 0.6)
    shade.size = v
    overlay.add_child(shade)
    var confetti := CPUParticles2D.new()
    confetti.position = Vector2(v.x / 2.0, -20)
    confetti.amount = 220
    confetti.lifetime = 4.0
    confetti.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
    confetti.emission_rect_extents = Vector2(v.x / 2.0, 4)
    confetti.direction = Vector2(0, 1)
    confetti.initial_velocity_min = 80.0
    confetti.initial_velocity_max = 220.0
    confetti.gravity = Vector2(0, 120)
    confetti.angle_max = 360.0
    confetti.scale_amount_min = 6.0
    confetti.scale_amount_max = 14.0
    confetti.hue_variation_min = -1.0
    confetti.hue_variation_max = 1.0
    confetti.color = Color(1, 0.3, 0.2)
    overlay.add_child(confetti)
    var box := VBoxContainer.new()
    box.position = Vector2(v.x / 2.0 - 300, v.y * 0.18)
    box.custom_minimum_size.x = 600
    box.add_theme_constant_override("separation", 20)
    overlay.add_child(box)
    var lines := ["🏁 CHEGADA 🏁", "VITÓRIA!" if place == 1 else "%dº LUGAR" % place, "TEMPO  %02d:%05.2f" % [int(total / 60.0), fmod(total, 60.0)]]
    var sizes := [44, 110, 36]
    for i in 3:
        var l := _title(lines[i], sizes[i], Color(1.0, 0.82, 0.15) if i == 1 else Color.WHITE, box)
        l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    _button("CONTINUAR", box, _after_race, 600)
    box.modulate.a = 0.0
    overlay.create_tween().tween_property(box, "modulate:a", 1.0, 0.6)

func _after_race() -> void:
    overlay.queue_free()
    started = false
    finished = false
    speed = 0.0
    if is_instance_valid(lobby):
        lobby.show()
        for p in pads.values():
            p.hide()
    else:
        _show_menu()

func _open_garage() -> void:
    menu.hide()
    var v := get_viewport().get_visible_rect().size
    garage = Control.new()
    garage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    hud.add_child(garage)

    var shade := ColorRect.new()
    shade.color = Color(0.008, 0.014, 0.028, 0.82)
    shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    garage.add_child(shade)

    var panel := PanelContainer.new()
    panel.position = Vector2(24, 20)
    panel.size = Vector2(minf(500.0, v.x * 0.43), v.y - 40.0)
    var panel_style := StyleBoxFlat.new()
    panel_style.bg_color = Color(0.025, 0.035, 0.06, 0.96)
    panel_style.border_color = Color(0.82, 0.04, 0.035, 0.95)
    panel_style.set_border_width_all(2)
    panel_style.set_corner_radius_all(20)
    panel.add_theme_stylebox_override("panel", panel_style)
    garage.add_child(panel)

    var box := VBoxContainer.new()
    box.add_theme_constant_override("separation", 12)
    box.add_theme_constant_override("margin_left", 22)
    box.add_theme_constant_override("margin_right", 22)
    box.add_theme_constant_override("margin_top", 16)
    box.add_theme_constant_override("margin_bottom", 16)
    panel.add_child(box)

    var header := HBoxContainer.new()
    header.alignment = BoxContainer.ALIGNMENT_CENTER
    box.add_child(header)
    var garage_logo := TextureRect.new()
    garage_logo.texture = load("res://assets/branding/fr_logo.png")
    garage_logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    garage_logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
    garage_logo.custom_minimum_size = Vector2(110, 64)
    header.add_child(garage_logo)
    var heading := _title("GARAGEM", 34, Color.WHITE, header)
    heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL

    _title("ESCOLHA SEU PRÓXIMO CARRO", 17, Color(0.62, 0.7, 0.82), box)

    var car_card := PanelContainer.new()
    var card_style := StyleBoxFlat.new()
    card_style.bg_color = Color(0.07, 0.09, 0.14, 0.95)
    card_style.border_color = Color(0.22, 0.27, 0.36)
    card_style.set_border_width_all(1)
    card_style.set_corner_radius_all(14)
    car_card.add_theme_stylebox_override("panel", card_style)
    box.add_child(car_card)

    var car_row := HBoxContainer.new()
    car_row.alignment = BoxContainer.ALIGNMENT_CENTER
    car_card.add_child(car_row)
    _button("‹", car_row, _pick.bind(-1, -1), 62)
    car_label = _title("", 27, Color.WHITE, car_row)
    car_label.custom_minimum_size.x = 190
    car_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    _button("›", car_row, _pick.bind(1, -1), 62)

    _title("PERSONALIZAÇÃO • PINTURA", 17, Color(0.8, 0.84, 0.92), box)
    var grid := GridContainer.new()
    grid.columns = 4
    grid.add_theme_constant_override("h_separation", 12)
    grid.add_theme_constant_override("v_separation", 12)
    box.add_child(grid)
    for i in COLORS.size():
        var b := Button.new()
        b.custom_minimum_size = Vector2(68, 54)
        b.tooltip_text = "Pintura original" if i == 0 else "Selecionar pintura %d" % i
        var st := StyleBoxFlat.new()
        st.bg_color = Color(0.2, 0.22, 0.28) if i == 0 else COLORS[i]
        st.set_corner_radius_all(12)
        st.set_border_width_all(2)
        st.border_color = Color(0.95, 0.97, 1.0, 0.85)
        for state in ["normal", "hover", "pressed"]:
            b.add_theme_stylebox_override(state, st)
        if i == 0:
            b.text = "OEM"
            b.add_theme_font_size_override("font_size", 14)
        b.pressed.connect(_pick.bind(0, i))
        grid.add_child(b)

    var spacer := Control.new()
    spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
    box.add_child(spacer)
    _button("CONFIRMAR CARRO", box, _close_garage, 420)

    var hint := _title("A prévia do veículo aparece ao lado", 14, Color(0.48, 0.55, 0.68), box)
    hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    _pick(0, -1)

func _pick(step: int, color: int) -> void:
    NetworkManager.car_id = posmod(NetworkManager.car_id + step, NetworkManager.CARS.size())
    if color >= 0:
        NetworkManager.color_id = color
    if is_instance_valid(car_label):
        car_label.text = NetworkManager.CARS[NetworkManager.car_id][1].to_upper()
    if is_instance_valid(car):
        car.hide()
    var selected_id := NetworkManager.car_id
    if not car_cache.has(selected_id):
        var created := _build_car(selected_id, NetworkManager.color_id)
        add_child(created)
        car_cache[selected_id] = created
    car = car_cache[selected_id]
    _repaint_car(car, selected_id, NetworkManager.color_id)
    car.show()
    _setup_wheels()
    _place(car, distance, lane)

func _warm_car_cache() -> void:
    for id in NetworkManager.CARS.size():
        if car_cache.has(id):
            continue
        var preview := _build_car(id, NetworkManager.color_id)
        add_child(preview)
        preview.hide()
        car_cache[id] = preview
        await get_tree().process_frame

func _repaint_car(root: Node3D, id: int, color: int) -> void:
    var info: Array = NetworkManager.CARS[id]
    var shader := Shader.new()
    shader.code = PAINT
    var model_nodes := root.find_children("*", "MeshInstance3D", true, false)
    for node in model_nodes:
        var mi := node as MeshInstance3D
        for surface in mi.mesh.get_surface_count():
            var original := mi.mesh.surface_get_material(surface) as BaseMaterial3D
            if original and original.resource_name.begins_with("Body"):
                if color == 0:
                    mi.set_surface_override_material(surface, null)
                else:
                    var paint := ShaderMaterial.new()
                    paint.shader = shader
                    paint.set_shader_parameter("albedo_tex", original.albedo_texture)
                    paint.set_shader_parameter("tint", COLORS[color])
                    paint.set_shader_parameter("ref_value", info[2])
                    mi.set_surface_override_material(surface, paint)

func _apply_graphics_state() -> void:
    if is_instance_valid(world_environment) and world_environment.environment:
        world_environment.environment.fog_enabled = graphics_high
        world_environment.environment.fog_density = 0.0028 if graphics_high else 0.0
    if is_instance_valid(sun_light):
        sun_light.shadow_enabled = graphics_high
    if is_instance_valid(graphics_button):
        graphics_button.text = "GRÁFICOS: ALTO" if graphics_high else "GRÁFICOS: LEVE"

func _toggle_graphics() -> void:
    graphics_high = not graphics_high
    _apply_graphics_state()
    var cfg := ConfigFile.new()
    cfg.set_value("video", "high", graphics_high)
    cfg.save("user://settings.cfg")

func _close_garage() -> void:
    var cfg := ConfigFile.new()
    cfg.set_value("g", "car", NetworkManager.car_id)
    cfg.set_value("g", "color", NetworkManager.color_id)
    cfg.save("user://garage.cfg")
    garage.queue_free()
    _show_menu()

func _on_net_start(laps: int) -> void:
    if is_instance_valid(lobby):
        lobby.hide()
    total_laps = laps
    _start_race()

func _open_multiplayer() -> void:
    NetworkManager.laps = total_laps
    menu.hide()
    lobby = Control.new()
    lobby.set_script(load("res://scripts/multiplayer_lobby.gd"))
    hud.add_child(lobby)
    lobby.tree_exited.connect(_show_menu)

func _process(delta: float) -> void:
    var left := _held("left") or Input.is_action_pressed("steer_left")
    var right := _held("right") or Input.is_action_pressed("steer_right")
    var gas := _held("gas") or Input.is_action_pressed("accelerate")
    var brake := _held("brake") or Input.is_action_pressed("brake")
    var v := speed / 3.6
    if started:
        var input := float(right) - float(left)
        steer = move_toward(steer, input, (3.0 if input != 0.0 else 5.0) * delta)
        if finished or brake:
            speed = move_toward(speed, 0.0, 120.0 * delta)
        elif gas:
            speed = move_toward(speed, MAX_KMH, lerpf(62.0, 22.0, speed / MAX_KMH) * delta)
        else:
            speed = move_toward(speed, 0.0, 28.0 * delta)
        v = speed / 3.6
        var bend := wrapf(_yaw(distance - 4.0) - _yaw(distance + 4.0), -PI, PI) / 8.0
        var turn := steer * 1.8 * clampf(v / 10.0, 0.0, 1.0) * (1.0 - 0.45 * v / 64.0)
        heading += (turn - bend * v * 0.55) * delta
        if input == 0.0:
            heading = move_toward(heading, -bend * v * 0.25, 0.8 * delta)
        var limit := lerpf(0.65, 0.25, clampf(v / 64.0, 0.0, 1.0))
        heading = clampf(heading, -limit, limit)
        if v < 6.0 and input == 0.0:
            heading = move_toward(heading, 0.0, 3.0 * delta)
        lane += v * sin(heading) * delta
        distance += v * cos(heading) * delta
        hit_wait -= delta
        if absf(lane) > 8.3:
            lane = clampf(lane, -8.3, 8.3)
            if hit_wait <= 0.0:
                _crash(0.6)
            heading = -signf(lane) * 0.08
        _check_cars()
        NetworkManager.submit_state(distance, lane, speed)
        if not finished:
            race_time += delta
            if distance >= total_laps * LAP:
                _finish()
        var lap := clampi(int(floorf(distance / LAP)) + 1, 1, total_laps)
        laps_label.text = "VOLTA %d/%d" % [lap, total_laps]
        if lap > lap_shown and not finished:
            lap_shown = lap
            var last := lap == total_laps
            _announce_lap("ÚLTIMA VOLTA!" if last else "VOLTA %d/%d" % [lap, total_laps], Color(1.0, 0.82, 0.15) if last else Color.WHITE)
    _place(car, distance, lane)
    car.rotation.y -= heading * 1.3
    car.rotation.z = lerpf(car.rotation.z, steer * v / 64.0 * 0.07, 8.0 * delta)
    _turn_wheels(v, delta)
    var target := _point(distance - 7.5, lane * 0.85, 2.9)
    var look := _point(distance + 8.0, lane * 0.7, 0.9)
    if (menu.visible or is_instance_valid(garage)) and not finished:
        target = _point(distance + 5.0, lane - 4.5, 1.7)
        look = _point(distance, lane - 2.2, 0.7)
    camera.position = camera.position.lerp(target, 1.0 - exp(-12.0 * delta))
    camera.look_at(look)
    speed_label.text = "%d KM/H" % int(speed)
    time_label.text = "%02d:%05.2f" % [int(race_time / 60.0), fmod(race_time, 60.0)]

func _crash(keep: float) -> void:
    speed *= keep
    hit_wait = 0.6
    Input.vibrate_handheld(120)

func _check_cars() -> void:
    for id in remote_cars:
        var data: Dictionary = NetworkManager.players.get(id, {})
        var gap := wrapf(float(data.get("distance", 0.0)) - distance, -LAP / 2.0, LAP / 2.0)
        var side := float(data.get("lane", 0.0)) - lane
        if absf(gap) < 4.3 and absf(side) < 1.9 and hit_wait <= 0.0:
            _crash(0.55 if gap > 0.0 else 0.9)
            lane -= (1.0 if side > 0.0 else -1.0) * 0.8

func _sync_remote_cars(roster: Dictionary) -> void:
    for id in roster.keys():
        if int(id) == multiplayer.get_unique_id():
            continue
        var data: Dictionary = roster[id]
        var look := "%d-%d" % [int(data.get("car", 0)), int(data.get("color", 0))]
        if remote_cars.has(id) and remote_cars[id].get_meta("look") != look:
            remote_cars[id].queue_free()
            remote_cars.erase(id)
        if not remote_cars.has(id):
            var remote := _build_car(int(data.get("car", 0)), int(data.get("color", 0)))
            remote.set_meta("look", look)
            add_child(remote)
            remote_cars[id] = remote
        _place(remote_cars[id], float(data.get("distance", 0.0)), float(data.get("lane", 0.0)))
    for id in remote_cars.keys():
        if not roster.has(id):
            remote_cars[id].queue_free()
            remote_cars.erase(id)

func _notification(what: int) -> void:
    if what == NOTIFICATION_WM_CLOSE_REQUEST:
        NetworkManager.close_session()
