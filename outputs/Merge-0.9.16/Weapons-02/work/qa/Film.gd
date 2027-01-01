extends Control

# QA slate for the captured gameplay only. Never loaded by release builds.
const TAGS:=[
    ["Пуля","АК","Очередь по три  ·  резкий подброс","ffae55"],
    ["Дробь","М4","Веер дроби  ·  движение цевья","ff835f"],
    ["Стрела","АК","Пробитие цели  ·  короткий толчок","57e7c7"],
    ["Электрошок","Дизельпанк","Цепной разряд  ·  боковой рывок","7baaff"],
    ["Плазма","М4","Взрыв по площади  ·  плавный откат","da98ff"],
    ["Кислота","Дизельпанк","Урон со временем  ·  раскачивание","b0e465"],
    ["Лазер","АК","Прямой луч  ·  лёгкая вибрация","66dcff"]]
const COMPARISON:=[
    ["Без приклада","Приклад","Одинаковые АК и рукоятки"],
    ["Плечевой упор","Приклад","Одинаковые АК и рукоятки"],
    ["Лёгкая рукоятка","Рукоятка","Одинаковые АК и стволы"],
    ["Цепкая рукоятка","Рукоятка","Одинаковые АК и стволы"],
    ["Короткий ствол","Ствол","Одинаковые АК и рукоятки"],
    ["Тяжёлый ствол","Ствол","Одинаковые АК и рукоятки"],
    ["Дизельпанк","Коробка","Одинаковые стволы и рукоятки"],
    ["М4","Коробка","Одинаковые стволы и рукоятки"]]

var folder:String
var pairs:bool
var clip:=0
var live:Dictionary
var progress:=0.
var sounds:=[]
var starts:={}
var samples:={}
var cuts:=[]
var current_scene:String
var font:Font

func setup(directory:String,double:bool):
    folder=directory
    pairs=double
    mouse_filter=Control.MOUSE_FILTER_IGNORE
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    font=get_theme_default_font()

func switch(index:int,stats:Dictionary,frame:int,fx:Node):
    clip=index
    live=stats
    progress=0.
    cuts.append({"frame":frame,"profile":stats.profile,"kick":stats.recoil,"side":stats.recoil_x,"capacity":stats.capacity})
    scan(fx,-1)
    queue_redraw()

func advance(t:float):
    progress=t
    queue_redraw()

# Isolate actual effects only. Track which WAV take, volume and pitch the game
# chose for each shot, so accelerated rendering does not speed up the audio.
func scan(fx:Node,frame:int):
    for group in [fx._local]+fx._worlds.values():
        for voice in group.voices:
            if not voice.key or not is_instance_valid(voice.source):continue
            var id:int=voice.source.get_instance_id()
            if starts.get(id,-1)==voice.start_time:continue
            starts[id]=voice.start_time
            if frame<0 or (voice.group!="weapon" and voice.category!="feedback" and voice.key not in ["coil","flame","blast","contact_body","contact_armor","pierce","rack"]):continue
            var stream:=voice.source.stream as AudioStreamWAV
            if not stream:continue
            var token:=stream.get_instance_id()
            if not samples.has(token):
                var file:="sfx-%03d.wav"%samples.size()
                if stream.save_to_wav(folder.path_join(file))!=OK:continue
                samples[token]=file
            var scale:float=voice.original_db
            if group!=fx._local:scale-=5.
            sounds.append([frame,samples[token],voice.key,scale,voice.source.pitch_scale])

func finish(frames:int):
    var output:=FileAccess.open(folder.path_join("events.json"),FileAccess.WRITE)
    output.store_string(JSON.stringify({"frames":frames,"cuts":cuts,"audio":sounds,"pairs":pairs},"  "))
    output.close()
    print("RECORDED ",frames," frames, ",sounds.size()," sound effects, ",cuts.size()," takes")

func _caption(value:String,x:float,y:float,pt:int,shade:Color,anchor:HorizontalAlignment=HORIZONTAL_ALIGNMENT_LEFT,w:float=-1):
    draw_string(font,Vector2(x,y),value,anchor,w,pt,shade)

func _draw():
    if not live:return
    var screen:=get_viewport_rect().size
    draw_set_transform(Vector2(screen.x*.5,0),0.,Vector2.ONE*screen.y/1080.)
    var data:Array=COMPARISON[clip] if pairs else TAGS[clip]
    var accent:=Color("ffb64c" if clip%2==0 else "71e3d2") if pairs else Color(data[3])
    var main:=Color("f6f7fa")
    var label:=Color("c4d2d7")
    var panel:=StyleBoxFlat.new()
    panel.bg_color=Color("08151ef3")
    panel.border_color=Color("324853")
    panel.set_border_width_all(1)
    panel.set_corner_radius_all(8)
    panel.shadow_size=7
    panel.shadow_color=Color(0,0,0,.24)
    var w:=628. if pairs else 752.
    var x:=-w*.5
    draw_style_box(panel,Rect2(x,34,w,140 if pairs else 129))
    var i:=floori(clip*.5) if pairs else clip
    var total:=4 if pairs else 7
    var span:=(w-2.)/total
    for j in total:
        draw_rect(Rect2(x+2+j*span,34,span-3.,5),Color("304854") if j>=i else accent.darkened(.41))
    draw_rect(Rect2(x+2+span*i,34,(span-3.)*progress,5.),accent)
    if pairs:
        _caption("0%d  /  04     %s"%[i+1,data[1].to_upper()],x+26,74,21,accent)
        _caption(data[0],x+26,118,36,main)
        _caption("Подброс за выстрел",x+26,152,23,label)
        _caption("%.2f°"%live.recoil,x+24,130,48,accent,HORIZONTAL_ALIGNMENT_RIGHT,w-50)
        # A fixed screen reference makes the camera deflection easy to compare.
        for direction in [-1,1]:
            draw_line(Vector2(19*direction,540),Vector2(7*direction,540),Color(0,0,0,.67),5.)
            draw_line(Vector2(19*direction,540),Vector2(7*direction,540),main,2.)
            draw_line(Vector2(0,540+19*direction),Vector2(0,540+7*direction),Color(0,0,0,.67),5.)
            draw_line(Vector2(0,540+19*direction),Vector2(0,540+7*direction),main,2.)
        draw_circle(Vector2(0,540),2.,accent)
    else:
        _caption("%02d"%(clip+1),x+27,112,52,accent)
        draw_rect(Rect2(x+113,66,2.,72),Color("40515c"))
        _caption(data[0],x+139,97,37,main)
        _caption(data[1].to_upper(),x+23,93,22,accent,HORIZONTAL_ALIGNMENT_RIGHT,w-53)
        _caption(data[2],x+140,137,25,label)
