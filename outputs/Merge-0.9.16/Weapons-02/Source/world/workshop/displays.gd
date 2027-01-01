extends "res://WorkshopMod/original/world/workshop/displays.gd"
const Kick=preload("res://actors/arms/recoil.gd")

# Reuse the local profile curves on remote avatars. The original handler still
# places the muzzle, animates the support hand and owns action lifetimes.
func remote_attack(pawn:Node3D,data:Dictionary,fallback:Vector3)->Vector3:
    var held:=pawn.avatar.hands.get_node_or_null("Held") as Node3D
    if not held or data.kind!="shot" or not data.get("weapon_motion") is Vector3 or not held.has_meta(&"shot_receiver"):
        return super.remote_attack(pawn,data,fallback)
    var id:=held.get_instance_id()
    var previous:Dictionary=_actions.get(id,{})
    var start:=super.remote_attack(pawn,data,fallback)
    var motion:Vector3=data.weapon_motion
    var pattern:String=held.get_meta(&"shot_receiver")
    var frame:Dictionary=Models.ArmorData.models[pattern]
    if motion.x<=0. or not motion.is_finite() or frame.profile!=data.profile:return start
    var kick:Kick=previous.get("kick")
    if kick==null:kick=Kick.new()
    var mode:String=frame.mode if held.has_node("magazine") else "semi"
    kick.fire({"pattern":pattern,"profile":frame.profile,"impulse":motion.x,"recoil":motion.x,
        "recoil_x":motion.y,"settle":motion.z,"mode":mode,"cooldown":data.cooldown,"zoom":1.0},0.)
    var row:Dictionary=_actions[id]
    # A short local round trip can also deliver the reload cue first.
    if previous.get("kind")=="reload" and previous.time<.10:
        row=previous
        _actions[id]=row
    row["kick"]=kick
    if row.kind=="shot":row.duration=maxf(row.duration,kick._end)
    return start

func begin_reload(pawn:Node3D,seconds:float)->void:
    # Automatic chamber loading starts on the last shot. Carry its motion
    # through the reload instead of dropping the whole shot action.
    var held:=pawn.avatar.hands.get_node_or_null("Held") as Node3D
    var old:Dictionary=_actions.get(held.get_instance_id(),{}) if held else {}
    super.begin_reload(pawn,seconds)
    if held and seconds>0 and old.has("kick"):
        _actions[held.get_instance_id()]["kick"]=old.kick

func _animate_held(delta:float)->void:
    if _actions.is_empty():return
    var active:=_actions.values()
    super._animate_held(delta)
    for row:Dictionary in active:
        if not row.has("kick") or not is_instance_valid(row.held) or not row.held.is_inside_tree():continue
        var held:Node3D=row.held
        var kick:Kick=row.kick
        kick.advance(delta)
        var rest:=Models.held_rotation(held)
        if row.time>=row.duration:
            held.rotation=rest
        else:
            if row.kind=="reload":rest.z=held.rotation.z
            held.rotation=rest+Vector3(deg_to_rad(kick.offset.x)+kick.lift*.052,
                deg_to_rad(kick.offset.y)+kick.cant*.017,kick.cant*.082)
