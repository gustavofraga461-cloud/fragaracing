extends Control
## Menu principal e telas de opções.
const RED := Color(0.92, 0.06, 0.03)
const GOLD := Color(1.0, 0.82, 0.15)
const NAMES := ["GP BRASIL", "GP ITÁLIA", "GP JAPÃO", "GP ESPANHA", "GP CANADÁ", "PISTA LIVRE"]
const LEVELS := ["FÁCIL", "MÉDIO", "DIFÍCIL"]
var game: Node3D
var page: Control
var track := 0
var laps := 3
var level := 1
var cup_laps: Array = [2, 3, 3, 3, 3]
var screen_name := ""
var laps_text: Label
var cup_texts: Array = []
var maps: Dictionary = {}

func _ready() -> void:
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    home()

func box_style(color: Color, border: Color = Color(1, 1, 1, 0.12), width: int = 2) -> StyleBoxFlat:
    var s := StyleBoxFlat.new()
    s.bg_color = color
    s.border_color = border
    s.set_border_width_all(width)
    s.set_corner_radius_all(16)
    s.set_content_margin_all(12)
    return s

func label(value: String, size_px: int, pos: Vector2, parent: Node, color: Color = Color.WHITE) -> Label:
    var l := Label.new()
    l.text = value
    l.position = pos
    l.mouse_filter = Control.MOUSE_FILTER_IGNORE
    var f := FontVariation.new()
    f.base_font = ThemeDB.fallback_font
    f.variation_embolden = 0.8
    f.variation_transform = Transform2D(Vector2(1, 0), Vector2(-0.18, 1), Vector2.ZERO)
    l.add_theme_font_override("font", f)
    l.add_theme_font_size_override("font_size", size_px)
    l.add_theme_color_override("font_color", color)
    parent.add_child(l)
    return l

func button(value: String, rect: Rect2, parent: Node, action: Callable, color: Color = Color(0.06, 0.08, 0.13, 0.94), border: Color = Color(1, 1, 1, 0.14)) -> Button:
    var b := Button.new()
    b.text = value
    b.position = rect.position
    b.size = rect.size
    b.add_theme_font_size_override("font_size", 26)
    for state in ["normal", "hover", "pressed"]:
        b.add_theme_stylebox_override(state, box_style(color.lightened(0.2) if state == "pressed" else color, border))
    b.pressed.connect(action)
    parent.add_child(b)
    return b

func block(rect: Rect2, color: Color, parent: Node) -> ColorRect:
    var r := ColorRect.new()
    r.position = rect.position
    r.size = rect.size
    r.color = color
    r.mouse_filter = Control.MOUSE_FILTER_IGNORE
    parent.add_child(r)
    return r

func fresh(dim: float, fade_in: bool = true) -> Vector2:
    if is_instance_valid(page):
        page.queue_free()
    page = Control.new()
    var v := get_viewport_rect().size
    page.size = v
    add_child(page)
    if dim > 0.0:
        block(Rect2(Vector2.ZERO, v), Color(0.015, 0.02, 0.045, dim), page)
    # com a tela coberta, o 3D não precisa ser desenhado
    get_viewport().disable_3d = dim >= 1.0
    if fade_in:
        page.modulate.a = 0.0
        page.create_tween().tween_property(page, "modulate:a", 1.0, 0.18)
    return v

func home() -> void:
    screen_name = ""
    var v := fresh(0.0)
    var fade := Gradient.new()
    fade.offsets = PackedFloat32Array([0.0, 0.3, 0.55, 1.0])
    fade.colors = PackedColorArray([Color(0.01, 0.015, 0.04, 0.85), Color(0.01, 0.015, 0.04, 0.0), Color(0.01, 0.015, 0.04, 0.0), Color(0.01, 0.015, 0.04, 0.96)])
    var tex := GradientTexture2D.new()
    tex.gradient = fade
    tex.fill_to = Vector2(0, 1)
    var shade := TextureRect.new()
    shade.texture = tex
    shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    shade.size = v
    shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
    page.add_child(shade)
    block(Rect2(36, 30, 10, 112), RED, page)
    label("FRAGA", 62, Vector2(62, 18), page)
    label("RACING", 62, Vector2(62, 82), page, RED)
    var name_box := LineEdit.new()
    name_box.text = NetworkManager.player_name
    name_box.placeholder_text = "Seu nome"
    name_box.max_length = 12
    name_box.position = Vector2(v.x - 340, 34)
    name_box.size = Vector2(304, 62)
    name_box.alignment = HORIZONTAL_ALIGNMENT_CENTER
    name_box.add_theme_font_size_override("font_size", 28)
    for state in ["normal", "focus"]:
        name_box.add_theme_stylebox_override(state, box_style(Color(0.04, 0.05, 0.09, 0.9), RED))
    name_box.text_changed.connect(game._rename)
    page.add_child(name_box)
    label("PILOTO  •  toque para mudar", 16, Vector2(v.x - 322, 102), page, Color(0.8, 0.85, 0.95))
    var items := [["CORRIDA", "Escolha pista e nível", quick], ["CAMPEONATO", "5 GPs valendo pontos", cup], ["PISTA LIVRE", "Retas para acelerar", game.start_free], ["MULTIPLAYER", "Wi-Fi ou internet", game._open_multiplayer], ["GARAGEM", "Carros e cores", game._open_garage]]
    var w := (v.x - 72.0 - 4 * 14.0) / 5.0
    for i in 5:
        var pos := Vector2(36 + i * (w + 14.0), v.y - 190)
        var b := button("", Rect2(pos, Vector2(w, 150)), page, items[i][2], Color(0.75, 0.04, 0.02, 0.95) if i == 0 else Color(0.05, 0.07, 0.12, 0.93))
        block(Rect2(20, 20, 46, 6), Color.WHITE if i == 0 else RED, b)
        label(items[i][0], 26, Vector2(20, 46), b)
        label(items[i][1], 15, Vector2(20, 100), b, Color(0.85, 0.88, 0.96))
    button("⚙  OPÇÕES", Rect2(v.x - 640, 34, 280, 62), page, options)
    label("Carros: Comrade1280, Han66st e Naudaff3D (CC BY 4.0)", 14, Vector2(36, v.y - 30), page, Color(0.6, 0.65, 0.75))

func draw_map(map: Control, id: int) -> void:
    if not maps.has(id):
        maps[id] = game.curve_for(id).get_baked_points()
    var pts := PackedVector2Array()
    for p in maps[id]:
        pts.append((Vector2(p.x, p.z) + Vector2(270, 270)) / 540.0 * map.size)
    map.draw_polyline(pts, Color(1, 1, 1, 0.95), 6.0, true)
    map.draw_circle(pts[0], 8.0, RED)

func minimap(rect: Rect2, id: int, parent: Node) -> void:
    var map := Control.new()
    map.position = rect.position
    map.size = rect.size
    map.mouse_filter = Control.MOUSE_FILTER_IGNORE
    map.draw.connect(draw_map.bind(map, id))
    parent.add_child(map)

func header(title: String) -> Vector2:
    var v := fresh(1.0, screen_name != title)
    screen_name = title
    block(Rect2(36, 34, 10, 56), RED, page)
    label(title, 42, Vector2(62, 30), page)
    button("✕  VOLTAR", Rect2(v.x - 236, 30, 200, 64), page, home)
    return v

func stepper(rect: Rect2, value: String, down: Callable, up: Callable, parent: Node) -> Label:
    button("−", Rect2(rect.position, Vector2(64, rect.size.y)), parent, down)
    var l := label(value, 24, rect.position + Vector2(64, 14), parent)
    l.size.x = rect.size.x - 128
    l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    button("+", Rect2(rect.position + Vector2(rect.size.x - 64, 0), Vector2(64, rect.size.y)), parent, up)
    return l

func level_row(v: Vector2, again: Callable) -> void:
    label("NÍVEL DOS RIVAIS", 20, Vector2(36, v.y - 150), page, GOLD)
    for i in 3:
        button(LEVELS[i], Rect2(36 + i * 180, v.y - 112, 168, 72), page, set_level.bind(i, again), RED if i == level else Color(0.08, 0.1, 0.17))

func set_level(value: int, again: Callable) -> void:
    level = value
    again.call()

func quick() -> void:
    var v := header("CORRIDA RÁPIDA")
    var w := (v.x - 72.0 - 4 * 14.0) / 5.0
    for i in 5:
        var card := button("", Rect2(36 + i * (w + 14.0), 130, w, 300), page, pick_track.bind(i), Color(0.07, 0.09, 0.16), RED if i == track else Color(1, 1, 1, 0.1))
        minimap(Rect2(16, 20, w - 32, 200), i, card)
        label(NAMES[i], 22, Vector2(20, 244), card, GOLD if i == track else Color.WHITE)
    label("VOLTAS", 20, Vector2(36, 450), page, GOLD)
    laps_text = stepper(Rect2(36, 484, 300, 64), str(laps), change_laps.bind(-1), change_laps.bind(1), page)
    level_row(v, quick)
    button("LARGAR  ▶", Rect2(v.x - 376, v.y - 122, 340, 86), page, start_quick, RED)

func pick_track(id: int) -> void:
    track = id
    quick()

func change_laps(step: int) -> void:
    laps = clampi(laps + step, 1, 20)
    laps_text.text = str(laps)

func cup() -> void:
    var v := header("CAMPEONATO")
    cup_texts.clear()
    var w := (v.x - 72.0 - 4 * 14.0) / 5.0
    for i in 5:
        var card := Panel.new()
        card.position = Vector2(36 + i * (w + 14.0), 130)
        card.size = Vector2(w, 380)
        card.add_theme_stylebox_override("panel", box_style(Color(0.07, 0.09, 0.16)))
        page.add_child(card)
        label("ETAPA %d" % (i + 1), 18, Vector2(18, 14), card, RED)
        label(NAMES[i], 22, Vector2(18, 40), card)
        minimap(Rect2(16, 84, w - 32, 190), i, card)
        var value := stepper(Rect2(10, 296, w - 20, 64), "%d v." % cup_laps[i], change_cup.bind(i, -1), change_cup.bind(i, 1), card)
        cup_texts.append(value)
    level_row(v, cup)
    button("COMEÇAR  ▶", Rect2(v.x - 376, v.y - 122, 340, 86), page, start_cup, RED)

func change_cup(i: int, step: int) -> void:
    cup_laps[i] = clampi(cup_laps[i] + step, 1, 15)
    cup_texts[i].text = "%d v." % cup_laps[i]

func start_quick() -> void:
    game.start_quick(track, laps, level)
    home()

func start_cup() -> void:
    game.start_championship(cup_laps.duplicate(), level)
    home()

func options() -> void:
    var v := header("OPÇÕES")
    label("CONTROLE DE DIREÇÃO", 24, Vector2(36, 150), page, GOLD)
    choice(Vector2(36, 196), "◀ ▶  SETAS", not game.use_wheel, "wheel", false)
    choice(Vector2(356, 196), "◎  VOLANTE", game.use_wheel, "wheel", true)
    label("ASSISTENTE DE CURVA", 24, Vector2(36, 320), page, GOLD)
    choice(Vector2(36, 366), "LIGADO", game.assist, "assist", true)
    choice(Vector2(356, 366), "DESLIGADO", not game.assist, "assist", false)
    label("Ligado: freia antes das curvas, ajuda a virar e afasta da barreira.", 20, Vector2(36, 470), page, Color(0.75, 0.8, 0.92))

func choice(pos: Vector2, text_value: String, on: bool, key: String, state: bool) -> void:
    button(text_value, Rect2(pos, Vector2(300, 84)), page, pick_option.bind(key, state), RED if on else Color(0.08, 0.1, 0.17))

func pick_option(key: String, state: bool) -> void:
    game.set_option(key, state)
    options()
