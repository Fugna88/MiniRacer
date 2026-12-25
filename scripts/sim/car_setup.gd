class_name CarSetup
extends RefCounted

## Assembled 8 Mini4WD attributes used by the race simulation.
## Values are on a 1-10 scale after parts are combined.

var id: String = ""
var display_name: String = ""
var color_hex: String = "#d62828"
var potenza: float = 5.0
var accelerazione: float = 5.0
var peso: float = 5.0
var gomme: float = 5.0
var rulli: float = 5.0
var telaio: float = 5.0
var rapporti: float = 5.0
var batteria: float = 5.0
var consumo_motore: float = 1.0
var part_ids: Dictionary = {}


func clamp_stats() -> void:
	potenza = clampf(potenza, 1.0, 10.0)
	accelerazione = clampf(accelerazione, 1.0, 10.0)
	peso = clampf(peso, 1.0, 10.0)
	gomme = clampf(gomme, 1.0, 10.0)
	rulli = clampf(rulli, 1.0, 10.0)
	telaio = clampf(telaio, 1.0, 10.0)
	rapporti = clampf(rapporti, 1.0, 10.0)
	batteria = clampf(batteria, 1.0, 10.0)
	consumo_motore = clampf(consumo_motore, 0.4, 2.0)


func to_dict() -> Dictionary:
	return {
		"id": id,
		"display_name": display_name,
		"color_hex": color_hex,
		"potenza": potenza,
		"accelerazione": accelerazione,
		"peso": peso,
		"gomme": gomme,
		"rulli": rulli,
		"telaio": telaio,
		"rapporti": rapporti,
		"batteria": batteria,
		"consumo_motore": consumo_motore,
		"part_ids": part_ids.duplicate(true),
	}


static func from_dict(data: Dictionary) -> CarSetup:
	var setup := CarSetup.new()
	setup.id = str(data.get("id", ""))
	setup.display_name = str(data.get("display_name", setup.id))
	setup.color_hex = str(data.get("color_hex", "#d62828"))
	setup.potenza = float(data.get("potenza", 5.0))
	setup.accelerazione = float(data.get("accelerazione", 5.0))
	setup.peso = float(data.get("peso", 5.0))
	setup.gomme = float(data.get("gomme", 5.0))
	setup.rulli = float(data.get("rulli", 5.0))
	setup.telaio = float(data.get("telaio", 5.0))
	setup.rapporti = float(data.get("rapporti", 5.0))
	setup.batteria = float(data.get("batteria", 5.0))
	setup.consumo_motore = float(data.get("consumo_motore", 1.0))
	var parts: Variant = data.get("part_ids", {})
	if typeof(parts) == TYPE_DICTIONARY:
		setup.part_ids = (parts as Dictionary).duplicate(true)
	setup.clamp_stats()
	return setup


func duplicate_setup() -> CarSetup:
	return CarSetup.from_dict(to_dict())
