extends Control
## Online lobby: join a publicly hosted dedicated server, or host a LAN test room.
var address_input: LineEdit
var name_input: LineEdit
var status_label: Label
var roster_label: Label
var start_button: Button

func _ready() -> void:
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    _build_ui()
    NetworkManager.connection_changed.connect(_set_status)
    NetworkManager.players_changed.connect(_update_roster)
    NetworkManager.race_started.connect(_on_race_started)
    NetworkManager.race_finished.connect(_on_race_finished)

func _build_ui() -> void:
    var panel := PanelContainer.new()
    panel.position = (get_viewport_rect().size - Vector2(520, 460)) / 2.0
    panel.size = Vector2(520, 460)
    add_child(panel)
    var col := VBoxContainer.new()
    col.add_theme_constant_override("separation", 9)
    panel.add_child(col)
    var title := Label.new()
    title.text = "FRAGA RACING  /  ONLINE"
    title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    title.add_theme_font_size_override("font_size", 27)
    col.add_child(title)
    name_input = LineEdit.new()
    name_input.placeholder_text = "Nome do piloto"
    name_input.text = "Piloto"
    col.add_child(name_input)
    address_input = LineEdit.new()
    address_input.placeholder_text = "IP público ou domínio do servidor"
    col.add_child(address_input)
    var join_button := Button.new()
    join_button.text = "CONECTAR PELA INTERNET"
    join_button.custom_minimum_size.y = 48
    join_button.pressed.connect(_join)
    col.add_child(join_button)
    var host_button := Button.new()
    host_button.text = "CRIAR SALA LOCAL (SOMENTE LAN)"
    host_button.pressed.connect(_host_lan)
    col.add_child(host_button)
    status_label = Label.new()
    status_label.text = "Internet: informe o endereço do servidor dedicado."
    status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    col.add_child(status_label)
    roster_label = Label.new()
    roster_label.text = "Aguardando jogadores..."
    roster_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
    col.add_child(roster_label)
    var laps_button := Button.new()
    laps_button.text = "VOLTAS: %d  (toque para mudar)" % NetworkManager.laps
    laps_button.custom_minimum_size.y = 48
    laps_button.pressed.connect(func():
        NetworkManager.laps = NetworkManager.laps % 10 + 1
        laps_button.text = "VOLTAS: %d  (toque para mudar)" % NetworkManager.laps)
    col.add_child(laps_button)
    start_button = Button.new()
    start_button.text = "INICIAR CORRIDA"
    start_button.disabled = true
    start_button.pressed.connect(NetworkManager.request_start_race)
    col.add_child(start_button)
    var close_button := Button.new()
    close_button.text = "VOLTAR"
    close_button.pressed.connect(func(): NetworkManager.close_session(); queue_free())
    col.add_child(close_button)

func _join() -> void:
    NetworkManager.player_name = name_input.text.strip_edges()
    if NetworkManager.player_name.is_empty():
        NetworkManager.player_name = "Piloto"
    NetworkManager.join(address_input.text)

func _host_lan() -> void:
    NetworkManager.player_name = name_input.text.strip_edges()
    if NetworkManager.player_name.is_empty():
        NetworkManager.player_name = "Piloto"
    NetworkManager.host()

func _set_status(message: String) -> void:
    status_label.text = message

func _update_roster(roster: Dictionary) -> void:
    var ids: Array = roster.keys()
    ids.sort()
    var lines := ["PILOTOS: %d / %d" % [ids.size(), NetworkManager.MAX_CLIENTS]]
    for id in ids:
        var item: Dictionary = roster[id]
        lines.append("%s  •  posição %s" % [str(item.get("name", "Piloto")), str(item.get("position", "-"))])
    roster_label.text = "\n".join(lines)
    start_button.disabled = not NetworkManager.is_server or ids.is_empty()

func _on_race_started(_start_msec: int) -> void:
    status_label.text = "LARGADA! A corrida começou."

func _on_race_finished(results: Array) -> void:
    var lines := ["RESULTADO FINAL"]
    for row in results:
        lines.append("%s — %sº — %.2fs" % [row["name"], row["position"], row["time"]])
    status_label.text = "\n".join(lines)
