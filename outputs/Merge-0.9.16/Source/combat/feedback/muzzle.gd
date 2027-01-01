extends "res://WorkshopMod/original/combat/feedback/muzzle.gd"
## Preserve the original light pulses, smoke heat and decay. The modular kit
## carries its own local surfaces instead of a copy of the complete handguard.
var _pipes:MeshInstance3D
var _tip:MeshInstance3D
var _metal:ShaderMaterial
var _levels:=Vector3.ZERO

func warm(parent:Node3D,receiver:Node3D,profile:String)->void:
    if not is_instance_valid(receiver):return
    var pipes:=receiver.get_node_or_null("barrel/Geometry/Heat") as MeshInstance3D
    if not pipes:
        if _metal:_reset()
        super.warm(parent,receiver,profile)
        return
    if pipes!=_pipes:
        _reset()
        _pipes=pipes
        _tip=receiver.get_node_or_null("muzzle/Geometry/Heat") as MeshInstance3D
        _barrel=pipes.get_parent() as MeshInstance3D
        _metal=pipes.material_override as ShaderMaterial
    heat=minf(1.0,heat+(.27 if profile in ["rocket","scatter","plasma"] else .155))
    _track(0.0)

func _track(delta:float)->void:
    if not _metal:
        super._track(delta)
        return
    heat=move_toward(heat,0.0,delta*.255)
    if heat<=0.0 or not is_instance_valid(_pipes) or not _pipes.is_inside_tree():
        _reset()
        return
    # Short, frame-rate independent response. Gas trails the barrel; the
    # muzzle reacts fastest. The controller's original heat still drives smoke.
    _levels.x=lerpf(_levels.x,heat,1.0-exp(-delta*11.0))
    _levels.y=lerpf(_levels.y,heat,1.0-exp(-delta*6.5))
    _levels.z=lerpf(_levels.z,heat,1.0-exp(-delta*16.0))
    _pipes.visible=maxf(_levels.x,_levels.y)>.14
    if is_instance_valid(_tip):_tip.visible=_levels.z>.14
    _metal.set_shader_parameter(&"temperatures",_levels)

func _reset()->void:
    if is_instance_valid(_pipes):_pipes.hide()
    if is_instance_valid(_tip):_tip.hide()
    if _metal:_metal.set_shader_parameter(&"temperatures",Vector3.ZERO)
    _pipes=null
    _tip=null
    _metal=null
    _levels=Vector3.ZERO
    super._reset()

