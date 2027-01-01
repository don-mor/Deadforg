extends "res://WorkshopMod/original/ui/bench.gd"
# Inventory, melee, the rack and storage remain on their original implementation.
const RangedDesk=preload("res://WorkshopMod/Page.gd")
var worktop:RangedDesk

func setup(place:String, member:Dictionary)->void:
    if place!="bench":
        super.setup(place,member)
        return
    section=place
    melee=false
    browser=false
    process_mode=PROCESS_MODE_ALWAYS
    color=Color("#101418")
    worktop=RangedDesk.new()
    worktop.name="RangedWorktop"
    add_child(worktop)
    worktop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    worktop.leave.connect(dismissed.emit)
    worktop.ask_range.connect(test_range.emit)
    worktop.noise.connect(bench_sound.emit)
    worktop.preview_update.connect(func(kit:Dictionary): preview_changed.emit(kit,false))
    worktop.request.connect(func(action:String,data:Dictionary):
        pending=true
        submit.emit(action,data))
    worktop.setup(member,_context)

func refresh(member:Dictionary,force:=false)->void:
    if not worktop:
        super.refresh(member,force)
        return
    worktop.sync(member,_context.get("reserved",{}),force)
    pending=not worktop.pending.is_empty()

func feedback(key:String)->void:
    if not worktop:
        super.feedback(key)
        return
    worktop.feedback(key)
    pending=not worktop.pending.is_empty()

# Incoming range records are a preview only. Ranged builds use the visual
# workbench, which does not create the original panel's trial fields.
func try_measurement(row:Dictionary)->void:
    if not worktop:
        super.try_measurement(row)
        return
    if not pending:worktop.fit_measurement(row)

func _input(event:InputEvent)->void:
    if not worktop:
        super._input(event)
        return
    if is_visible_in_tree() and not is_queued_for_deletion() and worktop.handle(event):
        get_viewport().set_input_as_handled()

