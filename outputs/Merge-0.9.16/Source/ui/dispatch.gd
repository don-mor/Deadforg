extends "res://WorkshopMod/original/ui/dispatch.gd"
# Keep the original expedition controls, level caps, difficulty and inventory
# checks. The host chooses the actual city scene before sending the prepare command.
var _crossing:=false
var _chart:Control
var _labels:=true
var _map_button:Button

func setup(me:Dictionary,field:Dictionary,peer:int,top:int,rules:Dictionary={})->void:
    _crossing=field.get("district","")=="crossroads"
    super.setup(me,field,peer,top,rules)

func _map(arena:String)->void:
    if player!=1 or _field.phase!="garage":return
    _crossing=arena=="crossroads"
    var key:="city" if _crossing else arena
    if key==location:
        _draw_card()
    else:
        super._map(key)
    var button:=card.find_child("Map_"+arena,true,false) as Button
    if button:button.grab_focus()

func _depart()->void:
    submit.emit("prepare",{"serial":_field.serial,"engineer":engineer,"level":chosen,"location":"city","secret":secret,"district":"crossroads"})

func _draw_card()->void:
    var idle:bool=_field.phase=="garage"
    if not idle:_crossing=_field.get("district","")=="crossroads"
    if not idle and _chart:_close_chart()
    var old_focus:=get_viewport().gui_get_focus_owner()
    var refocus:=str(old_focus.name) if old_focus and old_focus.name.begins_with("Map_") else ""
    super._draw_card()
    var old:=card.find_child("Map_city",true,false) as Button
    if not old:return
    var use:=_crossing and location=="city"
    var maps:=old.get_parent()
    if use:
        var ordinal:=old.get_index()
        maps.remove_child(old)
        old.queue_free()
        var normal:=Kit.button(maps,tr("arena_city"),_map.bind("city"),false,42)
        normal.name="Map_city"
        normal.size_flags_horizontal=SIZE_EXPAND_FILL
        normal.disabled=not (idle and player==1)
        maps.move_child(normal,ordinal)
    var district:=Kit.button(maps,tr("arena_crossroads"),_map.bind("crossroads"),use,42)
    district.name="Map_crossroads"
    district.size_flags_horizontal=SIZE_EXPAND_FILL
    district.disabled=not (idle and player==1)
    if _crossing and district.disabled:district.add_theme_color_override("font_disabled_color",Kit.AMBER)
    maps.move_child(district,1)
    maps.add_theme_constant_override("separation",8)
    for b in maps.get_children():
        b.add_theme_font_size_override("font_size",17)
        for state in ["normal","hover","pressed","disabled"]:
            var style:=b.get_theme_stylebox(state).duplicate() as StyleBoxFlat
            style.content_margin_left=11
            style.content_margin_right=11
            style.content_margin_top=7
            style.content_margin_bottom=7
            b.add_theme_stylebox_override(state,style)
    if refocus and not _plan and not _chart:
        var target:=card.find_child(refocus,true,false) as Button
        if target and not target.disabled:target.grab_focus()
    if not use:return
    var detail:=card.get_child(maps.get_index()+1) as Label
    if detail:
        detail.text=tr("arena_detail_crossroads")
        var ordinal:=detail.get_index()
        var strip:=Kit.row(card,10)
        card.move_child(strip,ordinal)
        detail.reparent(strip)
        detail.size_flags_horizontal=SIZE_EXPAND_FILL
        detail.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
        _map_button=Kit.button(strip,tr("crossroads_plan"),_open_chart,false,31)
        _map_button.add_theme_font_size_override("font_size",16)
        _map_button.name="ViewDistrict"
    if idle and player==1:
        var launch:=card.find_child("Deploy",true,false) as Button
        launch.text=tr("arena_deploy_crossroads")
        for conn in launch.pressed.get_connections():
            if conn.callable.get_object()==self:launch.pressed.disconnect(conn.callable)
        launch.pressed.connect(_depart)

func results(data:Dictionary,peer:int)->void:
    _close_chart()
    if data.get("district","")=="crossroads":
        data=data.duplicate()
        data.location=data.district
    super.results(data,peer)

func _close_chart()->void:
    if not _chart:return
    _chart.queue_free()
    _chart=null
    _panel.show()
    if is_instance_valid(_map_button) and _map_button.is_inside_tree():_map_button.grab_focus()

func _open_chart()->void:
    if _chart:return
    _panel.hide()
    var view:=ColorRect.new()
    view.name="DistrictMap"
    _chart=view
    view.color=Color("050a0ff7")
    add_child(view)
    Kit.fill(view)
    var middle:=CenterContainer.new()
    view.add_child(middle)
    Kit.fill(middle)
    var sheet:=Kit.column(Kit.panel(middle,Kit.INK,Kit.LINE,18),12)
    var title:=Kit.row(sheet,12)
    Kit.label(title,tr("arena_crossroads").to_upper(),23,Kit.AMBER,true)
    Kit.label(title," /  "+tr("arena_city"),19,Kit.PAPER,true)
    Kit.space(title)
    var labels:=preload("res://Crossroads/Landmarks.gd").new()
    labels.visible=_labels
    labels.name="Landmarks"
    var toggle:=Kit.button(title,tr("crossroads_hide" if _labels else "crossroads_show"),func():
        _labels=not _labels
        labels.visible=_labels
        var btn:=title.find_child("Labels",false,false) as Button
        btn.text=tr("crossroads_hide" if _labels else "crossroads_show"),false,36)
    toggle.name="Labels"
    toggle.add_theme_font_size_override("font_size",17)
    var close:=Kit.button(title,tr("back"),_close_chart,false,36)
    close.name="CloseMap"
    close.add_theme_font_size_override("font_size",17)
    var im:=TextureRect.new()
    sheet.add_child(im)
    im.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
    im.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
    var p:="res://Crossroads/Overview.res"
    if ResourceLoader.exists(p):im.texture=load(p)
    im.add_child(labels)
    var resize:=func():
        var s:=minf((size.y-154.)/9.,(size.x-112.)/16.)
        im.custom_minimum_size=Vector2(16,9)*maxf(s,10)
    view.resized.connect(resize)
    resize.call()
    Kit.label(sheet,tr("crossroads_legend"),17,Kit.PAPER)
    close.grab_focus()
    for pair in [[close,toggle],[toggle,close]]:
        var opposite:NodePath=pair[1].get_path()
        pair[0].focus_next=opposite
        pair[0].focus_previous=opposite
        pair[0].focus_neighbor_left=opposite
        pair[0].focus_neighbor_right=opposite
        pair[0].focus_neighbor_top=opposite
        pair[0].focus_neighbor_bottom=opposite

func _input(event:InputEvent)->void:
    if not _chart:return
    if Kit.back_event(event):
        _close_chart()
        get_viewport().set_input_as_handled()
