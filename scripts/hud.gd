extends Control
## Interface de corrida no estilo Fórmula 1.
const RED := Color(0.9, 0.05, 0.03)
var game: Node3D
var screen: Control
var pause_button: Button
var tower: Array = []
var font: Font
var wait := 0.0
var map_points := PackedVector2Array()
var map_track := -1
var redraw := 0.0
var panels: Dictionary = {}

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
    box.add_theme_constant_override("separation", 8)
    center.add_child(box)
    return box

func _process(delta: float) -> void:
    var racing: bool = game.started and not game.menu.visible and not game.finished
    pause_button.visible = racing
    wait -= delta
    if wait <= 0.0:
        wait = 0.2
        tower = game.standings() if racing else []
    # a interface só precisa redesenhar 30 vezes por segundo
    redraw += delta
    if redraw >= 0.033:
        redraw = 0.0
        queue_redraw()

func panel(rect: Rect2, color: Color = Color(0.02, 0.03, 0.06, 0.78)) -> void:
    if not panels.has(color):
        panels[color] = style(color)
    draw_style_box(panels[color], rect)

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
    write(Vector2(32, 44), "VOLTA LIVRE  %d" % game.current_lap() if game.free_mode else "VOLTA %d/%d" % [game.current_lap(), game.total_laps], 24)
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
    # tempos de volta
    panel(Rect2(v.x / 2 - 130, 84, 260, 56))
    write(Vector2(v.x / 2 - 118, 106), "VOLTA  %s" % clock(game.lap_clock), 18)
    write(Vector2(v.x / 2 - 118, 130), "RECORDE  %s" % (clock(game.best_lap) if game.best_lap > 0.0 else "--:--"), 18, Color(0.75, 0.55, 1.0))
    if game.in_draft:
        write(Vector2(v.x / 2 - 60, v.y - 148), "VÁCUO ▲▲", 28, Color(0.3, 0.85, 1.0))
    minimap(Rect2(v.x - 236, 100, 210, 210))
    # velocímetro e nitro
    var c := Vector2(v.x / 2, v.y - 78)
    panel(Rect2(c.x - 140, c.y - 52, 280, 116))
    var ratio: float = game.speed / (game.STATS[NetworkManager.car_id][0] + 100.0)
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
    game._save_record()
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
    var list := VBoxContainer.new()
    box.add_child(list)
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

func _fill_screen() -> Vector2:
    clear()
    var v := get_viewport_rect().size
    screen = Control.new()
    screen.size = v
    add_child(screen)
    return v

func _rect(rect: Rect2, color: Color) -> ColorRect:
    var r := ColorRect.new()
    r.position = rect.position
    r.size = rect.size
    r.color = color
    r.mouse_filter = Control.MOUSE_FILTER_IGNORE
    screen.add_child(r)
    return r

func _burst(pos: Vector2, color: Color, amount: int, once: bool) -> CPUParticles2D:
    var p := CPUParticles2D.new()
    p.position = pos
    p.amount = amount
    p.lifetime = 2.2 if once else 4.0
    p.explosiveness = 0.95 if once else 0.0
    p.spread = 180.0 if once else 20.0
    p.direction = Vector2(0, -1) if once else Vector2(0, 1)
    p.initial_velocity_min = 90.0
    p.initial_velocity_max = 260.0
    p.gravity = Vector2(0, 160)
    p.scale_amount_min = 4.0
    p.scale_amount_max = 9.0
    p.color = color
    screen.add_child(p)
    return p

## Fim de uma corrida: título grande, nomes sobre o pódio e a classificação ao lado.
func results(order: Array, place: int, next_label: String, action: Callable) -> void:
    var v := _fill_screen()
    var gold := Color(1.0, 0.8, 0.15)
    var medals := [gold, Color(0.78, 0.82, 0.9), Color(0.85, 0.5, 0.22)]
    for edge in [0.0, v.y - 14.0]:
        for i in int(v.x / 14.0) + 1:
            _rect(Rect2(i * 14, edge, 14, 7), Color.WHITE if i % 2 == 0 else Color.BLACK)
            _rect(Rect2(i * 14, edge + 7, 14, 7), Color.BLACK if i % 2 == 0 else Color.WHITE)
    var head := PanelContainer.new()
    head.add_theme_stylebox_override("panel", style(Color(0.02, 0.03, 0.07, 0.88), 18))
    head.position = Vector2(-520, 30)
    screen.add_child(head)
    var title := VBoxContainer.new()
    head.add_child(title)
    text("BANDEIRADA FINAL", 20, title, Color(0.65, 0.75, 0.95))
    text("VITÓRIA!" if place == 1 else "PÓDIO!" if place <= 3 else "%dº LUGAR" % place, 68, title, gold if place <= 3 else Color.WHITE)
    var total: float = game.race_time
    text("  SEU TEMPO  %s  " % clock(total), 24, title)
    head.create_tween().tween_property(head, "position:x", 34.0, 0.5).set_trans(Tween.TRANS_BACK)
    # nome de cada um bem em cima do próprio carro
    var spots := [0.0, 4.6, -4.6]
    var heights := [1.9, 1.3, 0.9]
    var base: Node3D = game.podium_nodes[0]
    for i in mini(order.size(), 3):
        var at: Vector2 = game.camera.unproject_position(base.to_global(Vector3(spots[i], heights[i] + 2.2, 0)))
        var tag := PanelContainer.new()
        tag.add_theme_stylebox_override("panel", style(RED if order[i]["me"] else Color(0.02, 0.03, 0.07, 0.9), 12))
        tag.custom_minimum_size.x = 170
        tag.position = at - Vector2(85, 40)
        screen.add_child(tag)
        text(str(order[i]["name"]), 28, tag, medals[i])
        tag.modulate.a = 0.0
        tag.create_tween().tween_property(tag, "modulate:a", 1.0, 0.4).set_delay(0.4 + (2 - i) * 0.4)
    var box := VBoxContainer.new()
    box.position = Vector2(v.x + 20, 30)
    box.custom_minimum_size.x = 370
    box.add_theme_constant_override("separation", 6)
    screen.add_child(box)
    for i in order.size():
        var row := PanelContainer.new()
        var look := style(Color(0.8, 0.05, 0.03, 0.95) if order[i]["me"] else Color(0.03, 0.045, 0.09, 0.88), 8)
        look.set_content_margin_all(9)
        look.border_width_left = 8
        look.border_color = medals[i] if i < 3 else Color(0.25, 0.3, 0.42)
        row.add_theme_stylebox_override("panel", look)
        box.add_child(row)
        var line := HBoxContainer.new()
        row.add_child(line)
        text("%d" % (i + 1), 22, line, medals[i] if i < 3 else Color.WHITE).custom_minimum_size.x = 44
        var n := text(str(order[i]["name"]), 22, line)
        n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        n.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
        var time: float = order[i]["time"]
        text(clock(time) if time > 0.0 else "+%d m" % maxi(int(order[0]["dist"] - order[i]["dist"]), 0), 19, line, Color(0.72, 0.8, 0.95))
    box.create_tween().tween_property(box, "position:x", v.x - 400.0, 0.5).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
    if place <= 3:
        var rain := _burst(Vector2(v.x / 2, -10), gold, 80, false)
        rain.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
        rain.emission_rect_extents = Vector2(v.x / 2, 4)
        rain.hue_variation_min = -1.0
        rain.hue_variation_max = 1.0
    var go_on := button(next_label, screen, action, 360)
    go_on.position = Vector2(40, v.y - 100)

## Fim do campeonato: tela dourada, troféu e fogos.
func champion(who: String, points: int, next_label: String, action: Callable) -> void:
    var v := _fill_screen()
    var gold := Color(1.0, 0.8, 0.15)
    _rect(Rect2(0, 0, v.x, 210), Color(0.02, 0.015, 0.0, 0.82))
    _rect(Rect2(0, 210, v.x, 6), gold)
    _rect(Rect2(0, v.y - 120, v.x, 120), Color(0.02, 0.015, 0.0, 0.82))
    _rect(Rect2(0, v.y - 126, v.x, 6), gold)
    var lines := [["★  CAMPEÃO DA TEMPORADA  ★", 34, 16], [who.to_upper(), 92, 60], ["%d PONTOS  •  5 GPs" % points, 26, 170]]
    for data in lines:
        var l := text(data[0], data[1], screen, gold if data[1] != 92 else Color.WHITE)
        l.size.x = v.x
        l.position.y = data[2]
        l.modulate.a = 0.0
        l.create_tween().tween_property(l, "modulate:a", 1.0, 0.8).set_delay(data[2] / 200.0)
    var rain := _burst(Vector2(v.x / 2, -10), gold, 90, false)
    rain.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
    rain.emission_rect_extents = Vector2(v.x / 2, 4)
    var colors := [gold, Color(1, 0.3, 0.2), Color(0.3, 0.8, 1.0), Color.WHITE]
    for i in 4:
        _burst(Vector2(v.x * (0.12 + 0.25 * i), v.y * (0.38 if i % 2 == 0 else 0.5)), colors[i], 60, true)
    var go_on := button(next_label, screen, action, 380)
    go_on.position = Vector2(v.x / 2 - 190, v.y - 92)

## Tela de carregamento com o nome do GP e o desenho da pista.
func loading(title: String, laps: int, id: int) -> ProgressBar:
    var v := _fill_screen()
    _rect(Rect2(Vector2.ZERO, v), Color(0.015, 0.02, 0.045))
    _rect(Rect2(70, v.y * 0.3, 10, 150), RED)
    var head := text(title, 64, screen)
    head.position = Vector2(104, v.y * 0.3)
    var sub := text("PREPARANDO O CIRCUITO" if laps > 50 else "%d VOLTAS  •  PREPARANDO O CIRCUITO" % laps, 24, screen, Color(0.65, 0.75, 0.9))
    sub.position = Vector2(108, v.y * 0.3 + 100)
    game.menu.minimap(Rect2(v.x - 500, v.y * 0.18, 420, 420), id, screen)
    var bar := ProgressBar.new()
    bar.show_percentage = false
    bar.position = Vector2(70, v.y - 90)
    bar.size = Vector2(v.x - 140, 12)
    bar.add_theme_stylebox_override("background", style(Color(1, 1, 1, 0.1), 6))
    bar.add_theme_stylebox_override("fill", style(RED, 6))
    screen.add_child(bar)
    return bar

func clock(value: float) -> String:
    return "%02d:%05.2f" % [int(value / 60.0), fmod(value, 60.0)]

func spot(rect: Rect2, p: Vector3) -> Vector2:
    return rect.position + Vector2(14, 14) + (Vector2(p.x, p.z) + Vector2(265, 265)) / 530.0 * (rect.size - Vector2(28, 28))

func minimap(rect: Rect2) -> void:
    panel(rect)
    if map_track != game.track_id:
        map_track = game.track_id
        map_points = PackedVector2Array()
        for p in game.track.get_baked_points():
            map_points.append(spot(rect, p))
    draw_polyline(map_points, Color(1, 1, 1, 0.85), 4.0)
    draw_circle(map_points[0], 4.0, Color(1, 0.82, 0.15))
    for bot in game.bots:
        draw_circle(spot(rect, game._point(bot["distance"], 0.0, 0.0)), 5.0, Color(0.6, 0.7, 0.85))
    for id in game.remote_cars:
        draw_circle(spot(rect, game.remote_cars[id].position), 5.0, Color(0.3, 0.8, 1.0))
    draw_circle(spot(rect, game.car.position), 7.0, RED)
