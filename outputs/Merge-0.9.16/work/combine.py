"""Forward-port the verified 0.9.15+mir.1 overlay onto the downloaded 0.9.16 release."""
from common import *
VERSION='0.9.16+mir.1'
PROF='Deadforge-Merge-Test-0916'
PROF_BOOT='Deadforge-Merge-Boot-0916'
PREV=OUT/'Merge-0.9.15'
def ensure(p,dest):
    dest.parent.mkdir(exist_ok=True,parents=True)
    if not dest.exists():shutil.copy2(p,dest)
    assert sha(p)==sha(dest)
def merge():
    a,b,c=three()
    assert sha(B)==json.loads((PREV/'checksums.json').read_text('utf8'))['contents']['Deadforge.pck']
    assert sha(C)=='5cc53df8102e5af5d8928a87aa260c9dbeade0649ad31f9728217548bdbaa498'
    parts=partition(a,b,c)
    key='project.binary'
    prop='application/config/version'
    assert parts['manual']=={key} and not parts['same']
    assert config(a[key],{prop:'0.9.16'})==c[key]
    assert config(a[key],{prop:'0.9.15+mir.1'})==b[key]
    # Carry every native economy, presentation, session and save update independently.
    m=c.copy()
    for k in parts['local']:
        if k not in b:
            assert k.endswith('.gd.remap') and k in c and c[k]==a[k]
            del m[k]
        else:m[k]=b[k]
    overlays=replaced(b)
    assert overlays==replaced(m) and len(overlays)==12
    assert {k for k in overlays if k+'c' in parts['upstream']}=={'session/expedition.gd','ui/dispatch.gd'}
    for k in overlays:
        assert m['WorkshopMod/original/'+k+'.remap']==c[k+'.remap']
        assert m[k+'c']==c[k+'c']
        assert k+'.remap' not in m
    sources={}
    for f in sorted(SOURCE.rglob('*')):
        if f.is_file() and f.suffix in ('.gd','.gdshader','.gdshaderinc','.tscn','.json'):
            k=f.relative_to(SOURCE).as_posix()
            assert k in parts['local'] and k in b and k+'.remap' not in m,k
            sources[k]=f.read_bytes()
    m.update(sources)
    assert all(m.get(k)==b.get(k) for k in parts['local'] if k not in sources)
    m[key]=config(c[key],{prop:VERSION})
    assert config(m[key],{prop:'0.9.16'})==c[key]
    assert diff(b,m)==diff(a,c)
    assert all(k in m and m[k]==v for k,v in c.items() if k.endswith(('.gdc','.tres','.bin','.sample')))
    assert not any(k.startswith(('qa/','City/','Cemetery/')) for k in m)
    for k in m:
        if k.endswith(('.gd','.gdshader','.json','.tscn')):
            s=m[k].decode('utf8').lower()
            assert not any(label in s for label in ('res://city/','emetery','helyabinsk','челябин','кладбищ')),k
    assert m['localization/arenas.json']==b['localization/arenas.json']
    assert set(m)-set(b)=={'persistence/transfer/clock_refund.gdc','persistence/transfer/clock_refund.gd.remap'}
    return m,dict(version=VERSION,base=sha(A),local=sha(B),upstream=sha(C),keys=len(m),
        counts={k:len(v) for k,v in parts.items()}, native=sorted(parts['upstream']),inherited=overlays,
        affected_overlays=sorted(k for k in overlays if k+'c' in parts['upstream']),profile_migration='clock_refund')
def offset_audit(dest):
    # Older sessions may reopen resources by their existing offsets.
    # Preserve the full older payload. The new index points only to 0.9.16 + our overlay.
    with B.open('rb') as prior,dest.open('rb') as newer:
        assert prior.read(32)==newer.read(32)
        old_end=struct.unpack('<Q',prior.read(8))[0]
        new_end=struct.unpack('<Q',newer.read(8))[0]
        assert old_end<=new_end
        remain=old_end-40
        while remain>0:
            n=min(remain,1024*1024)
            assert prior.read(n)==newer.read(n)
            remain-=n
        return old_end
def qa(m,mode):
    m=m.copy()
    boot=mode=='boot'
    opts={'application/config/name':PROF_BOOT if boot else PROF}
    if mode in ('saves','control'):
        import uuid
        prefix='Deadforge-Merge-SaveTest-0916-'+uuid.uuid4().hex[:12]
        opts['application/config/name']=prefix
        folder=PROFILE.parent/prefix
        folder.mkdir(parents=False,exist_ok=False)
        wanted=folder/'test_profiles'/hashlib.sha256(b'isolated-review-0916').hexdigest()
        shutil.copytree(USER/'profiles',wanted)
        for u in USER.glob('workbench-*'):ensure(u,folder/u.name)
        put(HERE/'work'/'savecheck-id.txt',prefix)
    if mode=='control':
        opts['application/run/main_scene']='res://qa/Probe.tscn'
        qadir=HERE/'work'/'qa'
        m['qa/Probe.tscn']=(WB/'Crossroads-02'/'work'/'qa'/'Probe.tscn').read_bytes()
        m['qa/Probe.gd']=b'extends Node\nfunc _ready():\n    var review = load("res://qa/ProfileCheck.gd").new()\n    add_child(review)\n    var status = await review.run(self)\n    get_tree().quit(status)\nfunc frames(n:=1):\n    for i in n:await get_tree().process_frame\n'
        m['qa/ProfileCheck.gd']='\n'.join(l for l in (qadir/'ProfileCheck.gd').read_text('utf8').splitlines() if 'Locker._load()' not in l).encode()
    elif not boot:
        opts['application/run/main_scene']='res://qa/Probe.tscn'
        for folder in [WB/'Crossroads-02'/'work'/'qa',WB/'Infected-01'/'work'/'qa',HERE/'work'/'qa']:
            for file in sorted(folder.rglob('*')):
                if file.is_file() and file.suffix in ('.gd','.tscn','.gdshader','.gdshaderinc'):
                    key='qa/'+file.relative_to(folder).as_posix()
                    data=file.read_bytes().replace(b'Deadforge-WB-Test-097',PROF.encode()).replace(b'Deadforge-Afterdark-Test-097',PROF.encode())
                    m[key]=data
    m['project.binary']=config(m['project.binary'],opts)
    return m
def stage(args):
    mode=args[0] if args else 'test'
    assert mode in ('release','boot','test','check','audit','saves','control','launch','validate')
    dest=FINAL if mode=='release' else STAGE
    if mode=='control':
        m=read(C)
    elif mode in ('check','launch','validate'):
        m=read(FINAL/'Deadforge.pck')
        assert sha(FINAL/'Deadforge.pck')==json.loads((FINAL/'manifest.json').read_text('utf8'))['sha']
        assert not any(k.startswith('qa/') for k in m)
        if mode=='launch':mode='boot'
        if mode=='validate':mode='saves'
    else:
        m,record=merge()
    if mode=='audit':
        assert read(FINAL/'Deadforge.pck')==m
        print('Previous payload preserved through byte',offset_audit(FINAL/'Deadforge.pck'))
        print('0.9.16 plus local overlay fully verified.')
        return
    if mode!='release':m=qa(m,mode)
    for k in KITS:ensure(C.parent/k,dest/k)
    tmp=dest/'Deadforge.packing'
    write(m,tmp,preserve=B if mode=='release' else None)
    if mode=='release':record['retained_prefix_end']=offset_audit(tmp)
    assert read(tmp)==m
    digest=sha(tmp)
    os.replace(tmp,dest/'Deadforge.pck')
    if mode=='release':
        record['sha']=digest
        record['files']={k:sha(dest/k) for k in KITS}
        save(dest/'manifest.json',record)
    print(mode,len(m),'entries',round((dest/'Deadforge.pck').stat().st_size/1048576,1),'MiB',digest[:12])
if __name__=='__main__':
    if not __debug__:raise SystemExit('Run with assertions enabled')
    stage(sys.argv[1:])
