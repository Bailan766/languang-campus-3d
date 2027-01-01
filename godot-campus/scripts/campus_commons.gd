extends RefCounted

## The public rooms are part of the exterior mesh. The same plan is read by
## Blender; axes here are in R2 pixels, not Blender's right-handed XY plane.
var halls: Array[Dictionary] = []
var metres := 0.32083646439
var trees := {}
var garden := []
const CELL := 5.0


func _rect(a: Vector2, b: Vector2) -> Rect2:
	return Rect2(a, b-a).abs()


func _solid(game, box: Rect2, height: float) -> void:
	if box.has_area():
		game._add_px_collider(box.position.x, box.end.x, box.position.y, box.end.y, height)


func _subtract(source: Array, cut: Rect2) -> Array:
	var result := []
	for rect: Rect2 in source:
		var hit := rect.intersection(cut)
		if not hit.has_area():
			result.append(rect)
			continue
		var a := rect.position
		var b := rect.end
		var c := hit.position
		var d := hit.end
		for part in [_rect(a,Vector2(c.x,b.y)), _rect(Vector2(d.x,a.y),b),
				_rect(Vector2(c.x,a.y),Vector2(d.x,c.y)), _rect(Vector2(c.x,d.y),Vector2(d.x,b.y))]:
			if part.has_area():
				result.append(part)
	return result


func configure(game, plan: Dictionary) -> void:
	metres = game.m_per_px
	garden = plan.get("courts", [])
	for row: Array in plan.get("rooms", []):
		var front := Vector2(float(row[1]),float(row[2]))
		var angle := deg_to_rad(float(row[3]))
		var right := Vector2(roundf(cos(angle)),-roundf(sin(angle)))
		var inward := Vector2(right.y,-right.x)
		var w := float(row[4])
		var d := float(row[5])
		var box := _rect(front-right*w, front+right*w+inward*d)
		var arc := 7.4 if row[0] in ["F","S"] else 0.0
		var through := row.size()>9 and bool(row[9])
		var hall := {"key":row[0],"front":front,"right":right,"inward":inward,
			"box":box,"w":w,"d":d,"floor":float(row[6]),"height":float(row[7]),
			"kind":row[8],"arc":arc,"through":through}
		halls.append(hall)
	for centre: Array in garden:
		for sign_x in [-1.0,1.0]:
			var x := float(centre[0])+float(sign_x)*2.49/metres
			var z := float(centre[1])
			game._add_px_collider(x-1.3,x+1.3,z-5.6,z+5.6,.58)
			for side in [-1,1]:
				var v := z+float(side)*2.3/metres
				game._add_px_collider(x-.8,x+.8,v-.34,v+.34,3.0)
	for td: Array in game.trees_data:
		var point := Vector2(float(td[0]),float(td[1]))
		var cell := Vector2i((point/CELL).floor())
		if not trees.has(cell):
			trees[cell] = []
		trees[cell].append(point)


func tree_hit(p: Vector2, radius: float) -> bool:
	# Include the adjacent bucket only at its edge. Do not scan all 698 trees.
	var reach := radius+.21
	var lo := Vector2i(((p-Vector2.ONE*reach)/CELL).floor())
	var hi := Vector2i(((p+Vector2.ONE*reach)/CELL).floor())
	for x in range(lo.x,hi.x+1):
		for z in range(lo.y,hi.y+1):
			var cell := Vector2i(x,z)
			if trees.has(cell):
				for trunk: Vector2 in trees[cell]:
					if p.distance_squared_to(trunk) < reach*reach:
						return true
	return false


func _local(game, hall: Dictionary, a: float, b: float, start: float, end: float, h: float) -> void:
	var p: Vector2 = hall.front + hall.right*a + hall.inward*start
	var q: Vector2 = hall.front + hall.right*b + hall.inward*end
	_solid(game,_rect(p,q),h)


func cut_block(game, key: String, bounds: Rect2, h: float) -> bool:
	var rest := [bounds]
	var changed := false
	for hall: Dictionary in halls:
		if hall.key != key:
			continue
		changed = true
		var w: float = hall.w
		var d: float = hall.d
		var step_px := 1.0/metres
		var front: Vector2 = hall.front
		var right: Vector2 = hall.right
		var inward: Vector2 = hall.inward
		var arc: float = hall.arc
		var opening := _rect(front-right*w-inward*(arc+.01),front+right*w+inward*d)
		rest = _subtract(rest, opening)
		if arc > 0:
			# Match the columns and plinths in campus_landmarks._arcade.
			var bays := 4 if key == "F" else 12
			var half := (.33 if key == "F" else .29)/metres
			var z := bounds.end.y-.23/metres
			for j in range(bays+1):
				var x := bounds.position.x+1.0+j*(bounds.size.x-2.0)/bays
				if absf(x-front.x) <= w+half:
					game._add_px_collider(x-half,x+half,z-.335/metres,z+.335/metres,h)
		# The lining is at depth .33 m. Keep a clear jamb-to-jamb channel.
		for sign_x in [-1.0,1.0]:
			var s := float(sign_x)
			_local(game,hall,4*s,w*s,-.31,1.2,h)
			if hall.through:
				_local(game,hall,4*s,w*s,d-1.2,d+.31,h)
			var centre := s*w*.59
			var kind: String = hall.kind
			if kind in ["studio","sport"]:
				_local(game,hall,s*(w-2.03*step_px),s*w,d*.19,d*.81,1.08)
			elif kind in ["gallery","lounge","archive","art","welcome"]:
				_local(game,hall,centre-.58*step_px,centre+.58*step_px,d*.5-.9*step_px,d*.5+.9*step_px,.98)
			else:
				for f in ([.28,.50,.72] if kind=="canteen" else [.50]):
					_local(game,hall,centre-.87*step_px,centre+.87*step_px,d*float(f)-.93*step_px,d*float(f)+.93*step_px,1.8)
			if kind in ["library","archive"]:
				_local(game,hall,centre-1.19*step_px,centre+1.19*step_px,d-.62*step_px,d,2.2)
		if hall.kind in ["canteen","cafe"]:
			_local(game,hall,-.61*w,.61*w,d-1.46*step_px,d-.54*step_px,2.1)
	if changed:
		for part: Rect2 in rest:
			_solid(game,part,h)
	return changed


func room_at(p: Vector2) -> Dictionary:
	for hall: Dictionary in halls:
		if hall.box.has_point(p):
			return hall
	return {}


func floor_at(p: Vector2) -> float:
	for hall: Dictionary in halls:
		if hall.box.has_point(p):
			return hall.floor
		if hall.arc > 0.0 and absf(p.x-hall.front.x)<hall.w and p.y>=hall.front.y and p.y<=hall.front.y+hall.arc+.99:
			return hall.floor
	return -1.0
