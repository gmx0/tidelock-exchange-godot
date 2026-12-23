extends SceneTree

var game
var failures := 0

func _initialize():
	call_deferred("run")

func check(ok: bool, detail: String):
	if not ok:
		failures += 1
		push_error(detail)

func click(i: int, button := MOUSE_BUTTON_LEFT, half := false):
	var event := InputEventMouseButton.new()
	event.position = game.POS[i] if i >= 0 else Vector2(480,160)
	event.global_position = event.position
	event.button_index = button
	event.shift_pressed = half
	for down in [true,false]:
		event.pressed = down
		root.push_input(event)

func key(code: int):
	var event := InputEventKey.new()
	event.keycode = code
	for down in [true,false]:
		event.pressed = down
		root.push_input(event)

func tick(seconds: float):
	for i in range(roundi(seconds/0.05)): game.advance(0.05)

func run():
	root.size = Vector2i(1100,720)
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_process(false)
	await process_frame
	check(game.paused and game.nodes[0].units == [6,0] and game.nodes[2].owner == 0,"Initial setup")
	game.next_ai = 1000.0 # isolate production invariants from the rival; victory below uses real AI.
	key(KEY_SPACE)
	tick(3.2)
	check(game.nodes[0].units == [6,0] and game.nodes[0].build == 0 and game.nodes[2].units == [0,0] and game.nodes[2].build == 0,"Cap and neutral production")
	key(KEY_SPACE)
	click(0)
	click(-1,MOUSE_BUTTON_RIGHT)
	check(game.fleets.is_empty() and game.nodes[0].units == [6,0],"Sea clicks cannot order")
	click(2,MOUSE_BUTTON_RIGHT)
	check(game.fleets.size()==1 and game.nodes[0].units == [0,0] and game.fleets[0].units == [6,0],"Dispatch exactly the ready group")
	tick(3.0)
	check(game.fleets[0].time == 0 and game.nodes[0].units == [0,0],"Paused dispatch cannot advance")
	key(KEY_SPACE)
	tick(3.0)
	check(game.nodes[0].units == [1,0] and game.fleets.any(func(f): return f.side==1 and f.units==[6,0]),"Refill stays at source while original flotilla travels")
	tick(1.6)
	check(game.nodes[2].owner == 0 and game.nodes[2].occupant == 1 and game.nodes[2].build == 0,"Neutral occupation before capture is not production")
	tick(2.1)
	check(game.nodes[2].owner == 1 and game.nodes[2].units == [6,0] and game.nodes[2].build == 0,"Capture changes ownership; at cap factory remains paused")
	click(2)
	click(0,MOUSE_BUTTON_RIGHT,true)
	check(game.nodes[2].units == [3,0],"Shift dispatch half")
	tick(3.0)
	check(game.nodes[2].units[0] >= 4,"Captured factory makes new craft")
	# Independent deterministic contested arrival. Opposing power removes
	# each party, interrupting capture. No progress survives an attack.
	game.reset()
	game.arrive({"b":2,"side":1,"units":[2,0]})
	game.nodes[2].capture = 1.8
	game.arrive({"b":2,"side":2,"units":[2,0]})
	check(game.nodes[2].owner==0 and game.nodes[2].capture==0 and game.nodes[2].units==[0,0],"Contested capture resets")
	# Reinforcements are not bounded by manufacturing capacity.
	game.arrive({"b":0,"side":1,"units":[4,0]})
	check(game.nodes[0].units==[10,0],"Arrivals cannot disappear at production cap")
	key(KEY_SPACE); tick(3.0)
	check(game.nodes[0].units==[10,0],"No production above cap")
	key(KEY_R)
	check(game.paused and game.elapsed==0 and game.hold==0 and game.fleets.is_empty() and game.nodes[0].units==[6,0] and game.nodes[2].owner==0,"Retry fully resets")
	# Normal input victory route: send both docks towards adjacent locks.
	click(0); click(2,MOUSE_BUTTON_RIGHT)
	click(1); click(3,MOUSE_BUTTON_RIGHT)
	key(KEY_SPACE)
	tick(8.0)
	click(0); click(2,MOUSE_BUTTON_RIGHT)
	click(1); click(3,MOUSE_BUTTON_RIGHT)
	tick(13.0)
	check(game.outcome=="EXCHANGE SECURED","Two-lock victory via player orders, got "+game.outcome)
	key(KEY_R); key(KEY_SPACE)
	tick(57.0)
	check(game.outcome=="EXCHANGE LOST","Idle loss")
	key(KEY_R)
	check(game.outcome=="" and game.paused,"Restart after loss")
	if failures==0: print("TIDELOCK TEST PASSED: routed dispatch, pause, cap, refill, neutral/captured production, contest, reinforcement overflow, victory, defeat, retry")
	game.queue_free()
	await process_frame
	quit(1 if failures else 0)
