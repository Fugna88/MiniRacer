class_name SeededRng
extends RefCounted

## Deterministic xorshift32 RNG. Independent of Godot's global RNG and SceneTree.
## Method names avoid clashing with Godot globals such as randf().

var _state: int = 1


func _init(seed_value: int = 1) -> void:
	seed_rng(seed_value)


func seed_rng(seed_value: int) -> void:
	var s: int = seed_value & 0xFFFFFFFF
	if s == 0:
		s = 0xA341316C
	_state = s


func next_u32() -> int:
	var x: int = _state
	x = (x ^ ((x << 13) & 0xFFFFFFFF)) & 0xFFFFFFFF
	x = (x ^ (x >> 17)) & 0xFFFFFFFF
	x = (x ^ ((x << 5) & 0xFFFFFFFF)) & 0xFFFFFFFF
	_state = x
	return _state


func next_float() -> float:
	return float(next_u32()) / 4294967296.0


func next_range(from_value: float, to_value: float) -> float:
	return from_value + (to_value - from_value) * next_float()


func next_index(count: int) -> int:
	if count <= 1:
		return 0
	return int(next_u32() % count)
