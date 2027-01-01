"""Cut an optional local gameplay reel from the isolated QA capture."""
from pathlib import Path
import numpy as np
import os,json,sys,subprocess,wave,shutil,re

ROOT=Path(__file__).resolve().parents[1]
OUT=ROOT/'Preview'
T=ROOT/'Test'
FPS=60
LENGTH=162
RATE=48000
EXE=os.environ.get('FFMPEG_EXE') or shutil.which('ffmpeg') or str(next((ROOT.parents[1]/'Workbench/work/deps/imageio_ffmpeg/binaries').glob('ffmpeg*.exe')))
TOPICS=['Пуля','Дробь','Стрела','Электрошок','Плазма','Кислота','Лазер','Приклад','Рукоятка','Ствол','Ствольная коробка']

def ff(*args):
    subprocess.run([EXE,'-hide_banner','-loglevel','error','-y',*map(str,args)],check=True)

def load_clip(tag,pairs):
    assert re.fullmatch('[a-zA-Z0-9_-]+',tag)
    folder=T/('take-'+tag)
    cue=json.loads((folder/'events.json').read_text('utf8'))
    assert cue['pairs']==pairs
    count=8 if pairs else 7
    assert cue['frames']==count*LENGTH and len(cue['cuts'])==count
    assert len(list(folder.glob('*.jpg')))==count*LENGTH
    assert [c['frame'] for c in cue['cuts']]==list(range(0,count*LENGTH,LENGTH))
    events=cue['audio']
    print(tag,len(events),'cue points',[(row['profile'],round(row['kick'],2)) for row in cue['cuts']])
    targets=['scatter']*8 if pairs else ['rifle','scatter','bolt','coil','plasma','flame','beam']
    for i,name in enumerate(targets):
        frame=i*LENGTH
        ticks=[e[0]-frame for e in events if frame<=e[0]<frame+LENGTH and e[2]==name]
        print(name,ticks)
        assert any(abs(t-24)<3 for t in ticks) and any(abs(t-92)<3 for t in ticks),ticks
    audio=np.zeros((cue['frames']*RATE//FPS,2))
    stride=LENGTH*RATE//FPS
    for t,file,key,vol,pitch in events:
        assert re.fullmatch('sfx-[0-9]+.wav',file)
        with wave.open(str(folder/file),'rb') as f:
            assert f.getnchannels()==1 and f.getsampwidth()==2
            data=np.frombuffer(f.readframes(f.getnframes()),dtype='<i2').astype('f8')/32768
            ratio=pitch*f.getframerate()/RATE
        samples=np.interp(np.arange(0,len(data)-1,ratio),np.arange(len(data)),data)*10**(vol/20)
        start=t*RATE//FPS
        end=min(start+len(samples),(t//LENGTH+1)*stride)
        audio[start:end]+=samples[:end-start,None]
    audio=audio.reshape(count,stride,2)
    ramp=np.linspace(0,1,1600)
    audio[:,:1600]*=ramp[None,:,None]
    audio[:,-1600:]*=ramp[None,::-1,None]
    if pairs:
        audio=audio[::2]*[.66,.34]+audio[1::2]*[.34,.66]
    return folder,audio.reshape(-1,2)

def publish(series,pairs):
    folder,first=load_clip(series,False)
    right,second=load_clip(pairs,True)
    audio=np.vstack((first,second))
    peak=np.max(abs(audio))
    assert peak>.005
    normalized=np.tanh(audio*min(5.,1.35/peak))*.93
    wav=T/'shots.wav'
    with wave.open(str(wav),'wb') as f:
        f.setnchannels(2)
        f.setsampwidth(2)
        f.setframerate(RATE)
        f.writeframes((normalized*32767).astype('<i2').tobytes())
    notes=T/'chapters.txt'
    notes.write_text(';FFMETADATA1\n'+''.join(
        f'[CHAPTER]\nTIMEBASE=1/60\nSTART={LENGTH*i}\nEND={LENGTH*(i+1)}\ntitle={label}\n'
        for i,label in enumerate(TOPICS)),encoding='utf8')
    OUT.mkdir(exist_ok=True)
    file=OUT/'Deadforge-Weapons.mp4'
    common='scale=in_range=full:out_range=tv:out_color_matrix=bt709,format=yuv420p'
    filt=(f'[0:v]{common},setsar=1,setpts=N/(60*TB)[main];'+
           '[1:v]crop=960:1080:480:0,'+common+',setsar=1,split=2[a][b];'+
           f"[a]select='not(mod(floor(n/{LENGTH}),2))',setpts=N/(60*TB)[left];"+
           f"[b]select='mod(floor(n/{LENGTH}),2)',setpts=N/(60*TB)[right];"+
           '[left][right]hstack=inputs=2,drawbox=x=958:y=0:w=4:h=ih:color=0x142331:t=fill[split];'+
           '[main][split]concat=n=2:v=1:a=0,fps=60[feature]')
    ff('-framerate',FPS,'-i',folder/'%05d.jpg','-framerate',FPS,'-i',right/'%05d.jpg','-i',wav,'-f','ffmetadata','-i',notes,
       '-filter_complex_threads',3,'-filter_complex',filt,'-map','[feature]','-map','2:a','-map_chapters',3,
       '-c:v','libx264','-preset','fast','-threads',6,'-pix_fmt','yuv420p','-crf','16','-colorspace','bt709',
       '-color_trc','bt709','-color_primaries','bt709','-c:a','aac','-b:a','192k','-movflags','+faststart',
       '-metadata','title=Deadforge 0.9.16+mir.2  |  Полигон',file)
    ff('-xerror','-i',file,'-f','null','-')
    print(file.name,file.stat().st_size,'bytes',len(audio)/RATE,'seconds',len(TOPICS),'chapters')

if __name__=='__main__':
    publish(*sys.argv[1:])
