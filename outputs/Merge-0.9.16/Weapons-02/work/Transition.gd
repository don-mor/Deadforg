extends Node
# Isolated test of a running mir.1 process, a pack replacement, then a mir.2 start.
const Vault = preload("res://persistence/vault.gd")
const Market = preload("res://economy/market.gd")
const Cycle = preload("res://progression/rebirth/cycle.gd")
const Gear = preload("res://items/gear.gd")
const Work = preload("res://session/workshop.gd")
const Cases = preload("res://economy/cases/cases.gd")

var checked:=0
var bad:=0

func test(b:bool,title:String)->bool:
    checked+=1
    if not b:
        print("FAIL ",title)
        bad+=1
    return b

func make_old_save(v)->bool:
    if not test(v.summary(1).state=="new_profile" and v.update_identity(1,"Демо",1),"create isolated fixture"):return false
    var u=v.identity(1).id
    for where in ["solo","host1"]:
        var w=v.read_world(1,where)
        w.stage=1
        w.cycle=1
        var item={"cores":0,"crystals":3,"scrap":11,"money":10000,"legacy_stage":1,"legacy":{},"upgrades":{},"revision":0,"cycle_spent":0}
        Cycle.init_profile(item)
        Gear.ensure(item)
        Cases.ensure(item)
        Market.ensure(item,w,56)
        if not test(item.inventory.size()==6,"original six parts"):return false
        if not test(Gear.give(item,Gear.create("rocket_tube",2,67),"market"),"legacy tube"):return false
        var parts:={}
        for part in item.inventory.values():parts[part.model]=part.id
        var kit:={"base":parts.pistol,"barrel":parts.rocket_tube if where=="solo" else parts.scatter_barrel}
        if where=="host1":kit["magazine"]=parts.box_mag
        if not test(Work.apply_kit(item,kit,false)=="","older kit"):return false
        var gun:=Gear.stats(item)
        if not test(gun.ready and gun.profile==("rocket" if where=="solo" else "scatter"),"barrel used to set type"):return false
        w.members[u]=item
        if not test(v.write_world(1,where,w),"store "+where+" "+str(v.last_error)):return false
        if not test(v._load_world(1,where).members[u].inventory==item.inventory,"legacy set stored"):return false
    return true

func validate(v)->bool:
    var owner=v.identity(1)
    if not test(not owner.is_empty(),"fixture loaded"):return false
    var u=owner.id
    for where in ["solo","host1"]:
        var old=v.read_world(1,where)
        if not test(not old.is_empty() and not v.recovered,"load "+where):return false
        var state=old.members[u]
        var prior:Dictionary=state.inventory.duplicate(true)
        test(prior.size()==7 and not state.equipment.has("grip"),"7 legacy items")
        Gear.ensure(state)
        if not test(state.inventory.size()==8 and state.equipment.has("grip"),"one starter grip equipped"):return false
        for id in prior:test(state.inventory.get(id)==prior[id],"original part unchanged")
        var models:=Gear.models(state)
        test(models.grip=="grip_pad" and models.barrel==("rocket_tube" if where=="solo" else "scatter_barrel"),"tube and starter")
        var gun:=Gear.stats(state)
        test(gun.ready and gun.profile=="single","new receiver sets type")
        test((gun.capacity==1 if where=="solo" else gun.capacity>1),"magazine policy")
        if not test(v.write_world(1,where,old),"save new profile "+where+" "+str(v.last_error)):return false
        for step in 3:
            var updated=v._load_world(1,where)
            if not test(not updated.is_empty() and not v.recovered,"reopen "+where):return false
            var account=updated.members[u]
            Gear.ensure(account)
            test(account.money==10000 and account.crystals==3 and account.scrap==11,"funds unchanged")
            test(state.inventory==account.inventory and state.equipment==account.equipment,"no duplicates")
    return bad==0

func _ready():
    var args=OS.get_cmdline_user_args()
    var uid=OS.get_user_data_dir().replace("\\","/").get_file()
    if args.size()!=2 or uid!="Deadforge-Receiver-Fixture-"+args[1]:
        get_tree().quit(90)
        return
    var v=Vault.new("temporary-kit-"+args[1])
    if not v._root.begins_with("user://test_profiles/"):
        get_tree().quit(91)
        return
    var version=ProjectSettings.get_setting("application/config/version")
    print("ISOLATED ",version)
    var ok=false
    if args[0]=="seed" and version=="0.9.16+mir.1":
        ok=make_old_save(v)
        if ok:
            var marker=OS.get_executable_path().get_base_dir().path_join("switch-"+args[1])
            var f=FileAccess.open(marker+".ready",FileAccess.WRITE)
            f.store_string(str(OS.get_process_id()))
            f.close()
            var tm=Time.get_ticks_msec()
            while not FileAccess.file_exists(marker+".go") and Time.get_ticks_msec()-tm<25000:
                await get_tree().process_frame
            if not test(FileAccess.file_exists(marker+".go"),"updated file available"):ok=false
            var fresh=load("res://Crossroads/Overview.res")
            var old_cfg=ResourceLoader.load("res://items/parts.tres","",ResourceLoader.CACHE_MODE_IGNORE)
            test(fresh!=null and fresh.get_width()>0,"delayed map load")
            test(old_cfg and old_cfg.starter.size()==6 and old_cfg.models.rocket_tube.profile=="rocket","old catalogue re-read")
            var prior=v._load_world(1,"solo")
            if test(not prior.is_empty(),"old save reopens"):
                test(Gear.stats(prior.members[v.identity(1).id]).profile=="rocket","previous client still plays")
            print("REOPEN earlier resources after replacement ",bad==0)
    elif args[0]=="read" and version=="0.9.16+mir.2":
        ok=validate(v)
    print("FIXTURE ",args[0]," checks ",checked," errors ",bad," success ",ok)
    get_tree().quit(0 if ok and bad==0 else 96)
