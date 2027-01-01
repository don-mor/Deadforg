extends "res://WorkshopMod/original/actors/arms/handling.gd"
## Local inspection tool. Keep the equipped kit, magazine and reload clock intact.
var field_camera_active:=false
var field_camera_ratio:=1.

func set_field_camera(active:bool)->void:
    if active==field_camera_active:return
    field_camera_active=active
    field_camera_ratio=1.
    _cancel_inputs()
    if active:_reset_recoil()
    _zoom=0.
    if is_instance_valid(_pawn):_pawn.aiming=false
    if is_instance_valid(_camera):_camera.fov=_fov
    if is_instance_valid(weapon):weapon.visible=not active and not holstered

func _controls(delta:float)->void:
    if not field_camera_active:super._controls(delta)

func update_field_zoom(factor:float)->void:
    if not field_camera_active:return
    field_camera_ratio=factor
    _camera.fov=rad_to_deg(2.*atan(tan(deg_to_rad(_fov)*.5)/field_camera_ratio))
    _pawn.aiming=field_camera_ratio>1.08

func _pose(delta:float)->void:
    super._pose(delta)
    if field_camera_active:
        if is_instance_valid(weapon):weapon.visible=false
        update_field_zoom(field_camera_ratio)

## Keep the game's camera, kick, swing, reload, hand animation and world FOV.
## Offset only the local presentation of the assembled kit.
func _gun_pose(ads:float,zoom:float)->void:
    super._gun_pose(ads,zoom)
    if is_instance_valid(_flash) and _gun.profile in ["acid","stun"]:_flash.visible=false
    if not weapon or not weapon.has_meta("window"):return
    var reach:float=Models.RECEIVER.get(_models.base,0)*.001
    var previous:=HIP+Vector3(0,-.02,-.024)*minf(1.,reach*7.)
    var legacy_axis:=-.149 if _models.has("sight") else -.126
    var window:Vector3=weapon.get_meta("window")
    var crown:float=weapon.get_meta("crown")
    var hip:=Vector3(.167,-maxf(.18,(window.y+.024 if _models.has("sight") or weapon.has_meta("iron") else crown+.059)),-.252)
    var moving:=smoothstep(.0,.27,1.-reloading/_reload_time)*(1.-smoothstep(.7,1.,1.-reloading/_reload_time)) if reloading>0. and _reload_time>0. else 0.
    var present:=1.0-moving
    if _swing=="bash" and _swing_time>0.:
        var t:=1.-_cooldown/_swing_time
        present*=1.-smoothstep(0.,.25,t)*(1.-smoothstep(.66,1.,t))
    var view:=Vector3(-window.x,-window.y,-.415)
    if weapon.has_meta("iron"):
        # Eye relief is relative to the rear sight, independent of receiver length.
        view.z=-Models.ArtParts.Iron.VIEW_DISTANCE-window.z
        # The camera already recoils with the shot direction. Keep the slide back
        # along that direction, and blend out the second, cosmetic angular kick.
        var stabilizer:=lerpf(1.,.32/zoom,ads)
        var extra:=Vector3(6.6*_recoil.lift,1.35*_recoil.cant,3.2*_recoil.cant)*stabilizer
        var aligned:=smoothstep(.35,1.,ads)*present
        weapon.rotation_degrees-=extra*aligned
        weapon.position.y-=.012*_recoil.lift*stabilizer*aligned
    weapon.position+=(hip-previous).lerp(view-Vector3(0,legacy_axis,-.396),ads)*present
    weapon.rotation_degrees+=(Vector3(.55,.35,-1.8)-Vector3(4,15-reach*18.,-8))*(1.-ads)*present


# An unchanged set of item IDs may have received fresh enamel in this transaction.
var _installed:=""
func equip(member:Dictionary)->void:
    var key:=Gear.weapon_key(member)
    var became_ready:bool=not _gun.get("ready",false)
    var previous_coats:Dictionary=_models.get("_finish",{})
    var previous_iron:String=_models.get("_iron","")
    var previous_weapon:=weapon
    super.equip(member)
    if _gun.ready and (key!=_installed or became_ready):
        if became_ready:
            ammo=capacity
            reloading=0.0
            _auto_reload=false
        holstered=false
        if melee:_show_weapon(false)
        if is_instance_valid(weapon):weapon.visible=not field_camera_active
    _installed=key
    if not melee and is_instance_valid(weapon) and weapon==previous_weapon and (_models.get("_finish",{})!=previous_coats or _models.get("_iron","")!=previous_iron):
        _show_weapon(false)
