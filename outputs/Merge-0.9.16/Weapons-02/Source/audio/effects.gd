extends "res://WorkshopMod/original/audio/effects.gd"

# Let the original feedback handler keep its deduplication, distance falloff and
# hit confirmations. Acid splashes use a short hiss in place of the blast sample.
var _acid_splash:=false

func feedback(data:Dictionary,parent:Node3D,context:Dictionary)->void:
    var was:=_acid_splash
    _acid_splash=data.get("profile","")=="acid" and data.has("explosion")
    super.feedback(data,parent,context)
    _acid_splash=was

func play_at(key:String,parent:Node3D,world_pos:Vector3,gain:float=1.,pitch:float=1.,group:String="",token:String="",urgency:float=0.)->bool:
    if key=="blast" and _acid_splash:
        key="flame"
        pitch*=1.32
        gain*=.71
    return super.play_at(key,parent,world_pos,gain,pitch,group,token,urgency)
