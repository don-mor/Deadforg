extends Node
const Stage = preload("res://WorkshopMod/Stage.gd")
const UI = preload("res://WorkshopMod/UI.gd")
const Sym = preload("res://WorkshopMod/Symbol.gd")
const Bench = preload("res://ui/bench.gd")
const Arms = preload("res://actors/arms/models.gd")
const Parts = preload("res://WorkshopMod/Parts.gd")
const Gear = preload("res://items/gear.gd")
const Work = preload("res://session/workshop.gd")
const Kit3D = preload("res://DeadforgeKit/Build.gd")
const Paint = preload("res://DeadforgeKit/Finishes.gd")

var film
func _ready() -> void:
    if OS.get_cmdline_user_args()[0]=="mainmenu":
        var app=load("res://app/AppRoot.tscn").instantiate()
        app.test_context="combined-menu-0916"
        add_child(app)
        await frames(50)
        var version=ProjectSettings.get_setting("application/config/version")
        var protocol=app.session.link.compatibility()
        print("ENTRY ",version," ",protocol," ready ",app.menu.visible)
        if version!="0.9.16+mir.1" or not app.menu.visible or not protocol.contains("/0.9.16+mir.1/"):
            get_tree().quit(90)
            return
        await shot("menu-"+OS.get_cmdline_user_args()[-1],5)
        get_tree().quit(0)
        return
    if OS.get_cmdline_user_args()[0]=="saveload":
        var review=load("res://qa/ProfileCheck.gd").new()
        add_child(review)
        var result:int=await review.run(self)
        await frames(4)
        get_tree().quit(result)
        return
    if OS.get_cmdline_user_args()[0] in ["cityhost","cityguest"]:
        var link_test=load("res://qa/CityPeers.gd").new()
        add_child(link_test)
        var result:int=await link_test.run(self)
        await frames(4)
        get_tree().quit(result)
        return
    if OS.get_cmdline_user_args()[0] in ["bakecity","bakeoverview"]:
        get_tree().quit(load("res://qa/BakeCity.gd").new().run())
        return
    if OS.get_cmdline_user_args()[0] in ["cityview","citycheck","cityart","citywalk","citytour","cityrephoto"]:
        var street=load("res://qa/CityQA.gd").new()
        add_child(street)
        var status:int=await street.run(self,OS.get_cmdline_user_args()[0])
        await frames(3)
        get_tree().quit(status)
        return
    if OS.get_cmdline_user_args()[0] in ["ironcheck","ironart"]:
        var audit=load("res://qa/IronAudit.gd").new()
        add_child(audit)
        if OS.get_cmdline_user_args().has("ironcheck"):
            get_tree().quit(await audit.check())
            return
        await audit.gallery(self)
        get_tree().quit()
        return
    if OS.get_cmdline_user_args()[0] in ["ironlive","ironrestore","ironmovie","cityplay","citytest","citymovie","phototest","photofilm"]:
        await full_game(OS.get_cmdline_user_args()[0]=="ironrestore")
        return
    if OS.get_cmdline_user_args().has("bakeiron"):
        get_tree().quit(load("res://qa/BakeIrons.gd").new().run())
        return
    if OS.get_cmdline_user_args().has("heatlive"):
        await full_game(false)
        return
    if OS.get_cmdline_user_args().has("thermal") or OS.get_cmdline_user_args().has("heatcheck"):
        var thermal=load("res://qa/HeatQA.gd").new()
        add_child(thermal)
        if OS.get_cmdline_user_args().has("heatcheck"):
            get_tree().quit(await thermal.check())
            return
        await thermal.display()
        await shot("heat-compare",18)
        get_tree().quit()
        return
    if OS.get_cmdline_user_args().has("bakeheat"):
        var baker=load("res://qa/HeatBake.gd").new()
        get_tree().quit(baker.run())
        return
    if OS.get_cmdline_user_args().has("samples"):
        await sample_views()
        return
    if OS.get_cmdline_user_args().has("isolated"):
        await isolated_prints()
        return
    if OS.get_cmdline_user_args().has("legacy"):
        await old_kit_test()
        return
    if OS.get_cmdline_user_args().has("keys"):
        await keyboard_test()
        return
    if OS.get_cmdline_user_args().has("prints"):
        await verify_prints()
        return
    if OS.get_cmdline_user_args().has("paint"):
        var p=bring(true).worktop
        await frames(10)
        p.intent("practice")
        await frames(22)
        p.frozen={"kit":{},"paint":{},"practice":true}
        p.number=p.plan.size()
        p._paint()
        await shot("paint-design",32)
        var result=await paint_job(p,"C05","*","tiger")
        print("PAINTED ",result," ",p.frozen)
        if result:
            result=await paint_job(p,"C00","stock","red")
            print("COAT-2 ",result," ",p.frozen)
            p._review()
            await shot("paint-review",40)
        get_tree().quit()
        return
    if OS.get_cmdline_user_args().has("build"):
        var demo=bring(true).worktop
        await frames(15)
        demo.intent("practice")
        await shot("v2-table",21)
        await tap_button(demo.main_button)
        for step in Parts.ACTIONS:
            var good=await manual(demo.station,"game")
            if not good:
                print("FAILED ",step)
                get_tree().quit()
                return
        await shot("v2-complete",24)
        print("BUILD-OK ",demo.stage)
        get_tree().quit()
        return
    if OS.get_cmdline_user_args().has("rules"):
        await rule_check()
        return
    if OS.get_cmdline_user_args().has("film"):
        film=preload("res://qa/Film.gd").new()
        add_child(film)
        await full_game(false)
        return
    if OS.get_cmdline_user_args().has("menus"):
        await menus()
        return
    if OS.get_cmdline_user_args().has("pair"):
        var pair=preload("res://qa/Compare.gd").new()
        add_child(pair)
        await pair.run()
        await shot("compare-character",15)
        pair.wide()
        await shot("compare-full",6)
        get_tree().quit()
        return
    if OS.get_cmdline_user_args().has("parts"):
        await verify_parts()
        return
    if OS.get_cmdline_user_args().has("icons"):
        var icons=preload("res://qa/Icons.gd").new()
        add_child(icons)
        icons.run()
        return
    if OS.get_cmdline_user_args().has("stage"):
        await stage_check()
        return
    if OS.get_cmdline_user_args().has("repaint") or OS.get_cmdline_user_args().has("confirm") or OS.get_cmdline_user_args().has("full") or OS.get_cmdline_user_args().has("reload") or OS.get_cmdline_user_args().has("view") or OS.get_cmdline_user_args().has("sweep"):
        await full_game(not OS.get_cmdline_user_args().has("full") and not OS.get_cmdline_user_args().has("confirm"))
        return
    if OS.get_cmdline_user_args().has("ingame"):
        await play_game()
        return
    if OS.get_cmdline_user_args().has("desk"):
        await visual()
        return
    print("QA-PROFILE ",OS.get_user_data_dir())
    var member := {"revision":1, "upgrades":{}, "permanent":{}, "rack":{}}
    Gear.ensure(member)
    print("QA-ROOT ", Arms.FACTOR)
    var gun:=Arms.build(Parts.TEST_LOOK,false,true)
    add_child(gun)
    print("QA-GUN ",gun.get_node("barrel/Geometry").mesh.get_aabb(),"  ",gun.get_node("Muzzle").position)
    var runtime:=Parts.create(Parts.TEST_LOOK)
    add_child(runtime)
    print("QA-NODES ",runtime.get_child_count())
    for id in ["rifle","stock_pad","brake","reflex","grip_pad"]:
        Gear.give(member,Gear.create(id,3,80),"market")
    var panel := Bench.new()
    add_child(panel)
    panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    panel.configure(Callable(),{})
    panel.setup("bench",member)
    print("QA-BENCH ",member.inventory.size(),"   ",panel.size)
    var obj := Kit3D.create({"receivers":"M4-REC-SLUG","stocks":"UNI-STK-02","barrels":"UNI-BRL-04"})
    print("QA-IMPORT ",obj.get_child_count()," ",Paint.apply_build(obj,{"wear":2})," meshes ", Paint.meshes(obj).size())
    add_child(obj)
    await get_tree().process_frame
    print("QA-DONE")
    get_tree().quit()


func shot(label:String,frames:=4):
    for i in range(frames):await RenderingServer.frame_post_draw
    var pic:=get_viewport().get_texture().get_image()
    pic.save_png(OS.get_executable_path().get_base_dir().path_join(label+".png"))
    print("SHOT ",label," ",pic.get_size())

func stage_check():
    TranslationServer.set_locale("ru")
    var s:=Stage.new()
    add_child(s)
    UI.stretch(s)
    s.preview(Parts.TEST_LOOK,Parts.PRACTICE,{},true)
    await shot("product",18)
    if OS.get_cmdline_user_args().has("review"):
        get_tree().quit()
        return
    for action in Parts.ACTIONS:
        s.begin(action,[])
        await shot(action,48)
        s.assist(true)
        await shot(action+"-half",28)
        s.assist(false)
    print("QA-DONE")
    get_tree().quit()


func make_member(all_parts:=false):
    var member := {"revision":1,"upgrades":{}, "permanent":{}, "rack":{}, "blueprints":{}}
    Gear.ensure(member)
    if all_parts:
        for id in ["rifle","stock_pad","brake","reflex","grip_pad","suppressor","quick_grip","drum_mag","brace","pump"]:
            Gear.give(member,Gear.create(id,3,80),"market")
    return member

func bring(all_parts:=false):
    TranslationServer.set_locale("ru")
    var panel:=Bench.new()
    add_child(panel)
    panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    panel.configure(Callable(),{})
    panel.setup("bench",make_member(all_parts))
    return panel

func visual():
    var panel=bring()
    var b=panel.worktop
    await shot("desk",24)
    print("QA-SIZES ",b.size," ",b.station.size," ",b.get_child(1).get_combined_minimum_size())
    b.intent("practice")
    await shot("practice",41)
    b.intent("main")
    await shot("first",46)
    b.station.assist(true)
    await shot("torch",38)
    print("QA-DONE")
    get_tree().quit()


func play_game():
    if not OS.get_user_data_dir().ends_with("Deadforge-WB-Test-097"):
        get_tree().quit(3)
        return
    var real=load("res://app/AppRoot.tscn").instantiate()
    real.test_context="workbench_"+OS.get_cmdline_user_args()[-1]
    add_child(real)
    await shot("game-menu",17)
    var session=real.session
    real._launch("solo","Тест сборки",1,"",0)
    for i in 320:
        if session.started and real.local:break
        await get_tree().process_frame
    print("SOLO ",session.started," ",session.mode," ",session.me.keys().size())
    if not session.started or not real.local:
        print("ENTRY ISSUE ",real.menu.error.text)
        get_tree().quit(3)
        return
    await shot("game-world",20)
    var where:Vector3=session.stations.bench+Vector3(0.0,0,1.04)
    where.y=.1
    real.local.global_position=where
    session.poses[1].pos=where
    await shot("work-area",10)
    print("SESSION bench ",session._near(1,"bench")," me ",session.me.revision, " count ",session.me.inventory.size())
    real._station("bench")
    await shot("game-bench",47)
    var page=real.modal.worktop
    print("PAGE ",page!=null," owner ",page.record.revision," kit size ",page.draft.size()," work ",page.plan)
    if page._is_same() and not page._cards_for("barrel").is_empty():
        page.select("barrel")
        for id in page._cards_for("barrel"):
            if id!=page.draft.get("barrel"):
                page.choose(id)
                break
    page.intent("main")
    await shot("game-weld",45)
    for step:String in page.plan:
        if page.stage!="work":break
        if not await manual(page.station,"starter"):
            print("STARTER FAILED ",step)
            break
    if page.stage=="paint":
        await shot("starter-paint",33)
        await tap_button(page.sec_cmd)
    print("COMPLETE ",page.stage," ",page.number)
    if page.stage=="review":page.intent("main")
    await shot("game-equipped",37)
    print("SAVED ",page.stage," pending ",page.pending," rev ",session.me.revision," equipped ",Gear.models(session.me))
    real.close_modal()
    await shot("game-held",46)
    print("CLOSE ",session.finish())
    await get_tree().process_frame
    print("QA-DONE")
    get_tree().quit()


func frames(n:=1):
    for i in range(n):await get_tree().process_frame

func mouse(p:Vector2,button:=0):
    var evt
    if not button:
        evt=InputEventMouseMotion.new()
        evt.button_mask=MOUSE_BUTTON_MASK_LEFT
    else:
        evt=InputEventMouseButton.new()
        evt.button_index=MOUSE_BUTTON_LEFT
        evt.pressed=button>0
        evt.button_mask=MOUSE_BUTTON_MASK_LEFT if button>0 else 0
    evt.position=p
    evt.global_position=p
    get_viewport().push_input(evt,true)

func tap_button(node):
    var pos:=Vector2(node.get_global_rect().get_center())
    if film:
        film.drawing=true
        await film.go(pos,18)
        film.ping()
    mouse(pos,1)
    mouse(pos,-1)
    await frames(11 if film else 4)

func manual(s,label:String):
    var count:=0
    var c=func(p):return s.get_global_transform_with_canvas()*p
    while (s.elapsed<.66 or s.mode=="") and count<100:
        count+=1
        await frames()
    print("STEP ",s.mode," from ",s.point()," ",s.size)
    var tool:=str(s.mode)
    if tool=="":return false
    if tool in ["barrel","stock"]:return await manual_seam(s,label,tool)
    var at:Vector2=s.point()
    var anchor:Vector2=c.call(at)
    if film:
        film.drawing=true
        await film.go(anchor,18)
        film.ping()
    mouse(anchor,1)
    await frames(2)
    print("GRABBED ",s.drag)
    if not s.drag:
        print("FAILED PRESS ", anchor, " hover ",get_viewport().gui_get_hovered_control())
        return false
    var limit:=77 if tool=="muzzle" else 42 if tool=="sight" else 65
    if film:
        limit=113 if tool=="muzzle" else 70 if tool=="sight" else 102
        film.drawing=false
    for i in range(limit+1):
        var t:=float(i)/limit
        match tool:
            "sight","magazine","grip":at=s.sight_point(t)
            "muzzle":at=s.spindle()+Vector2.UP.rotated(t*TAU*1.53)*s.radius()
            _:at=s.path_at(t)
        mouse(c.call(at))
        if film:film.cursor=c.call(at)
        await frames()
        if i==int(limit/2):await shot(label+"-"+tool,1)
    await frames(8)
    mouse(c.call(at),-1)
    print("PROGRESS ",s.progress," done ",s.done)
    if tool=="sight" and s.iron_index==1 and not s.done and s.progress==.5:
        return await manual(s,label+"-front")
    if not s.done:return false
    for k in range(145):
        if s.mode!=tool:return true
        await frames()
    return false

func full_game(again:bool):
    if not OS.get_user_data_dir().ends_with("Deadforge-WB-Test-097"):
        get_tree().quit(3)
        return
    var real=load("res://app/AppRoot.tscn").instantiate()
    real.test_context="all_"+OS.get_cmdline_user_args()[-1]
    add_child(real)
    await frames(12)
    var session=real.session
    real._launch("solo","Цех",1,"",0)
    for i in 200:
        if session.started and real.local:break
        await frames()
    if not session.started or not real.local:
        print("ENTRY ISSUE ",real.menu.error.text)
        get_tree().quit(3)
        return
    var wanted={"base":"rifle","stock":"brace","muzzle":"brake","sight":"reflex","barrel":"straight_barrel","magazine":"box_mag","grip":"quick_grip"}
    if not again:
        var player:Dictionary=session.account(1)
        for k in ["rifle","brace","brake","quick_grip","reflex","scope","suppressor","stock_pad","grip_pad","coin","wolf","drum_mag","straight_barrel","box_mag","revolver","cannon","lmg"]:
            Gear.give(player,Gear.create(k,{"rifle":6,"brace":6,"brake":5,"quick_grip":4,"reflex":3,"straight_barrel":6,"box_mag":5,"scope":1,"coin":2,"wolf":3}.get(k,4),78),"market")
        session.sync_all()
    await frames(18)
    var where:Vector3=session.stations.bench+Vector3(0.0,0,1.1)
    where.y=.1
    real.local.global_position=where
    session.poses[1].pos=where
    await frames(11)
    var heatlive:=OS.get_cmdline_user_args().has("heatlive")
    var ironlive:=OS.get_cmdline_user_args()[0] in ["ironlive","ironrestore","ironmovie"]
    var district:=OS.get_cmdline_user_args()[0] in ["cityplay","citytest","citymovie","phototest","photofilm"]
    if OS.get_cmdline_user_args().has("confirm") or heatlive or ironlive or district:
        real._station("bench")
        await frames(25)
        var w=real.modal.worktop
        if ironlive:
            var qa=load("res://qa/IronQA.gd").new()
            add_child(qa)
            var result:int=await qa.live(real,self,w,wanted,again)
            print("iron profile end ",session.finish()," result ",result)
            await frames(3)
            get_tree().quit(result)
            return
        if not heatlive and not district:await shot("confirm-main",5)
        w.request.connect(func(what,data):
            print("submit ",what," ",data," valid ",session.link._valid_payload(data,16384)," local ",session.link.local_id()," started ",session.started," save ",session.link.awaiting_save())
            for k in data:print(k," type ",typeof(k)," ",typeof(data[k])))
        var kit:={}
        for k in wanted:
            for uid in w.index[k]:
                if w.record.inventory[uid].model==wanted[k]:
                    kit[k]=uid
                    break
        w._swap(kit,"")
        w._start()
        w.station.end_sequence()
        w.number=w.plan.size()
        w.stage="review"
        for k in kit:w.frozen.paint[k]="C05:191c19:e6902b:f3bf5d"
        w._display()
        await frames(5)
        await tap_button(w.main_button)
        await frames(45)
        print("confirm ",w.stage," ",Gear.appearance(session.me)," ",w.feedback_msg)
        if district:
            var start=load("res://qa/CityLive.gd").new()
            add_child(start)
            var result:int=await start.run(real,self,w)
            print("Crossroads profile end ",session.finish()," result ",result)
            await frames(3)
            get_tree().quit(result)
            return
        if heatlive:
            if w.stage!="success":
                get_tree().quit(4)
                return
            w.intent("secondary")
            for attempt in 210:
                await frames()
                if real.hands.permitted and not real.modal:break
            await frames(60)
            var heat_demo=load("res://qa/HeatQA.gd").new()
            add_child(heat_demo)
            var result:int=await heat_demo.range_test(real,self)
            print("heat profile end ",session.finish())
            await frames(3)
            get_tree().quit(result)
            return
        print("qa-end ",session.finish())
        await frames(2)
        get_tree().quit()
        return
    print("PROFILE ",session.me.inventory.size()," rev ",session.me.revision," loadout ",Gear.models(session.me))
    if again:
        if Gear.models(session.me)!=wanted:
            print("ERROR SAVE")
            get_tree().quit(5)
            return
        print("PASS SAVE ",Gear.appearance(session.me).get("_finish",{})," ",real.hands._models.get("_finish",{}))
        if Gear.appearance(session.me).get("_finish",{}).size()!=7 or real.hands._models!=Gear.appearance(session.me):push_error("PAINT LOST")
        if OS.get_cmdline_user_args().has("repaint"):
            real._station("bench")
            await frames(25)
            var w=real.modal.worktop
            var previous=Gear.appearance(session.me)
            var old:int=session.me.revision
            if not w.plan.is_empty() or w.main_button.disabled:
                print("ERROR NO PAINT ENTRY")
                get_tree().quit(6)
                return
            await tap_button(w.main_button)
            var ok:=false
            if w.stage=="paint":ok=await paint_job(w,"C00","stock","solo-stock")
            if not ok:
                print("ERROR RESPRAY ",w.stage)
                get_tree().quit(8)
                return
            await tap_button(w.sec_cmd)
            if Gear.appearance(session.me)!=previous:print("ERROR PAINT LEAK")
            await tap_button(w.main_button)
            await shot("repaint-save",15)
            previous._finish.stock="C00:9d3133"
            print("REPAINT ",w.stage," saved ",Gear.appearance(session.me)==previous," in-hand ",real.hands._models==previous," revision delta ",session.me.revision-old)
            await tap_button(w.main_button)
            await tap_button(w.main_button)
            await frames(2)
            if w.stage=="paint":
                w.painter.choose_area("stock")
                w.painter.select_design("C01")
                w.painter.main()
                await frames(49)
                w.painter.secondary()
                w._abandon()
                await frames(4)
                print("ABORT-PAINT ",w.stage," same ",Gear.appearance(session.me)==previous)
            w.select("base")
            var diesel=""
            for n in w.index.base:
                if w.record.inventory[n].model=="revolver":diesel=n
            if diesel:
                w.choose(diesel)
                await shot("v2-personal-dp",20)
                print("DP-CHECK ",not w.draft.has("sight")," ",not w.plan.has("sight")," ",w.slots.sight.disabled," ",w._cards_for("sight").size())
                w.intent("step_back")
            print("STEP BACK ",w._is_same()," ",w.draft.has("sight"))
            real.close_modal()
            await frames(14)
            print("QA-DONE ",session.finish())
            await frames(2)
            get_tree().quit()
            return
        if OS.get_cmdline_user_args().has("sweep"):
            real._station("bench")
            await frames(33)
            var w=real.modal.worktop
            await tap_button(w.tools.figure)
            await shot("scaled-avatar",19)
            await tap_button(w.tools["range"])
            await frames(70)
            var h=real.hands
            print("RANGE ",h.permitted," ammo ",h.ammo)
            Input.action_press("attack")
            await frames(9)
            Input.action_release("attack")
            await frames(22)
            print("AFTER ",h.ammo)
            Input.action_press("reload")
            await frames(5)
            Input.action_release("reload")
            await shot("reload-in-play",29)
            await frames(98)
            print("RELOADED ",h.ammo," ",h.reloading)
            var num:=0
            h.set_physics_process(false)
            for base in Parts.BASES:
                var trial:Dictionary=session.me.duplicate(true)
                var t:=Gear.create(base,1,81)
                Gear.give(trial,t,"market")
                var desired:=Work.kit(trial,false)
                desired.base=t.id
                if base in ["marksman","emitter","crossbow","cannon","rifle"]:
                    for candidate in trial.inventory.values():
                        if candidate.model=="scope":desired.sight=candidate.id
                if not Parts.Rules.rail(base):desired.erase("sight")
                var ok:=Work.apply_kit(trial,desired,false)
                if ok!="":
                    print("CANT TRIAL ",base,ok)
                    continue
                h.equip(trial)
                h._draw_time=0.
                h._aiming=false
                h._pose(1.)
                await shot("sample-"+base,8)
                h._aiming=true
                h._pose(1.)
                await shot("ads-"+base,6)
                h._aiming=false
                h._pose(1.)
                num+=1
            h.equip(session.me)
            h.set_physics_process(true)
            print("SWEEP ",num," ",session.finish())
            await frames(2)
            print("QA-DONE")
            get_tree().quit()
            return
        if OS.get_cmdline_user_args().has("view"):
            real._station("bench")
            await frames(30)
            var w=real.modal.worktop
            await tap_button(w.tools.figure)
            await shot("figure",26)
            await tap_button(w.tools["range"])
            await shot("view-range",55)
            var h=real.hands
            h.set_physics_process(false)
            print("View pose ",h.weapon.position," ",h.weapon.rotation_degrees," ",h._camera.fov)
            var start:Transform3D=h.weapon.transform
            var alt=[[.17,-.235,-.296,0.,1.7,-2.5],[.165,-.234,-.27,1.,1.,-.7],[.155,-.235,-.238,.35,1.9,-1.],[.168,-.23,-.26,1.15,-1.,-2.],[.18,-.245,-.284,0.,2.8,-3.]]
            for i in alt.size():
                var a=alt[i]
                h.weapon.position=Vector3(a[0],a[1],a[2])
                h.weapon.rotation_degrees=Vector3(a[3],a[4],a[5])
                Arms.pose_arms(h.weapon)
                await shot("hip"+str(i),5)
            h.weapon.transform=start
            h.set_physics_process(true)
            await frames(6)
            Input.action_press("aim")
            await shot("zoom",47)
            Input.action_release("aim")
            await frames(12)
            print("QA-DONE ",session.finish())
            get_tree().quit()
            return
        await shot("loaded-hands",25)
        Input.action_press("aim")
        await shot("loaded-aim",32)
        Input.action_release("aim")
        await frames(19)
        for point in ["inventory","melee","cabinet","rack","bench"]:
            real._station(point)
            await shot("loaded-"+point,29)
            print("STATION ",point," ",real.modal.section)
            real.close_modal()
            await frames(6)
        real._station("bench")
        await frames(34)
        var page=real.modal.worktop
        if page.draft!=page.equipped:push_error("Draft changed after reload")
        page.select("sight")
        for id in page.index.sight:
            if page.record.inventory[id].model=="scope":
                page.choose(id)
                break
        print("ONLY SIGHT ",page.plan)
        page.intent("main")
        await frames(45)
        await shot("loaded-change",2)
        page.intent("secondary")
        real.close_modal()
        await frames(10)
        print("CANCEL LEDGER ",Gear.models(session.me)==wanted)
    else:
        if film:
            film.drawing=false
            film.on=true
            await frames(66)
        real._station("bench")
        if not film:await frames(43)
        var page=real.modal.worktop
        if film:
            var minimal:Dictionary={}
            for s in ["base","barrel","magazine","grip"]:
                for uid in page.index[s]:
                    if page.record.inventory[uid].model==wanted.get(s):
                        minimal[s]=uid
                        break
            page._swap(minimal,"")
            page.select("stock")
            film.drawing=true
            film.cursor=Vector2(410,496)
            await frames(32)
        for s in Parts.ORDER:
            if film and s not in ["stock","muzzle","sight"]:continue
            await tap_button(page.slots[s])
            var pick:Array=page._cards_for(s)
            if page._chosen(s):pick.append("")
            var i:=0
            for id in pick:
                if (not wanted.has(s) and id=="") or (id!="" and page.record.inventory[id].model==wanted.get(s)):
                    while page.page!=int(i/4.):
                        await tap_button(page.tools.next)
                    await tap_button(page.cards[i%4])
                    break
                i+=1
        if film:
            await tap_button(page.tools.figure)
            await frames(85)
            await tap_button(page.tools.figure)
        await shot("all-parts",29)
        var draft:=Gear.models(Work.project(page.record,page.draft))
        print("PROPOSAL ",draft, "PLAN ",page.plan)
        if draft!=wanted or page.plan!=Parts.ACTIONS:
            print("INVALID PLAN")
            get_tree().quit(4)
            return
        await tap_button(page.main_button)
        for s in Parts.ACTIONS:
            var ok:bool=await manual(page.station,"op")
            if not ok or not session.me.equipment.is_empty():
                print("ERROR INPUT ",s)
                await shot("problem")
                get_tree().quit(6)
                return
        await shot("all-paint",30)
        if page.stage!="paint":
            push_error("Unexpected phase "+page.stage)
            get_tree().quit(9)
            return
        var first_paint=await paint_job(page,"C05","*","full-tiger")
        var second_paint=false
        if first_paint:second_paint=await paint_job(page,"C00","stock","full-stock")
        if not second_paint or not session.me.equipment.is_empty():
            print("ERROR PAINT ",first_paint," ",second_paint," ",page.stage)
            get_tree().quit(9)
            return
        await tap_button(page.sec_cmd)
        await shot("all-review",33)
        if film:
            film.drawing=true
            await frames(36)
        print("REVIEW ",page.stage," actual ",Gear.models(session.me))
        page.request.connect(func(what,data):print("REQUEST ",what," valid ",session.link._valid_payload(data,16384)," save ",session.link.awaiting_save()," started ",session.started))
        await tap_button(page.main_button)
        for n in 65:
            if page.stage!="waiting":break
            await frames()
        await shot("all-committed",15)
        print("COMMIT ",page.stage," actual ",Gear.models(session.me)," revision ",session.me.revision)
        print("KIT-FINISH ",Gear.appearance(session.me).get("_finish",{}),"  HAND ",real.hands._models.get("_finish",{}))
        if Gear.models(session.me)!=wanted or page.stage!="success" or Gear.appearance(session.me).get("_finish",{}).size()!=7:
            get_tree().quit(7)
            return
        if film:await frames(44)
        await tap_button(page.sec_cmd)
        if film:film.drawing=false
        await shot("all-range",105 if film else 81)
        Input.action_press("aim")
        await shot("all-aim",46)
        if film:
            await frames(28)
            Input.action_release("aim")
            await frames(69)
            film.on=false
            print("FILM ",film.step)
        print("AIM ",real.hands._aiming," ",real.hands._zoom," ",real.hands.weapon.position)
        real.hands.set_physics_process(false)
        real.hands._aiming=true
        real.hands._pose(1.0)
        await shot("all-ads",6)
        real.hands._aiming=false
        real.hands._pose(1.0)
        real.hands.set_physics_process(true)
        Input.action_release("aim")
        await frames(9)
        if real.modal:real.close_modal()
        await shot("all-held",32)
    print("QA-DONE ",session.finish())
    await frames(2)
    get_tree().quit()



func verify_parts():
    var counter:=0
    var materials:={}
    for k in Parts.Cat.MODULES:
        var obj:Node3D=Parts.Cat.SCENES[k].instantiate()
        Parts.finish_part(obj,{"color":"#424242","wear":2})
        for sub in Paint.meshes(obj):
            if not sub.mesh:continue
            for i in sub.mesh.get_surface_count():
                var a=sub.mesh.surface_get_material(i)
                var b=sub.get_active_material(i)
                var data=sub.mesh.surface_get_arrays(i)
                if data[Mesh.ARRAY_COLOR]!=null:
                    var c=data[Mesh.ARRAY_COLOR][0]
                    var role:=str(a.resource_name)
                    materials[role]=materials.get(role,0)+1
                    if materials[role]==1 or k=="UNI-GRP-12":
                        print("ATTR ",k," ",role," ",c," ",a.albedo_color," ",a.vertex_color_use_as_albedo," ",b.get_shader_parameter("use_vertices") if b is ShaderMaterial else "std")
        add_child(obj)
        var vars:=Parts.PRACTICE.duplicate()
        var slot:String=Parts.Cat.MODULES[k].slot
        vars[slot]=k
        var kit:=Parts.create(Parts.TEST_LOOK,vars)
        if not kit.has_node(slot) or kit.get_node(slot).get_meta("asset")!=k:
            print("MISSING ",k)
        if kit.get_meta("joints",{}).size()!=(6 if Parts.Rules.rail(vars.receivers) else 5):print("INCOMPLETE ",k)
        if not Parts.Enamel.surfaces(obj):print("NO COAT ",k)
        add_child(kit)
        await RenderingServer.frame_post_draw
        kit.queue_free()
        obj.queue_free()
        counter+=1
        if counter%10==0:await frames()
    print("QA-ASSETS ",counter," ",materials)
    var total:=0
    for model in Gear.DATA.models:
        var s:String=Gear.DATA.models[model].get("slot","")
        if not Parts.SLOT.has(s):continue
        for rarity in range(8):
            var key=Parts.code(model,rarity)
            if not Parts.Cat.MODULES.has(key): print("UNMAPPED ",model," ",s," ",rarity)
            else:total+=1
    print("QA-MAPPED ",total)
    var made:=0
    for receiver in Parts.Cat.MODULES:
        if Parts.Cat.MODULES[receiver].slot!="receivers":continue
        for i in 2:
            var profile:=Parts.PRACTICE.duplicate()
            profile.receivers=receiver
            if i==1:profile.sights="UNI-SGT-B15"
            var kit:=Parts.create(Parts.TEST_LOOK,profile)
            if kit.has_node("sights")!=Parts.Rules.rail(receiver):print("SIGHT ERROR ",receiver," ",profile.sights)
            add_child(kit)
            await RenderingServer.frame_post_draw
            kit.queue_free()
            made+=1
            if made%7==0:await frames()
    print("QA-ALL-BODIES ",made)
    await frames(2)
    print("QA-DONE")
    get_tree().quit()



func keypress(key:Key,down:bool):
    var ev:=InputEventKey.new()
    ev.keycode=key
    ev.physical_keycode=key
    ev.pressed=down
    get_viewport().push_input(ev,true)

func menus():
    if not OS.get_user_data_dir().ends_with("Deadforge-WB-Test-097"):
        get_tree().quit(8)
        return
    var real=load("res://app/AppRoot.tscn").instantiate()
    real.test_context="menus_"+OS.get_cmdline_user_args()[-1]
    add_child(real)
    await frames(15)
    var session=real.session
    real._launch("solo","Проверка",1,"",0)
    for i in 230:
        if session.started and real.local:break
        await frames()
    if not session.started or not real.local:
        print("FAILED ENTRY")
        get_tree().quit(2)
        return
    await frames(16)
    var where:Vector3=session.stations.bench+Vector3(0.0,0,1.05)
    where.y=.1
    real.local.global_position=where
    session.poses[1].pos=where
    await frames(11)
    real._station("bench")
    await frames(27)
    var w=real.modal.worktop
    print("FRESH ",w.plan," ",w.record.revision)
    var inventory:Dictionary=session.me.inventory.duplicate(true)
    var kit:Dictionary=w.draft.duplicate()
    await tap_button(w.tools.details)
    await shot("bench-stats",6)
    keypress(KEY_ESCAPE,true)
    keypress(KEY_ESCAPE,false)
    await frames(5)
    print("ESC MODAL ",is_instance_valid(w) and not w.modal)
    if not is_instance_valid(w):
        real._station("bench")
        await frames(19)
        w=real.modal.worktop
    await tap_button(w.tools.book)
    w.edit_field.text="Гроза"
    await shot("bench-save",5)
    w._save_plan()
    await frames(32)
    print("TEMPLATE ",Work.templates(session.me,false).has("Гроза")," rev ",session.me.revision," draft ",kit==w.draft," send ",w.pending)
    w.intent("book")
    await shot("bench-templates",5)
    w.close_sheet()
    await tap_button(w.tools.suggest)
    await shot("bench-goal",4)
    w.close_sheet()
    w._auto(w.Opt.GUN[0])
    await frames(11)
    print("PROPOSE ",w.draft.size()," prev ",session.me.equipment.is_empty())
    w._swap({},"")
    await frames(11)
    print("CLEAR ",w.main_button.disabled," ",w.plan)
    w._swap(kit,"Гроза")
    await tap_button(w.slots.grip)
    await shot("starter-grip",25)
    await tap_button(w.tabs.practice)
    await shot("starter-practice",25)
    for label in [2,3,1]:
        w._preset(label)
        await frames(10)
        print("PRESET ",label," plan ",w.plan)
        if label==3:
            await tap_button(w.tools.figure)
            await shot("diesel-pose",11)
        if label==1:
            await tap_button(w.tools.figure)
    await tap_button(w.tools.finish)
    await shot("practice-paint",4)
    w._choose_paint("C03")
    w._set_wear(4)
    await shot("practice-4",22)
    await tap_button(w.main_button)
    await frames(35)
    keypress(KEY_ESCAPE,true)
    keypress(KEY_ESCAPE,false)
    await frames(6)
    print("ESC WORK ",is_instance_valid(w) and w.stage=="edit")
    if not is_instance_valid(w):
        real._station("bench")
        await frames(20)
        w=real.modal.worktop
        w.intent("practice")
    await tap_button(w.main_button)
    for step in Parts.ACTIONS:
        if w._active()!=step:
            print("WRONG STEP ",step," ",w._active())
            get_tree().quit(5)
            return
        keypress(KEY_SPACE,true)
        for i in 270:
            if w._active()!=step:break
            await frames()
        keypress(KEY_SPACE,false)
        await frames(6)
        print("ASSIST ",step," stage ",w.stage," number ",w.number," next progress ",w.station.progress)
    await shot("practice-end",19)
    await tap_button(w.main_button)
    print("PRACTICE END ",w.stage," ",session.me.inventory==inventory," ",session.me.equipment.is_empty())
    await tap_button(w.tabs.inventory)
    print("RETURN ",w.draft==kit," ",w.title," ",w.plan)
    await tap_button(w.main_button)
    await frames(41)
    keypress(KEY_SPACE,true)
    await frames(145)
    keypress(KEY_SPACE,false)
    await frames(12)
    print("FINAL ",w.stage," ",session.me.equipment.is_empty())
    await tap_button(w.main_button)
    await frames(20)
    print("SAVED LOADOUT ",w.stage," ",Work.kit(session.me,false)==kit," ",Work.build_name(session.me,false))
    real.close_modal()
    await frames(30)
    await shot("first-person",3)
    print("QA-DONE ",session.finish())
    await frames(3)
    get_tree().quit()


func rule_check():
    var panel=bring(true)
    var w=panel.worktop
    var ok:=true
    var member:Dictionary=w.record.duplicate(true)
    var paint:={"base":"C01:39462e:172421:8d8853","sight":"C00:7700cc"}
    var desired:Dictionary=w.draft.duplicate()
    for key in ["cannon","lmg","revolver"]:
        var part:=Gear.create(key,4,70)
        Gear.give(member,part,"market")
        desired.base=part.id
        var rejected:=Work.change(member,"assemble",{"melee":false,"kit":desired},[])
        if not rejected:ok=false
        var dry:=desired.duplicate()
        dry.erase("sight")
        if Work.change(member,"assemble",{"melee":false,"kit":dry},[]):ok=false
        if not Gear.command(member,"equip",{"id":desired.sight}):ok=false
    desired=w.draft.duplicate()
    for bad in ["C13:39462e:172421:8d8853","C00:qqqqqq",{"wear":0},"C10:xx","C01:111111"]:
        var rejected:=Work.change(member,"assemble",{"melee":false,"kit":desired,"paint":{"base":bad}},[])
        if not rejected:ok=false
    if Work.change(member,"assemble",{"melee":false,"kit":desired,"paint":paint},[]):ok=false
    member.revision+=1
    var look:=Gear.appearance(member)
    print("RULE-LOOK ",look,"  gear=",member.inventory[desired.base].get("df_enamel"))
    if look.get("_finish")!=paint:ok=false
    w.intent("practice")
    for id in Parts.Cat.MODULES:
        if Parts.Cat.MODULES[id].slot!="receivers":continue
        print("CASE ",id)
        w.profile.receivers=id
        w.profile.sights="UNI-SGT-A06"
        w._display()
        var allow:bool=not id.begins_with("DP-")
        if w.station.item.has_node("sights")!=allow or w.plan.has("sight")!=allow or w.slots.sight.disabled==allow or w._cards_for("sight").is_empty()==allow:ok=false
        if not allow and id=="DP-REC-ACID":await shot("v2-diesel",25)
        await frames(1)
    w._preset(1)
    for i in 8:
        print("GRADE ",i)
        w._set_grade(i)
        await frames(3)
        var piece=w.station.item.get_node("receivers")
        if piece.get_meta("wear")!=7-i:ok=false
    w._finish_dialog()
    await shot("v2-grades",3)
    w.close_sheet()
    await shot("v2-practice",28)
    w.style["paint"]={w.profile.receivers:paint.base}
    w._display()
    await shot("v2-painted",22)
    print("RULE-CHECK ",ok)
    get_tree().quit()

func manual_seam(s,label:String,tool:String):
    var c=func(p):return s.get_global_transform_with_canvas()*p
    var t=s.torch
    for side in 2:
        var timeout:=0
        while not t.active() and timeout<120:
            await frames()
            timeout+=1
        if t.side!=side or timeout>=120:
            print("FLIP ERROR ",t.side," active ",t.active()," waiting ",t.waiting)
            return false
        if not film and side==0 and tool=="barrel":
            var first:Vector2=s.point()
            mouse(c.call(first),1)
            for i in 29:
                mouse(c.call(first.lerp(first+Vector2(0,190),float(i)/28.)))
                await frames()
            mouse(c.call(first),-1)
            s.assist(true)
            await frames(8)
            s.assist(false)
            print("STRAIGHT ",t.hits," of ",t.total)
            if t.hits>1:return false
            await frames(12)
        var from:Vector2=s.point()
        var mark:=0
        var grab:=false
        var remain:=640
        while t.hits<t.total and remain>0:
            remain-=1
            if t.heat>.79 or t.overheated:
                mouse(c.call(from),-1)
                grab=false
                if not film and side==0 and mark==0:await shot(label+"-"+tool+"-heat",1)
                mark+=1
                await frames(36)
                continue
            var aim:Vector2=s.point()
            if grab and not s.drag:
                print("Resume at ",t.hits)
                mouse(c.call(from),-1)
                grab=false
            if not grab:
                if film:
                    film.drawing=true
                    await film.go(c.call(aim),10)
                    film.ping()
                    film.drawing=false
                mouse(c.call(aim),1)
                grab=true
            var previous:int=t.hits
            for i in range(1,6):
                var pos:Vector2=from.lerp(aim,i/5.)
                mouse(c.call(pos))
                if film:film.cursor=c.call(pos)
                await frames()
            from=aim
            var timeout2:=0
            while previous==t.hits and s.drag and not t.overheated and timeout2<23:
                await frames()
                timeout2+=1
            if timeout2==23:
                print("not tracking mark ",previous," pos ",s.cursor," aim ",s.point()," drag ",s.drag," heat ",t.heat)
                return false
            if t.hits==5 and side==0:await shot(label+"-"+tool,1)
        mouse(c.call(from),-1)
        print("SEAM ",tool," side ",side," hits ",t.hits," progress ",s.progress," remaining ",remain)
        await frames(9)
        if side==0:
            if not t.waiting:return false
            await shot(label+"-"+tool+"-flip",5)
            var w=s.get_parent()
            while w and not w.has_method("intent"):w=w.get_parent()
            if w:await tap_button(w.main_button)
            else:s.flip()
        else:
            await shot(label+"-"+tool+"-back",3)
            if not s.done:return false
    for k in 145:
        if s.mode!=tool:return true
        await frames()
    return false

func demo_strokes(field,s):
    var sx:float=s.size.x/field.map_size.x
    var sy:float=s.size.y/field.map_size.y
    var low:int=field.map_size.y
    var high:=0
    for y in field.map_size.y:
        for x in field.map_size.x:
            if not field.region[y*field.map_size.x+x]:continue
            low=mini(low,y)
            high=maxi(high,y)
            break
    var rows:=maxi(1,ceili((high-low+1)*sy/(field.radius*1.02)))
    var stride:=float(high-low+1)/rows
    var points:=[]
    for j in rows:
        var left:int=field.map_size.x
        var right:=0
        for y in range(floori(low+stride*j),mini(ceili(low+stride*(j+1)),field.map_size.y)):
            for x in field.map_size.x:
                if not field.region[y*field.map_size.x+x]:continue
                left=mini(left,x)
                right=maxi(right,x)
        if right<left:continue
        var ymid:float=(low+stride*(j+.5))*sy
        var start:=Vector2(maxf(4.,left*sx-22.),ymid)
        var end:=Vector2(minf(s.size.x-4.,right*sx+22.),ymid)
        if points.size()>0 and points.back().distance_squared_to(end)<points.back().distance_squared_to(start):
            points.append(end)
            points.append(start)
        else:
            points.append(start)
            points.append(end)
    return points

func paint_job(w,id:String,target:String,label:String):
    var ui=w.painter
    var s=w.station
    var coat=s.coater
    var c=func(p):return s.get_global_transform_with_canvas()*p
    if not ui.active or not ui.toggles.has(target):return false
    await tap_button(ui.toggles[target])
    await tap_button(ui.tiles[id])
    if id=="C00":await tap_button(ui.tone_buttons["9d3133"])
    if ui.design!=id:return false
    print("START-PAINT ",id," ",ui.chosen)
    await tap_button(w.main_button)
    var cap:=0
    var test_dry:=false
    var steps:=0
    while coat.state!="" and cap<1300:
        cap+=1
        if coat.state=="align":
            print("FACE ",coat.layer," ",coat.side," enabled ",coat.count," ",coat.map_size)
            if coat.layer==1 and coat.side==0 or id=="C00":await shot(label+"-align",2)
            var corner:Vector2=coat.pin+coat.delta
            if film:
                film.drawing=true
                await film.go(c.call(corner),12)
            mouse(c.call(corner),1)
            if film:film.ping()
            await frames(3)
            for t in 14:
                var point:Vector2=corner.lerp(coat.pin,float(t+1)/14.)
                mouse(c.call(point))
                if film:film.cursor=c.call(point)
                await frames()
            mouse(c.call(coat.pin),-1)
            if coat.state!="spray":
                print("ALIGN FAILED ",coat.state," ",coat.delta)
                return false
            steps+=1
            await frames(4)
            if not test_dry and not film:
                var blank:=Vector2(21.,58.)
                mouse(c.call(blank),1)
                await frames(10)
                mouse(c.call(blank),-1)
                print("EMPTY TABLE ",coat.value)
                if coat.value>0:return false
                test_dry=true
            if film:film.drawing=false
            var passes:Array=demo_strokes(coat,s) if film else []
            var aim:Vector2=passes.pop_front() if passes else coat._next_spot()
            mouse(c.call(aim))
            mouse(c.call(aim),1)
            var half:=false
            var count:=0
            while count<640 and coat.state=="spray":
                count+=1
                if not half and coat.value>.42:
                    if coat.side==0:await shot(label+"-coat-"+str(coat.layer),1)
                    half=true
                var dest:Vector2=passes[0] if passes else coat._next_spot()
                var diff:=dest-aim
                aim+=diff.limit_length(11.0 if film else 32.)
                if passes and aim.distance_to(dest)<.1:passes.pop_front()
                if not coat.action:mouse(c.call(aim),1)
                mouse(c.call(aim))
                if film:film.cursor=c.call(aim)
                await frames()
            mouse(c.call(aim),-1)
            print("COVERAGE ",coat.value," strokes ",count," ",coat.state)
            if coat.state!="lift":return false
            if coat.side==0 and coat.layer==1:await shot(label+"-lift",2)
            await tap_button(w.main_button)
        elif coat.state=="take":
            await tap_button(ui.can_buttons[coat.layer])
        else:
            await frames()
    await shot(label+"-done",32)
    return cap<1300 and steps>0 and not w.frozen.paint.is_empty()


func verify_prints():
    var p=bring(true).worktop
    await frames(10)
    p.intent("practice")
    await frames(20)
    p.frozen={"kit":{},"paint":{},"practice":true}
    p.number=p.plan.size()
    p._paint()
    await frames(7)
    var desk=p.painter
    var field=desk.field
    var passed:=0
    var spots:=0
    var total:=0
    for id in Parts.Enamel.CANS:
        var recipe:String=Parts.Enamel.formula(id,Parts.Enamel.CANS[id])
        desk.select_design(id)
        desk.main()
        var faces:=[]
        var wait:=0
        while field.state!="" and wait<640:
            wait+=1
            if field.state=="loading":
                field.ready_timer=2.
            if field.state=="align":
                faces.append(field.count)
                total+=field.count
                field._place()
                var steps:=0
                while field.state=="spray" and steps<145:
                    var aim=field._next_spot()
                    field.previous=aim
                    field.cursor=aim
                    field._stroke(.08)
                    steps+=1
                    spots+=1
                if field.state!="lift":
                    print("ERROR: cannot reach ",id," ",field.layer," ",field.side," ",field.value)
                    break
                desk.main()
            if field.state=="dry":field.dry_time=0.
            if field.state=="take":desk.main()
            await frames()
        var ok:bool=wait<640 and p.frozen.paint.size()==7 and p.frozen.paint.values().all(func(c):return c==recipe)
        if not ok:print("FAILED ",id)
        else:passed+=1
        print("PRINT ",id," ",faces," ",ok)
        if not ok:break
        await shot("proof-"+id,7)
    print("CHECKED ",passed," prints, ",total," pixels across ",spots," passes.")
    desk.choose_area("grip")
    desk.choose_area("barrel")
    desk.select_design("C00")
    desk._tint("31928b")
    desk.main()
    var wait:=0
    while field.state!="" and wait<450:
        wait+=1
        if field.state=="align":field._place()
        if field.state=="spray":
            var pt=field._next_spot()
            field.previous=pt
            field.cursor=pt
            field._stroke(.08)
        if field.state=="lift":desk.main()
        await frames()
    await shot("group-ready",25)
    var paint=p.frozen.paint
    print("GROUP-OK ",paint.get("barrel")=="C00:31928b" and paint.get("grip")=="C00:31928b" and paint.values().count("C00:31928b")==2)
    desk._undo()
    print("UNDO-OK ",not p.frozen.paint.values().has("C00:31928b") and p.frozen.paint.values().count(paint.base)==7)
    desk.choose_area("*")
    desk.select_design("C05")
    await frames(5)
    await tap_button(desk.can_buttons[1])
    await tap_button(desk.tone_buttons["31928b"])
    await tap_button(desk.can_buttons[2])
    await tap_button(desk.tone_buttons["f3e9d2"])
    await shot("custom-swatches",5)
    print("SWATCH ",desk.inks," ",desk.tile_preview.material!=null)
    await tap_button(p.main_button)
    await shot("custom-sample",48)
    desk.secondary()
    await frames(5)
    print("QA-DONE")
    get_tree().quit()



func keyboard_test():
    var p=bring(true).worktop
    await frames(10)
    p.intent("practice")
    await frames(20)
    var s=p.station
    print("READY-MARKS ",s.item.get_node("barrels/Weld0").visible," ",s.item.get_node("stocks/Weld0").visible)
    p._try_start()
    await frames(48)
    var t=s.torch
    if s.mode!="barrel":
        print("FAILED no barrel")
        get_tree().quit(2)
        return
    var err:=0
    for side in 2:
        if side:
            keypress(KEY_R,true)
            await frames(1)
            keypress(KEY_R,false)
            await frames(48)
        for i in t.total:
            if t.heat>.78 or t.overheated:await frames(40)
            var key:=KEY_LEFT if t.direction(t.hits)<0 else KEY_RIGHT
            keypress(key,true)
            var remaining:=28
            while t.hits<=i and remaining>0:
                await frames()
                remaining-=1
            keypress(key,false)
            await frames()
            if remaining<=0:
                print("FAILED keys ",t.hits," side ",side)
                err+=1
                break
        print("KEYS ",side," ",t.hits," ",s.progress)
        if err:break
    p._abandon()
    await frames(10)
    if s.item.get_node("barrels/Weld0").visible:err+=1
    print("RESET ",s.item.get_node("barrels/Weld0").visible)
    p.frozen={"kit":{},"paint":{},"practice":true}
    p.number=p.plan.size()
    p._paint()
    await frames(8)
    var d=p.painter
    var field=s.coater
    d.choose_area("base")
    d.select_design("C00")
    d.main()
    for i in 2:
        await frames(53)
        if field.state!="align":
            print("FAILED start ",field.state)
            err+=1
            break
        keypress(KEY_LEFT,true)
        keypress(KEY_UP,true)
        var left:=106
        while field.state=="align" and left>0:
            left-=1
            await frames()
        keypress(KEY_LEFT,false)
        keypress(KEY_UP,false)
        print("ALIGNED ",field.state," ",field.delta)
        if field.state!="spray":
            print("FAILED align")
            err+=1
            break
        var old:float=0
        for segment in 2:
            if field.state=="lift":break
            var limit:=270
            keypress(KEY_SPACE,true)
            while field.state=="spray" and limit>0:
                var target:Vector2=field._next_spot()
                var vec:Vector2=target-field.cursor
                var xkey:=KEY_LEFT if vec.x<0 else KEY_RIGHT
                var ykey:=KEY_UP if vec.y<0 else KEY_DOWN
                if absf(vec.x)>17.:keypress(xkey,true)
                if absf(vec.y)>17.:keypress(ykey,true)
                await frames(3)
                keypress(xkey,false)
                keypress(ykey,false)
                limit-=1
                if field.value>.28 and i==0 and segment==0:break
            keypress(KEY_SPACE,false)
            if i==0 and segment==0:
                old=field.value
                var orig:Vector2=s.size
                print("PRE-RESIZE ",old," ",orig)
                await shot("key-before",4)
                get_window().size=Vector2i(2290,876)
                await frames(58)
                print("AFTER-RESIZE ",field.value," ",s.size," ",field.state)
                await shot("key-after",4)
                if field.state!="spray" or absf(field.value-old)>.09 or s.size.is_equal_approx(orig):err+=1
            print("TEST SPRAY ",field.state," ",field.value," ",limit)
        if field.state!="lift":
            err+=1
            break
        if i==1:
            get_window().size=Vector2i(1280,720)
            await frames(58)
            print("LIFT AFTER ",field.state," ",field.value)
            if field.state!="lift":err+=1
        keypress(KEY_SPACE,true)
        keypress(KEY_SPACE,false)
        await frames(22)
    await frames(20)
    print("FINAL ",p.frozen.paint," err ",err)
    if p.frozen.paint.size()!=1:err+=1
    print("KEYBOARD-CHECK ",err==0)
    await frames(3)
    get_tree().quit()



func old_kit_test():
    var w=bring(true).worktop
    await frames(20)
    var old:Dictionary=w.record.duplicate(true)
    var kit:Dictionary=w.draft.duplicate()
    if Work.apply_kit(old,kit,false):
        print("FAILED setup")
        get_tree().quit(1)
        return
    var receiver=Gear.create("lmg",4,55)
    Gear.give(old,receiver,"market")
    var id:String=receiver.id
    var uid:String=kit.sight
    var ok:bool=not Gear.CoreGear.command(old,"equip",{"id":id}) and old.equipment.has("sight") and not Gear.appearance(old).has("sight")
    print("LEGACY SETUP ",ok)
    var cmd:={"index":1,"melee":false}
    var r:=old.duplicate(true)
    var problem=Work.NativeWork.change(r,"rack_store",cmd,[])
    print("V1 RACK ",problem," ",r.inventory[uid].location)
    var stored:=r.duplicate(true)
    var exposed=Work.exposed(r)
    var visible:bool=exposed.any(func(entry):return entry.location=="rack" and entry.uid==id and not entry.models.has("sight"))
    print("VISIBLE ",visible," READONLY ",stored==r)
    ok=ok and visible and stored==r
    problem=Work.change(r,"rack_take",cmd,[])
    var recovered:bool=not problem and r.equipment.get("base")==id and not r.equipment.has("sight") and r.inventory[uid].location=="storage" and r.rack.is_empty() and r.inventory.size()==old.inventory.size()
    print("RECOVER ",recovered," ",problem)
    ok=ok and recovered
    var put:=old.duplicate(true)
    var busy=Work.change(put,"rack_store",cmd,[Work.rack_position(1)])
    print("BLOCKED ",busy," unchanged ",put==old)
    ok=ok and busy=="bench_occupied" and put==old
    var pos=Work.change(put,"rack_store",cmd,[])
    print("STORE ",pos," ",put.inventory[uid].location)
    ok=ok and not pos and put.inventory[uid].location=="storage"
    var drop:=old.duplicate(true)
    problem=Work.throw_kit(drop,id,false,Vector3(5,6,7),Vector3.ZERO)
    if not problem:
        Work.NativeWork.Drops.move(drop,id,"packed")
        problem=Work.take_kit(drop,id)
    print("PACKED ",problem," ",drop.inventory[uid].location)
    ok=ok and not problem and not drop.has("dropped") and drop.inventory[uid].location=="storage" and drop.equipment.get("base")==id
    var prev:=old.duplicate(true)
    problem=Work.change(prev,"assemble",{"melee":false,"kit":kit},[])
    if not problem:problem=Work.change(prev,"undo_kit",{"melee":false},[])
    print("UNDO ",problem," ",prev.inventory[uid].location)
    ok=ok and not problem and not prev.equipment.has("sight") and prev.inventory[uid].location=="storage" and prev.equipment.get("base")==id
    print("LEGACY-CHECK ",ok)
    await frames(2)
    get_tree().quit()



func isolated_prints():
    var w=bring(true).worktop
    await frames(10)
    w.intent("practice")
    await frames(14)
    var desk=w.painter
    var field=desk.field
    var count:=0
    var issues:=0
    var tally:={}
    for id in Parts.Cat.MODULES:
        var slot:String=Parts.Cat.MODULES[id].slot
        if not slot in Parts.SLOT.values():
            print("ARCH ",id," ",slot)
            continue
        var singular:String=Parts.owner_slot(slot)
        w.profile=Parts.PRACTICE.duplicate()
        w.profile[slot]=id
        w.style={"grades":{id:count%8}}
        w._display()
        await frames(1)
        var part=w.station.item.get_node_or_null(slot)
        if not part or part.get_meta("wear")!=7-count%8:
            print("INCORRECT RARITY ",id)
            issues+=1
        w.frozen={"kit":{},"paint":{},"practice":true}
        w.number=w.plan.size()
        w._paint()
        await frames(2)
        if not singular in desk.options:
            print("NO OPTION ",id)
            issues+=1
            w._abandon()
            continue
        desk.choose_area(singular)
        desk.select_design("C00")
        desk.main()
        var pass_size:=[]
        var limit:=65
        while limit>0 and field.state!="":
            limit-=1
            if field.state=="loading":field.ready_timer=1.
            if field.state=="align":
                pass_size.append(field.count)
                field._place()
                if id=="UNI-GRP-11":
                    while field.state=="spray":
                        var pt=field._next_spot()
                        field.previous=pt
                        field.cursor=pt
                        field._stroke(.08)
                    print("PLATE ",pass_size)
                    await shot("wrench-"+str(field.side),3)
                field._dry()
            if field.state=="dry":field.dry_time=0.
            await frames()
        if limit<=0 or not w.frozen.paint.has(singular) or w.frozen.paint.size()!=1:
            print("CANNOT PRINT ",id," ",pass_size," ",field.state)
            issues+=1
        elif pass_size.size()!=2 or pass_size.min()<35:
            print("SMALL ",id," ",pass_size)
        else:tally[slot]=int(tally.get(slot,0))+1
        count+=1
        w._abandon()
        await frames(1)
    print("ISOLATED ",count," ",tally," problems ",issues)
    get_tree().quit()



func sample_views():
    var w=bring(true).worktop
    await frames(8)
    w.intent("practice")
    w._preset(1)
    w.style={"grades":{},"paint":{}}
    w.profile.stocks="UNI-STK-01"
    w.profile.grips="UNI-GRP-01"
    await frames(15)
    var s=w.station
    var passed:=true
    var logical=Vector2(1600,900)
    for i in 21:
        var paint_id="C%02d"%i if i<13 else "C05"
        var rank:=7 if i<13 else (i-13)
        var label=("finish-"+paint_id if i<13 else "wear-"+str(7-rank))
        for code in w.profile.values():
            w.style.grades[code]=rank
            w.style.paint[code]=Parts.Enamel.formula(paint_id,Parts.Enamel.CANS[paint_id])
        w._display()
        s.show_joints([])
        s.reset()
        s.ry=0.
        s.rx=.036
        await frames(24 if i==0 else 13)
        s.center=s.bounds.get_center()
        s.width=s._extent()
        s.view_turn=Basis.from_euler(Vector3(s.rx,0,0))
        s._wake()
        await frames(5)
        for node in s.item.get_children():
            if node.has_meta("wear") and node.get_meta("wear")!=7-rank:passed=false
        var image:Image=s.view.get_texture().get_image()
        if not image or image.is_empty():passed=false
        else:
            var bounds:Rect2i=image.get_used_rect()
            if i==0:print("VIEW ",image.get_size()," ",bounds)
            var area:=Rect2i(0,maxi(0,bounds.position.y-14),image.get_width(),mini(bounds.size.y+28,image.get_height()))
            image.get_region(area).save_png(OS.get_executable_path().get_base_dir().path_join(label+".png"))
    print("SAMPLES ",passed)
    await frames(3)
    get_tree().quit()

