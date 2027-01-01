extends "res://WorkshopMod/original/combat/impact_view.gd"

# Effects use the same capped mark pool, light budget and deterministic shot
# lifetime as the rest of the game. Cosmetic RNG is separate from hit rolls.
const LIME:=Color(.29,1.58,.08)
const MIST:=Color(.45,.88,.13,.43)
const ARC_CORE:=Color(1.63,2.1,2.52)
const ARC_GLOW:=Color(.12,.39,1.0,.38)
const FLETCHING:=Color(.16,1.21,.97)
const PRESSURE:=Color(.93,.39,1.25,.25)
const VAPOUR:=Color(.64,.22,.93,.35)
const ION:=Color(1.54,1.11,1.84,.85)
const WAKE:=Color(.25,.95,.8,.39)
var _trail_origin:Dictionary[Vector3,Vector3]={}

func _spray(at:Vector3,reach:float,count:int,normal:Vector3)->void:
    for i in count:
        var dir:=(normal+Vector3(_random.randf_range(-.84,.84),_random.randf_range(-.2,.95),_random.randf_range(-.84,.84))).normalized()
        var size:=_random.randf_range(.017,.046)*clampf(reach,.52,1.45)
        var drop:=_piece(_ball,LIME if i%2 else MIST,at,Vector3(size,size,size*1.9),Vector3.ONE*.002,_random.randf_range(.19,.46),_along(dir))
        drop.drift=dir*reach*_random.randf_range(.41,1.0)
        drop.gravity=7.6

func _fire(profile:String,at:Vector3,quiet:bool,context:Dictionary)->void:
    var axis:Basis=context.get("basis",Basis.IDENTITY)
    var forward:Vector3=-axis.z.normalized()
    if profile not in ["stun","acid"]:
        super._fire(profile,at,quiet,context)
        if quiet or (not _local and limit<=64):return
        match profile:
            "scatter":
                _smoke(at,forward*.55+Vector3.UP*.13,.68,.41,Color(.84,.72,.54,.32))
                _sparks(at,GOLD,6,.45,forward)
            "bolt":
                # A pressure puff, no gun flash.
                _smoke(at,forward*.29,.16,.15,Color(.67,.92,1.0,.15))
            "plasma":
                var wave:=_piece(_ring,PRESSURE,at,Vector3.ONE*.031,Vector3.ONE*.187,.105,axis*Basis(Vector3.RIGHT,PI*.5))
                wave.drift=forward*.34
                _smoke(at,forward*.33+Vector3.UP*.09,.36,.225,VAPOUR)
            "beam":
                _piece(_ball,CYAN,at,Vector3.ONE*.032,Vector3.ONE*.001,.09)
        return
    if _local:_muzzle.warm(self,context.get("receiver"),profile)
    var color:=Color("8ade38") if profile=="acid" else Color("669aff")
    _muzzle.light(self,at,color,.16 if quiet else .97,_local,limit)
    if profile=="acid":
        _spray(at,.27,2 if limit<=64 else 5,forward)
        _smoke(at,forward*.26+Vector3.UP*.08,.23,.33,MIST)
    else:
        _piece(_ball,ARC_CORE,at,Vector3.ONE*(.022 if quiet else .065),Vector3.ONE*.006,.08)
        if not quiet:_sparks(at,ARC_CORE,4,.29,forward)

func _discharge(a:Vector3,b:Vector3)->void:
    var span:=a.distance_to(b)
    if span<.005:return
    var segments:=clampi(ceili(span*.83),4,13) if limit>64 else 5
    var basis:=_along(b-a)
    var previous:=a
    for i:int in range(1,segments+1):
        var t:=float(i)/segments
        var point:=a.lerp(b,t)
        if i<segments:
            var offset:=basis.x*_random.randf_range(-1.,1.)+basis.y*_random.randf_range(-1.,1.)
            point+=offset*minf(.26,span*.035)*sqrt(sin(t*PI))
            if i%3==2 and limit>64:
                _line(point,point+offset*.22-basis.z*.26,ARC_GLOW,.024,.10)
        _line(previous,point,ARC_CORE,.023,.104)
        if limit>64:_line(previous,point,ARC_GLOW,.085,.134)
        previous=point

func _contacts(data:Dictionary)->void:
    if data.profile=="acid" and data.has("bleed"):
        for point:Vector3 in data.bleed:
            _smoke(point,Vector3.UP*.37,.44,.47,MIST)
            _spray(point,.28,2,Vector3.UP)
        return
    super._contacts(data)

func show_event(data:Dictionary,muzzle:Vector3,context:Dictionary={})->void:
    if data.kind!="shot":
        super.show_event(data,muzzle,context)
        return
    var shown:=data
    var shock:bool=data.profile=="stun" and data.phase=="release"
    var acid:bool=data.profile=="acid"
    if shock:
        shown=data.duplicate()
        shown.points=PackedVector3Array()
    elif acid and data.has("explosion"):
        shown=data.duplicate()
        shown.erase("explosion")
        shown.points=PackedVector3Array()
    super.show_event(shown,muzzle,context)
    _local=context.get("local",false)
    if shock:
        var strands:=0
        for point:Vector3 in data.points:
            var face:=Surfaces.strike(data.from,point,context)
            var end:Vector3=face.point if face!=null else point
            _discharge(muzzle,end)
            if face!=null or not data.hits.is_empty():_sparks(end,ARC_CORE,4,.4)
            strands+=1
            if strands>=(2 if limit>64 else 1):break
    if acid and data.has("velocity"):
        var paths:PackedVector3Array=data.get("projectiles",PackedVector3Array([data.velocity]))
        for i in paths.size():
            var key:=Vector2i(data.attack_id,i)
            if _shots.has(key):_shots[key].color=LIME
    if acid and data.has("explosion"):
        var at:Vector3=data.explosion
        var radius:float=data.radius
        _piece(_ball,MIST,at,Vector3.ONE*.13,Vector3.ONE*radius*.91,.165)
        _spray(at,radius,5 if limit<=64 else 11,Vector3.UP*.5)
        _smoke(at,Vector3.UP*.69,radius*1.22,.69,MIST)
        _muzzle.light(self,at,Color("9cdc4c"),.91,false,limit)
    _local=false

# On the first frames the simulation starts at the eye but the visible round
# leaves the muzzle. Both ends of the trail must follow the visible trajectory.
# Otherwise the rear end of the tracer box clips through the centre of the view.
func _line(a:Vector3,b:Vector3,color:Color,width:float,secs:float)->void:
    if _trail_origin.has(a):
        a=_trail_origin[a]
        _round_streak(a,b,color,width*.82,secs)
    else:super._line(a,b,color,width,secs)

func _round_streak(a:Vector3,b:Vector3,color:Color,width:float,secs:float)->void:
    var span:=a.distance_to(b)
    if span<.005:return
    var thick:=Vector3(width,width,span*1.16)
    _piece(_ball,color,(a+b)*.5,thick,Vector3(.001,.001,span),secs,_along(b-a))

func _process(delta:float)->void:
    for s:Dictionary in _shots.values():
        if s.profile!="bolt" and s.age<.125:
            _trail_origin[s.pos]=s.pos+s.muzzle*maxf(0.,1.0-s.age*8.)
    super._process(delta)
    _trail_origin.clear()
    if limit<=64 or _shots.is_empty():return
    var budget:=6
    for shot:Dictionary in _shots.values():
        if shot.profile not in ["bolt","acid","plasma"]:continue
        var tip:Vector3=shot.pos+shot.muzzle*maxf(0.,1.-shot.age*8.)
        _local=shot.local
        if shot.profile=="bolt":
            var dir:Vector3=shot.velocity.normalized()
            var tail:=tip-dir*.37
            var axis:=_along(dir)
            var back:Vector3=tip-(shot.velocity-shot.muzzle*(8. if shot.age<.125 else 0.))*minf(delta,shot.age)
            _round_streak(back,tip,WAKE,.028,.060)
            # Keep fins separate in profile, even when seen from directly behind.
            for fin:Vector3 in [axis.x,-axis.x,axis.y]:
                _line(tail+dir*.105,tail+fin*.058,FLETCHING,.025,.025)
        elif shot.profile=="plasma":
            if int(shot.age*48.)!=int((shot.age-delta)*48.):
                _piece(_ball,ION,tip,Vector3.ONE*.089,Vector3.ONE*.005,.052)
                _piece(_ball,Color(.53,.19,.95,.19),tip,Vector3.ONE*.265,Vector3.ONE*.024,.083)
        elif int(shot.age*24.0)!=int((shot.age-delta)*24.0):
            var bead:=_piece(_ball,LIME,tip,Vector3.ONE*.052,Vector3.ONE*.005,.187)
            bead.drift=Vector3.UP*.034
            bead.gravity=5.0
        budget-=1
        if budget<=0:break
    _local=false
