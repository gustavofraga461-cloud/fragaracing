extends Control
## Interface de corrida no estilo Fórmula 1.
const RED := Color(0.9, 0.05, 0.03)
var game: Node3D
var screen: Control
var pause_button: Button
var tower: Array = []
var font: Font
var wait := 0.0

func _ready() -> void:
    process_mode = Node.PROCESS_MODE_ALWAYS
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    mouse_filter = Control.MOUSE_FILTER_IGNORE
    font = ThemeDB.fallback_font
    pause_button = button("II", self, open_pause, 70)
    pause_button.position = Vector2(get_viewport_rect().size.x - 96, 20)

func style(color: Color, radius: int = 12) -> StyleBoxFlat:
    var s := StyleBoxFlat.new()
    s.bg_color = color
    s.set_corner_radius_all(radius)
    s.set_content_margin_all(12)
    return s

func button(text_value: String, parent: Node, action: Callable, width: int) -> Button:
    var b := Button.new()
    b.text = text_value
    b.custom_minimum_size = Vector2(width, 66)
    b.add_theme_font_size_override("font_size", 26)
    for state in ["normal", "hover", "pressed"]:
        b.add_theme_stylebox_override(state, style(RED.lightened(0.25) if state == "pressed" else RED))
    b.pressed.connect(action)
    parent.add_child(b)
    return b

func text(value: String, size_px: int, parent: Node, color: Color = Color.WHITE) -> Label:
    var l := Label.new()
    l.text = value
    l.add_theme_font_size_override("font_size", size_px)
    l.add_theme_color_override("font_color", color)
    l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    parent.add_child(l)
    return l

func clear() -> void:
    if is_instance_valid(screen):
        screen.queue_free()

func page(alpha: float) -> VBoxContainer:
    clear()
    screen = ColorRect.new()
    (screen as ColorRect).color = Color(0.015, 0.02, 0.04, alpha)
    screen.size = get_viewport_rect().size
    add_child(screen)
    var center := CenterContainer.new()
    center.size = screen.size
    screen.add_child(center)
    var box := VBoxContainer.new()
    box.add_theme_constant_override("separation", 10)
    center.add_child(box)
    return box

func _process(delta: float) -> void:
    var racing: bool = game.started and not game.menu.visible and not game.finished
    pause_button.visible = racing
    wait -= delta
    if wait <= 0.0:
        wait = 0.2
        tower = game.standings() if racing else []
    queue_redraw()

func panel(rect: Rect2, color: Color = Color(0.02, 0.03, 0.06, 0.78)) -> void:
    draw_style_box(style(color), rect)

func write(pos: Vector2, value: String, size_px: int, color: Color = Color.WHITE, width: float = -1.0, align: int = HORIZONTAL_ALIGNMENT_LEFT) -> void:
    draw_string(font, pos, value, align, width, size_px, color)

func _draw() -> void:
    if not (game.started and not game.menu.visible and not game.finished):
        return
    var v := get_viewport_rect().size
    var mine := 0
    for i in tower.size():
        if tower[i]["me"]:
            mine = i
    # torre de posições
    var rows: Array = range(mini(tower.size(), 5))
    if mine >= 5:
        rows[4] = mine
    panel(Rect2(18, 16, 270, 46 + rows.size() * 30))
    draw_rect(Rect2(18, 52, 270, 3), RED)
    write(Vector2(32, 44), "VOLTA %d/%d" % [game.current_lap(), game.total_laps], 24)
    for k in rows.size():
        var i: int = rows[k]
        var y := 82 + k * 30
        if i == mine:
            draw_rect(Rect2(22, y - 22, 262, 28), Color(0.9, 0.05, 0.03, 0.55))
        write(Vector2(32, y), str(i + 1), 20)
        write(Vector2(66, y), str(tower[i]["name"]), 20)
        var gap: float = tower[0]["dist"] - tower[i]["dist"]
        write(Vector2(180, y), "LÍDER" if i == 0 else "+%d m" % int(gap), 18, Color(0.7, 0.8, 0.95), 92, HORIZONTAL_ALIGNMENT_RIGHT)
    # posição e tempo
    panel(Rect2(v.x / 2 - 130, 14, 260, 66))
    write(Vector2(v.x / 2 - 116, 58), "P%d" % (mine + 1), 36, Color(1, 0.82, 0.15))
    write(Vector2(v.x / 2 - 30, 56), "%02d:%05.2f" % [int(game.race_time / 60.0), fmod(game.race_time, 60.0)], 28)
    # velocímetro e nitro
    var c := Vector2(v.x / 2, v.y - 78)
    panel(Rect2(c.x - 140, c.y - 52, 280, 116))
    var ratio: float = game.speed / 400.0
    for i in 24:
        var lit := float(i) / 24.0 < ratio
        var col := Color(0.2, 0.9, 0.4) if i < 14 else Color(1, 0.8, 0.1) if i < 19 else RED
        draw_rect(Rect2(c.x - 122 + i * 10.2, c.y - 42, 7, 12), col if lit else Color(1, 1, 1, 0.12))
    write(Vector2(c.x - 140, c.y + 24), str(int(game.speed)), 54, Color.WHITE, 190, HORIZONTAL_ALIGNMENT_RIGHT)
    write(Vector2(c.x + 58, c.y + 22), "KM/H", 18, Color(0.65, 0.72, 0.85))
    draw_rect(Rect2(c.x - 120, c.y + 42, 240, 9), Color(1, 1, 1, 0.12))
    draw_rect(Rect2(c.x - 120, c.y + 42, 240 * game.nitro, 9), Color(0.1, 0.7, 1.0))
    # semáforo de largada
    if game.countdown > -0.8:
        var lit_count := int((4.6 - game.countdown) / 0.7) + 1
        var green: bool = game.countdown <= 0.0
        panel(Rect2(v.x / 2 - 190, v.y * 0.2, 380, 90), Color(0.02, 0.02, 0.03, 0.95))
        for i in 5:
            var on := Color(0.1, 1.0, 0.3) if green else RED if i < lit_count else Color(0.16, 0.03, 0.03)
            draw_circle(Vector2(v.x / 2 - 144 + i * 72, v.y * 0.2 + 45), 28, on)

func open_pause() -> void:
    if NetworkManager.players.size() < 2:
        get_tree().paused = true
    var box := page(0.82)
    text("PAUSA", 64, box)
    button("CONTINUAR", box, resume, 420)
    if NetworkManager.players.size() < 2:
        button("REINICIAR CORRIDA", box, _restart, 420)
    button("VOLTAR AO MENU", box, _quit, 420)

func _restart() -> void:
    resume()
    game.restart_race()

func _quit() -> void:
    resume()
    game.quit_race()

func resume() -> void:
    get_tree().paused = false
    game.touches.clear()
    clear()

func table(box: Node, title: String, rows: Array) -> void:
    text(title, 34, box, Color(1, 0.82, 0.15))
    var scroll := ScrollContainer.new()
    scroll.custom_minimum_size = Vector2(640, 440)
    box.add_child(scroll)
    var list := VBoxContainer.new()
    scroll.add_child(list)
    for i in rows.size():
        var row := PanelContainer.new()
        row.add_theme_stylebox_override("panel", style(RED if rows[i][2] else Color(0.08, 0.1, 0.17), 6))
        row.custom_minimum_size.x = 620
        list.add_child(row)
        var h := HBoxContainer.new()
        row.add_child(h)
        text("%d" % (i + 1), 22, h).custom_minimum_size.x = 60
        var n := text(str(rows[i][0]), 22, h)
        n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        n.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
        text(str(rows[i][1]), 22, h).custom_minimum_size.x = 110

## Nomes do top 3 sobre o pódio 3D.
func podium(title: String, names: Array, next_label: String, action: Callable) -> void:
    clear()
    var v := get_viewport_rect().size
    screen = Control.new()
    screen.size = v
    add_child(screen)
    var head := text(title, 54, screen, Color(1, 0.82, 0.15))
    head.size = Vector2(v.x, 70)
    head.position.y = 20
    var medals := [Color(1, 0.8, 0.1), Color(0.8, 0.83, 0.9), Color(0.85, 0.5, 0.2)]
    var spots := [0.5, 0.25, 0.75]
    for i in mini(names.size(), 3):
        var card := PanelContainer.new()
        card.add_theme_stylebox_override("panel", style(Color(0.02, 0.03, 0.06, 0.9)))
        card.custom_minimum_size.x = 250
        card.position = Vector2(v.x * spots[i] - 125, v.y + 40)
        screen.add_child(card)
        text("%dº  %s" % [i + 1, names[i]], 28, card, medals[i])
        card.create_tween().tween_property(card, "position:y", v.y * 0.68, 0.6).set_delay(0.3 + (2 - i) * 0.5).set_trans(Tween.TRANS_BACK)
    var confetti := CPUParticles2D.new()
    confetti.position = Vector2(v.x / 2, -20)
    confetti.amount = 120
    confetti.lifetime = 4.0
    confetti.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
    confetti.emission_rect_extents = Vector2(v.x / 2, 4)
    confetti.gravity = Vector2(0, 140)
    confetti.scale_amount_min = 6.0
    confetti.scale_amount_max = 12.0
    confetti.color = Color(1, 0.3, 0.2)
    confetti.hue_variation_min = -1.0
    confetti.hue_variation_max = 1.0
    screen.add_child(confetti)
    var go_on := button(next_label, screen, action, 360)
    go_on.position = Vector2(v.x / 2 - 180, v.y - 90)

func championship_setup() -> void:
    var box := page(0.94)
    text("CAMPEONATO  •  5 CORRIDAS", 40, box, Color(1, 0.82, 0.15))
    var laps: Array = [2, 3, 3, 3, 5]
    for r in 5:
        var h := HBoxContainer.new()
        box.add_child(h)
        text("GP %d" % (r + 1), 28, h).custom_minimum_size.x = 160
        var value := Label.new()
        var change := func(step: int):
            laps[r] = clampi(laps[r] + step, 1, 15)
            value.text = "%d voltas" % laps[r]
        button("−", h, change.bind(-1), 90)
        h.add_child(value)
        value.custom_minimum_size.x = 170
        value.add_theme_font_size_override("font_size", 26)
        value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        button("+", h, change.bind(1), 90)
        change.call(0)
    var actions := HBoxContainer.new()
    box.add_child(actions)
    button("VOLTAR", actions, _leave_setup, 200)
    button("COMEÇAR", actions, _begin.bind(laps), 310)

func _leave_setup() -> void:
    clear()
    game.menu.show()

func _begin(laps: Array) -> void:
    clear()
    game.start_championship(laps)
