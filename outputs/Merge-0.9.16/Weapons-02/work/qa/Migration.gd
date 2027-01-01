extends RefCounted
const Gear=preload("res://items/gear.gd")

# Build the expected result independently of Gear.ensure. Ignore only the random
# identifier assigned to an added starter. All previous item fields must survive.
static func account_before(prior:Dictionary,now:Dictionary,test:Callable)->void:
    var count:int=prior.inventory.size()
    var before:Dictionary=prior.equipment.duplicate()
    Gear.Collection.restore(prior)
    var grant:bool=(prior.collection.get("grip_pad",{}).get("flags",0)&1)==0
    var extra:Array=[]
    for id in now.inventory:
        if not prior.inventory.has(id):extra.append(id)
    test.call(extra.size()==int(grant),"one new grip only when eligible")
    if grant and extra.size()==1:
        var piece:=Gear.create("grip_pad")
        piece.id=extra[0]
        test.call(Gear.give(prior,piece,"starter"),"expected grant")
    if prior.equipment.has_all(["base","barrel"]) and not prior.equipment.has("grip") and now.equipment.has("grip"):
        var grip:Dictionary=prior.inventory.get(now.equipment.grip,{})
        test.call(grip.get("source","")=="starter" and grip.get("location","")=="storage","only starter taken")
        test.call(Gear.command(prior,"equip",{"slot":"grip","id":now.equipment.grip})=="","upgrade loadout")
    for key in ["inventory","equipment","pickup_count","discovered","collection","rack","blueprints"]:
        test.call(prior.get(key)==now.get(key),"expected migration "+key)
    var after:=now.duplicate(true)
    Gear.ensure(after)
    test.call(now==after,"repeat load does not add another starter")
    print("KIT old count=",count," grant=",grant," kept=",before==prior.equipment," already had grip=",before.has("grip")," ready=",Gear.stats(now).ready)
