class_name CarState
extends RefCounted

var setup: CarSetup
var s: float = 0.0
var lateral: float = 0.0
var lane: int = 1
var speed: float = 0.0
var heading: float = 0.0
var position: Vector3 = Vector3.ZERO
var battery: float = 1.0
var stability: float = 1.0
var lap: int = 0
var finished: bool = false
var finish_time: float = -1.0
var course_out: bool = false
var course_out_timer: float = 0.0
var course_out_count: int = 0
var fly_velocity: Vector2 = Vector2.ZERO
var on_curve: bool = false
var on_ramp: bool = false
var on_bridge: bool = false
var on_underpass: bool = false
var peak_speed: float = 0.0


func to_snapshot() -> Dictionary:
	return {
		"id": setup.id if setup != null else "",
		"name": setup.display_name if setup != null else "",
		"color_hex": setup.color_hex if setup != null else "#ffffff",
		"s": s,
		"lateral": lateral,
		"lane": lane,
		"speed": speed,
		"heading": heading,
		"position": position,
		"battery": battery,
		"stability": stability,
		"lap": lap,
		"finished": finished,
		"finish_time": finish_time,
		"course_out": course_out,
		"course_out_count": course_out_count,
		"on_curve": on_curve,
		"on_ramp": on_ramp,
		"on_bridge": on_bridge,
		"on_underpass": on_underpass,
		"peak_speed": peak_speed,
		"setup": setup.to_dict() if setup != null else {},
	}
