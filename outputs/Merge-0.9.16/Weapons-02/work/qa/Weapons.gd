extends Node
const Gear=preload("res://items/gear.gd")
const Work=preload("res://session/workshop.gd")
const Fit=preload("res://ui/assembly/optimizer.gd")
const Rules=preload("res://WorkshopMod/Rules.gd")
const Fire=preload("res://combat/fire_control.gd")
const Recoil=preload("res://actors/arms/recoil.gd")
const Attacks=preload("res://combat/attacks.gd")
const Horde=preload("res://combat/horde/horde.gd")
const Arms=preload("res://actors/arms/models.gd")
const AMMO:={"SLUG":"single","SHOT":"scatter","DART":"bolt","STUN":"stun","PLASMA":"plasma","ACID":"acid","LASER":"beam"}
const TUBES:=["straight_barrel","scatter_barrel","piercer","bolt_rail","laser_lens","plasma_coil","rocket_tube"]
const MAGS:=["","box_mag","drum_mag","cell"]
const ATTACK:={"kind":"shot","direction":Vector3.FORWARD,"aim":false}
var errors:=0
var checks:=0
var probe
var tag:String
var mode:String
var ids:Dictionary={}
var folder:String
var finished:=false

func verify(ok:bool,what:String):
    checks+=1
    if ok:return
    errors+=1
    if errors<27:print("FAIL ",what)
func run(parent)->int:
    probe=parent
    mode=OS.get_cmdline_user_args()[0]
    tag=OS.get_cmdline_user_args()[-1]
    folder=OS.get_executable_path().get_base_dir()
    if not OS.get_user_data_dir().get_file().begins_with("Deadforge-Mir2-QA"):return 95
    TranslationServer.set_locale("ru")
    await probe.frames(2)
    if mode=="weapstats":
        acceptance()
        collaboration()
        matrix()
        zombies()
        verify(finished,"combat test did not complete")
    elif mode=="weapmodels":await meshes()
    else:
        var qa=load("res://qa/WeaponGame.gd").new()
        add_child(qa)
        await qa.run(self)
        verify(finished,"gameplay test did not complete")
    await probe.frames(3)
    print("VERDICT ",mode," ",checks," checks, ",errors," failures")
    return 0 if not errors and checks>0 else 88

func fill(m:Dictionary,rank:=0):
    ids.clear()
    for part in m.inventory.values():
        if not ids.has(part.model) or part.rarity==rank:ids[part.model]=part.id
    for model:String in Gear.DATA.models:
        if ids.has(model) and m.inventory[ids[model]].rarity==rank:continue
        var piece:=Gear.create(model,rank,50)
        verify(Gear.give(m,piece,"market"),"give "+model)
        ids[model]=piece.id
func kit(base:String="rifle",tube:String="straight_barrel",mag:String="box_mag",grip:String="grip_pad",stock:String="")->Dictionary:
    var s:={"base":ids[base],"barrel":ids[tube]}
    if grip:s["grip"]=ids[grip]
    if mag:s["magazine"]=ids[mag]
    if stock:s["stock"]=ids[stock]
    return s

func acceptance():
    var m:=probe.make_member(false) as Dictionary
    verify(Gear.DATA.validate().is_empty(),"resource validation")
    verify(Gear.DATA.starter.has("grip_pad") and m.inventory.size()==7,"starting set")
    var basic:=Fit.suggest(m,false,"dps")
    verify(basic.has_all(Rules.REQUIRED),"auto complete")
    verify(Work.apply_kit(m,basic,false)=="","fit starting gun")
    verify(Gear.stats(m).ready and Gear.stats(m).profile=="single","starting stats")
    var feed:=Fire.new()
    feed.equip(Work.project(m,Fit.suggest(m,false,"capacity")))
    feed.ammo=0
    verify(feed.ranged.has_magazine and feed.apply_bonuses({"refund":3})==3 and feed.ammo==3,"magazine bonus preserved")
    var no:=basic.duplicate()
    no.erase("grip")
    var payload:={"kit":no,"revision":1,"melee":false,"name":"x"}
    var before:=m.duplicate(true)
    verify(Work.apply_kit(m,no,false)=="gear_grip" and before==m,"apply rejected")
    verify(Work.change(m,"assemble",payload,[])=="gear_grip" and before==m,"host rejected")
    verify(Work.change(m,"save_kit",payload,[])=="gear_grip" and before==m,"blueprint rejected")
    payload["paint"]={"barrel":"C00:112233"}
    verify(Work.change(m,"assemble",payload,[])=="gear_grip" and before==m,"paint bypass rejected")
    verify(Work.preview_kit(m,no,false)=="","preview can omit grip")
    verify(not Gear.stats(m).ready,"weapon without grip disabled")
    var gun:=Fire.new()
    gun.equip(m)
    verify(gun.action("attack",ATTACK).is_empty(),"cannot fire")
    var legacy:=m.duplicate(true)
    legacy.inventory.erase(basic.grip)
    legacy.collection.erase("grip_pad")
    legacy.discovered-=1
    legacy.pickup_count-=1
    Gear.ensure(legacy)
    verify(legacy.inventory.size()==7 and legacy.equipment.has("grip") and Gear.stats(legacy).ready,"old gun upgraded")
    var upgraded:=legacy.duplicate(true)
    Gear.ensure(legacy)
    verify(legacy==upgraded,"upgrade idempotent")
    legacy.inventory.erase(legacy.equipment.grip)
    legacy.equipment.erase("grip")
    Gear.ensure(legacy)
    verify(legacy.inventory.size()==6 and not legacy.equipment.has("grip"),"sale not exploitable")
    verify(Fit.suggest(legacy,false,"random").is_empty(),"random incomplete disallowed")
    verify(Work.apply_kit(m,{},false)=="","disassemble allowed")
    var axe:=Fit.suggest(m,true,"dps")
    verify(Work.apply_kit(m,axe,true)=="" and Gear.stats(m,true).ready,"melee untouched")
    fill(m)
    for preference:String in Fit.GUN+["random"]:
        var best:=Fit.suggest(m,false,preference)
        verify(best.has_all(Rules.REQUIRED) and Rules.fits(m,best) and Gear.stats(Work.project(m,best)).ready,"suggest "+preference)
    verify(Fit.suggest(m,false,"dps",{ids.grip_pad:true,ids.quick_grip:true}).is_empty(),"reserved grips")
    var old:=kit("revolver","straight_barrel","box_mag","","")
    var index:=1
    for uid in old.values():Gear._move(m.inventory[uid],"rack",Work.rack_position(index))
    m.rack[index]={"melee":false,"kit":old,"name":"legacy"}
    verify(not Work.change(m,"rack_take",{"melee":false,"index":index},[]) and Gear.stats(m).ready,"legacy rack recovered")
    var ready:=kit("rifle")
    verify(not Work.change(m,"assemble",{"melee":false,"kit":ready,"name":"probe"},[]),"switch")
    var history:Dictionary=m[Work.previous_key(false)].duplicate()
    verify(not Work.change(m,"assemble",{"melee":false,"kit":ready,"name":"probe","paint":{"barrel":"C00:123456"}},[]),"paint")
    verify(m[Work.previous_key(false)]==history,"paint preserves undo")
    verify(not Work.change(m,"undo_kit",{"melee":false},[]) and Work.kit(m,false)==history,"undo")
    print("ENTRY complete starter, legacy, blueprint, auto, rack, paint, melee. checks=",checks," errors=",errors)

func matrix():
    var m:Dictionary=probe.make_member()
    fill(m)
    var signatures:Dictionary={}
    var timings:Dictionary={}
    var counts:Dictionary={}
    var combos:=0
    var chambers:=0
    var balance:Dictionary={}
    var workbook:Dictionary={}
    var mag_ids:=[""]
    for mid in Gear.DATA.models:
        if Gear.DATA.models[mid].slot=="magazine":mag_ids.append(mid)
    verify(mag_ids.size()==4 and Rules.BASES.size()==21,"catalog size")
    for base:String in Rules.BASES:
        var art:String=Rules.BASES[base]
        var profile:String=AMMO[art.get_slice("-",2)]
        counts[profile]=counts.get(profile,0)+1
        verify(Gear.DATA.models[base].receiver==art and Gear.DATA.models[base].profile==profile,art)
        var no_stock:=Gear.stats(Work.project(m,kit(base)))
        var stock:=Gear.stats(Work.project(m,kit(base,"straight_barrel","box_mag","grip_pad","stock_pad")))
        var light:=Gear.stats(Work.project(m,kit(base,"straight_barrel","box_mag","quick_grip")))
        var heavy:=Gear.stats(Work.project(m,kit(base,"rocket_tube")))
        var short:=Gear.stats(Work.project(m,kit(base,"scatter_barrel")))
        verify(stock.recoil<no_stock.recoil*.70 and stock.settle<no_stock.settle*.85,"stock "+art)
        verify(no_stock.recoil<light.recoil*.86 and light.aim<no_stock.aim and light.settle>no_stock.settle,"grip "+art)
        verify(heavy.recoil<short.recoil*.60 and heavy.cooldown>short.cooldown,"barrel "+art)
        balance[art]=[no_stock.damage*no_stock.pellets,no_stock.dps,no_stock.recoil,stock.recoil,light.recoil,heavy.recoil,short.recoil,no_stock.cooldown,no_stock.mode]
        var recoil:=Recoil.new()
        recoil.fire(no_stock,0.)
        signatures[art]=[]
        for n in 10:
            recoil.advance(.01666667)
            signatures[art].append(Vector3(recoil.travel,recoil.cant,recoil.lift))
            verify(recoil.offset.is_finite() and signatures[art][-1].is_finite(),"curve "+art)
        if art.begins_with("AK-"):
            var shape_key:=str(recoil._rise)+"/"+str(recoil._end)
            verify(not timings.has(shape_key),profile+" different timing")
            timings[shape_key]=true
        recoil.advance(5.0)
        verify(recoil.offset==Vector2.ZERO and recoil.travel==0. and recoil.cant==0. and recoil.lift==0.,"recovered "+art)
        for tube:String in TUBES:
            for mag:String in mag_ids:
                for grip:String in ["grip_pad","quick_grip"]:
                    for butt:String in ["","stock_pad","brace"]:
                        var desired:=kit(base,tube,mag,grip,butt)
                        var txt:=art+" "+tube+" "+mag
                        var view:=Work.project(m,desired)
                        var stats:=Gear.stats(view)
                        combos+=1
                        var slug:="|".join([art,tube,grip,butt,mag])
                        # Export the actual engine stats and the real first-shot camera response.
                        var motion:=Recoil.new()
                        motion.fire(stats,0.0)
                        var path:=PackedInt32Array()
                        var drift:=0.0
                        for sample in 100:
                            motion.advance(.0125)
                            path.append(roundi(motion.offset.x*1000.))
                            drift=maxf(drift,absf(motion.offset.y))
                        var gap:float=maxf(stats.reload,stats.cooldown) if not stats.has_magazine else stats.cooldown
                        workbook[slug]=[stats.damage*stats.pellets,stats.dps,stats.recoil,drift,Rules.rebound(stats).z,stats.capacity,stats.reload,gap,stats.mode,stats.range,stats.spread,stats.aim,path]
                        verify(stats.ready and stats.profile==profile and stats.pattern==base,txt+" profile")
                        verify(stats.dps>0 and stats.cooldown>0 and stats.recoil>0 and stats.recoil_x>0 and stats.range>0,txt+" combat")
                        verify(stats.capacity==(Gear.DATA.models[mag].capacity if mag else 1),txt+" cap")
                        verify(stats.pellets==(8 if profile=="scatter" else 1) and stats.burst==(3 if mag and base=="rifle" else 1),txt+" volley")
                        if mag:continue
                        chambers+=1
                        for piece:Dictionary in view.inventory.values():
                            piece["affixes"]={"mag":.5,"steady":.15}
                            piece.sharp=20
                            piece.rarity=7
                        var gun:=Fire.new()
                        gun.equip(view)
                        verify(gun.ranged.capacity==1 and gun.ammo==1 and gun.ranged.mode=="semi",txt+" buffs")
                        var strike:=gun.action("attack",ATTACK)
                        verify(strike.get("ok",false) and gun.ammo==0,txt+" fire")
                        var bonus:={"refund":33,"stamina":17.}
                        gun.energy=10.
                        verify(gun.apply_bonuses(bonus)==0 and gun.energy==27. and bonus.refund==33 and gun.ammo==0,txt+" no ammo bonus for chamber")
                        gun.tick(5.)
                        verify(not gun.action("attack",ATTACK) and gun.ammo==0,txt+" empty")
                        gun.equip(view)
                        verify(gun.ammo==0 and gun.action("reload",{}).get("ok",false),txt+" reload")
                        gun.tick(3.)
                        verify(gun.ammo==1 and gun.apply_bonuses({"refund":99})==0,txt+" refund")
    for k in AMMO:
        var ak:String="AK-REC-"+k
        var dp:String="DP-REC-"+k
        var m4:String="M4-REC-"+k
        verify(counts.get(AMMO[k])==3,k+" group")
        verify(balance[ak][2]>balance[m4][2]*1.18 and balance[ak][2]<balance[dp][2]*.84,k+" family recoil")
    verify(combos==3528 and chambers==882,"matrix size")
    print("MATRIX ",combos," equipped variants / ",chambers," chambers / ",timings.size()," kicks. errors=",errors)
    var output:=FileAccess.open(folder.path_join("balance.json"),FileAccess.WRITE)
    output.store_string(JSON.stringify(balance,"  "))
    output.close()
    var matrix_json:=FileAccess.open(folder.path_join("matrix.json"),FileAccess.WRITE)
    matrix_json.store_string(JSON.stringify(workbook))
    matrix_json.close()

func zombies():
    var m:Dictionary=probe.make_member()
    fill(m)
    var crowd:=Horde.new()
    add_child(crowd)
    var walls:Array[Rect2]=[]
    var source:=Vector3(0.,1.02,0.)
    var pass_count:=0
    for base:String in Rules.BASES:
        var kit_view:=Work.project(m,kit(base))
        var gun:=Fire.new()
        gun.equip(kit_view)
        var profile:String=gun.ranged.profile
        var sim:=Attacks.new()
        crowd.setup(walls,44)
        var target:=crowd.spawn("walker",Vector3(0,0,-5),1000.,0.,1.)
        var second:=crowd.spawn("walker",Vector3(.88,0,-5.),1000.,0.,1.)
        var third:=crowd.spawn("walker",Vector3(2.94,0,-5.),1000.,0.,1.)
        var rear:=crowd.spawn("walker",Vector3(0,0,-7.),1000.,0.,1.)
        var rng:=RandomNumberGenerator.new()
        rng.seed=83
        sim.configure(crowd,func(_a,_d,len0):return len0,rng)
        var strike:=gun.action("attack",ATTACK)
        var release:=sim.release(1,strike,source,{})
        var hits:=[release]
        hits.append_array(sim.advance(4.0,{}))
        var contact:float=0.
        var radius:float=0.
        var corrosion:=0
        for report:Dictionary in hits:
            verify(report.profile==profile and report.owner==1,"report identity "+base)
            contact+=report.damage
            radius=maxf(report.get("radius",0.),radius)
            if report.phase=="bleed":corrosion+=1
        var dealt:=1000.-crowd.health_of(target)
        verify(dealt>0.0 and contact>=dealt-.01,base+" hits primary "+str(dealt))
        verify(sim._pending.is_empty() and sim._wounds.is_empty(),base+" resolved")
        match profile:
            "single","beam":
                verify(release.points.size()==1 and absf(dealt-gun.ranged.damage)<.01,base+" instant")
            "scatter":
                verify(release.points.size()==8 and release.pellets==8,base+" shotgun")
            "bolt":
                verify(release.has("velocity") and release.accel.y<0 and crowd.health_of(rear)<1000.,base+" piercing dart")
            "stun":
                verify(release.arcs.size()==4 and crowd._ids[target].stun>.29 and (crowd._ids[second].stun>0 or crowd._ids[third].stun>0),base+" stun")
            "plasma":verify(radius>2.0 and crowd.health_of(second)<1000.,base+" plasma")
            "acid":
                verify(corrosion>=4 and corrosion%4==0 and radius>1.0 and absf(dealt-1.6*gun.ranged.damage)<.02,base+" corrosion "+str([dealt,corrosion]))
        if Rules.BASES[base].begins_with("AK-"):print("RANGE ",profile," primary=",snapped(dealt,.01)," total=",snapped(contact,.01)," ticks=",corrosion)
        sim.clear()
        pass_count+=1
    crowd.queue_free()
    verify(pass_count==21,"live zombies")
    finished=true

func meshes():
    var m:Dictionary=probe.make_member()
    fill(m,4)
    var count:=0
    for base:String in Rules.BASES:
        for tube:String in TUBES:
            var mag:String="box_mag" if count%2 else ""
            var sample:=kit(base,tube,mag,"quick_grip","stock_pad")
            if count%3==0:sample["muzzle"]=ids.brake
            if count%4==0 and Rules.rail(base):sample["sight"]=ids.reflex
            var view:=Work.project(m,sample)
            var spec:=Gear.stats(view)
            var shape:=Arms.build(Gear.appearance(view),false,true)
            add_child(shape)
            var path:=base+" "+tube
            verify(shape.has_node("grip") and shape.has_node("HandL") and shape.has_node("Muzzle"),path)
            verify(shape.get_meta("shot_profile")==spec.profile,path+" matches")
            var idle:Vector3=shape.get_node("HandL").position
            for t in [0.,.2,.35,.55,.72,1.0]:
                Arms.firing_pose(shape,t)
                var wrist:Node3D=shape.get_node("HandL")
                verify(wrist.transform.is_finite() and wrist.position.distance_to(idle)<.13,path+" fire")
            verify(shape.get_node("HandL").position.distance_to(idle)<.00001,path+" fired rest")
            for t in [0.,.1,.4,.55,.72,1.0]:Arms.reload_pose(shape,t,spec.reload)
            verify(shape.get_node("HandL").position.distance_to(idle)<.00001,path+" reload rest")
            count+=1
            shape.free()
            if count%7==0:await probe.frames()
    verify(count==147,"model pairs")
    peers(m)
    print("MESHES ",count," pairs loaded, fired and reloaded")
    finished=true

const Ledger=preload("res://network/exchange/ledger.gd")
var people:Dictionary={}
func account(peer:int)->Dictionary:return people[peer]

func collaboration():
    people={1:probe.make_member(false),2:probe.make_member(false)}
    fill(people[1])
    var holder:=ids.duplicate()
    fill(people[2])
    var lines:={1:[{"id":holder.dp_stun,"kind":"part"}],2:[{"id":ids.straight_barrel,"kind":"part"}]}
    var trade:={"peers":[1,2],"owner":1,"mode":"ranged","lines":lines}
    var before:=people.duplicate(true)
    var check:=Ledger.validate(self,trade)
    verify(not check.error and check.why=="gear_grip" and before==people,"co-op requires grip")
    lines[2].push_back({"id":ids.grip_pad,"kind":"part"})
    lines[1].push_back({"id":holder.reflex,"kind":"part"})
    check=Ledger.validate(self,trade)
    verify(not check.error and check.why=="gear_invalid" and before==people,"co-op verifies mount")
    lines[1].pop_back()
    check=Ledger.validate(self,trade)
    verify(not check.error and not check.why and check.preview.dps>0 and before==people,"co-op preview")
    verify(Ledger._place(people,trade,check),"co-op delivery")
    var ready:=Gear.stats(people[1])
    verify(ready.ready and ready.capacity==1 and ready.profile=="stun" and not people[2].inventory.has(ids.grip_pad),"co-op weapon")
    people.clear()
    print("CO-OP validated joint parts, preview and transfer")

class DummyPawn extends Node3D:
    var avatar:Dictionary
    var dest:={"action":0}
    var seated:=false

func peers(m:Dictionary):
    var displays=load("res://world/workshop/displays.gd").new()
    var pawn:=DummyPawn.new()
    var pivot:=Node3D.new()
    pawn.add_child(pivot)
    pawn.avatar={"hands":pivot}
    add_child(pawn)
    var checks_remote:=0
    var sim:=Attacks.new()
    var rng:=RandomNumberGenerator.new()
    sim.configure(null,Callable(),rng)
    for base:String in Rules.BASES:
        var peaks:=[]
        for stock:String in ["","stock_pad"]:
            var view:=Work.project(m,kit(base,"straight_barrel","box_mag","grip_pad",stock))
            var gun:=Fire.new()
            gun.equip(view)
            displays.show_weapon(pawn,Gear.appearance(view),false)
            var held:Node3D=pivot.get_node("Held")
            var rest:=Arms.held_rotation(held)
            var info:=sim.release(1,gun.action("attack",ATTACK),Vector3(0.,1.02,-4.8),{})
            if not info.has("weapon_motion"):
                verify(false,"missing transmitted motion")
                return
            verify(is_equal_approx(info.weapon_motion.x,gun.ranged.recoil),"motion "+base)
            var tip:Vector3=displays.remote_attack(pawn,info,Vector3.ZERO)
            verify(tip.is_finite() and tip!=Vector3.ZERO,"muzzle remote "+base)
            var peak:=0.
            for i in 42:
                displays._animate_held(.01)
                peak=maxf(peak,(held.rotation-rest).length())
            peaks.append(peak)
            displays._animate_held(2.)
            verify(displays._actions.is_empty() and held.rotation.is_equal_approx(rest) and peak>0.00001,"rest remote "+base)
            checks_remote+=1
        verify(peaks[0]>peaks[1]*1.35,"remote stock "+base+" "+str(peaks))
    pawn.free()
    displays.free()
    print("AVATARS ",checks_remote," remote animations, peak and rest")
