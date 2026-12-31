class_name RaceLapTimes
extends RefCounted

## Collects per-car lap times from race snapshots (lap/sector crossings).
## Presentation-only: reads snapshot fields, never writes sim state.

var laps_total: int = 3
var sectors_per_lap: int = 4
var _prev_lap: Array[int] = []
var _prev_sector: Array[int] = []
var _lap_start: Array[float] = []
var _times: Array = []
var _names: Array[String] = []
var _finished: Array[bool] = []


func reset(car_count: int, p_laps_total: int, p_sectors: int, names: Array[String] = []) -> void:
	laps_total = maxi(p_laps_total, 1)
	sectors_per_lap = maxi(p_sectors, 1)
	_prev_lap.clear()
	_prev_sector.clear()
	_lap_start.clear()
	_times.clear()
	_names.clear()
	_finished.clear()
	for i in car_count:
		_prev_lap.append(0)
		_prev_sector.append(1)
		_lap_start.append(0.0)
		_times.append([])
		_finished.append(false)
		if i < names.size():
			_names.append(names[i])
		else:
			_names.append("Car %d" % (i + 1))


func observe(snap: Dictionary) -> void:
	if snap.is_empty():
		return
	var cars: Array = snap.get("cars", [])
	var time_now: float = float(snap.get("time", 0.0))
	if _times.size() != cars.size():
		var names: Array[String] = []
		for car in cars:
			names.append(str((car as Dictionary).get("name", "")))
		reset(cars.size(), int(snap.get("laps", laps_total)), int(snap.get("sectors_per_lap", sectors_per_lap)), names)
	for i in cars.size():
		var car: Dictionary = cars[i]
		var lap_now: int = int(car.get("lap", 0))
		var sector_now: int = int(car.get("sector", 1))
		var finished: bool = bool(car.get("finished", false))
		if i < _names.size() and str(car.get("name", "")).is_empty() == false:
			_names[i] = str(car.get("name", _names[i]))
		# A lap completes when lap counter advances, or the car finishes the last lap.
		if lap_now > _prev_lap[i]:
			var gained: int = lap_now - _prev_lap[i]
			for _g in gained:
				_append_lap(i, time_now)
		elif finished and not _finished[i]:
			_append_lap(i, float(car.get("finish_time", time_now)))
		_prev_lap[i] = lap_now
		_prev_sector[i] = sector_now
		if finished:
			_finished[i] = true


func lap_times() -> Array:
	return _times.duplicate(true)


func car_names() -> Array[String]:
	return _names.duplicate()


func fastest_lap() -> Dictionary:
	var best_time: float = INF
	var best_car: int = -1
	var best_lap: int = -1
	for car_i in _times.size():
		var row: Array = _times[car_i]
		for lap_i in row.size():
			var value: float = float(row[lap_i])
			if value > 0.0 and value < best_time:
				best_time = value
				best_car = car_i
				best_lap = lap_i
	return {"car": best_car, "lap": best_lap, "time": best_time if best_car >= 0 else -1.0}


func _append_lap(car_i: int, time_now: float) -> void:
	if car_i < 0 or car_i >= _times.size():
		return
	var row: Array = _times[car_i]
	if row.size() >= laps_total:
		return
	var lap_time: float = maxf(time_now - _lap_start[car_i], 0.0)
	row.append(lap_time)
	_times[car_i] = row
	_lap_start[car_i] = time_now
