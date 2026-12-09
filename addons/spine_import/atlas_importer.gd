@tool
extends EditorImportPlugin

func _get_importer_name() -> String:
    return "spine.atlas"

func _get_visible_name() -> String:
    return "Spine 图集"

func _get_recognized_extensions() -> PackedStringArray:
    return PackedStringArray(["atlas"])

func _get_save_extension() -> String:
    return "spatlas"

func _get_resource_type() -> String:
    return "SpineAtlasResource"

func _get_preset_count() -> int:
    return 1

func _get_preset_name(_preset_index: int) -> String:
    return "默认"

func _get_import_options(_path: String, _preset_index: int) -> Array[Dictionary]:
    return [
        {"name": "normal_map_prefix", "default_value": "n"},
        {"name": "specular_map_prefix", "default_value": "s"},
    ]

func _import(source_file: String, save_path: String, _options: Dictionary, _platform_variants: Array[String], _gen_files: Array[String]) -> Error:
    var atlas = ClassDB.instantiate("SpineAtlasResource")
    var result: Error = atlas.call("load_from_atlas_file", source_file)
    if result != OK:
        return result
    return ResourceSaver.save(atlas, save_path + ".spatlas")
