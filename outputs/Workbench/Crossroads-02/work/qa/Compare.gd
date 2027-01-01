extends Node
const Studio=preload("res://WorkshopMod/Studio.gd")
const Parts=preload("res://WorkshopMod/Parts.gd")
const U=preload("res://WorkshopMod/UI.gd")
const Figure=preload("res://WorkshopMod/Character.gd")
const Sym=preload("res://WorkshopMod/Symbol.gd")
var cams:=[]
var figs:=[]
func run():
    var bg:=ColorRect.new()
    add_child(bg)
    U.stretch(bg)
    bg.color=Color("#0f1419")
    var table:=U.margin(bg,28,23)
    U.stretch(table)
    var col:=U.box(table,true,16)
    var top:=U.box(col,false,15)
    Sym.make(top,"logo",U.Gold,36)
    U.label(top,"DEADFORGE",22,U.Paper,800)
    U.line(top,true)
    U.label(top,"Масштаб оружия",24,U.Paper,600,true)
    U.label(top,"АК    /    «Триада»",18,U.Muted,500)
    var row:=U.box(col,false,16,true,true)
    var sample:=Parts.TEST_LOOK.duplicate(true)
    sample.stock="stock_pad"
    sample.muzzle="brake"
    var bare:bool=OS.get_cmdline_user_args().has("simple")
    if bare:
        sample.erase("sight")
        sample.erase("muzzle")
    for idx in 2:
        var panel:=U.panel(row,U.Rail,U.Copper if idx==1 else U.Edge,0,12,true,true)
        panel.clip_contents=true
        var sub:=SubViewport.new()
        panel.add_child(sub)
        var root:=Studio.scene(sub)
        var cam:=Studio.camera(root)
        cams.append(cam)
        var value:=1.0 if idx==0 else 1.5
        var character:=Figure.create(sample,{},{},{},value)
        figs.append(character)
        root.add_child(character)
        var actor=character.get_node("Player")
        var gun=actor.hands.get_node("Held")
        print("COMPARE ",value," ",Parts.bounds(gun)," actor ",Parts.bounds(actor)," hand ",gun.get_meta("window"))
        cam.position=Vector3(.167,1.18,8.)
        cam.size=1.465
        var render:=TextureRect.new()
        U.put(panel,render,0,0,true,true)
        render.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
        render.texture=sub.get_texture()
        var frame:=U.margin(panel,23,18)
        var tit:=U.box(frame,true,2,true,true)
        U.label(tit,"БЫЛО" if idx==0 else "СЕЙЧАС",16,U.Gold if idx else U.Muted,650)
        U.label(tit,"×1,0" if idx==0 else "×1,5",36,U.Paper,730)
        U.gap(tit,1,1,true,true)
        panel.resized.connect(func():sub.size=Vector2i(panel.size*1.3))
    for i in 4:await get_tree().process_frame
func wide():
    for cam in cams:
        cam.size=2.14
        cam.position=Vector3(.136,.92,8.)

