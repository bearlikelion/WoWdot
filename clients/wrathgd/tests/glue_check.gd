class_name GlueCheck
extends Node

# Can I Keep Him?, which a GM can grant outright.
# Barbershop Chair, gameobject type 32.
# Searing Totem and Stoneskin Totem, for the totem frame's order.
# Rough Sharpening Stone for blades and Rough Weightstone for maces, whichever the warrior holds.
# Wintergrasp Demolisher, whose spellclick anyone can use; its script ejects a driver
# without the battle's Lieutenant rank, which a GM aura grants.
const DEMOLISHER: int = 28094
const LIEUTENANT_SPELL: int = 55629
# Vehicle 106's seats are 0, 2 and 3; its seat map shows them as its first to third buttons.
const DEMOLISHER_PASSENGER_SEAT: int = 2
const DRIVE_SECONDS: float = 2.0
const DRIVE_MIN_YARDS: float = 4.0
const KALIMDOR: int = 1
const NORTHREND: int = 571
const TELEPORT_SETTLE_SECONDS: float = 5.0
const SHARPENING_STONE: int = 2862
const WEIGHTSTONE: int = 3239
const MACE_SUBCLASSES: Array[int] = [4, 5]
const TARGET_FLAG_ITEM: int = 0x10
const HEARTHSTONE_SPELL: int = 8690
const FIRE_TOTEM_SPELL: int = 3599
const EARTH_TOTEM_SPELL: int = 8071
const BARBER_CHAIR: int = 190683
const GUILD: String = "Wrathglue Bank"
# A Guild Vault, gameobject type 34.
const GUILD_VAULT: int = 187289
# The first tab's hundred gold, with enough left for the deposit and a haircut.
const GUILD_BANK_MONEY: int = 2000000
const COPPER: int = 1234
const ARENA_TEAM: String = "Wrathglue Arena"
const ACHIEVEMENT: int = 1017
# CharTitles 1, Private, whose known-titles bit is also 1.
const TITLE: int = 1
const TITLE_BIT: int = 1
const TITLE_NAME: String = "Private"
const BADGE_OF_JUSTICE: int = 29434
const BADGES: int = 3
const HONOR: int = 10
# The server's float timetable drifts from ours by ms a lap, or seconds over a day's uptime.
const TRANSPORT_SYNC_MSEC: int = 10000
const TRANSPORT_SYNC_DEGREES: float = 20.0
const GEAR_SET: String = "Gluecheck"
const GLYPH: int = 43397
const GLYPH_LEVEL: int = 15
# Glyph of Charge is minor, and the second socket is the first minor one.
const GLYPH_SOCKET: int = 1
const WATER: int = 159
const GRAB_BAG: int = 15902
# The bottom left and right side bars, bits 0 and 2.
const BAR_TOGGLES: int = 0b0101
const DRINK_SPELL: int = 430
const MAIN: PackedScene = preload("res://game/main.tscn")
const STEP_TIMEOUT_MSEC: int = 120000
# The local AzerothCore stack answers on the shifted ports.
const REALMLIST: String = "127.0.0.1:3725"
const ACCOUNT: String = "wowgd"
const PASSWORD: String = "wowgd"
const CHARACTER: String = "Wrathglue"
const ANNOUNCEMENT: String = "WrathGD announcement check"
const HEROIC_DUNGEON: int = 1
const GUILD_BANK_TEXT: String = "Tab info from glue_check"
const GUILD_INFO_TEXT: String = "Guild info from glue_check"
const GUILD_NOTE: String = "Note from glue_check"
const ARENA_BATTLEMASTER: int = 19859
const RENAMED: String = "Wrathrenamed"
# The Hunt Begins, whose objective and turn-in both have POIs on Mulgore's map.
const POI_QUEST: int = 747
# Kobold Camp Cleanup, eight kills, so its counter shows where slot 1's fields start.
const KILL_QUEST: int = 7
const KILL_QUEST_COUNT: int = 8
const MACRO_NAME: String = "GlueMacro"
const MIRROR_IMAGE_SPELL: int = 55342
# Southshore Sneakers, a red and a blue socket, with a red and a blue gem to fill them.
const SOCKETED_ITEM: int = 29318
const GEMS: Array[int] = [39900, 39919]
const MACRO_BODY: String = "/say glue_check macro"
const HEROIC_STRIKE: int = 78
const HEROIC_STRIKE_RAGE: int = 15
# TalentTab.dbc's warrior Arms tree.
const ARMS_TAB: int = 161

var _failures: PackedStringArray = []
var _main: Main
var _glue: Glue
var _select: CharacterSelect
var _create: CharacterCreate
var _characters: Array = []
var _enumerations: int = 0
var _elapsed: int = 0


# Runs the real client against AzerothCore: log in, make a character, enter the world.
func _ready() -> void:
	_main = MAIN.instantiate()
	add_child(_main)
	_glue = _main.get_node("%Glue")
	_select = _glue.get_node("%CharacterSelect")
	_create = _glue.get_node("%CharacterCreate")
	WowClient.session.characters_received.connect(_on_characters_received)
	_run.call_deferred()


func _run() -> void:
	var login: LoginScreen = _glue.get_node("%AccountLogin")
	var dialog: GlueDialog = _glue.get_node("%GlueDialog")
	_check(not (dialog.get_node("%GlueDialogButton3") as CanvasItem).visible,
			"the WotLK dialog's third button stays hidden")
	login.fill(REALMLIST, ACCOUNT, PASSWORD)
	await _frames(30)
	_capture("user://wotlk_login.png")
	# WOWDOT_MOTION samples the glue scene's loop, which runs for over a minute.
	if not OS.get_environment("WOWDOT_MOTION").is_empty():
		for second: int in [4, 10, 18, 22, 26, 40, 62]:
			await get_tree().create_timer(second - _elapsed).timeout
			_elapsed = second
			_capture("user://wotlk_login_%02d.png" % second)
	login.log_in()
	if not await _until(_select_ready, "the character screen shows"):
		return _finish()
	await _frames(30)
	_capture("user://wotlk_characters.png")
	if not await _survey_races():
		return _finish()
	if not _names().has(CHARACTER) and not await _make_character():
		return _finish()
	_select.select(_names().find(CHARACTER))
	_select.enter_world()
	if not await _until(func() -> bool: return _main.world != null, "the world scene appears"):
		return _finish()
	if not await _until(func() -> bool: return _main.world.player().active,
			"the player takes the world"):
		return _finish()
	var made: Dictionary = _character()
	print("%s, race %d class %d, in the world at %v" % [
		CHARACTER, made["race"], made["class"],
		WowCoords.from_godot(_main.world.player().global_position),
	])
	_check(WowClient.session.get_state() == WowSession.STATE_IN_WORLD,
			"the session reports being in the world")
	# A run cut short can leave the character dead, which every later step would trip over.
	WowClient.session.send_chat(WowSession.CHAT_SAY, ".revive")
	await _frames(60)
	_capture("user://wotlk_world.png")
	await _mirror_image()
	await _use_item()
	await _open_item()
	await _bar_toggles()
	await _glyph()
	await _gear_manager()
	await _dungeon_finder()
	await _achievements()
	await _currencies()
	await _arena_team()
	await _arena_queue()
	await _guild_bank()
	await _barbershop()
	await _calendar()
	await _totems()
	await _weapon_enchant()
	# The drive needs open ground ahead, which wherever the last run left the character may lack.
	if await _teleport("Wintergrasp", NORTHREND):
		await _vehicle()
		await _transport_sync()
	await _socketing()
	await _server_notices()
	await _channel_pane()
	await _macro_account_data()
	await _binding_account_data()
	await _quest_pois()
	_combat_log_text()
	var home: String = SpellText.describe(HEARTHSTONE_SPELL)
	var area: String = AreaInfo.area_name(WowClient.home_area)
	_check(not area.is_empty() and not home.contains("$") and home.contains(area),
			"the hearthstone names the bound home (%s)" % home)
	await _character_services()
	await _duplicate_name()
	_finish()


# A GM flags the character for a customize and a rename, which the character screen then runs.
func _character_services() -> void:
	var session: WowSession = WowClient.session
	session.send_chat(WowSession.CHAT_SAY, ".character customize %s" % CHARACTER)
	session.send_chat(WowSession.CHAT_SAY, ".character rename %s" % CHARACTER)
	await _frames(60)
	if not await _log_out():
		return
	var index: int = _names().find(CHARACTER)
	var customize: BaseButton = _select.get_node("%%CharSelectCharacterCustomize%d" % (index + 1))
	if not _check(customize.visible, "the character list offers the customize service"):
		return
	var style: int = _character()["hair_style"]
	customize.pressed.emit()
	if not await _until(func() -> bool: return _create.visible, "customizing opens creation"):
		return
	var next_style: BaseButton = _create.get_node("%CharacterCustomizationButtonFrame3RightButton")
	next_style.pressed.emit()
	await _frames(30)
	_capture("user://wotlk_customize.png")
	var seen: int = _enumerations
	(_create.get_node("%CharCreateOkayButton") as BaseButton).pressed.emit()
	if await _until(func() -> bool: return _enumerations > seen, "the customized list returns"):
		_check(_character()["hair_style"] != style, "the new hair style is saved")
	if not await _rename(CHARACTER, RENAMED):
		return
	# The rename cleared the flag, so it is set again in the world to put the old name back.
	if not await _enter(RENAMED):
		return
	session.send_chat(WowSession.CHAT_SAY, ".character rename %s" % RENAMED)
	await _frames(60)
	if await _log_out():
		await _rename(RENAMED, CHARACTER)


func _duplicate_name() -> void:
	var dialog: Label = _glue.get_node("%GlueDialog").get_node("%GlueDialogText")
	var expected: String = WowStrings.get_text("CHAR_CREATE_NAME_IN_USE")
	WowClient.session.create_character({"name": CHARACTER})
	await _until(func() -> bool: return dialog.text == expected,
			"creating a second %s reports the name in use" % CHARACTER)


# Shift right-clicking a socketed item opens socketing; two dropped gems go in with one press.
func _socketing() -> void:
	var session: WowSession = WowClient.session
	for entry: int in [SOCKETED_ITEM] + GEMS:
		session.send_chat(WowSession.CHAT_SAY, ".additem %d" % entry)
		if not await _until(func() -> bool: return Inventory.find_item(entry).x >= 0 \
				and not session.get_item_info(entry).is_empty(), "item %d arrives" % entry):
			return
	var at: Vector2i = Inventory.find_item(SOCKETED_ITEM)
	var item: int = Inventory.container_item(at.x, at.y)
	var frame: ItemSocketingFrame = get_tree().root.find_child("ItemSocketingFrame", true, false)
	frame.show()
	frame.open(item)
	await _frames(5)
	_check(Gems.socket_colors(SOCKETED_ITEM).size() == 2, "the sneakers show two sockets")
	for i: int in GEMS.size():
		var gem: Vector2i = Inventory.find_item(GEMS[i])
		frame.place_gem(Inventory.wire_address(gem.x, gem.y), i)
	var button: BaseButton = frame.get_node("%ItemSocketingSocketButton")
	_check(not button.disabled, "placed gems enable Socket Gems")
	button.pressed.emit()
	if await _until(func() -> bool: return Gems.socket_enchant(item, 1) != 0,
			"the server sockets the gems"):
		_check(Gems.enchant_gem(Gems.socket_enchant(item, 0)) == GEMS[0],
				"the red socket holds the red gem")
	_capture("user://wotlk_socketing.png")
	frame.close_requested.emit()
	# The gems are used up; the sneakers would pile up run after run.
	Inventory.destroy(Inventory.wire_address(at.x, at.y), 1)
	await _until(func() -> bool: return Inventory.container_item(at.x, at.y) == 0,
			"the sneakers are destroyed")


# Mirror Image's clones ask the server for the caster's look and are redrawn wearing it.
func _mirror_image() -> void:
	var looks: Dictionary = _main.world._entities._mirror_looks
	var before: int = looks.size()
	WowClient.session.send_chat(WowSession.CHAT_SAY, ".cast %d" % MIRROR_IMAGE_SPELL)
	if await _until(func() -> bool: return looks.size() > before,
			"a mirror image takes the caster's look"):
		var look: Dictionary = looks.values().back()
		_check(look.get("equipment", PackedInt32Array()).size() > 0,
				"the mirror image wears the caster's items")


# Entering the world as a character flagged for rename asks for the new name first.
func _rename(from: String, to: String) -> bool:
	_select.select(_names().find(from))
	_select.enter_world()
	var dialog: Control = _select.get_node("%CharacterRenameDialog")
	if not _check(dialog.visible, "entering %s asks for a new name" % from):
		return false
	await _frames(30)
	_capture("user://wotlk_rename.png")
	(_select.get_node("%CharacterRenameEditBox") as LineEdit).text = to
	(_select.get_node("%CharacterRenameButton1") as BaseButton).pressed.emit()
	return await _until(func() -> bool: return _names().has(to), "%s is renamed %s" % [from, to])


func _log_out() -> bool:
	var seen: int = _enumerations
	WowClient.session.logout()
	return await _until(func() -> bool: return _select.visible and _enumerations > seen,
			"logging out returns to the character list")


func _enter(character_name: String) -> bool:
	_select.select(_names().find(character_name))
	_select.enter_world()
	return await _until(
		func() -> bool: return WowClient.session.get_state() == WowSession.STATE_IN_WORLD \
				and _main.world != null and _main.world.player().active,
		"%s enters the world" % character_name,
	)


# A melee hit and a dodge read as the 3.3.5 combat log's full text lines.
func _combat_log_text() -> void:
	var me: int = WowClient.session.get_player_guid()
	var hit: CombatEvents.CombatEvent = CombatEvents.CombatEvent.new(CombatEvents.Kind.MELEE)
	hit.source = me
	hit.target = me
	hit.amount = 7
	hit.school = 1
	var line: String = CombatLogFrame.format(hit)
	_check(line == "%s's melee swing hits %s for 7 Physical." % [CHARACTER, CHARACTER],
			"a melee hit reads as the stock full text line (%s)" % line)
	hit.outcome = CombatEvents.Outcome.DODGE
	line = CombatLogFrame.format(hit)
	_check(line == "%s's attack was dodged by %s." % [CHARACTER, CHARACTER],
			"a dodge reads as the stock full text line (%s)" % line)


# A Mulgore quest's objective shows on the world map as a numbered POI over its shaded area.
func _quest_pois() -> void:
	var session: WowSession = WowClient.session
	session.send_chat(WowSession.CHAT_SAY, ".quest add %d" % POI_QUEST)
	await _until(func() -> bool: return QuestLog.slots().any(
		func(slot: int) -> bool: return QuestLog.quest_id(slot) == POI_QUEST
	), "the POI quest enters the log")
	var press: InputEventAction = InputEventAction.new()
	press.action = "toggle_world_map"
	press.pressed = true
	Input.parse_input_event(press)
	var map: WorldMapFrame = get_tree().root.find_child("WorldMapFrame", true, false)
	var numbered: Callable = func() -> bool:
		return map.visible and map.find_children("*", "WorldMapMarker", true, false).any(
			func(marker: WorldMapMarker) -> bool:
				return marker.kind == WorldMapMarker.Kind.QUEST_POI
		)
	if await _until(numbered, "the world map numbers the quest's objective"):
		await _frames(30)
		_capture("user://wotlk_quest_poi.png")
	map.close_requested.emit()
	await _second_quest_slot()
	session.send_chat(WowSession.CHAT_SAY, ".quest remove %d" % POI_QUEST)


# A second quest lands in slot 1, which only reads right with the 3.3.5 five-field stride.
func _second_quest_slot() -> void:
	var session: WowSession = WowClient.session
	session.send_chat(WowSession.CHAT_SAY, ".quest add %d" % KILL_QUEST)
	session.send_chat(WowSession.CHAT_SAY, ".quest complete %d" % KILL_QUEST)
	var completed: Callable = func() -> bool:
		return QuestLog.quest_id(1) == KILL_QUEST and QuestLog.state(1) == QuestLog.State.COMPLETE
	if await _until(completed, "the second quest reads complete in slot 1"):
		_check(QuestLog.counter(1, 0) == KILL_QUEST_COUNT,
				"slot 1's kill counter reads %d" % QuestLog.counter(1, 0))
		_check(QuestLog.state(0) == QuestLog.State.ACTIVE, "slot 0's quest still reads active")
	session.send_chat(WowSession.CHAT_SAY, ".quest remove %d" % KILL_QUEST)


# Saving the key bindings stores the stock bindings cache, W moving forward among them.
func _binding_account_data() -> void:
	var stored: Array[String] = [""]
	var on_received: Callable = func(type: AccountData.Type, text: String) -> void:
		if type == AccountData.Type.GLOBAL_BINDINGS:
			stored[0] = text
	WowClient.account_data.received.connect(on_received)
	KeyBindings.save()
	WowClient.account_data.request(AccountData.Type.GLOBAL_BINDINGS)
	await _until(func() -> bool: return stored[0].contains("bind W MOVEFORWARD"),
			"the key bindings are stored in the server's account data")
	WowClient.account_data.received.disconnect(on_received)
	_check(KeyBindings.binding_text("move_forward", 0) == "W",
			"reading the stored bindings back keeps W on moving forward")


# A new account macro reaches the server's account data and reads back from it.
func _macro_account_data() -> void:
	var macros: Macros = WowClient.macros
	var id: int = macros.create(MACRO_NAME, ActionButton.MISSING_MACRO_ICON, false)
	macros.set_body(id, MACRO_BODY)
	var stored: Array[String] = [""]
	var on_received: Callable = func(type: AccountData.Type, text: String) -> void:
		if type == AccountData.Type.GLOBAL_MACROS:
			stored[0] = text
	WowClient.account_data.received.connect(on_received)
	WowClient.account_data.request(AccountData.Type.GLOBAL_MACROS)
	var saved: Callable = func() -> bool:
		return stored[0].contains(MACRO_NAME) and stored[0].contains(MACRO_BODY)
	await _until(saved, "the macro is stored in the server's account data")
	WowClient.account_data.received.disconnect(on_received)
	var kept: bool = macros.ids(false).any(
		func(macro: int) -> bool: return macros.info(macro).get("name", "") == MACRO_NAME
	)
	_check(kept, "the macro survives the server's copy replacing the local set")
	for macro: int in macros.ids(false):
		if macros.info(macro).get("name", "") == MACRO_NAME:
			macros.delete(macro)


# The social window's Chat tab lists the joined channels and the first one's members.
func _channel_pane() -> void:
	var press: InputEventAction = InputEventAction.new()
	press.action = "toggle_social"
	press.pressed = true
	Input.parse_input_event(press)
	var social: FriendsFrame = get_tree().root.find_child("FriendsFrame", true, false)
	if not await _until(func() -> bool: return social.visible, "the social window opens"):
		return
	(social.get_node("%FriendsFrameTab4") as BaseButton).pressed.emit()
	var first: Label = social.get_node("%ChannelButton1Text")
	var member: Label = social.get_node("%ChannelMemberButton1").get_node("Frame/Name")
	var listed: Callable = func() -> bool:
		return first.is_visible_in_tree() and member.text == CHARACTER
	if await _until(listed, "the Chat tab lists a channel and its roster names the character"):
		await _frames(30)
		_capture("user://wotlk_channels.png")
	social.close_requested.emit()


# An announcement, a new dungeon difficulty and a drink each print their stock chat line.
func _server_notices() -> void:
	var session: WowSession = WowClient.session
	session.send_chat(WowSession.CHAT_SAY, ".announce %s" % ANNOUNCEMENT)
	await _until(func() -> bool: return _chat_has("[SERVER]") and _chat_has(ANNOUNCEMENT),
			"an announcement prints as a server message")
	WowClient.difficulty.set_dungeon(HEROIC_DUNGEON)
	var heroic: String = WowStrings.format(WowStrings.get_text("ERR_DUNGEON_DIFFICULTY_CHANGED_S"),
			[WowStrings.get_text("DUNGEON_DIFFICULTY2")])
	_check(_chat_has(heroic), "choosing heroic dungeons prints the new difficulty")
	WowClient.difficulty.set_dungeon(0)
	session.set_selection(session.get_player_guid())
	session.send_chat(WowSession.CHAT_SAY, ".modify drunk 100")
	await _until(func() -> bool: return _chat_has(WowStrings.get_text("DRUNK_MESSAGE_SELF4")),
			"getting drunk prints the stock line")
	session.send_chat(WowSession.CHAT_SAY, ".modify drunk 0")
	session.set_selection(0)


func _chat_has(fragment: String) -> bool:
	var chat: Node = get_tree().root.find_child("ChatFrame1", true, false)
	for line: RichTextLabel in chat.find_children("*", "RichTextLabel", true, false):
		if line.get_parsed_text().contains(fragment):
			return true
	return false


func _teleport(place: String, map_id: int) -> bool:
	WowClient.session.send_chat(WowSession.CHAT_SAY, ".tele " + place)
	if not await _until(func() -> bool: return WowClient.difficulty.map_id == map_id,
			"the GM teleport reaches %s" % place):
		return false
	# The ground under the new position streams in over the next second or two.
	await get_tree().create_timer(TELEPORT_SETTLE_SECONDS).timeout
	return true


# The seat map marks the driver's seat, and moving to a passenger seat hands the controls back.
func _vehicle_seats(demolisher: int) -> void:
	var vehicle: Vehicle = WowClient.vehicle
	var indicator: VehicleSeatIndicator = \
			get_tree().root.find_child("VehicleSeatIndicator", true, false)
	_check(vehicle.riding == demolisher and vehicle.seat == 0,
			"the driver sits in the demolisher's first seat")
	_check(indicator.visible and (indicator.get_node("%VehicleSeatIndicatorButton1PlayerIcon")
			as CanvasItem).visible, "the seat indicator marks the driver's seat")
	vehicle.switch_seat(DEMOLISHER_PASSENGER_SEAT)
	if not await _until(func() -> bool: return vehicle.seat == DEMOLISHER_PASSENGER_SEAT,
			"the player moves to a passenger seat"):
		return
	await _frames(30)
	_check(vehicle.driving == 0, "a passenger seat hands the controls back")
	_check((indicator.get_node("%VehicleSeatIndicatorButton2PlayerIcon") as CanvasItem).visible \
			and not (indicator.get_node("%VehicleSeatIndicatorButton1PlayerIcon")
			as CanvasItem).visible, "the seat indicator follows the player to its new seat")
	_capture("user://wotlk_vehicle_seats.png")


# A spawned demolisher taken by spellclick is driven forward, then left from the vehicle bar.
func _vehicle() -> void:
	var session: WowSession = WowClient.session
	var me: int = session.get_player_guid()
	var vehicles: Array[int] = []
	var on_created: Callable = func(guid: int, _type_id: int) -> void:
		if session.get_field(guid, "OBJECT_FIELD_ENTRY") == DEMOLISHER:
			vehicles.append(guid)
	session.object_created.connect(on_created)
	session.send_chat(WowSession.CHAT_SAY, ".aura %d" % LIEUTENANT_SPELL)
	session.send_chat(WowSession.CHAT_SAY, ".npc add temp %d" % DEMOLISHER)
	var spawned: bool = await _until(func() -> bool: return not vehicles.is_empty(),
			"a demolisher spawns")
	session.object_created.disconnect(on_created)
	if not spawned:
		return
	var payload: PackedByteArray = []
	payload.resize(8)
	payload.encode_u64(0, vehicles[0])
	session.send_packet("CMSG_SPELLCLICK", payload)
	if not await _until(func() -> bool: return WowClient.vehicle.driving == vehicles[0],
			"the spellclick hands the demolisher to the player"):
		return
	var start: Vector3 = session.get_object_position(vehicles[0])
	Input.action_press("move_forward")
	await get_tree().create_timer(DRIVE_SECONDS).timeout
	Input.action_release("move_forward")
	await _frames(30)
	_capture("user://wotlk_vehicle.png")
	_check(WowClient.vehicle.driving == vehicles[0],
			"the demolisher is still driven after the drive")
	var leave: BaseButton = get_tree().root.find_child("VehicleMenuBarLeaveButton", true, false)
	_check(leave.is_visible_in_tree(), "the vehicle bar offers a way out of the vehicle")
	var main_bar: Control = get_tree().root.find_child("MainMenuBar", true, false)
	_check(not main_bar.visible, "the vehicle bar replaces the main action bar")
	await _vehicle_seats(vehicles[0])
	leave.pressed.emit()
	var out: Callable = func() -> bool:
		return WowClient.vehicle.driving == 0 and WowClient.vehicle.riding == 0
	if await _until(out, "the player gets out"):
		await _frames(60)
		var moved: float = session.get_object_position(me).distance_to(start)
		print("vehicle: the player stepped out %.1f yards from where the drive began" % moved)
		_check(moved > DRIVE_MIN_YARDS, "the server took the drive")
	session.send_chat(WowSession.CHAT_SAY, ".unaura %d" % LIEUTENANT_SPELL)
	# Temporary spawns outlive the run, and a pile of them at the start blocks the next drive.
	session.set_selection(vehicles[0])
	session.send_chat(WowSession.CHAT_SAY, ".npc delete")
	session.set_selection(0)


# A sharpening stone or weightstone used on the main hand shows a temporary enchant and its time.
func _weapon_enchant() -> void:
	var session: WowSession = WowClient.session
	var weapon: int = Inventory.equipped(Inventory.Slot.MAIN_HAND)
	var subclass: int = session.get_item_info(Inventory.entry(weapon)).get("subclass", 0)
	var stone: int = WEIGHTSTONE if subclass in MACE_SUBCLASSES else SHARPENING_STONE
	session.send_chat(WowSession.CHAT_SAY, ".additem %d" % stone)
	if not await _until(func() -> bool: return Inventory.find_item(stone).x >= 0,
			"the stone arrives"):
		return
	await _until(func() -> bool: return not session.get_item_info(stone).is_empty(),
			"the stone's query")
	var at: Vector2i = Inventory.find_item(stone)
	ItemTargeting.use_item(
		Inventory.wire_address(at.x, at.y), ItemTargeting.targets(TARGET_FLAG_ITEM, weapon)
	)
	var frame: TemporaryEnchantFrame = \
			get_tree().root.find_child("TemporaryEnchantFrame", true, false)
	var timed: Label = frame.get_node("%TempEnchant1Duration")
	if await _until(func() -> bool: return frame.visible and timed.visible,
			"the sharpened weapon shows its temporary enchant and time"):
		await _frames(30)
		_capture("user://wotlk_temp_enchant.png")


# SMSG_TOTEM_CREATED fed straight in: earth comes before fire, as TOTEM_PRIORITIES has it.
func _totems() -> void:
	var frame: TotemFrame = get_tree().root.find_child("TotemFrame", true, false)
	for totem: Array in [[0, FIRE_TOTEM_SPELL], [1, EARTH_TOTEM_SPELL]]:
		var payload: PackedByteArray = []
		payload.resize(17)
		payload.encode_u8(0, totem[0])
		payload.encode_u64(1, 0x0130000001000000 + totem[0])
		payload.encode_u32(9, 60000)
		payload.encode_u32(13, totem[1])
		WowClient.session.packet_received.emit("SMSG_TOTEM_CREATED", payload)
	_check(frame.visible and (frame.get_node("%TotemFrameTotem2") as CanvasItem).visible,
			"two totems fill two totem buttons")
	await _frames(30)
	_capture("user://wotlk_totems.png")
	var first: TextureRect = frame.get_node("%TotemFrameTotem1IconTexture")
	_check(first.texture == WowAssets.spells.icon(EARTH_TOTEM_SPELL),
			"the earth totem takes the first button")
	var destroyed: PackedInt64Array = [0x0130000001000000, 0x0130000001000001]
	WowClient.session.objects_destroyed.emit(destroyed)
	_check(not frame.visible, "the totem frame hides once its totems are gone")


# The minimap clock opens this month's calendar once the server's calendar arrives.
func _calendar() -> void:
	var minimap: MinimapCluster = get_tree().root.find_child("MinimapCluster", true, false)
	(minimap.get_node("%GameTimeFrame") as BaseButton).pressed.emit()
	var frame: CalendarFrame = get_tree().root.find_child("CalendarFrame", true, false)
	var opened: Callable = func() -> bool:
		return frame.visible and WowClient.calendar.server_time > 0
	if not await _until(opened, "the calendar opens with the server's calendar"):
		return
	var now: Dictionary = frame.today()
	_check((frame.get_node("%CalendarMonthName") as Label).text \
			== WowStrings.get_text(CalendarFrame.MONTH_KEYS[now["month"] - 1]),
			"the calendar opens on the server's month")
	var festive: int = 0
	for i: int in CalendarFrame.DAYS_SHOWN:
		if (frame.get_node("%%CalendarDayButton%dEventTexture" % (i + 1)) as CanvasItem).visible:
			festive += 1
	print("calendar: %d holidays, %d events, %d days with holiday art" % [
		WowClient.calendar.holidays.size(), WowClient.calendar.events.size(), festive,
	])
	await _frames(30)
	_capture("user://wotlk_calendar.png")
	frame.close_requested.emit()


# Sitting in a spawned barber chair opens the shop, and a new hair style is paid for and worn.
func _barbershop() -> void:
	var session: WowSession = WowClient.session
	var me: int = session.get_player_guid()
	var chairs: Array[int] = []
	var on_created: Callable = func(guid: int, _type_id: int) -> void:
		if session.get_field(guid, "OBJECT_FIELD_ENTRY") == BARBER_CHAIR:
			chairs.append(guid)
	session.object_created.connect(on_created)
	session.send_chat(WowSession.CHAT_SAY, ".gobject add temp %d" % BARBER_CHAIR)
	var sat: bool = await _until(func() -> bool: return not chairs.is_empty(),
			"a barber chair spawns")
	session.object_created.disconnect(on_created)
	if not sat:
		return
	var payload: PackedByteArray = []
	payload.resize(8)
	payload.encode_u64(0, chairs[0])
	session.send_packet("CMSG_GAMEOBJ_USE", payload)
	var frame: BarberShopFrame = get_tree().root.find_child("BarberShopFrame", true, false)
	if not await _until(func() -> bool: return frame.visible, "the chair opens the barber shop"):
		return
	var style: int = (session.get_field(me, "PLAYER_BYTES") >> 16) & 0xFF
	(frame.get_node("%BarberShopFrameSelector1Next") as BaseButton).pressed.emit()
	_check(WowClient.barbershop.preview.get("hair_style", style) != style,
			"the next hair style is previewed on the player")
	await _frames(30)
	_capture("user://wotlk_barbershop.png")
	(frame.get_node("%BarberShopFrameOkayButton") as BaseButton).pressed.emit()
	var restyled: Callable = func() -> bool:
		return (session.get_field(me, "PLAYER_BYTES") >> 16) & 0xFF != style
	await _until(restyled, "the paid for hair style is worn")
	_check(not frame.visible, "the barber shop closes after the haircut")


# A GM-made guild buys its first tab at a spawned vault, then money and a stack go in and out.
func _guild_bank() -> void:
	var session: WowSession = WowClient.session
	var bank: GuildBank = WowClient.guild_bank
	var vaults: Array[int] = []
	var on_created: Callable = func(guid: int, _type_id: int) -> void:
		if session.get_field(guid, "OBJECT_FIELD_ENTRY") == GUILD_VAULT:
			vaults.append(guid)
	session.object_created.connect(on_created)
	# A run stopped part way leaves its guild behind, which would keep the create from working.
	session.send_chat(WowSession.CHAT_SAY, '.guild delete "%s"' % GUILD)
	await _frames(30)
	session.send_chat(WowSession.CHAT_SAY, '.guild create "%s"' % GUILD)
	session.send_chat(WowSession.CHAT_SAY, ".modify money %d" % GUILD_BANK_MONEY)
	session.send_chat(WowSession.CHAT_SAY, ".additem %d %d" % [WATER, 5])
	session.send_chat(WowSession.CHAT_SAY, ".gobject add temp %d" % GUILD_VAULT)
	if not await _until(func() -> bool: return not vaults.is_empty(), "a guild vault spawns"):
		return
	bank.activate(vaults[0])
	var frame: GuildBankFrame = get_tree().root.find_child("GuildBankFrame", true, false)
	if not await _until(func() -> bool: return frame.visible, "the vault opens the guild bank"):
		return
	(frame.get_node("%GuildBankFramePurchaseButton") as BaseButton).pressed.emit()
	if not await _until(func() -> bool: return bank.tabs.size() == 1,
			"the first bank tab is bought"):
		return
	bank.query_tab(0)
	bank.deposit_money(COPPER)
	await _until(func() -> bool: return bank.money == COPPER, "money goes into the bank")
	var at: Vector2i = Inventory.find_item(WATER)
	if at.x >= 0 and frame.deposit(at.x, at.y):
		var water_slot: Callable = func() -> int:
			var slots: Array = bank.items.get(0, [])
			for slot: int in slots.size():
				if slots[slot].get("item", 0) == WATER:
					return slot
			return -1
		if await _until(func() -> bool: return water_slot.call() >= 0,
				"a bag stack goes into the bank tab"):
			await _frames(30)
			_capture("user://wotlk_guild_bank.png")
			var slot: int = water_slot.call()
			bank.withdraw_item(0, slot)
			await _until(func() -> bool: return bank.items[0][slot].is_empty(),
					"the stack comes back out of the bank")
	await _guild_bank_tabs(frame)
	frame.close_requested.emit()
	await _guild_popups()
	session.object_created.disconnect(on_created)
	session.send_chat(WowSession.CHAT_SAY, '.guild delete "%s"' % GUILD)


# The log, money log and info tabs read back what the bank step just did.
func _guild_bank_tabs(frame: GuildBankFrame) -> void:
	var log_frame: WowScrollingMessageFrame = frame.get_node("%GuildBankMessageFrame")
	var deposited: String = WowStrings.get_text("GUILDBANK_DEPOSIT_FORMAT").split("%s")[1]
	(frame.get_node("%GuildBankFrameTab2") as BaseButton).pressed.emit()
	await _until(func() -> bool: return log_frame.all_text().contains(deposited),
			"the bank log lists the deposited stack")
	await _frames(30)
	_capture("user://wotlk_guild_bank_log.png")
	(frame.get_node("%GuildBankFrameTab3") as BaseButton).pressed.emit()
	await _until(func() -> bool: return log_frame.all_text().contains(deposited),
			"the money log lists the deposited money")
	(frame.get_node("%GuildBankFrameTab4") as BaseButton).pressed.emit()
	var info: TextEdit = frame.get_node("%GuildBankTabInfoEditBox")
	info.text = GUILD_BANK_TEXT
	(frame.get_node("%GuildBankInfoSaveButton") as BaseButton).pressed.emit()
	info.text = ""
	WowClient.guild_bank.query_text(0)
	await _until(func() -> bool: return info.text == GUILD_BANK_TEXT,
			"the tab info text saves and reads back")
	(frame.get_node("%GuildBankFrameTab1") as BaseButton).pressed.emit()


# The guild's information text saves, the event log shows the founder joining and /ginfo answers.
func _guild_popups() -> void:
	var social: FriendsFrame = get_tree().root.find_child("FriendsFrame", true, false)
	social.show_tab(FriendsFrame.Tab.GUILD)
	(social.get_node("%GuildFrameGuildInformationButton") as BaseButton).pressed.emit()
	(social.get_node("%GuildInfoEditBox") as TextEdit).text = GUILD_INFO_TEXT
	(social.get_node("%GuildInfoSaveButton") as BaseButton).pressed.emit()
	(social.get_node("%GuildFrameGuildInformationButton") as BaseButton).pressed.emit()
	var info: TextEdit = social.get_node("%GuildInfoEditBox")
	await _until(func() -> bool: return info.text == GUILD_INFO_TEXT,
			"the guild information text saves")
	(social.get_node("%GuildInfoGuildEventButton") as BaseButton).pressed.emit()
	var events: Label = social.get_node("%GuildEventMessage")
	var joined: String = WowStrings.format(WowStrings.get_text("GUILDEVENT_TYPE_JOIN"), [CHARACTER])
	await _until(func() -> bool: return events.text.contains(joined),
			"the guild event log shows the founder joining")
	(social.get_node("%GuildEventLogCloseButton") as BaseButton).pressed.emit()
	await _guild_member_detail(social)
	WowClient.session.send_packet("CMSG_GUILD_INFO", PackedByteArray())
	await _until(func() -> bool: return _chat_has(
		WowStrings.format(WowStrings.get_text("GUILD_NAME_TEMPLATE"), [GUILD])
	), "/ginfo names the guild")


# The founder's own row opens its member detail, whose public note edits through a popup.
func _guild_member_detail(social: FriendsFrame) -> void:
	var row: int = -1
	for i: int in FriendsFrame.GUILD_ROWS:
		var name_label: Label = social.get_node("%%GuildFrameButton%dName" % (i + 1))
		if (social.get_node("%%GuildFrameButton%d" % (i + 1)) as Control).visible \
		and name_label.text == CHARACTER:
			row = i
	if not _check(row >= 0, "the guild roster lists the founder"):
		return
	(social.get_node("%%GuildFrameButton%d" % (row + 1)) as BaseButton).pressed.emit()
	var detail: Control = social.get_node("%GuildMemberDetailFrame")
	_check(detail.visible and (social.get_node("%GuildMemberDetailName") as Label).text
			== CHARACTER, "a roster row opens its member's detail")
	var click: InputEventMouseButton = InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	(social.get_node("%GuildMemberNoteBackground") as Control).gui_input.emit(click)
	var popup: Control = get_tree().root.find_child("StaticPopup1", true, false)
	if not _check(popup.visible, "clicking the public note asks for a new one"):
		return
	(popup.get_node("%StaticPopup1EditBox") as LineEdit).text = GUILD_NOTE
	(popup.get_node("%StaticPopup1Button1") as BaseButton).pressed.emit()
	var note: Label = social.get_node("%PersonalNoteText")
	await _until(func() -> bool: return note.text == GUILD_NOTE,
			"the public note saves and shows in the member detail")
	(social.get_node("%GuildMemberDetailCloseButton") as BaseButton).pressed.emit()


# An arena battlemaster opens ArenaFrame, whose skirmish queue the server takes and lets go.
func _arena_queue() -> void:
	var session: WowSession = WowClient.session
	var masters: Array[int] = []
	var on_created: Callable = func(guid: int, _type_id: int) -> void:
		if session.get_field(guid, "OBJECT_FIELD_ENTRY") == ARENA_BATTLEMASTER:
			masters.append(guid)
	session.object_created.connect(on_created)
	session.send_chat(WowSession.CHAT_SAY, ".npc add temp %d" % ARENA_BATTLEMASTER)
	var spawned: bool = await _until(func() -> bool: return not masters.is_empty(),
			"an arena battlemaster spawns")
	session.object_created.disconnect(on_created)
	if not spawned:
		return
	var battlegrounds: Battlegrounds = WowClient.battlegrounds
	battlegrounds.ask(masters[0])
	var arena: ArenaFrame = get_tree().root.find_child("ArenaFrame", true, false)
	if await _until(func() -> bool: return arena.visible,
			"the arena battlemaster opens ArenaFrame"):
		(arena.get_node("%ArenaZone4") as BaseButton).pressed.emit()
		(arena.get_node("%ArenaFrameJoinButton") as BaseButton).pressed.emit()
		var queued: Callable = func() -> bool:
			return battlegrounds.queue(battlegrounds.slot_of(0)).get("status", 0) \
					== Battlegrounds.Status.WAIT_QUEUE
		if await _until(queued, "the skirmish queue takes the player"):
			battlegrounds.abandon(0)
			await _until(func() -> bool: return battlegrounds.slot_of(0) == -1,
					"leaving the skirmish queue empties its slot")
	session.set_selection(masters[0])
	session.send_chat(WowSession.CHAT_SAY, ".npc delete")
	session.set_selection(0)


# Inspecting oneself shows a learned talent's rank and the arena team on the PvP tab.
func _inspect_self() -> void:
	var session: WowSession = WowClient.session
	var me: int = session.get_player_guid()
	var talents: WowDBC = WowDBC.open(WowAssets.archive, "Talent")
	var talent: int = 0
	var first_rank: int = 0
	for row: int in talents.row_count():
		if talents.get_uint(row, "TabID") == ARMS_TAB and talents.get_uint(row, "Row") == 0 \
		and talents.get_uint(row, "Column") == 0:
			talent = talents.get_uint(row, "ID")
			first_rank = talents.get_uint(row, "RankSpell0")
	if first_rank not in session.get_known_spells():
		var payload: PackedByteArray = []
		payload.resize(8)
		payload.encode_u32(0, talent)
		session.send_packet("CMSG_LEARN_TALENT", payload)
		await _until(func() -> bool: return first_rank in session.get_known_spells(),
				"the first Arms talent is learned")
	var inspect: InspectFrame = get_tree().root.find_child("InspectFrame", true, false)
	inspect.inspect(me)
	(inspect.get_node("%InspectFrameTab3") as BaseButton).pressed.emit()
	var rank: Label = inspect.get_node("%InspectTalentFrameTalent1").get_node("%Rank")
	if await _until(func() -> bool: return rank.text == "1" and rank.is_visible_in_tree(),
			"the inspected talent tree shows the learned rank"):
		await _frames(30)
		_capture("user://wotlk_inspect_talents.png")
	(inspect.get_node("%InspectFrameTab2") as BaseButton).pressed.emit()
	var team_name: Label = inspect.get_node("%InspectPVPTeam1DataName")
	var named: Callable = func() -> bool:
		return team_name.text == ARENA_TEAM and team_name.is_visible_in_tree()
	if await _until(named, "the inspected PvP tab names the arena team"):
		await _frames(30)
		_capture("user://wotlk_inspect_pvp.png")
	inspect.close_requested.emit()


# A GM-made 2v2 team shows on the PvP frame with its roster, then the captain disbands it.
func _arena_team() -> void:
	var arena: ArenaTeams = WowClient.arena_teams
	WowClient.session.send_chat(WowSession.CHAT_SAY, '.arena create "%s" 2' % ARENA_TEAM)
	if not await _until(func() -> bool: return not arena.slot_info(0).is_empty(),
			"the new arena team fills the first team slot"):
		return
	var team_id: int = arena.slot_info(0)[ArenaTeams.Info.ID]
	var press: InputEventAction = InputEventAction.new()
	press.action = "toggle_pvp"
	press.pressed = true
	Input.parse_input_event(press)
	var frame: PVPParentFrame = get_tree().root.find_child("PVPParentFrame", true, false)
	var team_name: Label = frame.get_node("%PVPTeam1DataName")
	if await _until(func() -> bool: return frame.visible and team_name.text == ARENA_TEAM,
			"the PvP frame names the 2v2 team"):
		(frame.get_node("%PVPTeam1") as BaseButton).pressed.emit()
		var member: Label = frame.get_node("%PVPTeamDetailsButton1NameText")
		await _until(func() -> bool: return member.text == CHARACTER,
				"the team roster lists the captain")
		await _frames(30)
		_capture("user://wotlk_pvp.png")
	frame.show_tab(2)
	var battlegrounds: Battlegrounds = WowClient.battlegrounds
	var first: Label = frame.get_node("%BattlegroundType1Text")
	var listed: Callable = func() -> bool:
		return not first.text.is_empty() and battlegrounds.rewards.size() > 0
	if await _until(listed, "the battleground tab lists and describes a battleground"):
		await _frames(30)
		_capture("user://wotlk_pvp_battlegrounds.png")
		(frame.get_node("%PVPBattlegroundFrameJoinButton") as BaseButton).pressed.emit()
		var queued: Callable = func() -> bool:
			return battlegrounds.queue(0).get("status", 0) == Battlegrounds.Status.WAIT_QUEUE
		if await _until(queued, "joining from the PvP frame queues the character"):
			battlegrounds.abandon(battlegrounds.queue(0)["map_id"])
	frame.close_requested.emit()
	await _inspect_self()
	# Improved Heroic Strike, learned just above, takes a rage off Heroic Strike.
	var strike: String = SpellText.cost(HEROIC_STRIKE)
	_check(strike == WowStrings.get_text("RAGE_COST") % (HEROIC_STRIKE_RAGE - 1),
			"the talent's spell modifier lowers Heroic Strike's cost (%s)" % strike)
	arena.disband(team_id)
	await _until(func() -> bool: return arena.slot_info(0).is_empty(),
			"the disbanded team leaves the slot")


# A GM-granted achievement lands in the list or arrives as earned, and a granted title can be worn.
func _achievements() -> void:
	var session: WowSession = WowClient.session
	var achievements: Achievements = WowClient.achievements
	if not achievements.completed.has(ACHIEVEMENT):
		session.send_chat(WowSession.CHAT_SAY, ".achievement add %d" % ACHIEVEMENT)
		await _until(func() -> bool: return achievements.completed.has(ACHIEVEMENT),
				"the granted achievement is earned")
	_check(achievements.points() > 0, "completed achievements count their points")
	var me: int = session.get_player_guid()
	session.send_chat(WowSession.CHAT_SAY, ".titles add %d" % TITLE)
	await _frames(30)
	achievements.set_title(TITLE_BIT)
	var worn: Callable = func() -> bool:
		return session.get_field(me, "PLAYER_CHOSEN_TITLE") == TITLE_BIT
	if not await _until(worn, "the chosen title is worn"):
		return
	var character: CharacterFrame = get_tree().root.find_child("CharacterFrame", true, false)
	character.refresh()
	_check((character.get_node("%PlayerTitleFrameText") as Label).text == TITLE_NAME,
			"the paper doll names the worn title")
	achievements.set_title(TitlePickerFrame.NO_TITLE)
	await _until(func() -> bool: return session.get_field(me, "PLAYER_CHOSEN_TITLE") == 0,
			"the title comes off")
	session.send_chat(WowSession.CHAT_SAY, ".titles remove %d" % TITLE)
	var press: InputEventAction = InputEventAction.new()
	press.action = "toggle_achievements"
	press.pressed = true
	Input.parse_input_event(press)
	await _frames(30)
	var frame: AchievementFrame = get_tree().root.find_child("AchievementFrame", true, false)
	_check(frame.visible, "the achievement key opens the achievement frame")
	var points: Label = frame.get_node("%AchievementFrameHeaderPoints")
	_check(points.text == str(achievements.points()),
			"the achievement frame shows the points earned")
	var latest: Label = frame.get_node("%AchievementFrameSummaryAchievement1Label")
	_check(not latest.text.is_empty(), "the summary lists the latest achievement")
	_capture("user://wotlk_achievements.png")
	(frame.get_node("%AchievementFrameCategoriesContainerButton2") as BaseButton).pressed.emit()
	await _frames(30)
	_capture("user://wotlk_achievements_category.png")
	frame.close_requested.emit()


# Kalimdor's transports arrive as the map loads; each create block's path time must agree with it.
func _transport_sync() -> void:
	var session: WowSession = WowClient.session
	var transports: Transports = get_tree().root.find_child("Transports", true, false)
	var created: Dictionary[int, int] = {}
	var checked: Array[int] = []
	var on_created: Callable = func(guid: int, _type_id: int) -> void:
		created[guid] = session.get_object_path_time(guid)
	var on_registered: Callable = func(guid: int, entry: int) -> void:
		var data: PackedInt32Array = session.get_game_object_info(entry).get("data", [])
		var path: TransportPath = TransportPath.build(
			TaxiNodes.path_route(data[Transports.Data.PATH]),
			data[Transports.Data.SPEED], data[Transports.Data.ACCEL],
		)
		var at: Vector3 = WowCoords.to_godot(session.get_object_position(guid))
		var orientation: float = session.get_object_orientation(guid)
		var msec: int = created.get(guid, session.get_object_path_time(guid))
		var shift: int = path.sync_shift(msec, at, orientation)
		var place: Dictionary = path.locate(msec + shift)
		var turn: float = 0.0
		if place["toward"] != Vector3.ZERO:
			turn = absf(angle_difference(TransportPath.heading(place["toward"]), orientation))
		print("transport %d: path time off by %d ms, %.1f yd, heading off %.0f degrees" % [
			entry, shift, (place["at"] as Vector3).distance_to(at), rad_to_deg(turn),
		])
		_check(absi(shift) < TRANSPORT_SYNC_MSEC and rad_to_deg(turn) < TRANSPORT_SYNC_DEGREES,
				"transport %d sails the timetable its path time names" % entry)
		checked.append(entry)
	session.object_created.connect(on_created)
	transports.route_registered.connect(on_registered)
	if await _teleport("CampNarache", KALIMDOR):
		await _until(func() -> bool: return not checked.is_empty(),
				"a Kalimdor transport registers")
	transports.route_registered.disconnect(on_registered)
	session.object_created.disconnect(on_created)


# Badges of Justice fill a currency token slot and honor points a player field; the tab lists both.
func _currencies() -> void:
	var session: WowSession = WowClient.session
	var me: int = session.get_player_guid()
	session.send_chat(WowSession.CHAT_SAY, ".additem %d %d" % [BADGE_OF_JUSTICE, BADGES])
	# .modify honor applies to the selected player, so an NPC left targeted would refuse it.
	session.set_selection(0)
	session.send_chat(WowSession.CHAT_SAY, ".modify honor %d" % HONOR)
	var character: CharacterFrame = get_tree().root.find_child("CharacterFrame", true, false)
	var tokens: TokenFrame = character.get_node("%TokenFrame")
	var badge: String = ""
	var listed: Callable = func() -> bool:
		badge = str(session.get_item_info(BADGE_OF_JUSTICE).get("name", ""))
		return tokens.has_currencies() and not badge.is_empty() \
				and session.get_field(me, "PLAYER_FIELD_HONOR_CURRENCY") > 0 \
				and not session.get_item_info(TokenFrame.HONOR_POINTS_ITEM).is_empty()
	if not await _until(listed, "the granted currencies are known"):
		return
	# The gear manager step leaves the character frame open.
	if not character.is_visible_in_tree():
		var press: InputEventAction = InputEventAction.new()
		press.action = "toggle_character"
		press.pressed = true
		Input.parse_input_event(press)
	await _frames(30)
	_check((character.get_node("%CharacterFrameTab5") as CanvasItem).visible,
			"the currency tab shows once a currency is known")
	character.show_tab(CharacterFrame.Tab.CURRENCY)
	await _frames(30)
	var counts: Dictionary[String, String] = {}
	for i: int in TokenFrame.BUTTONS:
		var prefix: String = "%%TokenFrameContainerButton%d" % (i + 1)
		counts[(tokens.get_node(prefix + "Name") as Label).text] = \
				(tokens.get_node(prefix + "Count") as Label).text
	_check(int(counts.get(badge, "0")) >= BADGES, "the currency tab counts the badges")
	var honor: String = WowStrings.get_text("HONOR_POINTS")
	_check(counts.has(honor), "the currency tab lists honor points (%s)" % ", ".join(counts.keys()))
	_capture("user://wotlk_currency.png")
	character.close_requested.emit()
	session.send_chat(WowSession.CHAT_SAY, ".additem %d -%d" % [BADGE_OF_JUSTICE, BADGES])


# A one-player queue through the LFD frame: a proposal, the teleport in, and back out.
func _dungeon_finder() -> void:
	var session: WowSession = WowClient.session
	var finder: DungeonFinder = WowClient.dungeon_finder
	var said: PackedStringArray = []
	var maps: Array[int] = []
	session.chat_received.connect(func(line: Dictionary) -> void: said.append(line["text"]))
	session.world_entered.connect(
		func(map_id: int, _at: Vector3, _facing: float) -> void: maps.append(map_id)
	)
	if not await _set_solo_queue(true, said):
		return
	var press: InputEventAction = InputEventAction.new()
	press.action = "toggle_lfd"
	press.pressed = true
	Input.parse_input_event(press)
	var frame: LFDParentFrame = get_tree().root.find_child("LFDParentFrame", true, false)
	if await _until(func() -> bool: return not finder.random_dungeons.is_empty(),
			"the dungeon finder offers random dungeons"):
		await _frames(30)
		_capture("user://wotlk_lfd.png")
		(frame.get_node("%LFDQueueFrameFindGroupButton") as BaseButton).pressed.emit()
		var popup: LFDDungeonReadyPopup = \
				get_tree().root.find_child("LFDDungeonReadyPopup", true, false)
		if await _until(func() -> bool: return popup.visible, "the dungeon ready popup opens"):
			await _frames(30)
			_capture("user://wotlk_lfd_ready.png")
			var enter: BaseButton = popup.get_node("%LFDDungeonReadyDialogEnterDungeonButton")
			enter.pressed.emit()
			if await _until(func() -> bool: return not maps.is_empty(), "the group is sent in"):
				print("dungeon finder sent the group to map %d" % maps[0])
				finder.teleport(true)
				await _until(func() -> bool: return maps.size() > 1, "the teleport out lands")
			session.send_packet("CMSG_GROUP_DISBAND", PackedByteArray())
	await _set_solo_queue(false, said)


# .debug lfg toggles AzerothCore's one-player queue for every session, so it is set back after.
func _set_solo_queue(solo: bool, said: PackedStringArray) -> bool:
	for attempt: int in 2:
		said.clear()
		WowClient.session.send_chat(WowSession.CHAT_SAY, ".debug lfg")
		var answered: Callable = func() -> bool:
			return not said.is_empty() and said[-1].begins_with("LFG")
		if not await _until(answered, "the LFG debug toggle answers"):
			return false
		if said[-1].contains("1 player") == solo:
			return true
	return false


# The paper doll's gear manager saves a set through its popup and lists it.
func _gear_manager() -> void:
	var character: CharacterFrame = get_tree().root.find_child("CharacterFrame", true, false)
	var press: InputEventAction = InputEventAction.new()
	press.action = "toggle_character"
	press.pressed = true
	Input.parse_input_event(press)
	await _frames(5)
	(character.get_node("%GearManagerToggleButton") as BaseButton).pressed.emit()
	(character.get_node("%GearManagerDialogSaveSet") as BaseButton).pressed.emit()
	(character.get_node("%GearManagerDialogPopupEditBox") as LineEdit).text = GEAR_SET
	(character.get_node("%GearManagerDialogPopupButton1") as BaseButton).pressed.emit()
	(character.get_node("%GearManagerDialogPopupOkay") as BaseButton).pressed.emit()
	var sets: EquipmentSets = WowClient.equipment_sets
	if await _until(func() -> bool: return sets.find(GEAR_SET).get("guid", 0) != 0,
			"the gear manager's set is saved"):
		_check((character.get_node("%GearSetButton1Name") as Label).text == GEAR_SET,
				"the first gear set button names the saved set")
		await _frames(30)
		_capture("user://wotlk_gear_manager.png")
		sets.delete(sets.find(GEAR_SET))


# A glyph used through the socket path lands in PLAYER_FIELD_GLYPHS_1, and comes out again.
func _glyph() -> void:
	var session: WowSession = WowClient.session
	var me: int = session.get_player_guid()
	if session.get_field(me, "UNIT_FIELD_LEVEL") < GLYPH_LEVEL:
		session.send_chat(WowSession.CHAT_SAY, ".levelup %d" % (GLYPH_LEVEL - 1))
		if not await _until(
				func() -> bool: return session.get_field(me, "UNIT_FIELD_LEVEL") >= GLYPH_LEVEL,
				"the character reaches glyph level"):
			return
	session.send_chat(WowSession.CHAT_SAY, ".additem %d" % GLYPH)
	if not await _until(func() -> bool: return Inventory.find_item(GLYPH).x >= 0, "the glyph arrives"):
		return
	await _until(func() -> bool: return not session.get_item_info(GLYPH).is_empty(), "the glyph's query")
	var at: Vector2i = Inventory.find_item(GLYPH)
	WowClient.targeting.begin_glyph(Inventory.wire_address(at.x, at.y))
	WowClient.targeting.place_glyph(GLYPH_SOCKET)
	var field: int = session.field_index("PLAYER_FIELD_GLYPHS_1") + GLYPH_SOCKET
	if not await _until(func() -> bool: return session.get_field(me, field) != 0,
			"the glyph goes into the first minor socket"):
		return
	var payload: PackedByteArray = [GLYPH_SOCKET, 0, 0, 0]
	session.send_packet("CMSG_REMOVE_GLYPH", payload)
	await _until(func() -> bool: return session.get_field(me, field) == 0,
			"removing the glyph empties the socket")


# CMSG_USE_ITEM in the 3.3.5 layout: a drink the server accepts puts its aura on the player.
func _use_item() -> void:
	var session: WowSession = WowClient.session
	# Every run leaves a water behind, and a full backpack would refuse the items later steps add.
	while Inventory.find_item(WATER).x >= 0:
		var old: Vector2i = Inventory.find_item(WATER)
		Inventory.destroy(Inventory.wire_address(old.x, old.y),
				Inventory.stack_count(Inventory.container_item(old.x, old.y)))
		await _until(func() -> bool: return Inventory.container_item(old.x, old.y) == 0,
				"an old water is thrown away")
	session.send_chat(WowSession.CHAT_SAY, ".additem %d" % WATER)
	if not await _until(func() -> bool: return Inventory.find_item(WATER).x >= 0, "the water arrives"):
		return
	var at: Vector2i = Inventory.find_item(WATER)
	if not await _until(func() -> bool: return not session.get_item_info(WATER).is_empty(),
			"the water's item query answers"):
		return
	ItemTargeting.use_item(Inventory.wire_address(at.x, at.y))
	var me: int = session.get_player_guid()
	await _until(func() -> bool:
		for aura: Dictionary in session.get_auras(me):
			if aura["spell"] == DRINK_SPELL:
				return true
		return false, "using the water starts the drink")


# The extra action bars are the character's own: the server keeps them in PLAYER_FIELD_BYTES.
func _bar_toggles() -> void:
	var session: WowSession = WowClient.session
	var me: int = session.get_player_guid()
	var saved: Callable = func() -> int:
		return (session.get_field(me, "PLAYER_FIELD_BYTES") >> 16) & 0xFF
	var before: int = saved.call()
	WowAssets.interface.apply_bar_toggles(BAR_TOGGLES)
	session.send_packet("CMSG_SET_ACTIONBAR_TOGGLES", [WowAssets.interface.bar_toggles()])
	await _until(func() -> bool: return saved.call() == BAR_TOGGLES,
			"the server keeps the character's action bar toggles")
	WowAssets.interface.apply_bar_toggles(before)
	session.send_packet("CMSG_SET_ACTIONBAR_TOGGLES", [before])


# A grab bag carries the loot flag, so using it from the bags opens it to a loot window.
func _open_item() -> void:
	var session: WowSession = WowClient.session
	session.send_chat(WowSession.CHAT_SAY, ".additem %d" % GRAB_BAG)
	var arrived: Callable = func() -> bool:
		return Inventory.find_item(GRAB_BAG).x >= 0 \
				and not session.get_item_info(GRAB_BAG).is_empty()
	if not await _until(arrived, "the grab bag arrives"):
		return
	var at: Vector2i = Inventory.find_item(GRAB_BAG)
	var hud: Hud = get_tree().root.find_child("Hud", true, false)
	hud.use_container_item(at.x, at.y)
	var loot: LootFrame = get_tree().root.find_child("LootFrame", true, false)
	if await _until(func() -> bool: return loot.visible, "opening the grab bag shows its loot"):
		loot.close_requested.emit()
	# Left unlooted, the bag stays in the backpack for the next run to trip over.
	await _frames(30)
	var left: Vector2i = Inventory.find_item(GRAB_BAG)
	if left.x >= 0:
		Inventory.destroy(Inventory.wire_address(left.x, left.y), 1)


# Every race 3.3.5 offers, its classes out of CharBaseInfo and the scene behind it.
func _survey_races() -> bool:
	(_select.get_node("%CharSelectCreateCharacterButton") as BaseButton).pressed.emit()
	if not await _until(func() -> bool: return _create.visible, "the create screen opens"):
		return false
	var order: Array[int] = CharacterOptions.race_order()
	_check(order.size() == 10, "the create screen offers ten races")
	for index: int in order.size():
		var race: int = order[index]
		(_create.get_node("%%CharacterCreateRaceButton%d" % (index + 1)) as BaseButton) \
				.pressed.emit()
		await _frames(2)
		_capture("user://wotlk_create_%02d.png" % race)
		var classes: Array[int] = CharacterOptions.classes_for(race)
		var label: String = (_create.get_node("%CharacterCreateRaceLabel") as Label).text
		_check(label == CharacterOptions.race_name(race),
				"the screen names race %d, showing '%s'" % [race, label])
		_check(not classes.is_empty(), "race %d offers a class" % race)
		var blurb: String = (_create.get_node("%CharacterCreateRaceText") as Label).text
		_check(not blurb.contains("|n"), "race %d reads its blurb with real line breaks" % race)
		var names: PackedStringArray = []
		for class_id: int in classes:
			names.append(CharacterOptions.class_label(class_id))
		print("  %-12s %s" % [CharacterOptions.race_name(race), ", ".join(names)])
	await _frames(10)
	_capture("user://wotlk_create.png")
	(_create.get_node("%CharCreateBackButton") as BaseButton).pressed.emit()
	return await _until(_select_ready, "the character screen comes back")


func _make_character() -> bool:
	(_select.get_node("%CharSelectCreateCharacterButton") as BaseButton).pressed.emit()
	if not await _until(func() -> bool: return _create.visible, "the create screen opens"):
		return false
	(_create.get_node("%CharacterCreateNameEdit") as LineEdit).text = CHARACTER
	(_create.get_node("%CharCreateOkayButton") as BaseButton).pressed.emit()
	return await _until(func() -> bool: return _select_ready() and _names().has(CHARACTER),
			"%s is created" % CHARACTER)


func _select_ready() -> bool:
	return _select.visible and _enumerations > 0


func _on_characters_received(characters: Array) -> void:
	_characters = characters
	_enumerations += 1


func _character() -> Dictionary:
	for character: Dictionary in _characters:
		if character["name"] == CHARACTER:
			return character
	return {}


func _names() -> PackedStringArray:
	var names: PackedStringArray = []
	for character: Dictionary in _characters:
		names.append(character["name"])
	return names


func _until(condition: Callable, what: String) -> bool:
	var give_up: int = Time.get_ticks_msec() + STEP_TIMEOUT_MSEC
	while not condition.call():
		if WowClient.session.get_state() == WowSession.STATE_FAILED:
			_failures.append("%s (session failed)" % what)
			return false
		if Time.get_ticks_msec() > give_up:
			_failures.append(what)
			return false
		await get_tree().process_frame
	return true


func _frames(count: int) -> void:
	for i: int in count:
		await get_tree().process_frame


# Written only when a window is up, since a headless viewport has no texture.
func _capture(path: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	if get_viewport().get_texture() == null:
		return
	# A locked screen never asks for a frame, so draw one instead of saving the last one from before.
	RenderingServer.force_draw(false)
	get_viewport().get_texture().get_image().save_png(path)
	print("wrote ", ProjectSettings.globalize_path(path))


func _check(condition: bool, what: String) -> bool:
	if not condition:
		_failures.append(what)
	return condition


func _finish() -> void:
	for failure: String in _failures:
		printerr("FAIL: ", failure)
	print("glue_check: ", "OK" if _failures.is_empty() else "%d failed" % _failures.size())
	get_tree().quit(0 if _failures.is_empty() else 1)
