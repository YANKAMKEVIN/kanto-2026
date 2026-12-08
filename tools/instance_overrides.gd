extends RefCounted
## Réglages posés par un outil sur les ENFANTS d'une instance (découpe, miroir, décalage, texture…) :
## Godot ne les enregistre que si l'instance a ses « enfants modifiables ». Sans cela ils sont perdus
## à l'enregistrement, sans erreur (bug de la bouche de grotte d'Irisia, signalé par Kevin sur S24 le
## 2026-12-08). [method keep] repère ces instances juste avant `PackedScene.pack` et les marque.

## Réglages qui changent la place ou l'étendue de l'image (découpe, décalage, échelle) : ceux qui
## peuvent laisser une roche peinte sur une case praticable. Les miroirs et teintes n'y sont pas.
const PROPERTIES: Array[StringName] = [&"texture", &"region_enabled", &"region_rect", &"offset",
	&"centered", &"position", &"scale", &"visible"]


## Marque « enfants modifiables » chaque instance de [param root] dont un descendant diffère de
## sa scène d'origine ; renvoie la liste lisible des instances concernées.
static func keep(root: Node) -> Array[String]:
	var found: Array[String] = []
	_walk(root, root, found)
	return found


static func _walk(root: Node, node: Node, found: Array[String]) -> void:
	for child: Node in node.get_children():
		if child.owner != root:
			continue
		if not child.scene_file_path.is_empty():
			if not root.is_editable_instance(child) and _differs(child):
				root.set_editable_instance(child, true)
				found.append(String(root.get_path_to(child)))
			continue
		_walk(root, child, found)


static func _differs(instance: Node) -> bool:
	var scene := load(instance.scene_file_path) as PackedScene
	if scene == null:
		return false
	var fresh := scene.instantiate()
	var result := _compare(instance, fresh, true)
	fresh.free()
	return result


static func _compare(live: Node, fresh: Node, is_root: bool) -> bool:
	if not is_root:
		for property: StringName in PROPERTIES:
			if property in fresh and live.get(property) != fresh.get(property):
				print("    %s.%s : %s (scène : %s)" % [live.name, property, live.get(property),
					fresh.get(property)])
				return true
	for fresh_child: Node in fresh.get_children():
		var live_child := live.get_node_or_null(NodePath(fresh_child.name))
		if live_child != null and _compare(live_child, fresh_child, false):
			return true
	return false
