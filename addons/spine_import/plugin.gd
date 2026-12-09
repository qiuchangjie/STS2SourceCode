@tool
extends EditorPlugin

var _atlas_importer: EditorImportPlugin
var _skeleton_importer: EditorImportPlugin

func _enter_tree() -> void:
    _atlas_importer = preload("atlas_importer.gd").new()
    _skeleton_importer = preload("skeleton_importer.gd").new()
    add_import_plugin(_atlas_importer)
    add_import_plugin(_skeleton_importer)

func _exit_tree() -> void:
    remove_import_plugin(_atlas_importer)
    remove_import_plugin(_skeleton_importer)
    _atlas_importer = null
    _skeleton_importer = null
