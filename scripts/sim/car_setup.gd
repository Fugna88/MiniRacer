class_name CarSetup
extends RefCounted

## Aggregated Mini4WD stats used by the race simulation.
## Stock bases live in data/parts.json; each equipped piece adds Vel/Acc/Grip/Stab/Risk.
## Downforce comes from Aero & Pesi and raises effective gravity on crests.
## Tipo Telaio (layout) scales speed, traction, mass and hop tendency.

var id: String = ""
var display_name: String = ""
var color_hex: String = "#d62828"
var vel: float = 50.0
var acc: float = 50.0
var grip: float = 50.0
var stab: float = 50.0
var risk: float = 0.0
var downforce: float = 0.0
var cost_cr: int = 0
var part_ids: Dictionary = {}
var layout_id: String = "posteriore_4wd"
var layout_name: String = "Posteriore 4WD"
var mass: float = 1.0
var weight_front: float = 0.50
var takeoff_mult: float = 1.0
var drag_mult: float = 1.0
var corner_mult: float = 1.0
var exit_traction: float = 1.0
var layout_vel: float = 1.0
var layout_acc: float = 1.0
var layout_grip: float = 1.0
var layout_stab: float = 1.0


func clamp_stats() -> void:
	vel = clampf(vel, 10.0, 220.0)
	acc = clampf(acc, 10.0, 220.0)
	grip = clampf(grip, 10.0, 220.0)
	stab = clampf(stab, 10.0, 220.0)
	risk = clampf(risk, -60.0, 80.0)
	downforce = clampf(downforce, 0.0, 8.0)
	cost_cr = maxi(cost_cr, 0)
	mass = clampf(mass, 0.70, 1.40)
	weight_front = clampf(weight_front, 0.25, 0.75)
	takeoff_mult = clampf(takeoff_mult, 0.45, 1.60)
	drag_mult = clampf(drag_mult, 0.70, 1.40)
	corner_mult = clampf(corner_mult, 0.70, 1.30)
	exit_traction = clampf(exit_traction, 0.70, 1.30)


func to_dict() -> Dictionary:
	return {
		"id": id,
		"display_name": display_name,
		"color_hex": color_hex,
		"vel": vel,
		"acc": acc,
		"grip": grip,
		"stab": stab,
		"risk": risk,
		"downforce": downforce,
		"cost_cr": cost_cr,
		"part_ids": part_ids.duplicate(true),
		"layout_id": layout_id,
		"layout_name": layout_name,
		"mass": mass,
		"weight_front": weight_front,
		"takeoff_mult": takeoff_mult,
		"drag_mult": drag_mult,
		"corner_mult": corner_mult,
		"exit_traction": exit_traction,
		"layout_vel": layout_vel,
		"layout_acc": layout_acc,
		"layout_grip": layout_grip,
		"layout_stab": layout_stab,
	}


static func from_dict(data: Dictionary) -> CarSetup:
	var setup := CarSetup.new()
	setup.id = str(data.get("id", ""))
	setup.display_name = str(data.get("display_name", setup.id))
	setup.color_hex = str(data.get("color_hex", "#d62828"))
	setup.vel = float(data.get("vel", 50.0))
	setup.acc = float(data.get("acc", 50.0))
	setup.grip = float(data.get("grip", 50.0))
	setup.stab = float(data.get("stab", 50.0))
	setup.risk = float(data.get("risk", 0.0))
	setup.downforce = float(data.get("downforce", 0.0))
	setup.cost_cr = int(data.get("cost_cr", 0))
	var parts: Variant = data.get("part_ids", {})
	if typeof(parts) == TYPE_DICTIONARY:
		setup.part_ids = (parts as Dictionary).duplicate(true)
	setup.layout_id = str(data.get("layout_id", "posteriore_4wd"))
	setup.layout_name = str(data.get("layout_name", "Posteriore 4WD"))
	setup.mass = float(data.get("mass", 1.0))
	setup.weight_front = float(data.get("weight_front", 0.50))
	setup.takeoff_mult = float(data.get("takeoff_mult", 1.0))
	setup.drag_mult = float(data.get("drag_mult", 1.0))
	setup.corner_mult = float(data.get("corner_mult", 1.0))
	setup.exit_traction = float(data.get("exit_traction", 1.0))
	setup.layout_vel = float(data.get("layout_vel", 1.0))
	setup.layout_acc = float(data.get("layout_acc", 1.0))
	setup.layout_grip = float(data.get("layout_grip", 1.0))
	setup.layout_stab = float(data.get("layout_stab", 1.0))
	setup.clamp_stats()
	return setup


func duplicate_setup() -> CarSetup:
	return CarSetup.from_dict(to_dict())


func part_tier(category_id: String) -> int:
	var part_id: String = str(part_ids.get(category_id, "stock"))
	match part_id:
		"v1":
			return 1
		"v2":
			return 2
		"v3":
			return 3
		"estrema":
			return 4
		_:
			return 0


func peak_part_tier() -> int:
	var peak: int = 0
	for cat_id in part_ids.keys():
		peak = maxi(peak, part_tier(str(cat_id)))
	return peak
