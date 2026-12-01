class_name ChoiceManager
extends Node

const Log_choice_manager = preload("res://system/game_log.gd")


signal packet_sent(packet: Dictionary)
signal packet_delivered(packet: Dictionary)
signal packet_failed(packet: Dictionary, reason: String)


const ChoiceDatabaseRef = preload(
	"res://system/choice/choice_database.gd"
)


var receivers: Dictionary = {}


func _ready() -> void:
	add_to_group("choice_manager")


func register_receiver(
	address: String,
	receiver: Node
) -> void:
	if address.is_empty():
		Log_choice_manager.warning([
			"[ChoiceManager] Cannot register an empty address."
		])
		return

	if not is_instance_valid(receiver):
		Log_choice_manager.warning([
			"[ChoiceManager] Cannot register an invalid receiver."
		])
		return

	if receivers.has(address):
		Log_choice_manager.warning([
			"[ChoiceManager] Address already registered: %s"
			% address
		])
		return

	receivers[address] = receiver


func unregister_receiver(
	address: String,
	receiver: Node
) -> void:
	if not receivers.has(address):
		return

	if receivers[address] != receiver:
		return

	receivers.erase(address)


func send_packet(packet: Dictionary) -> bool:
	packet_sent.emit(packet)

	if not _is_valid_packet(packet):
		packet_failed.emit(
			packet,
			"Invalid packet structure."
		)
		return false

	var target_address := String(
		packet["to"]
	)

	if not receivers.has(target_address):
		var reason := (
			"No receiver registered for address: %s"
			% target_address
		)

		Log_choice_manager.warning([
			"[ChoiceManager] %s" % reason
		])

		packet_failed.emit(
			packet,
			reason
		)

		return false

	var receiver: Node = (
		receivers[target_address] as Node
	)

	if not is_instance_valid(receiver):
		receivers.erase(target_address)

		packet_failed.emit(
			packet,
			"Receiver is no longer valid."
		)

		return false

	if not receiver.has_method(
		"receive_choice_packet"
	):
		var reason := (
			"Receiver at %s has no receive_choice_packet() method."
			% target_address
		)

		Log_choice_manager.warning([
			"[ChoiceManager] %s" % reason
		])

		packet_failed.emit(
			packet,
			reason
		)

		return false

	receiver.receive_choice_packet(
		packet
	)

	packet_delivered.emit(
		packet
	)

	return true


func send_packets(packets: Array) -> void:
	for packet_variant in packets:
		if not packet_variant is Dictionary:
			Log_choice_manager.warning([
				"[ChoiceManager] Ignoring non-Dictionary packet."
			])
			continue

		var packet: Dictionary = packet_variant

		send_packet(packet)


func _is_valid_packet(
	packet: Dictionary
) -> bool:
	if not packet.has("from"):
		Log_choice_manager.warning([
			"[ChoiceManager] Packet has no 'from' address."
		])
		return false

	if not packet.has("to"):
		Log_choice_manager.warning([
			"[ChoiceManager] Packet has no 'to' address."
		])
		return false

	if not packet.has("action"):
		Log_choice_manager.warning([
			"[ChoiceManager] Packet has no 'action'."
		])
		return false

	if String(packet["from"]).is_empty():
		return false

	if String(packet["to"]).is_empty():
		return false

	if String(packet["action"]).is_empty():
		return false

	return true
	
	
func submit_choice(
	choice_id: String,
	option_index: int
) -> void:
	var packets: Array = ChoiceDatabaseRef.get_packets(
		choice_id,
		option_index
	)

	for packet_variant in packets:
		if not packet_variant is Dictionary:
			continue

		var packet: Dictionary = packet_variant

		send_packet(packet)
