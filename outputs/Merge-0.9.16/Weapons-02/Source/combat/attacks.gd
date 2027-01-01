extends "res://WorkshopMod/original/combat/attacks.gd"

# A compact presentation hint for other players. No inventory or skill data
# needs to travel with the shot. Contacts and recurring damage do not replay it.
func _event(a:Attack,phase:String)->Dictionary:
    var packet:=super._event(a,phase)
    if a.source.kind=="shot" and phase=="release" and a.stats.has("settle"):
        packet["weapon_motion"]=Vector3(a.stats.recoil,a.stats.recoil_x,a.stats.settle)
    return packet

# Keep the game's authoritative hit, armour, talent, damage attribution, kill and
# range logic. Extra effects must stop when the victim dies or the session ends.
func _damage(a:Attack,id:int,head:bool,multiple:float,source:String,out:Dictionary,push:=Vector3.ZERO)->void:
    var profile:String=a.stats.profile
    var acid:bool=profile=="acid" and a.source.kind=="shot"
    if acid and source=="bleed":
        multiple*=float(a.shared.get("corrosion",{}).get(id,1.0))
    var previous:float=out.damage
    var before:int=out.get("refund",0)
    super._damage(a,id,head,multiple,source,out,push)
    if a.source.kind=="shot" and not a.stats.get("has_magazine",true):out.refund=before
    if a.source.kind!="shot" or out.damage<=previous or (_crowd and _crowd.health_of(id)<=0.0):return
    if profile=="stun" and _crowd and source in ["direct","chain","extra"]:
        # Zero extra damage. Horde.hit applies the target's own stun resistance.
        var duration:float=a.stats.stun*(.62 if source=="chain" else 1.0)
        _crowd.hit(id,0.0,Vector3.ZERO,duration)
    elif acid and source in ["direct","extra","blast"]:
        # One residual dose per trigger and target even with bonus pellets. A
        # grazing splash inflicts proportionally less corrosion than a direct hit.
        var doses:Dictionary=a.shared.get_or_add("corrosion",{})
        if not doses.has(id):
            doses[id]=multiple
            _start_bleed(a,id)
        else:doses[id]=maxf(doses[id],multiple)
