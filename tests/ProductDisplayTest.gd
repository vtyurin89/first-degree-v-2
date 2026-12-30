extends Node

const Catalog := preload("res://scripts/products/ProductCatalog.gd")
const Product := preload("res://scripts/products/ProductData.gd")
const Store := preload("res://scripts/world/block/CornerStore.gd")
const Station := preload("res://scenes/world/PoliceStationFloor.tscn")


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	await get_tree().process_frame
	var store := Store.new()
	add_child(store)
	var station := Station.instantiate()
	add_child(station)
	var vending := station.find_child("VendingProducts",true,false)
	if vending == null:
		fail("Missing RPD display")
		return
	var stocked := _prints(store.get_node("Products"),false)
	var machine := _prints(vending,true)
	var ids := {}
	var brands := {}
	var expected := {}
	for product: Product in Catalog.SNACKS+Catalog.COOLER+Catalog.BOTTLES+Catalog.COUNTER+Catalog.TOBACCO:
		if product.id.is_empty() or ids.get(product.id,product)!=product or not stocked.has(product.print_texture):
			fail("Missing or inconsistent store product: "+str(product.id))
			return
		ids[product.id] = product
		brands[product.brand.id] = true
		if product.category in ["alcohol","tobacco"] and (product.allowed_in_vending() or machine.has(product.print_texture)):
			fail("Restricted product in RPD: "+str(product.id))
			return
	if brands.size()<12 or Catalog.RPD_ROWS.size()!=4:
		fail("Incomplete brand list or vending rows")
		return
	for row in Catalog.RPD_ROWS:
		if row.size()!=4:
			fail("Incorrect RPD shelf width")
			return
		for product: Product in row:
			if not product.allowed_in_vending() or ids.get(product.id)!=product:
				fail("Invalid RPD product: "+str(product.id))
				return
			var label := product.print_texture
			expected[label] = expected.get(label,0)+1
	if machine!=expected:
		fail("Vending labels do not match the assortment")
		return
	print("Product displays passed: ",brands.size()," brands, ",ids.size()," products, ",machine.size()," vending varieties")
	get_tree().quit()


func _prints(display: Node, check_slots: bool) -> Dictionary:
	var counts := {}
	for group: MultiMeshInstance3D in display.find_children("*","MultiMeshInstance3D",true,false):
		var label: Texture2D = group.material_override.albedo_texture
		if label == null:
			continue
		var batch := group.multimesh
		counts[label] = counts.get(label,0)+batch.instance_count
		# The dummy renderer does not retain per-instance transforms.
		if check_slots and DisplayServer.get_name()!="headless":
			for i in batch.instance_count:
				var bounds := batch.get_instance_transform(i)*batch.mesh.get_aabb()
				var window := AABB(Vector3(-.244,.451,.237),Vector3(.676,1.358,.105))
				if not window.encloses(bounds):
					push_error("Vending label outside glass: "+str(bounds))
					return {}
	return counts


func fail(reason: String) -> void:
	push_error(reason)
	get_tree().quit(1)
