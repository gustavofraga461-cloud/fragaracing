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
var cam_lane := 0.0
var menu_light: OmniLight3D
var engine_sound: AudioStreamWAV
var my_engine: AudioStreamPlayer
var my_level := 0.0
var sparks: CPUParticles3D
var bang: AudioStreamPlayer
var shake := 0.0
var jolt := 0.0
var on_rail := false
var ui: Control
var countdown := -1.0
var track_id := 0
var champ: Dictionary = {}
var worlds: Dictionary = {}
var stepping := false
var load_bar: ProgressBar
var quality := 1
var env: Environment
var sky_mat: ProceduralSkyMaterial
var extras: Node
var free_mode := false
const Arena := preload("res://scripts/arena.gd")
const Fx := preload("res://scripts/fx.gd")
var use_wheel := false
var assist := false
var wheel: Control
var stand_spots: Array = []
# velocidade máxima, aceleração e aderência de cada carro
const STATS := [[350, 1.0, 1.0], [700, 1.08, 1.02], [350, 0.95, 1.0], [350, 1.02, 1.08], [350, 1.12, 1.14], [350, 0.93, 0.98], [350, 0.9, 0.9], [350, 0.98, 1.1], [350, 0.86, 0.92], [700, 1.14, 1.05], [700, 1.1, 1.12]]
var lap_clock := 0.0
var last_lap := 0.0
var best_lap := 0.0
var lap_number := 1
var lap_samples: Array = []
var ghost_samples: Array = []
var ghost: Node3D
var in_draft := false
var record_track := -1
var new_record := false
var nature: Dictionary = {}
const LEAF_SHADER := """
shader_type spatial;
render_mode cull_disabled;
uniform sampler2D tex : source_color, filter_linear_mipmap;
uniform vec2 tile = vec2(1.0);
void fragment() {
    vec4 c = texture(tex, UV * tile);
    ALBEDO = c.rgb * COLOR.rgb;
    ALPHA = c.a;
    ALPHA_SCISSOR_THRESHOLD = 0.4;
    ROUGHNESS = 1.0;
    SPECULAR = 0.1;
    BACKLIGHT = vec3(0.3);
    if (!FRONT_FACING) { NORMAL = -NORMAL; }
}
"""
var skids: MultiMesh
var skid_next := 0
var slip := 0.0
var turn_limit := 0.65
var yaw_view := 0.0
var lane_view := 0.0
var skid_last: Dictionary = {}
var smoke: CPUParticles3D
const NITRO_KMH := 500.0
var sun: DirectionalLight3D
var podium_nodes: Array = []
const POINTS := [25, 18, 15, 12, 10, 8, 6, 4, 2, 1, 0, 0, 0, 0, 0]
var bot_level := 1
var models: Dictionary = {}
var paint_shader: Shader
var hill_shader: Shader
const GP_NAMES := ["GP BRASIL", "GP ITÁLIA", "GP JAPÃO", "GP ESPANHA", "GP CANADÁ", "PISTA LIVRE"]
const DRIVERS := ["Silva", "Rocha", "Costa", "Lima", "Souza", "Alves", "Moraes", "Teixeira", "Duarte", "Prado", "Vidal", "Nunes", "Barros", "Reis"]
# comprimento e largura de cada carro, na ordem da garagem
const SIZES := [[4.24, 1.89], [3.91, 1.77], [4.36, 1.94], [3.95, 1.74], [3.25, 1.61], [4.38, 1.95], [5.18, 2.07], [3.94, 1.96], [4.61, 1.87], [4.3, 2.01], [4.4, 1.83]]
var bots: Array = []
var nitro := 1.0
var boosting := false
var drifting := false
var nitro_label: Label
var warn_label: Label
var pos_label: Label
const CIRCUITS := [
    [[250,-120],[250,0],[250,130],[210,220],[124,230],[60,194],[-1,218],[-70,190],[-142,231],[-230,200],[-225,100],[-177,33],[-223,-54],[-250,-170],[-160,-240],[0,-240],[130,-240],[220,-220]],
    [[250,-120],[250,0],[250,120],[250,215],[190,250],[60,250],[-51,244],[-110,213],[-168,241],[-240,225],[-250,120],[-250,-20],[-250,-160],[-200,-240],[-89,-234],[-29,-203],[35,-236],[140,-245],[220,-220]],
    [[250,-120],[250,0],[250,110],[208,185],[138,161],[95,101],[36,98],[0,169],[-60,240],[-170,235],[-194,153],[-132,97],[-133,29],[-202,-10],[-250,-80],[-220,-170],[-130,-180],[-60,-100],[30,-110],[65,-210],[160,-250],[225,-215]],
    [[250,-120],[250,0],[250,140],[190,230],[80,210],[40,110],[-48,86],[-102,178],[-180,240],[-250,170],[-234,47],[-178,-23],[-223,-111],[-220,-210],[-120,-245],[-20,-180],[50,-90],[125,-114],[155,-177],[200,-193]],
    [[250,-120],[250,0],[250,120],[250,200],[215,245],[150,235],[130,170],[95,110],[20,90],[-50,130],[-90,210],[-170,245],[-240,200],[-245,110],[-170,50],[-130,-30],[-190,-90],[-245,-160],[-200,-240],[-100,-245],[20,-240],[130,-240],[220,-220]],
    [[250,-150],[250,0],[250,150],[210,232],[100,250],[-100,250],[-210,232],[-250,150],[-250,40],[-215,-20],[-250,-90],[-250,-170],[-200,-240],[-80,-250],[100,-250],[210,-232]]
]
var banner: Label
var overlay: Control
const COLORS := [Color(0, 0, 0), Color(0.8, 0.02, 0.02), Color(0.02, 0.15, 0.8), Color(1.0, 0.65, 0.0), Color(0.02, 0.5, 0.12), Color(1.0, 0.22, 0.0), Color(0.35, 0.02, 0.6), Color(0.85, 0.87, 0.9), Color(0.012, 0.012, 0.014)]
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
const MAX_KMH := 400.0
var speed := 0.0
var distance := 0.0
var lane := 0.0
var steer := 0.0
var race_time := 0.0
var started := false
var finished := false
var car: Node3D
var visual
var road_mat: StandardMaterial3D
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
    visual = load("res://scripts/visual.gd").new()
    visual.game = self
    add_child(visual)
    if NetworkManager.server_mode:
        _build_track()
        NetworkManager.track_len = LAP
        set_process(false)
        set_process_input(false)
        return
    var settings := ConfigFile.new()
    if settings.load("user://garage.cfg") == OK:
        pass
    apply_quality()
    _build_base()
    apply_quality()
    for info in NetworkManager.CARS:
        _model_of(info[0])
    _load_track(0)
    _make_effects()
    _make_skids()
    engine_sound = _make_engine()
    my_engine = AudioStreamPlayer.new()
    my_engine.stream = engine_sound
    my_engine.volume_db = -80.0
    add_child(my_engine)
    my_engine.play()
    _build_hud()
    var cfg := ConfigFile.new()
    if cfg.load("user://garage.cfg") == OK:
        NetworkManager.car_id = clampi(int(cfg.get_value("g", "car", 0)), 0, NetworkManager.CARS.size() - 1)
        NetworkManager.color_id = clampi(int(cfg.get_value("g", "color", 0)), 0, COLORS.size() - 1)
        NetworkManager.player_name = str(cfg.get_value("g", "name", NetworkManager.player_name))
    car = _build_car(NetworkManager.car_id, NetworkManager.color_id)
    add_child(car)
    camera = Camera3D.new()
    camera.fov = 68.0
    camera.far = 1300.0
    add_child(camera)
    camera.current = true
    _setup_wheels()
    _place(car, 0.0, 0.0)
    ui = Control.new()
    ui.set_script(load("res://scripts/hud.gd"))
    ui.set("game", self)
    hud.add_child(ui)
    extras = Node.new()
    extras.set_script(load("res://scripts/extras.gd"))
    extras.set("game", self)
    add_child(extras)
    extras.climate(track_id)
    load_options()
    wheel = Control.new()
    wheel.set_script(load("res://scripts/wheel.gd"))
    hud.add_child(wheel)
    wheel.position = Vector2(40, get_viewport().get_visible_rect().size.y - 320)
    wheel.hide()
    _show_menu()
    NetworkManager.players_changed.connect(_sync_remote_cars)
    NetworkManager.race_started.connect(_on_net_start)

func _load_track(id: int) -> void:
    if worlds.has(track_id) and track_id != id:
        for node in worlds[track_id]:
            node.queue_free()
        worlds.erase(track_id)
    track_id = id
    _build_track()
    if extras:
        extras.climate(id)
    NetworkManager.track_len = LAP
    if worlds.has(id):
        for node in worlds[id]:
            node.visible = true
        return
    var before := get_child_count()
    await _build_world()
    worlds[id] = get_children().slice(before)

# os 5 circuitos são variações do mesmo desenho: espelhado e no sentido contrário
func _layout(id: int) -> Array:
    return CIRCUITS[id]

func curve_for(id: int) -> Curve3D:
    var curve := Curve3D.new()
    _fill(curve, _layout(id))
    return curve

func _build_track() -> void:
    track.clear_points()
    _fill(track, _layout(track_id))
    LAP = track.get_baked_length()

func _fill(curve: Curve3D, points: Array) -> void:
    var n := points.size()
    for i in n + 1:
        var a: Array = points[posmod(i - 1, n)]
        var b: Array = points[i % n]
        var c: Array = points[(i + 1) % n]
        var handle := Vector3(c[0] - a[0], 0, c[1] - a[1]) / 6.0
        curve.add_point(Vector3(b[0], 0, b[1]), -handle, handle)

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

func _ribbon(a: float, b: float, ya: float, yb: float, c1: Color, c2: Color) -> MeshInstance3D:
    var st := SurfaceTool.new()
    st.begin(Mesh.PRIMITIVE_TRIANGLES)
    var s := 0.0
    var n := 0
    while s < LAP:
        var e := minf(s + 4.0, LAP)
        var p := [_point(s, a, ya), _point(e, a, ya), _point(e, b, yb), _point(s, b, yb)]
        st.set_color(c1 if n % 2 == 0 else c2)
        var uv := [Vector2(a, s), Vector2(a, e), Vector2(b, e), Vector2(b, s)]
        for i in [0, 1, 2, 0, 2, 3]:
            st.set_uv(uv[i] * 0.2)
            st.add_vertex(p[i])
        s += 4.0
        n += 1
    st.generate_normals()
    st.generate_tangents()
    var mi := MeshInstance3D.new()
    mi.mesh = st.commit()
    var m := _mat(Color.WHITE)
    m.vertex_color_use_as_albedo = true
    m.cull_mode = BaseMaterial3D.CULL_DISABLED
    mi.material_override = m
    add_child(mi)
    return mi

# textura pronta na hora (sem gerar em segundo plano, que fazia a tela piscar)
func _noise_image(size: Vector2i, frequency: float, colors: Gradient) -> Image:
    var noise := FastNoiseLite.new()
    noise.frequency = frequency
    noise.fractal_octaves = 4
    var img := noise.get_seamless_image(size.x, size.y)
    img.convert(Image.FORMAT_RGBA8)
    for y in size.y:
        for x in size.x:
            img.set_pixel(x, y, colors.sample(img.get_pixel(x, y).r))
    return img

func _texture_road(road: MeshInstance3D) -> void:
    var grain := Gradient.new()
    grain.set_color(0, Color(0.82, 0.82, 0.82))
    grain.set_color(1, Color(1.18, 1.18, 1.18))
    var img := _noise_image(Vector2i(256, 256), 0.3, grain)
    var bump := img.duplicate() as Image
    bump.bump_map_to_normal_map(2.0)
    img.generate_mipmaps()
    bump.generate_mipmaps(true)
    var mat := road.material_override as StandardMaterial3D
    mat.albedo_texture = ImageTexture.create_from_image(img)
    mat.normal_enabled = true
    mat.normal_texture = ImageTexture.create_from_image(bump)
    mat.roughness = 0.72
    road_mat = mat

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

func _build_base() -> void:
    env = Environment.new()
    sky_mat = ProceduralSkyMaterial.new()
    sky_mat.sky_top_color = Color(0.1, 0.36, 0.8)
    sky_mat.sky_horizon_color = Color(0.72, 0.84, 0.95)
    sky_mat.ground_horizon_color = Color(0.5, 0.6, 0.55)
    env.background_mode = Environment.BG_SKY
    env.sky = Sky.new()
    env.sky.sky_material = sky_mat
    var puff := Gradient.new()
    puff.offsets = PackedFloat32Array([0.42, 0.9])
    puff.colors = PackedColorArray([Color(0, 0, 0, 0), Color(1, 1, 1, 0.85)])
    sky_mat.sky_cover = ImageTexture.create_from_image(_noise_image(Vector2i(512, 256), 0.012, puff))
    env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
    env.ambient_light_energy = 1.25
    env.tonemap_mode = Environment.TONE_MAPPER_ACES
    env.fog_enabled = true
    env.fog_light_color = Color(0.68, 0.79, 0.92)
    env.fog_density = 0.0014
    env.fog_sky_affect = 0.1
    var we := WorldEnvironment.new()
    we.environment = env
    add_child(we)
    sun = DirectionalLight3D.new()
    sun.rotation_degrees = Vector3(-48, -30, 0)
    sun.light_color = Color(1.0, 0.95, 0.86)
    sun.light_energy = 1.4
    sun.shadow_enabled = true
    sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
    sun.directional_shadow_max_distance = 26.0
    add_child(sun)

    var ground := MeshInstance3D.new()
    var plane := PlaneMesh.new()
    plane.size = Vector2(2000, 2000)
    ground.mesh = plane
    ground.position = Vector3(0, -0.1, 0)
    ground.material_override = _grass()
    add_child(ground)

func _progress(value: float) -> void:
    if stepping:
        if is_instance_valid(load_bar):
            load_bar.value = value
        await get_tree().process_frame

func _build_world() -> void:
    var asphalt := Color(0.052, 0.049, 0.046)
    var white := Color(0.85, 0.85, 0.85)
    _texture_road(_ribbon(-7.0, 7.0, 0.0, 0.0, asphalt, asphalt))
    for track_side in [-3.0, 3.0]:
        for tyre_side in [-0.8, 0.8]:
            var at_off: float = track_side + tyre_side
            _ribbon(at_off - 0.3, at_off + 0.3, 0.006, 0.006, Color(0.026, 0.025, 0.024), Color(0.033, 0.031, 0.029))
    await _progress(20.0)
    for side in [-1.0, 1.0]:
        _ribbon(side * 6.6, side * 6.4, 0.015, 0.015, white, white)
        _ribbon(side * 7.0, side * 8.0, 0.02, 0.02, Color(0.6, 0.02, 0.02), white)
        _ribbon(side * 9.5, side * 9.5, 0.45, 0.85, Color(0.45, 0.47, 0.5), Color(0.38, 0.4, 0.43))
    _ribbon(-0.09, 0.09, 0.02, 0.02, white, asphalt)

    var rng := RandomNumberGenerator.new()
    rng.seed = 7
    await _forest()
    await _progress(85.0)
    _decorate(rng)
    await _progress(95.0)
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
        sign_text.double_sided = false
        arch.add_child(sign_text)
        var back := sign_text.duplicate() as Label3D
        back.position = Vector3(0, 4.5, -0.4)
        back.rotation.y = PI
        arch.add_child(back)
        for i in 34:
            _box(arch, Vector3(i * 0.5 - 8.25, 6.2, 0), Vector3(0.5, 0.4, 0.3), dark if i % 2 == 0 else light)
        for x in [-8.3, 8.3]:
            _box(arch, Vector3(x, 2.8, 0), Vector3(0.4, 5.6, 0.4), _mat(Color(0.1, 0.1, 0.12), 0.7, 0.4))

func _grass() -> StandardMaterial3D:
    var ramp := Gradient.new()
    ramp.set_color(0, Color(0.19, 0.13, 0.07))
    ramp.set_color(1, Color(0.27, 0.32, 0.13))
    ramp.add_point(0.3, Color(0.09, 0.17, 0.05))
    ramp.add_point(0.45, Color(0.13, 0.23, 0.07))
    ramp.add_point(0.72, Color(0.24, 0.36, 0.09))
    var img := _noise_image(Vector2i(256, 256), 0.035, ramp)
    img.generate_mipmaps()
    var tex := ImageTexture.create_from_image(img)
    var m := _mat(Color.WHITE, 0.0, 1.0)
    m.albedo_texture = tex
    m.uv1_scale = Vector3(22, 22, 1)
    return m

# agrupa por região para o celular só desenhar o que aparece na tela
func _plant(mesh: Mesh, items: Array, view_range: float, shadows: bool) -> void:
    var cells: Dictionary = {}
    for item in items:
        var origin: Vector3 = item[0].origin
        var key := Vector2i(floori(origin.x / 120.0), floori(origin.z / 120.0))
        if not cells.has(key):
            cells[key] = []
        cells[key].append(item)
    for key in cells:
        var centre := Vector3(key.x * 120.0 + 60.0, 0, key.y * 120.0 + 60.0)
        var mm := MultiMesh.new()
        mm.transform_format = MultiMesh.TRANSFORM_3D
        mm.use_colors = true
        mm.mesh = mesh
        mm.instance_count = cells[key].size()
        for i in cells[key].size():
            var t: Transform3D = cells[key][i][0]
            t.origin -= centre
            mm.set_instance_transform(i, t)
            mm.set_instance_color(i, cells[key][i][1])
        var node := MultiMeshInstance3D.new()
        node.multimesh = mm
        node.position = centre
        if view_range > 0.0:
            node.visibility_range_end = view_range
        if not shadows:
            node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        if not mesh.has_meta("fixed"):
            node.add_to_group("plants")
            _thin(node)
        add_child(node)

# bola ou cone com superfície irregular, para não parecer brinquedo
func _lumpy(source: PrimitiveMesh, rough: float, offset: Vector3, noise: FastNoiseLite) -> ArrayMesh:
    var arrays := source.get_mesh_arrays()
    var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
    var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
    var st := SurfaceTool.new()
    st.begin(Mesh.PRIMITIVE_TRIANGLES)
    for i in index:
        var p := verts[i]
        var q := p + p.normalized() * noise.get_noise_3dv(p * 9.0 + offset) * rough + offset
        var shade := clampf(0.75 + p.y * 0.18, 0.55, 1.15)
        st.set_color(Color(shade, shade, shade))
        st.add_vertex(q)
    st.generate_normals()
    return st.commit()

func _model(parts: Array) -> ArrayMesh:
    var out := ArrayMesh.new()
    for part in parts:
        var st := SurfaceTool.new()
        for mesh in part[0]:
            st.append_from(mesh, 0, Transform3D.IDENTITY)
        st.commit(out)
        out.surface_set_material(out.get_surface_count() - 1, part[1])
    return out

func _leaf(color: Color) -> StandardMaterial3D:
    var m := _mat(color, 0.0, 1.0)
    m.vertex_color_use_as_albedo = true
    return m

func _cone(radius: float, top: float, height: float, sides: int) -> CylinderMesh:
    var c := CylinderMesh.new()
    c.bottom_radius = radius
    c.top_radius = top
    c.height = height
    c.radial_segments = sides
    c.rings = 1
    return c

func _ball(radius: float) -> SphereMesh:
    var s := SphereMesh.new()
    s.radius = radius
    s.height = radius * 2.0
    s.radial_segments = 9
    s.rings = 5
    return s

func _forest() -> void:
    var noise := FastNoiseLite.new()
    noise.frequency = 0.45
    var rng := RandomNumberGenerator.new()
    rng.seed = 11
    var road: Dictionary = {}
    var s := 0.0
    while s < LAP:
        var p := _at(s)
        var key := Vector2i(floori(p.x / 40.0), floori(p.z / 40.0))
        if not road.has(key):
            road[key] = []
        road[key].append(p)
        s += 6.0
    var wood := _mat(Color(0.14, 0.08, 0.04), 0.0, 1.0)
    var bark: Array = [_lumpy(_cone(0.34, 0.2, 2.4, 7), 0.08, Vector3(0, 1.2, 0), noise)]
    stand_spots = []
    for spot in Arena.spots(self):
        stand_spots.append(_point(spot[0], spot[1] * 19.0, 0.0))
    var needles := _foliage("branch")
    var leaves := _foliage("leaves")
    var pine_st := _begin()
    for level in 9:
        var k := level / 8.0
        var radius := lerpf(2.3, 0.55, k)
        for j in 5:
            var a := TAU * j / 5.0 + level * 0.9
            var out := Vector3(cos(a), 0, sin(a))
            var right := Vector3(-out.z, 0, out.x) * radius * 0.6
            var up := out * radius * 0.55 + Vector3(0, -radius * 0.22, 0)
            _card(pine_st, Vector3(0, 1.9 + k * 4.6, 0) + up, right, up, Vector3(0, 1.0 + k * 4.0, 0), 0.75 + k * 0.45)
    _card(pine_st, Vector3(0, 6.7, 0), Vector3(0.45, 0, 0), Vector3(0, 0.8, 0), Vector3(0, 5.0, 0), 1.2)
    _card(pine_st, Vector3(0, 6.7, 0), Vector3(0, 0, 0.45), Vector3(0, 0.8, 0), Vector3(0, 5.0, 0), 1.2)
    var pine := _tree(bark, wood, pine_st, needles)
    var oak_st := _begin()
    var centre := Vector3(0, 3.9, 0)
    for i in 36:
        var dir := Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.8, 1), rng.randf_range(-1, 1)).normalized()
        var pos := centre + dir * Vector3(1.9, 1.5, 1.9) * rng.randf_range(0.55, 1.0)
        var side := Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)).normalized()
        _card(oak_st, pos, side * 0.9, side.cross(dir).normalized() * 0.9, centre, 0.8 + dir.y * 0.35)
    var oak := _tree(bark, wood, oak_st, leaves)
    var bush_st := _begin()
    for i in 8:
        var a := TAU * i / 8.0
        var side := Vector3(cos(a), 0, sin(a))
        _card(bush_st, side * 0.35 + Vector3(0, 0.55, 0), Vector3(-side.z, 0, side.x) * 0.65, Vector3(0, 0.6, 0) + side * 0.2, Vector3(0, 0.1, 0), 0.8 + (i % 3) * 0.15)
    bush_st.generate_tangents()
    var bush: ArrayMesh = bush_st.commit()
    bush.surface_set_material(0, leaves)
    var tuft_st := _begin()
    for i in 3:
        var a := PI * i / 3.0
        _card(tuft_st, Vector3(0, 0.3, 0), Vector3(cos(a), 0, sin(a)) * 0.55, Vector3(0, 0.3, 0), Vector3(0, -2.0, 0), 1.1)
    var tuft: ArrayMesh = tuft_st.commit()
    tuft.surface_set_material(0, _foliage("grass"))
    var far_st := _begin()
    for i in 2:
        var a := PI * i / 2.0
        _card(far_st, Vector3(0, 3.4, 0), Vector3(cos(a), 0, sin(a)) * 1.8, Vector3(0, 3.6, 0), Vector3(0, 1.0, 0), 1.0)
    var far_pine: ArrayMesh = far_st.commit()
    far_pine.surface_set_material(0, _foliage("pine_far"))
    var rock := _model([[[_lumpy(_ball(0.6), 0.7, Vector3(0, 0.2, 0), noise)], _leaf(Color(0.3, 0.3, 0.32))]])
    var flower := _model([[[_lumpy(_ball(0.14), 0.1, Vector3(0, 0.3, 0), noise)], _leaf(Color.WHITE)]])
    var green := func() -> Color: return Color(rng.randf_range(0.7, 1.15), rng.randf_range(0.75, 1.05), rng.randf_range(0.7, 1.0))
    var petals := [Color(1.0, 0.8, 0.05), Color(0.9, 0.15, 0.1), Color(0.9, 0.9, 0.95), Color(0.55, 0.25, 0.85)]
    # malha, quantidade, distância mín., máx., tamanho mín., máx., alcance, sombra
    var kinds := [[pine, 450, 13.0, 60.0, 0.8, 1.5, 220.0, true], [oak, 280, 13.0, 55.0, 0.7, 1.3, 200.0, false], [far_pine, 750, 60.0, 150.0, 1.3, 2.3, 300.0, false], [bush, 450, 11.0, 32.0, 0.6, 1.4, 130.0, false], [rock, 160, 11.0, 40.0, 0.4, 1.6, 120.0, false], [tuft, 900, 10.2, 22.0, 0.7, 1.5, 55.0, false], [flower, 400, 10.2, 18.0, 0.7, 1.3, 40.0, false]]
    var step := 0
    for kind in kinds:
        step += 1
        await _progress(20.0 + step * 8.0)
        var items: Array = []
        for i in int(kind[1]):
            var at := rng.randf_range(0.0, LAP)
            var side := 1.0 if rng.randf() < 0.5 else -1.0
            var p := _point(at, side * rng.randf_range(kind[2], kind[3]), 0.0)
            var cell := Vector2i(floori(p.x / 40.0), floori(p.z / 40.0))
            var blocked: bool = p.distance_to(_at(10.0)) < 50.0 and kind[2] < 50.0
            for dx in range(-1, 2):
                for dz in range(-1, 2):
                    for r in road.get(cell + Vector2i(dx, dz), []):
                        if p.distance_squared_to(r) < kind[2] * kind[2] * 0.94:
                            blocked = true
            for centre_point in stand_spots:
                if p.distance_squared_to(centre_point) < 210.0:
                    blocked = true
            if blocked:
                continue
            var k := rng.randf_range(kind[4], kind[5])
            var basis_value := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(k, k * rng.randf_range(0.85, 1.2), k))
            var tint: Color = petals[rng.randi() % 4] if kind[0] == flower else green.call()
            items.append([Transform3D(basis_value, p), tint])
        _plant(kind[0], items, kind[6], kind[7])
    _ridge(620.0, 45.0, 75.0, Color(0.035, 0.085, 0.045), Color(0.16, 0.15, 0.13), 3)
    _ridge(820.0, 90.0, 150.0, Color(0.06, 0.11, 0.14), Color(0.2, 0.2, 0.22), 9)
    # placas de patrocínio e pilhas de pneus
    var x := 120.0
    var names := ["FRAGA RACING", "NITRO", "FRAGA MOTORS", "ACELERA!"]
    var n := 0
    while x < LAP:
        var board := Node3D.new()
        add_child(board)
        board.position = _point(x, -10.6, 0.0)
        board.rotation.y = _yaw(x) + 0.5
        _box(board, Vector3(0, 1.7, 0), Vector3(6.2, 1.8, 0.2), _mat([Color(0.7, 0.03, 0.02), Color(0.02, 0.1, 0.45), Color(0.03, 0.03, 0.04)][n % 3]))
        var text := Label3D.new()
        text.text = names[n % 4]
        text.font_size = 120
        text.pixel_size = 0.007
        text.position = Vector3(0, 1.7, 0.12)
        board.add_child(text)
        n += 1
        x += 190.0
    var torus := TorusMesh.new()
    torus.inner_radius = 0.25
    torus.outer_radius = 0.55
    torus.rings = 10
    torus.ring_segments = 6
    _ads()
    var tyre := _model([[[torus], _leaf(Color.WHITE)]])
    tyre.set_meta("fixed", true)
    var stacks: Array = []
    var d := 0.0
    while d < LAP:
        var bend := _bend(d)
        if absf(bend) > 0.012:
            var base_pos := _point(d, -signf(bend) * 10.3, 0.0)
            for level in 3:
                stacks.append([Transform3D(Basis.IDENTITY, base_pos + Vector3(0, 0.15 + level * 0.3, 0)), Color(0.02, 0.02, 0.02) if level != 1 else Color(0.8, 0.05, 0.03)])
        d += 2.0
    _plant(tyre, stacks, 200.0, false)

func _near_road(p: Vector3, dist: float) -> bool:
    var s := 0.0
    while s < LAP:
        if _at(s).distance_squared_to(Vector3(p.x, 0, p.z)) < dist * dist:
            return true
        s += 6.0
    return false

func _decorate(rng: RandomNumberGenerator) -> void:
    var poles: Array = []
    var lamps: Array = []
    var s := 30.0
    while s < LAP:
        var p := _point(s, 11.0, 0.0)
        if not _near_road(p, 9.5):
            poles.append(Transform3D(Basis.IDENTITY, p + Vector3(0, 3.0, 0)))
            lamps.append(Transform3D(Basis.IDENTITY, p + Vector3(0, 6.1, 0)))
        s += 28.0
    var pole := BoxMesh.new()
    pole.size = Vector3(0.18, 6.0, 0.18)
    var lamp := BoxMesh.new()
    lamp.size = Vector3(0.9, 0.3, 0.5)
    _scatter(pole, _mat(Color(0.2, 0.22, 0.25), 0.6, 0.4), poles)
    _scatter(lamp, _mat(Color(1.0, 0.9, 0.6)), lamps)
    Arena.build(self)

func _foliage(name_value: String) -> ShaderMaterial:
    if not nature.has(name_value):
        var img := (load("res://assets/nature/%s.png" % name_value) as Texture2D).get_image()
        if img.is_compressed():
            img.decompress()
        img.generate_mipmaps()
        var shader := Shader.new()
        shader.code = LEAF_SHADER
        var mat := ShaderMaterial.new()
        mat.shader = shader
        mat.set_shader_parameter("tex", ImageTexture.create_from_image(img))
        nature[name_value] = mat
    return nature[name_value]

func _begin() -> SurfaceTool:
    var st := SurfaceTool.new()
    st.begin(Mesh.PRIMITIVE_TRIANGLES)
    return st

# um "cartão" texturado; a normal aponta para fora da copa para a luz ficar suave
func _card(st: SurfaceTool, at: Vector3, right: Vector3, up: Vector3, core: Vector3, shade: float) -> void:
    var corners := [at - right - up, at - right + up, at + right + up, at + right - up]
    var uvs := [Vector2(0, 1), Vector2(0, 0), Vector2(1, 0), Vector2(1, 1)]
    for i in [0, 1, 2, 0, 2, 3]:
        var p: Vector3 = corners[i]
        st.set_color(Color(shade, shade, shade))
        st.set_uv(uvs[i])
        st.set_normal(((p - core).normalized() + Vector3.UP * 0.6).normalized())
        st.add_vertex(p)

func _tree(trunk: Array, wood: Material, crown: SurfaceTool, leaf: Material) -> ArrayMesh:
    var out := _model([[trunk, wood]])
    crown.commit(out)
    out.surface_set_material(1, leaf)
    return out

func _ridge(radius: float, low: float, high: float, foot: Color, top: Color, seed_value: int) -> void:
    var noise := FastNoiseLite.new()
    noise.seed = seed_value
    noise.frequency = 0.9
    noise.fractal_octaves = 4
    var st := _begin()
    var rows: Array = []
    for i in 241:
        var a := TAU * (i % 240) / 240.0
        var dir := Vector3(cos(a), 0, sin(a))
        var h := low + (high - low) * clampf(noise.get_noise_2d(dir.x * 3.0, dir.z * 3.0) * 1.6 + 0.5, 0.0, 1.0)
        var mid := dir * (radius + 60.0) + Vector3(0, h * (0.55 + 0.2 * noise.get_noise_2d(i * 0.3, 7.0)), 0)
        rows.append([dir * radius + Vector3(0, -6, 0), mid, dir * (radius + 130.0) + Vector3(0, h, 0)])
    for i in 240:
        for level in 2:
            var quad := [rows[i][level], rows[i][level + 1], rows[i + 1][level + 1], rows[i + 1][level]]
            for c in [0, 1, 2, 0, 2, 3]:
                var p: Vector3 = quad[c]
                var color := foot.lerp(top, clampf(p.y / high, 0.0, 1.0))
                if p.y > 128.0:
                    color = Color(0.6, 0.63, 0.68)
                st.set_color(color)
                st.add_vertex(p)
    st.generate_normals()
    var mi := MeshInstance3D.new()
    mi.mesh = st.commit()
    var mat := _mat(Color.WHITE, 0.0, 1.0)
    mat.vertex_color_use_as_albedo = true
    mat.cull_mode = BaseMaterial3D.CULL_DISABLED
    mi.material_override = mat
    add_child(mi)

# propagandas na barreira, dos dois lados
func _ads() -> void:
    var names := ["kinex", "malvadeza", "fraga"]
    var lists: Array = [[], [], []]
    var s := 6.0
    var n := 0
    while s < LAP:
        for side in [-1.0, 1.0]:
            var basis_value := Basis(Vector3.UP, _yaw(s) - side * PI / 2.0)
            lists[(n + (1 if side > 0.0 else 0)) % 3].append([Transform3D(basis_value, _point(s, side * 9.38, 0.75)), Color.WHITE])
        n += 1
        s += 14.0
    for i in 3:
        var img := (load("res://assets/ads/%s.png" % names[i]) as Texture2D).get_image()
        if img.is_compressed():
            img.decompress()
        img.generate_mipmaps()
        var mat := StandardMaterial3D.new()
        mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
        mat.albedo_texture = ImageTexture.create_from_image(img)
        var quad := QuadMesh.new()
        quad.size = Vector2(10.0, 0.94)
        quad.material = mat
        quad.set_meta("fixed", true)
        _plant(quad, lists[i], 260.0, false)
    visual.crowd()
    if track_id == 4:
        Fx.night_track(self)

func _record_file() -> ConfigFile:
    var cfg := ConfigFile.new()
    cfg.load("user://records.cfg")
    return cfg

func _save_record() -> void:
    if record_track < 0:
        return
    var cfg := _record_file()
    cfg.set_value("track%d" % record_track, "time", best_lap)
    cfg.set_value("track%d" % record_track, "ghost", ghost_samples)
    cfg.save("user://records.cfg")
    record_track = -1

func _load_record() -> void:
    _save_record()
    new_record = false
    var cfg := _record_file()
    best_lap = float(cfg.get_value("track%d" % track_id, "time", 0.0))
    ghost_samples = cfg.get_value("track%d" % track_id, "ghost", [])
    if is_instance_valid(ghost):
        ghost.queue_free()
    ghost = null
    if true:
        return
    ghost = _build_car(NetworkManager.car_id, 0)
    var glass := StandardMaterial3D.new()
    glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    glass.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    glass.albedo_color = Color(0.3, 0.8, 1.0, 0.28)
    for mesh in ghost.find_children("*", "MeshInstance3D", true, false):
        mesh.material_override = glass
    add_child(ghost)
    ghost.hide()

# cronometra cada volta, guarda o recorde e move o carro fantasma
func _laps_and_ghost(delta: float) -> void:
    lap_clock += delta
    while lap_samples.size() < int(lap_clock * 10.0):
        lap_samples.append(Vector2(distance - (lap_number - 1) * LAP, lane))
    if distance >= lap_number * LAP:
        last_lap = lap_clock
        # na linha de chegada só guarda na memória; o arquivo é salvo ao sair da corrida
        if best_lap <= 0.0 or lap_clock < best_lap:
            best_lap = lap_clock
            ghost_samples = lap_samples.duplicate()
            record_track = track_id
            new_record = true
        lap_number += 1
        lap_clock = 0.0
        lap_samples = []
    if is_instance_valid(ghost):
        var i := int(lap_clock * 10.0)
        ghost.visible = i + 1 < ghost_samples.size()
        if ghost.visible:
            var p: Vector2 = ghost_samples[i].lerp(ghost_samples[i + 1], fposmod(lap_clock * 10.0, 1.0))
            _place(ghost, p.x, p.y)

# vácuo: colado atrás de alguém o carro ganha velocidade
func _draft(delta: float, gas: bool) -> void:
    in_draft = false
    if not gas or speed < 150.0:
        return
    var others: Array = bots.duplicate()
    for id in remote_cars:
        others.append(NetworkManager.players.get(id, {}))
    for other in others:
        var gap := wrapf(float(other.get("distance", 0.0)) - distance, -LAP / 2.0, LAP / 2.0)
        if gap > 4.5 and gap < 28.0 and absf(float(other.get("lane", 0.0)) - lane) < 1.7:
            in_draft = true
    if in_draft:
        speed = minf(speed + 50.0 * delta, maxf(speed, 400.0))

func _box(parent: Node3D, pos: Vector3, size: Vector3, mat: Material) -> void:
    var mi := MeshInstance3D.new()
    var mesh := BoxMesh.new()
    mesh.size = size
    mi.mesh = mesh
    mi.position = pos
    mi.material_override = mat
    parent.add_child(mi)

# Modelos: Generic passenger car pack, de Comrade1280 (CC BY 4.0)
# motor gerado pelo próprio jogo: um ciclo de 1 segundo que se repete sem emenda
func _make_effects() -> void:
    var bit := BoxMesh.new()
    bit.size = Vector3(0.05, 0.05, 0.22)
    var glow := StandardMaterial3D.new()
    glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    glow.albedo_color = Color(1.0, 0.7, 0.15)
    bit.material = glow
    sparks = CPUParticles3D.new()
    sparks.mesh = bit
    sparks.emitting = false
    sparks.one_shot = true
    sparks.explosiveness = 0.95
    sparks.amount = 18
    sparks.lifetime = 0.45
    sparks.direction = Vector3.UP
    sparks.spread = 75.0
    sparks.initial_velocity_min = 4.0
    sparks.initial_velocity_max = 11.0
    sparks.gravity = Vector3(0, -18, 0)
    sparks.particle_flag_align_y = true
    add_child(sparks)
    # som de pancada: ruído grave que some rápido
    var rate := 22050
    var length := 7000
    var data := PackedByteArray()
    data.resize(length * 2)
    var rng := RandomNumberGenerator.new()
    var low := 0.0
    for i in length:
        var t := float(i) / rate
        low = lerpf(low, rng.randf_range(-1.0, 1.0), 0.25)
        var x := (low * 1.6 + sin(TAU * 70.0 * t)) * exp(-t * 16.0)
        data.encode_s16(i * 2, int(clampf(x, -1.0, 1.0) * 26000.0))
    var wav := AudioStreamWAV.new()
    wav.format = AudioStreamWAV.FORMAT_16_BITS
    wav.mix_rate = rate
    wav.data = data
    bang = AudioStreamPlayer.new()
    bang.stream = wav
    add_child(bang)

func _impact(point: Vector3, strength: float) -> void:
    if hit_wait > 0.0:
        return
    hit_wait = 0.3
    shake = maxf(shake, strength)
    jolt = maxf(jolt, strength)
    sparks.position = point
    sparks.restart()
    bang.volume_db = linear_to_db(0.25 + 0.75 * strength)
    bang.pitch_scale = randf_range(0.85, 1.15)
    bang.play()
    Input.vibrate_handheld(int(30.0 + 90.0 * strength))

# marcas de pneu: 900 pedaços reaproveitados, desenhados de uma vez só
func _make_skids() -> void:
    var strip := BoxMesh.new()
    strip.size = Vector3(0.3, 0.01, 1.0)
    var rubber := StandardMaterial3D.new()
    rubber.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    rubber.albedo_color = Color(0.008, 0.008, 0.008)
    strip.material = rubber
    skids = MultiMesh.new()
    skids.transform_format = MultiMesh.TRANSFORM_3D
    skids.mesh = strip
    skids.instance_count = 900
    _clear_skids()
    var node := MultiMeshInstance3D.new()
    node.multimesh = skids
    node.custom_aabb = AABB(Vector3(-600, -5, -600), Vector3(1200, 10, 1200))
    add_child(node)
    var puff := SphereMesh.new()
    puff.radius = 0.22
    puff.height = 0.44
    puff.radial_segments = 6
    puff.rings = 3
    var grey := StandardMaterial3D.new()
    grey.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    grey.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    grey.albedo_color = Color(0.85, 0.85, 0.88, 0.28)
    puff.material = grey
    smoke = CPUParticles3D.new()
    smoke.mesh = puff
    smoke.emitting = false
    smoke.amount = 24
    smoke.lifetime = 0.7
    smoke.local_coords = false
    smoke.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
    smoke.emission_box_extents = Vector3(0.9, 0.1, 0.2)
    smoke.direction = Vector3.UP
    smoke.initial_velocity_min = 0.5
    smoke.initial_velocity_max = 2.0
    smoke.gravity = Vector3(0, 1.0, 0)
    smoke.scale_amount_min = 0.6
    smoke.scale_amount_max = 2.2
    add_child(smoke)

func _clear_skids() -> void:
    skid_next = 0
    skid_last.clear()
    var nothing := Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO)
    for i in skids.instance_count:
        skids.set_instance_transform(i, nothing)

func _skid(node: Node3D, sliding: bool) -> void:
    var key := node.get_instance_id()
    if not sliding:
        skid_last.erase(key)
        return
    var now: Array = [node.transform * Vector3(-0.78, 0.02, 1.35), node.transform * Vector3(0.78, 0.02, 1.35)]
    if not skid_last.has(key):
        skid_last[key] = now
        return
    var before: Array = skid_last[key]
    var length: float = (now[0] - before[0]).length()
    if length < 0.7:
        return
    if length < 12.0:
        for i in 2:
            var from: Vector3 = before[i]
            var to: Vector3 = now[i]
            var basis_value := Basis.looking_at(to - from, Vector3.UP) * Basis.from_scale(Vector3(1, 1, from.distance_to(to) + 0.15))
            skids.set_instance_transform(skid_next, Transform3D(basis_value, (from + to) / 2.0))
            skid_next = (skid_next + 1) % skids.instance_count
    skid_last[key] = now

func _rail(delta: float) -> void:
    var limit: float = 9.35 - SIZES[NetworkManager.car_id][1] / 2.0
    var side := signf(lane)
    if absf(lane) > limit:
        var push := maxf(speed / 3.6 * sin(heading) * side, 0.0)
        lane = side * limit
        heading = -side * 0.05
        if not on_rail:
            var strength := clampf(push / 14.0, 0.2, 1.0)
            speed *= 1.0 - 0.18 * strength
            _impact(_point(distance, side * 9.35, 0.6), strength)
        else:
            # raspando: perde um pouco, mas nunca trava
            speed = maxf(speed - 35.0 * delta, minf(speed, 80.0))
            if speed > 90.0 and not sparks.emitting:
                sparks.position = _point(distance, side * 9.35, 0.5)
                sparks.restart()
        on_rail = true
    elif absf(lane) < limit - 0.25:
        on_rail = false

func _make_engine() -> AudioStreamWAV:
    var rate := 22050
    var data := PackedByteArray()
    data.resize(rate * 2)
    var rng := RandomNumberGenerator.new()
    rng.seed = 3
    var noise := 0.0
    for i in rate:
        var t := float(i) / rate
        var x := 0.0
        for k in range(1, 9):
            x += sin(TAU * 56.0 * k * t + k * k) / k
        x += 0.6 * sin(TAU * 28.0 * t)
        noise = lerpf(noise, rng.randf_range(-1.0, 1.0), 0.2)
        x = tanh((x + noise * 0.8) * (1.0 + 0.3 * sin(TAU * 28.0 * t)))
        data.encode_s16(i * 2, int(x * 22000.0))
    var wav := AudioStreamWAV.new()
    wav.format = AudioStreamWAV.FORMAT_16_BITS
    wav.mix_rate = rate
    wav.data = data
    wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
    wav.loop_end = rate
    return wav

# o tom sobe dentro de cada marcha e cai na troca
func _rpm(kmh: float) -> float:
    var gear := mini(int(kmh / 70.0), 5)
    return 0.8 + minf((kmh - gear * 70.0) / 70.0, 1.0) * 0.8 + gear * 0.13 + clampf((kmh - 420.0) / 900.0, 0.0, 0.5)

func _car_sound(node: Node3D, kmh: float, on: bool, delta: float) -> void:
    var player := node.get_node_or_null("Engine") as AudioStreamPlayer3D
    if player == null:
        player = AudioStreamPlayer3D.new()
        player.name = "Engine"
        player.stream = engine_sound
        player.unit_size = 6.0
        player.max_distance = 70.0
        node.add_child(player)
        player.play()
    var far := node.position.distance_squared_to(car.position) > 3600.0
    player.stream_paused = far
    if far:
        return
    var level := move_toward(float(node.get_meta("level", 0.0)), 1.0 if on else 0.0, 6.0 * delta)
    node.set_meta("level", level)
    player.volume_db = linear_to_db(maxf(level * 0.7, 0.0001))
    player.pitch_scale = _rpm(kmh)

func _update_sounds(delta: float) -> void:
    var racing := started and not menu.visible and not finished
    var pressing := racing and (_held("gas") or _held("nitro") or Input.is_action_pressed("accelerate"))
    my_level = move_toward(my_level, 1.0 if pressing else 0.0, 7.0 * delta)
    my_engine.volume_db = linear_to_db(maxf(my_level * 0.55, 0.0001))
    my_engine.pitch_scale = _rpm(speed)
    for bot in bots:
        _car_sound(bot["node"], bot["speed"], racing and bot["speed"] >= bot.get("before", 0.0) - 0.05, delta)
        bot["before"] = bot["speed"]
    for id in remote_cars:
        # o rival está acelerando se a velocidade dele não caiu no último quarto de segundo
        var node: Node3D = remote_cars[id]
        var kmh := float(NetworkManager.players.get(id, {}).get("speed", 0.0))
        var wait := float(node.get_meta("wait", 0.0)) - delta
        if wait <= 0.0:
            node.set_meta("gas", kmh > 10.0 and kmh >= float(node.get_meta("old", 0.0)) - 1.0)
            node.set_meta("old", kmh)
            wait = 0.25
        node.set_meta("wait", wait)
        _car_sound(node, kmh, bool(node.get_meta("gas", false)), delta)

func _model_of(file: String) -> PackedScene:
    if not models.has(file):
        models[file] = load("res://assets/cars/%s.glb" % file)
    return models[file]

func _build_car(id: int, color: int) -> Node3D:
    var info: Array = NetworkManager.CARS[id]
    var root := Node3D.new()
    var model: Node3D = _model_of(info[0]).instantiate()
    root.add_child(model)
    if color > 0:
        if paint_shader == null:
            paint_shader = Shader.new()
            paint_shader.code = PAINT
        for node in model.find_children("*", "MeshInstance3D", true, false):
            var mi := node as MeshInstance3D
            for i in mi.mesh.get_surface_count():
                var old := mi.mesh.surface_get_material(i) as BaseMaterial3D
                if old and old.resource_name.begins_with("Body"):
                    var paint := ShaderMaterial.new()
                    paint.shader = paint_shader
                    paint.set_shader_parameter("albedo_tex", old.albedo_texture)
                    paint.set_shader_parameter("tint", COLORS[color])
                    paint.set_shader_parameter("ref_value", info[2])
                    mi.set_surface_override_material(i, paint)
                elif old and old.resource_name == "Paint":
                    var solid := old.duplicate() as BaseMaterial3D
                    solid.albedo_color = COLORS[color]
                    mi.set_surface_override_material(i, solid)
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
    nitro_label = _label("", 26, Vector2(38, 122))
    pos_label = _label("", 30, Vector2(v.x - 260, 68))
    warn_label = _label("", 40, Vector2(v.x / 2.0 - 160, 146))
    warn_label.add_theme_color_override("font_color", Color(1.0, 0.75, 0.1))
    _pad("nitro", "NITRO", Rect2(v.x - 420, v.y - 360, 160, 150))
    _pad("left", "◀", Rect2(40, v.y - 210, 180, 170))
    _pad("right", "▶", Rect2(250, v.y - 210, 180, 170))
    _pad("brake", "FREIO", Rect2(v.x - 420, v.y - 190, 160, 150))
    _pad("gas", "ACELERA", Rect2(v.x - 230, v.y - 260, 190, 220))
    menu = Control.new()
    menu.set_script(load("res://scripts/menu.gd"))
    menu.set("game", self)
    hud.add_child(menu)
    menu_light = OmniLight3D.new()
    menu_light.light_color = Color(0.85, 0.9, 1.0)
    menu_light.light_energy = 2.2
    menu_light.omni_range = 11.0
    add_child(menu_light)

func apply_quality() -> void:
    quality = 2
    var view := get_viewport()
    view.scaling_3d_scale = 0.8
    view.msaa_3d = Viewport.MSAA_DISABLED
    Engine.max_fps = 60

func _thin(node: MultiMeshInstance3D) -> void:
    node.multimesh.visible_instance_count = int(node.multimesh.instance_count * [0.3, 0.4, 0.5][quality])

func _rename(value: String) -> void:
    var clean := value.strip_edges()
    NetworkManager.player_name = clean if not clean.is_empty() else "Piloto"
    _save_garage()

func _save_garage() -> void:
    var cfg := ConfigFile.new()
    cfg.set_value("g", "car", NetworkManager.car_id)
    cfg.set_value("g", "color", NetworkManager.color_id)
    cfg.set_value("g", "name", NetworkManager.player_name)
    cfg.set_value("g", "quality", quality)
    cfg.save("user://garage.cfg")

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

func _show_menu() -> void:
    _save_record()
    if is_instance_valid(ghost):
        ghost.queue_free()
    car.show()
    menu.home()
    distance = maxf(distance, 0.0)
    lane = 0.0
    heading = 0.0
    steer = 0.0
    _spawn_bots(0)
    menu.show()
    for p in pads.values():
        p.hide()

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

func load_options() -> void:
    var cfg := ConfigFile.new()
    cfg.load("user://options.cfg")
    use_wheel = bool(cfg.get_value("o", "wheel", false))
    assist = bool(cfg.get_value("o", "assist", false))

func set_option(key: String, on: bool) -> void:
    if key == "wheel":
        use_wheel = on
    else:
        assist = on
    var cfg := ConfigFile.new()
    cfg.set_value("o", "wheel", use_wheel)
    cfg.set_value("o", "assist", assist)
    cfg.save("user://options.cfg")

func top_nitro() -> float:
    return 900.0 if STATS[NetworkManager.car_id][0] > 500 else NITRO_KMH

func _start_race() -> void:
    car.show()
    started = true
    finished = false
    speed = 0.0
    heading = 0.0
    steer = 0.0
    race_time = 0.0
    lap_shown = 1
    var ids: Array = NetworkManager.players.keys()
    ids.sort()
    var solo := ids.size() < 2
    var slot := (0 if free_mode else 5) if solo else maxi(ids.find(multiplayer.get_unique_id()), 0)
    _spawn_bots(7 if solo and not free_mode else 0)
    _clear_podium()
    countdown = 4.6
    lap_clock = 0.0
    last_lap = 0.0
    lap_number = 1
    lap_samples = []
    in_draft = false
    _load_record()
    slip = 0.0
    yaw_view = 0.0
    lane_view = lane
    drifting = false
    _clear_skids()
    on_rail = false
    sparks.position = _point(-30.0, 0.0, -0.4)
    sparks.restart()
    nitro = 1.0
    lane = -3.0 if slot % 2 == 0 else 3.0
    distance = -6.0 - 8.0 * floorf(slot / 2.0)
    status_label.text = "FRAGA RACING"
    if is_instance_valid(overlay):
        overlay.queue_free()
    menu.hide()
    for p in pads.values():
        p.show()
    if champ:
        _announce_lap("GP %d DE 5" % (champ["round"] + 1), Color.WHITE)

func _spawn_bots(count: int) -> void:
    for bot in bots:
        bot["node"].queue_free()
    bots.clear()
    for i in count:
        var slot := i if i < 5 else i + 1
        var model := (i + 1) % NetworkManager.CARS.size()
        var color := 1 + i % 7
        var node := _build_car(model, color)
        for mesh in node.find_children("*", "MeshInstance3D", true, false):
            mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        add_child(node)
        _tag(node, DRIVERS[i])
        bots.append({"node": node, "name": DRIVERS[i], "car": model, "color": color, "time": 0.0, "distance": -6.0 - 8.0 * floorf(slot / 2.0), "lane": -3.0 if slot % 2 == 0 else 3.0, "speed": 0.0, "top": [290.0, 335.0, 356.0][bot_level] - i * 4.0})
        _place(node, bots[i]["distance"], bots[i]["lane"])

func _tag(node: Node3D, text_value: String) -> void:
    var l := Label3D.new()
    l.text = text_value
    l.font_size = 56
    l.outline_size = 14
    l.pixel_size = 0.006
    l.position.y = 2.3
    l.visibility_range_begin = 11.0
    l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
    l.visibility_range_end = 70.0
    node.add_child(l)

func current_lap() -> int:
    return clampi(int(floorf(distance / LAP)) + 1, 1, total_laps)

func standings() -> Array:
    var list: Array = []
    if NetworkManager.players.size() > 1:
        for id in NetworkManager.players:
            var p: Dictionary = NetworkManager.players[id]
            var me: bool = id == multiplayer.get_unique_id()
            list.append({"name": p["name"], "me": me, "dist": distance if me else p["distance"], "time": p["finish_time"] if p["finished"] else 0.0, "car": p["car"], "color": p["color"]})
    else:
        list.append({"name": NetworkManager.player_name, "me": true, "dist": distance, "time": race_time if finished else 0.0, "car": NetworkManager.car_id, "color": NetworkManager.color_id})
        for bot in bots:
            list.append({"name": bot["name"], "me": false, "dist": bot["distance"], "time": bot["time"], "car": bot["car"], "color": bot["color"]})
    list.sort_custom(_ahead)
    return list

func _ahead(a: Dictionary, b: Dictionary) -> bool:
    if a["time"] > 0.0 or b["time"] > 0.0:
        return a["time"] > 0.0 and (b["time"] <= 0.0 or a["time"] < b["time"])
    return a["dist"] > b["dist"]

func restart_race() -> void:
    _start_race()

func quit_race() -> void:
    started = false
    finished = false
    speed = 0.0
    countdown = -1.0
    champ = {}
    if is_instance_valid(banner):
        banner.queue_free()
    NetworkManager.close_session()
    if is_instance_valid(lobby):
        lobby.queue_free()
    _clear_podium()
    _show_menu()

func start_championship(laps: Array, level: int) -> void:
    NetworkManager.close_session()
    bot_level = level
    free_mode = false
    champ = {"round": 0, "laps": laps, "points": {}}
    _race_round()

func start_free() -> void:
    NetworkManager.close_session()
    champ = {}
    free_mode = true
    total_laps = 99
    _load_and_start(5)

func start_quick(id: int, laps: int, level: int) -> void:
    NetworkManager.close_session()
    free_mode = false
    champ = {}
    bot_level = level
    total_laps = laps
    _load_and_start(id)

# mostra "carregando" antes de montar a pista, para não parecer travado
func _load_and_start(id: int) -> void:
    _clear_podium()
    if worlds.has(id):
        _load_track(id)
    else:
        load_bar = ui.loading(GP_NAMES[id], total_laps, id)
        stepping = true
        await get_tree().process_frame
        await _load_track(id)
        stepping = false
        ui.clear()
    _start_race()

func _race_round() -> void:
    total_laps = champ["laps"][champ["round"]]
    _load_and_start(champ["round"])

func _clear_podium() -> void:
    for node in podium_nodes:
        node.queue_free()
    podium_nodes.clear()
    if ui:
        ui.clear()

# pódio 3D montado na reta, com os carros dos três primeiros
func _build_podium(top: Array) -> void:
    _spawn_bots(0)
    car.hide()
    var base := Node3D.new()
    add_child(base)
    base.position = _point(30.0, 0.0, 0.0)
    base.rotation.y = _yaw(30.0)
    podium_nodes.append(base)
    var spots := [0.0, 4.6, -4.6]
    var heights := [1.9, 1.3, 0.9]
    var medals := [Color(1.0, 0.68, 0.05), Color(0.72, 0.76, 0.85), Color(0.72, 0.36, 0.1)]
    _part(base, _cone(8.4, 8.6, 0.16, 48), Vector3(0, 0.08, 0), _mat(Color(0.02, 0.025, 0.04), 0.8, 0.2))
    for i in mini(top.size(), 3):
        var x: float = spots[i]
        var high: float = heights[i]
        _part(base, _cone(2.2, 2.2, high, 40), Vector3(x, high / 2.0, 0), _mat(Color(0.05, 0.06, 0.1), 0.8, 0.22))
        _part(base, _cone(2.28, 2.28, 0.12, 40), Vector3(x, high, 0), _mat(medals[i], 0.9, 0.2))
        var number := Label3D.new()
        number.text = str(i + 1)
        number.font_size = 180
        number.pixel_size = 0.006
        number.modulate = medals[i]
        number.position = Vector3(x, high / 2.0, -2.24)
        number.rotation.y = PI
        base.add_child(number)
        var winner := _build_car(int(top[i]["car"]), int(top[i]["color"]))
        base.add_child(winner)
        winner.position = Vector3(x, high + 0.07, 0)
        winner.rotation.y = 0.45
        winner.scale = Vector3.ONE * 0.85
        winner.create_tween().set_loops().tween_property(winner, "rotation:y", TAU, 10.0).as_relative()
        Fx.beam(base, Vector3(x, high, 0), medals[i], 2.4)
    camera.fov = 62.0
    camera.position = _point(43.0, 0.0, 4.2)
    camera.look_at(_point(30.0, -3.0, 1.2))

func _bend(s: float) -> float:
    return wrapf(_yaw(s - 4.0) - _yaw(s + 4.0), -PI, PI) / 8.0

func _drive_bots(delta: float) -> void:
    var t := Time.get_ticks_msec() / 1000.0
    var grip: float = [55.0, 95.0, 140.0][bot_level]
    for i in bots.size():
        var bot: Dictionary = bots[i]
        var d: float = bot["distance"]
        var kmh: float = bot["speed"]
        # quanto mais rápido, mais longe o rival precisa olhar (e às vezes freia tarde)
        var look := 20.0 + kmh * 0.25
        var sharp := maxf(absf(_bend(d + 10.0)), maxf(absf(_bend(d + look * 0.5)), absf(_bend(d + look))))
        var safe := sqrt(grip / maxf(sharp, 0.0005)) * 3.6
        var goal: float = minf(bot["top"], safe)
        if sharp < 0.0025 and d > 150.0 and absf(_bend(d + 180.0)) < 0.004:
            goal = minf(bot["top"] + [60.0, 100.0, 140.0][bot_level], NITRO_KMH)
        if d < distance - 60.0:
            goal = minf(goal + 30.0, NITRO_KMH)
        kmh = move_toward(kmh, goal, ([42.0, 58.0, 76.0][bot_level] if goal > kmh else 150.0) * delta)
        var turn := _bend(d)
        var sliding := kmh > safe + 30.0 and absf(turn) > 0.004
        var side: float = bot["lane"]
        if sliding:
            # entrou rápido demais: escorrega para fora da curva
            side -= signf(turn) * clampf((kmh - safe) / 40.0, 0.5, 3.0) * delta
            kmh = move_toward(kmh, safe, 25.0 * delta)
        else:
            side = move_toward(side, sin(d / 70.0 + i * 1.7) * 5.0, 2.0 * delta)
        var wild := clampf((kmh - 300.0) / 200.0, 0.0, 1.0)
        side += sin(t * 6.0 + i * 2.1) * 2.2 * wild * delta
        if absf(side) > 8.2:
            side = clampf(side, -8.2, 8.2)
            if not bot.get("rail", false):
                kmh *= 0.85
            bot["rail"] = true
        else:
            bot["rail"] = false
        bot["slide"] = lerpf(bot.get("slide", 0.0), -signf(turn) * 0.45 if sliding else 0.0, minf(6.0 * delta, 1.0))
        bot["sliding"] = sliding
        bot["lane"] = side
        bot["speed"] = kmh
        bot["distance"] = d + kmh / 3.6 * delta
    _separate_bots()
    for bot in bots:
        if not finished and bot["time"] == 0.0 and bot["distance"] >= total_laps * LAP:
            bot["time"] = race_time
        bot["node"].visible = absf(wrapf(bot["distance"] - distance, -LAP / 2.0, LAP / 2.0)) < 220.0
        _place(bot["node"], bot["distance"], bot["lane"])
        bot["node"].rotation.y += bot.get("slide", 0.0)
        _skid(bot["node"], bot.get("sliding", false) and bot["node"].visible)

func _place_now() -> int:
    var place := 1
    for bot in bots:
        if bot["distance"] > distance:
            place += 1
    return place

func _announce_lap(text_value: String, color: Color) -> void:
    if is_instance_valid(banner):
        banner.queue_free()
    var v := get_viewport().get_visible_rect().size
    banner = _label(text_value, 72, Vector2(0, v.y * 0.4))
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
    _save_record()
    for p in pads.values():
        p.hide()
    await get_tree().create_timer(1.2).timeout
    if not finished:
        return
    var order := standings()
    var names: Array = order.map(func(e): return e["name"])
    var place := 1
    for i in order.size():
        if order[i]["me"]:
            place = i + 1
    _build_podium(order)
    if champ:
        for i in order.size():
            champ["points"][names[i]] = champ["points"].get(names[i], 0) + POINTS[mini(i, 14)]
        ui.results(order, place, "VER TABELA", _show_table)
    else:
        ui.results(order, place, "CONTINUAR", _after_race)

func _show_table() -> void:
    var ranking: Array = champ["points"].keys()
    ranking.sort_custom(func(a, b): return champ["points"][a] > champ["points"][b])
    var rows: Array = ranking.map(func(n): return [n, "%d pts" % champ["points"][n], n == NetworkManager.player_name])
    var box: VBoxContainer = ui.page(0.94)
    ui.table(box, "CLASSIFICAÇÃO  •  GP %d DE 5" % (champ["round"] + 1), rows)
    var last: bool = champ["round"] >= 4
    ui.button("VER CAMPEÕES" if last else "PRÓXIMA CORRIDA", box, _champions.bind(ranking) if last else _next_round, 640)

func _next_round() -> void:
    champ["round"] += 1
    _race_round()

func _champions(ranking: Array) -> void:
    var who: String = ranking[0]
    var index := DRIVERS.find(who)
    var model: int = NetworkManager.car_id if index < 0 else (index + 1) % NetworkManager.CARS.size()
    var color: int = NetworkManager.color_id if index < 0 else 1 + index % 7
    _clear_podium()
    car.hide()
    var base := Node3D.new()
    add_child(base)
    base.position = _point(30.0, 0.0, 0.0)
    base.rotation.y = _yaw(30.0)
    podium_nodes.append(base)
    var gold := _mat(Color(1.0, 0.68, 0.12), 1.0, 0.22)
    _part(base, _cone(4.2, 4.0, 0.5, 40), Vector3(0, 0.25, 0), _mat(Color(0.04, 0.04, 0.06), 0.8, 0.2))
    _part(base, _cone(4.4, 4.4, 0.12, 40), Vector3(0, 0.08, 0), gold)
    var winner := _build_car(model, color)
    base.add_child(winner)
    winner.position = Vector3(0, 0.5, 0)
    Fx.beam(base, Vector3(0, 0.5, 0), Color(1.0, 0.92, 0.7), 3.8)
    Fx.beam(base, Vector3(-4.0, 0.0, 4.0), Color(1.0, 0.75, 0.2), 1.4)
    winner.create_tween().set_loops().tween_property(winner, "rotation:y", TAU, 10.0).as_relative()
    # troféu
    var cup := Node3D.new()
    base.add_child(cup)
    cup.position = Vector3(-4.0, 0.0, 4.0)
    _part(cup, _cone(0.6, 0.45, 0.5, 24), Vector3(0, 0.25, 0), _mat(Color(0.05, 0.03, 0.02), 0.3, 0.3))
    _part(cup, _cone(0.14, 0.14, 0.7, 16), Vector3(0, 0.85, 0), gold)
    _part(cup, _cone(0.22, 0.75, 1.0, 28), Vector3(0, 1.7, 0), gold)
    for x in [-0.66, 0.66]:
        var ring := TorusMesh.new()
        ring.inner_radius = 0.22
        ring.outer_radius = 0.32
        _part(cup, ring, Vector3(x, 1.8, 0), gold).rotation.x = PI / 2.0
    cup.create_tween().set_loops().tween_property(cup, "rotation:y", TAU, 6.0).as_relative()
    camera.fov = 52.0
    camera.position = _point(41.0, -1.0, 4.0)
    camera.look_at(_point(29.0, 0.6, 1.2))
    ui.champion(who, int(champ["points"][who]), "VOLTAR AO MENU", quit_race)

func _part(parent: Node3D, mesh: Mesh, pos: Vector3, mat: Material) -> MeshInstance3D:
    var mi := MeshInstance3D.new()
    mi.mesh = mesh
    mi.position = pos
    mi.material_override = mat
    parent.add_child(mi)
    return mi

func _after_race() -> void:
    _clear_podium()
    started = false
    finished = false
    speed = 0.0
    car.show()
    if is_instance_valid(lobby):
        lobby.show()
    else:
        _show_menu()

func _open_garage() -> void:
    menu.hide()
    car.hide()
    garage = Control.new()
    garage.set_script(load("res://scripts/garage.gd"))
    garage.set("game", self)
    hud.add_child(garage)

func _close_garage() -> void:
    _save_garage()
    garage.set_process(false)
    garage.queue_free()
    _clear_podium()
    camera.far = 1300.0
    car.queue_free()
    car = _build_car(NetworkManager.car_id, NetworkManager.color_id)
    add_child(car)
    _setup_wheels()
    _place(car, distance, lane)
    _show_menu()

func _on_net_start(laps: int) -> void:
    if is_instance_valid(lobby):
        lobby.hide()
    champ = {}
    free_mode = false
    _load_track(0)
    total_laps = laps
    _start_race()

func _open_multiplayer() -> void:
    NetworkManager.laps = total_laps
    _spawn_bots(0)
    menu.hide()
    lobby = Control.new()
    lobby.set_script(load("res://scripts/multiplayer_lobby.gd"))
    hud.add_child(lobby)
    lobby.tree_exited.connect(_show_menu)

func _process(delta: float) -> void:
    var left := (not use_wheel and _held("left")) or Input.is_action_pressed("steer_left")
    var right := (not use_wheel and _held("right")) or Input.is_action_pressed("steer_right")
    var gas := _held("gas") or Input.is_action_pressed("accelerate")
    var brake := _held("brake") or Input.is_action_pressed("brake")
    visual.tick(delta, brake)
    var v := speed / 3.6
    var driving := started and not finished and not menu.visible and not is_instance_valid(garage)
    wheel.visible = driving and use_wheel
    pads["left"].visible = driving and not use_wheel
    pads["right"].visible = driving and not use_wheel
    if countdown > -1.0:
        countdown -= delta
    var go := countdown <= 0.0
    gas = gas and go
    if started:
        var input := float(right) - float(left)
        if use_wheel and absf(wheel.value) > 0.04:
            input = wheel.value
        steer = move_toward(steer, input, (9.0 if use_wheel else 3.0 if input != 0.0 else 5.0) * delta)
        drifting = brake and absf(steer) > 0.25 and speed > 60.0 and not finished
        boosting = go and _held("nitro") and nitro > 0.0 and not finished
        if boosting:
            nitro = maxf(nitro - delta / 3.0, 0.0)
            speed = move_toward(speed, top_nitro(), (80.0 if top_nitro() < 600.0 else 130.0) * delta)
        else:
            nitro = minf(nitro + delta / (4.0 if drifting else 14.0), 1.0)
        if boosting:
            pass
        elif drifting:
            speed = move_toward(speed, 60.0, 55.0 * delta)
        elif finished or brake:
            speed = move_toward(speed, 0.0, maxf(150.0, speed * 0.45) * delta)
        elif gas:
            var pull := 62.0 if speed < 120.0 else 36.0 if speed < 230.0 else 20.0 if speed < 320.0 else 12.0
            var top: float = STATS[NetworkManager.car_id][0]
            speed = move_toward(speed, top, ((maxf(pull, 45.0) if top > 500.0 and speed > 230.0 else pull) * STATS[NetworkManager.car_id][1] if speed < top else 40.0) * delta)
        else:
            speed = move_toward(speed, 0.0, 28.0 * delta)
        v = speed / 3.6
        var bend := wrapf(_yaw(distance - 4.0) - _yaw(distance + 4.0), -PI, PI) / 8.0
        var turn: float = STATS[NetworkManager.car_id][2] * (0.85 if track_id == 2 else 1.0) * steer * 1.8 * clampf(v / 10.0, 0.0, 1.0) * (1.0 - 0.45 * minf(v / 64.0, 1.2))
        var wild := clampf((speed - 260.0) / 140.0, 0.0, 1.0)
        var t := Time.get_ticks_msec() / 1000.0
        heading += (turn * (1.0 + 0.5 * wild + (1.0 if drifting else 0.0)) - bend * v * 0.55) * delta
        heading += (sin(t * 6.7) + sin(t * 11.3)) * 0.09 * wild * wild * delta
        if input == 0.0:
            heading = move_toward(heading, -bend * v * 0.15, 0.22 * delta)
        # o limite muda aos poucos, para o carro não "pular" ao sair do drift
        var limit := 0.8 if drifting else lerpf(0.7, 0.3, clampf(v / 80.0, 0.0, 1.0))
        limit = minf(limit, 30.0 / maxf(v, 1.0))
        turn_limit = move_toward(turn_limit, limit, 0.5 * delta)
        if absf(heading) > turn_limit:
            heading = move_toward(heading, signf(heading) * turn_limit, 1.2 * delta)
        # assistente, como no F1: segura a curva, freia antes e afasta da barreira
        if assist and not drifting and not finished:
            heading += bend * v * 0.45 * delta
            if absf(input) < 0.1:
                heading = move_toward(heading, 0.0, 0.9 * delta)
            if absf(lane) > 5.5 and heading * lane > 0.0:
                heading = move_toward(heading, -signf(lane) * 0.06, 1.6 * delta)
            var sharp := maxf(absf(_bend(distance + 20.0)), absf(_bend(distance + 20.0 + speed * 0.3)))
            var safe := sqrt(110.0 / maxf(sharp, 0.0005)) * 3.6
            if speed > safe + 15.0:
                speed = move_toward(speed, safe, 140.0 * delta)
        lane += v * sin(heading) * delta
        distance += v * cos(heading) * delta
        hit_wait -= delta
        if go:
            _drive_bots(delta)
        _check_cars()
        if go and not finished:
            _laps_and_ghost(delta)
            _draft(delta, gas)
        _rail(delta)
        var ahead := wrapf(_yaw(distance + 25.0) - _yaw(distance + 25.0 + speed * 0.3), -PI, PI)
        warn_label.text = ("CURVA À DIREITA ▶▶" if ahead > 0.0 else "◀◀ CURVA À ESQUERDA") if absf(ahead) > 0.8 and speed > 170.0 else ""
        NetworkManager.submit_state(distance, lane, speed)
        if not finished and go:
            race_time += delta
            if distance >= total_laps * LAP:
                _finish()
        var lap := clampi(int(floorf(distance / LAP)) + 1, 1, total_laps)
        laps_label.text = "VOLTA %d/%d" % [lap, total_laps]
        if lap > lap_shown and not finished:
            lap_shown = lap
            var last := lap == total_laps
            var message := "ÚLTIMA VOLTA!" if last else "VOLTA %d" % lap if free_mode else "VOLTA %d/%d" % [lap, total_laps]
            var tone := Color(1.0, 0.82, 0.15) if last else Color.WHITE
            if new_record and record_track == track_id:
                message = "NOVO RECORDE!"
                tone = Color(0.75, 0.5, 1.0)
            new_record = false
            _announce_lap(message, tone)
    slip = lerpf(slip, steer * 0.55 if drifting else 0.0, 1.0 - exp(-4.0 * delta))
    yaw_view = lerpf(yaw_view, -(heading * 1.15 + slip), 1.0 - exp(-12.0 * delta))
    lane_view = lerpf(lane_view, lane, 1.0 - exp(-18.0 * delta))
    _place(car, distance, lane_view)
    car.rotation.y += yaw_view
    car.rotation.z = lerpf(car.rotation.z, steer * minf(v / 64.0, 1.4) * 0.07, 8.0 * delta)
    _turn_wheels(v, delta)
    _skid(car, started and drifting and not finished)
    smoke.emitting = false
    smoke.position = car.transform * Vector3(0.0, 0.2, 1.5)
    # tranco da batida: a carroceria balança e volta ao normal
    var wobble := sin(Time.get_ticks_msec() / 28.0) * jolt
    car.rotation.z += wobble * 0.09
    car.rotation.y += wobble * 0.05
    jolt = move_toward(jolt, 0.0, 2.6 * delta)
    var target := _point(distance - 7.5, lane * 0.85, 2.9)
    var look := _point(distance + 8.0, lane * 0.7, 0.9)
    if (menu.visible or is_instance_valid(garage)) and not finished:
        var sway := sin(Time.get_ticks_msec() / 2600.0) * 0.7
        target = _point(distance + 5.6, lane - 1.6 + sway, 1.5)
        look = _point(distance, lane + 1.4, -0.45)
    var fast := clampf((speed - 180.0) / 220.0 + (0.35 if boosting else 0.0), 0.0, 1.0)
    if not podium_nodes.is_empty():
        pass
    elif started and not menu.visible:
        cam_lane = lerpf(cam_lane, lane, 1.0 - exp(-7.0 * delta))
        camera.position = _point(distance - 5.8, cam_lane * 0.9, 2.4 - 0.35 * fast)
    else:
        camera.position = camera.position.lerp(target, 1.0 - exp(-12.0 * delta))
    camera.position += Vector3(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0), 0.0) * 0.18 * shake * shake
    shake = move_toward(shake, 0.0, 2.8 * delta)
    if podium_nodes.is_empty():
        camera.look_at(look)
    # acima de 330 km/h a tela treme
    var over := clampf((speed - 330.0) / 170.0, 0.0, 1.0) if started and not finished and podium_nodes.is_empty() and not menu.visible else 0.0
    camera.h_offset = 0.0
    camera.v_offset = 0.0
    if podium_nodes.is_empty():
        camera.fov = lerpf(camera.fov, 68.0 + 22.0 * fast, 4.0 * delta)
    speed_label.modulate = Color.WHITE.lerp(Color(1.0, 0.2, 0.1), clampf((speed - 260.0) / 100.0, 0.0, 1.0))
    _move_remote_cars(delta)
    _update_sounds(delta)
    var showroom := menu.visible or is_instance_valid(garage)
    menu_light.visible = showroom
    menu_light.position = _point(distance + 3.0, lane - 2.0, 3.0)
    for l in [speed_label, time_label, status_label, nitro_label, pos_label, warn_label, laps_label]:
        l.visible = l == warn_label and started and not showroom
    speed_label.text = "%d KM/H" % int(speed)
    time_label.text = "%02d:%05.2f" % [int(race_time / 60.0), fmod(race_time, 60.0)]

func _check_cars() -> void:
    var others: Array = bots.duplicate()
    for id in remote_cars:
        var data: Dictionary = NetworkManager.players.get(id, {}).duplicate()
        data["distance"] = remote_cars[id].get_meta("s", data.get("distance", 0.0))
        data["remote"] = true
        others.append(data)
    var mine: Array = SIZES[NetworkManager.car_id]
    for other in others:
        var size: Array = SIZES[int(other.get("car", 0))]
        var gap := wrapf(float(other.get("distance", 0.0)) - distance, -LAP / 2.0, LAP / 2.0)
        var side := float(other.get("lane", 0.0)) - lane
        var deep_l: float = (mine[0] + size[0]) / 2.0 - absf(gap)
        var deep_w: float = (mine[1] + size[1]) / 2.0 + 0.1 - absf(side)
        if deep_l <= 0.0 or deep_w <= 0.0:
            continue
        var remote: bool = other.has("remote")
        var theirs := float(other.get("speed", 0.0))
        var point := _point(distance + gap / 2.0, lane + side / 2.0, 0.7)
        var strength := 0.3
        if deep_w < deep_l:
            # lado a lado: os dois se afastam
            var away := 1.0 if side >= 0.0 else -1.0
            lane -= away * deep_w * (0.6 if remote else 0.5)
            if not remote:
                other["lane"] += away * deep_w * 0.5
            heading = -away * 0.04
            if hit_wait <= 0.0:
                speed = maxf(speed - 8.0, minf(speed, 60.0))
        elif gap > 0.0:
            # bati na traseira
            distance -= deep_l
            var diff := maxf(speed - theirs, 0.0)
            strength = clampf(diff / 90.0, 0.25, 1.0)
            speed = maxf(speed - diff * 0.85 - 3.0 * strength, minf(speed, 50.0))
            if not remote:
                other["speed"] += diff * 0.4
        else:
            # bateram na minha traseira
            var diff := maxf(theirs - speed, 0.0)
            strength = clampf(diff / 90.0, 0.2, 0.8)
            if remote:
                distance += deep_l * 0.5
            else:
                other["distance"] -= deep_l
                other["speed"] = minf(theirs, speed * 0.95)
            speed = minf(speed + diff * 0.2, maxf(speed, top_nitro()))
        _impact(point, strength)

# os adversários também não se atravessam
func _separate_bots() -> void:
    for i in bots.size():
        for j in range(i + 1, bots.size()):
            var a: Dictionary = bots[i]
            var b: Dictionary = bots[j]
            var gap: float = b["distance"] - a["distance"]
            var side: float = b["lane"] - a["lane"]
            if absf(gap) < 4.6 and absf(side) < 2.1:
                var away := 1.0 if side >= 0.0 else -1.0
                var push := (2.1 - absf(side)) / 2.0
                a["lane"] = clampf(a["lane"] - away * push, -8.0, 8.0)
                b["lane"] = clampf(b["lane"] + away * push, -8.0, 8.0)

func _move_remote_cars(delta: float) -> void:
    for id in remote_cars:
        var data: Dictionary = NetworkManager.players.get(id, {})
        var real := float(data.get("distance", 0.0))
        var s_now: float = remote_cars[id].get_meta("s", real)
        s_now += float(data.get("speed", 0.0)) / 3.6 * delta
        s_now = real if absf(real - s_now) > 30.0 else lerpf(s_now, real, minf(8.0 * delta, 1.0))
        remote_cars[id].set_meta("s", s_now)
        _place(remote_cars[id], s_now, float(data.get("lane", 0.0)))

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
            _tag(remote, str(data.get("name", "Piloto")))
            add_child(remote)
            remote_cars[id] = remote
    for id in remote_cars.keys():
        if not roster.has(id):
            remote_cars[id].queue_free()
            remote_cars.erase(id)

func _notification(what: int) -> void:
    if what == NOTIFICATION_WM_CLOSE_REQUEST:
        NetworkManager.close_session()
