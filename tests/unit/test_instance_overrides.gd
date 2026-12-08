extends GutTest
## Outil des passes de peinture : les réglages posés sur l'enfant d'une instance (découpe,
## décalage) sont gardés à l'enregistrement (`tools/instance_overrides.gd`, bug de la bouche de
## grotte d'Irisia du 2026-12-08).

const Overrides := preload("res://tools/instance_overrides.gd")
const PROP := "res://game/world/props/painted/relief_bouche_paroi_01.tscn"


func _map_with_prop() -> Array:
	var root := Node2D.new()
	var prop := (load(PROP) as PackedScene).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	prop.name = "Bouche"
	root.add_child(prop)
	prop.owner = root
	return [root, prop]


func test_cropped_child_marks_instance_editable_and_survives_pack() -> void:
	var made := _map_with_prop()
	var root: Node2D = made[0]
	var sprite := (made[1] as Node).get_node(^"Sprite") as Sprite2D
	sprite.region_enabled = true
	sprite.region_rect = Rect2(0, 0, 100, 200)
	assert_eq(Overrides.keep(root), ["Bouche"] as Array[String])
	assert_true(root.is_editable_instance(made[1]))
	var packed := PackedScene.new()
	assert_eq(packed.pack(root), OK)
	var copy := packed.instantiate()
	var kept := copy.get_node(^"Bouche/Sprite") as Sprite2D
	assert_true(kept.region_enabled, "découpe gardée")
	assert_eq(kept.region_rect, Rect2(0, 0, 100, 200))
	copy.free()
	root.free()


func test_untouched_instance_stays_closed() -> void:
	var made := _map_with_prop()
	var root: Node2D = made[0]
	assert_eq(Overrides.keep(root), [] as Array[String])
	assert_false(root.is_editable_instance(made[1]))
	root.free()
