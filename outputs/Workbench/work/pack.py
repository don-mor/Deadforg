import struct,io,hashlib,os,sys
from pathlib import Path
work=Path(__file__).resolve().parent
out=work.parent
root=out.parents[1]
original=out/'Original'/'Deadforge.pck'
data=original if original.is_file() else root/'Deadforge.pck'
def read(path=data,offsets=None):
    b=Path(path).read_bytes()
    assert b[:4]==b'GDPC'
    version,major,minor,patch,flags,start,idx=struct.unpack_from('<5I2Q',b,4)
    assert version==4 and flags==2
    n=struct.unpack_from('<I',b,idx)[0];i=idx+4
    m={}
    for _ in range(n):
        size,=struct.unpack_from('<I',b,i);i+=4
        name=b[i:i+size].rstrip(b'\0').decode('utf8')
        i+=size
        off,sz,digest,flag=struct.unpack_from('<2Q16sI',b,i);i+=36
        assert flag==0 and name not in m,name
        chunk=b[start+off:start+off+sz]
        assert hashlib.md5(chunk).digest()==digest,name
        if offsets is not None:offsets[name]=off
        m[name]=chunk
    return m
def write(m,path,version=(4,8,0),*,preserve=None):
    f=io.BytesIO()
    f.write(struct.pack('<4s5IQ',b'GDPC',4,*version,2,112))
    f.write(bytes(112-f.tell()))
    idx=[]
    # Godot may reopen the pack using offsets cached at startup. Keep that
    # entire payload valid for a running session and append only changed data.
    previous={}
    offsets={}
    if preserve is not None:
        previous=read(preserve,offsets)
        with Path(preserve).open('rb') as current:
            assert current.read(32)==f.getvalue()[:32]
            old_index,=struct.unpack('<Q',current.read(8))
            current.seek(112)
            f.write(current.read(old_index-112))
            assert f.tell()==old_index and old_index%16==0
    for key,blob in sorted(m.items()):
        if previous.get(key)==blob:
            off=offsets[key]
        else:
            off=f.tell()-112;f.write(blob);f.write(b'\0'*(-f.tell()%16))
        raw=key.encode('utf8');raw+=b'\0'*(-len(raw)%4)
        idx.append(struct.pack('<I',len(raw))+raw+struct.pack('<QQ16sI',off,len(blob),hashlib.md5(blob).digest(),0))
    pos=f.tell()
    f.write(struct.pack('<I',len(idx)))
    for item in idx:f.write(item)
    f.seek(32);f.write(struct.pack('<Q',pos))
    Path(path).write_bytes(f.getvalue())
if __name__=='__main__':
    m=read()
    print(len(m))
    print(' '.join(k[:-4] for k in m if k.endswith('.gdc')))
    print([k for k in m if k.endswith(('.tscn','.scn','.godot','.binary'))])

