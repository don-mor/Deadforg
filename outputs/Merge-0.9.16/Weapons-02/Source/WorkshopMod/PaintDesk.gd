extends Node
const U=preload("res://WorkshopMod/UI.gd")
const Can=preload("res://WorkshopMod/Can.gd")
const Art=preload("res://WorkshopMod/Parts.gd")
const E=Art.Enamel
const Sym=preload("res://WorkshopMod/Symbol.gd")
var page
var field
var station
var chosen:=[]
var options:=[]
var by_slot:={}
var design:="C01"
var inks:=E.CANS["C01"].duplicate()
var selected_can:=0
var active:=false
var single:=false
var note:=""
var count_text:Label
var hint_text:Label
var track:ProgressBar
var can_buttons:=[]
var tiles:={}
var tone_buttons:={}
var toggles:={}
var default_ink:Button
var tile_preview:TextureRect
var composite:=false

func bind(worktop):
    page=worktop
    station=page.station
    field=station.coater
    field.changed.connect(_redraw)
    field.coverage_changed.connect(_update_pct)
    field.complete.connect(_finished)
    field.nothing.connect(_empty)

func _t(ru:String,en:String)->String:return U.t(ru,en)
func _part_name(key:String)->String:return page.pair(page.SLOTS[key])

func open():
    active=true
    station.show_figure(false)
    station.preview(page._look(),page.profile if page.practice else {},{},true)
    station.reset()
    station.ry=0.
    station.rx=0.
    options.clear()
    by_slot.clear()
    note=""
    for part:Node3D in station.item.get_children():
        var key:String=part.get_meta("owner_slot","")
        if key not in Art.Rules.PAINTABLE or not E.surfaces(part):continue
        if not by_slot.has(key) or str(part.name)==Art.SLOT.get(key,""):by_slot[key]=part
    for s in Art.ORDER:
        if by_slot.has(s):options.append(s)
    chosen=options.duplicate()
    selected_can=0
    page.chapter.text=_t("02   /   Покраска","02   /   Painting")
    page.left_header.text=_t("Зона покраски","Paint area")
    page.panel_title.text=_t("Трафареты","Stencils")
    page.undo_bar.hide()
    page.tools.details.hide()
    page.tools.finish.hide()
    page.tools.figure.hide()
    page.tool_row.get_parent().hide()
    page.help_bar.hide()
    page.swatches.show()
    page.paint_shelf.show()
    page.lower.hide()
    page.bottom.hide()
    page.plan_box.hide()
    page.result_box.hide()
    page.tools["range"].disabled=true
    page.tools.book.disabled=true
    for btn in page.tabs.values():btn.disabled=true
    _redraw()

func close():
    if not active:return
    active=false
    if station.mode=="paint":field.reset()
    page.undo_bar.show()
    page.tools.figure.show()
    page.paint_shelf.hide()
    page.plan_box.show()
    page.result_box.show()
    page.swatches.hide()
    for empty in [page.swatches,page.paint_shelf]:U.clear(empty)
    page.left_header.text=_t("Комплект","Loadout")
    page.panel_title.text=_t("План работ","Work order")
    page.slots.clear()
    by_slot.clear()
    can_buttons.clear()
    tone_buttons.clear()
    toggles.clear()
    tiles.clear()

func _redraw():
    if not active:return
    var working:bool=field.state!=""
    if working:selected_can=field.layer
    page.stage_status.text=_t("ВЕРСТАК   /   ПОКРАСКА","WORKBENCH   /   PAINT")
    page.station_heading.text=E.label(design)
    page.stage_subtitle.text=(_t("Сторона %d / 2","Side %d / 2")%(field.side+1) if working else _scope())+"    ·    "+(_t("Эмаль","Enamel") if design=="C00" else _t("Масштаб 300 %","Scale 300%"))
    page.note_line.text=_t("Только окрашиваемые поверхности. Износ детали сохранится.","Only enamel surfaces are painted. Wear stays with each part.")
    page.shift_label.text=_t("ЛКМ  ·  Стрелки и пробел","LMB  ·  Arrows and Space") if working else _t("ЛКМ  /  выбор","LMB  /  select")
    if working and page.use_pad:page.shift_label.text=_t("Крестовина  ·  X","D-pad  ·  X")
    page.tools.leave.text=_t("Отменить","Cancel") if working else _finish_label()
    _targets(working)
    _patterns(working)
    _tray(working)
    _actions(working)
    if field.state in ["take","lift"]:page.main_button.grab_focus.call_deferred()

func steer(event:InputEvent)->bool:
    if not active or not field.state:return false
    var dir:=Vector2.ZERO
    var fired:=false
    if event is InputEventKey:
        dir={KEY_LEFT:Vector2.LEFT,KEY_UP:Vector2.UP,KEY_RIGHT:Vector2.RIGHT,KEY_DOWN:Vector2.DOWN}.get(event.keycode,Vector2.ZERO)
        fired=event.keycode==KEY_SPACE or event.physical_keycode==KEY_SPACE
    elif event is InputEventJoypadButton:
        dir={JOY_BUTTON_DPAD_LEFT:Vector2.LEFT,JOY_BUTTON_DPAD_RIGHT:Vector2.RIGHT,JOY_BUTTON_DPAD_UP:Vector2.UP,JOY_BUTTON_DPAD_DOWN:Vector2.DOWN}.get(event.button_index,Vector2.ZERO)
        fired=event.button_index==JOY_BUTTON_X
    if dir!=Vector2.ZERO and field.state in ["align","spray"]:
        if not event.is_echo():field.steer(dir,event.is_pressed())
        return true
    if fired:
        if not event.is_echo():
            if event.is_pressed() and field.state in ["take","lift"]:main()
            else:field.valve(event.is_pressed())
        return true
    return false

func _scope()->String:
    if chosen.size()==options.size():return _t("Всё оружие","Whole weapon")
    if chosen.size()==1:return _part_name(chosen[0])
    return _t("Выбрано деталей  %d","Selected parts  %d")%chosen.size()

func choose_area(s:String):
    if field.state!="":return
    note=""
    if s=="*":chosen=options.duplicate()
    elif s in options:
        if chosen.size()==options.size():chosen=[s]
        elif s in chosen:
            if chosen.size()>1:chosen.erase(s)
            else:chosen=options.duplicate()
        else:chosen.append(s)
    _redraw()

func _targets(locked:bool):
    U.clear(page.slot_box)
    toggles.clear()
    var pane:BoxContainer=page.slot_box
    page.indicator.text="%d / %d"%[chosen.size(),options.size()]
    var all:=chosen.size()==options.size()
    var b:=U.button(pane,_t("Всё оружие","Whole weapon"),choose_area.bind("*"),"selected" if all else "plain",42)
    toggles["*"]=b
    b.disabled=locked
    for s:String in options:
        var on:bool=s in chosen
        var key:=str(by_slot[s].get_meta("asset"))
        var item:=U.button(pane,"",choose_area.bind(s),"slot_on" if on and not all else "slot",54)
        toggles[s]=item
        item.size_flags_vertical=U.X
        item.disabled=locked
        if locked:item.add_theme_stylebox_override("disabled",U.style(U.Warm if on else Color.TRANSPARENT,Color.TRANSPARENT,7))
        var m:=U.margin(item,8,5)
        U.stretch(m)
        var row:=U.box(m,false,8)
        var bg:=U.panel(row,Color("#11171b"),Color.TRANSPARENT,0,6)
        bg.custom_minimum_size=Vector2(53,42)
        bg.size_flags_vertical=Control.SIZE_SHRINK_CENTER
        page.draw_card(U.pict(bg,key,50,39),s,page._chosen(s),key)
        var group:=U.box(row,true,0,true)
        group.alignment=BoxContainer.ALIGNMENT_CENTER
        U.label(group,_part_name(s),16,U.Paper if on else U.Muted,650,true)
        var actual:String=page._look().get("_finish",{}).get(s,"")
        var q:int=page._rank(s)
        U.label(group,E.label(actual.get_slice(":",0)) if actual!="" else page._state(q),14,U.Good if actual!="" else Color(Art.RARITY[q]),500,true)
        Sym.make(row,"tick" if on else "plus",U.Gold if on else U.Faint,17)
        item.tooltip_text=page._grade(q)+"  ·  "+page._state(q)
    if options.size()<4:U.gap(pane,0,0,false,true)
    var txt:=_t("Нажми на деталь, чтобы красить её отдельно. Можно выбрать несколько.","Select a part to isolate it, then add other parts.") if not locked else _t("Для смены деталей закончи рисунок или отмени его.","Finish this print to change your selection.")
    var label:=U.label(pane,txt,15,U.Muted,430,true)
    label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
    label.custom_minimum_size.y=64
    var painted:Dictionary=page.frozen.get("paint",{})
    if painted and not locked:
        U.button(pane,_t("Отменить окраску","Undo paint"),_undo,"plain",35,0,15)

func select_design(code:String):
    if not E.CANS.has(code) or field.state!="":return
    design=code
    inks=E.CANS[code].duplicate()
    selected_can=0
    note=""
    _redraw()

func _patterns(working:bool):
    U.clear(page.swatches)
    tile_preview=null
    tiles.clear()
    var pane:BoxContainer=page.swatches
    if working:
        _steps(pane)
        return
    page.panel_title.text=_t("Трафареты","Stencils")
    var first:=U.button(pane,E.label("C00"),select_design.bind("C00"),"selected" if design=="C00" else "plain",41)
    tiles.C00=first
    var pattern_grid:=GridContainer.new()
    U.put(pane,pattern_grid,0,0,true)
    pattern_grid.columns=2
    pattern_grid.add_theme_constant_override("h_separation",8)
    pattern_grid.add_theme_constant_override("v_separation",7)
    for i in range(1,13):
        var k:="C%02d"%i
        var b:=U.button(pattern_grid,"",select_design.bind(k),"card_on" if design==k else "card",55,118,14,true)
        tiles[k]=b
        var v:=U.margin(b,5,4)
        U.stretch(v)
        var content:=U.box(v,true,0)
        var tile:=TextureRect.new()
        U.put(content,tile,0,24,true,true)
        tile.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
        tile.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
        tile.texture=E.Patterns.TILES[k]
        if k==design:
            tile_preview=tile
            if inks!=E.CANS[k]:tile.material=E.swatch(E.formula(k,inks))
        tile.mouse_filter=U.NN
        U.label(content,E.label(k),14,U.Gold if design==k else U.Paper,600,true)
        b.tooltip_text=k+"   ·   "+E.label(k)+"   /   300 %"
    U.label(pane,_t("Масштаб рисунка   ·   300 %","Pattern scale   ·   300%"),15,U.Muted,450,true)

func _steps(pane:BoxContainer):
    page.panel_title.text=_t("Слои краски","Paint layers")
    var sample:=TextureRect.new()
    if design!="C00":
        U.put(pane,sample,0,96,true)
        sample.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
        sample.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
        sample.texture=E.Patterns.TILES[design]
        if inks!=E.CANS[design]:sample.material=E.swatch(E.formula(design,inks))
    else:sample.free()
    U.label(pane,E.label(design),22,U.Paper,700,true)
    U.label(pane,_scope(),16,U.Muted,500,true)
    U.gap(pane,0,6,false)
    for i in inks.size():
        var current:bool=i==field.layer
        var done:bool=i<field.layer
        var band:=U.panel(pane,U.Warm if current else U.Plate,U.Copper if current else U.Edge,10,8)
        var row:=U.box(band,false,9)
        var swatch:=U.panel(row,Color(inks[i]),Color("#ffffff3b"),0,6)
        swatch.custom_minimum_size=Vector2(31,36)
        swatch.size_flags_vertical=Control.SIZE_SHRINK_CENTER
        var text:=U.box(row,true,0,true)
        U.label(text,(_t("Основа","Base") if i==0 else _t("Трафарет %02d","Stencil %02d")%i),17,U.Gold if current else U.Paper,650,true)
        U.label(text,_t("Готово","Done") if done else (_t("Сторона %d из 2","Side %d of 2")%(field.side+1) if current else _t("Далее","Up next")),14,U.Good if done else U.Muted,450,true)
        Sym.make(row,"tick" if done else "right",U.Good if done else U.Gold if current else U.Faint,16)
    U.gap(pane,0,0,true,true)
    var tip:=U.label(pane,_t("Участки под плёнкой защищены. После снятия всех слоёв вернётся износ детали.","Covered surfaces are protected. Wear returns after the final coat."),15,U.Muted,430,true)
    tip.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
    tip.custom_minimum_size.y=72

func _tray(working:bool):
    var tray:BoxContainer=page.paint_shelf
    U.clear(tray)
    can_buttons.clear()
    tone_buttons.clear()
    var header:=U.box(tray,false,8)
    U.label(header,(_t("Баллончики","Spray cans") if not working else _t("Слой %d / %d","Layer %d / %d")%[field.layer+1,inks.size()]),21,U.Paper,700,true)
    if working:count_text=U.label(header,"",19,U.Gold,700,false,true)
    else:
        default_ink=U.button(header,_t("Исходные цвета","Stock colours"),select_design.bind(design),"ghost",28,0,14)
    var row:=U.box(tray,false,10,true,true)
    for i in inks.size():
        var chosen_can:=i==selected_can
        var b:=U.button(row,"",pick_can.bind(i),"card_on" if chosen_can else "card",110,74)
        b.disabled=working and (field.state!="take" or not chosen_can)
        if b.disabled:b.add_theme_stylebox_override("disabled",U.style(U.Warm if chosen_can else U.Plate,U.Copper if chosen_can else U.Edge,7))
        b.tooltip_text=("#"+str(inks[i])).to_upper()
        var can:=Can.new()
        can.ink=Color(inks[i])
        can.order=i+1
        b.add_child(can)
        U.stretch(can,8.)
        can.mouse_filter=U.NN
        if working and not chosen_can:can.modulate.a=.52
        can_buttons.append(b)
    U.gap(row,5,0,false)
    U.line(row,true)
    var stack:=U.box(U.margin(row,7,1,true,true),true,7,true,true)
    if working:
        stack.alignment=BoxContainer.ALIGNMENT_CENTER
        hint_text=U.label(stack,"",18,U.Paper,530,true)
        hint_text.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
        hint_text.custom_minimum_size.y=76
        track=ProgressBar.new()
        U.put(stack,track,0,10,true)
        track.show_percentage=false
        track.max_value=1.
        track.step=.0001
        track.add_theme_stylebox_override("background",U.style(U.Edge,Color.TRANSPARENT,5))
        track.add_theme_stylebox_override("fill",U.style(U.Gold,Color.TRANSPARENT,5))
        _update_pct(field.value)
    else:
        var top:=U.box(stack,false,7)
        U.label(top,_t("Цвет баллончика № %d","Can %d colour")%(selected_can+1),17,U.Paper,600,true)
        U.label(top,"#"+str(inks[selected_can]).to_upper(),15,U.Muted,650,false,true)
        var grid:=GridContainer.new()
        U.put(stack,grid,0,0,true,true)
        grid.columns=9
        grid.add_theme_constant_override("h_separation",6)
        grid.add_theme_constant_override("v_separation",6)
        for shade in E.TONES:
            var b:=U.button(grid,"",_tint.bind(shade),"card",28,24,13,true)
            tone_buttons[shade]=b
            b.size_flags_vertical=U.X
            b.tooltip_text="#"+str(shade).to_upper()
            for state in ["normal","hover","pressed","focus"]:
                var edge:Color=U.Paper if inks[selected_can]==shade or state!="normal" else Color("#ffffff28")
                var st:=U.style(Color(shade),edge,5)
                if inks[selected_can]==shade:st.set_border_width_all(3)
                b.add_theme_stylebox_override(state,st)
        var info:=_t("Можешь заменить цвет каждого слоя.","Customise each layer separately.")
        var best:=0
        for s in chosen:best=maxi(best,page._rank(s))
        if best==0:info=_t("Износ 7 полностью скрывает краску под ржавчиной.","Wear 7 hides enamel under rust.")
        elif best<=2:info=_t("На изношенных деталях видна лишь часть рисунка.","Heavy wear obscures part of the design.")
        U.label(stack,info,14,U.Gold if best==0 else U.Muted,450,true)

func _update_pct(v:float):
    if not is_instance_valid(track):return
    var p:=clampf(v/field.QUOTA,0.,1.)
    track.value=p
    count_text.text=(_t("Покрытие   %d %%","Coverage   %d %%")%roundi(100.*p))
    U.paint(count_text,U.Good if p>=1. else U.Gold)

func _actions(working:bool):
    var ok:Button=page.main_button
    var back:Button=page.sec_cmd
    back.visible=true
    ok.disabled=false
    back.disabled=false
    U.paint(page.helper,U.Muted)
    if not working:
        back.text=_finish_label()
        ok.text=_t("Взять трафарет","Take stencil")
        ok.disabled=chosen.is_empty()
        page.helper.text=_t("В этой сборке нет окрашиваемых поверхностей.","This build has no enamel surfaces.") if not options else (_t("Один цвет, две стороны.","One colour, two sides.") if inks.size()==1 else _t("Сначала основа, затем два слоя рисунка.","Base coat, then two stencil passes."))
        if note!="":
            page.helper.text=note
            U.paint(page.helper,U.Good)
        return
    var task:String=field.state
    back.text=_t("Отменить этот рисунок","Cancel this print")
    ok.disabled=task not in ["lift","take"]
    page.helper.text=_t("Для каждого слоя нужно покрыть обе стороны.","Each layer needs both sides.")
    match task:
        "loading","dry":
            ok.text=_t("Подготовка…","Preparing…")
            hint_text.text=_t("Готовим поверхность.","Preparing the surface.")
        "align":
            ok.text=_t("Совмести метки","Align the marks")
            hint_text.text=_t("Зажми ЛКМ на трафарете и совмести жёлтую метку с зелёной.","Drag the stencil until the gold mark lines up with the green one.")
        "spray":
            ok.text=_t("Покрась деталь","Spray the surface")
            hint_text.text=_t("Зажми ЛКМ и проведи баллончиком по открытым участкам. Кольцо покажет пропуски.","Hold LMB and spray over exposed areas. The ring highlights missed spots.")
        "lift":
            ok.text=_t("Снять трафарет","Lift stencil")
            hint_text.text=_t("Сними трафарет. Затем заготовка перевернётся.","Lift the stencil to turn the piece over.") if field.side==0 else _t("Сними трафарет, чтобы закрепить слой.","Lift the stencil to finish this layer.")
        "take":
            ok.text=_t("Взять баллончик %02d","Take can %02d")%(field.layer+1)
            hint_text.text=_t("Выбери подсвеченный баллончик и положи следующий трафарет.","Take the highlighted can and align the next stencil.")

func pick_can(i:int):
    if field.state=="take" and field.layer==i:field.take()
    elif field.state=="":
        selected_can=i
        _tray(false)

func _tint(hex:String):
    if field.state!="":return
    inks[selected_can]=hex
    if is_instance_valid(tile_preview):
        tile_preview.material=E.swatch(E.formula(design,inks)) if inks!=E.CANS[design] else null
    station.sound.tick("tick")
    _tray(false)

func _finish_label()->String:
    if page.practice:return _t("К осмотру","Review")
    return _t("Сохранить покраску","Save paint") if page.frozen.get("paint",{}) else _t("К сборке","Back to assembly")

func main():
    if not active:return
    match field.state:
        "":
            if chosen:field.start(chosen,E.formula(design,inks))
        "lift":field.remove_paper()
        "take":field.take()

func secondary():
    if field.state!="":
        field.reset()
        note=""
        station.reset()
        _redraw()
    else:page._review()

func _undo():
    var rewind:Array=page.frozen.get("undo",[])
    if rewind:page.frozen.paint=rewind.pop_back()
    else:page.frozen.paint={}
    note=""
    _model()
    _redraw()

func _model():
    station.preview(page._look(),page.profile if page.practice else {},{},true)
    station.reset()
    station.rx=.035
    station.ry=0.
    by_slot.clear()
    for piece:Node3D in station.item.get_children():
        var key:String=piece.get_meta("owner_slot","")
        if key in options and (not by_slot.has(key) or str(piece.name)==Art.SLOT.get(key,"")):by_slot[key]=piece

func _finished(formula:String,slots:Array):
    if not active:return
    var log:Array=page.frozen.get_or_add("undo",[])
    log.append(page.frozen.paint.duplicate())
    if log.size()>24:log.pop_front()
    for s in slots:page.frozen.paint[s]=formula
    field.reset()
    note=_t("Готово. Можно покрасить другие детали.","Done. You can paint more parts.")
    if slots.all(func(s):return page._rank(s)==0):
        note=_t("Краска нанесена. Износ 7 скрывает её под ржавчиной.","Paint applied. Wear 7 hides it under rust.")
    _model()
    selected_can=0
    _redraw()
    page.sec_cmd.grab_focus()

func _empty():
    field.reset()
    note=_t("Нет доступных для покраски участков.","No exposed enamel on this selection.")
    _redraw()
