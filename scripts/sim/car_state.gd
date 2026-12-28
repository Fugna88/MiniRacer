class_name CarState
extends RefCounted

var setup: CarSetup
var s: float = 0.0
var lateral: float = 0.0
var lane: int = 1
var speed: float = 0.0
var heading: float = 0.0
var position: Vector3 = Vector3.ZERO
var surface_z: float = 0.0
var battery: float = 1.0
var stability: float = 1.0
var stability_pause: float = 0.0
var was_critical: bool = false
var lap: int = 0
var sector: int = 1
var finished: bool = false
var finish_time: float = -1.0
var course_out: bool = false
var course_out_timer: float = 0.0
var course_out_count: int = 0
var course_out_s: float = 0.0
var course_out_lateral: float = 0.0
var fly_velocity: Vector2 = Vector2.ZERO
var on_curve: bool = false
var on_ramp: bool = false
var on_bridge: bool = false
var on_underpass: bool = false
var on_lane_changer: bool = false
var on_bump: bool = false
var on_banked: bool = false
var bank: float = 0.0
var roll: float = 0.0
var peak_speed: float = 0.0
var airborne: bool = false
var landing_timer: float = 0.0
var jump_count: int = 0
var flight_time: float = 0.0
var flight_vz: float = 0.0
var flight_vz0: float = 0.0
var flight_vs: float = 0.0
var flight_z0: float = 0.0
var flight_origin: Vector2 = Vector2.ZERO
var flight_tangent: Vector2 = Vector2.RIGHT
var flight_s0: float = 0.0
var lane_change_from: int = 1
var lane_change_to: int = 1
var lane_changing: bool = false
var lane_changed_this_sector: bool = false
var race_pos: int = 1
var last_delta_vz: float = 0.0
var hop_airtime: float = 0.0
var coasting: bool = false
var retired: bool = false
var dnf_reason: String = ""
var coast_stall_time: float = 0.0
var on_bump_latched: bool = false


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
		"surface_z": surface_z,
		"battery": battery,
		"battery_pct": battery * 100.0,
		"stability": stability,
		"coasting": coasting,
		"retired": retired,
		"retired_battery": retired and dnf_reason == "retired_battery",
		"dnf_reason": dnf_reason,
		"lap": lap,
		"sector": sector,
		"finished": finished,
		"finish_time": finish_time,
		"done": finished or retired,
		"course_out": course_out,
		"course_out_timer": course_out_timer,
		"course_out_count": course_out_count,
		"on_curve": on_curve,
		"on_ramp": on_ramp,
		"on_bridge": on_bridge,
		"on_underpass": on_underpass,
		"on_lane_changer": on_lane_changer,
		"on_bump": on_bump,
		"on_banked": on_banked,
		"bank": bank,
		"roll": roll,
		"peak_speed": peak_speed,
		"airborne": airborne,
		"landing": landing_timer > 0.0,
		"jump_count": jump_count,
		"race_pos": race_pos,
		"layout_id": setup.layout_id if setup != null else "",
		"layout_name": setup.layout_name if setup != null else "",
		"setup": setup.to_dict() if setup != null else {},
	}
