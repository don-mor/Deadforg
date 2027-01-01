extends Node
const Studio = preload("res://WorkshopMod/Studio.gd")
const Parts = preload("res://WorkshopMod/Parts.gd")
func run() -> void:
    var view:=SubViewport.new()
    view.size=Vector2i(324,178)
    add_child(view)
    var root:=Studio.scene(view)
    var cam:=Studio.camera(root)
    var path:=OS.get_executable_path().get_base_dir().path_join("../Source/WorkshopMod/Icons/").simplify_path()
    DirAccess.make_dir_recursive_absolute(path)
    var ids:=Parts.Cat.MODULES.keys()+["coin","wolf"]
    var obj:Node3D
    for k:String in ids:
        if obj: obj.queue_free()
        if k in ["coin","wolf"]:
            obj=Parts.StockArt.part(k,3)
        else:
            obj=Parts.Cat.SCENES[k].instantiate() as Node3D
            Parts.finish_part(obj,Parts.coating(0,Parts.Cat.MODULES[k].slot))
        root.add_child(obj)
        var long:=k.begins_with("UNI-BRL")
        var ax:=Basis.from_euler(Vector3(0.22,-0.30 if not long else -0.13,-0.055))
        if "SGT" in k or "MUZ" in k:ax=Basis.from_euler(Vector3(0.23,-0.68,-0.09))
        var box:=Parts.bounds(obj,Transform3D(ax,Vector3.ZERO))
        obj.transform=Transform3D(ax,-box.get_center())
        cam.size=maxf(box.size.x*float(view.size.y)/view.size.x,box.size.y)*1.13
        await RenderingServer.frame_post_draw
        await RenderingServer.frame_post_draw
        var img:=view.get_texture().get_image()
        if img.save_png(path.path_join(k+".png"))!=OK:push_error("icon "+k)
    print("ICONS-DONE ",ids.size())
    get_tree().quit()

