extends "res://WorkshopMod/original/session/expedition.gd"
# Crossroads shares the original city route. The district is carried by the trip,
# leaving all four campaign tracks and boss tables intact.
var crossroads:=false

func setup(owner_session:Node,arena:Battle)->void:
    super.setup(owner_session,arena)
    arena.set_meta("crossroads_trip",weakref(self))

func reset()->void:
    crossroads=false
    super.reset()

func command(peer:int,action:String,payload:Dictionary)->void:
    if action=="prepare" and peer==1 and phase=="garage":
        var was:=crossroads
        crossroads=payload.get("location","city")=="city" and payload.get("district","")=="crossroads"
        super.command(peer,action,payload)
        if phase=="garage":
            crossroads=was
        return
    # repeat_trip always refers to the last accepted serial. A successful new
    # preparation replaces that serial and its layout together.
    super.command(peer,action,payload)

func snapshot()->Dictionary:
    var info:=super.snapshot()
    if crossroads and location=="city":info["district"]="crossroads"
    return info


func use_crossroads(host:bool)->bool:
    if host:return crossroads and location=="city"
    return session.field.get("district","")=="crossroads" and session.field.get("location","")=="city"

