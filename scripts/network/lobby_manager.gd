extends Node

## Local discovery and ENet lobby.
##
## Host:
##   1. Creates ENetMultiplayerPeer on port 45454.
##   2. Broadcasts "HOTSPOT1V1|v1|45454|<room>" on UDP 45455.
##
## Join:
##   1. Binds UDP 45455 and listens for broadcast packets.
##   2. Connects to the sender IP through ENet.
##   3. Attempts the advertised host port.
##
## Broadcast traffic never leaves the LAN. It needs no internet DNS, STUN or TURN.

signal discovery_status(text: String)
signal connected_to_peer(peer_id: int, is_host: bool)
signal peer_disconnected(peer_id: int)
signal lobby_ready_changed(peer_ready: bool, opponent_ready: bool)

const GAME_PORT := 45454
const DISCOVERY_PORT := 45455
const DISCOVERY_MAGIC := "HOTSPOT1V1|v1"

var peer: ENetMultiplayerPeer
var discovery: PacketPeerUDP
var multicast_ticker := 0.0
var is_host := false
var my_ready := false
var opponent_ready := false
var opponent_name := ""
var ping_ms := -1
var ping_time_ms := 0

func _ready() -> void:
	multiplayer.peer_connected.connect(_peer_connected)
	multiplayer.peer_disconnected.connect(_peer_disconnected)
	multiplayer.connected_to_server.connect(_connected_to_server)
	multiplayer.connection_failed.connect(_connection_failed)

func start_host() -> void:
	stop_discovery()
	is_host = true
	my_ready = false
	opponent_ready = false
	peer = ENetMultiplayerPeer.new()
	var err := peer.create_server(GAME_PORT, 1)
	if err != OK:
		discovery_status.emit("Host failed: %s" % error_string(err))
		return
	multiplayer.multiplayer_peer = peer
	discovery_status.emit("Waiting for a player...")
	discovery = PacketPeerUDP.new()
	discovery.set_broadcast_enabled(true)

func start_join() -> void:
	stop_discovery()
	is_host = false
	my_ready = false
	opponent_ready = false
	discovery = PacketPeerUDP.new()
	var err := discovery.bind(DISCOVERY_PORT)
	if err != OK:
		discovery_status.emit("Discovery failed: %s" % error_string(err))
		return
	discovery_status.emit("Searching the local network...")

func stop_discovery() -> void:
	if discovery:
		discovery.close()
		discovery = null

func set_ready() -> void:
	my_ready = true
	rpc("rpc_ready", my_ready)
	lobby_ready_changed.emit(my_ready, opponent_ready)
	_try_start()

@rpc("any_peer", "reliable")
func rpc_ready(value: bool) -> void:
	opponent_ready = value
	lobby_ready_changed.emit(my_ready, opponent_ready)
	_try_start()

func _try_start() -> void:
	if my_ready and opponent_ready:
		discovery_status.emit("Both players ready")
		stop_discovery()
		get_parent().call("_start_match")

func _process(delta: float) -> void:
	if not discovery:
		return
	if is_host:
		multicast_ticker -= delta
		if multicast_ticker <= 0.0:
			multicast_ticker = 0.25
			var packet := ("%s|%d" % [DISCOVERY_MAGIC, GAME_PORT]).to_utf8_buffer()
			discovery.set_dest_address("255.255.255.255", DISCOVERY_PORT)
			discovery.put_packet(packet)
	else:
		while discovery.get_available_packet_count() > 0:
			var address := discovery.get_packet_ip()
			var packet := discovery.get_packet().get_string_from_utf8()
			var parts := packet.split("|")
			if parts.size() == 4 and parts[0] == "HOTSPOT1V1" and parts[1] == "v1":
				_join_address(address, int(parts[2]))

func _join_address(address: String, port: int) -> void:
	stop_discovery()
	discovery_status.emit("Connecting to %s..." % address)
	peer = ENetMultiplayerPeer.new()
	var err := peer.create_client(address, port)
	if err != OK:
		discovery_status.emit("Join failed: %s" % error_string(err))
		return
	multiplayer.multiplayer_peer = peer

func _peer_connected(peer_id: int) -> void:
	connected_to_peer.emit(peer_id, is_host)

func _connected_to_server() -> void:
	connected_to_peer.emit(1, false)

func _peer_disconnected(peer_id: int) -> void:
	peer_disconnected.emit(peer_id)

func _connection_failed() -> void:
	discovery_status.emit("Could not connect")
