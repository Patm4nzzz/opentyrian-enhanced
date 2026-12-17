## Shop purchase list (MENU_UPGRADE_SUB): hovering a row never changes the
## selection, only a click does.
##
## Owner's bug: passing the pointer over a weapon fitted it (money, power
## arrows, demo) without any click; crossing "None" on the way to the power
## arrows even refunded the gun and hid the arrows.
extends GdUnitTestSuite


func before() -> void:
	EndlessSession.stop()
	Game.modes = PackedInt32Array()
	TyrianControls.install()


func after() -> void:
	Music.release_streams()
	Sfx.release_streams()
	TyrianMouse.inactive = true
	Game.campaign_active = false


func after_test() -> void:
	for child in Effects.game_viewport.get_children():
		child.queue_free()
		Effects.game_viewport.remove_child(child)
	await get_tree().process_frame
	TyrianMouse.inactive = true


static func _motion(x: float, y: float) -> InputEventMouseMotion:
	var ev := InputEventMouseMotion.new()
	ev.position = Vector2(x, y)
	ev.relative = Vector2(1, 1)
	return ev


## Rows of MENU_UPGRADE_SUB: (y - 38) / 26 + 2 (game_menu.c:mouseSelectionY).
static func _row_y(row: int) -> float:
	return 38.0 + 26.0 * (row - 2) + 1.0


## Front Gun list of the episode 1 shop, 40000 credits (several affordable guns).
func _open_front_gun_list() -> Node:
	Game.loadout = PackedInt32Array([1, 1, 1, 0, 1, 4, 2, 0, 0, 0, 40000])
	Game.campaign_active = true
	Game.episode = 1
	Game.main_level = 4
	var r: Dictionary = Game.campaign().run_script(1, 4, 2, 1, true)
	Game.shop_section = int(r.get("section", 4))
	Game.map_planets = PackedInt32Array()
	var mi := 0
	while r.has("planet%d" % mi):
		Game.map_planets.append(r["planet%d" % mi])
		mi += 1
	Game.set_shop(r, 0)
	Game.debrief = {"cube_max": 0}
	var shop: Node = Game.goto_scene(Game.SCENE_SHOP)
	var w := 0
	while (shop.get("_shop") == null or not shop.idle) and w < 600:
		await get_tree().process_frame
		w += 1
	# Root: Upgrade Ship (sel 4), then Front Gun (sel 3).
	shop.handle_action(TyrianControls.DOWN)
	shop.handle_action(TyrianControls.DOWN)
	shop.handle_action(TyrianControls.ACCEPT)
	shop.handle_action(TyrianControls.DOWN)
	shop.handle_action(TyrianControls.ACCEPT)
	TyrianMouse.inactive = false
	return shop


func _sel(shop: Node) -> int:
	return int(shop._state["sel"])


func _click(x: float, y: float) -> InputEventMouseButton:
	var ev := InputEventMouseButton.new()
	ev.position = Vector2(x, y)
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = true
	return ev


func test_hover_never_selects() -> void:
	var shop: Node = await _open_front_gun_list()
	assert_int(int(shop._state["menu"])).is_equal(shop.MENU_UPGRADE_SUB)
	var done: int = int(shop._state["menu_choices"])
	var start := _sel(shop)
	var target := 3 if start == 2 else 2
	assert_int(target).is_less(done)
	shop.handle_mouse(_motion(220, _row_y(target)))
	shop.handle_mouse(_motion(221, _row_y(target)))
	for i in 30:
		await get_tree().process_frame
	assert_int(_sel(shop)).override_failure_message("hovering selected the row").is_equal(start)


func test_click_selects() -> void:
	var shop: Node = await _open_front_gun_list()
	var start := _sel(shop)
	var target := 3 if start == 2 else 2
	shop.handle_mouse(_motion(220, _row_y(target)))
	shop.handle_mouse(_click(220, _row_y(target)))
	assert_int(_sel(shop)).override_failure_message("click did not select the row").is_equal(target)
	assert_int(int(shop._state["menu"])).is_equal(shop.MENU_UPGRADE_SUB)


## The owner's gesture: on a gun, the pointer leaves the column down-left
## toward the right power arrow (x 119-131, y 149-168) and crosses the "Done"
## row on the way. The gun stays selected and its arrows stay usable.
func test_crossing_a_row_on_the_way_to_the_power_arrows_keeps_the_gun() -> void:
	var shop: Node = await _open_front_gun_list()
	var done: int = int(shop._state["menu_choices"])
	var start := _sel(shop)
	var gun := 3 if start == 2 else 2
	shop.handle_mouse(_click(220, _row_y(gun)))
	assert_int(_sel(shop)).is_equal(gun)
	for row in range(gun + 1, done + 1):
		shop.handle_mouse(_motion(200, _row_y(row)))
	shop.handle_mouse(_motion(160, 155))
	shop.handle_mouse(_motion(126, 158))
	await get_tree().process_frame
	assert_int(_sel(shop)).override_failure_message("a row crossed in passing became the selection").is_equal(gun)
	assert_int(int(shop._state["menu"])).is_equal(shop.MENU_UPGRADE_SUB)
