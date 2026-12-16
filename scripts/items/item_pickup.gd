class_name ItemPickup
extends Pickable
## Goods lying in the world (dropped from the inventory, or anything that isn't
## a real house object): tap E to pocket them.

var item_id := ""
var count := 1
var data := {}


static func make(id: String, n := 1, item_data := {}) -> ItemPickup:
	var pickup := ItemPickup.new()
	pickup.item_id = id
	pickup.count = n
	pickup.data = item_data.duplicate(true)
	pickup.name = "%sPickup" % id.to_pascal_case()
	pickup.display_name = ItemDB.display_name(id).to_lower()
	pickup.mass = 1.0
	pickup.add_child(ItemDB.model(id))
	pickup.add_child(Build.box_shape(Vector3(0.24, 0.2, 0.24), Vector3(0, 0.1, 0)))
	return pickup


func get_prompt() -> String:
	var amount := " x%d" % count if count > 1 else ""
	return "[E]  Pick up %s%s" % [ItemDB.display_name(item_id).to_lower(), amount]
