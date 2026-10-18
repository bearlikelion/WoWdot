class_name ItemSocketingFrame
extends Control

signal close_requested

const SOCKET_TEXTURE: String = "Interface\\ItemSocketingFrame\\UI-ItemSockets.blp"
# GEM_TYPE_INFO from Blizzard_ItemSocketingUI.lua: the socket art and its closed and open brackets.
const SOCKET_UVS: Dictionary[Gems.GemColor, Rect2] = {
	Gems.GemColor.YELLOW: Rect2(0.0, 0.640625, 0.16796875, 0.16796875),
	Gems.GemColor.RED: Rect2(0.1796875, 0.640625, 0.1640625, 0.16796875),
	Gems.GemColor.BLUE: Rect2(0.3515625, 0.640625, 0.16796875, 0.16796875),
	Gems.GemColor.META: Rect2(0.171875, 0.40234375, 0.2265625, 0.20703125),
}
const CLOSED_BRACKET_UVS: Dictionary[Gems.GemColor, Rect2] = {
	Gems.GemColor.YELLOW: Rect2(0.5546875, 0.0, 0.203125, 0.20703125),
	Gems.GemColor.RED: Rect2(0.5546875, 0.4765625, 0.203125, 0.20703125),
	Gems.GemColor.BLUE: Rect2(0.5546875, 0.23828125, 0.203125, 0.20703125),
	Gems.GemColor.META: Rect2(0.5546875, 0.0, 0.203125, 0.20703125),
}
const OPEN_BRACKET_UVS: Dictionary[Gems.GemColor, Rect2] = {
	Gems.GemColor.YELLOW: Rect2(0.7578125, 0.0, 0.234375, 0.22265625),
	Gems.GemColor.RED: Rect2(0.7578125, 0.4765625, 0.234375, 0.22265625),
	Gems.GemColor.BLUE: Rect2(0.7578125, 0.23828125, 0.234375, 0.22265625),
	Gems.GemColor.META: Rect2(0.7578125, 0.0, 0.234375, 0.22265625),
}
# Where the first socket sits for one, two and three sockets, centred on the frame.
const FIRST_SOCKET_LEFT: Array[float] = [-20.0, -55.0, -95.0]
const SOCKET_STEP: float = 80.0
const SOCKET_WIDTH: float = 40.0

# The item being socketed.
var item: int = 0

var _colors: PackedInt32Array = []
var _new_gems: Array[Vector2i] = []

@onready var _portrait: TextureRect = %ItemSocketingFramePortrait
@onready var _title: Label = %ItemSocketingDescriptionTextLeft1
@onready var _bonus: Label = %ItemSocketingDescriptionTextLeft2
@onready var _socket_button: BaseButton = %ItemSocketingSocketButton


func _ready() -> void:
	%ItemSocketingCloseButton.pressed.connect(func() -> void: close_requested.emit())
	_socket_button.pressed.connect(_on_socket_pressed)
	for i: int in Gems.MAX_SOCKETS:
		_socket(i).gui_input.connect(_on_socket_input.bind(i))
	var session: WowSession = WowClient.session
	session.packet_received.connect(_on_packet_received)
	session.object_updated.connect(func(guid: int) -> void:
		if guid == item:
			refresh()
	)
	session.item_info_received.connect(func(_entry: int) -> void: refresh())
	session.objects_destroyed.connect(func(guids: PackedInt64Array) -> void:
		if guids.has(item):
			close_requested.emit()
	)


func open(item_guid: int) -> void:
	item = item_guid
	_new_gems.clear()
	_new_gems.resize(Gems.MAX_SOCKETS)
	_new_gems.fill(-Vector2i.ONE)
	refresh()


# SocketContainerItem's drop: the gem waits in the socket until Socket Gems sends it.
func place_gem(address: Vector2i, socket: int) -> void:
	for i: int in _new_gems.size():
		if _new_gems[i] == address:
			_new_gems[i] = -Vector2i.ONE
	_new_gems[socket] = address
	refresh()


func refresh() -> void:
	if not visible or item == 0:
		return
	var session: WowSession = WowClient.session
	var entry: int = Inventory.entry(item)
	var info: Dictionary = session.get_item_info(entry)
	if info.is_empty():
		return
	_colors = Gems.socket_colors(entry)
	_portrait.texture = Inventory.icon(entry)
	_title.text = info["name"]
	var qualities: Array[Color] = GameTooltip.QUALITY_COLORS
	_title.self_modulate = qualities[clampi(info["quality"], 0, qualities.size() - 1)]
	var new_gems: int = 0
	var matches: int = 0
	for i: int in Gems.MAX_SOCKETS:
		var socket: BaseButton = _socket(i)
		socket.visible = i < _colors.size()
		if not socket.visible:
			continue
		var color: Gems.GemColor = _colors[i] as Gems.GemColor
		socket.offset_left = FIRST_SOCKET_LEFT[_colors.size() - 1] + SOCKET_STEP * i
		socket.offset_right = socket.offset_left + SOCKET_WIDTH
		var gem_entry: int = 0
		var pending: bool = _new_gems[i].x >= 0 and Inventory.item_at(_new_gems[i]) != 0
		if pending:
			gem_entry = Inventory.entry(Inventory.item_at(_new_gems[i]))
			new_gems += 1
		else:
			_new_gems[i] = -Vector2i.ONE
			gem_entry = Gems.enchant_gem(Gems.socket_enchant(item, i))
		if gem_entry != 0 and Gems.fits(Gems.gem_color(gem_entry), color):
			matches += 1
		_part(i, "IconTexture").texture = Inventory.icon(gem_entry) if gem_entry else null
		_part(i, "Background").texture = _cropped(SOCKET_UVS[color])
		var closed: TextureRect = _part(i, "BracketFrameClosedBracket")
		var opened: TextureRect = _part(i, "BracketFrameOpenBracket")
		closed.texture = _cropped(CLOSED_BRACKET_UVS[color])
		opened.texture = _cropped(OPEN_BRACKET_UVS[color])
		closed.visible = gem_entry != 0 and not pending
		opened.visible = not closed.visible
	var bonus: int = info.get("socket_bonus", 0)
	_bonus.visible = bonus != 0
	if bonus != 0:
		_bonus.text = WowStrings.get_text("ITEM_SOCKET_BONUS") % Gems.enchant_name(bonus)
		_bonus.self_modulate = GameTooltip.HIGHLIGHT if matches == _colors.size() \
				else GameTooltip.GRAY
	_socket_button.disabled = new_gems == 0


func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
	if not (data is Dictionary and data.has("item_address")):
		return false
	var gem: int = Inventory.item_at(data["item_address"])
	return gem != 0 and Gems.gem_color(Inventory.entry(gem)) != 0


func _drop_data(_at_position: Vector2, data: Variant) -> void:
	var at: Vector2 = get_global_mouse_position()
	var color: int = Gems.gem_color(Inventory.entry(Inventory.item_at(data["item_address"])))
	var target: int = -1
	for i: int in _colors.size():
		if _socket(i).get_global_rect().has_point(at):
			target = i
	if target < 0:
		for i: int in _colors.size():
			if Gems.fits(color, _colors[i]) and _new_gems[i].x < 0 \
			and Gems.socket_enchant(item, i) == 0:
				target = i
				break
	if target >= 0:
		place_gem(data["item_address"], target)


# CMSG_SOCKET_GEMS: the item, then the gem for each of the three sockets or 0.
func _on_socket_pressed() -> void:
	var payload: PackedByteArray = PackedByteArray()
	payload.resize(8 * (1 + Gems.MAX_SOCKETS))
	payload.encode_u64(0, item)
	for i: int in Gems.MAX_SOCKETS:
		var gem: int = Inventory.item_at(_new_gems[i]) if _new_gems[i].x >= 0 else 0
		payload.encode_u64(8 * (1 + i), gem)
	WowClient.session.send_packet("CMSG_SOCKET_GEMS", payload)


func _on_socket_input(event: InputEvent, socket: int) -> void:
	var click: InputEventMouseButton = event as InputEventMouseButton
	if click and click.pressed and click.button_index == MOUSE_BUTTON_RIGHT:
		_new_gems[socket] = -Vector2i.ONE
		refresh()


func _on_packet_received(opcode: String, payload: PackedByteArray) -> void:
	if opcode == "SMSG_SOCKET_GEMS_RESULT" and payload.size() >= 8 \
	and payload.decode_u64(0) == item:
		_new_gems.fill(-Vector2i.ONE)
		refresh()


func _socket(index: int) -> BaseButton:
	return get_node("%%ItemSocketingSocket%d" % (index + 1))


func _part(index: int, part: String) -> TextureRect:
	return get_node("%%ItemSocketingSocket%d%s" % [index + 1, part])


func _cropped(uv: Rect2) -> AtlasTexture:
	var texture: WowTexture = WowTexture.new()
	texture.file = SOCKET_TEXTURE
	var atlas: AtlasTexture = AtlasTexture.new()
	atlas.atlas = texture
	var texture_size: Vector2 = texture.get_size()
	atlas.region = Rect2(uv.position * texture_size, uv.size * texture_size)
	return atlas
