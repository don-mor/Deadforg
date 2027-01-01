"""Build a four-file game-only archive and check it independently of the test folder."""
from common import *
from combine import VERSION,merge
import zipfile
GAME_FILES=['Deadforge.exe','Deadforge.pck','contacts/contacts.gdextension','contacts/contacts.dll']
ARCHIVE=HERE/('Deadforge-'+VERSION+'-windows-x86_64.zip')
def overview():
    report=json.loads((FINAL/'manifest.json').read_text('utf8'))
    assert report['version']==VERSION and len(report['files'])==3
    expected={**report['files'],'Deadforge.pck':report['sha']}
    assert set(GAME_FILES)==set(expected.keys())
    assert all(sha(FINAL/k)==expected[k] and (FINAL/k).resolve().is_relative_to(FINAL.resolve()) for k in GAME_FILES)
    assert all(sha(GAME/k)==sha(B.parent/k)==sha(C.parent/k)==expected[k] for k in KITS)
    assert sha(B)==report['local'] and sha(C)==report['upstream']
    assert all(sha(USER/name)==digest for name,digest in STATS['profile'].items())
    assert STATS['zip_sha256']=='ff2d6f02572cb968ff46d4e59c92d76b2a4444d515c7cec3f5d73719cd461557'
    assert sha(GAME.parent/'Deadforge-0.9.16-windows-x86_64-release.zip')==STATS['zip_sha256']
    # The player can keep playing while a build is tested and copied. Snapshots
    # are kept independently. Never roll a newer world back to the first backup.
    print('Game and',len(STATS['profile']),'pre-upgrade files in Backup verified.')
    return expected
def check_zip(src,expected):
    with zipfile.ZipFile(src,'r') as z:
        assert z.namelist()==GAME_FILES
        for key in GAME_FILES:
            with z.open(key) as f:
                assert hashlib.file_digest(f,'sha256').hexdigest()==expected[key],key
    print('Four verified release files, no other entries.',round(src.stat().st_size/1048576,1),'MiB')
def bundle():
    expected=overview()
    assert read(FINAL/'Deadforge.pck')==merge()[0]
    tmp=ARCHIVE.with_suffix('.partial.zip')
    assert not tmp.exists()
    with zipfile.ZipFile(tmp,'x',zipfile.ZIP_DEFLATED,compresslevel=5) as z:
        for name in GAME_FILES:
            header=zipfile.ZipInfo(name,(2027,1,1,0,0,0))
            header.external_attr=0x20
            z.writestr(header,(FINAL/name).read_bytes(),compress_type=zipfile.ZIP_DEFLATED,compresslevel=5)
    check_zip(tmp,expected)
    os.replace(tmp,ARCHIVE)
    digest=sha(ARCHIVE)
    save(HERE/'checksums.json',{'version':VERSION,'package':ARCHIVE.name,'zip':digest,'contents':expected})
    print('Game archive',digest)
def verify_live():
    expected=overview()
    check_zip(ARCHIVE,expected)
    assert sha(ARCHIVE)==json.loads((HERE/'checksums.json').read_text())['zip']
    assert sha(LIVE)==expected['Deadforge.pck']
    m=read(LIVE)
    assert m==merge()[0]
    assert not any(key.startswith(('qa/','Cemetery/','City/')) for key in m)
    assert VERSION.encode() in m['project.binary']
    print('Live version',VERSION,'matches all',len(m),'resources.')
if __name__=='__main__':
    if not __debug__:raise SystemExit('Run with assertions enabled')
    mode=sys.argv[1]
    if mode=='package':bundle()
    elif mode=='verify':verify_live()
    elif mode=='status':overview()
    else:raise SystemExit(mode)
