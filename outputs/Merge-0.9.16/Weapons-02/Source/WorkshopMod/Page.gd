extends "res://WorkshopMod/Worktop.gd"
signal leave
signal ask_range
signal preview_update(kit:Dictionary)
signal noise(key:String)
signal request(action:String,payload:Dictionary)
const KitRef=Art.Cat
const LIMIT:=4
const PaintDesk=preload("res://WorkshopMod/PaintDesk.gd")
var painter:=PaintDesk.new()
var thumbs:=preload("res://WorkshopMod/Thumbnails.gd").new()
var record:Dictionary
var draft:Dictionary
var equipped:Dictionary
var blocked:Dictionary
var memo:Dictionary
var index:={}
var profile:=Art.PRACTICE.duplicate()
var style:={}
var irons:={}
var focus_slot:="base"
var practice:=false
var page:=0
var history:=[]
var held_commit:=false
var pending:=""
var stage:="edit"
var plan:=[]
var number:=0
var title:=""
var frozen:={}
var wait_since:=0
var slots:={}
var cards:=[]
var previous:={}
var edit_field:LineEdit
var good_feedback:=false
var feedback_msg:=""
var feedback_clock:=0.0
var badge_text:=""
var grip_held:=false
var use_pad:=false
var can_submit:=false
var applied:=false
var open_confirm:=""
var standalone:=false

func setup(member:Dictionary, context:Dictionary):
    memo=context.get_or_add("wb_v1",{})
    focus_slot=memo.get("focus","base")
    if not SLOTS.has(focus_slot):focus_slot="base"
    profile=memo.get("practice",Art.PRACTICE).duplicate()
    style=memo.get("style_v2",{}).duplicate(true)
    _build()
    add_child(thumbs)
    add_child(painter)
    painter.bind(self)
    var game:Node=get_parent()
    while game and not game.has_method("_station"):
        game=game.get_parent()
    if game and "local" in game and game.local and game.local.avatar:
        station.appearance=game.local.avatar.appearance.duplicate(true)
    station.finished.connect(_advance)
    station.activity.connect(_activity)
    get_window().focus_exited.connect(_release_assist)
    sync(member,context.get("reserved",{}),true)

func _release_assist():
    grip_held=false
    station.cancel_input()

func _has_conflict(desired:Dictionary)->bool:
    for s in desired:
        var item:Dictionary=record.inventory.get(desired[s],{})
        if item.is_empty() or not Work.available_for_fitting(item,blocked):return true
        if Gear.DATA.models.get(item.model,{}).get("slot","")!=s:return true
    return false

func _mounted(desired:Dictionary)->bool:
    for id in desired.values():
        if record.inventory.get(id,{}).get("location","")=="rack":return true
    return false

func sync(member:Dictionary, reserved:Dictionary, first:=false):
    if not first and member.get("revision",-1)==record.get("revision",-1) and blocked==reserved:return
    var old:=draft.duplicate()
    var before:=equipped.duplicate()
    var was:=pending
    var stable:=not first and not practice and stage in ["work","paint","review"] and was=="" and Work.build_name(record,false)==Work.build_name(member,false)
    if stable:
        for uid in old.values():
            if record.inventory.get(uid)!=member.inventory.get(uid):
                stable=false
                break
    record=member.duplicate(true)
    equipped=Work.kit(record,false)
    blocked=reserved.duplicate()
    index.clear()
    for s in Art.ORDER:index[s]=[]
    for item:Dictionary in record.inventory.values():
        if not Work.available_for_fitting(item,blocked):continue
        var slot:String=Gear.DATA.models.get(item.model,{}).get("slot","")
        if index.has(slot):index[slot].append(item.id)
    for s in index:
        index[s].sort_custom(func(a,b):
            var x:Dictionary=record.inventory[a]
            var y:Dictionary=record.inventory[b]
            if x.rarity!=y.rarity:return x.rarity>y.rarity
            return x.quality>y.quality if x.quality!=y.quality else str(a)<str(b))
    var new_slot:=first or before!=equipped or _has_conflict(old)
    # Shop deliveries and unrelated rewards should not throw away a half-finished weld.
    if stable and not new_slot and not frozen.is_empty():
        frozen.revision=record.revision
        _save_memo()
        return
    if first:
        draft=equipped.duplicate()
        title=Work.build_name(record,false)
        if draft.is_empty():
            # A fresh character sees a real, editable proposal drawn from their own inventory.
            for s in Art.ORDER:
                for uid:String in index[s]:
                    if record.inventory[uid].location!="rack":
                        draft[s]=uid
                        if s!="barrel" or record.inventory[uid].model=="straight_barrel":break
        if memo.get("revision",-1)==record.revision and memo.has("kit") and not _has_conflict(memo.kit):
            draft=memo.kit.duplicate()
            title=memo.get("title",title)
            irons=memo.get("irons",{}).duplicate()
    elif was=="assemble" and equipped==frozen.get("kit",{}) and record.revision>frozen.get("revision",-1) and Work.build_name(record,false)==(frozen.title.strip_edges() if equipped else ""):
        var kept:=Gear.PaintLocker.commit(equipped,frozen.get("paint",{}))
        pending=""
        draft=equipped.duplicate()
        title=Work.build_name(record,false)
        var saved_iron:=true
        if frozen.get("iron","") and not equipped.has("sight") and equipped.has("base"):
            saved_iron=Gear.IronLocker.commit(equipped.base,_receiver(),frozen.iron)
            # The normal inventory sync may have reached the hands before the cosmetic commit.
            var game:Node=get_parent()
            while game and not game.has_method("_station"):game=game.get_parent()
            if game and "hands" in game and is_instance_valid(game.hands):
                game.hands.equip(member)
        irons.clear()
        frozen={}
        history.clear()
        stage="success"
        station.end_sequence()
        if kept:_notice(tr2("Оружие сохранено и экипировано.","Weapon saved and equipped.") if equipped else tr2("Детали на складе.","Parts returned to storage."),true)
        else:_notice(tr2("Не удалось записать краску на диск. Сборка сохранена.","Unable to save paint locally. Loadout equipped."))
        if not saved_iron:_notice(tr2("Сборка готова. Не удалось сохранить тип целика на диск.","Loadout equipped. Could not save the iron sight locally."))
        applied=kept and saved_iron
    else:
        pending=""
        if new_slot:
            draft=equipped.duplicate()
            irons.clear()
            title=Work.build_name(record,false)
            history.clear()
        if not practice and stage in ["work","paint","review","waiting"]:
            painter.close()
            frozen={}
            station.end_sequence()
            stage="edit"
            _notice(tr2("Инвентарь изменился. Проверь детали.","Inventory changed. Check your parts."),false)
    if not first and not practice:close_sheet()
    if first or (not practice and stage!="work"):_display(first)
    if first: _focus_slot.call_deferred()

func _focus_slot():
    if is_inside_tree() and not modal and slots.has(focus_slot) and stage=="edit" and not slots[focus_slot].disabled:
        slots[focus_slot].grab_focus()

func _save_memo():
    memo.merge({"focus":focus_slot,"revision":record.revision,"kit":draft.duplicate(),"title":title,
        "practice":profile.duplicate(),"style_v2":style.duplicate(true),"irons":irons.duplicate()},true)

func _receiver()->String:
    return Art.code(record.inventory.get(draft.get("base",""),{}).get("model",""))

func _mechanical(saved:=false)->String:
    if practice or draft.has("sight") or not _rail_ok():return ""
    var code:=_receiver()
    if not saved and irons.has(draft.base):return Art.Iron.valid(code,irons[draft.base])
    return Gear.IronLocker.find(draft.base,code)

func _schedule()->Array:
    if practice:
        var tasks:=[]
        for s:String in Art.ACTIONS:
            if _chosen(s)!="" and (s!="sight" or _rail_ok()):tasks.append(s)
        return tasks
    var todo:=[]
    for s:String in Art.ACTIONS:
        if s=="sight" and _mechanical():
            if equipped.has(s) or draft.get("base")!=equipped.get("base") or draft.get("barrel")!=equipped.get("barrel") or _mechanical()!=_mechanical(true):
                todo.append(s)
            continue
        if not draft.has(s):continue
        if draft.get(s)!=equipped.get(s) or draft.get("base")!=equipped.get("base") or (s=="muzzle" and draft.get("barrel")!=equipped.get("barrel")):todo.append(s)
    return todo

func _invalid()->String:
    if practice:
        if not _chosen("base") or not _chosen("barrel"):return tr("gear_core")
        return "" if _chosen("grip") else tr("gear_grip")
    if draft.has("sight") and not _rail_ok():return tr2("Для прицела нужна коробка АК или М4.","Sights require an AK or M4 receiver.")
    if _has_conflict(draft):return tr2("Часть деталей недоступна. Обнови подбор.","Some parts are unavailable. Revise your selection.")
    if draft.is_empty():
        return tr2("Сначала выбери ствольную коробку.","Select a receiver to begin.") if equipped.is_empty() else ""
    if not draft.has("base"):return tr2("Выбери ствольную коробку.","Select a receiver.")
    if not draft.has("barrel"):return tr2("Выбери ствол для этой сборки.","Select a barrel for this loadout.")
    if not draft.has("grip"):return tr2("Установи пистолетную рукоятку.","Fit a pistol grip.")
    return ""

func _is_same()->bool:
    return not practice and draft==equipped and _mechanical()==_mechanical(true) and (draft.is_empty() or title==Work.build_name(record,false))

func _rail_ok()->bool:
    if practice:return Art.Rules.rail(profile.get("receivers",""))
    return Art.Rules.rail(record.inventory.get(draft.get("base",""),{}).get("model",""))

func _rank(slot:String,uid:String="")->int:
    if uid=="":uid=_chosen(slot)
    if practice:return style.get("grades",{}).get(uid,{"base":5,"stock":6,"barrel":5,"magazine":4,"grip":5,"sight":7,"muzzle":6}.get(slot,5))
    if Art.Iron.is_iron(uid):uid=draft.get("base","")
    return record.inventory.get(uid,{}).get("rarity",0)

func _grade(q:int)->String:
    var name1:=tr("market_r"+str(q))
    if name1.begins_with("market_"):
        return tr2(["Обычная","Необычная","Редкая","Эпическая","Легендарная","Мифическая","Божественная","Абсолютная"][q],["Common","Uncommon","Rare","Epic","Legendary","Mythic","Divine","Absolute"][q])
    return name1

func _state(q:int)->String:
    var sequence:=["Perfect paint","Light scratches","Worn edges","Chipping","Bare metal","Deep corrosion","Paint remnants","Rusted scrap"]
    var level:=Art.Rules.wear(q)
    return tr2(Art.Finish.Wear.NAMES[level],sequence[level])

func _look()->Dictionary:
    var look:Dictionary
    if practice:
        look=Art.TEST_LOOK.duplicate(true)
        var finishes:={}
        for s in Art.SLOT:
            if not _chosen(s):
                look.erase(s)
                continue
            look._rarity[s]=_rank(s)
            var paint:String=style.get("paint",{}).get(_chosen(s),"")
            if paint:finishes[s]=paint
        if finishes:look._finish=finishes
    else:
        look=Gear.appearance(Work.project(record,draft))
        if _mechanical():look._iron=_mechanical()
    if frozen.get("paint",{}):
        look.get_or_add("_finish",{}).merge(frozen.paint,true)
    return look

func _cards_for(s:String)->Array:
    if s=="sight" and not _rail_ok():return []
    if practice:
        if s=="charm":return []
        var v:=[]
        for key:String in KitRef.MODULES:
            if KitRef.MODULES[key].slot==Art.SLOT[s]:v.append(key)
        return v
    var available:Array=index.get(s,[]).duplicate()
    if s=="sight":
        var first:=Art.Iron.standard(_receiver())
        var other:="UNI-SGT-B11" if first=="UNI-SGT-A11" else "UNI-SGT-A11"
        available.push_front(other)
        available.push_front(first)
        for id:String in Art.Iron.HEIGHT:
            if id!=first and id!=other:available.append(id)
    return available

func _chosen(s:String)->String:
    if practice:return profile.get(Art.SLOT.get(s,""),"")
    if s=="sight" and not draft.has(s):return _mechanical()
    return draft.get(s,"")

func _name_of(uid:String)->String:
    if not uid:return ""
    if Art.Iron.is_iron(uid):return KitRef.MODULES[uid].title.get_slice(" · ",1)
    if practice:return KitRef.MODULES[uid].title
    var it:Dictionary=record.inventory[uid]
    return it.get("alias",Gear.label(it.model))

func _art_of(uid:String)->String:
    if not uid:return ""
    if practice or Art.Iron.is_iron(uid):return uid
    var it:Dictionary=record.inventory[uid]
    if it.model in ["coin","wolf"]:return it.model
    var f:="M4"
    if draft.has("base"):
        f=Art.code(record.inventory[draft.base].model).get_slice("-",0)
    return Art.code(it.model,it.rarity,f)

func draw_card(image:TextureRect,slot:String,uid:String,code:String):
    if slot not in Art.Rules.PAINTABLE or uid.is_empty():return
    if not practice and Art.Iron.is_iron(uid):
        uid=draft.get("base","")
        slot="base"
    var recipe:String=style.get("paint",{}).get(uid,"") if practice else Gear.PaintLocker.find(uid)
    if uid==_chosen(slot):recipe=frozen.get("paint",{}).get(slot,recipe)
    thumbs.request(image,code,_rank(slot,uid),recipe)

func _active()->String:
    return plan[number] if stage=="work" and number<plan.size() else ""

func _display(first:=false):
    if painter.active and stage!="paint":painter.close()
    if stage=="paint":return
    chapter.text=tr2("01   /   Сборка","01   /   Assembly") if stage in ["work","edit"] else (tr2("Готово","Complete") if stage=="success" else tr2("Осмотр","Review"))
    if not Art.Rules.rail(profile.get("receivers","")):profile.erase("sights")
    elif not profile.get("sights",""):profile.sights=Art.Iron.standard(profile.receivers)
    if not Art.Rules.fits(record,draft):draft.erase("sight")
    var look:=_look()
    if stage!="work":
        if not (look.has("base") and look.has("barrel")):station.show_figure(false)
        station.preview(look,profile if practice else {},{},first)
    if stage!="edit" or focus_slot!="sight":station.check_sights(false)
    tools.leave.text=tr2("Закрыть","Close") if stage in ["edit","success"] and not station.checking else tr2("Назад","Back")
    tools.eye.visible=stage=="edit" and focus_slot=="sight" and station.can_check()
    tools.eye.text=tr2("К оружию","Weapon view") if station.checking else tr2("Прицелиться","Aim down sights")
    U.decorate(tools.eye,"selected" if station.checking else "plain",15)
    tools.rotate.visible=not station.checking
    if stage=="edit":plan=_schedule()
    if stage!="work":station.show_joints(plan if stage=="edit" else [])
    _save_memo()
    var fixed:=stage!="edit"
    var locked:=fixed or not pending.is_empty()
    for code in tabs:
        U.decorate(tabs[code],"selected" if (code=="practice")==practice else "ghost")
        tabs[code].disabled=locked
    tools.book.disabled=practice or locked
    tools["range"].disabled=practice or (locked and stage!="success") or not _is_same() or not equipped.has("base")
    tools["range"].tooltip_text=tr2("Доступен после установки комплекта","Available after equipping your loadout") if tools["range"].disabled else ""
    tools.leave.disabled=pending!=""
    tools["more"].disabled=locked
    tools["step_back"].disabled=locked or history.is_empty()
    tools.suggest.disabled=locked
    tools.suggest.text=tr2("Случайный вид","Random set") if practice else tr2("Подобрать","Suggest")
    tools.finish.visible=(practice and not fixed and _chosen(focus_slot)!="") or (stage=="review" and look.has("base"))
    tools.finish.text=tr2("К покраске","Back to paint") if stage=="review" else tr2("Редкость детали","Part rarity")
    tools.figure.disabled=not (look.has("base") and look.has("barrel"))
    tools.figure.text=tr2("Только оружие","Weapon only") if station.on_character else tr2("На персонаже","On player")
    U.decorate(tools.figure,"selected" if station.on_character else "plain",15)
    tools.details.visible=not practice
    tools.details.disabled=locked
    tool_row.get_parent().visible=stage!="work"
    help_bar.visible=stage!="work"
    if stage!="work":
        stage_status.text=tr2("ТРЕНИРОВКА","PRACTICE") if practice else tr2("ПРИМЕРКА","PREVIEW")
        if stage=="waiting":stage_status.text=tr2("СОХРАНЕНИЕ","SAVING")
        elif stage in ["review","success"]:stage_status.text=tr2("СОХРАНЕНО","SAVED") if stage=="success" else tr2("ОСМОТР","REVIEW")
        station_heading.text=(_name_of(_chosen("base")) if (practice or title=="") else title) if look.has("base") else tr2("Нет основы","No receiver")
        stage_subtitle.text=profile.get("receivers","") if practice else ""
        if not practice and look.has("base"):
            var frame:Dictionary=Gear.DATA.models[look.base]
            var mode:String=Gear.mode_label(frame.mode) if draft.has("magazine") else tr2("Один патрон","Single round")
            stage_subtitle.text=(Gear.label(look.base) if title or station_heading.text!=Gear.label(look.base) else _ammo_note(frame))+"   /   "+mode
        if station.checking:
            var ring:=_chosen("sight") in Art.Iron.RING
            stage_status.text=tr2("ПРОВЕРКА ПРИЦЕЛА","SIGHT PREVIEW")
            station_heading.text=_name_of(_chosen("sight"))
            stage_subtitle.text=tr2("Кольцевой целик","Aperture") if ring else tr2("Открытый целик","Open notch")
    else:
        stage_status.text=tr2("ОПЕРАЦИЯ  %02d / %02d","STEP  %02d / %02d")%[number+1,plan.size()]
        station_heading.text=pair(JOBS[_active()])
        stage_subtitle.text=""
    _draw_slots(locked)
    _draw_plan()
    _stats()
    _bottom()
    _action_bar()
    if not practice and stage=="edit" and not first and pending=="":preview_update.emit(draft.duplicate())

func _draw_slots(locked:bool):
    U.clear(slot_box)
    slots.clear()
    indicator.text=("%d / %d"%[profile.size(),7]) if practice else "%d / 8"%(draft.size()+int(_mechanical()!=""))
    for s:String in Art.ORDER:
        if practice and s=="charm":continue
        var selected:=(_active() if stage=="work" else (focus_slot if stage=="edit" else ""))==s
        var uid:=_chosen(s)
        var has:=uid!=""
        var b:=U.button(slot_box,"",select.bind(s),"slot_on" if selected else "slot",58)
        b.name="Slot_"+s
        b.size_flags_vertical=U.X
        var blocked_sight:=s=="sight" and not _rail_ok()
        b.disabled=locked or blocked_sight
        if locked or blocked_sight:
            b.add_theme_stylebox_override("disabled",U.style(U.Warm if selected else Color.TRANSPARENT,U.Gold if selected else Color.TRANSPARENT,8))
        slots[s]=b
        var margin:=U.margin(b,9,5)
        U.stretch(margin)
        var row:=U.box(margin,false,10)
        var bg:=U.panel(row,Color("#12171c") if not selected else Color("#241f18"),Color.TRANSPARENT,0,6)
        bg.custom_minimum_size=Vector2(67,44)
        bg.size_flags_vertical=SIZE_SHRINK_CENTER
        if has:
            var model_id:String=_art_of(uid)
            var icon:=U.pict(bg,model_id,61,40)
            draw_card(icon,s,uid,model_id)
        else:
            var cc:=CenterContainer.new()
            U.put(bg,cc)
            cc.mouse_filter=U.NN
            Sym.make(cc,"plus",U.Faint,23)
        var v:=U.box(row,true,1,true)
        v.alignment=BoxContainer.ALIGNMENT_CENTER
        U.label(v,pair(SLOTS[s]),16 if s=="base" else 17,U.Gold if selected else U.Paper,650,true)
        var empty:=tr2("Выбрать","Choose") if index[s].size()>0 else tr2("Нет на складе","Not in storage")
        var color:=U.Muted if not has else Color(Art.RARITY[_rank(s,uid)])
        var desc:=_name_of(uid) if has else empty
        if not has and s in Art.Rules.REQUIRED:desc=tr2("Обязательно","Required")
        if not has and s=="magazine":desc=tr2("Без магазина · 1 патрон","Single round")
        if blocked_sight:desc=tr2("Только АК и М4","AK and M4 only")
        U.label(v,desc,15,color if has else (U.Gold if s in Art.Rules.REQUIRED else U.Faint),450,true)
        var count:=_cards_for(s).size()
        var state:=Sym.make(row,"tick" if stage in ["review","success"] and has else "right",U.Gold if selected else U.Faint,15)
        state.visible=selected or (has and locked)
        b.tooltip_text=pair(SLOTS[s])+"  /  "+desc
        if has:
            var rank:=_rank(s,uid)
            b.tooltip_text+="\n"+_grade(rank)+"  ·  "+_state(rank)
            if not practice and s in ["base","stock","grip","barrel","magazine","muzzle"]:b.tooltip_text+=_card_stats(s,uid)
        elif not blocked_sight:b.tooltip_text+="   ·   "+str(count)

func _bottom():
    var mid:=stage in ["work","review","waiting","success"]
    lower.visible=not mid
    bottom.visible=mid
    operation_slider.visible=stage=="work"
    if stage=="work":
        operation_title.text=tr2("Ход работы","Progress")
        operation_note.text=pair(HOW[_active()])
        space_hint.get_parent().visible=true
        var weld:=_active() in ["barrel","stock"]
        space_hint.get_parent().get_child(0).get_child(0).text=("  ←  →  " if weld else ("  X  " if use_pad else tr2(" ПРОБЕЛ "," SPACE ")))
        space_hint.text=tr2("Можно удерживать стрелку в сторону активной метки.","Hold the arrow key on the active side.") if weld else tr2("Нажимай для движения по шагам.","Tap repeatedly to advance in steps.")
        _activity(station.progress)
    elif mid:
        operation_number.text="✓"
        U.paint(operation_number,U.Good)
        operation_title.text=tr2("Все операции выполнены","Work complete")
        if stage=="waiting":operation_title.text=tr2("Проверка комплекта","Checking loadout")
        elif stage=="success":operation_title.text=tr2("Готово к бою","Ready for action") if not draft.is_empty() else tr2("Детали сняты","Parts detached")
        operation_note.text=tr2("Тренировка не меняет твой инвентарь.","Practice leaves your inventory untouched.") if practice else tr2("Повтори сохранение или вернись к выбору деталей.","Retry saving or return to part selection.")
        if draft.is_empty() and not practice:operation_note.text=tr2("Все детали вернутся на склад.","All parts will return to storage.")
        if stage=="success":operation_note.text=tr2("Уже в руках. Можно выйти, покрасить оружие или проверить его на полигоне.","Equipped. Leave, paint your weapon or try it at the range.") if equipped else tr2("Можно начать новую сборку.","You can start another build.")
        if stage=="waiting":operation_note.text=tr2("Ждём подтверждения от игры.","Waiting for the game to confirm the changes.")
        space_hint.get_parent().visible=false
    else:_shelf_cards()
    shift_label.text=tr2("ЛКМ  /  удерживать","LMB  /  hold") if stage=="work" else tr2("Колесо  /  масштаб","Scroll  /  zoom")
    if use_pad:shift_label.text=tr2("X  /  шаг","X  /  step") if stage=="work" else tr2("LB  RB  /  набор","LB  RB  /  page")
    note_line.text=tr2("ЛКМ  /  инструмент","LMB  /  use tool") if stage=="work" else tr2("Перетащи модель, чтобы повернуть её","Drag the model to rotate")
    if station.checking:note_line.text=tr2("Перетаскивай мишень. Двойной щелчок вернёт её в центр.","Drag the target. Double-click to center it.")
    if practice:note_line.text+="     ·     "+tr2("Тренировка без расхода предметов","Practice consumes no items")

func _shelf_cards():
    U.clear(card_row)
    cards=[]
    var ids:=_cards_for(focus_slot)
    var active:=_chosen(focus_slot)
    var count:=ids.size()
    if not practice and active!="" and focus_slot!="sight":ids.append("")
    var pages:=maxi(1,ceili(float(ids.size())/LIMIT))
    page=clampi(page,0,pages-1)
    paging.visible=pages>1
    page_num.text="%d / %d"%[page+1,pages]
    parts_title.text=pair(SLOTS[focus_slot])+"   ·   "+str(count)
    var shown:=ids.slice(page*LIMIT,(page+1)*LIMIT)
    if shown.size()==0:
        var wrap:=U.panel(card_row,U.Plate,Color.TRANSPARENT,17,8,true,true)
        var msg:=U.box(wrap,true,6)
        msg.alignment=BoxContainer.ALIGNMENT_CENTER
        if focus_slot=="sight" and not _rail_ok():
            U.label(msg,tr2("Нет планки для прицела","No sight rail"),20,U.Paper,650,true)
            U.label(msg,tr2("Прицелы доступны на коробках АК и М4.","Sights are available on AK and M4 receivers."),17,U.Muted,400,true)
            return
        if focus_slot=="grip" and draft.has("base"):
            U.label(msg,tr2("Нужна пистолетная рукоятка","Pistol grip required"),20,U.Paper,650,true)
            U.label(msg,tr2("Освободи рукоятку в инвентаре или купи её в магазине.","Free up a grip in your inventory or buy one in the shop."),17,U.Muted,400,true)
            return
        U.label(msg,tr2("Пока нет подходящих деталей","No available parts yet"),20,U.Paper,650,true)
        U.label(msg,tr2("Загляни в магазин или попробуй этот этап на тренировке.","Visit the shop or try this step in practice."),17,U.Muted,400,true)
        return
    for id:String in shown:
        var sel:=id==active and id!=""
        var btn:=U.button(card_row,"",choose.bind(id),"card_on" if sel else "card",104,88,16,true)
        btn.name="Pick"+str(cards.size())
        cards.append(btn)
        var inset:=U.margin(btn,10,8)
        U.stretch(inset)
        var box:=U.box(inset,true,1,true,true)
        if id=="":
            var center:=CenterContainer.new()
            center.mouse_filter=U.NN
            U.put(box,center,0,0,true,true)
            Sym.make(center,"minus",U.Muted,28)
            var label:=U.label(box,tr2("Снять","Remove"),17,U.Muted,600,true)
            label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
            U.gap(box,0,19,false)
            btn.tooltip_text=tr2("Убрать из примерки","Remove from preview")+_card_stats(focus_slot,"")
            continue
        var frame:=Control.new()
        U.put(box,frame,0,44,true,true)
        frame.mouse_filter=U.NN
        var model_id:=_art_of(id)
        var image:=U.pict(frame,model_id,0,0)
        draw_card(image,focus_slot,id,model_id)
        U.stretch(image,2)
        if sel:
            var point:=Sym.make(frame,"tick",U.Gold,21)
            point.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
            point.position.x-=2
        var cap:=_name_of(id)
        if practice and focus_slot!="base":cap=cap.get_slice(" · ",1) if " · " in cap else cap
        U.label(box,cap,16,U.Paper,650,true)
        var rank:=_rank(focus_slot,id)
        var sub:=_grade(rank)
        if Art.Iron.is_iron(id):
            sub=tr2("Кольцевой целик","Aperture") if id in Art.Iron.RING else tr2("Открытый целик","Open notch")
        elif focus_slot=="sight":sub=tr2("Коллиматор","Reflex")
        U.label(box,sub,14,Color(Art.RARITY[rank]),600,true)
        var state:=_state(rank)
        if not practice and Art.Iron.is_iron(id):state=tr2("Штатный","Standard") if id==Art.Iron.standard(_receiver()) else tr2("Механика","Iron sights")
        U.label(box,state,14,U.Muted,460,true)
        btn.tooltip_text=_name_of(id)+"\n"+sub+"  ·  "+_state(rank)+"\n"+(tr2("Износ %d из 7","Wear %d of 7")%Art.Rules.wear(rank))
        if Art.Iron.is_iron(id):
            btn.tooltip_text+="\n"+tr2("Целик и мушка. Без увеличения.","Rear and front sights. No magnification.")
        elif not practice:
            var it:Dictionary=record.inventory[id]
            btn.tooltip_text+="\n"+(tr2("Качество %d%%","Quality %d%%")%it.quality)
            if it.location=="rack":btn.tooltip_text+="   ·   "+tr2("Со стойки","From rack")
            btn.tooltip_text+=_card_stats(focus_slot,id)
        else:btn.tooltip_text+="\n"+id
    for i in LIMIT-shown.size():U.gap(card_row,88,0,true)


func _draw_plan():
    U.clear(plan_box)
    var planned:=_schedule()
    if stage!="edit":planned=plan
    var current:=_active()
    for s:String in Art.ACTIONS:
        var k:=planned.find(s)
        var active:=current==s
        var present:=_chosen(s)!=""
        var ready:=present and (k<0 or (k<number and stage!="edit") or stage in ["review","waiting","success"])
        var color:=U.Good if ready else (U.Gold if active or k>=0 else U.Faint)
        var panel:=U.panel(plan_box,U.Warm if active else Color.TRANSPARENT,U.Copper if active else Color.TRANSPARENT,4,7)
        panel.custom_minimum_size.y=39
        var row:=U.box(panel,false,8)
        var mark:=U.panel(row,Color("#202b2b") if ready else (Color("#352d23") if k>=0 else U.Plate),Color.TRANSPARENT,5,7)
        mark.size_flags_vertical=SIZE_SHRINK_CENTER
        Sym.make(mark,"tick" if ready else FX[s],color,18)
        var v:=U.box(row,true,0,true)
        v.alignment=BoxContainer.ALIGNMENT_CENTER
        U.label(v,pair(JOBS[s]),16,U.Paper if present else U.Faint,600,true)
        var detail:=tr2("Нет детали","Empty")
        if ready:detail=tr2("Готово","Done")
        elif active:detail=tr2("В работе","In progress")
        elif k>=0:detail=tr2("К выполнению","Queued")
        elif not practice and equipped.has(s):detail=tr2("Будет снято","To remove")
        panel.tooltip_text=detail
        U.label(row,"%02d"%(k+1) if k>=0 and not ready else ("✓" if ready else "—"),16,color,600,false,true)

func _ammo_note(frame:Dictionary)->String:
    match frame.profile:
        "single":return tr2("Прямое попадание","Direct hit")
        "scatter":return tr2("Веер дроби","Close-range spread")
        "bolt":return tr2("Пробивает цель","Piercing shaft")
        "stun":return tr2("Цепной разряд","Chain lightning")
        "plasma":return tr2("Взрыв по площади","Area blast")
        "acid":return tr2("Разъедает со временем","Damage over time")
        "beam":return tr2("Мгновенный луч","Instant beam")
    return Gear.profile_label(frame.profile)

func _card_stats(slot:String,uid:String)->String:
    if practice or slot not in ["base","stock","grip","barrel","magazine","muzzle"]:return ""
    if not uid and slot in Art.Rules.REQUIRED:return "\n"+tr2("Обязательно для сборки","Required to assemble")
    var trial:Dictionary=draft.duplicate()
    if uid:trial[slot]=uid
    else:trial.erase(slot)
    var lines:=PackedStringArray()
    if slot=="base":
        var frame:Dictionary=Gear.DATA.models[record.inventory[uid].model]
        lines.append(_ammo_note(frame)+"  ·  "+Gear.mode_label(frame.mode)+tr2(" с магазином"," with magazine"))
    elif slot=="barrel":
        lines.append(tr2("Тип боеприпаса задаёт коробка.","The receiver determines the ammunition."))
    elif slot=="magazine" and not uid:
        lines.append(tr2("Один выстрел до перезарядки","One shot per reload"))
    var spec:=Gear.stats(Work.project(record,trial))
    if spec.ready:
        var end:float=Art.Rules.rebound(spec).z
        lines.append(tr2("Подброс %.2f°   ·   Возврат %.2f с","Kick %.2f°   ·   Recovery %.2f s")%[spec.recoil,end])
        if slot=="magazine":
            lines.append(tr2("Ёмкость %d   ·   Перезарядка %.2f с","Capacity %d   ·   Reload %.2f s")%[spec.capacity,spec.reload])
        else:
            lines.append(tr2("Боковая отдача %.2f°   ·   Прицеливание %.2f с","Side kick %.2f°   ·   Aim %.2f s")%[spec.recoil_x,spec.aim])
    return "" if lines.is_empty() else "\n"+"\n".join(lines)

func _stats():
    U.clear(stats_box)
    if practice:
        U.label(stats_box,tr2("Учебный комплект","Practice kit"),18,U.Paper,650,true)
        var demo:=U.label(stats_box,tr2("Примеряй любые модели из библиотеки. Игра сохранит твои предметы и характеристики.","Try any parts from the library. Your inventory and stats stay the same."),16,U.Muted,400,true)
        demo.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
        demo.custom_minimum_size.y=94
        var group:=U.box(stats_box,false,8)
        group.alignment=BoxContainer.ALIGNMENT_CENTER
        for k in [1,2,3]:
            var b:=U.button(group,[tr2("АК","AK"),"M4",tr2("Дизель","Diesel")][k-1],_preset.bind(k),"plain",36,50,15,true)
            b.disabled=stage!="edit"
        return
    var ammo:=tr2("Характеристики","Stats")
    if draft.has("base"):
        var spec:Dictionary=Gear.DATA.models[record.inventory[draft.base].model]
        ammo=tr2("Боеприпас · ","Ammo · ")+Gear.profile_label(spec.profile)
    U.label(stats_box,ammo,18,U.Paper,650,true)
    var view:=Work.project(record,draft)
    var stats:=Gear.stats(view,false)
    var ref_stats:=Gear.stats(record,false)
    for entry in [["damage",tr2("Урон за выстрел","Shot damage"),1],["dps",tr2("Урон в секунду","DPS"),1],["recoil",tr2("Подброс, °","Kick, °"),2],["capacity",tr2("Боезапас","Capacity"),0],["reload",tr2("Перезарядка, с","Reload, s"),2]]:
        var r:=U.box(stats_box,false,8)
        var key:String=entry[0]
        var value:float=stats.get(key,0.)
        var old:float=ref_stats.get(key,0.)
        if key=="damage":
            value*=stats.pellets
            old*=ref_stats.pellets
        var output:String=String.num(value,entry[2]) if stats.ready else "—"
        var diff:=value-old
        var good:bool=(diff>0.)!=(key in ["reload","recoil"])
        var hint:=U.label(r,entry[1],16,U.Muted,450,true)
        if key=="dps" or key=="damage":
            hint.mouse_filter=Control.MOUSE_FILTER_PASS
            hint.tooltip_text=tr2("Прямой урон по одной цели без дополнительных эффектов.","Direct damage to one target, excluding secondary effects.")
            if key=="dps":hint.tooltip_text+="\n"+tr2("Включает время перезарядки.","Includes reload time.")
        elif key=="recoil" and stats.ready:
            hint.mouse_filter=Control.MOUSE_FILTER_PASS
            hint.tooltip_text=tr2("Первый выстрел от бедра. Возврат за %.2f с.","First shot from the hip. Recovers in %.2f s.")%Art.Rules.rebound(stats).z
        if stats.ready and ref_stats.ready and absf(diff)>.001:
            U.label(r,("+" if diff>0 else "")+String.num(diff,entry[2]),14,U.Good if good else U.Bad,600,false,true)
        U.label(r,output,17,U.Paper,650,false,true)

func _action_bar():
    if stage=="paint":return
    var task_count:=plan.size()
    var message:=""
    var btn:=""
    var sub:=""
    var inactive:=false
    var warning:=false
    match stage:
        "edit":
            var problem:=_invalid()
            if practice:
                message=tr2("Собери учебный комплект и покрась его.","Assemble and paint a practice kit.")
                sub=tr2("Исходный комплект","Reset practice kit")
            else:
                sub=tr2("Сбросить изменения","Reset changes")
                if problem:message=problem
                elif _is_same():message=tr2("Этот комплект уже установлен.","This loadout is equipped.")
                elif _mounted(draft):
                    message=tr2("Деталь со стойки. Потребуется подтверждение.","A part is on the rack. Confirmation required.")
                    warning=true
                elif draft.is_empty():message=tr2("Детали вернутся на склад.","All parts will go back to storage.")
                elif task_count==0:message=tr2("Сварка не требуется. Можно сразу применить.","No welding needed. Apply changes now.")
                else:message=tr2("Оружие сохранится и сменится после последнего этапа.","The final step saves and equips your weapon.")
            inactive=problem!="" or (_is_same() and draft.is_empty())
            btn=tr2("Начать сборку","Start assembly") if task_count else tr2("Применить","Apply")
            if draft.is_empty() and not practice:btn=tr2("Разобрать","Disassemble") if not equipped.is_empty() else tr2("Начать сборку","Start assembly")
            if _is_same() and equipped.has("base"):btn=tr2("К покраске","Paint")
        "work":
            var subkey:=_active()
            sub=tr2("К выбору деталей","Back to selection")
            message=tr2("Веди инструмент по меткам на модели.","Follow the markers on the model.")
            btn=tr2("Этап %d из %d","Step %d of %d")%[number+1,task_count]
            inactive=true
            if subkey in ["barrel","stock"]:
                var flip_now:bool=station.torch.waiting
                if flip_now:
                    btn=tr2("Перевернуть   [R]","Turn over   [R]")
                    inactive=false
                    message=tr2("Осталось проварить вторую сторону.","The other side still needs welding.")
                else:
                    message=tr2("Следи за нагревом. Отпусти ЛКМ, чтобы шов остыл.","Watch the heat. Release LMB to cool the joint.")
        "review":
            message=tr2("Тренировка завершена.","Practice complete.") if practice else (tr2("Оружие ещё не сохранено.","Weapon not saved yet.") if draft else tr2("Разобрать оружие?","Disassemble weapon?"))
            btn=tr2("Завершить","Finish") if practice else (tr2("Повторить сохранение","Retry save") if draft else tr2("Снять все детали","Detach all"))
            sub=tr2("Повторить","Repeat") if practice else tr2("К выбору деталей","Back to selection")
        "waiting":
            btn=tr2("Сохраняем…","Saving…")
            message=tr2("Ожидание игры","Waiting for game")
            inactive=true
        "success":
            btn=tr2("Готово","Done") if equipped else tr2("К выбору деталей","Back to selection")
            sub=tr2("К покраске","Paint weapon") if equipped else ""
            message=tr2("Сборка сохранена и установлена.","Build saved and equipped.") if equipped else tr2("Сборка разобрана.","Weapon disassembled.")
    if pending!="":inactive=true
    main_button.text=btn
    main_button.disabled=inactive
    sec_cmd.visible=sub!=""
    sec_cmd.text=sub
    sec_cmd.disabled=not pending.is_empty()
    if feedback_clock>0.:
        message=feedback_msg
        U.paint(helper,U.Good if good_feedback else U.Bad)
    else:U.paint(helper,U.Gold if warning else U.Muted)
    helper.text=message

func _activity(value:float):
    if _active()=="sight" and station.iron_index>=0:
        var front:bool=station.iron_index==1
        operation_title.text=tr2("2 / 2   ·   Мушка","2 / 2   ·   Front sight") if front else tr2("1 / 2   ·   Целик","1 / 2   ·   Rear sight")
        operation_note.text=tr2("Опусти мушку на ствол за жёлтую метку.","Drag the gold dot down to seat the front sight.") if front else tr2("Опусти целик на заднюю часть планки.","Lower the rear sight onto the back of the rail.")
        stage_subtitle.text=tr2("Мушка","Front sight") if front else tr2("Целик","Rear sight")
    if _active() in ["barrel","stock"]:
        var torch=station.torch
        if torch.waiting:
            operation_title.text=tr2("Первая сторона готова","First side complete")
            operation_note.text=tr2("Нажми «Перевернуть» или R, чтобы продолжить с другой стороны.","Press Turn over or R to work on the opposite side.")
        else:
            operation_title.text=(tr2("Сторона %d / 2","Side %d / 2")%(torch.side+1))+"    ·    "+(tr2("Метки %d / %d","Marks %d / %d")%[torch.hits,torch.total])
            operation_note.text=pair(HOW[_active()])
        if torch.waiting or torch.changed:
            torch.changed=false
            _action_bar()
    operation_slider.value=value
    operation_number.text="%d %%"%roundi(value*100)
    U.paint(operation_number,U.Good if value>=.99995 else U.Gold)
    if value>=.99995 and _active()!="":operation_title.text=pair(SUCCESS[_active()])

func _notice(message:String,positive:=false):
    feedback_msg=message
    good_feedback=positive
    feedback_clock=4.25
    if helper:_action_bar()

func _process(dt:float):
    if feedback_clock>0.:
        feedback_clock-=dt
        if feedback_clock<=0.:_action_bar()
    if pending!="" and Time.get_ticks_msec()-wait_since>18000:
        _retry_or_edit()
        _notice(tr2("Нет ответа. Проверь соединение.","No response. Check connection."))
    if not modal and stage not in ["work","paint"] and use_pad and InputMap.has_action("look_left"):
        var stick:=Input.get_vector("look_left","look_right","look_up","look_down")
        if stick.length()>.1:
            if station.checking:
                station.check_offset=(station.check_offset+stick*dt*.61).clamp(Vector2(-.42,-.33),Vector2(.42,.33))
                station._wake()
                return
            station.rx=clampf(station.rx+stick.y*dt*2.,-1.38,1.38)
            station.ry+=stick.x*dt*2.
            station._wake()


func select(s:String):
    if pending!="" or stage!="edit":return
    focus_slot=s
    tools.finish.visible=practice and _chosen(focus_slot)!=""
    page=maxi(0,_cards_for(s).find(_chosen(s)))/LIMIT
    feedback_clock=0
    if station.checking or s=="sight" or tools.eye.visible:
        _display()
        _focus_slot.call_deferred()
        return
    _save_memo()
    for slot in slots: U.decorate(slots[slot],"slot_on" if slot==s else "slot")
    _draw_slots(false)
    _shelf_cards()
    _action_bar()
    _focus_slot.call_deferred()

func _stash():
    history.append({"profile":profile.duplicate(),"kit":draft.duplicate(),"title":title,"style":style.duplicate(true),"irons":irons.duplicate()})
    if history.size()>40:history.pop_front()

func _swap(next:Dictionary,caption:String,iron:String="",reset_irons:=false):
    next=next.duplicate()
    if not Art.Rules.fits(record,next):
        next.erase("sight")
        _notice(tr2("Прицел снят. Он доступен только для АК и М4.","Sight removed. Only AK and M4 can use sights."))
    if _has_conflict(next):
        _notice(tr2("Эти детали сейчас недоступны.","These parts aren't available."))
        return
    var trial:=record.duplicate(true)
    var problem:=Work.preview_kit(trial,next,false)
    if problem!="":
        _notice(tr(problem))
        return
    if next!=draft or caption!=title or (iron!="" and iron!=_mechanical()) or (reset_irons and not irons.is_empty()):
        _stash()
        if reset_irons:irons.clear()
        if iron and next.has("base") and Art.Iron.is_iron(iron):irons[next.base]=iron
        noise.emit("detach" if next.size()<draft.size() else "attach")
        draft=next.duplicate()
        title=caption if draft.has("base") else ""
    _display()
    _focus_slot.call_deferred()

func fit_measurement(row:Dictionary)->void:
    if pending or stage!="edit" or row.get("melee",true):return
    var kit:Dictionary=row.get("kit",{})
    if kit.is_empty():return
    var changed:=false
    for slot in kit:
        var uid=kit[slot]
        var item:Dictionary=record.inventory.get(uid,{})
        if not item or item.get("model","")!=row.get("models",{}).get(slot,""):
            _notice(tr("gear_missing"))
            return
        if Work.reserved(item,blocked):
            _notice(tr("forge_reserved"))
            return
        var data:Dictionary=row.get("details",{}).get(slot,{})
        if data.get("sharp",-1)!=item.sharp or data.get("quality",-1)!=item.quality:changed=true
    if _has_conflict(kit) or not Art.Rules.fits(record,kit):
        _notice(tr("gear_invalid"))
        return
    if practice:_switch(false)
    _swap(kit,row.get("title",""),"",true)
    if draft!=kit:return
    if changed:_notice(tr("lane_trial_changed"))
    elif draft==equipped:_notice(tr("lane_trial_same"),true)
    else:_notice(tr("lane_trial_ready")%int(row.get("number",0)),true)

func choose(uid:String):
    if pending!="" or stage!="edit":return
    feedback_clock=0
    if focus_slot=="sight" and uid!="" and not _rail_ok():return
    if practice:
        if not _cards_for(focus_slot).has(uid):return
        _stash()
        profile[Art.SLOT[focus_slot]]=uid
        if not _rail_ok() and profile.has("sights"):
            profile.erase("sights")
            _notice(tr2("У дизельпанка нет планки для прицела.","Diesel receivers have no sight rail."))
        noise.emit("attach")
        _display()
    else:
        var mechanical:=focus_slot=="sight" and Art.Iron.is_iron(uid)
        if uid!="" and not mechanical and not index[focus_slot].has(uid):return
        var next:=draft.duplicate()
        if not uid or mechanical:next.erase(focus_slot)
        else:next[focus_slot]=uid
        _swap(next,title,uid if mechanical else "")
    if use_pad and not cards.is_empty():cards[0].grab_focus.call_deferred()

func _preset(i:int):
    if not practice or stage!="edit":return
    _stash()
    profile=Art.PRACTICE.duplicate()
    if i==2:
        profile.merge({"receivers":"M4-REC-PLASMA","barrels":"UNI-BRL-09","stocks":"UNI-STK-14","sights":"UNI-SGT-B09","grips":"UNI-GRP-05","muzzles":"MUZ-A15","magazines":"M4-MAG-01"},true)
    elif i==3:
        profile.merge({"receivers":"DP-REC-ACID","barrels":"UNI-BRL-06","stocks":"UNI-STK-05","grips":"UNI-GRP-03","muzzles":"MUZ-A08","magazines":"DP-MAG-03"},true)
    page=0
    _display()

func _try_start():
    if pending!="" or stage!="edit" or (_is_same() and draft.is_empty()):return
    var reason:=_invalid()
    if reason!="":
        _notice(reason)
        return
    feedback_clock=0
    if not practice and _mounted(draft):
        _confirm(tr2("Снять со стойки?","Remove from rack?"),tr2("После сборки оружие со стойки будет разобрано. Остальные детали вернутся на склад.","Finishing will dismantle the rack build. Unused parts return to storage."),_start)
    else:_start()

func _start():
    if pending!="" or stage!="edit" or _invalid()!="" or (_is_same() and draft.is_empty()):return
    station.check_sights(false)
    frozen={"kit":draft.duplicate(),"revision":record.revision,"title":title,"practice":practice,"paint":{},"iron":_mechanical()}
    plan=_schedule()
    number=0
    station.show_figure(false)
    station.reset()
    if plan.is_empty():
        if practice or (_is_same() and draft.has("base")):_paint()
        elif draft.is_empty():_review()
        else:_install_finished()
        return
    _run_step()

func _run_step():
    stage="work"
    station.begin(plan[number],plan.slice(number+1))
    _display()
    station.grab_focus()

func _advance(s:String):
    if stage!="work" or s!=_active():return
    number+=1
    if number<plan.size():_run_step()
    else:
        noise.emit("attach")
        if practice:_paint()
        else:_install_finished()

func _install_finished():
    if frozen.is_empty() or pending or number!=plan.size():return
    station.end_sequence()
    stage="review"
    _commit()

func _paint():
    if pending!="" or frozen.is_empty() or number!=plan.size() or painter.active:return
    station.end_sequence()
    station.show_joints([])
    station.show_figure(false)
    feedback_clock=0
    stage="paint"
    painter.open()
    main_button.grab_focus.call_deferred()

func _review():
    if frozen.is_empty() or number!=plan.size():return
    painter.close()
    if not practice and draft:
        if frozen.paint:_install_finished()
        else:_abandon()
        return
    stage="review"
    station.end_sequence()
    _display()
    main_button.grab_focus.call_deferred()

func _commit():
    if stage!="review" or pending!="" or frozen.is_empty() or number!=plan.size():return
    if practice or frozen.practice:
        for key in frozen.paint:style.get_or_add("paint",{})[_chosen(key)]=frozen.paint[key]
        stage="edit"
        frozen={}
        station.end_sequence()
        _display()
        _notice(tr2("Тренировка пройдена. Инвентарь без изменений.","Practice completed. Inventory untouched."),true)
        return
    if record.revision!=frozen.revision or frozen.kit!=draft or frozen.iron!=_mechanical() or title!=frozen.title or _invalid()!="" or plan!=_schedule():
        _abandon()
        _notice(tr2("Комплект изменился. Проверь детали.","The loadout changed. Review your parts."))
        return
    if _is_same() and not frozen.paint:
        _abandon()
        _notice(tr2("Комплект без изменений.","Loadout unchanged."),true)
        return
    stage="waiting"
    var data:={"kit":frozen.kit.duplicate(),"name":frozen.title}
    if frozen.paint:data["paint"]=frozen.paint.duplicate()
    _send("assemble",data)

func _send(what:String,data:Dictionary):
    if pending!="" or practice:return
    pending=what
    wait_since=Time.get_ticks_msec()
    data["revision"]=record.revision
    data["melee"]=false
    _display()
    request.emit(what,data)

func feedback(key:String):
    if key in ["market_restocked","market_delivered"] and pending!="":return
    if key in ["assembly_ok","saved"]:
        if key=="saved" or (stage=="success" and applied):
            _notice(tr2("Сохранено","Saved"),true)
        return
    if pending!="":_retry_or_edit()
    _notice(tr(key),key in ["forge_ok","market_restocked","market_delivered"])

func _retry_or_edit():
    var retry:bool=pending=="assemble" and not frozen.is_empty() and frozen.get("revision") == record.revision and frozen.get("kit")==draft
    pending=""
    stage="review" if retry else "edit"
    if not retry:frozen={}
    _display()

func _abandon():
    painter.close()
    station.end_sequence()
    station.cancel_input()
    stage="edit"
    frozen={}
    number=0
    feedback_clock=0
    _display()
    _focus_slot.call_deferred()

func _switch(value:bool):
    if practice==value or pending!="" or stage!="edit":return
    station.show_figure(false)
    practice=value
    focus_slot="base"
    page=0
    history=[]
    station.reset()
    _abandon()

func intent(id:String):
    if id=="close_modal":
        close_sheet()
        return
    if modal or pending!="":return
    if stage=="paint":
        if id=="main" and not main_button.disabled:painter.main()
        elif id=="secondary":painter.secondary()
        elif id=="leave":
            if station.mode=="paint":painter.secondary()
            else:_review()
        return
    if stage!="edit" and id not in ["main","secondary","leave","range","minus","plus","fit","rotate","figure","finish"]:return
    match id:
        "practice","inventory":_switch(id=="practice")
        "book":_open_book()
        "leave":
            if station.checking:
                station.check_sights(false)
                _display()
            elif stage in ["work","review"]:_abandon()
            else:
                _save_memo()
                leave.emit()
        "range":
            if not practice and _is_same() and equipped.has("base"):ask_range.emit()
        "minus":station.magnify(1/1.18)
        "plus":station.magnify(1.18)
        "fit":station.reset()
        "eye":
            station.check_sights(not station.checking)
            _display()
        "figure":
            var checked:bool=station.checking
            station.show_figure(not station.on_character)
            if checked:_display()
            tools.figure.text=tr2("Только оружие","Weapon only") if station.on_character else tr2("На персонаже","On player")
            U.decorate(tools.figure,"selected" if station.on_character else "plain",15)
        "rotate":
            if station.checking:
                station.check_sights(false)
                _display()
            station.ry=wrapf(station.ry+PI,-PI,PI)
            station._wake()
        "finish":
            if stage=="review":_paint()
            elif stage=="edit":_finish_dialog()
        "main":
            if main_button.disabled:return
            match stage:
                "work":station.flip()
                "edit":_try_start()
                "review":_commit()
                "success":
                    if equipped:intent("leave")
                    else:_abandon()
        "secondary":
            if stage=="work" or (stage=="review" and not practice):_abandon()
            elif stage=="review":
                _abandon()
                _try_start()
            elif stage=="success" and equipped:
                _abandon()
                _try_start()
            elif practice:
                _stash()
                profile=Art.PRACTICE.duplicate()
                style={}
                page=0
                _display()
            else:_swap(equipped,Work.build_name(record,false),"",true)
        "more":_more()
        "suggest":
            if practice:
                _stash()
                for s in Art.SLOT:
                    var available:=_cards_for(s)
                    if available:profile[Art.SLOT[s]]=available.pick_random()
                    else:profile.erase(Art.SLOT[s])
                page=0
                _display()
            else:_optimizer()
        "step_back":
            if not history.is_empty():
                var old:Dictionary=history.pop_back()
                if not _has_conflict(old.kit):
                    draft=old.kit
                    title=old.title
                    profile=old.profile
                    style=old.style
                    irons=old.irons
                    _display()
        "prev","next":
            var n:=_cards_for(focus_slot).size()+int(not practice and _chosen(focus_slot)!="" and focus_slot!="sight")
            var pages:=maxi(1,ceili(float(n)/LIMIT))
            page=posmod(page+(-1 if id=="prev" else 1),pages)
            _shelf_cards()
            if use_pad and not cards.is_empty():cards[0].grab_focus()
        "details":_details()

func handle(event:InputEvent)->bool:
    if event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf(event.axis_value)>.35):
        use_pad=true
    elif event is InputEventMouseButton or event is InputEventKey:
        use_pad=false
    if NativeUI.back_event(event):
        if modal:
            close_sheet()
            return true
        if pending!="":return true
        if station.checking:
            intent("leave")
            return true
        if stage=="paint":
            intent("leave")
            return true
        if stage in ["work","review"]:
            _abandon()
            return true
        return false
    if modal:return false
    if stage=="paint" and painter.steer(event):return true
    if stage=="work" and _active() in ["barrel","stock"]:
        if event is InputEventKey and (event.keycode==KEY_R or event.physical_keycode==KEY_R):
            if event.pressed and not event.echo:station.flip()
            return true
        var axis:=0
        if event is InputEventKey and event.keycode in [KEY_LEFT,KEY_RIGHT]:
            axis=-1 if event.keycode==KEY_LEFT else 1
        if event is InputEventJoypadButton and event.button_index in [JOY_BUTTON_DPAD_LEFT,JOY_BUTTON_DPAD_RIGHT]:
            axis=-1 if event.button_index==JOY_BUTTON_DPAD_LEFT else 1
        if axis:
            if not event.is_echo():station.torch.steer(axis,event.is_pressed())
            return true
    var assist_key:bool=(event is InputEventKey and (event.keycode==KEY_SPACE or event.physical_keycode==KEY_SPACE)) or (event is InputEventJoypadButton and event.button_index==JOY_BUTTON_X)
    if assist_key:
        if not event.is_pressed():
            var used:=grip_held
            grip_held=false
            station.assist(false)
            if used:return true
        if stage=="work":
            if event.is_pressed() and not event.is_echo() and not grip_held:
                grip_held=true
                station.assist(true)
            return true
        if grip_held:return true
    if event is InputEventJoypadButton and event.pressed and stage=="edit":
        if event.button_index in [JOY_BUTTON_LEFT_SHOULDER,JOY_BUTTON_RIGHT_SHOULDER]:
            intent("prev" if event.button_index==JOY_BUTTON_LEFT_SHOULDER else "next")
            return true
    return false


func _dialog_action(callback:Callable):
    close_sheet()
    callback.call()

func _confirm(label:String,words:String,callback:Callable):
    _dialog(label,530,242)
    var l:=U.label(sheet,words,18,U.Muted,450,true)
    l.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
    l.custom_minimum_size.y=56
    U.gap(sheet,0,0,true,true)
    var row:=U.box(sheet,false,12)
    U.button(row,tr2("Отмена","Cancel"),close_sheet,"plain",44,0,17,true)
    U.button(row,tr2("Подтвердить","Confirm"),_dialog_action.bind(callback),"hot",44,0,17,true)

func _optimizer():
    if practice:return
    _dialog(tr2("Подобрать детали","Suggest parts"),550,436)
    var tip:=U.label(sheet,tr2("Выбери приоритет. Предложение можно изменить до начала работ.","Choose a priority. You can edit the result before starting."),17,U.Muted,400,true)
    tip.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
    tip.custom_minimum_size.y=56
    var cells:=GridContainer.new()
    cells.columns=2
    U.put(sheet,cells,0,0,true,true)
    cells.add_theme_constant_override("h_separation",9)
    cells.add_theme_constant_override("v_separation",8)
    var labels:=[["Мощность","Power"],["Урон в секунду","DPS"],["Урон","Damage"],["Темп","Rate"],["Дальность","Range"],["Точность","Accuracy"],["Отдача","Recoil"],["Ёмкость","Capacity"],["Перезарядка","Reload"],["Прицел","Sight"],["Удача","Luck"],["Случайно","Random"]]
    for i in range(labels.size()):
        U.button(cells,pair(labels[i]),_dialog_action.bind(_auto.bind(Opt.GUN[i] if i<Opt.GUN.size() else "random")),"plain",41,0,17,true)

func _auto(priority:String):
    var best:=Opt.suggest(record,false,priority,blocked)
    if best.is_empty():_notice(tr2("Нет доступного комплекта","No suitable parts"))
    else:
        page=0
        _swap(best,title)

func _more():
    _dialog(tr2("Комплект","Loadout"),480,280)
    if practice:
        U.button(sheet,tr2("Новый случайный набор","New random kit"),_dialog_action.bind(intent.bind("suggest")))
        U.button(sheet,tr2("Вернуть исходный вид","Default kit"),_dialog_action.bind(intent.bind("secondary")))
        U.button(sheet,tr2("Редкость учебной детали","Practice rarity"),_dialog_action.bind(_finish_dialog))
        return
    U.button(sheet,tr2("Снять всё в примерке","Clear preview"),_dialog_action.bind(_swap.bind({},"")))
    var key:=Work.previous_key(false)
    var undo:=U.button(sheet,tr2("Примерить предыдущую сборку","Preview previous build"),_dialog_action.bind(_swap.bind(record.get(key,{}),record.get(key+"_name",""))))
    undo.disabled=not record.has(key) or _has_conflict(record.get(key,{}))
    U.button(sheet,tr2("Проверить характеристики","Detailed stats"),_dialog_action.bind(_details))

func _open_book():
    if practice:return
    _dialog(tr2("Шаблоны и название","Templates and name"),656,550)
    var head:=U.box(sheet,false,10)
    edit_field=LineEdit.new()
    edit_field.max_length=Work.NAME_LIMIT
    edit_field.placeholder_text=tr2("Название сборки","Loadout name")
    edit_field.text=title
    edit_field.add_theme_font_override("font",U.face(500))
    edit_field.add_theme_font_size_override("font_size",18)
    edit_field.add_theme_stylebox_override("normal",U.style(U.Ink,U.Edge,6,10))
    edit_field.add_theme_stylebox_override("focus",U.style(U.Ink,U.Copper,6,10))
    U.put(head,edit_field,0,44,true)
    U.button(head,tr2("Назвать","Name"),_rename_loadout,"plain",44)
    U.button(head,tr2("Сохранить шаблон","Save preset"),_save_plan,"hot",44).disabled=not draft.has("base")
    var hint:=U.label(sheet,tr2("Шаблон запоминает только подбор деталей. Сборка выполняется на верстаке.","Templates remember your selection. Assemble the parts at the workbench."),16,U.Muted,400,true)
    hint.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
    hint.custom_minimum_size.y=56
    var scroll:=ScrollContainer.new()
    scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
    U.put(sheet,scroll,0,250,true,true)
    var box:=U.box(scroll,true,7,true)
    var templates:=Work.templates(record,false)
    if templates.is_empty():U.label(box,tr2("Здесь появятся сохранённые комплекты.","Your saved loadouts will appear here."),17,U.Faint,450,true)
    for t:String in templates:
        var row:=U.box(box,false,8)
        var loadout:Dictionary=templates[t].kit
        U.label(row,t,17,U.Paper,600,true)
        var unavailable:=_has_conflict(loadout)
        var b:=U.button(row,tr2("Нет деталей","Missing") if unavailable else tr2("Примерить","Preview"),_dialog_action.bind(_swap.bind(loadout,t)))
        b.disabled=unavailable
        U.button(row,tr2("Удалить","Delete"),_dialog_action.bind(_confirm.bind(tr2("Удалить шаблон?","Delete template?"),t,_send.bind("delete_kit",{"name":t}))),"ghost")

func _rename_loadout():
    var name1:=edit_field.text.strip_edges()
    close_sheet()
    _swap(draft,name1)

func _save_plan():
    if not draft or _invalid()!="":
        close_sheet()
        _notice(_invalid() if draft else tr2("Сначала собери оружие.","Choose parts first."))
        return
    var name1:=edit_field.text.strip_edges()
    if name1=="":
        edit_field.placeholder_text=tr2("Введи название","Enter a name")
        edit_field.grab_focus()
        return
    close_sheet()
    var exists:=Work.templates(record,false).has(name1)
    var trigger:=_send.bind("save_kit",{"name":name1,"kit":draft.duplicate(),"replace":exists})
    if exists:_confirm(tr2("Заменить шаблон?","Replace template?"),name1,trigger)
    else:trigger.call()

func _details():
    if practice:return
    _dialog(tr2("Характеристики сборки","Build stats"),700,660)
    var report:=NativeReport.new()
    sheet.add_child(report)
    report.show_build(record,Work.project(record,draft),false)

func _finish_dialog():
    if not practice or not _chosen(focus_slot):return
    _dialog(tr2("Редкость в тренировке","Practice rarity"),544,547)
    var choice:=_chosen(focus_slot)
    U.label(sheet,_name_of(choice),19,U.Paper,650,true)
    U.label(sheet,tr2("Состояние всегда определяется редкостью.","Condition is always tied to rarity."),16,U.Muted,450,true)
    for i in 8:
        var b:=U.button(sheet,"",_set_grade.bind(i),"selected" if _rank(focus_slot)==i else "plain",42)
        var row:=U.box(U.margin(b,15,0),false,14)
        U.stretch(row.get_parent())
        U.label(row,_grade(i),17,Color(Art.RARITY[i]),600,true)
        U.label(row,_state(i),16,U.Paper,450)
        U.label(row,str(Art.Rules.wear(i))+" / 7",15,U.Muted,600,false,true)

func _set_grade(rank:int):
    if not practice:return
    _stash()
    style.get_or_add("grades",{})[_chosen(focus_slot)]=clampi(rank,0,7)
    close_sheet()
    _display()
