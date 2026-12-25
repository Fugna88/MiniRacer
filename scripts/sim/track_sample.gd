class_name TrackSample
extends RefCounted

var s: float = 0.0
var position: Vector3 = Vector3.ZERO
var tangent: Vector2 = Vector2.RIGHT
var heading: float = 0.0
var curvature: float = 0.0
var slope: float = 0.0
var bank: float = 0.0
var segment_type: String = "rettilineo"
var on_curve: bool = false
var on_ramp: bool = false
var ramp_crest: bool = false
