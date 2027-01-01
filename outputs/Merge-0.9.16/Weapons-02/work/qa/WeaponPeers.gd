extends "res://qa/CityPeers.gd"

const Work=preload("res://session/workshop.gd")
var shots:=0
var synced:=0
var calls:=0
var notices:=[]
var observed:=0
var valid_motion:=false

func collect(event:String,data:Dictionary):
    if event=="practice_hit" and data.kind=="shot" and data.phase=="release":
        print("PEER SHOT ",data.profile," hits=",data.contacts," motion=",data.get("weapon_motion"))
        if real.actors.has(data.owner):
            var held=real.actors[data.owner].avatar.hands.get_node_or_null("Held")
            print("REMOTE display ",real.displays.get_script().resource_path," held ",held.get_meta("shot_receiver","none") if held else "none"," actions=",real.displays._actions)
        if data.profile=="stun":
            shots+=1
            if data.get("weapon_motion") is Vector3 and data.weapon_motion.x>0:valid_motion=true

func setup_level()->int:
    var peer:int=session.active.keys().filter(func(x):return x!=1)[0]
    var member:Dictionary=session.account(peer)
    var components:={}
    for part in member.inventory.values():components[part.model]=part.id
    if not components.has_all(["pistol","straight_barrel","box_mag","grip_pad"]):return 10
    for model in ["dp_stun","stock_pad"]:
        if not Gear.give(member,Gear.create(model,2,70),"market"):return 11
    var kit:={"base":components.pistol,"barrel":components.straight_barrel,"magazine":components.box_mag,"grip":components.grip_pad}
    if Work.change(member,"assemble",{"kit":kit,"name":"","melee":false,"revision":member.revision},[]):return 12
    member.revision+=1
    var before:int=member.revision
    session.weapons[peer].equip(member)
    session.packet.connect(collect)
    session.sync_all()
    await probe.frames(40)
    session._return_to_bench(peer,false)
    var empty:=false
    var reload_complete:=false
    for i in 1900:
        await probe.frames()
        if not session.active.has(peer):break
        var live:Dictionary=session.account(peer)
        var gun=session.weapons[peer]
        if gun.ranged.profile=="stun":
            if gun.ranged.capacity!=1 or gun.melee or gun.ammo>1 or Work.build_name(live,false)!="Искра":return 13
            if session.public[peer].weapons[0].profile!="stun" or Gear.models(live).get("base")!="dp_stun":return 14
            synced=live.revision-before
            if gun.ammo==0:empty=true
            if empty and gun.ammo==1:reload_complete=true
        for row in real.displays._actions.values():
            if row.has("kick") and row.kick.offset.length()>.001:observed+=1
        if shots==1 and reload_complete:break
    print("HOST upgrades=",synced," remote animation frames=",observed," emptied=",empty," reloaded=",reload_complete," event=",valid_motion)
    await probe.frames(108)
    if synced!=1 or shots!=1 or not valid_motion or not observed or not reload_complete:return 15
    return 0

func follow_level()->int:
    real.local.set_process_input(false)
    real.local.set_process_unhandled_input(false)
    session.packet.connect(collect)
    for i in 290:
        await probe.frames()
        if real.modal and "worktop" in real.modal:break
    if not real.modal or not "worktop" in real.modal:return 30
    var w=real.modal.worktop
    await probe.frames(18)
    var before:Dictionary=Work.kit(session.me,false)
    if w.draft!=before or Gear.stats(session.me).profile!="single":return 31
    var desired:=before.duplicate()
    desired.erase("magazine")
    for item in session.me.inventory.values():
        if item.model=="dp_stun":desired["base"]=item.id
        if item.model=="stock_pad":desired["stock"]=item.id
    w.request.connect(func(key,_data):
        if key=="assemble":calls+=1)
    w.select("base")
    w.choose(desired.base)
    w.select("stock")
    w.choose(desired.stock)
    w.select("magazine")
    w.choose("")
    if w.draft==desired:w._swap(w.draft,"Искра")
    print("GUEST choose before=",before.keys()," desired=",desired.keys()," approved=",w.draft==desired," draft=",w.draft.keys()," stage=",w.stage," modal=",w.modal," plan=",w.plan," pending=",w.pending," state=",w.feedback_msg," valid=",w._invalid())
    await probe.frames(4)
    w.intent("main")
    if w.stage!="work":
        print("GUEST blocked ",w.stage," ",w.feedback_msg," ",w.helper.text)
        await probe.shot("fail-guest",2)
        return 32
    # This fixture tests the network boundary, the solo suite drives the torch.
    for step in w.plan.duplicate():
        await probe.frames(6)
        w._advance(step)
    for i in 280:
        if w.stage!="waiting":break
        await probe.frames()
    print("GUEST save ",w.stage," requests=",calls," alert=",w.feedback_msg)
    if w.stage!="success" or calls!=1 or w.draft!=w.equipped or Work.kit(session.me,false)!=desired:return 33
    if real.hands._gun.profile!="stun" or real.hands.melee or real.hands.ammo!=1:return 34
    w.intent("range")
    for i in 210:
        await probe.frames()
        if not real.modal and session.practice.available(real.local.position):break
    await probe.frames(35)
    if not real.hands.permitted or real.modal:return 35
    real.local.pitch=-.055
    real.local._turn(Vector2.ZERO)
    Input.action_press("attack")
    await probe.frames(5)
    Input.action_release("attack")
    if real.hands.ammo!=0:return 36
    await probe.frames(10)
    Input.action_press("attack")
    await probe.frames(3)
    Input.action_release("attack")
    await probe.frames(102)
    print("GUEST requests=",calls," shots=",shots," ammo=",real.hands.ammo," motion=",valid_motion)
    if not valid_motion or shots!=1 or real.hands.ammo!=1 or Work.kit(session.me,false)!=desired:return 37
    return 0
