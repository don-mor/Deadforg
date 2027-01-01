extends Node3D
# All map data lives in a horizontal 40 x 32 frame. The rotation keeps the
# original expedition limits, radar, authority checks, seats and engineer grid.
const REFLECT:=1<<14
const SKY=preload("res://Crossroads/Sky.gdshader")
const SCENERY=preload("res://Crossroads/Town.gdshader")
const INK=preload("res://Crossroads/Press.gdshader")
const WINDOW=preload("res://Crossroads/Window.gdshader")
const CONTACT=preload("res://Crossroads/Contact.gdshader")
const AUTO=preload("res://Crossroads/Fleet.gdshader")
const GLASS=preload("res://Crossroads/Glazing.gdshader")
const PEN=preload("res://Crossroads/Linework.gdshader")
const SHAFT=preload("res://Crossroads/Beam.gdshader")
const WET_SKY=preload("res://Crossroads/Shower.gdshader")
const Effects=preload("res://Crossroads/Effects.gd")
const FLOOR_Y:=.0
const CENTER:=Vector3(0,0,-8)
const ROOT:="res://Crossroads/"
var scene:Node3D
var town:=ShaderMaterial.new()
var road:=ShaderMaterial.new()
var ink:=ShaderMaterial.new()
var windows:=ShaderMaterial.new()
var wash:=ShaderMaterial.new()
var contact:=ShaderMaterial.new()
var spent:=Vector2i.ZERO
var vehicles:=ShaderMaterial.new()
var glass:=ShaderMaterial.new()
var detail_sets:Array[MeshInstance3D]=[]
var contour:=MeshInstance3D.new()
var beam:MeshInstance3D
var rain:MeshInstance3D
var env:=Environment.new()
var reflection:SubViewport
var mirror_camera:Camera3D
var is_plan:=false
var roofs:Array[Node3D]=[]
var plan_only:Array[Node3D]=[]
var optional:Array[Node]=[]
var fx:=Effects.new()
var reduced:=false
var baked:Dictionary
var active:=false
var sight:Dictionary
var lookup:Dictionary
var pieces:Array[MeshInstance3D]=[]
var old_layers:=PackedInt32Array()
var marked:=PackedInt32Array()
var hidden_set:=0
var enclosed:=false
var rooms:Array=[]

# Visibility belongs to the city meshes. It never writes to a vehicle's
# parent, the destruction state, collision layers or the player's camera.
func _areas():
    sight=baked.get("visibility",{})
    if sight.is_empty():return
    for label in sight.names:
        var m:MeshInstance3D=lookup[label]
        pieces.append(m)
        old_layers.append(m.layers)
        marked.append(0)
    lookup.clear()
    for record in sight.rooms:
        var limits:Array=record[0]
        var bounds:=Rect2(limits[0],limits[1],limits[2]-limits[0],limits[3]-limits[1]).grow(-.275)
        var gates: Array[AABB]=[]
        for w in record[1]:
            var wide:=Vector3(w[3],w[4]*.5,w[2])+Vector3.ONE*.15
            gates.append(AABB(world(w[0],w[4]*.5,w[1])-wide,wide*2.))
        rooms.append([bounds,gates,int(record[2])])

# Use all corners of each open portal. No projected vertices or ray
# sampling, which would both miss a wide doorway close to the camera.
func _sealed(cam:Camera3D,here:Vector3)->int:
    for room in rooms:
        if not room[0].has_point(Vector2(here.x,here.z)):continue
        var frustum:=cam.get_frustum()
        var t:=cam.get_camera_transform()
        var centre:=t.origin-t.basis.z*1.25
        for gate:AABB in room[1]:
            var outside:=false
            for plane:Plane in frustum:
                var span:float=plane.normal.abs().dot(gate.size)*.5
                var gap:float=plane.distance_to(gate.get_center())
                if absf(gap)>span and gap*plane.distance_to(centre)<0.:
                    outside=true
                    break
            if not outside:return 0
        return int(room[2])
    return 0

func _sector(id:int):
    if id==hidden_set:return
    for q in sight.sets[id]:
        var i:=int(q)
        marked[i]=id
        if pieces[i].layers!=0:pieces[i].layers=0
    for q in sight.sets[hidden_set]:
        var i:=int(q)
        if marked[i]!=id:pieces[i].layers=old_layers[i]
    hidden_set=id

func _sight_lines(cam:Camera3D):
    enclosed=false
    if sight.is_empty():return
    if is_plan or not cam or cam.projection!=Camera3D.PROJECTION_PERSPECTIVE:
        _sector(0)
        return
    var p:=to_local(cam.get_camera_transform().origin)
    if p.y<sight.floor or p.y>sight.limit or absf(p.x)>=20. or absf(p.z)>=16.:
        _sector(0)
        return
    var room:=_sealed(cam,p)
    if room:
        _sector(room)
        enclosed=true
        return
    var gx:=clampi(int((p.x+20.)/40.*sight.cols),0,int(sight.cols)-1)
    var gz:=clampi(int((p.z+16.)/32.*sight.rows),0,int(sight.rows)-1)
    var cell:=gz*int(sight.cols)+gx
    _sector(int(sight.cells[cell]))

static func world(x:float,y:float,z:float)->Vector3:
    return Vector3(z,y,-8.-x)

static func rect(x:float,z:float,w:float,d:float)->Rect2:
    return Rect2(z-d*.5,-8.-x-w*.5,d,w)

func _shape(body:StaticBody3D,center:Vector3,extent:Vector3):
    var shape:=BoxShape3D.new()
    shape.size=extent
    var child:=CollisionShape3D.new()
    child.shape=shape
    child.position=center
    body.add_child(child)

func _body(parent:Node3D)->StaticBody3D:
    var body:=StaticBody3D.new()
    body.collision_layer=1
    body.collision_mask=0
    body.name="Masonry"
    parent.add_child(body)
    return body

# A wet reflection only needs silhouettes, the façades, glass and lights.
# Keep the distant decals, wheel tracks and indoor clutter out of this pass.
func _in_puddles(label:String)->bool:
    if label.begins_with("Wash_") or label.begins_with("Pane_"):return false
    var group:=label.trim_prefix("Art_").trim_prefix("View_").get_slice("__",0)
    if group.begins_with("Focus_") or group.begins_with("Plan_"):return false
    if group.begins_with("Cover_") and int(group.right(2))<8:return false
    if label.begins_with("Art_Cover_") and int(group.right(2))>=20:return false
    if label=="Art_Pavement":return true
    return group not in ["Pavement","Windfall","YardLitter","Patina",
        "Bay5","Bay6","MarketRacks","MirStalls","UpperStock",
        "BarBack","MarketBack","Contact","Rain"]

func _piece(parent:Node3D,label:String)->MeshInstance3D:
    var instance:=MeshInstance3D.new()
    instance.name=label
    instance.mesh=load(ROOT+"Meshes/"+label+".res")
    instance.material_override=road if label=="Pavement" else town
    if label.begins_with("Art_"):
        instance.material_override=ink
    elif label.begins_with("View_"):
        instance.material_override=windows
    elif label.begins_with("Wash_"):
        instance.material_override=wash
    if label.trim_prefix("Art_").trim_prefix("View_").trim_prefix("Wash_").begins_with("Focus_"):
        instance.visibility_range_end=16.5
        instance.visibility_range_end_margin=1.15
    if label.begins_with("Ride_") or label.begins_with("Pane_"):
        instance.material_override=glass if label.begins_with("Pane_") else vehicles
        if not label.begins_with("Ride_Edge"):detail_sets.append(instance)
    instance.layers=(1|REFLECT) if _in_puddles(label) else 1
    if label=="Contact":
        instance.material_override=contact
        instance.layers=1
    if label=="Art_Windfall":
        instance.layers=1
        instance.extra_cull_margin=5.1
        optional.append(instance)
    if label=="Rain":
        var weather:=ShaderMaterial.new()
        weather.shader=WET_SKY
        weather.render_priority=3
        instance.material_override=weather
        instance.layers=1
        instance.extra_cull_margin=21.
        rain=instance
    instance.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    instance.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
    if parent!=self:instance.transform=transform
    parent.add_child(instance)
    lookup[label]=instance
    return instance

func _shadow_change(root:Node3D,key:int):
    var bit:int=1<<(key%24)
    var side:int=0 if key<24 else 1
    var old:int=spent[side]
    spent[side]=(old&~bit) if root.visible else (old|bit)
    if old!=spent[side]:contact.set_shader_parameter("hidden",spent)

func _object(layout,info:Array):
    var label:String=info[0]
    var kind:String=info[1]
    var area:=rect(info[2],info[3],info[4],info[5])
    var h:float=info[6]
    var bounds:=AABB(Vector3(area.position.x,0,area.position.y),Vector3(area.size.x,h,area.size.y))
    var group:=Node3D.new()
    group.name="Crossroads"+label
    layout.add_child(group)
    if baked.has("contacts"):
        group.visibility_changed.connect(_shadow_change.bind(group,layout.covers.size()))
    var body:=_body(group)
    _shape(body,bounds.get_center(),bounds.size)
    if baked.meshes.has(label):_piece(group,label)
    if baked.meshes.has("Art_"+label):_piece(group,"Art_"+label)
    if baked.meshes.has("View_"+label):_piece(group,"View_"+label)
    if baked.meshes.has("Wash_"+label):_piece(group,"Wash_"+label)
    for model:String in baked.get("rides",{}).get(label,[]):_piece(group,model)
    var id:int=layout.FIRST_ID-layout.covers.size()
    layout.covers[id]={"kind":kind,"rect":area,"bounds":bounds,"root":group,
        "body":body,"hp":layout.HEALTH[kind],"fuel":bool(info[7])}

# Godot measures each draw's visibility range from its AABB centre. Without
# one pivot, a distant door and a nearby axle can disagree for a whole frame.
func _vehicle_bounds():
    for parts:Array in baked.get("rides",{}).values():
        if parts.is_empty():continue
        var first:MeshInstance3D=lookup[parts[0]]
        var shared:AABB=first.mesh.get_aabb()
        for key in parts:
            var item:MeshInstance3D=lookup[key]
            shared=shared.merge(item.mesh.get_aabb())
        for key in parts:
            lookup[key].custom_aabb=shared

func build(layout,low:bool):
    scene=layout
    name="Crossroads"
    position=CENTER
    rotation.y=PI/2.
    baked=JSON.parse_string(FileAccess.get_file_as_string(ROOT+"Layout.json"))
    var atlas:Texture2D=load(ROOT+"Light.res")
    var noise:Texture2D=load(ROOT+"Noise.res")
    ink.shader=INK
    ink.set_shader_parameter("printed",load(ROOT+"Prints.res"))
    windows.shader=WINDOW
    windows.set_shader_parameter("printed",load(ROOT+"Prints.res"))
    wash.shader=WINDOW
    wash.set_shader_parameter("printed",load(ROOT+"Prints.res"))
    wash.render_priority=-3
    if baked.has("contacts"):
        contact.shader=CONTACT
        contact.render_priority=-4
        contact.set_shader_parameter("occlusion",load(ROOT+"Ambient.res"))
    vehicles.shader=AUTO
    glass.shader=GLASS
    var paint:Texture2D=load(ROOT+"Fleet.res")
    for m in [vehicles,glass]:m.set_shader_parameter("skin",paint)
    vehicles.set_shader_parameter("finish",load(ROOT+"FleetFinish.res"))
    vehicles.set_shader_parameter("coach",load(ROOT+"Coachwork.res"))
    vehicles.set_shader_parameter("letterpress",load(ROOT+"Prints.res"))
    if baked.has("coachwork"):
        var chip:Array=baked.coachwork
        vehicles.set_shader_parameter("print_region",Vector4(chip[0],chip[1],chip[2],chip[3]))
    for mat in [town,road]:
        mat.shader=SCENERY
        mat.set_shader_parameter("baked",atlas)
        mat.set_shader_parameter("ripples",noise)
        mat.set_shader_parameter("street_art",load(ROOT+"Asphalt.res"))
        mat.set_shader_parameter("facing",load(ROOT+"Surfaces.res"))
    var body:=_body(layout)
    _shape(body,CENTER+Vector3.DOWN*.16,Vector3(32.,.32,40.))
    for sign_value:float in [-1.,1.]:
        _shape(body,CENTER+Vector3(16.2*sign_value,2.7,0),Vector3(.4,5.6,40.))
        _shape(body,CENTER+Vector3(0,2.7,20.2*sign_value),Vector3(32.,5.6,.4))
    for b in baked.obstacles:
        var w:float=b[2]
        var d:float=b[3]
        _shape(body,world(b[0],(b[4]+b[5])*.5,b[1]),Vector3(d,b[4]-b[5],w))
        if not int(b[6]):
            var wall:=rect(b[0],b[1],w,d)
            layout.fixed.append(wall)
            layout.fixed_heights[wall]=float(b[4])
    for label:String in baked.meshes:
        if label.begins_with("Cover_") or label.begins_with("Art_Cover_") or label.begins_with("View_Cover_") or label.begins_with("Wash_Cover_"):continue
        if label.begins_with("Ride_Cover_") or label.begins_with("Pane_Cover_"):continue
        var piece:=_piece(self,label)
        var plain:=label.trim_prefix("Art_").trim_prefix("View_").trim_prefix("Wash_")
        if plain.begins_with("Upper") or plain=="Footings" or plain.get_slice("__",0)=="Distant":roofs.append(piece)
        if plain.begins_with("Plan_"):
            plan_only.append(piece)
            piece.visible=false
    for info in baked.cover:_object(layout,info)
    _vehicle_bounds()
    _areas()
    for entry in baked.spawns:
        var spot:=world(entry[0],0.,entry[1])
        layout.gate(spot.x,spot.z)
    _light_city(noise)
    _reflector()
    _ink_pass()
    _projection()
    add_child(fx)
    fx.create(baked.fx,town,road)
    quality(low)
    active=true
    set_process(true)

func _projection():
    if not baked.has("projection"):return
    var window:=QuadMesh.new()
    window.size=Vector2(2.,2.)
    var shaft:=ShaderMaterial.new()
    var region:Array=baked.projection
    shaft.shader=SHAFT
    shaft.set_shader_parameter("film",load(ROOT+"Prints.res"))
    shaft.set_shader_parameter("crop",Vector4(region[0],region[1],region[2],region[3]))
    shaft.render_priority=1
    beam=MeshInstance3D.new()
    beam.name="LastReel"
    beam.mesh=window
    beam.material_override=shaft
    beam.ignore_occlusion_culling=true
    # Custom bounds also prevent this effect from drawing off-site.
    beam.custom_aabb=AABB(Vector3(-13.611,.41,-14.761),Vector3(6.272,3.669,5.913))
    beam.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    beam.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
    beam.layers=1
    beam.visible=false
    add_child(beam)

func _ink_pass():
    var screen:=QuadMesh.new()
    screen.size=Vector2(2.,2.)
    var stroke:=ShaderMaterial.new()
    stroke.shader=PEN
    # Opaque contours must be behind smoke, the cinema beam and splashes.
    # Otherwise a distant fence leaves a black lattice over a foreground fire.
    stroke.render_priority=-6
    contour.name="Keylines"
    contour.mesh=screen
    contour.material_override=stroke
    contour.extra_cull_margin=188.
    contour.ignore_occlusion_culling=true
    contour.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    contour.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
    contour.layers=1
    add_child(contour)

func _light_city(noise:Texture2D):
    env.background_mode=Environment.BG_SKY
    env.sky=Sky.new()
    env.sky.radiance_size=Sky.RADIANCE_SIZE_64
    env.sky.process_mode=Sky.PROCESS_MODE_QUALITY
    var sky:=ShaderMaterial.new()
    sky.shader=SKY
    sky.set_shader_parameter("clouds",load(ROOT+"SkyValue.res"))
    env.sky.sky_material=sky
    env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
    env.ambient_light_color=Color("d4d7ff")
    env.ambient_light_energy=.62
    env.tonemap_mode=Environment.TONE_MAPPER_FILMIC
    env.tonemap_exposure=1.12
    env.tonemap_white=4.4
    env.fog_enabled=true
    env.fog_light_color=Color("677dc3")
    env.fog_density=.0113
    env.fog_light_energy=.325
    env.fog_sky_affect=.035
    env.glow_intensity=.56
    env.glow_strength=.86
    env.glow_bloom=.008
    env.glow_hdr_threshold=1.08
    env.glow_blend_mode=Environment.GLOW_BLEND_MODE_SCREEN
    env.adjustment_enabled=true
    env.adjustment_contrast=1.072
    env.adjustment_saturation=1.19
    env.adjustment_brightness=.985
    var night:=WorldEnvironment.new()
    night.name="AfterRain"
    night.environment=env
    add_child(night)
    var moon:=DirectionalLight3D.new()
    moon.basis=Basis.looking_at(Vector3(.5,-1.,-.58),Vector3.UP)
    moon.light_energy=.77
    moon.light_color=Color("adc4ff")
    moon.light_specular=.36
    moon.shadow_enabled=false
    add_child(moon)
    for spec in baked.lights:
        var source:=OmniLight3D.new()
        source.position=Vector3(spec[0],spec[1],spec[2])
        source.light_color=Color(spec[3])
        source.light_energy=spec[4]
        source.omni_range=spec[5]
        source.omni_attenuation=1.35
        source.light_specular=.55
        source.distance_fade_enabled=true
        source.distance_fade_begin=12.
        source.distance_fade_length=6.
        add_child(source)
        optional.append(source)

func _reflector():
    reflection=SubViewport.new()
    reflection.name="WetStreet"
    reflection.size=Vector2i(640,320)
    reflection.mesh_lod_threshold=4.21
    reflection.render_target_update_mode=SubViewport.UPDATE_DISABLED
    reflection.gui_disable_input=true
    reflection.handle_input_locally=false
    reflection.world_3d=get_world_3d()
    add_child(reflection)
    mirror_camera=Camera3D.new()
    mirror_camera.cull_mask=REFLECT
    reflection.add_child(mirror_camera)
    mirror_camera.current=true
    road.set_shader_parameter("mirrored",reflection.get_texture())

func quality(low:bool):
    reduced=low
    contour.visible=not is_plan and not low
    if rain:rain.visible=not is_plan and not low
    if beam and low:beam.visible=false
    env.glow_enabled=not low
    for node in optional:node.visible=not low
    fx.quality(low)
    for mat in [town,road,ink]:mat.set_shader_parameter("quiet",low)
    for piece in detail_sets:
        var lod:=int(String(piece.name).right(1))
        var first:=4.85 if low else 8.67
        var next:=12.36 if low else 19.86
        piece.visibility_range_begin=[0.,first,next][lod]
        piece.visibility_range_end=[first,next,0.][lod]
    if reflection and low:
        road.set_shader_parameter("mirror_available",false)
        reflection.render_target_update_mode=SubViewport.UPDATE_DISABLED

func plan(enabled:bool):
    is_plan=enabled
    if enabled:_sector(0)
    contour.visible=not enabled and not reduced
    if rain:rain.visible=not enabled and not reduced
    if beam and enabled:beam.visible=false
    for roof in roofs:roof.visible=not enabled
    for flat in plan_only:flat.visible=enabled
    env.fog_enabled=not enabled
    fx.plan(enabled)
    for mat in [town,road,ink]:mat.set_shader_parameter("cutaway",enabled)

func _process(_dt:float):
    if not active or not is_inside_tree():return
    var main:=get_viewport()
    var cam:=main.get_camera_3d()
    _sight_lines(cam)
    if reduced:return
    if not cam or (main is SubViewport and main.render_target_update_mode==SubViewport.UPDATE_DISABLED):
        reflection.render_target_update_mode=SubViewport.UPDATE_DISABLED
        return
    var dim:=main.get_visible_rect().size
    if dim.y<1.:return
    var height:=clampi(roundi(dim.y*.4),180,576)
    var size:=Vector2i(roundi(height*dim.x/dim.y),height)
    if reflection.size!=size:reflection.size=size
    var tx:=cam.get_camera_transform()
    if beam:
        var there:=tx.origin
        beam.visible=not is_plan and absf(there.z-2.388889)<6.31 and there.x< -7.51 and there.x> -15.62
    if enclosed:
        reflection.render_target_update_mode=SubViewport.UPDATE_DISABLED
        road.set_shader_parameter("mirror_available",false)
        return
    var axis:=Vector3(1.,-1.,1.)
    tx.origin=tx.origin*axis
    tx.basis=Basis(tx.basis.x*axis,-tx.basis.y*axis,tx.basis.z*axis)
    mirror_camera.global_transform=tx
    mirror_camera.projection=cam.projection
    mirror_camera.keep_aspect=cam.keep_aspect
    mirror_camera.near=cam.near
    mirror_camera.far=cam.far
    mirror_camera.fov=cam.fov
    mirror_camera.size=cam.size
    reflection.render_target_update_mode=SubViewport.UPDATE_ALWAYS
    road.set_shader_parameter("mirror_available",true)

func _exit_tree():
    active=false
    if reflection:
        reflection.render_target_update_mode=SubViewport.UPDATE_DISABLED
        road.set_shader_parameter("mirrored",null)

