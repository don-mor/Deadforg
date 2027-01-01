extends "res://WorkshopMod/original/items/gear.gd"
const CoreGear=preload("res://WorkshopMod/original/items/gear.gd")
const PaintLocker=preload("res://WorkshopMod/PaintLocker.gd")
const IronLocker=preload("res://WorkshopMod/IronLocker.gd")
const CoatingRules=preload("res://WorkshopMod/Rules.gd")

# Existing saves may still carry a sight on an old diesel receiver. It gives no bonus and
# cannot render. Its inventory entry is released through the normal equip transaction.
static func _compatible(member:Dictionary)->Dictionary:
    var kit:Dictionary=member.get("equipment",{})
    if CoatingRules.fits(member,kit):return member
    var clean:=member.duplicate()
    clean.equipment=kit.duplicate()
    clean.equipment.erase("sight")
    return clean

static func appearance(member:Dictionary)->Dictionary:
    PaintLocker.observe(member)
    var items:=CoreGear._loadout(_compatible(member))
    var look:={"_rarity":{}}
    var coats:={}
    for s:String in items:
        var item:Dictionary=items[s]
        look[s]=item.model
        look._rarity[s]=item.rarity
        if s in CoatingRules.PAINTABLE:
            var coating:=PaintLocker.find(item.id)
            if coating:coats[s]=coating
    if not look.has("sight") and CoatingRules.rail(look.get("base","")):
        look["_iron"]=IronLocker.find(items.base.id,CoatingRules.BASES[look.base])
    if coats:look["_finish"]=coats
    return look

static func stats(member:Dictionary,melee:bool=false)->Dictionary:
    return CoreGear.stats(member if melee else _compatible(member),melee)

static func models(member:Dictionary)->Dictionary:
    return CoreGear.models(_compatible(member))

static func command(member:Dictionary,action:String,payload:Dictionary)->String:
    if action=="equip" and payload.get("id") is String:
        var piece:Dictionary=member.get("inventory",{}).get(payload.id,{})
        var slot:String=DATA.models.get(piece.get("model",""),{}).get("slot","")
        if slot=="sight":
            var desired:Dictionary=member.get("equipment",{}).duplicate()
            desired.sight=payload.id
            if not CoatingRules.fits(member,desired):return "gear_invalid"
        if slot=="base" and not CoatingRules.rail(piece.model) and member.get("equipment",{}).has("sight"):
            var trial:={"inventory":member.inventory.duplicate(),"equipment":member.equipment.duplicate()}
            for uid in [payload.id,trial.equipment.get("base",""),trial.equipment.sight]:
                if trial.inventory.has(uid):trial.inventory[uid]=trial.inventory[uid].duplicate()
            var problem:=CoreGear.command(trial,"unequip",{"slot":"sight"})
            if not problem:problem=CoreGear.command(trial,action,payload)
            if problem:return problem
            member.inventory=trial.inventory
            member.equipment=trial.equipment
            return ""
    return CoreGear.command(member,action,payload)
