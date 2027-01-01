extends "res://WorkshopMod/original/ui/assembly/optimizer.gd"
const OriginalSelection=preload("res://WorkshopMod/original/ui/assembly/optimizer.gd")

# Every scored weapon has a receiver, a barrel and a real grip. Optional slots
# then compete against the current choice on that same playable loadout.
static func suggest(member:Dictionary,melee:bool,priority:String,reserved:Dictionary={})->Dictionary:
    if melee:return OriginalSelection.suggest(member,true,priority,reserved)
    if priority!="random" and priority not in GUN:return {}
    var slots:=Gear.slots(false)
    var pool:Dictionary={}
    var strongest:Dictionary={}
    for slot:String in slots:pool[slot]=[]
    for piece:Dictionary in member.inventory.values():
        var slot:String=Gear.DATA.models[piece.model].slot
        if not pool.has(slot) or not Work.available_for_fitting(piece,reserved):continue
        if priority=="random":pool[slot].append(piece.id)
        elif not strongest.has(piece.model) or Gear._power(piece)>Gear._power(strongest[piece.model]):
            strongest[piece.model]=piece
    for piece:Dictionary in strongest.values():pool[Gear.DATA.models[piece.model].slot].append(piece.id)
    for slot in Work.Rules.REQUIRED:
        if pool[slot].is_empty():return {}
    var result:Dictionary={}
    if priority=="random":
        for slot:String in slots:
            if pool[slot].is_empty():continue
            if slot=="sight" and not Work.Rules.rail(member.inventory[result.base].model):continue
            result[slot]=pool[slot].pick_random()
        return result
    var best:Dictionary={}
    # A magazine is not mandatory. Score the chamber as a real fourth option.
    var mags:Array=pool.magazine.duplicate()
    mags.append("")
    for base:String in pool.base:
        for barrel:String in pool.barrel:
            for grip:String in pool.grip:
                for mag:String in mags:
                    var candidate:={"base":base,"barrel":barrel,"grip":grip}
                    if mag:candidate["magazine"]=mag
                    var stats:=OriginalSelection.report(Work.project(member,candidate),false)
                    if OriginalSelection._better(stats,best,priority,false):
                        result=candidate
                        best=stats
    for slot in ["stock","muzzle","sight","charm"]:
        if slot=="sight" and not Work.Rules.rail(member.inventory[result.base].model):continue
        for uid:String in pool[slot]:
            var candidate:=result.duplicate()
            candidate[slot]=uid
            var stats:=OriginalSelection.report(Work.project(member,candidate),false)
            if not result.has(slot) or OriginalSelection._better(stats,best,priority,false):
                result=candidate
                best=stats
    return result
