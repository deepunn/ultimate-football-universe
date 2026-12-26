import wave, struct, math, os, random

SR=44100
random.seed(42)

def write_wav(path, samples):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with wave.open(path,'w') as w:
        w.setnchannels(2); w.setsampwidth(2); w.setframerate(SR)
        for l,r in samples:
            l=max(-1,min(1,l)); r=max(-1,min(1,r))
            w.writeframes(struct.pack('<hh', int(l*32767), int(r*32767)))
    print(path, os.path.getsize(path))

def env(i,n,a=0.01,d=0.05,s=0.7,r=0.2):
    t=i/SR; dur=n/SR
    if t<a: return t/max(a,1e-6)
    if t<a+d: return 1-(1-s)*((t-a)/max(d,1e-6))
    if t>dur-r: return max(0,s*((dur-t)/max(r,1e-6)))
    return s

def noise(): return random.uniform(-1,1)

def tone(freq,t,kind='sine'):
    if kind=='sine': return math.sin(2*math.pi*freq*t)
    if kind=='square': return 1.0 if math.sin(2*math.pi*freq*t)>=0 else -1.0
    if kind=='saw': return 2*((freq*t)%1)-1
    return math.sin(2*math.pi*freq*t)

def make_crowd_tension(sec=6.0):
    n=int(SR*sec); out=[]
    for i in range(n):
        t=i/SR
        base=(noise()*0.15 + noise()*0.1) * (0.6+0.4*math.sin(2*math.pi*0.5*t))
        murmur=0.08*math.sin(2*math.pi*180*t+0.3*math.sin(2*math.pi*0.7*t))
        v=(base+murmur)*env(i,n,0.3,0.3,0.8,0.5)
        out.append((v,v*0.98))
    return out

def make_crowd_miss(sec=2.5):
    n=int(SR*sec); out=[]
    for i in range(n):
        t=i/SR
        v=noise()*0.25*math.exp(-2.2*t) + 0.05*math.sin(2*math.pi*220*t)*math.exp(-3*t)
        out.append((v,v*0.97))
    return out

def make_save(sec=1.2):
    n=int(SR*sec); out=[]
    for i in range(n):
        t=i/SR
        thump=math.sin(2*math.pi*90*t)*math.exp(-10*t)*0.7
        glove=noise()*0.2*math.exp(-18*t)
        v=thump+glove
        out.append((v,v*0.95))
    return out

def make_card(sec=1.0):
    n=int(SR*sec); out=[]
    for i in range(n):
        t=i/SR
        whistle= (math.sin(2*math.pi*2800*t)+0.5*math.sin(2*math.pi*5600*t))*0.12*env(i,n,0.01,0.02,0.8,0.2)
        v=whistle
        out.append((v,v))
    return out

def make_sub(sec=1.4):
    n=int(SR*sec); out=[]
    for i in range(n):
        t=i/SR
        beep=0.0
        for start,f in [(0.0,880),(0.2,988),(0.4,1174)]:
            if start<=t<start+0.12:
                tt=t-start
                beep += math.sin(2*math.pi*f*tt)*0.18*env(int(tt*SR), int(0.12*SR),0.005,0.01,0.8,0.05)
        v=beep
        out.append((v,v))
    return out

def make_halftime_sting(sec=2.8):
    n=int(SR*sec); out=[]
    notes=[392,494,587,784]
    for i in range(n):
        t=i/SR
        v=0
        for idx,f in enumerate(notes):
            start=idx*0.25
            if t>=start:
                tt=t-start
                v += math.sin(2*math.pi*f*tt)*0.08*math.exp(-0.8*tt)
        v += noise()*0.01
        out.append((v*0.9,v*0.9))
    return out

def make_match_start(sec=2.0):
    n=int(SR*sec); out=[]
    for i in range(n):
        t=i/SR
        # two short whistles
        wv=0
        for start,dur in [(0.0,0.25),(0.45,0.6)]:
            if start<=t<start+dur:
                tt=t-start
                wv += (math.sin(2*math.pi*2600*tt)+0.4*math.sin(2*math.pi*5200*tt))*0.14*env(int(tt*SR),int(dur*SR),0.01,0.02,0.8,0.08)
        crowd=noise()*0.03*min(1,t*2)
        v=wv+crowd
        out.append((v,v))
    return out

def make_notification(sec=0.5):
    n=int(SR*sec); out=[]
    for i in range(n):
        t=i/SR
        v=(math.sin(2*math.pi*1046*t)*math.exp(-8*t) + 0.5*math.sin(2*math.pi*1568*t)*math.exp(-10*t))*0.2
        out.append((v,v))
    return out

def make_back(sec=0.25):
    n=int(SR*sec); out=[]
    for i in range(n):
        t=i/SR
        v=math.sin(2*math.pi*(600-300*t/max(0.001,sec))*t)*math.exp(-12*t)*0.18
        out.append((v,v))
    return out

def make_goal_home(sec=3.5):
    n=int(SR*sec); out=[]
    for i in range(n):
        t=i/SR
        roar=noise()*0.35*min(1,t*4)*math.exp(-0.25*max(0,t-0.8))
        chant=0.12*math.sin(2*math.pi*220*t)* (0.5+0.5*math.sin(2*math.pi*2*t)) * min(1,t*2) * math.exp(-0.15*t)
        v=roar+chant
        out.append((v,v*0.96))
    return out

outdir = os.path.join('godot','assets','audio')
jobs=[
    ('crowd_tension.wav', make_crowd_tension()),
    ('crowd_miss.wav', make_crowd_miss()),
    ('save.wav', make_save()),
    ('card_whistle.wav', make_card()),
    ('substitution.wav', make_sub()),
    ('halftime_sting.wav', make_halftime_sting()),
    ('match_start.wav', make_match_start()),
    ('notification.wav', make_notification()),
    ('ui_back.wav', make_back()),
    ('crowd_goal_home.wav', make_goal_home()),
]
for name,samples in jobs:
    write_wav(os.path.join(outdir,name), samples)
