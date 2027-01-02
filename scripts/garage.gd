extends Control
## Showroom: o carro num estúdio próprio, que gira ao arrastar o dedo.
const RED := Color(0.92, 0.06, 0.03)
var game: Node3D
var stage: Node3D
var model: Node3D
var title: Label
var cars: Array = []
var bars: Array = []
var swatches: Array = []
var turn := 2.5
var idle := 2.0

func _ready() -> void:
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    build_stage()
    var v := get_viewport_rect().size
    var menu: Control = game.menu
    menu.block(Rect2(36, 30, 10, 56), RED, self)
    menu.label("GARAGEM", 44, Vector2(62, 24), self)
    menu.button("PRONTO  ✓", Rect2(v.x - 256, 30, 220, 66), self, game._close_garage, RED)
    title = menu.label("", 52, Vector2(0, 108), self)
    title.size.x = v.x
    title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    menu.button("‹", Rect2(36, v.y * 0.4, 86, 120), self, step.bind(-1))
    menu.button("›", Rect2(v.x - 122, v.y * 0.52, 86, 120), self, step.bind(1))
    var colors: Array = game.COLORS
    var start := v.x / 2.0 - colors.size() * 37.0
    for i in colors.size():
        var b: Button = menu.button("A" if i == 0 else "", Rect2(start + i * 74.0, v.y - 176, 62, 62), self, paint.bind(i))
        swatches.append(b)
    var count: int = NetworkManager.CARS.size()
    var w := (v.x - 72.0 - (count - 1) * 8.0) / count
    for i in count:
        var b: Button = menu.button(NetworkManager.CARS[i][1], Rect2(36 + i * (w + 8.0), v.y - 96, w, 70), self, choose.bind(i))
        b.add_theme_font_size_override("font_size", 17)
        b.clip_text = true
        cars.append(b)
    var names := ["VELOCIDADE", "ACELERAÇÃO", "ADERÊNCIA"]
    for k in 3:
        menu.label(names[k], 18, Vector2(v.x - 290, 180 + k * 54), self)
        menu.block(Rect2(v.x - 290, 208 + k * 54, 230, 10), Color(1, 1, 1, 0.15), self)
        bars.append(menu.block(Rect2(v.x - 290, 208 + k * 54, 100, 10), RED, self))
    refresh()

func part(mesh: Mesh, pos: Vector3, mat: Material) -> void:
    game._part(stage, mesh, pos, mat)

func build_stage() -> void:
    stage = Node3D.new()
    game.add_child(stage)
    stage.position = Vector3(0, 300, 0)
    # entra na lista do pódio para a câmera da corrida não mexer
    game.podium_nodes.append(stage)
    var wall: StandardMaterial3D = game._mat(Color(0.012, 0.016, 0.03))
    wall.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    wall.cull_mode = BaseMaterial3D.CULL_DISABLED
    part(game._cone(16.0, 16.0, 24.0, 48), Vector3(0, 6, 0), wall)
    part(game._cone(16.0, 16.0, 0.1, 48), Vector3(0, -0.45, 0), game._mat(Color(0.025, 0.03, 0.045), 0.7, 0.3))
    part(game._cone(3.6, 3.4, 0.3, 64), Vector3(0, -0.15, 0), game._mat(Color(0.07, 0.08, 0.11), 0.9, 0.18))
    var neon: StandardMaterial3D = game._mat(RED)
    neon.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    part(game._cone(3.72, 3.72, 0.05, 64), Vector3(0, -0.24, 0), neon)
    var white: StandardMaterial3D = game._mat(Color(0.8, 0.86, 1.0))
    white.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    for i in 7:
        var bar := BoxMesh.new()
        bar.size = Vector3(0.12, 5.0, 0.12)
        var a := PI + (i - 3) * 0.32
        part(bar, Vector3(sin(a) * 12.0, 2.4, cos(a) * 12.0), neon if i % 3 == 0 else white)
    for x in [-4.0, 4.0]:
        var lamp := OmniLight3D.new()
        lamp.position = Vector3(x, 3.0, 2.5)
        lamp.omni_range = 9.0
        lamp.light_energy = 1.6
        stage.add_child(lamp)

func _process(delta: float) -> void:
    idle += delta
    if idle > 2.0:
        turn += delta * 0.35
    if is_instance_valid(model):
        model.rotation.y = turn
    game.camera.far = 60.0
    game.camera.fov = 42.0
    game.camera.position = stage.position + Vector3(0, 2.0, 7.6)
    game.camera.look_at(stage.position + Vector3(0, -0.15, 0))

func _gui_input(event: InputEvent) -> void:
    if event is InputEventMouseMotion and event.button_mask != 0:
        turn += event.relative.x * 0.008
        idle = 0.0

func refresh() -> void:
    if is_instance_valid(model):
        model.queue_free()
    model = game._build_car(NetworkManager.car_id, NetworkManager.color_id)
    stage.add_child(model)
    title.text = str(NetworkManager.CARS[NetworkManager.car_id][1]).to_upper()
    var stat: Array = game.STATS[NetworkManager.car_id]
    var values := [1.0 if stat[0] > 500 else 0.5, (stat[1] - 0.7) / 0.45, (stat[2] - 0.7) / 0.45]
    for k in bars.size():
        bars[k].size.x = 230.0 * clampf(values[k], 0.1, 1.0)
    var menu: Control = game.menu
    for i in cars.size():
        var on: bool = i == NetworkManager.car_id
        cars[i].add_theme_stylebox_override("normal", menu.box_style(RED if on else Color(0.06, 0.08, 0.13, 0.94)))
    for i in swatches.size():
        var fill: Color = Color(0.2, 0.22, 0.28) if i == 0 else game.COLORS[i]
        var width := 5 if i == NetworkManager.color_id else 1
        for state in ["normal", "hover", "pressed"]:
            swatches[i].add_theme_stylebox_override(state, menu.box_style(fill, Color.WHITE, width))

func step(dir: int) -> void:
    choose(posmod(NetworkManager.car_id + dir, NetworkManager.CARS.size()))

func choose(id: int) -> void:
    NetworkManager.car_id = id
    refresh()

func paint(id: int) -> void:
    NetworkManager.color_id = id
    refresh()
