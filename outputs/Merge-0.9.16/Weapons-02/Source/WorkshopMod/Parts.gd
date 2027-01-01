extends RefCounted
## One source of visual choices for the in-world equipment, inventory and worktop.
const Rig = preload("res://DeadforgeKit/Build.gd")
const Finish = preload("res://DeadforgeKit/Finishes.gd")
const StockArt = preload("res://WorkshopMod/original/actors/arms/models.gd")
const Cat = Rig.Catalog
const ORDER := ["base", "barrel", "stock", "muzzle", "sight", "magazine", "grip", "charm"]
const SLOT := {"base":"receivers","barrel":"barrels","stock":"stocks","muzzle":"muzzles","sight":"sights","magazine":"magazines","grip":"grips"}
const ACTIONS := ["barrel","stock","grip","magazine","muzzle","sight"]
# Frame IDs are stable across saves. The same mapping feeds the bench and both views.
const Rules=preload("res://WorkshopMod/Rules.gd")
const Iron=preload("res://WorkshopMod/Irons.gd")
const Seam=preload("res://WorkshopMod/Seam.gd")
const Enamel=preload("res://WorkshopMod/Enamel.gd")
const BASES=Rules.BASES
const OWNERS:={"caps":"magazine","bracket":"sight","charm":"charm"}
static func owner_slot(slot:String)->String:
    return OWNERS.get(slot,SLOT.find_key(slot)) if slot in OWNERS or slot in SLOT.values() else slot

const BARRELS := {"straight_barrel":4,"scatter_barrel":5,"piercer":3,"bolt_rail":7,
    "laser_lens":12,"plasma_coil":9,"rocket_tube":10}
const RARITY := ["b5c3c9","8ccb97","58b6ec","bd94ff","f3b767","ed7763","e7c167","7ce9d0"]
const COATS := ["#657a78","#637855","#456987","#7d5673","#c08b45","#a54734","#b8a673","#4a918b"]
const DIRECT := {
    "brake":["MUZ-A09","MUZ-A02","MUZ-A01","MUZ-A15","MUZ-A12","MUZ-A06","MUZ-B01","MUZ-B03"],
    "suppressor":["MUZ-A07","MUZ-A13","MUZ-B04","MUZ-A08","MUZ-A14","MUZ-A03","MUZ-B02","MUZ-B05"],
    "stock_pad":[1,3,7,9,5,10,11,13], "brace":[2,4,6,8,14,13,10,2],
    "grip_pad":[1,3,6,8,10,12,7,9], "quick_grip":[2,4,5,7,11,14,8,12],
    "reflex":["A06","A07","B09","A09","B06","B07","A10","B10"],
    "scope":["A08","B08","A10","B10","A07","B09","A09","B07"]}
const PRACTICE := {"receivers":"AK-REC-SLUG","barrels":"UNI-BRL-04","muzzles":"MUZ-A02",
    "stocks":"UNI-STK-02","grips":"UNI-GRP-02","magazines":"AK-MAG-02","sights":"UNI-SGT-A07"}
const TEST_LOOK := {"base":"rifle","barrel":"straight_barrel","muzzle":"brake","stock":"brace",
    "magazine":"box_mag","grip":"quick_grip","sight":"reflex","_rarity":{}}

static func code(key:String, rank:int=0, family:String="M4") -> String:
    var q := clampi(rank,0,7)
    if BASES.has(key):
        return BASES[key]
    if BARRELS.has(key):
        var n:int = BARRELS[key]
        if q >= 4:
            n = [1,2,6,8,11,14,15][BARRELS.keys().find(key)]
        return "UNI-BRL-%02d" % n
    if key in ["box_mag","drum_mag","cell"]:
        return family+"-MAG-"+("03" if key=="drum_mag" else ("02" if key=="box_mag" else "01"))
    if DIRECT.has(key):
        var v:Variant = DIRECT[key][q]
        if key in ["stock_pad","brace"]:
            return "UNI-STK-%02d" % v
        if key in ["grip_pad","quick_grip"]:
            return "UNI-GRP-%02d" % v
        if key in ["scope","reflex"]:
            return "UNI-SGT-"+str(v)
        return str(v)
    return ""

static func choices(look:Dictionary) -> Dictionary:
    var result := {}
    var grades:Dictionary = look.get("_rarity",{})
    var family := code(look.get("base","pistol")).get_slice("-",0)
    for s in SLOT:
        if s=="sight" and not Rules.rail(look.get("base","")):continue
        var id := code(look.get(s,""),grades.get(s,0),family)
        if id != "": result[SLOT[s]]=id
    if not result.has("sights") and Rules.rail(result.get("receivers","")):
        result.sights=Iron.valid(result.receivers,look.get("_iron",""))
    return result

static func coating(rank:int, slot:String) -> Dictionary:
    var q:=clampi(rank,0,7)
    var coats={"receivers":"#ae532f","grips":"#353e42","barrels":"#4b5759","sights":"#b7782f","stocks":"#865138","muzzles":"#bd8030","magazines":"#384744","bracket":"#51575e"}
    return {"color":coats.get(slot,"#545a57") if q==0 else COATS[q],"wear":Rules.wear(q),"scale":Rules.PRINT_SCALE}

static func bounds(root:Node3D, tr:=Transform3D.IDENTITY) -> AABB:
    var a:=AABB()
    if root is MeshInstance3D and root.mesh:
        a=tr*root.get_aabb()
    for c in root.get_children():
        if c is Node3D and c.visible:
            var b:=bounds(c,tr*c.transform)
            if b.size!=Vector3.ZERO:
                a=a.merge(b) if a.size!=Vector3.ZERO else b
    return a

# The original spanner grip only exposes its enamel on a nearly invisible top lip.
# Reuse the two existing upper side faces, preserving UVs, the polished bevel and
# all wood, bolts and lower spanner faces. The shared imported asset stays intact.
static var colour_plate:ArrayMesh
static func _grip_plate(part:Node3D):
    for inst:MeshInstance3D in Finish.meshes(part):
        var src:=inst.mesh as ArrayMesh
        if not src or src==colour_plate:continue
        var metal:=-1
        var enamel:Material
        for i in src.get_surface_count():
            var mat:=src.surface_get_material(i)
            if not mat:continue
            match mat.resource_name.get_slice(".",0):
                "DF_Metal":metal=i
                "DF_Paint":enamel=mat
        if not enamel or metal<0:continue
        if colour_plate:
            inst.mesh=colour_plate
            continue
        var arr:=src.surface_get_arrays(metal)
        var points:PackedVector3Array=arr[Mesh.ARRAY_VERTEX]
        var tris:PackedInt32Array=arr[Mesh.ARRAY_INDEX]
        var plate:=PackedInt32Array()
        var frame:=PackedInt32Array()
        for start in range(0,tris.size(),3):
            var cap:=true
            for n in 3:
                var v:=points[tris[start+n]]
                if v.y<-.72 or absf(absf(v.z)-.211)>.002:cap=false
            if cap:plate.append_array(tris.slice(start,start+3))
            else:frame.append_array(tris.slice(start,start+3))
        if not plate or not frame:continue
        colour_plate=ArrayMesh.new()
        for idx in src.get_surface_count():
            var data:=src.surface_get_arrays(idx)
            if idx==metal:data[Mesh.ARRAY_INDEX]=frame
            colour_plate.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
            colour_plate.surface_set_material(idx,src.surface_get_material(idx))
        arr[Mesh.ARRAY_INDEX]=plate
        colour_plate.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arr)
        colour_plate.surface_set_material(src.get_surface_count(),enamel)
        inst.mesh=colour_plate

# Some imported meshes share a material name with a solid-colour mesh.
# Respect the actual per-surface colours, including the black ribbed grip and brushed metal.
static func finish_part(part:Node3D, style:Dictionary):
    if part.get_meta("asset",str(part.name))=="UNI-GRP-11":_grip_plate(part)
    Finish.apply(part,style)
    part.set_meta("wear",int(style.wear))
    Enamel.apply(part,style.get("recipe",""),int(style.wear))
    for sub in Finish.meshes(part):
        var inst:=sub as MeshInstance3D
        var mesh:=inst.mesh as ArrayMesh
        if not mesh:continue
        for i in mesh.get_surface_count():
            var raw:=mesh.surface_get_material(i)
            if raw and raw.resource_name.begins_with("Sight_"):
                inst.set_surface_override_material(i,null)
                continue
            if not (mesh.surface_get_format(i) & Mesh.ARRAY_FORMAT_COLOR):continue
            var active:=inst.get_active_material(i)
            if active is ShaderMaterial:
                active.set_shader_parameter("use_vertices",true)
            elif active is BaseMaterial3D and not active.vertex_color_use_as_albedo:
                var local:=active.duplicate() as BaseMaterial3D
                local.vertex_color_use_as_albedo=true
                inst.set_surface_override_material(i,local)

static func create(look:Dictionary, profile:Dictionary={}, style:Dictionary={}) -> Node3D:
    var ids:=choices(look) if profile.is_empty() else profile.duplicate()
    if not Rules.rail(ids.get("receivers","")):ids.erase("sights")
    var node:=Rig.create(ids)
    if node.get_child_count()==0: return node
    var body:Dictionary=Cat.MODULES[ids.receivers]
    var by_slot:={}
    for child in node.get_children(): by_slot[child.get_meta("slot")]=child
    var base:Node3D=by_slot.receivers
    var marks:={"barrel":Rig.marker(base,"BarrelMount").origin,"stock":Rig._pos(body.stock)}
    if by_slot.has("barrels"):
        var barrel:Node3D=by_slot.barrels
        marks.muzzle=(barrel.transform*Rig.marker(barrel,"MuzzleMount")).origin
    var iron:=by_slot.has("sights") and Iron.is_iron(ids.sights)
    if iron:
        var old:Node3D=by_slot.sights
        by_slot.sights=Iron.fit(ids,old.position,marks)
        old.free()
        node.add_child(by_slot.sights)
    if by_slot.has("sights"): marks.sight=by_slot.sights.position
    for s in ["grip","magazine"]:
        if by_slot.has(SLOT[s]):marks[s]=by_slot[SLOT[s]].position
    node.set_meta("joints",marks)
    for slot in by_slot:
        var part:Node3D=by_slot[slot]
        part.set_meta("asset",str(part.name))
        var singular:=owner_slot(slot)
        if iron and singular=="sight" and profile.is_empty():singular="base"
        var rank:int=look.get("_rarity",{}).get(singular,0)
        var coat:=coating(rank,slot)
        coat.recipe=look.get("_finish",{}).get(singular,"")
        part.set_meta("owner_slot",singular)
        part.set_meta("rarity",rank)
        finish_part(part,coat)
        if singular in ["barrel","stock"]:
            Seam.attach(part,ids.receivers,singular,Rules.wear(rank))
        part.name=slot
    if look.has("charm"):
        var trinket:=StockArt.part(look.charm,look.get("_rarity",{}).get("charm",0))
        trinket.name="charm"
        trinket.scale=Vector3.ONE*19.0
        trinket.rotation.y=-PI/2
        trinket.position=Vector3(body.grip[0]-0.3,body.grip[1]-0.16,0.42)
        node.add_child(trinket)
    return node

