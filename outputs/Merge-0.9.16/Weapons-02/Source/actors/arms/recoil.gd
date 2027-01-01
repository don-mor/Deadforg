extends "res://WorkshopMod/original/actors/arms/recoil.gd"

const Response=preload("res://WorkshopMod/Rules.gd")
var _profile:="single"

func fire(stats:Dictionary,ads:float)->void:
    _profile=stats.get("profile","single")
    super.fire(stats,ads)
    var timing:=Response.rebound(stats)
    _rise=timing.x
    _hold=timing.y
    _end=timing.z
    _sample()

func _sample()->void:
    super._sample()
    var t:=_age
    var f:=_force*(1.0-smoothstep(_hold,_end,t))
    match _profile:
        "single":
            # Short slide, a slight roll as it returns.
            cant+=.118*f*sin(t*39.0)*exp(-t*11.0)
        "scatter":
            # Wide initial push followed by the movement of the fore-end.
            var rack:=smoothstep(.085,.209,t)*(1.0-smoothstep(.228,.43,t))
            travel=1.09*travel+.25*f*rack
            lift=1.01*lift-.31*f*rack
            cant-=f*.34*rack
        "bolt":
            # Tension releases forward, then the bow springs back.
            var vibration:=f*sin(t*83.0)*exp(-t*12.0)
            travel=.54*travel-.41*vibration
            lift=.60*lift+.18*vibration
            cant=.38*vibration+.12*lift
        "stun":
            # Opposed lateral impulses instead of the cartridge's rocking motion.
            var pulse:=f*exp(-t*13.0)*sin(89.0*t+.68)
            travel*=.53
            lift=.55*lift+.19*pulse
            cant=.81*pulse+_side*.26*lift
        "plasma":
            # Slow squeeze and delayed pressure wave.
            var surge:=smoothstep(.016,.109,t)*(1.0-smoothstep(.12,.32,t))
            travel=.74*travel+.55*f*surge
            lift=.77*lift+.22*f*surge
            cant=f*(.24*surge-.15*lift)
        "acid":
            var slosh:=f*sin(26.0*t+.36)*exp(-t*5.0)
            travel=.81*travel+.10*slosh
            lift=.68*lift+.21*slosh
            cant=.54*slosh
        "beam":
            var vibration:=f*sin(t*91.0)*exp(-t*18.0)
            travel*=.31
            lift=.28*lift+.041*vibration
            cant=.07*vibration
