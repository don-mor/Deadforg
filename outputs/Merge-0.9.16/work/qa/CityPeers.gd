extends Node
const Gear=preload("res://items/gear.gd")
var probe
var session
var real
var host:=false
var verify_return:=false
func proof(label:String,ground)->String:
    var code:=str(ground.surface.count)+" "+str(ground._records.hex_encode().sha256_text())+" "+str(ground._history.hex_encode())+" "+str(ground.relief.heights.to_byte_array().hex_encode().sha256_text())
    print("PROOF ",label," ",code)
    return code
func run(checks)->int:
    if not OS.get_user_data_dir().ends_with("Deadforge-WB-Test-097"):return 2
    probe=checks
    var args=OS.get_cmdline_user_args()
    var port:=int(args[-1])
    host=args[0]=="cityhost"
    verify_return=args.has("return")
    real=load("res://app/AppRoot.tscn").instantiate()
    real.test_context="net_"+args[0]+str(port)
    add_child(real)
    await probe.frames(18)
    session=real.session
    if not session.testing or not session.link.loopback_only:return 3
    if not host:
        session.link.room_offered.connect(func(number,_info):
            print("Offered test room ",number)
            session.link.confirm_room(number))
    var reason=session.begin("host" if host else "join",1,"Старт" if host else "Гость",1,"127.0.0.1",port)
    print("LOCAL link ",host," ",reason," ",port)
    if reason:return 4
    # Godot flushes the Windows release log only when quitting.
    # Publish a separate marker after binding the isolated loopback socket.
    if host:
        var marker:=FileAccess.open(OS.get_executable_path().get_base_dir().path_join("cityhost-ready-%d.txt"%port),FileAccess.WRITE)
        if not marker:return 19
        marker.store_string(str(OS.get_process_id()))
        marker.close()
    for i in 1060:
        await probe.frames()
        if session.started and session.public.size()==2 and real.local:break
    print("Connection ",session.started," ",session.public.size()," ",session.player_id)
    if not session.started or session.public.size()!=2:return 5
    await probe.frames(39)
    var outcome:=0
    if host:outcome=await setup_level()
    else:outcome=await follow_level()
    print("COOP RESULT ",outcome)
    await probe.frames(8)
    print("Saved ",session.finish())
    return outcome
func setup_level()->int:
    for peer in session.active:
        var member=session.account(peer)
        var bundle={"base":"rifle","barrel":"straight_barrel","magazine":"box_mag","grip":"quick_grip","stock":"brace","sight":"reflex","muzzle":"brake"}
        for k in bundle:
            var piece=Gear.create(bundle[k],3,82)
            if not Gear.give(member,piece,"market"):return 6
            member.inventory[piece.id].location="equipped"
            member.equipment[k]=piece.id
        member.revision+=1
        session.weapons[peer].equip(member)
        if not session.weapons[peer].ranged.ready:return 7
    session.sync_all()
    await probe.frames(34)
    var near:Vector3=session.stations.terminal+Vector3(.0,.0,.866)
    near.y=.06
    real.local.global_position=near
    session.poses[1].pos=near
    await probe.frames(7)
    session.request("prepare",{"serial":session.field.serial,"level":1,"location":"city","engineer":false,"district":"crossroads","secret":false})
    await probe.frames(31)
    print("Map ",session.field.phase," ",session.field.get("district"))
    if session.field.phase!="prep":return 8
    for i in 440:
        await probe.frames()
        if session.field.team.size()==2:break
    if session.field.team.size()!=2:return 9
    var city=real.battle.city
    print("BOTH ready ",city.covers.size()," ",city.obstacles().size()," ",real.local.global_position)
    await probe.frames(46)
    real.battle.hit_cover(city.FIRST_ID-16,1000.)
    session.sync_all()
    await probe.frames(65)
    session.request("battle_ready",{"serial":session.field.serial})
    for i in 650:
        await probe.frames()
        if session.field.phase=="active" and real.battle.horde.count_alive()>0:break
    await probe.frames(108)
    print("PLAY ",session.field.phase," ",city.covers[city.FIRST_ID-16].hp," ",city.obstacles().size()," ",real.battle.horde.count_alive())
    if session.field.phase!="active":return 10
    if verify_return:
        var resting=city.remains
        if not resting or resting._high_live!=3:return 20
        var visits=0
        for i in 520:
            await probe.frames()
            if not real.battle.horde.count_alive():continue
            var uid=real.battle.horde.positions().keys().front()
            if real.battle.horde.hit(uid,1000.):
                session.trip._kill(uid,1,false)
                visits+=1
                if visits==3:break
                await probe.frames(4)
                real.battle.hit_cover(city.FIRST_ID-(visits-1),9999.)
                session.sync_all()
        await probe.frames(46)
        if resting.surface.count!=3 or resting._history.hex_encode()!="030100":return 21
        proof("local",resting)
        for i in 1020:
            if session.active.size()==1:break
            await probe.frames()
        print("Guest left ",session.active.size()," ",session.field.phase)
        if session.active.size()!=1:return 22
        for i in 1230:
            await probe.frames()
            if session.active.size()==2:break
        if session.active.size()!=2:return 23
        await probe.frames(147)
        proof("returned",resting)
    session.trip.finish(false)
    await probe.frames(111)
    return 0
func follow_level()->int:
    for i in 520:
        await probe.frames()
        if session.field.phase=="prep":break
    if session.field.phase!="prep":return 11
    var district=session.field.get("district","")
    var city=real.battle.city
    if not city or not city.district or district!="crossroads":return 12
    print("GUEST map ",district," ",city.covers.size()," ",city.obstacles().size())
    real._station("terminal")
    await probe.frames(13)
    if not real.modal or not real.modal._crossing:return 13
    var enter=real.modal.card.find_child("Deploy",true,false)
    if not enter or enter.disabled:return 14
    enter.pressed.emit()
    for i in 210:
        await probe.frames()
        if session.in_city and session.field.team.size()==2:break
    if not session.in_city:return 15
    await probe.frames(11)
    print("GUEST seat ",real.local.global_position)
    session.request("battle_ready",{"serial":session.field.serial})
    for i in 740:
        await probe.frames()
        if session.field.phase=="active" and real.battle.horde.count_alive()>0:break
    print("GUEST play ",session.field.phase," ",city.covers[city.FIRST_ID-16].hp," ",city.obstacles().size()," ",real.battle.horde.count_alive())
    if session.field.phase!="active" or city.covers[city.FIRST_ID-16].hp>0.:return 16
    if real.battle.horde.count_alive()==0:return 17
    if verify_return:
        for i in 600:
            await probe.frames()
            if city.remains.surface.count>=3:break
        await probe.frames(24)
        var old=proof("received",city.remains)
        if city.remains.surface.count!=3 or city.remains._history.hex_encode()!="030100":return 24
        var before:Dictionary=session.me.equipment.duplicate()
        var origin=session.world_id
        session.link.fail_local("server_offline")
        for i in range(250):
            await probe.frames()
            if not session.started:break
        await probe.frames(96)
        var offer=session.return_offer(1)
        print("Offer ",not offer.is_empty())
        if offer.is_empty():return 25
        var why=session.reconnect(1)
        if why:
            print("REJOIN ERROR ",why)
            return 26
        for i in 1050:
            await probe.frames()
            if session.started and session.public.size()==2 and real.local:break
        await probe.frames(37)
        print("Restored ",session.started," ",session.field.phase," ",session.field.get("district"))
        if not session.started or session.public.size()!=2 or session.world_id!=origin or session.me.equipment!=before:return 27
        city=real.battle.city
        if not city or not city.district or session.field.get("district")!="crossroads" or not city.remains:return 28
        if old!=proof("restored",city.remains):return 29
    for i in 301:
        await probe.frames()
        if session.field.phase=="garage":break
    return 0 if session.field.phase=="garage" else 18

