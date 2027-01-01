extends RefCounted
# Mesh provider called by the existing cache and all three simulation paths.
const ROOT:="res://Afterdark/"
const Fallen=preload("res://actors/infected/fall.gdshader")
const Resting=preload("res://world/arena/remains/rest.gdshader")
static var _casting:Texture2D
static var _pigment:Texture2D
static var _shadow:ShaderMaterial
static var _ready:=false

static func bind(mat:ShaderMaterial):
    if not _ready:
        _casting=load(ROOT+"Faces.res")
        _pigment=load(ROOT+"Pigment.res")
        # Corpses use an instance-parameter override in the original game.
        # Both shaders share the same immutable texture references.
        Fallen.set_default_texture_parameter("cast_data",_casting)
        Fallen.set_default_texture_parameter("pigment",_pigment)
        Resting.set_default_texture_parameter("cast_data",_casting)
        Resting.set_default_texture_parameter("pigment",_pigment)
        _shadow=ShaderMaterial.new()
        _shadow.shader=preload("res://Afterdark/Weight.gdshader")
        _shadow.render_priority=-2
        _ready=true
    mat.set_shader_parameter("cast_data",_casting)
    mat.set_shader_parameter("pigment",_pigment)

func model(kind:String,tied:bool,detail:bool,elite:bool,material:Material,variant:int)->ArrayMesh:
    bind(material as ShaderMaterial)
    var name:="target" if tied else kind
    if not tied and name in ["mini","boss"] and variant>0:name+=str(variant)
    if not tied and elite:name+="_e"
    if not tied and not detail:name+="_d"
    var geo:ArrayMesh=load(ROOT+"Meshes/"+name+".res")
    geo.surface_set_material(0,material)
    if geo.get_surface_count()==2:geo.surface_set_material(1,_shadow)
    return geo
