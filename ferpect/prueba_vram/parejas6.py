# parejas6.py (araubi, MIT): resumen de un CSV de VRAMMED6.
# Uso: python3 parejas6.py VRAMMED6.CSV [-v]
# Por cada ritmo (separacion N de la pareja): parejas sin fallo y fallos por tipo
#   S1/S2 = se pierde la 1.a / la 2.a escritura de la pareja y lo demas queda corrido
#   A1/A2 = se pierde y ademas queda una direccion sin escribir
#   K1/K2 = direccion saltada despues de la 1.a / 2.a sin perder dato
#   W     = byte que no cuadra (repetido o ajeno)
# "ancla" = fallos en las 96 escrituras seguidas a 17 T del principio.
import sys
from collections import Counter
NANCLA=96; NPAR=224; NTOT=NANCLA+2*NPAR
def load(f):
    R={}
    for l in open(f,errors='replace'):
        p=l.strip().split(',')
        if p[0]=='D' and len(p)>4 and len(p[4])>=2048:
            R[(int(p[1],16),p[2],int(p[3],16))]=bytes.fromhex(p[4][:2048])
    return R
def events(d):
    last=-1; seq=[]
    for a,v in enumerate(d):
        if last>=NTOT-1: break
        c=None
        for dd in range(last+1,min(last+10,NTOT)):
            if (dd&255)==v: c=dd;break
        # EEh es tambien el relleno: si no es justo el dato esperado, solo se toma
        # como dato cuando el byte siguiente lo confirma
        if c is not None and v==0xEE and c!=last+1:
            if not (a+1<len(d) and d[a+1]==((c+1)&255)): c=None
        if c is None:
            seq.append(('H',) if v==0xEE else ('W',v)); continue
        seq.append(('D',c)); last=c
    return seq,last
def classify(seq):
    ev=[]; last=-1
    for i,t in enumerate(seq):
        if t[0]=='D':
            n=t[1]-last-1
            nxt=seq[i+1][0] if i+1<len(seq) else None
            for j in range(n):
                ev.append((last+1+j,'A' if (nxt=='H' and j==n-1) else 'S'))
            if nxt=='H' and n>0: seq[i+1]=('h',)
            last=t[1]
        elif t[0]=='H':
            if last<NTOT-1: ev.append((last,'K'))
        elif t[0]=='W': ev.append((last,'W'))
    return ev
if __name__=='__main__':
    R=load(sys.argv[1]); verb='-v' in sys.argv
    names=sorted(set(k[1] for k in R))
    print('ritmo pasadas  parejas  bien   S1   S2   A1   A2   K1   K2    W  | ancla')
    for n in names:
        c=Counter(); np_=0; anc=0
        for k in sorted(R):
            if k[1]!=n: continue
            np_+=1; ev=classify(events(R[k])[0]); bad=set(); det=[]
            for i,ty in ev:
                if i<NANCLA: anc+=1; continue
                p=(i-NANCLA)//2; w=(i-NANCLA)%2+1; bad.add(p)
                c[ty if ty=='W' else '%s%d'%(ty,w)]+=1; det.append('%d:%s%d'%(p,ty,w))
            c['bien']+=NPAR-len(bad)
            if verb: print('   ',k,' '.join(det))
        print('%s   %4d   %6d %5d %4d %4d %4d %4d %4d %4d %4d  | %d'%(n,np_,np_*NPAR,c['bien'],c['S1'],c['S2'],c['A1'],c['A2'],c['K1'],c['K2'],c['W'],anc))
