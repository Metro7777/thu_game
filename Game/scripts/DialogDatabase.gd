extends Node

var slides := {}

func _ready():
	_register_scene_a()
	print("📗 Registered slides for Scene A:", slides.keys())

func _register_scene_a():
	slides["A0001"] = {
		"id": "A0001",
		"title": "Pflanze",
		"content": "Ich bin eine Pflanze. Bitte gieße mich",
		"type_speed": 0.05,
		"next_slide_id": "A0002"
	}
	slides["A0002"] = {
		"id": "A0002",
		"title": "Pflanze",
		"content": "Was? Du hast keine Gießkanne?",
		"type_speed": 0.03,
		"next_slide_id": "A0003"
	}
	slides["A0003"] = {
		"id": "A0003",
		"title": "",
		"content": "D A N N   S T I R B",
		"type_speed": 0.08,
		"next_slide_id": "none"
	}
	slides["A0010"] = {
	"id": "A0010",
	"title": "Siech",
	"content": "???",
	"type_speed": 0.03,
	"next_slide_id": "A0011"
}

	slides["A0011"] = {
		"id": "A0011",
		"title": "Siech",
		"content": "Was willst du?",
		"type_speed": 0.03,
		"next_slide_id": "none"
}

func get_slide(id: String) -> Dictionary:
	if slides.has(id):
		return slides[id]
	push_warning("⚠️ Slide '%s' not found" % id)
	return {}
