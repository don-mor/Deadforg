extends "res://WorkshopMod/original/ui/hud/feedback.gd"
# In a settled iron view the 3D post is the reference. Keep transient game feedback.
func reticle(layer:Control, choice:int, melee:bool, spread:bool, charge:float)->void:
    var arms=layer.get("hands")
    if melee or not arms or arms._zoom<.88 or not is_instance_valid(arms.weapon) or not arms.weapon.has_meta("iron"):
        super.reticle(layer,choice,melee,spread,charge)
        return
    var mid:=layer.size*.5
    if charge>0.0:
        layer.draw_arc(mid,41,-PI*.5,-PI*.5+TAU*charge,52,Kit.INK,6,true)
        layer.draw_arc(mid,41,-PI*.5,-PI*.5+TAU*charge,52,ink[ACCENT],3.5,true)
    if fired<=0.0 and contact<=0.0:return
    for i in 4:
        var axis:=Vector2.RIGHT.rotated(i*PI*.5)
        if fired>0.0:
            var notch:=mid+axis*32
            layer.draw_line(notch-axis.orthogonal()*3,notch+axis.orthogonal()*3,ink[ACCENT],3)
        if contact>0.0:
            axis=axis.rotated(PI*.25)
            layer.draw_line(mid+axis*24,mid+axis*34,Kit.INK,5,true)
            layer.draw_line(mid+axis*24,mid+axis*34,ink[ACCENT] if head or peak else ink[GOOD],3,true)

