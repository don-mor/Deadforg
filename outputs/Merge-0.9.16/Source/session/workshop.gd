extends "res://WorkshopMod/original/session/workshop.gd"
const NativeWork=preload("res://WorkshopMod/original/session/workshop.gd")
const PaintLocker=preload("res://WorkshopMod/PaintLocker.gd")
const Rules=preload("res://WorkshopMod/Rules.gd")

static func apply_kit(member:Dictionary,desired:Dictionary,melee:bool)->String:
    if not melee and not Rules.fits(member,desired):return "gear_invalid"
    return NativeWork.apply_kit(member,desired,melee)

# On older saves a complete diesel kit can already sit on the rack. Never hide it
# because the visual model omits its sight. Inspection must leave the inventory alone.
static func exposed(member:Dictionary)->Array:
    var mounts:Dictionary=member.get("rack",{})
    var copy:Dictionary={}
    for i in mounts:
        var entry:Dictionary=mounts[i]
        if entry.melee or Rules.fits(member,entry.kit):continue
        if copy.is_empty():copy=mounts.duplicate()
        copy[i]=entry.duplicate(true)
        copy[i].kit.erase("sight")
    if copy.is_empty():return NativeWork.exposed(member)
    var view:=member.duplicate()
    view.rack=copy
    return NativeWork.exposed(view)

# Restore legacy sets with the sight loose in storage. Run the original inventory
# transaction on a copy so a blocked rack or an invalid drop does not move anything.
static func _legacy(member:Dictionary,action:String,data:Dictionary,occupied:Array)->String:
    var trial:=member.duplicate(true)
    match action:
        "rack_take":
            var entry:Dictionary=trial.rack[data.index]
            var uid:String=entry.kit.sight
            var part:Dictionary=trial.inventory.get(uid,{})
            if entry.melee or part.get("location")!="rack" or part.get("position")!=NativeWork.rack_position(data.index):return "gear_missing"
            NativeWork.Gear._move(part,"storage")
            entry.kit.erase("sight")
        "rack_store":
            var issue:=NativeWork.Gear.command(trial,"unequip",{"slot":"sight"})
            if issue:return issue
        "undo_kit":
            trial[NativeWork.previous_key(false)].erase("sight")
        _:return "gear_invalid"
    var issue:=NativeWork.change(trial,action,data,occupied)
    if not issue:member.merge(trial,true)
    return issue

static func take_kit(member:Dictionary,id:String)->String:
    var entry:Dictionary=member.get("dropped",{}).get(id,{})
    if entry.is_empty() or entry.get("melee",true) or Rules.fits(member,entry.kit):return NativeWork.take_kit(member,id)
    var where:String=member.inventory.get(id,{}).get("location","")
    if where not in NativeWork.Drops.CLOSED or not NativeWork.Drops.valid(member,id,where):return "gear_missing"
    var trial:=member.duplicate(true)
    NativeWork.Gear._move(trial.inventory[entry.kit.sight],"storage")
    trial.dropped[id].kit.erase("sight")
    var issue:=NativeWork.take_kit(trial,id)
    if not issue:
        member.merge(trial,true)
        if not trial.has("dropped"):member.erase("dropped")
    return issue

static func change(member:Dictionary,action:String,data:Dictionary,occupied:Array)->String:
    var desired:Variant=data.get("kit",{}) if action in ["assemble","save_kit"] else {}
    var ranged:bool=data.get("melee")==false
    if ranged:
        if action=="undo_kit":desired=member.get(NativeWork.previous_key(false),{})
        if action=="rack_store":desired=NativeWork.kit(member,false)
        if action=="rack_take" and data.get("index") is int:
            desired=member.get("rack",{}).get(data.index,{}).get("kit",{})
        if desired is Dictionary and not Rules.fits(member,desired):
            if action in ["rack_take","rack_store","undo_kit"] and not data.has("paint"):
                return _legacy(member,action,data,occupied)
            if action in ["assemble","save_kit"]:return "gear_invalid"
    if not data.has("paint"):return NativeWork.change(member,action,data,occupied)
    if not ranged or action!="assemble" or not desired is Dictionary or not data.paint is Dictionary:return "gear_invalid"
    if data.paint.size()>Rules.PAINTABLE.size():return "gear_invalid"
    for slot:Variant in data.paint:
        if not slot is String or slot not in Rules.PAINTABLE or not desired.has(slot) or not Rules.recipe_ok(data.paint[slot]):return "gear_invalid"
    var payload:=data.duplicate()
    payload.erase("paint")
    var problem:=NativeWork.change(member,action,payload,occupied)
    if problem:return problem
    if data.paint:PaintLocker.stage(member,desired,data.paint)
    return ""
