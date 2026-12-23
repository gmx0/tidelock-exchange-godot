extends Node2D
## A small real-time network strategy game. Only docked groups receive orders.

const WIDTH := 1100
const HEIGHT := 720
const LIMIT := 56.0
const HOLD_TIME := 7.0
const CAPTURE_TIME := 2.1
const LINKS := [[0,2],[0,1],[1,3],[2,3],[2,4],[3,5],[4,5]]
const POS := [Vector2(160,260),Vector2(160,510),Vector2(550,260),Vector2(550,510),Vector2(940,260),Vector2(940,510)]
const NAMES := ["HAVEN","SLIPWAY","TIDELOCK","DEEPLOCK","CINDER","FURNACE"]
const TEAL := Color("#68e0d5")
const RED := Color("#f29a74")
const NEUTRAL := Color("#b5bba5")
const BG := Color("#0b1922")
const TEXT := Color("#e5eee8")
const MUTED := Color("#8ba5a8")
const GOLD := Color("#efc96c")
var nodes: Array = []
var fleets: Array = []
var selected := -1
var paused := true
var elapsed := 0.0
var hold := 0.0
var next_ai := 6.0
var outcome := ""
var notice := ""
var font: Font

func _ready():
	font = ThemeDB.fallback_font
	reset()

func reset():
	nodes.clear()
	fleets.clear()
	for i in range(6):
		var side := 1 if i < 2 else (2 if i >= 4 else 0)
		var kind := 0 if i % 2 == 0 else 1
		var cap := 6 if kind == 0 else 4
		var units := [0, 0]
		if side == 1: units[kind] = cap
		elif side == 2: units[kind] = 3 if kind == 0 else 2
		nodes.append({"owner":side,"occupant":side,"kind":kind,"cap":cap,"period":2.8 if kind == 0 else 3.8,"build":0.0,"capture":0.0,"units":units})
	selected = -1
	paused = true
	elapsed = 0.0
	hold = 0.0
	next_ai = 6.0
	outcome = ""
	notice = "Select HAVEN or SLIPWAY. Send a ready group to a connected platform."
	queue_redraw()

func count_units(group: Array) -> int:
	return int(group[0]) + int(group[1])

func power(group: Array) -> int:
	return int(group[0]) + 2 * int(group[1])

func connected(a: int, b: int) -> bool:
	for edge in LINKS:
		if (edge[0] == a and edge[1] == b) or (edge[0] == b and edge[1] == a): return true
	return false

func eligible(node: Dictionary, side: int) -> bool:
	return node.owner == side and node.occupant == side and count_units(node.units) > 0

func dispatch(a: int, b: int, side: int, half: bool = false) -> bool:
	if a < 0 or b < 0 or a >= nodes.size() or b >= nodes.size() or not connected(a,b): return false
	var source: Dictionary = nodes[a]
	if not eligible(source,side): return false
	var send: Array = source.units.duplicate()
	if half:
		var left := ceili(count_units(send) / 2.0)
		send = [mini(int(source.units[0]),left),0]
		send[1] = mini(int(source.units[1]),left-int(send[0]))
	source.units[0] -= send[0]
	source.units[1] -= send[1]
	var travel := 5.4 if send[1] > 0 else 4.5
	if POS[a].distance_to(POS[b]) < 300: travel *= 0.75
	fleets.append({"a":a,"b":b,"side":side,"units":send,"time":0.0,"duration":travel})
	if side == 1:
		notice = "%s sent %d vessel(s) to %s. New production stays at %s." % [NAMES[a],count_units(send),NAMES[b],NAMES[a]]
	return true

# Fixed deterministic group attrition: light chassis cost one power, heavy cost two.
# Leftover partial damage rounds up to a destroyed chassis; there is no hidden HP.
func attrit(group: Array, damage: int) -> Array:
	var light := mini(int(group[0]),damage)
	damage -= light
	var heavy := mini(int(group[1]),ceili(damage / 2.0))
	return [int(group[0])-light,int(group[1])-heavy]

func arrive(fleet: Dictionary):
	var target: Dictionary = nodes[fleet.b]
	var incoming: Array = fleet.units
	var opponent: int = target.occupant
	if opponent == fleet.side or count_units(target.units) == 0:
		target.units = [int(target.units[0])+int(incoming[0]),int(target.units[1])+int(incoming[1])]
		if opponent != fleet.side: target.capture = 0.0
		target.occupant = fleet.side
	else:
		var defending: Array = target.units
		var incoming_left := attrit(incoming,power(defending))
		var defending_left := attrit(defending,power(incoming))
		target.capture = 0.0
		if count_units(incoming_left) > 0:
			target.units = incoming_left
			target.occupant = fleet.side
		else:
			target.units = defending_left
			target.occupant = opponent if count_units(defending_left) > 0 else target.owner
		if fleet.side == 1 or opponent == 1:
			notice = "%s contested: %d vessel(s) remain at the dock." % [NAMES[fleet.b],count_units(target.units)]
	if target.occupant != target.owner and count_units(target.units) > 0 and fleet.side == 1:
		notice = "%s occupied. Hold through the gold capture timer to unlock production." % NAMES[fleet.b]

func ai_order():
	# Enemy uses the same dispatch/production rules. Prefer taking a lock, then
	# threaten the connected player docks; never conjure fleets.
	for a in [4,5,2,3,0,1]:
		var n: Dictionary = nodes[a]
		if not eligible(n,2) or count_units(n.units) < 3: continue
		var best := -1
		var value := -1000
		for b in range(nodes.size()):
			if not connected(a,b) or nodes[b].owner == 2: continue
			var score := (8 if b in [2,3] else 2) - power(nodes[b].units)
			if nodes[b].occupant == 2: score -= 10
			if score > value: best = b; value = score
		if best >= 0:
			dispatch(a,best,2,true)
			return

func secured(i: int) -> bool:
	return nodes[i].owner == 1 and nodes[i].occupant == 1

func advance(dt: float):
	if paused or not outcome.is_empty(): return
	elapsed += dt
	# Production uses the state that existed at the start of the tick. Capture
	# completion resets the factory timer; no partial neutral production.
	for i in range(nodes.size()):
		var n: Dictionary = nodes[i]
		if n.owner != 0 and n.owner == n.occupant and count_units(n.units) < n.cap:
			n.build += dt
			while n.build >= n.period and count_units(n.units) < n.cap:
				n.build -= n.period
				n.units[n.kind] += 1
			if count_units(n.units) >= n.cap: n.build = 0.0
		if n.occupant != n.owner and n.occupant != 0 and count_units(n.units) > 0:
			n.capture += dt
			if n.capture >= CAPTURE_TIME:
				n.owner = n.occupant
				n.capture = 0.0
				n.build = 0.0
				notice = "%s captured. Its automatic factory is now online." % NAMES[i]
		else: n.capture = 0.0
	for i in range(fleets.size()-1,-1,-1):
		var fleet: Dictionary = fleets[i]
		fleet.time += dt
		if fleet.time >= fleet.duration:
			arrive(fleet)
			fleets.remove_at(i)
	if elapsed >= next_ai:
		next_ai += 4.2
		ai_order()
	if secured(2) and secured(3):
		hold += dt
	else: hold = 0.0
	if hold >= HOLD_TIME:
		outcome = "EXCHANGE SECURED"
	elif elapsed >= LIMIT or (nodes[0].owner == 2 and nodes[1].owner == 2):
		outcome = "EXCHANGE LOST"
	if not outcome.is_empty(): paused = true

func _process(delta):
	advance(minf(delta,0.10))
	queue_redraw()

func platform_at(point: Vector2) -> int:
	for i in range(POS.size()):
		if point.distance_to(POS[i]) <= 81: return i
	return -1

func _unhandled_input(event):
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_R: reset()
			KEY_SPACE:
				if outcome.is_empty(): paused = not paused
		return
	if event is InputEventMouseButton and event.pressed:
		if not outcome.is_empty(): return
		var hit := platform_at(event.position)
		if event.button_index == MOUSE_BUTTON_LEFT:
			if hit >= 0:
				if nodes[hit].owner == 1 and nodes[hit].occupant == 1:
					selected = hit
					notice = "%s selected. Right-click a connected platform to dispatch; Shift sends half." % NAMES[hit]
				else:
					notice = "%s: inspect status; select a blue owned platform to issue orders." % NAMES[hit]
			else: selected = -1
		elif event.button_index == MOUSE_BUTTON_RIGHT and hit >= 0:
			if selected >= 0 and not dispatch(selected,hit,1,event.shift_pressed):
				notice = "No dispatch: select an owned dock with vessels and use a connected lane."
		queue_redraw()

func side_color(side: int) -> Color:
	return TEAL if side == 1 else (RED if side == 2 else NEUTRAL)

func txt(at: Vector2, s: String, size: int = 18, color: Color = TEXT):
	draw_string(font,at,s,HORIZONTAL_ALIGNMENT_LEFT,-1,size,color)

func centered(at: Vector2, s: String, size: int = 18, color: Color = TEXT):
	var w := font.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x
	txt(at-Vector2(w/2,0),s,size,color)

func bar(at: Vector2, width: float, fraction: float, color: Color):
	draw_rect(Rect2(at,Vector2(width,6)),Color("#263c45"))
	draw_rect(Rect2(at,Vector2(width*clampf(fraction,0,1),6)),color)

func vessel(at: Vector2, heavy: bool, color: Color, heading: Vector2):
	var f := heading.normalized()
	var s := Vector2(-f.y,f.x)
	var length := 12.0 if heavy else 9.0
	draw_colored_polygon(PackedVector2Array([at+f*length,at-f*length+s*6,at-f*length-s*6]),color)
	if heavy: draw_line(at-s*5,at+s*5,BG,2)

func _draw():
	if font == null: return
	draw_rect(Rect2(0,0,WIDTH,HEIGHT),BG)
	for y in range(140,640,32):
		draw_line(Vector2(0,y),Vector2(WIDTH,y),Color("#122b35"),1)
	for x in range(0,WIDTH,42):
		draw_line(Vector2(x,125),Vector2(x,630),Color("#122b35"),1)
	draw_rect(Rect2(0,0,WIDTH,119),Color("#142a35"))
	txt(Vector2(28,37),"TIDELOCK  /  EXCHANGE",29,TEAL)
	txt(Vector2(29,64),"AUTOMATIC FACTORY NETWORK    //    CONTROL BOTH LOCKS FOR 7 SECONDS",15,MUTED)
	txt(Vector2(29,96),"SPACE  START / PAUSE     R  RESTART    •    LEFT  SELECT     RIGHT  SEND    SHIFT + RIGHT  HALF",16,TEXT)
	txt(Vector2(824,35),"TIME  %02d" % ceili(maxf(0,LIMIT-elapsed)),23,GOLD)
	txt(Vector2(824,60),"HOLD  %.1f / %.0f" % [minf(hold,HOLD_TIME),HOLD_TIME],17,TEXT)
	bar(Vector2(824,72),245,hold/HOLD_TIME,TEAL)
	txt(Vector2(824,99),"PAUSED" if paused else "LIVE",18,GOLD if paused else TEAL)
	for edge in LINKS:
		var a: Vector2 = POS[edge[0]]; var b: Vector2 = POS[edge[1]]
		draw_line(a,b,Color("#30515b"),5,true)
		draw_dashed_line(a,b,Color("#64838a"),1.3,12,true)
		if selected in edge: draw_line(a,b,Color(0.30,0.85,0.78,0.25),9,true)
	for i in range(nodes.size()):
		var n: Dictionary = nodes[i]
		var p: Vector2 = POS[i]; var color := side_color(n.owner)
		if i == selected: draw_arc(p,83,0,TAU,64,TEAL,3,true)
		draw_circle(p,76,Color("#0c202a"))
		draw_arc(p,76,0,TAU,72,color,4,true)
		draw_arc(p,64,0,TAU,72,Color("#31454b"),1,true)
		if i in [2,3]: draw_arc(p,88,-PI/2,PI*1.5,64,GOLD,2,true)
		if n.occupant != n.owner and count_units(n.units)>0:
			draw_arc(p,79,-PI/2,-PI/2+TAU*minf(1,n.capture/CAPTURE_TIME),48,GOLD,5,true)
		centered(p+Vector2(0,-35),NAMES[i],17,color)
		centered(p+Vector2(0,-11),("SKIFF FACTORY" if n.kind == 0 else "BARGE FACTORY"),13,MUTED)
		centered(p+Vector2(0,22),"%d / %d" % [count_units(n.units),n.cap],27,side_color(n.occupant))
		centered(p+Vector2(0,42),"S %d  •  B %d  |  P %d" % [n.units[0],n.units[1],power(n.units)],13,TEXT)
		var status: String = "UNCLAIMED"
		if n.occupant != n.owner: status = "CAPTURING %.1fs" % maxf(0,CAPTURE_TIME-n.capture)
		elif n.owner != 0: status = "AT CAP" if count_units(n.units)>=n.cap else "BUILDING"
		centered(p+Vector2(0,61),status,12,GOLD if n.occupant!=n.owner else MUTED)
		bar(p+Vector2(-49,69),98,(n.capture/CAPTURE_TIME if n.occupant!=n.owner else n.build/n.period),GOLD if n.occupant!=n.owner else color)
	for fleet in fleets:
		var a: Vector2 = POS[fleet.a]; var b: Vector2 = POS[fleet.b]
		var h := (b-a).normalized(); var pos := a.lerp(b,clampf(fleet.time/fleet.duration,0,1)) + Vector2(-h.y,h.x)*14
		var color := side_color(fleet.side)
		vessel(pos,fleet.units[1]>0,color,h)
		draw_rect(Rect2(pos+Vector2(-21,-34),Vector2(42,19)),BG)
		centered(pos+Vector2(0,-19),str(count_units(fleet.units)),15,color)
	# Persistent legend and action feedback.
	draw_rect(Rect2(0,630,WIDTH,90),Color("#142a35"))
	txt(Vector2(25,657),"BLUE  YOU    |    ORANGE  RIVAL    |    GOLD  CAPTURE    •    SKIFF  1 POWER    BARGE  2 POWER",15,MUTED)
	txt(Vector2(25,687),notice,17,TEXT)
	if not outcome.is_empty():
		draw_rect(Rect2(295,310,510,123),Color("#142a35"))
		draw_rect(Rect2(295,310,510,123),TEAL if outcome=="EXCHANGE SECURED" else RED,false,3)
		centered(Vector2(550,365),outcome,36,TEAL if outcome=="EXCHANGE SECURED" else RED)
		centered(Vector2(550,405),"R  —  RESTART THE EXCHANGE",19,TEXT)
