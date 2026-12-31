extends RefCounted

const DISTRICT_NAME := "澄川大学 · 南街"
const HALF_EXTENT := 500.0
const SAVE_PATH := "user://chengchuan_slice_v1.json"
const SPAWN := Vector3(0, 0.12, 197)
const LOCATIONS := {
	"gate": {"name": "南校门服务台", "pos": Vector3(0, 0, 180)},
	"plaza": {"name": "中心广场", "pos": Vector3(0, 0, 80)},
	"office": {"name": "教学楼门厅", "pos": Vector3(-84, 0, 20)},
	"classroom": {"name": "明理楼 101 教室", "pos": Vector3(-96, 0, 8)},
	"shop": {"name": "南街便利店", "pos": Vector3(129, 0, 61)},
	"cafe": {"name": "街角咖啡", "pos": Vector3(177, 0, 61)},
	"parking": {"name": "公共停车场", "pos": Vector3(220, 0, 140)},
	"dispute": {"name": "书店外人行道", "pos": Vector3(153, 0, 62)},
	"shelter": {"name": "街角内院", "pos": Vector3(173, 0, 20)},
	"security": {"name": "街区警务亭", "pos": Vector3(263, 0, 87)}
}
const ROAD_NODES := [
	Vector3(0, 0, 180), Vector3(0, 0, 80), Vector3(90, 0, 80),
	Vector3(150, 0, 80), Vector3(220, 0, 80), Vector3(220, 0, 140),
	Vector3(-84, 0, 80), Vector3(-84, 0, 20), Vector3(-96, 0, 20),
	Vector3(150, 0, 20), Vector3(263, 0, 80), Vector3(0, 0, -260),
	Vector3(350, 0, 80), Vector3(-350, 0, 80), Vector3(0, 0, 350)
]
const ROAD_EDGES := [[0, 1], [1, 2], [2, 3], [3, 4], [4, 5], [1, 6], [6, 7], [7, 8], [3, 9], [4, 10], [1, 11], [10, 12], [6, 13], [0, 14]]
const CHAINS := [
	{
		"id": "campus", "name": "校园跑腿", "unlock": 0, "start": "gate",
		"stages": [
			{"name": "新学期材料", "steps": ["gate", "office", "classroom"], "verbs": ["领取课程材料", "在门厅登记", "交给 101 教室助教"], "limit": 240.0, "cash": 40, "rep": 1, "fail": "四分钟内未送达，或被警务人员带回"},
			{"name": "归还借用设备", "steps": ["classroom", "plaza", "gate"], "verbs": ["领取借用的投影遥控器", "向广场值班员确认", "归还服务台"], "limit": 240.0, "cash": 60, "rep": 1, "fail": "四分钟内未归还，或被警务人员带回"}
		]
	},
	{
		"id": "delivery", "name": "商街送货", "unlock": 2, "start": "shop",
		"stages": [
			{"name": "便利店补货", "steps": ["shop", "parking", "cafe"], "verbs": ["领取装货单", "在停车场装好货箱", "交付咖啡店补货"], "limit": 240.0, "cash": 90, "rep": 1, "fail": "超时、三次严重撞击，或被带回", "drive": true},
			{"name": "最后一公里", "steps": ["cafe", "parking", "gate"], "verbs": ["领取校园配送箱", "核对配送车辆", "送达校门服务台"], "limit": 240.0, "cash": 110, "rep": 1, "fail": "超时、三次严重撞击，或被带回", "drive": true}
		]
	},
	{
		"id": "night", "name": "夜间街头纠纷", "unlock": 4, "start": "security",
		"stages": [
			{"name": "听清双方说法", "steps": ["security", "dispute", "cafe", "security"], "verbs": ["接受志愿协助", "在安全距离听取双方说法", "向店员核实订单", "回报警务亭"], "limit": 300.0, "cash": 80, "rep": 1, "fail": "非夜间、超时、驾车冲入纠纷区域，或被带回", "night": true},
			{"name": "和平收场", "steps": ["security", "dispute", "shelter", "security"], "verbs": ["领取调解记录", "提出分别沟通并劝双方散开", "陪同到安静内院等候", "提交调解记录"], "limit": 300.0, "cash": 120, "rep": 2, "fail": "非夜间、超时、驾车冲入纠纷区域，或被带回", "night": true}
		]
	}
]

static func location(id: String) -> Vector3:
	return LOCATIONS[id]["pos"]

static func chain_start(chain_index: int, completed: Array) -> String:
	var chain: Dictionary = CHAINS[chain_index]
	var stage_index: int = int(completed[chain_index])
	if stage_index >= chain["stages"].size():
		return ""
	return str(chain["stages"][stage_index]["steps"][0])
