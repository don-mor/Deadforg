"""Copy a stable view of profiles and preferences without locking or writing to the save folder."""
from build import *
HERE=ROOT
B=original_pack()
PROFILE=Path(os.environ["APPDATA"])/'Godot'/'app_userdata'/'Deadforge'
def put(dst,data):
    dst.parent.mkdir(parents=True,exist_ok=True)
    if isinstance(data,bytes):dst.write_bytes(data)
    else:dst.write_text(data,'utf8')
def diff(old,new):
    return [k for k in old.keys()|new.keys() if old.get(k)!=new.get(k)]
import time, datetime as dt
def visible():
    return sorted([i for i in (PROFILE/'profiles').rglob('*') if i.is_file() and not i.name.endswith(('.tmp','.lock','.temp'))]
                  +[i for i in PROFILE.iterdir() if i.is_file() and (i.name.startswith('workbench-') or i.suffix=='.cfg')])
def records():
    result={}
    for file in visible():
        assert file.resolve().is_relative_to(PROFILE.resolve()) and not file.is_symlink()
        result[file.relative_to(PROFILE).as_posix()]=file.read_bytes()
    return result
def snapshot():
    for _ in range(20):
        try:
            first=records()
            time.sleep(.15)
            if first==records() and first:break
        except (FileNotFoundError,PermissionError):time.sleep(.12)
    else:raise RuntimeError('No stable snapshot')
    place=B.parent/('before-install-'+dt.datetime.now().strftime('%Y%m%d-%H%M%S'))
    place.mkdir(exist_ok=False)
    hashes={}
    for k,data in first.items():
        dest=place/'userdata'/k
        put(dest,data)
        assert dest.read_bytes()==data
        hashes[k]=sha(dest)
    save(place/'inventory.json',hashes)
    put(HERE/'work'/'snapshot-id.txt',place.name)
    print('Snapshot',place.name,len(hashes),'files',sum(k.endswith('.dfv') for k in hashes),'profile records')
def check():
    place=B.parent/(HERE/'work'/'snapshot-id.txt').read_text('utf8')
    manifest=json.loads((place/'inventory.json').read_text('utf8'))
    assert all(sha(place/'userdata'/k)==v for k,v in manifest.items())
    print('Valid user snapshot',place.name,len(manifest))
    try:
        now={k:hashlib.sha256(v).hexdigest() for k,v in records().items()}
        print('Live profile file delta since snapshot',len(diff(manifest,now)))
    except FileNotFoundError:print('The game is currently saving.')
if __name__=='__main__':
    if sys.argv[1]=='before':
        assert sha(LIVE)==sha(B)
        expected=json.loads((HERE/'checksums.json').read_text('utf8'))['contents']['Deadforge.pck']
        assert sha(FINAL/'Deadforge.pck')==expected
        print('Resources for earlier sessions preserved through byte',offset_audit(FINAL/'Deadforge.pck'))
        snapshot()
    elif sys.argv[1]=='check':check()
    else:raise SystemExit('Specify before or check')
