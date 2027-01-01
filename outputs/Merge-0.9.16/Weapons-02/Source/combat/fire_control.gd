extends "res://WorkshopMod/original/combat/fire_control.gd"

var _installed:=""

func equip(member:Dictionary)->void:
    var key:=Gear.weapon_key(member)
    var became_ready:bool=not ranged.get("ready",false)
    super.equip(member)
    if ranged.ready and (key!=_installed or became_ready):
        melee=false
        if became_ready:
            ammo=ranged.capacity
            reload=0.0
    _installed=key

# A kill may arrive after changing the gun. Never apply a magazine refill to
# the single chamber. Preserve unrelated stamina and combat bonuses.
func apply_bonuses(report:Dictionary)->int:
    if report.get("refund",0)>0 and not ranged.get("has_magazine",false):
        report=report.duplicate()
        report.erase("refund")
    return super.apply_bonuses(report)
