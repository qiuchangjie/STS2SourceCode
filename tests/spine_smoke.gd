extends SceneTree

func _initialize() -> void:
    call_deferred("_run")

func _run() -> void:
    var paths: Array[String] = []
    _collect_skeletons("res://animations", paths)
    for path in paths:
        var skeleton_data = load(path)
        if skeleton_data == null or not skeleton_data.call("is_skeleton_data_loaded"):
            push_error("Spine 资源加载失败：" + path)
            quit(1)
            return
        for animation_mix in skeleton_data.get("animation_mixes"):
            var from_name: String = animation_mix.get("from")
            var to_name: String = animation_mix.get("to")
            if skeleton_data.call("find_animation", from_name) == null or skeleton_data.call("find_animation", to_name) == null:
                push_error("Spine 动画过渡引用了不存在的动画：" + path + " " + from_name + " -> " + to_name)
                quit(1)
                return
    var data = load("res://animations/ui/logo/logo_megacrit_animate_skel_data.tres")
    var sprite = ClassDB.instantiate("SpineSprite")
    sprite.set("skeleton_data_res", data)
    root.add_child(sprite)
    await process_frame
    var skeleton = sprite.call("get_skeleton")
    if skeleton == null:
        push_error("Spine 冒烟测试失败：骨骼资源未完成加载")
        quit(1)
        return
    print("Spine 冒烟测试通过：", paths.size(), " 个骨骼资源；启动动画范围：", skeleton.call("get_bounds"))
    quit(0)

func _collect_skeletons(path: String, paths: Array[String]) -> void:
    var directory = DirAccess.open(path)
    for file_name in directory.get_files():
        if file_name.ends_with("_skel_data.tres"):
            paths.append(path.path_join(file_name))
    for directory_name in directory.get_directories():
        _collect_skeletons(path.path_join(directory_name), paths)
