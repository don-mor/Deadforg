from build import *
HERE=ROOT
B=original_pack()
import uuid
work=HERE/'work'
folder=HERE/'Test'/'Fixture'
def write_pack(platform,tag,test_name,prefix=None):
    target=folder/test_name
    m=read(platform)
    m["qa/Probe.tscn"]=(WB/"Crossroads-02"/"work"/"qa"/"Probe.tscn").read_bytes()
    m["qa/Probe.gd"]=(work/"Transition.gd").read_bytes()
    m['project.binary']=config(m['project.binary'],{
        'application/config/name':'Deadforge-Receiver-Fixture-'+tag,
        'application/run/main_scene':'res://qa/Probe.tscn'})
    write(m,target,preserve=prefix)
    assert read(target)==m
    return target
def start():
    assert not (sys.flags.optimize or LIVE==B)
    for k in KITS:
        dest=folder/k
        dest.parent.mkdir(parents=True,exist_ok=True)
        if not dest.exists():shutil.copy2(kit(k),dest)
        assert sha(kit(k))==sha(dest)
    assert offset_audit(FINAL/'Deadforge.pck')>0
    assert read(FINAL/'Deadforge.pck')==merge()[0]
    tag=uuid.uuid4().hex[:8]
    a=write_pack(B,tag,'Deadforge.pck')
    b=write_pack(FINAL/'Deadforge.pck',tag,'next.pck',a)
    with a.open('rb') as f,b.open('rb') as h:
        f.seek(32)
        old_end=struct.unpack('<Q',f.read(8))[0]
        h.seek(40)
        assert f.read(old_end-40)==h.read(old_end-40)
    (folder/'testname.txt').write_text(tag,'utf8')
    (folder/'tested-sha256.txt').write_text(sha(FINAL/'Deadforge.pck'),'utf8')
    print(tag)
if __name__=='__main__':start()
