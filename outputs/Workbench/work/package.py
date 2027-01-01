from pack import *
import struct,json,re,shutil,sys
src=out/'Source'
test=out/'Test'
kit=root/'outputs/Wear-08/Godot'
def string(s):
    raw=s.encode('utf8')
    return struct.pack('<II',4,len(raw))+raw+b'\0'*(-len(raw)%4)
def config(raw,props):
    assert raw[:4]==b'ECFG'
    n,=struct.unpack_from('<I',raw,4);i=8
    result=raw[:8];seen=set()
    for _ in range(n):
        a,=struct.unpack_from('<I',raw,i)
        key=raw[i+4:i+4+a];i+=4+a
        t,=struct.unpack_from('<I',raw,i);i+=4
        v=raw[i:i+t];i+=t
        if key.decode() in props:
            v=string(props[key.decode()])
            seen.add(key.decode())
        result+=struct.pack('<I',a)+key+struct.pack('<I',len(v))+v
    assert seen==set(props)and i==len(raw)
    return result
def make(args):
    assert hashlib.sha256(original.read_bytes()).hexdigest()=='25ac5793e1279f0add9988803eb3f950dee34f389b45c2dd5d91514b4bfa3bf7'
    m=read()
    release='release' in args
    dst=(out/'Release' if release else test)/'Deadforge.pck'
    dst.parent.mkdir(exist_ok=True)
    for f in src.rglob('*'):
        if not f.is_file()or f.suffix not in ['.gd','.tres','.tscn','.gdshader','.gdshaderinc','.json','.wav','.res','.png']:continue
        path=f.relative_to(src).as_posix()
        if path+'.remap' in m:
            # The original script stays available for all non-ranged sections of the game.
            remap=m.pop(path+'.remap')
            m['WorkshopMod/original/'+path+'.remap']=remap
        m[path]=f.read_bytes()
    if 'light'not in args:
        for f in (kit/'DeadforgeKit').rglob('*'):
            if not f.is_file() or f.suffix not in ['.gd','.gdshader','.import']:continue
            blob=f.read_bytes();path=f.relative_to(kit).as_posix()
            if f.suffix=='.import':
                assets=re.findall(r'^path(?:\.\w+)?="res://([^"]+)"',blob.decode('utf8'),re.M)
                assert assets,f
                for asset in assets:m[asset]=(kit/asset).read_bytes()
                blob=blob.split(b'[deps]')[0]
            m[path]=blob
    for file,entry,ru,en in [
        ("first","intro_bench","Сварите ствол на верстаке","Weld the barrel at the workbench")]:
        k="localization/"+file+".json"
        lo=json.loads(m[k])
        assert entry in lo
        lo[entry]=[ru,en]
        m[k]=json.dumps(lo,ensure_ascii=False,indent=2).encode('utf8')
    if "Crossroads/District.gd" in m:
        key='localization/arenas.json'
        labels=json.loads(m[key])
        labels.update(arena_crossroads=["Перекрёсток","Crossroads"],
            arena_deploy_crossroads=["На Перекрёсток","Deploy to Crossroads"],
            arena_detail_crossroads=["Кинотеатр «Мир»   ·   Прогресс города","Mir Cinema   ·   City progression"],
            crossroads_plan=["Карта","Map"],
            camera_item=["Фотоаппарат","Camera"],
            camera_photo=["Снимок","Photo"],
            camera_folder=["Папка","Folder"],
            camera_put_away=["Убрать","Put away"],
            camera_zoom=["Зум","Zoom"],
            camera_wide=["Общий план","Wide view"],
            camera_close=["Приблизить","Zoom in"],
            camera_wheel=["Колесо","Wheel"],
            camera_left=["ЛКМ","LMB"],
            camera_right=["ПКМ","RMB"],
            camera_ok=["Фото сохранено","Photo saved"],
            camera_nofile=["Не удалось сохранить снимок","Could not save photo"],
            camera_nometa=["Фото без координат","Photo without location"],
            camera_nodir=["Не удалось открыть папку","Could not open folder"],
            camera_saving=["Запись…","Saving…"],
            camera_workshop=["Мастерская","Workshop"],
            crossroads_start=["Старт","Start"],
            crossroads_cinema=["Кинотеатр «Мир»","Mir Cinema"],
            crossroads_service=["Автосервис","Garage"],
            crossroads_diner=["Кафе","Diner"],
            crossroads_market=["Магазин","Market"],
            crossroads_hide=["Скрыть метки","Hide markers"],
            crossroads_show=["Показать метки","Show markers"],
            crossroads_legend=["Старт у западной баррикады   ·   Кинотеатр и автосервис на севере   ·   Кафе и магазин на юге","Start at the west barricade   ·   Cinema and garage to the north   ·   Diner and market to the south"],
            arena_boss_crossroads=json.loads(m['localization/encounters.json'])['arena_boss_city'])
        m[key]=json.dumps(labels,ensure_ascii=False,indent=2).encode('utf-8')
    if not release:
        settings={'application/config/name':'Deadforge-WB-Test-097'}
        if 'main'not in args:
            settings['application/run/main_scene']='res://qa/Probe.tscn'
            for f in (work/'qa').rglob('*'):
                if f.is_file():m['qa/'+f.relative_to(work/'qa').as_posix()]=f.read_bytes()
        m['project.binary']=config(m['project.binary'],settings)
    tmp=dst.with_suffix('.packing')
    write(m,tmp,preserve=root/'Deadforge.pck' if '--preserve-installed' in args else None)
    if 'verify'in args or release:assert read(tmp)==m
    os.replace(tmp,dst)
    print('Built',dst.parent.name,len(m),round(dst.stat().st_size/1e6,1),'MB',flush=True)
if __name__=='__main__':make(sys.argv[1:])

