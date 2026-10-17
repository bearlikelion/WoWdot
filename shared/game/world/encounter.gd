class_name Encounter
extends RefCounted

signal changed

# SMSG_UPDATE_INSTANCE_ENCOUNTER_UNIT's first word.
enum Update {
	ENGAGE, DISENGAGE, UPDATE_PRIORITY, ADD_TIMER, ENABLE_OBJECTIVE, UPDATE_OBJECTIVE,
	DISABLE_OBJECTIVE, REFRESH_FRAMES,
}

const MAX_BOSS_FRAMES: int = 4

# The engaged units in frame order, lowest priority first.
var units: Array[int] = []

var _priorities: Dictionary[int, int] = {}


func _init(session: WowSession) -> void:
	session.packet_received.connect(_on_packet_received)
	session.world_entered.connect(func(_map: int, _at: Vector3, _facing: float) -> void:
		_priorities.clear()
		_sort()
	)


func _on_packet_received(opcode: String, payload: PackedByteArray) -> void:
	if opcode != "SMSG_UPDATE_INSTANCE_ENCOUNTER_UNIT":
		return
	var reader: PacketReader = PacketReader.new(payload)
	var update: Update = reader.u32() as Update
	match update:
		Update.ENGAGE, Update.UPDATE_PRIORITY:
			var unit: int = reader.packed_guid()
			_priorities[unit] = reader.u8()
		Update.DISENGAGE:
			_priorities.erase(reader.packed_guid())
		_:
			return
	_sort()


func _sort() -> void:
	var sorted: Array[int] = []
	sorted.assign(_priorities.keys())
	sorted.sort_custom(func(a: int, b: int) -> bool: return _priorities[a] < _priorities[b])
	units = sorted.slice(0, MAX_BOSS_FRAMES)
	changed.emit()
