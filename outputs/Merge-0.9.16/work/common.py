from pathlib import Path
import os,sys,struct,hashlib,shutil,json
from collections import Counter,defaultdict
HERE=Path(__file__).resolve().parents[1]
OUT=HERE.parent
GAME=OUT.parent
WB=OUT/'Workbench'
sys.path.insert(0,str(WB/'work'))
from package import read,write,config,original
import inspectgd
A=OUT/'Merge-0.9.15'/'Vanilla'/'Deadforge.pck'
B=HERE/'Backup'/'Deadforge.pck'
C=HERE/'Vanilla'/'Deadforge.pck'
SOURCE=HERE/'Source'
STAGE=HERE/'Test'
FINAL=HERE/'Release'
LIVE=GAME/'Deadforge.pck'
PROFILE=Path(os.environ['APPDATA'])/'Godot'/'app_userdata'/'Deadforge'
USER=HERE/'Backup'/'userdata'
COMPARE=HERE/'Compare'
STATS=json.loads((B.parent/'inventory.json').read_text('utf8'))
KITS=['Deadforge.exe','contacts/contacts.gdextension','contacts/contacts.dll']
def sha(p):
    with p.open('rb') as f:return hashlib.file_digest(f,'sha256').hexdigest()
def three():
    assert sha(A)==STATS['parent'] and sha(B)==STATS['versions']['Deadforge.pck'][0] and sha(C)==STATS['versions']['Deadforge.pck'][1]
    return read(A),read(B),read(C)
def diff(a,b):
    return {k for k in set(a)|set(b) if a.get(k)!=b.get(k)}
def partition(a,b,c):
    both=diff(a,b)&diff(a,c)
    conflicts=both&diff(b,c)
    return dict(local=diff(a,b)-both,upstream=diff(a,c)-both,same=both-conflicts,manual=conflicts)
def changes(a,b):
    return dict(added=set(b)-set(a),removed=set(a)-set(b),modified=diff(a,b)&set(a)&set(b))
def put(p,b):
    p.parent.mkdir(parents=True,exist_ok=True)
    p.write_bytes(b if isinstance(b,bytes) else b.encode('utf8'))
def save(p,data):put(p,json.dumps(data,ensure_ascii=False,indent=2,sort_keys=True)+'\n')
def script(k):return k[:-1] if k.endswith('.gdc') else k
def replaced(b):
    return sorted(k for k in b if k.endswith('.gd') and 'WorkshopMod/original/'+k+'.remap' in b)
def main():
    a,b,c=three()
    print('Totals',len(a),len(b),len(c))
    for label,v in [('local',b),('0.9.16',c)]:
        print(label)
        for action,keys in changes(a,v).items():print(action,len(keys),Counter(Path(k).suffix for k in keys).most_common(10))
    sets=partition(a,b,c)
    save(COMPARE/'changes.json',{name:sorted(items) for name,items in sets.items()})
    print('Sets',[(grp,len(items)) for grp,items in sets.items()])
    print('Conflicts',sorted(sets['manual']))
    print('Custom replacements of existing scripts',len(replaced(b)))
    print(' '.join([(k+'*' if k+'c' in diff(a,c) else k)for k in replaced(b)]))
    print('OTHER handlers',[(k,len(v)) for k,v in b.items() if k.endswith('.gd') and k not in replaced(b) and k.split('/')[0] in ('actors','systems','game','world','ui','combat','core','player','net','network','main')])
    print('Upstream scripts')
    print(' '.join(sorted(k[:-4] for k in diff(a,c) if k.endswith('.gdc'))))
    print('Upstream deletes',' '.join(sorted(set(a)-set(c))[:70]))
    print('Base edited local',' '.join(sorted(k for k in changes(a,b)['modified'])[:70]))
    print('project', [(lab,len(m['project.binary'])) for lab,m in [('a',a),('b',b),('c',c)]])
if __name__=='__main__':main()
