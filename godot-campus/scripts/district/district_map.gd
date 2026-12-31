extends Control

const Data = preload("res://scripts/district/district_data.gd")
var player_position := Vector3.ZERO
var target_position := Vector3.ZERO
var vehicle_positions: Array[Vector3] = []
var route: Array[Vector3] = []
var expanded := false

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func map_point(world: Vector3) -> Vector2:
	var span := 1000.0 if expanded else 280.0
	var center := Vector3.ZERO if expanded else player_position
	var position_2d := Vector2(world.x - center.x, world.z - center.z) / span * size
	return size * 0.5 + position_2d

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.05, 0.075, 0.085, 0.95))
	var border := Rect2(Vector2.ONE, size - Vector2.ONE * 2)
	draw_rect(border, Color("7a8a8d"), false, 1)
	var boundary_a := map_point(Vector3(-500, 0, -500))
	var boundary_b := map_point(Vector3(500, 0, 500))
	draw_rect(Rect2(boundary_a, boundary_b - boundary_a), Color("65745c"), false, 2)
	for axis in [-400, -260, 80, 350]:
		draw_line(map_point(Vector3(-490, 0, axis)), map_point(Vector3(490, 0, axis)), Color("596369"), 3)
		draw_line(map_point(Vector3(axis, 0, -490)), map_point(Vector3(axis, 0, 490)), Color("596369"), 3)
	for edge in Data.ROAD_EDGES:
		draw_line(map_point(Data.ROAD_NODES[edge[0]]), map_point(Data.ROAD_NODES[edge[1]]), Color("82908c"), 3)
	for i in range(route.size() - 1):
		draw_line(map_point(route[i]), map_point(route[i + 1]), Color("ddbd72"), 3)
	for key in Data.LOCATIONS:
		var pos := map_point(Data.location(key))
		if border.has_point(pos):
			draw_circle(pos, 3, Color("a5b3a2"))
	for world_pos in vehicle_positions:
		var pos := map_point(world_pos)
		if border.has_point(pos):
			draw_rect(Rect2(pos - Vector2(3, 3), Vector2(6, 6)), Color("a5c9e0"))
	var target := map_point(target_position)
	target.x = clampf(target.x, 10, size.x - 10)
	target.y = clampf(target.y, 10, size.y - 10)
	draw_arc(target, 7, 0, TAU, 20, Color("efc773"), 2)
	draw_circle(map_point(player_position), 5, Color("f4f2e7"))

static func find_route(from: Vector3, to: Vector3) -> Array[Vector3]:
	var nodes: Array = Data.ROAD_NODES
	var start := 0
	var goal := 0
	for i in range(nodes.size()):
		if from.distance_squared_to(nodes[i]) < from.distance_squared_to(nodes[start]):
			start = i
		if to.distance_squared_to(nodes[i]) < to.distance_squared_to(nodes[goal]):
			goal = i
	var distances: Array[float] = []
	var previous: Array[int] = []
	var open: Array[int] = []
	for i in range(nodes.size()):
		distances.append(INF)
		previous.append(-1)
		open.append(i)
	distances[start] = 0
	while not open.is_empty():
		var current: int = open[0]
		for candidate in open:
			if distances[candidate] < distances[current]:
				current = candidate
		open.erase(current)
		if current == goal:
			break
		for edge in Data.ROAD_EDGES:
			var neighbor := -1
			if int(edge[0]) == current:
				neighbor = int(edge[1])
			elif int(edge[1]) == current:
				neighbor = int(edge[0])
			if neighbor < 0 or not open.has(neighbor):
				continue
			var next_distance: float = distances[current] + (nodes[current] as Vector3).distance_to(nodes[neighbor])
			if next_distance < distances[neighbor]:
				distances[neighbor] = next_distance
				previous[neighbor] = current
	var route: Array[Vector3] = [to]
	var cursor := goal
	while cursor >= 0:
		route.push_front(nodes[cursor])
		cursor = previous[cursor]
	route.push_front(from)
	return route
