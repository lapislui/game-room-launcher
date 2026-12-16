class_name SupplySample
extends StaticBody3D
## An item on a supply stall's counter. Everything's free: E takes some.

var item_id := ""
var amount := 1


static func make(id: String, n := 1) -> SupplySample:
	var sample := SupplySample.new()
	sample.item_id = id
	sample.amount = n
	sample.name = "%sSample" % id.to_pascal_case()
	var look := ItemDB.model(id)
	look.scale = Vector3.ONE * (2.6 if ItemDB.kind(id) == "place" else 1.8)
	sample.add_child(look)
	sample.add_child(Build.box_shape(Vector3(0.42, 0.42, 0.42), Vector3(0, 0.21, 0)))
	return sample


func _ready() -> void:
	add_to_group("interactable")


func get_prompt() -> String:
	var many := " x%d" % amount if amount > 1 else ""
	return "[E]  Take %s%s (free)" % [ItemDB.display_name(item_id).to_lower(), many]


func use(player: Node) -> void:
	var data := {"water": WateringCan.CAPACITY} if item_id == "watering_can" else {}
	var left: int = player.give(item_id, amount, data)
	if left == amount:
		player.toast("No room in your backpack.")
	else:
		Sfx.play_at(self, "pickup", -4.0)
		player.toast("Took %s." % ItemDB.display_name(item_id).to_lower())
