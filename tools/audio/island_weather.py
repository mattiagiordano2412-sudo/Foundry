"""Generate original rain, wind and distant thunder without external samples."""
from pathlib import Path
import tempfile,subprocess,wave
import numpy as np
rng=np.random.default_rng(815578)
RATE=24000
OUT=Path('assets/weather')
def noise(n, low, high, slope=0.0):
    freqs=np.fft.rfftfreq(n,1/RATE)
    f=np.maximum(freqs,1.)
    a=(1-np.exp(-(f/low)**4))*np.exp(-(f/high)**2)*f**slope
    a[0]=0
    values=np.fft.irfft((rng.standard_normal(len(f))+1j*rng.standard_normal(len(f)))*a,n)
    return values/(max(np.std(values),1e-6))
def make(name, tracks):
    peak=np.max(np.abs(tracks))
    pcm=np.int16(np.clip(tracks/max(peak,1.e-6)*.66,-1,1)*32765)
    with tempfile.TemporaryDirectory() as work:
        wav=Path(work)/'in.wav'
        with wave.open(str(wav),'wb') as w:
            w.setparams((2,2,RATE,len(tracks),'NONE','not compressed')); w.writeframes(pcm.tobytes())
        subprocess.run(['ffmpeg','-hide_banner','-v','error','-y','-i',str(wav),'-c:a','libvorbis','-q:a','2',str(OUT/(name+'.ogg'))],check=True)
n=8*RATE
t=np.arange(n)/RATE
base=noise(n,360,7400,-.52)*.63+noise(n,148,990,-.25)*.21
drizzle=(.86+.12*np.sin(t*np.pi*.75)+.066*np.sin(t*np.pi*1.25))
make('rain',np.stack([drizzle*(base+noise(n,1700,8650,-.28)*.27),
                       drizzle*(base+noise(n,1700,8650,-.28)*.27)],axis=1))
n=10*RATE;t=np.arange(n)/RATE
wind=(.69+.17*np.sin(t*np.pi*.40)+.11*np.sin(t*np.pi*.8+.8))
base=noise(n,61,810,-.62)*.81+noise(n,650,2100,-.63)*.14
make('wind',np.stack([wind*(base+noise(n,280,1300,-.3)*.14),wind*(base+noise(n,290,1300,-.3)*.18)],axis=1))
n=5*RATE;t=np.arange(n)/RATE
bump=(1-np.exp(-t*8))*np.exp(-t*1.17)*(.69+.31*np.sin(t*7.41)**2)
bump+=.30*np.clip(t-.68,0,.19)*5.0*np.exp(-np.maximum(t-.68,0)*2.1)
bum=noise(n,29,270,-.6)+.40*noise(n,163,590,-.9)
make('thunder',np.stack([bum*bump,np.roll(bum,88)*bump],axis=1))
