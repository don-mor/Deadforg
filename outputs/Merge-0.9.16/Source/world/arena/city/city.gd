extends "res://WorkshopMod/original/world/arena/city/city.gd"
# The standard city scene is still used verbatim on the original route.
var district:Node3D

func prepare_remains(serial:int,location:String,host:bool)->void:
    if covers.size()<=32:
        super.prepare_remains(serial,location,host)
        return
    remains=preload("res://Crossroads/WideGround.gd").new()
    var solid:=fixed.duplicate()
    solid.append_array(slices)
    remains.setup(bounds,solid,serial,location,host,fixed_heights,covers)
    add_child(remains)

func _ready()->void:
    var arena:=get_parent()
    var enabled:=has_meta("crossroads_preview")
    if arena and arena.has_meta("crossroads_trip"):
        var trip=arena.get_meta("crossroads_trip").get_ref()
        if trip:enabled=trip.use_crossroads(arena._host)
    if not enabled:
        super._ready()
        return
    district=preload("res://Crossroads/District.gd").new()
    add_child(district)
    district.build(self,low_power)

func set_low_power(reduced:bool)->void:
    super.set_low_power(reduced)
    if is_instance_valid(district):district.quality(reduced)



