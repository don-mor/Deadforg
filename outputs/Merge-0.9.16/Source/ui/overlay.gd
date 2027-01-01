extends "res://WorkshopMod/original/ui/overlay.gd"

var field_camera

func _ready()->void:
    super._ready()
    var app:=get_parent().get_parent() if get_parent() else null
    if is_instance_valid(app) and "local" in app and "field_view" in app and session:
        field_camera=preload("res://FieldCamera/Reporter.gd").new()
        field_camera.attach(self,app)
        add_child(field_camera)

func key(action:String)->String:
    if action=="field_camera":return "4"
    return super.key(action)

func shortcuts(choices:Dictionary,baseline:float,maximum:float)->void:
    if field_camera and not broadcast and not carrying:
        choices=choices.duplicate()
        choices.field_camera=tr("camera_item")
    super.shortcuts(choices,baseline,maximum)

func _arena(f:Dictionary)->void:
    if f.get("district","")=="crossroads" and f.location=="city":
        f=f.duplicate()
        f.location=f.district
    super._arena(f)


