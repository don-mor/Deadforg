extends RefCounted
## Rendering and inventory both depend on these rules. No renderer is required on the host.
const BASES := {
    "rifle":"AK-REC-SLUG","pump":"AK-REC-SHOT","crossbow":"AK-REC-DART","ak_stun":"AK-REC-STUN",
    "ak_plasma":"AK-REC-PLASMA","ak_acid":"AK-REC-ACID","ak_laser":"AK-REC-LASER",
    "pistol":"M4-REC-SLUG","m4_shot":"M4-REC-SHOT","marksman":"M4-REC-DART","smg":"M4-REC-STUN",
    "m4_plasma":"M4-REC-PLASMA","m4_acid":"M4-REC-ACID","emitter":"M4-REC-LASER",
    "revolver":"DP-REC-SLUG","dp_shot":"DP-REC-SHOT","dp_dart":"DP-REC-DART","dp_stun":"DP-REC-STUN",
    "cannon":"DP-REC-PLASMA","lmg":"DP-REC-ACID","dp_laser":"DP-REC-LASER"}
const REQUIRED := ["base","barrel","grip"]

# Empty is an intentional disassembly. Partial arrangements belong only in the preview.
static func missing(kit:Dictionary)->String:
    if kit.is_empty():return ""
    if not kit.has("base") or not kit.has("barrel"):return "gear_core"
    if not kit.has("grip"):return "gear_grip"
    return ""

# Rise, hold and return in game seconds. The bench and camera use the same curve.
const TIMING:={
    "single":Vector3(.034,.091,.247),
    "scatter":Vector3(.053,.133,.45),
    "bolt":Vector3(.022,.067,.219),
    "stun":Vector3(.020,.056,.182),
    "plasma":Vector3(.087,.170,.504),
    "acid":Vector3(.063,.107,.342),
    "beam":Vector3(.016,.043,.144)}

static func rebound(stats:Dictionary)->Vector3:
    var timing:Vector3=TIMING.get(stats.get("profile",""),TIMING.single)
    var hold:float=timing.y if stats.mode=="semi" else maxf(timing.y,stats.cooldown+.012)
    return Vector3(minf(timing.x,stats.cooldown*.58),hold,hold+timing.z*stats.get("settle",1.0))

const PAINTABLE := ["base","barrel","stock","muzzle","sight","magazine","grip"]
const PRINT_SCALE := 3.0

static func wear(rank:int)->int:
    return 7-clampi(rank,0,7)

static func rail(code:String)->bool:
    var id:String=BASES.get(code,code)
    return id.begins_with("M4-REC-") or id.begins_with("AK-REC-")

static func fits(member:Dictionary,kit:Dictionary)->bool:
    if not kit.has("sight"):return true
    return rail(member.get("inventory",{}).get(kit.get("base",""),{}).get("model",""))

# A recipe contains a design ID and one or three six-digit sRGB swatches, never wear or a resource path.
static func recipe_ok(value:Variant)->bool:
    if not value is String or value.length() not in [10,24]:return false
    var fields:PackedStringArray=value.split(":")
    if fields[0] not in ["C00","C01","C02","C03","C04","C05","C06","C07","C08","C09","C10","C11","C12"]:return false
    if fields.size()!=(2 if fields[0]=="C00" else 4):return false
    for i in range(1,fields.size()):
        if fields[i].length()!=6 or not fields[i].is_valid_html_color() or not fields[i].is_valid_hex_number(false):return false
    return true
