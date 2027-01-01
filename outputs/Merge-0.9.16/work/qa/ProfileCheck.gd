extends Node
const Vault=preload("res://persistence/vault.gd")
const Gear=preload("res://items/gear.gd")
const Legacy=preload("res://progression/legacy/legacy.gd")
const Refund=preload("res://persistence/transfer/clock_refund.gd")
const Lib=preload("res://persistence/transfer/library.gd")
const T="isolated-review-0916"
var approved:=[]
var errors:=0
var units:=0
var matches:=0
var total:=0
func check(ok:bool,note:String)->bool:
    total+=1
    if not ok:
        errors+=1
        print("FAIL ",note)
    return ok
func stable(early:Dictionary,late:Dictionary,owner:String,label:String)->bool:
    if not check(late.get("id","")==early.get("id",1),label+" world ID"):return false
    for field in ["stage","level"]:
        check(early.get(field,0)==late.get(field,0),label+" progression: "+field)
    var person:Dictionary=late.members.get(owner,{})
    var prior:Dictionary=early.members.get(owner,{})
    if not check(not person.is_empty() and not prior.is_empty(),label+" player"):return false
    for key in ["inventory","equipment","money","legacy","legacy_stage","upgrades","crystals","cores","scrap","cycle_spent","clock_credit"]:
        check(person.get(key)==prior.get(key),label+" player: "+key)
    check(not person.upgrades.has("E21") and not person.legacy.has("L26") and not person.permanent.has("seconds"), label+" obsolete timer removed")
    check(person.permanent==Legacy.values(prior),label+" recalculated according to 0.9.16")
    approved.append(JSON.stringify([person.permanent,person.upgrades,person.legacy,person.legacy_stage,late.stage,late.level,person.money,person.cores,person.get("clock_credit"),person.get("cycle_spent")], "", true,true).sha256_text())
    for uid in early.members:
        check(late.members.has(uid),label+" other members")
    check(Gear.appearance(person)==Gear.appearance(prior),label+" look")
    return not errors
func run(probe)->int:
    if not OS.get_user_data_dir().replace("\\","/").get_file().begins_with("Deadforge-Merge-SaveTest-0916-"):return 70
    var port=int(OS.get_cmdline_user_args()[-1])
    var v=Vault.new(T)
    var control=not ResourceLoader.exists("res://WorkshopMod/Page.gd")
    if not check(v._root.begins_with("user://test_profiles/"),"test profile only"):return 71
    var reviews=[]
    Gear.PaintLocker._load()
    Gear.IronLocker._load()
    var jobs=0
    var save_count=0
    var solo_count=0
    var host_count=0
    var before_count=0
    var reimbursements=0
    var reimbursed_cores=0
    var library=Lib.new()
    library.setup(v)
    for slot in range(1,4):
        var info=v.summary(slot)
        if info.state=="new_profile":continue
        if not check(info.state=="profile","profile healthy"):return 72
        var identity=v.identity(slot)
        var branch=v.Branches.head(v._root,slot)
        if not check(library.prepare_session(slot,{},false),"can open without publishing"):return 65
        if not check(v.Branches.head(v._root,slot)==branch,"no write during preview"):return 66
        save_count+=1
        for key in ["solo","host1","host2","host3"]:
            var old=v._load_world(slot,key)
            if not check(not v.last_error and not v.recovered,"read without fallback"):return 73
            if old.is_empty():continue
            if not check(old.members.has(identity.id),"identity in world"):return 74
            var expected:Dictionary=old.duplicate(true)
            if Refund.pending({key:old}):
                var previous=[]
                var directory=library._folder(slot,branch,key)
                for name in library._files(directory):
                    var rev=name.get_basename().to_int()
                    var snap=library._reader._decode(directory.path_join(name),slot,key,rev)
                    if snap:previous.append(snap)
                if not check(Refund.apply(expected,previous),"refund applied to expected data"):return 68
                before_count+=1
                reimbursements+=expected.members[identity.id].money-old.members[identity.id].money
                reimbursed_cores+=expected.members[identity.id].cores-old.members[identity.id].cores
            reviews.append([slot,identity,key,expected])
    print("MIGRATE worlds ",before_count," credit ",reimbursements," cores ",reimbursed_cores)
    print("READ profiles ",save_count," worlds ",reviews.size()," without fallback")
    for record in reviews:
        var slot=record[0]
        var person=record[1]
        var key=record[2]
        var old=record[3]
        var real=load("res://app/AppRoot.tscn").instantiate()
        real.test_context=T
        add_child(real)
        await probe.frames(18)
        var s=real.session
        if not check(s.testing and s.vault._root==v._root and s.link.loopback_only,"fully isolated"):return 75
        var solo=key=="solo"
        var mode="solo" if solo else "host"
        var room=1 if solo else int(key.right(1))
        var reason=s.begin(mode,slot,person.name,room,"127.0.0.1",port)
        if not check(reason.is_empty(),"enter "+mode+" "+reason):return 76
        for tick in 240:
            if s.started and real.local:break
            await probe.frames(1)
        if not check(s.started and real.local,"spawn "+mode):return 77
        await probe.frames(18)
        check(s.key==key and s.player_id==1 and s.me.equipment==old.members[person.id].equipment,"equipped")
        var visible=Gear.appearance(s.me)
        check(visible==Gear.appearance(old.members[person.id]),"model and color IDs")
        if not stable(old,s.world,person.id,"open"):return 78
        if real.modal:real.close_modal()
        await probe.frames(2)
        var where:Vector3=s.stations.bench+Vector3(.0,.0,1.1)
        where.y=.1
        real.local.global_position=where
        s.poses[1].pos=where
        await probe.frames(10)
        real._station("bench")
        await probe.frames(24)
        if control:
            if not check(real.modal and real.modal.section=="bench","open 0.9.16 bench"):return 79
        else:
            if not check(real.modal and real.modal.worktop and real.modal.worktop.stage=="edit","open saved workbench"):return 79
            check(real.modal.worktop.record.inventory==s.me.inventory,"workbench inventory")
        real.close_modal()
        await probe.frames(9)
        if not check(s.finish(),"finish and save"):return 80
        await probe.frames(28)
        var reload_world=v._load_world(slot,key)
        if not check(v.last_error=="" and not v.recovered,"read updated world"):return 81
        if not stable(old,reload_world,person.id,"round trip"):return 82
        var settled=v.Branches.head(v._root,slot)
        if not check(library.prepare_session(slot),"can return to previously opened world"):return 83
        if not check(v.Branches.head(v._root,slot)==settled and v._load_world(slot,key)==reload_world,"no changes when reopened"):return 84
        check(v.identity(slot).id==person.id,"same identity after close")
        jobs+=1
        if solo:solo_count+=1
        else:host_count+=1
        real.queue_free()
        await probe.frames(14)
    var proof=JSON.stringify(approved).sha256_text()
    var path=OS.get_executable_path().get_base_dir().path_join("save-rank-control.txt")
    if control:
        if not errors:
            var file=FileAccess.open(path,FileAccess.WRITE)
            file.store_string(proof)
            file.close()
    else:
        check(FileAccess.file_exists(path) and FileAccess.get_file_as_string(path)==proof,"same permanent bonuses as unmodified 0.9.16")
    print("REVIEW ",total," checks ",jobs," worlds, solo ",solo_count," host ",host_count," control ",control," errors ",errors)
    return 0 if errors==0 and jobs>0 and jobs==reviews.size() else 83
