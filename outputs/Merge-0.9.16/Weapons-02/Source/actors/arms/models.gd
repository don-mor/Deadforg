extends "res://WorkshopMod/original/actors/arms/models.gd"
const LegacyArt = preload("res://WorkshopMod/original/actors/arms/models.gd")
const ArtParts = preload("res://WorkshopMod/Parts.gd")
const HEAT_SHADER = preload("res://WorkshopMod/HotMetal.gdshader")
const ArmorData=preload("res://items/parts.tres")
const ORIENT := Basis(Vector3.FORWARD,Vector3.UP,Vector3.RIGHT)
const KIT_SCALE := 1.5
const UNIT := 0.0475
const FACTOR := UNIT*KIT_SCALE
const SHIFT := Vector3(0,0.010,-0.045)
# Local visual centres from each game's sight window.
const WINDOWS := {"A06":.5499,"A07":.5922,"A08":.5452,"A09":.5264,"A10":.6768,
    "B06":.5546,"B07":.5828,"B08":.5828,"B09":.5452,"B10":.7238}
const PARENTS := {"caps":"magazine","bracket":"sight","charm":"charm"}

static func _flatten(node:Node3D, target:Node3D, tx:Transform3D) -> void:
    if node is MeshInstance3D and node.mesh:
        var visual:=MeshInstance3D.new()
        visual.name="Geometry" if not target.has_node("Geometry") else "Trim"+str(target.get_child_count())
        visual.mesh=node.mesh
        visual.transform=tx
        for i in visual.mesh.get_surface_count():
            var mat:Material=node.get_surface_override_material(i)
            if mat: visual.set_surface_override_material(i,mat)
        target.add_child(visual)
    for sub in node.get_children():
        if sub is Node3D: _flatten(sub,target,tx*sub.transform)

static func part(model:String, rarity:int=0) -> Node3D:
    var key:=ArtParts.code(model,rarity)
    if key=="": return LegacyArt.part(model,rarity)
    var source:=ArtParts.Cat.SCENES[key].instantiate() as Node3D
    var root:=Node3D.new()
    root.name="Component"
    var family:String=ArtParts.Cat.MODULES[key].slot
    ArtParts.finish_part(source,ArtParts.coating(rarity,family))
    var axis:=ORIENT.scaled(Vector3.ONE*FACTOR*(1.675 if family=="magazines" else 1.0))
    _flatten(source,root,Transform3D(axis,-(axis*ArtParts.bounds(source).get_center())))
    source.free()
    return root

static func build(models:Dictionary, melee:bool=false, hands:bool=false) -> Node3D:
    if melee or not ArtParts.BASES.has(models.get("base","")) or (models.has("muzzle") and not models.has("barrel")):
        return LegacyArt.build(models,melee,hands)
    return compose(models,ArtParts.create(models),hands)

# Only held weapons get the effect. Each pair of layers shares one private
# material and the original part's transform, including handedness and recoil.
static func _add_heat(part:Node3D, code:String, material:ShaderMaterial)->void:
    var source:=part.get_node_or_null("Geometry") as MeshInstance3D
    var path:="res://WorkshopMod/Heat/"+code+".res"
    if not source or not ResourceLoader.exists(path):return
    var surface:=MeshInstance3D.new()
    surface.name="Heat"
    surface.hide()
    surface.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    surface.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
    surface.layers=source.layers
    surface.mesh=load(path)
    surface.material_override=material
    source.add_child(surface)

# Consumes one instance of the worktop kit. Scaling around the hand keeps the character unchanged.
static func compose(models:Dictionary,asset:Node3D,hands:bool=false,ratio:float=KIT_SCALE) -> Node3D:
    var root:=Node3D.new()
    root.name="Firearm"
    var grip:Vector3=asset.get_node("grips").position if asset.has_node("grips") else Vector3(-1,.6,0)
    var anchor:=SHIFT+ORIENT*(grip*UNIT)
    var tx:=Transform3D(ORIENT.scaled(Vector3.ONE*UNIT*ratio),anchor-ORIENT*(grip*UNIT*ratio))
    var marks:Dictionary=asset.get_meta("joints")
    var end:Vector3=marks.get("muzzle",marks.barrel)
    if asset.has_node("muzzles"):
        var tip:Node3D=asset.get_node("muzzles")
        var face:=tip.find_child("FaceCenter",true,false) as Node3D
        if face: end=(tip.transform*ArtParts.Rig.marker(tip,"FaceCenter")).origin
        else: end.x=tip.position.x+ArtParts.bounds(tip).end.x
    var window:=Vector3.ZERO
    var crown:float=(tx*ArtParts.bounds(asset.get_node("receivers"))).end.y
    if asset.has_node("sights"):
        var sight:Node3D=asset.get_node("sights")
        var code:=str(sight.get_meta("asset")).get_slice("-",2)
        if sight.has_meta("iron"):
            window=tx*Vector3(sight.get_meta("rear_point"))
            root.set_meta("iron",code)
            root.set_meta("front_point",tx*Vector3(sight.get_meta("front_point")))
        else:
            window=tx*(sight.position+Vector3.UP*float(WINDOWS.get(code,.57)))
    else:window.y=crown+.012
    root.set_meta("window",window)
    root.set_meta("crown",crown)
    var support:Vector3=tx*marks.barrel
    var children:=asset.get_children()
    var heat_material:ShaderMaterial
    children.sort_custom(func(a:Node,b:Node)->bool: return int(PARENTS.has(str(a.name)))<int(PARENTS.has(str(b.name))))
    for obj in children:
        var key:String=str(obj.name)
        var slot:String=PARENTS.get(key,ArtParts.SLOT.find_key(key))
        var part_root:=root.get_node_or_null(slot) as Node3D
        if not part_root:
            part_root=Node3D.new()
            part_root.name=slot
            root.add_child(part_root)
        _flatten(obj,part_root,tx*obj.transform)
        if hands and key in ["barrels","muzzles"]:
            if not heat_material:
                heat_material=ShaderMaterial.new()
                heat_material.shader=HEAT_SHADER
            _add_heat(part_root,obj.get_meta("asset",""),heat_material)
    asset.free()
    var marker:=Marker3D.new()
    marker.name="Muzzle"
    marker.position=tx*end+Vector3.FORWARD*0.005
    root.add_child(marker)
    var body:=root.get_node("base") as Node3D
    for label in ["Action","Trigger","Feed"]:
        if label=="Feed" and models.has("magazine"):continue
        var carrier:=MeshInstance3D.new()
        carrier.name=label
        body.add_child(carrier)
    if hands: LegacyArt._add_hands(root,models,false)
    var movement:=Cycle.new()
    movement.bind(root,models)
    if models.has("barrel"):
        var centre:=Vector3(0,support.y-.016,clampf(support.z-.042,-.325,-.228))
        movement._idle=centre-Cycle.PAD
        movement._place(Basis.IDENTITY,movement._idle,true)
    if root.has_node("magazine"):
        var box:=ArtParts.bounds(root.get_node("magazine"))
        movement.bottom=Vector3(0,box.position.y,box.get_center().z)
    root.set_meta(&"cycle",movement)
    root.set_meta(&"shot_profile",ArmorData.models[models.base].profile)
    root.set_meta(&"shot_receiver",models.base)
    if hands and not models.has("magazine"):
        root.set_meta(&"chamber",true)
        movement.bottom=Vector3(0.,support.y-.042,clampf(support.z+.073,-.164,-.098))
    return root

# All families use the same seven actions. Wielders in the world and the first
# person view use the same support contact so the wrist follows the motion.
static func firing_pose(root:Node3D,progress:float)->void:
    LegacyArt.firing_pose(root,progress)
    if not root.has_meta(&"shot_profile"):return
    var cycle:Cycle=root.get_meta(&"cycle")
    var t:=clampf(progress,0.,1.)
    var amount:=sin(PI*t)*(1.-smoothstep(.76,1.,t))
    var pull:=Vector3.ZERO
    var roll:=0.
    match root.get_meta(&"shot_profile"):
        "single":
            pull.z=.009*amount
            roll=-.042*amount
        "scatter":
            var pump:=smoothstep(.08,.38,t)*(1.-smoothstep(.43,.83,t))
            pull=Vector3(-.003,-.006,.058)*pump
            roll=-.113*pump
        "bolt":
            var draw:=smoothstep(.16,.44,t)*(1.-smoothstep(.54,.87,t))
            pull=Vector3(-.011,.010,.072)*draw
            roll=.24*draw
        "stun":
            roll=.07*sin(t*PI*4.)*amount
            pull=Vector3(.006*roll,-.004*amount,0.)
        "plasma":
            pull=Vector3(-.006,-.013,.018)*amount
            roll=-.17*amount
        "acid":
            pull=Vector3(-.003,-.014,.011)*amount
            roll=sin(t*TAU)*.15*amount
        "beam":
            pull=Vector3(0.,.002,-.004)*amount
            roll=.016*amount
    var turn:=Basis(Vector3.FORWARD,roll)
    cycle._place(turn,cycle._idle+pull+Cycle.PAD-turn*Cycle.PAD,true)

# Without a magazine there is no box to pull out. Bring the support hand to the
# receiver once and return to the exact same contact used by the idle pose.
static func reload_pose(root:Node3D,progress:float,duration:float=1.)->void:
    if not root.has_meta(&"chamber"):
        LegacyArt.reload_pose(root,progress,duration)
        return
    var cycle:Cycle=root.get_meta(&"cycle")
    var t:=clampf(progress,0.,1.)
    var lift:=smoothstep(.08,.45,t)*(1.-smoothstep(.68,.95,t))
    var scoop:=sin(PI*smoothstep(.03,.54,t))
    var feed:=smoothstep(.38,.57,t)*(1.-smoothstep(.59,.72,t))
    var turn:=Basis.from_euler(Vector3(.29,-.39,-.67)*lift)
    var path:=(cycle._idle+Cycle.PAD).lerp(cycle.bottom,lift)
    path+=Vector3(-.086,-.111,.05)*scoop+Vector3.UP*.021*feed
    cycle._place(turn,path-turn*Cycle.PAD,true)

