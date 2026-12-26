extends Control
## Salas locais: quem cria anuncia a sala no Wi-Fi e os outros só tocam em ENTRAR.
const BEACON_PORT := 24561
var listener: PacketPeerUDP
var rooms: Dictionary = {}
var home: Control
var room: Control
var rooms_box: VBoxContainer
var players_box: VBoxContainer
var name_input: LineEdit
var ip_input: LineEdit
var status_label: Label
var laps_label: Label
var start_button: Button
var room_laps: Button
var redraw := 0.0

func _ready() -> void:
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    var bg := ColorRect.new()
    bg.color = Color(0.02, 0.028, 0.05, 0.96)
    bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    add_child(bg)
    var page := VBoxContainer.new()
    page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 36)
    page.add_theme_constant_override("separation", 16)
    add_child(page)
    var header := HBoxContainer.new()
    page.add_child(header)
    var title := _text("MULTIPLAYER LOCAL", 44, header)
    title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    _btn("✕  VOLTAR", header, _back, Color(0.16, 0.19, 0.27))
    status_label = _text("Todos no mesmo Wi-Fi ou no hotspot de um celular.", 22, page)
    status_label.modulate = Color(0.65, 0.75, 0.9)

    home = HBoxContainer.new()
    home.add_theme_constant_override("separation", 24)
    home.size_flags_vertical = Control.SIZE_EXPAND_FILL
    page.add_child(home)
    var create := _card(home)
    _text("CRIAR SALA", 30, create)
    name_input = LineEdit.new()
    name_input.text = NetworkManager.player_name
    name_input.placeholder_text = "Seu nome"
    name_input.max_length = 14
    name_input.custom_minimum_size.y = 58
    name_input.add_theme_font_size_override("font_size", 26)
    create.add_child(name_input)
    var row := HBoxContainer.new()
    create.add_child(row)
    _btn("−", row, _laps.bind(-1), Color(0.16, 0.19, 0.27))
    laps_label = _text("", 28, row)
    laps_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    laps_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    _btn("+", row, _laps.bind(1), Color(0.16, 0.19, 0.27))
    _laps(0)
    _btn("CRIAR SALA", create, _host, Color(0.85, 0.07, 0.03))

    var join := _card(home)
    _text("SALAS ENCONTRADAS", 30, join)
    rooms_box = VBoxContainer.new()
    rooms_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
    join.add_child(rooms_box)
    var manual := HBoxContainer.new()
    join.add_child(manual)
    ip_input = LineEdit.new()
    ip_input.placeholder_text = "IP ou endereço online"
    var saved := ConfigFile.new()
    if saved.load("user://online.cfg") == OK:
        ip_input.text = str(saved.get_value("net", "address", ""))
    ip_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    manual.add_child(ip_input)
    _btn("IR", manual, func(): _join(ip_input.text), Color(0.16, 0.19, 0.27))

    room = _card(page)
    (room.get_parent() as Control).size_flags_vertical = Control.SIZE_EXPAND_FILL
    _text("GRID DE LARGADA", 30, room)
    players_box = VBoxContainer.new()
    players_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
    room.add_child(players_box)
    room_laps = _btn("", room, _room_laps, Color(0.16, 0.19, 0.27))
    start_button = _btn("INICIAR CORRIDA", room, NetworkManager.request_start_race, Color(0.85, 0.07, 0.03))
    _show_room(false)

    NetworkManager.connection_changed.connect(_set_status)
    NetworkManager.players_changed.connect(_update_players)
    listener = PacketPeerUDP.new()
    if listener.bind(BEACON_PORT) != OK:
        _set_status("Busca automática indisponível. Use o IP.")
    _draw_rooms()

func _exit_tree() -> void:
    if listener:
        listener.close()

func _text(value: String, size: int, parent: Node) -> Label:
    var l := Label.new()
    l.text = value
    l.add_theme_font_size_override("font_size", size)
    parent.add_child(l)
    return l

func _box_style(color: Color) -> StyleBoxFlat:
    var s := StyleBoxFlat.new()
    s.bg_color = color
    s.set_corner_radius_all(18)
    s.set_content_margin_all(18)
    return s

func _card(parent: Node) -> VBoxContainer:
    var panel := PanelContainer.new()
    panel.add_theme_stylebox_override("panel", _box_style(Color(0.07, 0.09, 0.15)))
    panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    parent.add_child(panel)
    var v := VBoxContainer.new()
    v.add_theme_constant_override("separation", 14)
    panel.add_child(v)
    return v

func _btn(value: String, parent: Node, action: Callable, color: Color) -> Button:
    var b := Button.new()
    b.text = value
    b.custom_minimum_size = Vector2(80, 62)
    b.add_theme_font_size_override("font_size", 26)
    for state in ["normal", "hover", "pressed", "disabled"]:
        var c := color.lightened(0.2) if state == "pressed" else color
        if state == "disabled":
            c = Color(0.14, 0.15, 0.19)
        b.add_theme_stylebox_override(state, _box_style(c))
    b.pressed.connect(action)
    parent.add_child(b)
    return b

func _show_room(inside: bool) -> void:
    home.visible = not inside
    (room.get_parent() as Control).visible = inside

func _laps(step: int) -> void:
    NetworkManager.laps = clampi(NetworkManager.laps + step, 1, 20)
    laps_label.text = "%d VOLTA%s" % [NetworkManager.laps, "S" if NetworkManager.laps > 1 else ""]

func _save_name() -> void:
    var n := name_input.text.strip_edges()
    NetworkManager.player_name = n if not n.is_empty() else "Piloto"

func _host() -> void:
    _save_name()
    if NetworkManager.host() == OK:
        _show_room(true)
        _update_players(NetworkManager.players)

func _join(address: String) -> void:
    _save_name()
    if address == ip_input.text:
        var saved := ConfigFile.new()
        saved.set_value("net", "address", address.strip_edges())
        saved.save("user://online.cfg")
    if NetworkManager.join(address) == OK:
        _show_room(true)

func _back() -> void:
    if (room.get_parent() as Control).visible:
        NetworkManager.close_session()
        _show_room(false)
        _set_status("Você saiu da sala.")
    else:
        queue_free()

func _set_status(message: String) -> void:
    status_label.text = message
    if NetworkManager.multiplayer.multiplayer_peer == null:
        _show_room(false)

func _update_players(roster: Dictionary) -> void:
    for c in players_box.get_children():
        c.queue_free()
    var ids: Array = roster.keys()
    ids.sort()
    for i in ids.size():
        var p: Dictionary = roster[ids[i]]
        var car_name: String = NetworkManager.CARS[int(p.get("car", 0))][1]
        _text("%d   %s   •   %s" % [i + 1, p.get("name", "Piloto"), car_name], 28, players_box)
    var leader: bool = not ids.is_empty() and ids[0] == NetworkManager.multiplayer.get_unique_id()
    start_button.disabled = not leader
    start_button.text = "INICIAR CORRIDA" if leader else "AGUARDANDO O DONO DA SALA..."
    room_laps.visible = leader
    room_laps.text = "VOLTAS: %d  (toque para mudar)" % NetworkManager.laps

func _process(delta: float) -> void:
    while listener and listener.get_available_packet_count() > 0:
        var data := listener.get_packet().get_string_from_utf8().split("|")
        var ip := listener.get_packet_ip()
        if data.size() == 3 and data[0] == "FRAGA":
            rooms[ip] = {"name": data[1], "laps": data[2], "seen": Time.get_ticks_msec()}
    redraw += delta
    if redraw > 1.0:
        redraw = 0.0
        _draw_rooms()

func _draw_rooms() -> void:
    for c in rooms_box.get_children():
        c.queue_free()
    for ip in rooms.keys():
        if Time.get_ticks_msec() - int(rooms[ip]["seen"]) > 3500:
            rooms.erase(ip)
            continue
        _btn("Sala de %s  •  %s voltas   ▶ ENTRAR" % [rooms[ip]["name"], rooms[ip]["laps"]], rooms_box, _join.bind(ip), Color(0.06, 0.35, 0.22))
    if rooms.is_empty():
        _text("Procurando salas...", 24, rooms_box).modulate = Color(0.6, 0.65, 0.75)

func _room_laps() -> void:
    NetworkManager.laps = NetworkManager.laps % 10 + 1
    room_laps.text = "VOLTAS: %d  (toque para mudar)" % NetworkManager.laps
