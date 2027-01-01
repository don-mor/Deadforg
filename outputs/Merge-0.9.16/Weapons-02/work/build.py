"""Receiver update. The parent release remains a reproducible snapshot of mir.1."""
from pathlib import Path
import os,sys,hashlib,json,shutil,struct,zipfile,uuid
ROOT=Path(__file__).resolve().parents[1]
OUT=ROOT.parents[1]
GAME=OUT.parent
WB=OUT/'Workbench'
sys.path.insert(0,str(WB/'work'))
from package import read,write,config
import catalog
VERSION='0.9.16+mir.2'
PRIOR=ROOT/'Backup'/'Deadforge.pck'
PARENT=ROOT.parent/'Release'
EXPECTED='4dabafc2b4f1b180d302c66895e8797017b269d8c2603a9189709e0b696253c0'
KITS=['Deadforge.exe','contacts/contacts.dll','contacts/contacts.gdextension']
T=ROOT/'Test'
FINAL=ROOT/'Release'
LIVE=GAME/'Deadforge.pck'
SOURCE=ROOT/'Source'
PROF='Deadforge-Mir2-QA'
SCREENS=ROOT/'Preview'
ARCHIVE=ROOT/('Deadforge-'+VERSION+'-windows-x86_64.zip')
def sha(path):
    with path.open('rb') as f:return hashlib.file_digest(f,'sha256').hexdigest()
def save(path,data):
    path.parent.mkdir(parents=True,exist_ok=True)
    path.write_text(json.dumps(data,ensure_ascii=False,indent=2,sort_keys=True)+'\n',encoding='utf8')
def original_pack():
    src=PRIOR if PRIOR.exists() else PARENT/'Deadforge.pck'
    assert sha(src)==EXPECTED
    return src
def kit(path):
    parents=json.loads((ROOT.parent/'checksums.json').read_text('utf8'))['contents']
    target=PARENT/path if (PARENT/path).exists() else GAME/path
    assert sha(target)==parents[path]
    return target
def merge():
    m=read(original_pack())
    keys=set(m)
    affected={}
    cfg='project.binary'
    prop='application/config/version'
    assert config(m[cfg],{prop:'0.9.16+mir.1'})==m[cfg]
    m[cfg]=config(m[cfg],{prop:VERSION})
    part='items/parts.tres'
    m[part]=catalog.make(m[part],m['DeadforgeKit/Catalog.gd'].decode('utf8'))
    for src in sorted(SOURCE.rglob('*')):
        if not src.is_file() or src.suffix not in ('.gd','.tscn','.gdshader','.gdshaderinc'):continue
        rel=src.relative_to(SOURCE).as_posix()
        assert src.resolve().is_relative_to(SOURCE.resolve()) and not rel.startswith(('qa/','WorkshopMod/original/'))
        if rel+'.remap' in m:
            marker='WorkshopMod/original/'+rel+'.remap'
            assert rel not in m and marker not in m and rel+'c' in m
            m[marker]=m.pop(rel+'.remap')
        m[rel]=src.read_bytes()
        affected[rel]=sha(src)
    # Model-to-art bindings are also used in practice, where there is no inventory.
    rules=m['WorkshopMod/Rules.gd'].decode('utf8')
    for family,models in catalog.MODELS.items():
        for mid,ammo in zip(models,catalog.TYPES):
            assert f'"{mid}":"{family}-REC-{ammo}"' in rules,mid
    def translate(file,edits):
        key='localization/'+file+'.json'
        entries=json.loads(m[key].decode('utf8'))
        entries.update(edits)
        m[key]=(json.dumps(entries,ensure_ascii=False,indent=2)+'\n').encode('utf8')
    translate('bench',{'gear_grip':['Установи пистолетную рукоятку','Fit a pistol grip'],
                       'gear_core':['Нужны ствольная коробка и ствол','Fit a receiver and barrel'],
                       'hands_empty':['Собери оружие на верстаке','Build a weapon at the workbench']})
    translate('hud',{'hud_reload':['Перезарядка','Reload']})
    translate('first',{'intro_bench':['Установи ствол и рукоятку на верстаке','Fit a barrel and pistol grip at the bench']})
    translate('exchange',{'trade_build_rule':['Выберите владельца и внесите хотя бы по одной детали. Для огнестрельного оружия нужны коробка, ствол и пистолетная рукоятка.','Pick the owner and contribute at least one part each. A firearm requires a receiver, barrel and pistol grip.']})
    assert not any(name.startswith(('qa/','Cemetery/','City/')) for name in m)
    assert all(key.endswith('.gd.remap') for key in keys-set(m))
    return m,{'version':VERSION,'parent':EXPECTED,'resources':len(m),'source':affected}
def offset_audit(dest):
    with original_pack().open('rb') as src,dest.open('rb') as dst:
        assert src.read(32)==dst.read(32)
        end=struct.unpack('<Q',src.read(8))[0]
        assert end<=struct.unpack('<Q',dst.read(8))[0]
        remain=end-40
        while remain>0:
            k=min(remain,1024*1024)
            assert src.read(k)==dst.read(k)
            remain-=k
        return end
def qa(m,mode):
    m=m.copy()
    profile=PROF
    if mode=='launch':profile+='-Boot'
    if mode=='profiles':
        profile+='-Profile-'+uuid.uuid4().hex[:12]
        dest=Path(os.environ['APPDATA'])/'Godot'/'app_userdata'/profile
        dest.mkdir(exist_ok=False)
        user=ROOT/'Backup'/'userdata'
        hashes=json.loads((user.parent/'inventory.json').read_text('utf8'))['profile']
        if sys.argv[2:]==['--latest']:
            snap=(ROOT/'work'/'snapshot-id.txt').read_text('utf8').strip()
            assert snap.startswith('before-install-') and Path(snap).name==snap
            user=ROOT/'Backup'/snap/'userdata'
            assert user.resolve().is_relative_to((ROOT/'Backup').resolve())
            hashes=json.loads((user.parent/'inventory.json').read_text('utf8'))
            print('Profile source:',snap)
        assert all(sha(user/k)==h for k,h in hashes.items())
        shutil.copytree(user/'profiles',dest/'test_profiles'/hashlib.sha256(b'mir-two-check').hexdigest())
        for f in user.glob('workbench-*'):shutil.copy2(f,dest/f.name)
        (ROOT/'work'/'profile-id.txt').write_text(profile,encoding='utf8')
    patch={'application/config/name':profile}
    if mode!='launch':
        patch['application/run/main_scene']='res://qa/Probe.tscn'
        for folder in [WB/'Crossroads-02'/'work'/'qa',WB/'Infected-01'/'work'/'qa',ROOT.parent/'work'/'qa',ROOT/'work'/'qa']:
            if not folder.exists():continue
            for src in sorted(folder.rglob('*')):
                if not src.is_file() or src.suffix not in ['.gd','.tscn','.gdshader','.gdshaderinc']:continue
                data=src.read_bytes()
                for old in [b'Deadforge-WB-Test-097',b'Deadforge-Afterdark-Test-097',b'Deadforge-Merge-Test-0916']:
                    data=data.replace(old,PROF.encode())
                m['qa/'+src.relative_to(folder).as_posix()]=data
        assert 'qa/Probe.gd' in m and 'qa/Probe.tscn' in m
        probe=m['qa/Probe.gd'].decode('utf8').replace('0.9.16+mir.1',VERSION)
        probe=probe.replace('load("res://qa/CityPeers.gd").new()', 'load("res://qa/WeaponPeers.gd" if OS.get_cmdline_user_args().has("weapons") else "res://qa/CityPeers.gd").new()')
        head='func _ready() -> void:'
        assert probe.count(head)==1
        probe=probe.replace(head,head+"""
    if OS.get_cmdline_user_args()[0].begins_with("weap"):
        var case_runner=load("res://qa/Weapons.gd").new()
        add_child(case_runner)
        var outcome:int=await case_runner.run(self)
        get_tree().quit(outcome)
        return
""")
        m['qa/Probe.gd']=probe.encode('utf8')
        if mode=='profiles':
            check=m['qa/ProfileCheck.gd'].decode('utf8')
            check=check.replace("isolated-review-0916","mir-two-check").replace("Deadforge-Merge-SaveTest-0916-",PROF+"-Profile-")
            where="        check(s.key==key"
            assert where in check
            check=check.replace(where,'        preload("res://qa/Migration.gd").account_before(old.members[person.id],s.me,check)\n'+where)
            # The prior script compared legacy bonuses to the previous vanilla baseline.
            # stable() verifies untouched permanent bonuses against Legacy.values for each world.
            check=check[:check.index('    var proof=')]+check[check.index('    print("REVIEW '):]
            m['qa/ProfileCheck.gd']=check.encode('utf8')
    m['project.binary']=config(m['project.binary'],patch)
    assert profile.encode() in m['project.binary']
    return m
def stage(mode):
    assert mode in ('release','audit','verify','launch','test','check','profiles','package')
    m,record=merge()
    pack=FINAL/'Deadforge.pck'
    if mode in ('audit','verify','package','launch','check','profiles'):
        assert read(pack)==m
        report=json.loads((FINAL/'manifest.json').read_text('utf8'))
        assert {k:report[k] for k in record}==record
        assert sha(pack)==report['contents']['Deadforge.pck']
        assert offset_audit(pack)==report['prefix']
        assert all(sha(FINAL/k)==sha(kit(k))==report['contents'][k] for k in KITS)
        if mode=='audit':
            print('Source, distribution and previous payload verified.',len(m),'entries');return
        if mode in ('package','verify'):
            bundle(report,mode=='package');return
    publish=mode=='release'
    folder=FINAL if publish else T
    if not publish:m=qa(m,mode)
    for k in KITS:
        dst=folder/k
        dst.parent.mkdir(parents=True,exist_ok=True)
        if not dst.exists():shutil.copy2(kit(k),dst)
        assert sha(dst)==sha(kit(k))
    target=folder/'Deadforge.pck'
    tmp=folder/('Deadforge-'+uuid.uuid4().hex+'.packing')
    write(m,tmp,preserve=original_pack() if publish else None)
    if publish:record['prefix']=offset_audit(tmp)
    assert read(tmp)==m
    os.replace(tmp,target)
    if publish:
        record['contents']={k:sha(folder/k) for k in KITS+['Deadforge.pck']}
        save(FINAL/'manifest.json',record)
    print(mode,VERSION,len(m),'entries',sha(target)[:16])
def bundle(report,package):
    files=KITS+['Deadforge.pck']
    expected=report['contents']
    if package:
        tmp=ARCHIVE.with_suffix('.partial.zip')
        with zipfile.ZipFile(tmp,'x',zipfile.ZIP_DEFLATED,compresslevel=5) as z:
            for name in files:
                header=zipfile.ZipInfo(name,(2027,1,1,0,0,0))
                header.external_attr=0x20
                z.writestr(header,(FINAL/name).read_bytes(),compress_type=zipfile.ZIP_DEFLATED,compresslevel=5)
        os.replace(tmp,ARCHIVE)
        save(ROOT/'checksums.json',{'version':VERSION,'package':ARCHIVE.name,'zip':sha(ARCHIVE),'contents':expected})
    with zipfile.ZipFile(ARCHIVE,'r') as z:
        assert z.namelist()==files
        for key in files:
            with z.open(key) as f:assert hashlib.file_digest(f,'sha256').hexdigest()==expected[key]
    assert sha(ARCHIVE)==json.loads((ROOT/'checksums.json').read_text('utf8'))['zip']
    if not package:
        assert all(sha(GAME/k)==expected[k] for k in files)
        assert read(LIVE)==merge()[0]
        print('Live files match',VERSION)
    print('Four game files verified',round(ARCHIVE.stat().st_size/1048576,1),'MiB')
if __name__=='__main__':
    if not __debug__:raise SystemExit('Enable assertions')
    stage(sys.argv[1])
