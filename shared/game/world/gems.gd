class_name Gems
extends RefCounted

# GemProperties.dbc Type bits, which the item query's socket colors share.
enum GemColor { META = 1, RED = 2, YELLOW = 4, BLUE = 8 }

const SOCKET_NAMES: Dictionary[GemColor, String] = {
	GemColor.META: "EMPTY_SOCKET_META", GemColor.RED: "EMPTY_SOCKET_RED",
	GemColor.YELLOW: "EMPTY_SOCKET_YELLOW", GemColor.BLUE: "EMPTY_SOCKET_BLUE",
}
const MAX_SOCKETS: int = 3
# ITEM_FIELD_ENCHANTMENT runs id, duration and charges per slot; the gems fill slots 2 to 4.
const ENCHANT_FIELDS: int = 3
const FIRST_SOCKET_SLOT: int = 2
const BONUS_SLOT: int = 5

static var _properties: WowDBC
static var _enchants: WowDBC


static func socket_colors(item_entry: int) -> PackedInt32Array:
	var colors: PackedInt32Array = []
	for color: int in WowClient.session.get_item_info(item_entry).get("sockets", PackedInt32Array()):
		if color != 0:
			colors.append(color)
	return colors


static func gem_color(item_entry: int) -> int:
	var row: int = _gem_row(item_entry)
	return _properties.get_uint(row, "Type") if row >= 0 else 0


static func gem_enchant(item_entry: int) -> int:
	var row: int = _gem_row(item_entry)
	return _properties.get_uint(row, "Enchant_Id") if row >= 0 else 0


static func fits(color: int, socket_color: int) -> bool:
	if socket_color == GemColor.META or color == GemColor.META:
		return color == socket_color
	return color & socket_color != 0


static func socket_enchant(item: int, socket: int) -> int:
	return _enchant(item, FIRST_SOCKET_SLOT + socket)


static func bonus_enchant(item: int) -> int:
	return _enchant(item, BONUS_SLOT)


static func enchant_name(enchant: int) -> String:
	_open()
	var row: int = _enchants.find(enchant)
	return _enchants.get_string(row, "Name") if row >= 0 else ""


# The gem item an enchantment came from, for its icon.
static func enchant_gem(enchant: int) -> int:
	_open()
	var row: int = _enchants.find(enchant)
	return _enchants.get_uint(row, "Src_itemID") if row >= 0 else 0


static func _enchant(item: int, slot: int) -> int:
	var session: WowSession = WowClient.session
	var first: int = session.field_index("ITEM_FIELD_ENCHANTMENT")
	return session.get_field(item, first + slot * ENCHANT_FIELDS)


static func _gem_row(item_entry: int) -> int:
	var properties: int = WowClient.session.get_item_info(item_entry).get("gem_properties", 0)
	if properties == 0:
		return -1
	_open()
	return _properties.find(properties)


static func _open() -> void:
	if _properties == null:
		_properties = WowDBC.open(WowAssets.archive, "GemProperties")
		_enchants = WowDBC.open(WowAssets.archive, "SpellItemEnchantment")
