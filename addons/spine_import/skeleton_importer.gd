@tool
extends EditorImportPlugin

func _get_importer_name() -> String:
    return "spine.skel"

func _get_visible_name() -> String:
    return "Spine 骨骼"

func _get_recognized_extensions() -> PackedStringArray:
    return PackedStringArray(["skel"])

func _get_save_extension() -> String:
    return "spskel"

func _get_resource_type() -> String:
    return "SpineSkeletonFileResource"

func _get_preset_count() -> int:
    return 1

func _get_preset_name(_preset_index: int) -> String:
    return "默认"

func _get_import_options(_path: String, _preset_index: int) -> Array[Dictionary]:
    return []

func _import(source_file: String, save_path: String, _options: Dictionary, _platform_variants: Array[String], _gen_files: Array[String]) -> Error:
    var skeleton_file = ClassDB.instantiate("SpineSkeletonFileResource")
    var result: Error = skeleton_file.call("load_from_file", source_file)
    if result != OK:
        return result
    return ResourceSaver.save(skeleton_file, save_path + ".spskel")
