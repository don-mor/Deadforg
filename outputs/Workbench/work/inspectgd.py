import sys,struct,json
from pathlib import Path
from collections import Counter,defaultdict
import pack
sys.path.insert(0,str(pack.work/'deps'))
import zstandard
def parse(raw,debug=False):
    n,=struct.unpack('<I',raw[8:12])
    b=zstandard.ZstdDecompressor().decompress(raw[12:]) if n else raw[12:]
    num,ct,li,nt=struct.unpack_from('<4I',b)
    ids=[];vals=[];z=16
    def fetch(tag='I'):
        nonlocal z
        d=struct.unpack_from('<'+tag,b,z)[0];z+=struct.calcsize('<'+tag)
        return d
    for _ in range(num):
        l=fetch()*4
        ids.append(bytes(i^0xb6 for i in b[z:z+l]).decode('utf-32le'))
        z+=l
    for idx in range(ct):
        t=fetch()
        if t&65535==2:v=str(fetch('q' if t&65536 else 'i'))
        elif t&65535==3:v=repr(fetch('d' if t&65536 else 'f'))
        elif t in (4,21,22):
            if t==22:
                a=fetch();d=fetch();flags=fetch()
                assert a==0x80000001 and not d
            l=fetch();v=('&' if t==21 else '^'if t==22 else '')+json.dumps(b[z:z+l].decode('utf8'),ensure_ascii=False)
            z+=(l+3)&~3
        elif t==0:v='null'
        elif t==1:v='true' if fetch() else 'false'
        else:raise ValueError((idx,t,b[z:z+40]))
        vals.append(v)
    if debug:print('token/lines',nt,li, len(b)-z,b[z:z+40].hex())
    lines={fetch():fetch()for _ in range(li)}
    cols={fetch():fetch()for _ in range(li)}
    if debug:print(list(lines.items())[:10],list(cols.items())[:10])
    tokens=[]
    for j in range(nt):
        tag=fetch('I') if b[z]&128 else fetch('B')
        tk=tag&127;pos=tag>>8
        line=fetch()
        rawv=ids[pos]if tk in(1,2) and pos<len(ids) else vals[pos] if tk==3 and pos<len(vals) else None
        tokens.append((tk,pos,line,rawv,lines.get(j,0),cols.get(j,0)))
    assert len(b)==z,(len(b),z)
    return tokens
def show(m,name):
    t=parse(m[name+'.gdc'],True)
    print(' '.join(str(l)+':'+str(a)+' '+(v if v!=None else '#'+str(k)) for k,p,l,v,t,a in t[:95]))
if __name__=='__main__':
    m=pack.read()
    show(m,'ui/bench')
    for n in ['bench','bench_ext']:
        d=json.loads(m['localization/'+n+'.json']);print(str(d)[:360])



word={4:'<',5:'<=',6:'>',7:'>=',8:'==',9:'!=',10:'and',11:'or',12:'not',13:'&&',14:'||',15:'!',16:'&',17:'|',18:'~',19:'^',20:'<<',21:'>>',22:'+',23:'-',24:'*',25:'**',26:'/',27:'%',28:'=',29:'+=',30:'-=',31:'*=',32:'**=',33:'/=',34:'%=',35:'<<=',36:'>>=',37:'&=',38:'|=',39:'^=',40:'if',41:'elif',42:'else',43:'for',44:'while',45:'break',46:'continue',47:'pass',48:'return',49:'match',50:'when',51:'as',52:'assert',53:'await',54:'breakpoint',55:'class',56:'class_name',57:'const',58:'enum',59:'extends',60:'func',61:'in',62:'is',63:'namespace',64:'preload',65:'self',66:'signal',67:'static',68:'super',69:'trait',70:'var',71:'void',72:'yield',73:'[',74:']',75:'{',76:'}',77:'(',78:')',79:',',80:';',81:'.',82:'..',83:'...',84:':',85:'$',86:'->',87:'_',91:'PI',92:'TAU',93:'INF',94:'NAN'}
def lines(m,name):
    t=parse(m[name+'.gdc']);txt={};gap=False
    prev=None
    for k,p,l,v,li,col in t:
        if l not in txt:txt[l]='\t'*max(0,col-1)
        value=v if v!=None else word.get(k,'@'+str(k))
        if prev!=None and not col and k not in (74,76,78,79,80,81,84) and prev not in (73,75,77,81,85) and not(prev==84 and k==28) and not(prev in (2,64)and k in (73,77)):
            txt[l]+=' '
        txt[l]+=value
        prev=k
    return txt
def report(m,name,match='',start=0,end=100000):
    import re
    for n,l in lines(m,name).items():
        if start<=n<=end and re.search(match,l):print(n,l)

