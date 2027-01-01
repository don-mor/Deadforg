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

# The collection already records a permanent bit for each discovered rarity. Using
# that bit keeps old saves portable and prevents farming another grip by selling it.
static func ensure(member:Dictionary)->void:
    CoreGear.ensure(member)
    if (int(member.get("collection",{}).get("grip_pad",{}).get("flags",0)) & 1)==0:
        CoreGear.give(member,CoreGear.create("grip_pad"),"starter")
    var held:Dictionary=member.equipment
    if held.has("grip") or not held.has_all(["base","barrel"]):return
    # Upgrade legacy weapons once. Never take a part from another kit, sale or loan.
    for item:Dictionary in member.inventory.values():
        if item.model=="grip_pad" and item.location=="storage" and item.get("source","")=="starter" and not item.get("loan",false) and not item.get("reserved",false) and not item.get("trade_pending",false):
            CoreGear.command(member,"equip",{"slot":"grip","id":item.id})
            return

static func _control(out:Dictionary,parts:Dictionary,ranks:Dictionary,frame:Dictionary,tube:Dictionary)->void:
    # Butt contact mostly absorbs vertical movement. Grip is most apparent when
    # tracking laterally. Recovery is independent of the rate of fire.
    var stock:=CoreGear._modifier(parts,"stock","control")
    var grip:=CoreGear._modifier(parts,"grip","control")
    var brake:=CoreGear._modifier(parts,"muzzle","control")
    var kick:float=frame.recoil*tube.recoil/(1.0+brake)
    out["impulse"]=kick/((1.0+1.50*stock)*(1.0+4.0*grip))
    out.recoil=out.impulse/CoreGear._factor(ranks,"R03")
    out.recoil_x=kick*frame.lateral*tube.lateral/((1.0+stock)*(1.0+6.5*grip)*CoreGear._factor(ranks,"R04"))
    out["settle"]=clampf(frame.settle*tube.settle*1.24/((1.0+0.70*stock)*(1.0+2.6*grip)),0.50,1.90)

static func stats(member:Dictionary,melee:bool=false)->Dictionary:
    if melee:return CoreGear.stats(member,true)
    var parts:=CoreGear._loadout(_compatible(member))
    var out:=CoreGear.stats({},false)
    out.luck=CoreGear._modifier(parts,"charm","luck")
    if not parts.has_all(CoatingRules.REQUIRED):return out
    var frame:Dictionary=DATA.models[parts.base.model]
    var tube:Dictionary=DATA.models[parts.barrel.model]
    var ranks:Dictionary=member.get("upgrades",{})
    var perks:Dictionary=member.get("permanent",{})
    out.ready=true
    out.profile=frame.profile
    out.range=frame.range*tube.range
    out.swap/=CoreGear._factor(ranks,"P08")
    CoreGear._ranged_stats(out,parts,ranks,frame)
    out.chain=int(frame.get("chain",0))
    out.stun=float(frame.get("stun",0.0))
    out.cooldown*=tube.cooldown
    out.spread*=tube.spread
    out.swap*=frame.weight
    out.aim*=frame.weight
    _control(out,parts,ranks,frame,tube)
    var affixes:=CoreGear.Rolls.bonuses(parts,false)
    CoreGear.Rolls.modify(out,affixes,false)
    out.crit_chance+=float(perks.get("crit_chance",0.0))
    out["crit_damage"]=float(perks.get("crit_damage",0.0))
    var control:=1.0+float(perks.get("recoil",0.0))
    out.recoil/=control
    out.recoil_x/=control
    out.reload/=1.0+float(perks.get("reload",0.0))
    out.cooldown=maxf(MIN_INTERVAL,out.cooldown/(1.0+float(perks.get("fire_rate",0.0))))
    # Capacity rolls, talents and burst fire never create extra rounds in the chamber.
    out["has_magazine"]=parts.has("magazine")
    if not out.has_magazine:
        out.capacity=1
        out.mode="semi"
        out.burst=1
    var factor:=CoreGear._factor(ranks,"P05")*CoreGear._factor(ranks,"R01")
    factor*=(1.0+float(affixes.power))*(1.0+float(perks.get("damage",0.0)))
    factor/=float(frame.pellets)
    out.damage_sources["base"]=factor*frame.damage*0.68*CoreGear._power(parts.base)
    out.damage_sources["barrel"]=factor*frame.damage*0.32*tube.damage*CoreGear._power(parts.barrel)
    var charm:=factor*CoreGear._modifier(parts,"charm","damage")
    if charm>0.0:out.damage_sources["charm"]=charm
    for contribution:float in out.damage_sources.values():out.damage+=contribution
    var gaps:int=out.capacity-1
    var recovery:float=out.cooldown
    if out.burst>1:
        gaps+=floori(float(gaps)/out.burst)
        if out.capacity%out.burst==0:recovery*=2.0
    var cycle:float=gaps*out.cooldown+maxf(out.reload,recovery)
    out.dps=out.damage*out.pellets*out.capacity/cycle
    return out

# A key over item IDs distinguishes an actual workshop change from ordinary
# balance / money updates. The latter must not switch weapons or refill ammo.
static func weapon_key(member:Dictionary)->String:
    var ids:Dictionary=member.get("equipment",{})
    var key:PackedStringArray=[]
    for slot in DATA.ranged_slots:key.append(ids.get(slot,""))
    return "/".join(key)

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
