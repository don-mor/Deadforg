extends Node

const Gear=preload("res://items/gear.gd")
const Work=preload("res://session/workshop.gd")
const Rules=preload("res://WorkshopMod/Rules.gd")
var q
var p
var game
var session
var hands
var calls:=0
var state_name:String
var completed:=false

func run(suite):
    q=suite
    p=q.probe
    process_mode=PROCESS_MODE_ALWAYS
    game=load("res://app/AppRoot.tscn").instantiate()
    game.test_context="weaponsv2_"+q.tag
    state_name=q.folder.path_join("check-"+q.tag+".bin")
    add_child(game)
    await p.frames(12)
    session=game.session
    game._launch("solo","Мастерская",1,"",0)
    for i in 200:
        if session.started and game.local:break
        await p.frames()
    if not session.started or not game.local:
        print("FAIL Launch ",game.menu.error.text)
        return
    hands=game.hands
    game.local.set_process_input(false)
    game.local.set_process_unhandled_input(false)
    await p.frames(30)
    match q.mode:
        "weapbench":await build_first()
        "weapreturn":await reload_game()
        "weapflow":await changed()
        "weaprange","weapfilm","weapshots","weappairs","weapslate":await range_test()
        "weapui":await ui_test()
        "weapwave":await expedition_test()
    Input.action_release("attack")
    Input.action_release("aim")
    print("CLOSE session ",session.finish())
    await p.frames(5)
    q.finished=completed

func open_table():
    var where:Vector3=session.stations.bench+Vector3(0.,0.,1.1)
    where.y=.1
    game.local.global_position=where
    session.poses[1].pos=where
    await p.frames(9)
    game._station("bench")
    await p.frames(23)
    if not game.modal or not "worktop" in game.modal:
        print("FAIL BENCH ",game.modal)
        return null
    var w=game.modal.worktop
    w.request.connect(func(what,data):
        if what=="assemble":
            calls+=1
            q.verify(session.link._valid_payload(data,16384),"payload validation")
            print("REQUEST ",calls," keys=",data.kit.keys()," revision=",data.revision))
    return w

func perform(w,pictures:bool=false)->bool:
    var s=w.station
    var t=s.torch
    var first_count:=calls
    var seen:=[]
    var held:=0
    var checkpoint:=false
    var switched:=false
    w.intent("main")
    for frame in 3400:
        if w.stage!="work":break
        if s.torch!=t:
            t=s.torch
            held=0
        if not s.done and s.mode in ["barrel","stock"]:
            if t.waiting:
                if held:
                    t.steer(held,false)
                    held=0
                w.intent("main")
            elif t.active():
                if held and (t.direction(t.hits)!=held or t.overheated or (t.heat>.8 and t.pool==0.)):
                    t.steer(held,false)
                    held=0
                if not held and t.heat<.77 and not t.overheated:
                    held=t.direction(t.hits)
                    t.steer(held,true)
                if pictures and s.mode=="barrel" and t.hits==4 and not checkpoint:
                    checkpoint=true
                    await p.shot("02-weld",1)
        elif not s.done and s.mode in ["grip","sight","muzzle","magazine"]:
            if int(frame)%4==0:s.assist(true)
        if not s.mode.is_empty() and not seen.has(s.mode):
            seen.append(s.mode)
            print("STEP ",s.mode," ",w.number+1,"/",w.plan.size())
        if not switched and s.mode=="grip" and q.mode=="weapflow":
            # Simulate a normal, unrelated inventory update during the final steps.
            var live:Dictionary=session.account(1)
            live.revision+=1
            session.sync_all()
            switched=true
        await p.frames()
    if held:t.steer(held,false)
    for retry in 100:
        if w.stage!="waiting":break
        await p.frames()
    await p.frames(10)
    print("AUTO ",w.stage," request=",calls-first_count," state=",w.feedback_msg," | ",w.pending," | live=",Gear.models(session.me)," hands=",hands.melee)
    if w.stage!="success":
        await p.shot("fail-"+q.tag,1)
        return false
    q.verify(calls==first_count+1,"exactly one automatic save")
    q.verify(Work.kit(session.me,false)==w.draft and w.draft==w.equipped,"selected IDs equipped")
    q.verify(Gear.stats(session.me).ready and hands.weapon and not hands.melee and not session.weapons[1].melee,"ranged held")
    q.verify(hands._models==Gear.appearance(session.me),"hands match save")
    return true

func snapshot():
    var file:=FileAccess.open(state_name,FileAccess.WRITE)
    file.store_var([Work.kit(session.me,false),Gear.appearance(session.me),Work.build_name(session.me,false),session.me.inventory.size()])
    file.close()

func build_first():
    var w=await open_table()
    if not w:return
    q.verify(w.draft.has_all(["base","barrel","grip","magazine"]),"fresh proposal")
    q.verify(w.record.inventory[w.draft.grip].source=="starter","starter grip")
    w.select("grip")
    var held:String=w.draft.grip
    w.choose("")
    await p.frames(15)
    q.verify(not w.draft.has("grip") and w.main_button.disabled and not w.station.item.has_node("grips"),"no hidden grip")
    w._try_start()
    q.verify(w.stage=="edit" and calls==0,"cannot start without grip")
    await p.shot("00-missing",2)
    w.choose(held)
    w.select("magazine")
    w.choose("")
    w.select("base")
    await p.shot("01-chamber",20)
    if not await perform(w,true):return
    q.verify(session.weapons[1].ammo==1 and hands.ammo==1 and hands.capacity==1,"one round equipped")
    await p.shot("03-saved",20)
    var current:Dictionary=w.draft.duplicate()
    w.intent("leave")
    await p.frames(14)
    q.verify(not game.modal and Work.kit(session.me,false)==current,"exit without confirm")
    snapshot()
    print("SAVED FIRST state=",state_name.get_file())
    completed=true

func reload_game():
    var file:=FileAccess.open(state_name,FileAccess.READ)
    if not file:return
    var saved:Array=file.get_var()
    file.close()
    print("RESTORED ",Gear.models(session.me)," hand ",hands._models.get("base")," ammo ",hands.ammo,"/",hands.capacity)
    q.verify(Work.kit(session.me,false)==saved[0] and Gear.appearance(session.me)==saved[1],"relaunch same slots and paint")
    q.verify(Work.build_name(session.me,false)==saved[2] and session.me.inventory.size()==saved[3],"same title and counts")
    q.verify(hands.weapon and not hands.melee and hands._models==saved[1],"relaunch equipped")
    var w=await open_table()
    if not w:return
    q.verify(w.draft==saved[0] and w._is_same(),"bench shows restored weapon")
    if w.draft.has("magazine"):
        completed=true
        return
    if not await lane(w):return
    await p.shot("04-chamber-idle")
    await press_shot(4)
    q.verify(hands.ammo==0 and hands.reloading>0.0 and session.weapons[1].ammo==0,"both peers see empty")
    await press_shot(2)
    q.verify(hands.ammo==0 and session.weapons[1].ammo==0,"no second shot")
    await p.shot("05-single-reload",19)
    await p.frames(86)
    q.verify(hands.ammo==1 and session.weapons[1].ammo==1 and hands.reloading<=0.,"both peers see reloaded")
    await p.shot("06-reloaded",3)
    print("CHAMBER live ",hands.ammo,"/",hands.capacity," host=",session.weapons[1].ammo)
    completed=true

func lane(w)->bool:
    w.intent("range")
    for i in 210:
        await p.frames()
        if not game.modal and session.practice.available(game.local.position):break
    if game.modal:return false
    game.local.enabled=true
    game.local.rotation.y=0.
    game.local.pitch=-.04
    game.local.eye.rotation=Vector3.ZERO
    game.local._turn(Vector2.ZERO)
    await p.frames(44)
    if not session.practice.available(game.local.position):
        var pos:=Vector3(0.,.1,-4.75)
        game.local.global_position=pos
        session.poses[1].pos=pos
        await p.frames(35)
    game.local.enabled=true
    await p.frames(3)
    print("LANE permitted=",hands.permitted," pos=",game.local.position," camera=",hands._camera.global_position)
    return hands.permitted and hands.weapon and not game.modal

func press_shot(frames:int):
    Input.action_press("attack")
    await p.frames(frames)
    Input.action_release("attack")
    await p.frames(1)

func changed():
    var player:Dictionary=session.account(1)
    q.fill(player,5)
    var first:Dictionary=q.kit("rifle")
    var current:Dictionary=q.kit("dp_stun","bolt_rail","drum_mag","quick_grip","stock_pad")
    current["muzzle"]=q.ids.brake
    q.verify(not Work.apply_kit(player,first,false),"old loadout")
    q.verify(not Work.apply_kit(player,{"melee_base":q.ids.haft,"head":q.ids.blade},true),"axe")
    session.weapons[1].equip(player)
    session.sync_all()
    await p.frames(12)
    var gun=session.weapons[1]
    gun.action("switch",{"melee":true})
    hands._show_weapon(true)
    q.verify(hands.melee and gun.melee,"melee selected before")
    var w=await open_table()
    if not w:return
    q.verify(w.draft==first,"first held")
    w._swap(current,"Гроза")
    await p.shot("07-new-gear",24)
    if not await perform(w,false):return
    q.verify(gun.ranged.profile=="stun" and hands._gun.profile=="stun","receiver swap")
    q.verify(Work.build_name(session.me,false)=="Гроза","new weapon title")
    q.verify(not w.station.item.has_node("sights"),"diesel has no rail")
    await p.shot("08-upgraded",25)
    w.intent("secondary")
    await p.frames(17)
    q.verify(w.stage=="paint" and w.painter.active,"opt-in paint after automatic equip")
    if w.stage!="paint":return
    q.verify(await p.paint_job(w,"C00","stock","09-stock"),"paint two sides")
    var kit_before:Dictionary=Work.kit(session.me,false)
    w.intent("secondary")
    await p.frames(32)
    print("PAINT committed stage=",w.stage," clicks=",calls," value=",Gear.appearance(session.me).get("_finish",{})," prev=",session.me.get(Work.previous_key(false),{}).size())
    q.verify(w.stage=="success" and calls==2,"paint confirmed")
    q.verify(kit_before==Work.kit(session.me,false) and hands._models==Gear.appearance(session.me),"same loadout painted")
    q.verify(Gear.appearance(session.me).get("_finish",{}).get("stock")=="C00:9d3133","stored color")
    q.verify(session.me[Work.previous_key(false)]==first,"original retained for undo")
    w.intent("main")
    await p.frames(12)
    q.verify(not game.modal and not hands.melee,"exit with new firearm")
    snapshot()
    completed=true
const EXHIBIT:=["rifle","m4_shot","crossbow","dp_stun","m4_plasma","lmg","ak_laser"]
var frame_count:=0
var shot_seen:Dictionary={}
var peak_angles:Dictionary={}
var camera_alignment:=0.0
func range_test():
    var player:Dictionary=session.account(1)
    var pairs:bool=q.mode=="weappairs"
    var short:bool=q.mode=="weapslate"
    var film:bool=q.mode=="weapfilm" or pairs or short
    var export_mode:bool=film or q.mode=="weapshots"
    q.fill(player,2 if pairs else (3 if export_mode else 0))
    session.sync_all()
    await p.frames(12)
    var w=await open_table()
    if not w:return
    session.practice.rng.seed=123
    var names:Array=EXHIBIT if export_mode else Rules.BASES.keys()
    if pairs:names=["pump","pump","pump","pump","pump","pump","dp_shot","m4_shot"]
    if short:names=["rifle","dp_stun","m4_plasma","lmg"]
    var seen:=[]
    var index:=0
    var video_dir:String=q.folder.path_join("take-"+q.tag)
    var slate
    if film:
        DirAccess.make_dir_recursive_absolute(video_dir)
        var layer:=CanvasLayer.new()
        layer.layer=120
        layer.name="GameplayChapters"
        add_child(layer)
        slate=load("res://qa/Film.gd").new()
        layer.add_child(slate)
        slate.setup(video_dir,pairs)
    hands.intent.connect(func(verb,info):
        if verb=="attack" and info.kind=="shot":
            var key:String=hands._gun.profile
            shot_seen[key]=int(shot_seen.get(key,0))+1
            if not film:print("FIRE ",key," origin=",hands._camera.global_position," direction=",info.direction," aim=",info.aim," zoom=",hands._zoom)
            if info.aim and hands.weapon.has_meta("iron"):
                var a:Vector3=hands.weapon.to_global(hands.weapon.get_meta("window"))
                var b:Vector3=hands.weapon.to_global(hands.weapon.get_meta("front_point"))
                q.verify(info.direction.dot((b-a).normalized())>.999999,"iron aim "+key))
    for base:String in names:
        var cartridge:String=Rules.BASES[base].get_slice("-",2)
        var profile:String=q.AMMO[cartridge]
        var desired:Dictionary=q.kit(base,"straight_barrel","box_mag","quick_grip","" if export_mode else "stock_pad")
        if pairs:
            desired=q.kit(base,"scatter_barrel" if index==4 else ("rocket_tube" if index==5 else "straight_barrel"),"box_mag","quick_grip" if index==2 else "grip_pad","stock_pad" if index==1 else "")
        var title:String=Gear.label(base)
        session.request("assemble",{"melee":false,"revision":session.me.revision,"name":title,"kit":desired})
        await p.frames(10)
        q.verify(w.draft==desired and Gear.models(session.me).get("base")==base,"selected "+base)
        if w.draft!=desired:
            print("REJECTED ",w.feedback_msg," ",w.draft.keys()," ",w.equipped.keys())
            return
        if not await lane(w):return
        var ads:bool=not export_mode and Rules.rail(base) and index%2!=0
        if ads:
            Input.action_press("aim")
            await p.frames(28)
            if hands._zoom<.99999:
                print("WAIT zoom ",base," zoom=",hands._zoom," duration=",hands._gun.aim," pressed=",Input.is_action_pressed("aim")," released=",hands._need_aim_release," aim=",hands._aiming," permit=",hands.permitted)
                if not Input.is_action_pressed("aim") or hands._need_aim_release:
                    Input.action_release("aim")
                    await p.frames(3)
                    Input.action_press("aim")
                await p.frames(32)
            q.verify(hands._zoom>=.99999,"ready to aim "+base)
        q.verify(not hands.melee and hands._gun.profile==profile and session.weapons[1].ranged.profile==profile,base+" same server")
        var first:int=hands.ammo
        var maximum:=0.
        var body:=0.
        var flashes:=0
        var peak_pool:=0
        var flight:=0
        var offset:=0.
        var sample:Dictionary={}
        var prior:int=shot_seen.get(profile,0)
        var ticks:=162 if export_mode else 89
        var lead:=24 if export_mode else 5
        var auto:bool=hands._gun.mode=="auto"
        var initial:int=frame_count
        var fx=game.lane_view
        game.local.pitch=-.023 if profile=="acid" else -.055
        game.local._turn(Vector2.ZERO)
        if pairs:
            game.ui.hide()
            session.practice.rng.seed=1234
        if film:
            slate.switch(index if not short else [0,3,4,5][index],hands._gun,frame_count,game.fx)
            if short:ticks=67
            await p.frames(6)
        elif export_mode:await p.shot("hold-"+profile,8)
        for t in ticks:
            if film:slate.advance(float(t+1)/ticks)
            if t==lead or (export_mode and t==lead+68):Input.action_press("attack")
            if t==lead+(22 if auto and export_mode else 3) or (export_mode and t==lead+(87 if auto else 71)):Input.action_release("attack")
            await p.frames()
            if ads and t%16==0 and hands._zoom<.999:
                print("AIM lost ",base," at ",t," zoom=",hands._zoom," pressed=",Input.is_action_pressed("aim")," needRelease=",hands._need_aim_release," permit=",hands.permitted," reload=",hands.reloading," aim=",hands._aiming)
            if ads and hands.weapon.has_meta("iron"):
                var rail:Node3D=hands.weapon
                var cam:Camera3D=hands._camera
                var center:=cam.get_viewport().get_visible_rect().size*.5
                for mark in ["window","front_point"]:
                    var pt:=cam.unproject_position(rail.to_global(rail.get_meta(mark)))
                    offset=maxf(offset,center.distance_to(pt))
            var recoil=hands._recoil
            maximum=maxf(maximum,recoil.offset.length())
            body=maxf(body,Vector3(recoil.travel,recoil.cant,recoil.lift).length())
            peak_pool=maxi(peak_pool,fx._pool.size())
            flight=maxi(flight,fx._shots.size())
            if hands._flash.visible:flashes+=1
            if profile=="acid" and fx._shots:
                for projectile:Dictionary in fx._shots.values():
                    if projectile.profile=="acid":q.verify(projectile.color==fx.LIME,"acid trail")
            if film or (q.mode=="weapshots" and t-lead in [1,3,7,11,18,30,39,49,56]):
                await RenderingServer.frame_post_draw
                var img:=get_viewport().get_texture().get_image()
                if film:
                    slate.scan(game.fx,frame_count)
                    var err:=img.save_jpg(video_dir.path_join("%05d.jpg"%frame_count),.966)
                    q.verify(err==OK,"record frame")
                    frame_count+=1
                else:img.save_png(q.folder.path_join("%s-%02d.png"%[profile,t-lead]))
        if pairs:game.ui.show()
        Input.action_release("attack")
        Input.action_release("aim")
        await p.frames(34)
        var measured:Dictionary=session.practice.measurements.get(1,{})
        var hits:int=measured.get("contacts",0)
        var fired:int=shot_seen.get(profile,0)-prior
        var actual:int=first-hands.ammo
        var gun=session.weapons[1]
        print("LIVE ",base," ",profile," shots=",fired," hits=",hits," hip/ads=",int(ads)," kick=",snapped(maximum,.001)," drift=",snapped(offset,.001)," pool=",peak_pool," flashes=",flashes," flight=",flight," frames=",frame_count-initial)
        q.verify(actual==fired and fired>0 and hands.ammo==gun.ammo,"consumption "+base)
        q.verify(hits>0 and maximum>0 and body>0,base+" hit+motion")
        q.verify(peak_pool<=fx.limit and fx._shots.is_empty(),"fx budget "+base)
        q.verify(flight>0 if profile in ["plasma","acid","bolt"] else flight==0,base+" projectiles")
        q.verify(offset<.18,"ADS drift "+str(offset))
        q.verify(flashes==0 if profile in ["stun","acid","bolt"] else flashes>0,"flash "+base)
        if not seen.has(profile):seen.append(profile)
        peak_angles[base]=maximum
        index+=1
        if index==names.size():break
        session.request("range_return",{"melee":false})
        for i in 180:
            await p.frames()
            if game.modal and "worktop" in game.modal:break
        await p.frames(18)
        if not game.modal or not "worktop" in game.modal:return
        w=game.modal.worktop
    q.verify(seen.size()==(1 if pairs else (4 if short else 7)),"all profiles fired")
    if film:slate.finish(frame_count)
    print("SHOTS finished ",index," / ",seen," frames=",frame_count)
    completed=true
# Exercise retries and negative acknowledgements on the actual page, with only
# its delivery signal redirected. The regular flow suite uses the real session.
func ui_test():
    var w=await open_table()
    if not w:return
    var g:Dictionary=session.me.duplicate(true)
    var live:Dictionary=g.duplicate(true)
    var sent:Array=[]
    for link in w.request.get_connections():w.request.disconnect(link.callable)
    w.request.connect(func(kind,data):sent.append([kind,data.duplicate(true)]))
    q.verify(w.draft.has_all(Rules.REQUIRED) and w.stage=="edit","fresh state")
    q.verify("Возврат" in w._card_stats("grip",w.draft.grip),"tooltips show recovery")
    w.intent("practice")
    w._preset(3)
    await p.frames(6)
    q.verify(w.practice and not w._rail_ok() and w._cards_for("sight").is_empty(),"diesel no railway")
    var held:String=w.profile["grips"]
    w.profile.erase("grips")
    w._display()
    w.intent("main")
    q.verify(w.stage=="edit" and w.main_button.disabled and w._invalid()!="","practice grip missing")
    w.profile["grips"]=held
    w._display()
    w.intent("main")
    for step in w.plan.duplicate():w._advance(step)
    await p.frames(3)
    q.verify(w.stage=="paint" and sent.is_empty(),"practice no automatic commit")
    w._review()
    w.intent("main")
    w.intent("inventory")
    await p.frames(7)
    q.verify(not w.practice and w.stage=="edit" and sent.is_empty(),"back to real kit")
    w.intent("main")
    w.intent("leave")
    q.verify(w.stage=="edit" and sent.is_empty() and not w.equipped,"unfinished work cancel")
    w.intent("main")
    for step in w.plan.duplicate():w._advance(step)
    await p.frames(3)
    q.verify(w.stage=="waiting" and w.main_button.disabled and sent.size()==1,"pending")
    w.intent("leave")
    w.intent("main")
    w.intent("secondary")
    q.verify(game.modal and w.stage=="waiting" and sent.size()==1,"pending blocks duplicate and exit")
    w.feedback("save_error")
    await p.shot("10-retry",5)
    q.verify(w.stage=="review" and not w.main_button.disabled and not w.pending and not w.equipped,"failed save retryable")
    q.verify(w.number==w.plan.size() and w.number>0,"welds retained")
    w.intent("main")
    q.verify(sent.size()==2 and sent[0]==sent[1],"retry same payload")
    w.wait_since=Time.get_ticks_msec()-20000
    await p.frames(5)
    q.verify(w.stage=="review" and not w.main_button.disabled,"timeout retryable")
    w.intent("main")
    if sent.size()!=3:return
    q.verify(sent[2]==sent[0],"timeout retry same payload")
    q.verify(Work.change(g,sent[2][0],sent[2][1],[])=="","retry accepted")
    g.revision+=1
    w.sync(g,{})
    await p.frames(3)
    q.verify(w.stage=="success" and w.equipped==w.draft and not w.pending,"complete after retry")
    w.intent("secondary")
    await p.frames(3)
    q.verify(w.stage=="paint" and sent.size()==3,"paint separately")
    w._review()
    q.verify(w.stage=="edit" and sent.size()==3,"abandon empty paint")
    w.select("magazine")
    w.choose("")
    w.intent("main")
    q.verify(sent.size()==4 and w.stage=="waiting" and w.plan.is_empty(),"simple change auto applied")
    if sent.size()<4:return
    q.verify(Work.change(g,sent[-1][0],sent[-1][1],[])=="","mag removed")
    g.revision+=1
    w.sync(g,{})
    await p.frames(3)
    q.verify(w.stage=="success" and Gear.stats(g).capacity==1,"removal result one")
    w._abandon()
    w._swap({},"","",true)
    w.intent("main")
    q.verify(w.stage=="review" and sent.size()==4,"disassembly confirmation")
    w.intent("secondary")
    q.verify(w.stage=="edit" and sent.size()==4,"disassembly cancel")
    w.intent("main")
    w.intent("main")
    q.verify(sent.size()==5 and w.stage=="waiting" and sent[-1][1].kit.is_empty(),"disassembly accepted")
    if sent.size()<5:return
    q.verify(Work.change(g,sent[-1][0],sent[-1][1],[])=="","disassembled by game")
    g.revision+=1
    w.sync(g,{})
    await p.frames(4)
    q.verify(w.stage=="success" and not w.equipped and not Gear.stats(g).ready,"empty after disassembly")
    q.verify(session.me.inventory==live.inventory and session.me.equipment==live.equipment,"no real effects of retry simulation")
    print("UI RETRY, delayed reply, no duplicate, cancel, practice, no magazine and disassembly, sends=",sent.size())
    completed=true


var battle_records:={}
var wave_frames:=0
func wave_event(event:String,data:Dictionary):
    if event!="battle_hit" or data.kind!="shot":return
    if data.phase=="release":
        battle_records.shots+=1
        q.verify(hands._gun.profile==data.profile and data.get("weapon_motion") is Vector3,"in-mission profile")
        if not hands._gun.has_magazine:q.verify(hands.ammo==0,"chamber empty on shot")
    battle_records.damage+=data.damage
    battle_records.kills+=data.kills.size()
    if data.phase=="bleed":battle_records.doses+=1

func expedition_test():
    var player:Dictionary=session.account(1)
    var base:String=q.tag.get_slice("-",0)
    if base not in Rules.BASES:return
    var chamber:bool="solo" in q.tag
    q.fill(player,0 if base=="m4_acid" else 1)
    session.sync_all()
    await p.frames(12)
    var w=await open_table()
    if not w:return
    var desired:Dictionary=q.kit(base,"straight_barrel","" if chamber else "box_mag","grip_pad","brace")
    session.request("assemble",{"melee":false,"revision":session.me.revision,"name":Gear.label(base),"kit":desired})
    await p.frames(14)
    if not qvalid(desired):return
    w.intent("leave")
    await p.frames(15)
    q.verify(not game.modal and hands._gun.get("ready") and not hands.melee,"entered with ranged weapon")
    var near:Vector3=session.stations.terminal+Vector3(0.,0.,.866)
    near.y=.06
    game.local.global_position=near
    session.poses[1].pos=near
    await p.frames(10)
    session.request("prepare",{"serial":session.field.serial,"level":1,"location":"city","engineer":false,"district":"crossroads","secret":false})
    await p.frames(44)
    if session.field.phase!="prep" or not session.in_city:
        print("NO CROSSROADS ",session.field.phase," ",session.field.get("district")," ",game.modal)
        return
    battle_records={"damage":0.0,"shots":0,"kills":0,"doses":0}
    session.packet.connect(wave_event)
    session.request("battle_ready",{"serial":session.field.serial})
    for i in 550:
        await p.frames()
        if session.field.phase=="active":break
    if session.field.phase!="active":return
    q.verify(qvalid(desired) and hands.capacity==session.weapons[1].ranged.capacity,"preserved mission loadout")
    if chamber:q.verify(hands.capacity==1 and hands.ammo==1,"one-round entry")
    var pawn=game.local
    game._focus(true)
    var fired:=-100
    var saved:=false
    print("CROSSROADS ",session.field.phase," ",game.battle.city.district," ",base," ",hands._gun.profile," ",hands.capacity)
    for f in 1100:
        await p.frames()
        wave_frames=f
        if session.field.phase!="active":break
        var here:Vector3=hands._camera.global_position
        var best:=13.0
        var guide:=Vector3.ZERO
        var crowd=game.battle.horde
        var alive:Dictionary=crowd.positions()
        for id in alive:
            var delta:Vector3=alive[id]+Vector3.UP*crowd.aim_height(id)-here
            if delta.length()<best:
                best=delta.length()
                guide=delta
        if f%240==0:print("WAVE ",f," ",alive.size()," ",snapped(best,.1)," ",hands.permitted," ",battle_records)
        if guide.length()>.05 and hands.ammo>0 and hands.reloading<=0. and hands._cooldown<=0. and f-fired>4:
            if hands._gun.speed>0:
                var t:=best/float(hands._gun.speed)
                guide.y+=.5*hands._gun.gravity*t*t
            pawn.rotation.y=atan2(-guide.x,-guide.z)
            pawn.pitch=asin(guide.normalized().y)
            pawn.eye.rotation.x=pawn.pitch
            if f>60 and best<=8.4 and (battle_records.doses>=2 or base!="m4_acid" or f-fired>54):
                Input.action_press("attack")
                fired=f
        if f-fired==2:Input.action_release("attack")
        if f-fired==4 and not saved and battle_records.shots>0:
            saved=true
            await p.shot("Crossroads-"+base,1)
        if battle_records.shots>1 and battle_records.damage>0.0 and f-fired>2 and (base!="m4_acid" or battle_records.doses>0):
            Input.action_release("attack")
            await p.frames(140)
            break
    Input.action_release("attack")
    print("WAVE result ",base," frames ",wave_frames," ",battle_records," local ammo=",hands.ammo," host=",session.weapons[1].ammo)
    q.verify(battle_records.shots>=2 and battle_records.damage>0.0,"combat effects")
    q.verify(hands.ammo==session.weapons[1].ammo and hands.ammo<=hands.capacity,"local/host synchronization")
    if base=="m4_acid":q.verify(battle_records.doses>0,"acid tick in city")
    if session.in_city:session.trip.finish(false)
    await p.frames(70)
    if game.modal:game.close_modal()
    await p.frames(10)
    q.verify(not session.in_city and qvalid(desired),"mission return")
    print("BASE ",session.field.phase," equipped ",Gear.models(session.me)," active ",hands._gun.profile)
    completed=true

func qvalid(desired:Dictionary)->bool:
    return Work.kit(session.me,false)==desired and Work.kit(session.account(1),false)==desired and hands._gun.profile==Gear.stats(session.me).profile
