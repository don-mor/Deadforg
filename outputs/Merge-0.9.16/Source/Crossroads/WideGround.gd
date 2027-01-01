extends "res://world/arena/remains/ground.gd"
# Crossroads has 34 breakable objects. The 0.9.15 wire record has room for 32.
# Keep the entire standard record and carry the overflow as a parallel byte per
# death. Only a Crossroads session ever creates this subclass.
class DistrictRelief extends Relief:
    var high:int=0
    func raise_body(center:Vector2,axis:Vector2,length_scale:float,width:float)->float:
        cover_mask=(cover_mask & 0xffffffff) | (high<<32)
        return super.raise_body(center,axis,length_scale,width)

var _high_bits:Dictionary[int,int]={}
var _high_live:int=0
var _history:=PackedByteArray()

func setup(area:Rect2,fixed:Array[Rect2],run:int,place:String,local:bool,
        tops:Dictionary[Rect2,float]={},covers:Dictionary={})->void:
    assert(covers.size()>32 and covers.size()<=40)
    super.setup(area,fixed,run,place,local,tops,{})
    relief=DistrictRelief.new(area,fixed,tops)
    var keys:=covers.keys()
    keys.sort()
    for id:int in keys:
        var item:Dictionary=covers[id]
        var pos:=relief.cover_tops.size()
        relief.include_cover(id,item.rect,item.bounds.end.y)
        if pos<32:
            _bit[id]=1<<pos
            if item.hp>0:_live |= _bit[id]
        else:
            _high_bits[id]=1<<(pos-32)
            if item.hp>0:_high_live |= _high_bits[id]

func breach(id:int)->void:
    super.breach(id)
    _high_live &= ~int(_high_bits.get(id,0))

func register(unit:Unit,force:Vector3,walls:Array[Rect2])->void:
    var count:=_index.size()
    super.register(unit,force,walls)
    if _index.size()>count:_history.append(_high_live)

func snapshot(start:=0)->Dictionary:
    var change:=super.snapshot(start)
    change["district_covers"]=_history.slice(start)
    return change

func receive(change:Dictionary,full:bool=false)->bool:
    if host or not change.get("start") is int or not change.get("data") is PackedByteArray:return false
    if not change.get("district_covers") is PackedByteArray:return false
    var offset:int=change.start
    var extra:PackedByteArray=change.district_covers
    var skip:=_history.size()-offset
    if offset<0 or skip<0 or skip>=extra.size() or extra.size()*BYTES!=change.data.size():return false
    if skip and _history.slice(offset)!=extra.slice(0,skip):return false
    for value in extra:
        if int(value)>=(1<<_high_bits.size()):return false
    # A full update may immediately settle bodies in the parent call.
    var previous:=_history.size()
    _history.append_array(extra.slice(skip))
    if not super.receive(change,full):
        _history.resize(previous)
        return false
    return true

func _place(i:int,preview:bool)->void:
    (relief as DistrictRelief).high=_history[i/BYTES]
    super._place(i,preview)
