extends GdUnitTestSuite

const MODEL := "res://scenes/player/character_model.tscn"
const SHIELD := "res://data/weapons/heater_shield.tres"


func _model() -> CharacterModel:
	var model: CharacterModel = auto_free(load(MODEL).instantiate())
	add_child(model)
	return model


func test_starts_with_the_sword_in_the_right_hand() -> void:
	var model := _model()
	assert_object(model.sword).is_not_null()
	assert_object(model.shield).is_null()
	assert_str(String((model.sword.get_parent() as BoneAttachment3D).bone_name)).is_equal("hand_r")
	var seg := model.blade_segment()
	# The edge markers are 0.66 m apart (the blade the hit timings were tuned on).
	assert_float(seg[0].distance_to(seg[1])).is_equal_approx(0.66, 0.01)


func test_equip_and_unequip_the_shield() -> void:
	var model := _model()
	model.equip(load(SHIELD), WeaponData.Hand.LEFT)
	assert_object(model.shield).is_not_null()
	assert_str(String((model.shield.get_parent() as BoneAttachment3D).bone_name)).is_equal("lowerarm_l")  # strapped to the forearm
	assert_object(model.shield.get_node(model.left_weapon.node).get_node("Socket_Grip")).is_not_null()
	model.equip(null, WeaponData.Hand.LEFT)
	assert_object(model.shield).is_null()
	assert_object(model.left_weapon).is_null()
	assert_object(model.sword).is_not_null()
