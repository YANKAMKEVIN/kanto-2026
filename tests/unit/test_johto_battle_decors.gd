extends GutTest
## Décors de combat peints de Johto (demande de Kevin du 2026-12-08) : chaque lieu de Johto qui
## combattait devant un décor de Kanto a maintenant le sien (`tools/art/combat_decors/poser_johto.py`).

const EXPECTED: Dictionary = {
	&"route_34": &"route_36_chemin", &"route_35": &"route_36_chemin",
	&"route_36": &"route_36_chemin", &"route_37": &"route_36_chemin",
	&"route_38": &"route_39_paturage", &"route_39": &"route_39_paturage",
	&"ecruteak_city": &"ecruteak_erables", &"bell_tower_woods": &"ecruteak_erables",
	&"ruins_of_alph": &"ruins_of_alph_plateau",
	&"goldenrod_city": &"goldenrod_place",
	&"ilex_forest": &"ilex_forest_sous_bois",
	&"lake_of_rage": &"lake_of_rage_rive", &"route_43": &"lake_of_rage_rive",
	&"route_42": &"route_42_montagne", &"blackthorn_city": &"route_42_montagne",
	&"route_28": &"route_42_montagne", &"silver_trail": &"route_42_montagne",
	&"mt_silver_outside": &"mt_silver_neige", &"mt_silver_summit": &"mt_silver_neige",
	&"goldenrod_radio_tower_1f": &"radio_tower_studio",
	&"goldenrod_radio_tower_5f": &"radio_tower_studio",
}

## Décors de Kanto qu'aucun lieu de la liste ne doit plus montrer.
const KANTO_STAND_INS: Array[StringName] = [&"route_1_chemin", &"route_3_roche",
	&"viridian_forest_clairiere", &"silph_co_hall", &"silph_co_bureaux"]


func test_each_johto_place_has_its_own_decor() -> void:
	var catalog := BattleDecorCatalog.load_file()
	for map_id: StringName in EXPECTED:
		var decor := catalog.default_for(map_id)
		assert_not_null(decor, "%s : un décor" % map_id)
		if decor == null:
			continue
		assert_eq(decor.id, EXPECTED[map_id], "%s : décor de Johto" % map_id)
		assert_false(KANTO_STAND_INS.has(decor.id), "%s : plus de décor de Kanto" % map_id)


func test_johto_decors_are_painted_masters() -> void:
	var catalog := BattleDecorCatalog.load_file()
	var ids: Array[StringName] = []
	for id: StringName in EXPECTED.values():
		if not ids.has(id):
			ids.append(id)
	assert_eq(ids.size(), 10, "dix décors")
	for id: StringName in ids:
		var decor := catalog.get_decor(id)
		assert_not_null(decor, String(id))
		if decor == null:
			continue
		assert_true(decor.is_valid(), "%s : ligne de sol cohérente" % id)
		var back := load(decor.back_path) as Texture2D
		assert_not_null(back, "%s : image" % id)
		if back != null:
			assert_eq(back.get_size(), Vector2(2340, 1080), "%s : master 2340 × 1080" % id)
