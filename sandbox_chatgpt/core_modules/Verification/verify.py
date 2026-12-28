"""Numerical mirror. Run without -O. No downloads."""
from pathlib import Path
import math as m
import json
import numpy as np
from itertools import product

if not __debug__:
    raise RuntimeError("Run without -O")
F = Path(__file__).resolve().parents[1] / "Tests" / "Fixtures"
checks = 0


def check(ok, name):
    global checks
    if not ok:
        raise AssertionError(name)
    checks += 1


def fft(x, inverse=False):
    n = len(x)
    order = np.array([0])
    while len(order) < n:
        order = np.r_[order * 2, order * 2 + 1]
    a = x[order].astype(complex)
    size = 2
    while size <= n:
        b = a.reshape(-1, size)
        u = b[:, :size//2].copy()
        w = np.exp((2j if inverse else -2j)*m.pi*np.arange(size//2)/size)
        v = w * b[:, size//2:]
        b[:, :size//2], b[:, size//2:] = u+v, u-v
        size *= 2
    return a/n if inverse else a


def conv(x, h):
    length = len(x)+len(h)-1
    n = 1 << (length-1).bit_length()
    return fft(fft(np.pad(x, (0,n-len(x)))) * fft(np.pad(h, (0,n-len(h)))), True).real[:length]


def probe(fs, lo, hi, seconds, tail, fade=.01):
    if not (1 <= lo < hi < fs/2 and 0 < fade < seconds/2):
        raise ValueError("band")
    n, size = int(seconds*fs), int(.025*fs)
    k = n/fs/m.log(hi/lo)

    def window(count, width):
        i = np.arange(count)
        return .5-.5*np.cos(m.pi*np.minimum(1,np.minimum(i,count-1-i)/width))
    t = np.arange(n)/fs
    x = .7*window(n,int(fade*fs))*np.sin(2*m.pi*lo*k*np.expm1(t/k))
    inv = x[::-1]*np.exp(-t/k)
    inv /= sum(x[::-1]*inv)
    i = np.arange(size)
    chirp = .55*window(size,size//8)*np.sin(2*m.pi*(.38*i-.09*i*i/size))
    silence = np.zeros(int(.15*fs))
    first = len(silence)
    start = first*2+size
    end = start+n+int(tail*fs)
    return np.r_[silence,chirp,silence,x,np.zeros(int(tail*fs)),chirp,np.zeros(int(.05*fs))],x,inv,chirp,first,start,end


def align(rec, p, fs):
    _,_,_,marker,first,start,end = p
    size, span = len(marker),end-first
    def locate(l,r):
        l,r = max(0,l),min(r,len(rec)-size)
        y = rec[l:r+size]
        if len(y)<size:
            raise ValueError("missing")
        energy = np.r_[0,np.cumsum(y*y)]
        local = energy[size:]-energy[:-size]
        corr = abs(conv(y,marker[::-1])[size-1:len(y)]) / np.sqrt(np.maximum(1e-14,local*sum(marker**2)))
        if max(corr)<.40:
            raise ValueError("sync")
        i = int(np.argmax(corr))
        off = 0.
        if 0<i<len(corr)-1:
            raw = conv(y,marker[::-1])[size-1:len(y)]
            u,v,w = raw[i-1:i+2]
            off = .5*(u-w)/(u-2*v+w)
        return l+i+off,min(1,max(corr))
    a,qa = locate(0,min(first+int(1.5*fs),len(rec)-size-span+span//100))
    b,qb = locate(round(a)+span-span//100,round(a)+span+span//100)
    ratio = (b-a)/span
    if abs(ratio-1)>.005:
        raise ValueError("clock")
    t = a+(np.arange(start,end)-first)*ratio
    j = t.astype(int)
    u = t-j
    v0,v1,v2,v3 = [rec[j+k] for k in (-1,0,1,2)]
    y = v1+.5*u*((v2-v0)+u*((2*v0-5*v1+4*v2-v3)+u*(3*(v1-v2)+v3-v0)))
    return a-first*ratio,(ratio-1)*1e6,min(qa,qb),y


def peaks(ir, fs):
    v = abs(ir)
    ids = [0]+[i for i in range(1,min(len(v)-1,int(.08*fs)+1))
               if v[i]>=v[0]*10**(-24/20) and v[i]>v[i-1] and v[i]>=v[i+1]]
    return [(i,20*m.log10(v[i]/v[0]), min(i-ids[j-1],ids[j+1]-i if j+1<len(ids) else 1e9)*1000 < .7*fs)
            for j,i in enumerate(ids) if j]


def decay(ir, fs):
    power,block = ir**2,int(fs/100)
    count = len(ir)//block
    bins = power[:count*block].reshape(count,block).mean(axis=1)
    top = max(bins)
    if top<=1e-20:
        raise ValueError("silence")
    tail = max(3,count//10)
    noise = max(top*1e-14,sorted(bins[-tail:])[tail//2])
    stop = next((i for i in range(np.argmax(bins),count-2) if max(bins[i:i+3])<=2*noise),count)
    cut = stop*block
    energy = np.cumsum(power[:cut][::-1])[::-1]
    if not cut:
        raise ValueError("noise")
    db = 10*np.log10(np.maximum(1e-20,energy/energy[0]))

    def reg(a,b):
        if 10*m.log10(top/noise)<b+10 or db[-1]>-b:
            return None
        l,r = np.argmax(db<=-a),np.argmax(db<=-b)
        if r-l<10 or cut-r<max(block,(r-l)//3):
            return None
        x = np.arange(l,r+1)-(r+l)*.5
        y = db[l:r+1]-db[l:r+1].mean()
        xx,xy,yy = np.sum(x*x),np.sum(x*y),np.sum(y*y)
        if xy>=0 or yy<=0 or xy**2/(xx*yy)<.95:
            return None
        return -60*xx/(fs*xy)

    def fit(a,b):
        v = [reg(a,b),reg(a+1,b),reg(a,b-1)]
        l,r = np.argmax(db<=-a),np.argmax(db<=-b)
        if None in v or r-l<31:
            return None
        length = r-l+1
        x = np.arange(length,dtype=float)
        estimates = []
        for j in range(8):
            use = (x<j*length//8) | (x>=(j+1)*length//8)
            u,w = x[use],db[l:r+1][use]
            cov = (u*w).sum()-u.sum()*w.mean()
            if cov>=0:
                return None
            estimates.append(-60*((u*u).sum()-u.sum()*u.mean())/(fs*cov))
        margin = 2.365*m.sqrt(.875*sum((estimates-np.mean(estimates))**2))
        residual = db[l:r+1]-db[l:r+1].mean()+60*(x-x.mean())/(fs*v[0])
        energy = sum(residual**2)
        def rho(k):
            return sum(residual[k:]*residual[:-k])/energy if energy>1e-20*length else None
        one,blocklag = rho(1),rho(length//8)
        warning = one is None or blocklag is None or abs(one)>=.5 or abs(blocklag)>=.2
        return v[0],min(v),max(v),max(0,v[0]-margin),v[0]+margin,one,blocklag,warning
    return cut/fs,[fit(0,10),fit(5,25),fit(5,35)],db


def must_fail(f):
    try:
        f()
    except ValueError:
        return True
    return False


fs = 48000
p = probe(fs,20,20000,1,.4)
play,x,inv,marker,first,start,end = p
check(max(abs(x[[0,-1]]))==0,"fade")
check(must_fail(lambda:probe(fs,20,24000,1,.4)),"Nyquist")
check(abs(conv(x,inv)[len(x)-1]-1)<1e-9,"inverse")
check(np.allclose(conv([1.,2.,-3.],[.5,3.]),[.5,4.,4.5,-9.]),"FFT")
response = np.zeros(601)
response[[0,240,576,600]] = [1,.5,-.3,.22]
rec = np.r_[np.zeros(4800),np.convolve(play,response)]
lat,ppm,score,y = align(rec,p,fs)
check(abs(lat-4800)<1 and abs(ppm)<1,"latency")
ir = conv(y,inv)[len(x)-1:len(y)]
events = peaks(ir,fs)
print(f"Sync {lat/fs*1000:.6f} ms, correlation {score:.8f}, direct {ir[0]:.9f}")
for idx,gain,close in [(240,.5,False),(576,.3,True),(600,.22,True)]:
    at,db,flag = min(events,key=lambda e:abs(e[0]-idx))
    err = db-20*m.log10(gain)
    print(f"Echo {at/fs*1000:.6f} ms, error {at-idx} samples, {db:.6f} dB, error {err:+.6f} dB, close={flag}")
    check(abs(at-idx)<=1 and abs(err)<.2 and flag==close,"echo")
ratio = 1.0003
drifted = np.r_[np.zeros(4800), np.interp(np.arange(int(len(play)*ratio))/ratio,np.arange(len(play)),play)]
lat,ppm,score,y = align(drifted,p,fs)
print(f"Clock +300 ppm -> {ppm:.6f} ppm, latency {lat/fs*1000:.6f} ms, corr {score:.6f}")
check(abs(ppm-300)<20 and abs(lat-4800)<2,"drift")
check(must_fail(lambda:align(np.zeros_like(play),p,fs)),"no sync")
check(must_fail(lambda:align(np.r_[play[:end],np.zeros(len(play)-end)],p,fs)),"lost end")
def clipped(x,rail=.999):
    return max(abs(x))>=rail or any(abs(x[i])>=.8*rail and x[i]==x[i-1]==x[i-2]==x[i-3] for i in range(3,len(x)))
check(clipped(np.array([.001,.001,.85,.85,.85,.85])),"flat top")
samples = np.r_[np.full(200,.001),np.full(200,.1),1.]
noise = np.mean(samples[:200]**2)
snr = 10*m.log10((np.mean(samples[200:400]**2)-noise)/noise)
print(f"SNR {snr:.9f} dB, clipping {max(abs(samples))>=.999}")
check(abs(snr-39.99956568)<1e-7 and clipped(samples) and not clipped(samples[:-1]),"quality")
check([f<60 for f in (49,59,60,61)]==[True,True,False,False],"phone mask")
for rt,duration in [(.6,1.2),(1.2,2.4),(6.8,8),(6.8,2)]:
    t = np.arange(int(duration*8000))/8000
    signal = np.exp(-m.log(1000)*t/rt)+.0001*np.where(np.arange(len(t))%2,1,-1)
    cut,results,db = decay(signal,8000)
    print(f"RT={rt}, duration={duration}, cutoff={cut:.3f}, EDT/T20/T30",["nil" if v is None else f"{v[0]:.9f} [{v[1]:.9f},{v[2]:.9f}]" for v in results])
    check(np.all(np.diff(db)<=0) and db[0]==0,"Schroeder")
    if duration<rt:
        check(results[1:]==[None,None],"reject short")
    else:
        check(all(v is not None and abs(v[0]-rt)<rt*.01 and v[1]<=v[0]<=v[2] for v in results),"regression")
check(must_fail(lambda:decay(np.zeros(8000),8000)),"silence")

# Independent noisy IR and end-to-end masking
rng = np.random.default_rng(42)
t = np.arange(24000)/12000
ir_random = rng.normal(size=t.size)*np.exp(-m.log(1000)*t/.85)+rng.normal(size=t.size)*.0003
cut,est,_ = decay(ir_random,12000)
check(all(v[3]<=v[0]<=v[4] and v[4]>v[3] for v in est),"jackknife")
print("T20 jackknife approx 95%%: %.9f .. %.9f s"%(est[1][3],est[1][4]))
print("Gaussian tail RT 0.85 s, cutoff",cut,"EDT/T20/T30",[round(float(v[0]),8) for v in est])
check(abs(est[1][0]-.85)<.05,"random tail")


def parse(text, angle):
    if angle not in (0,90):
        raise ValueError("orientation")
    rows = []
    for line in text.replace('\ufeff','').splitlines():
        s = line.split('#')[0].split('*')[0].strip()
        if not s:
            continue
        ws = s.split()
        if ';' in s:
            fields = s.split(';')
        elif len(ws)>1 and not any(w.startswith(',') or w.endswith(',') for w in ws):
            fields = ws
        else:
            fields = s.split(',')
        if not rows and fields[0][:1].isalpha() and fields[0].lower() not in ('nan','inf','infinity'):
            continue
        v = [float(t.replace(',','.')) for t in fields]
        if len(v) not in [2,3] or not all(map(m.isfinite,v)):
            raise ValueError("fields")
        if not (rows[-1][0] if rows else 0)<v[0]<=1e6 or abs(v[1])>120:
            raise ValueError("range")
        if len(v)==3:
            if abs(v[2])>1e7:
                raise ValueError("phase")
            if rows and len(rows[-1])==3:
                p = rows[-1][2]
                v[2] = p+m.remainder(v[2]-p,360)
        rows.append(v)
    if len(rows)<2:
        raise ValueError("length")
    return angle,rows


def interpolate(rows,hz):
    if not rows[0][0]<=hz<=rows[-1][0]:
        raise ValueError("range")
    for a,b in zip(rows,rows[1:]):
        if a[0]<=hz<=b[0]:
            if hz in (a[0],b[0]):
                return (a if hz==a[0] else b)[1:]
            t = m.log(hz/a[0])/m.log(b[0]/a[0])
            return [x+t*(y-x) for x,y in zip(a[1:],b[1:])]


for s in ["# test\n*90\nHz dB phase\n100,0\t-2,0\t170\n10000 4 -170", "100,-2,170\n10000,4,-170", "100;-2,0;170\n10000;4;-170"]:
    angle,rows = parse(s,90)
    mid = interpolate(rows,1000)
    check(angle==90 and mid==[1,180],"phase")
print("Interpolation at 1000 Hz",mid,"dB / degrees")
check(interpolate(parse("10 1\n100 3",0)[1],10)==[1],"no phase")
invalid = ["10 0\n10 1","10 0\n9 1","10 nan\n20 1","10 0\n20 inf","NaN 2\n20 0","10 121\n20 0","10 0","10 0\n20 0 0 2"]
for s in invalid:
    check(must_fail(lambda:parse(s,0)),s)
check(must_fail(lambda:interpolate(rows,1)),"no extrapolation")
print("Calibration rejected",len(invalid),"/",len(invalid),"invalid inputs")


def validate(r):
    errors,warnings = set(),set()
    v = [p[:2] for p in r['polygon']]
    n = len(v)-1
    eps = 1e-8
    if r['unit']!='m' or r.get('version',1) not in (1,2):
        errors.add('unit/version')
    if not 3<=n<=512 or any(len(p) not in (2,3) or (len(p)==3 and abs(p[2])>=eps)
                          or any(abs(u)>10000 or not m.isfinite(u) for u in p) for p in r['polygon']):
        return {'vertex'},warnings
    if m.dist(v[0],v[-1])>=eps:
        return {'open'},warnings
    def cross(a,b,p):
        return (b[0]-a[0])*(p[1]-a[1])-(b[1]-a[1])*(p[0]-a[0])
    def on(a,b,p):
        return abs(cross(a,b,p))<eps and all(min(x,y)-eps<=z<=max(x,y)+eps for x,y,z in zip(a,b,p))
    def intersects(a,b,c,d):
        return on(a,b,c) or on(a,b,d) or on(c,d,a) or on(c,d,b) or (
            cross(a,b,c)*cross(a,b,d)<0 and cross(c,d,a)*cross(c,d,b)<0)
    lengths = [m.dist(a,b) for a,b in zip(v,v[1:])]
    for i,(a,b) in enumerate(zip(v,v[1:])):
        c = v[(i+2)%n]
        if lengths[i]<.001 or on(a,b,c) or on(b,c,a):
            errors.add("edge")
        for j in range(i+2,n):
            if (i,j)!=(0,n-1) and intersects(a,b,v[j],v[j+1]):
                return {"cross"},warnings
    if abs(sum(cross([0,0],a,b) for a,b in zip(v,v[1:])))<eps:
        errors.add('area')
    if errors:
        return errors,warnings
    h = r.get('height',m.inf)
    if 'height' not in r:
        warnings.add('height')
    elif not 0<h<=100:
        errors.add('height')
    if 'materials' not in r:
        warnings.add('materials')
    elif len(r['materials'])!=n:
        errors.add('materials')
    d = r.get('diagonals')
    if d is None:
        warnings.add('diagonals')
    elif len(d)!=2 or min(d)<=0:
        errors.add('diagonals')
    else:
        for i in [0,1]:
            expected = m.dist(v[i],v[i+2])
            if abs(d[i]-expected)>max(.03,expected*.01):
                warnings.add('diagonals')
        if n==4 and abs(d[0]-d[1])>max(d)*.01:
            warnings.add("square")
    if n==4 and max(lengths)/min(lengths)<=1.05:
        warnings.add('modes')
    if not any(o['kind']=='porta' for o in r.get('openings',[])):
        warnings.add('door')
    for o in r.get('openings',[]):
        j = o['wall']
        if o.get('unit','m')!='m':
            errors.add('unit')
        if not 0<=j<n or o['width']<=0 or o['offset']<0 or o['offset']+o['width']>lengths[j]+eps or o.get('sill',0)<0 or o.get('height',1)<=0 or o.get('sill',0)+o.get('height',0)>h+eps:
            errors.add('opening')
        if o.get('state','sconosciuto')=='sconosciuto':
            warnings.add('state')
        if o['kind']=='finestra' and o.get('curtain','sconosciuto')=='sconosciuto':
            warnings.add('curtain')
    def inside(p):
        if len(p)!=3 or not -eps<=p[2]<=h+eps or not all(abs(x)<=10000 for x in p):
            return False
        x,y,_ = p
        odd = False
        for a,b in zip(v,v[1:]):
            if on(a,b,p):
                return True
            if (a[1]>y)!=(b[1]>y) and x<a[0]+(y-a[1])*(b[0]-a[0])/(b[1]-a[1]):
                odd = not odd
        return odd
    def box(obj):
        c,d = obj['center'],obj['size']
        if obj.get('unit','m')!='m':
            errors.add('unit')
        if len(d)!=3 or not inside(c) or not all(0<u<=1000 for u in d):
            errors.add('box')
            return
        for k in product([-.5,.5],repeat=3):
            if not inside([x+y*z for x,y,z in zip(c,d,k)]):
                errors.add('box')
                return
        for a,b in zip(v,v[1:]):
            low,high = 0,1
            for i in [0,1]:
                delta,x,radius = b[i]-a[i],c[i]-a[i],d[i]/2-eps
                if abs(delta)<eps:
                    if abs(x)>=radius:
                        high = -1
                else:
                    l,u = sorted(((x-radius)/delta,(x+radius)/delta))
                    low,high = max(low,l),min(high,u)
            if low<high:
                errors.add('wall')
    if not inside(r['p0']):
        errors.add('p0')
    for obj in r.get('furniture',[]):
        box(obj)
    for s in r['speakers']:
        if s.get('unit','m')!='m':
            errors.add('unit')
        box(s['box'])
        if not inside(s['acousticCenter']):
            errors.add('speaker')
        elif s['role']=='sub' and min(m.dist(q,s['acousticCenter'][:2]) for q in v)<.5:
            warnings.add('sub')
    if not r['speakers']:
        warnings.add('speakers')
    return errors,warnings


files = sorted(F.glob('*.json'))
check(len(files)==5,"fixtures")
for path,expected in zip(files,[set(),set(),{'open'},{'cross'},{'p0','speaker','unit'}]):
    e,w = validate(json.loads(path.read_text()))
    print(path.name,"errors",sorted(e),"warnings",sorted(w))
    check(e==expected,path.name)
room = json.loads(files[0].read_text())
room['openings'][0]['wall'] = 99
check("opening" in validate(room)[0],"wall index")
room['openings'] = []
room['speakers'][0]['box']['center'][0] = .01
check("box" in validate(room)[0],"outside box")
notch = dict(unit='m',polygon=[[0,0],[4,0],[4,4],[1.6,4],[1.6,2],[1.4,2],[1.4,4],[0,4],[0,0]],
             p0=[2,2,1],speakers=[],furniture=[dict(center=[2,2,.5],size=[2,2,1])])
check("wall" in validate(notch)[0],"concave notch")


def knock(samples, rate=100, rail=2):
    if not 80<=rate<=400 or len(samples)<rate or not all(map(m.isfinite,samples)):
        return 'inconcludente',0,[],0
    pre = int(rate*.2)
    x = abs(samples-sorted(samples[:pre])[pre//2])
    floor = max(.002,1.4826*sorted(x[:pre])[pre//2])
    trigger = max(.06,8*floor)
    i,candidates = pre,[]
    while i<len(x):
        nearby = .35*x[candidates[-1]] if candidates and i-candidates[-1]<int(.16*rate) else 0
        if x[i]<max(trigger,nearby):
            i += 1
            continue
        k = i+int(np.argmax(x[i:i+int(.04*rate)]))
        candidates.append(k)
        i = k+int(.04*rate)
        while i<len(x) and x[i]>.3*x[k]:
            i += 1
    ratios,rejected = [],0
    for j,k in enumerate(candidates):
        a,b = k-int(.02*rate),k+int(.16*rate)
        if ((j and k-candidates[j-1]<.35*rate) or
            (j+1<len(candidates) and candidates[j+1]-k<.35*rate)
            or b>len(x) or max(abs(samples[a:b]))>=.98*rail):
            rejected += 1
            continue
        t = k+int(.03*rate)
        ratios.append(m.sqrt(max(0,np.mean(x[t:b]**2)-floor**2))/x[k])
    if len(ratios)>=2 and max(ratios)-min(ratios)<=.08:
        score = min(.8,.55+.08*len(ratios)-2*(max(ratios)-min(ratios)))
        if max(ratios)<=.045:
            return 'probabile_rigida',score,ratios,rejected
        if min(ratios)>=.12:
            return 'probabile_cava_leggera',score,ratios,rejected
    return 'inconcludente',0,ratios,rejected


for tail,indices,amplitude,expected,reject in [
    (.01,[40,110,180],1,'probabile_rigida',0),
    (.2,[40,110,180],1,'probabile_cava_leggera',0),
    (.08,[40,110],1,'inconcludente',0),
    (.01,[40,60,180],1,'inconcludente',2),
    (.01,[40,110,180],2,'inconcludente',3),
    (.01,[],1,'inconcludente',0)]:
    samples = np.zeros(250)
    for k in indices:
        samples[k] = amplitude
        samples[k+1:k+16] = tail
    label,score,ratios,rejected = knock(samples)
    print("Knock",tail,indices,amplitude,label,f"{score:.3f}",len(ratios),"accepted",rejected,"rejected",f"{ratios[0]:.7f}" if ratios else "-")
    check(label==expected and reject==rejected,"knock")
n = np.arange(250)
check(np.allclose(np.cos(2*m.pi*70*n/100),np.cos(2*m.pi*30*n/100)),"alias 70/30")
print("Nyquist 100 Hz -> 50 Hz, 70 Hz aliases to 30 Hz")

# Identical seeded low-pass background and sample clock for XCTest.
def noisy_case(target, drift, speaker=False):
    factor = 1+drift*1e-6
    clean = np.convolve(play,response)
    clean = np.r_[np.zeros(4800),np.interp(np.arange(int(len(clean)*factor))/factor,np.arange(len(clean)),clean)]
    if speaker:
        # Equivalent low-pass FIR and DC blocking applied at source, before the clock.
        filtered = np.convolve(play,response)
        filtered = np.convolve(filtered,[.125,.375,.375,.125])[:len(filtered)]
        prev = 0.
        for j in range(len(filtered)):
            prev += .011*(filtered[j]-prev)
            filtered[j] -= prev
        clean = np.r_[np.zeros(4800),np.interp(np.arange(int(len(filtered)*factor))/factor,np.arange(len(filtered)),filtered)]
    signal = slice(4800+round(start*factor),4800+round((start+len(x))*factor))
    state, memory = 1234567, 0.
    noise = np.empty_like(clean)
    for i in range(len(noise)):
        state = (1664525*state+1013904223) & 0xffffffff
        memory = .82*memory+(state/2147483648.-1)
        noise[i] = memory
    noise *= np.linalg.norm(clean[signal])/np.linalg.norm(noise[signal])*10**(-target/20)
    mixed = .5*(clean+noise)
    measured = 10*m.log10(np.mean(clean[signal]**2)/np.mean(noise[signal]**2))
    delay,dr,confidence,corr = align(mixed,p,fs)
    v = conv(corr,inv)[len(x)-1:len(corr)]
    if speaker: v = v[np.argmax(abs(v[:32])):]
    found = peaks(v,fs)
    print(f"SNR {measured:.4f}, drift {drift} -> {dr:.6f} ppm, delay {delay/fs*1000:.6f} ms, sync {confidence:.5f}, total candidates {len(found)}")
    ambiguous = [e for e in found if e[0]*1000 < .7*fs]
    found = [e for e in found if e[0]*1000 >= .7*fs]
    print("  unresolved near direct (samples)",[e[0] for e in ambiguous])
    check(len(found)==3 and all(z[2] for z in ambiguous),"candidate count")
    check(abs(dr-drift)<(15 if speaker else 4) and abs(delay-4800)<2 and not clipped(mixed),"noisy clock")
    for idx,amp,close in [(240,.5,False),(576,.3,True),(600,.22,True)]:
        at,db,flag = min(found,key=lambda q: abs(q[0]-idx))
        check(abs(at-idx)<=1 and abs(db-20*m.log10(amp))<.5 and flag==close,"noisy echo")
        print(f"  {at/fs*1000:.6f} ms / {db:.6f} dB / delta {db-20*m.log10(amp):+.6f} dB / close={flag}")
for case in [(25,0),(27,300),(30,-300)]:
    noisy_case(*case)

for name,item in zip(["EDT","T20","T30"],est):
    print(f"{name} residual rho1={item[5]:.6f}, rhoBlock={item[6]:.6f}, warning={item[7]}")
    check(item[7],"warn correlated residuals")
t = np.arange(16000)/8000
_,modulated,_ = decay((1+.15*np.sin(2*m.pi*12*t))*np.exp(-m.log(1000)*t/.85),8000)
for item in modulated:
    check(item is not None and item[5]>.5 and item[7],"modulated decay")
print("Band-limited speaker 84 Hz high-pass + 10 kHz FIR rolloff")
noisy_case(27,300,True)
print(f"PASS {checks}/{checks}")
