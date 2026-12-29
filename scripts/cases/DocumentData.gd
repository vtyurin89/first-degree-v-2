extends Resource
class_name DocumentData

enum Layout { FOLDER, SHEETS, FACSIMILE }

@export var layout := Layout.FOLDER
@export var artwork: Texture2D
@export var material_id := ""
@export var document_id: String = ""
@export var title: String = ""
@export var subtitle: String = ""
@export var cover_title: String = ""
@export var is_confidential: bool = true
@export var unlocked_in_office_only: bool = false
@export var pages: Array = []


static func from_world(source: WorldDocument) -> DocumentData:
	var doc := DocumentData.new()
	doc.document_id = source.id
	doc.layout = Layout.SHEETS
	doc.pages = [{"title_key": source.title_key, "body_key": source.body_key}]
	return doc


func page_text(page: Dictionary, field: String, fallback := "") -> String:
	var key: String = page.get(field + "_key", "")
	if not key.is_empty():
		return tr(key).replace("\\n", "\n")
	return page.get(field, fallback)


func linked_material() -> CaseMaterial:
	if material_id.is_empty():
		return null
	return preload("res://data/cases/materials.tres").get_material(material_id)


func can_open() -> bool:
	return not pages.is_empty() and (material_id.is_empty() or linked_material() != null)
