extends Node
## Client/server ENet manager. Server owns roster, race clock and authoritative race state.
signal connection_changed(message: String)
signal players_changed(players: Dictionary)
signal race_started(laps: int)
signal race_finished(results: Array)

const DEFAULT_PORT := 24560
const MAX_CLIENTS := 8
const TICK_RATE := 20.0
var laps := 3
# arquivo, nome, brilho da pintura original
const CARS := [["coupe", "Cupê", 0.8], ["sport", "Esportivo", 0.92], ["sedan", "Sedã", 0.35], ["hatchback", "Hatch", 1.0], ["compact", "Compacto", 0.99], ["wagon", "Perua", 0.36], ["pickup", "Picape", 0.13], ["offroad", "Jipe", 0.022], ["minivan", "Minivan", 0.11], ["supercar", "Super GT", 1.0], ["lemans", "Le Mans", 1.0]]
var car_id := 0
var color_id := 0
var beacon: PacketPeerUDP
var _beacon_wait := 0.0
var track_len := 1500.0
var peer: ENetMultiplayerPeer
var is_server := false
var player_name := "Piloto"
var players: Dictionary = {}
var race_live := false
var server_clock := 0.0
var server_mode := false
var _tick_accum := 0.0

func _ready() -> void:
    multiplayer.peer_connected.connect(_on_peer_connected)
    multiplayer.peer_disconnected.connect(_on_peer_disconnected)
    multiplayer.connected_to_server.connect(_on_connected)
    multiplayer.connection_failed.connect(_on_connection_failed)
    multiplayer.server_disconnected.connect(_on_server_disconnected)
    if OS.has_feature("dedicated_server") or "--server" in OS.get_cmdline_user_args():
        start_dedicated_server()

func _announce(delta: float) -> void:
    _beacon_wait -= delta
    if _beacon_wait > 0.0:
        return
    _beacon_wait = 1.0
    if beacon == null:
        beacon = PacketPeerUDP.new()
        beacon.set_broadcast_enabled(true)
    var message := ("FRAGA|%s|%d" % [player_name.replace("|", ""), laps]).to_utf8_buffer()
    var targets: Array = ["255.255.255.255"]
    for ip in IP.get_local_addresses():
        if ip.begins_with("192.168.") or ip.begins_with("10.") or ip.begins_with("172."):
            targets.append(".".join(ip.split(".").slice(0, 3)) + ".255")
    for target in targets:
        beacon.set_dest_address(target, 24561)
        beacon.put_packet(message)

func _process(delta: float) -> void:
    if is_server and not server_mode and not race_live:
        _announce(delta)
    if not is_server or not race_live:
        return
    server_clock += delta
    _tick_accum += delta
    if _tick_accum >= 1.0 / TICK_RATE:
        _tick_accum = 0.0
        _server_broadcast_state()

func start_dedicated_server(port: int = DEFAULT_PORT) -> Error:
    var err := host(port)
    if err == OK:
        server_mode = true
        player_name = "Servidor"
        # The dedicated host is not a racer; only connected clients enter the grid.
        players.erase(1)
        players_changed.emit(players)
        connection_changed.emit("Servidor dedicado ativo na porta UDP %d." % port)
    return err

func host(port: int = DEFAULT_PORT) -> Error:
    close_session()
    peer = ENetMultiplayerPeer.new()
    var err := peer.create_server(port, MAX_CLIENTS)
    if err != OK:
        connection_changed.emit("Falha ao iniciar servidor: %s" % error_string(err))
        return err
    multiplayer.multiplayer_peer = peer
    is_server = true
    players.clear()
    if not server_mode:
        players[1] = _new_player(player_name, true, car_id, color_id)
    players_changed.emit(players)
    var ips: Array = []
    for ip in IP.get_local_addresses():
        if ip.begins_with("192.168.") or ip.begins_with("10.") or ip.begins_with("100."):
            ips.append(ip)
    connection_changed.emit("Sala ativa. Os outros digitam este IP: %s" % ", ".join(ips))
    return OK

func join(address: String, port: int = DEFAULT_PORT) -> Error:
    close_session()
    if address.strip_edges().is_empty():
        connection_changed.emit("Informe o endereço do servidor.")
        return ERR_INVALID_PARAMETER
    peer = ENetMultiplayerPeer.new()
    var err := peer.create_client(address.strip_edges(), port)
    if err != OK:
        connection_changed.emit("Falha ao iniciar conexão: %s" % error_string(err))
        return err
    multiplayer.multiplayer_peer = peer
    is_server = false
    connection_changed.emit("Conectando a %s:%d..." % [address, port])
    return OK

func close_session() -> void:
    if multiplayer.multiplayer_peer != null:
        multiplayer.multiplayer_peer.close()
    multiplayer.multiplayer_peer = null
    peer = null
    is_server = false
    server_mode = false
    race_live = false
    server_clock = 0.0
    players.clear()
    players_changed.emit(players)

func _new_player(n: String, ready_value: bool, car: int = 0, color: int = 0) -> Dictionary:
    return {"name": n, "ready": ready_value, "car": car, "color": color, "position": 0, "distance": 0.0, "lane": 0.0, "speed": 0.0, "finished": false, "finish_time": 0.0}

func _on_peer_connected(id: int) -> void:
    if not is_server:
        return
    players[id] = _new_player("Piloto %d" % id, false)
    _rpc_sync_roster.rpc(players)
    players_changed.emit(players)

func _on_peer_disconnected(id: int) -> void:
    if is_server:
        players.erase(id)
        _recalculate_positions()
        _rpc_sync_roster.rpc(players)
    players_changed.emit(players)

func _on_connected() -> void:
    connection_changed.emit("Conectado ao servidor.")
    _rpc_register_player.rpc_id(1, player_name, car_id, color_id)

func _on_connection_failed() -> void:
    connection_changed.emit("Conexão recusada. Confira endereço e servidor.")
    close_session()

func _on_server_disconnected() -> void:
    connection_changed.emit("Conexão com o servidor perdida.")
    close_session()

@rpc("any_peer", "reliable")
func _rpc_register_player(name_value: String, car: int, color: int) -> void:
    if not is_server or race_live:
        return
    var id := multiplayer.get_remote_sender_id()
    players[id] = _new_player(name_value.strip_edges().left(20), false, clampi(car, 0, CARS.size() - 1), clampi(color, 0, 8))
    _rpc_sync_roster.rpc(players)
    players_changed.emit(players)

@rpc("authority", "call_remote", "reliable")
func _rpc_sync_roster(roster: Dictionary) -> void:
    players = roster.duplicate(true)
    players_changed.emit(players)

func request_start_race() -> void:
    if is_server:
        _server_start_race()
    elif multiplayer.multiplayer_peer != null:
        _rpc_request_start.rpc_id(1, laps)

@rpc("any_peer", "reliable")
func _rpc_request_start(lap_count: int) -> void:
    if is_server and multiplayer.get_remote_sender_id() == leader_id():
        laps = clampi(lap_count, 1, 20)
        _server_start_race()

func leader_id() -> int:
    var ids: Array = players.keys()
    ids.sort()
    return ids[0] if not ids.is_empty() else 0

func _server_start_race() -> void:
    if not is_server or race_live or players.is_empty():
        return
    race_live = true
    server_clock = 0.0
    for id in players:
        players[id]["distance"] = 0.0
        players[id]["finished"] = false
        players[id]["finish_time"] = 0.0
    _rpc_race_start.rpc(laps)

@rpc("authority", "call_local", "reliable")
func _rpc_race_start(lap_count: int) -> void:
    laps = lap_count
    race_live = true
    race_started.emit(lap_count)

## Cada celular calcula o próprio carro e envia a posição (bom para jogo local entre amigos).
func submit_state(distance: float, lane: float, speed: float) -> void:
    if multiplayer.multiplayer_peer == null or not race_live:
        return
    if is_server:
        _apply_state(1, distance, lane, speed)
    else:
        _rpc_submit_state.rpc_id(1, distance, lane, speed)

@rpc("any_peer", "unreliable_ordered")
func _rpc_submit_state(distance: float, lane: float, speed: float) -> void:
    if is_server and race_live:
        _apply_state(multiplayer.get_remote_sender_id(), distance, lane, speed)

func _apply_state(id: int, distance: float, lane: float, speed: float) -> void:
    if not players.has(id) or players[id]["finished"]:
        return
    players[id]["distance"] = distance
    players[id]["lane"] = lane
    players[id]["speed"] = speed
    if distance >= laps * track_len:
        players[id]["finished"] = true
        players[id]["finish_time"] = server_clock
    _recalculate_positions()

func _recalculate_positions() -> void:
    var ids: Array = players.keys()
    ids.sort_custom(func(a, b):
        if bool(players[a]["finished"]) != bool(players[b]["finished"]):
            return bool(players[a]["finished"])
        if bool(players[a]["finished"]):
            return float(players[a]["finish_time"]) < float(players[b]["finish_time"])
        return float(players[a]["distance"]) > float(players[b]["distance"])
    )
    for i in range(ids.size()):
        players[ids[i]]["position"] = i + 1

func _server_broadcast_state() -> void:
    _recalculate_positions()
    _rpc_state_snapshot.rpc(players, server_clock)
    players_changed.emit(players)
    var all_finished := true
    for p in players.values():
        if not bool(p["finished"]):
            all_finished = false
            break
    if all_finished:
        race_live = false
        var results: Array = []
        for id in players:
            results.append({"id": id, "name": players[id]["name"], "position": players[id]["position"], "time": players[id]["finish_time"]})
        results.sort_custom(func(a,b): return int(a["position"]) < int(b["position"]))
        _rpc_race_results.rpc(results)
        race_finished.emit(results)

@rpc("authority", "call_remote", "unreliable")
func _rpc_state_snapshot(snapshot: Dictionary, clock: float) -> void:
    players = snapshot.duplicate(true)
    server_clock = clock
    players_changed.emit(players)

@rpc("authority", "call_local", "reliable")
func _rpc_race_results(results: Array) -> void:
    race_live = false
    race_finished.emit(results)
