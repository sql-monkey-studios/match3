import json,os,statistics as st,sys
D={}
for b in('random','greedy'):
  for k in('plain','light'):
    for l in open(os.path.join(sys.argv[1],f'o_{b}_{k}.txt')):
      if l.startswith('R|'):
        _,_,_,a,j=l.split('|',4); D.setdefault((k,int(a),b),[]).append(json.loads(j))
def at(r,B):
  s=0
  for sp,sc in r:
    if sp<=B: s=sc
  return s
SP={('plain',2):1,('plain',3):1,('plain',4):1,('plain',5):2,('plain',6):2,('plain',8):3,('light',5):1,('light',6):2,('light',8):2}
def ev(r,B,T):
  for sp,sc in r:
    if sp>B: break
    if sc>=T: return B-sp
  return None
curves={'old20':(20,[334,600,1100,1900,3300,5700,9700,16000]),
}
for a in sys.argv[2:]:
  n,B,t=a.split(':'); curves[n]=(int(B),[int(x) for x in t.split(',')])
print('median cumulative score at 16 swaps [p10]')
for k in('plain','light'):
  for a in(1,2,3,4,5,6,8):
    print(k,a,*[f"{b}: {st.median([at(r,16) for r in D[k,a,b]]):.0f} [{sorted(at(r,16) for r in D[k,a,b])[5]}]" for b in('random','greedy')])
for n,(B,T) in curves.items():
  print('==',n,B,T,'win% / median swaps left on a win, rounds x0.9 x1.0 x1.1; then boss 12-ish')
  for k in('plain','light'):
    for a in(1,2,3,4,5,6,8):
      o=[]
      for b in('random','greedy'):
        for m in(.9,1,1.1):
          e=[ev(r,B-SP.get((k,a),0),int(T[a-1]*m)) for r in D[k,a,b]]; w=[x for x in e if x is not None]
          o.append(f"{100*len(w)//len(e)}/{st.median(w) if w else '-'}")
        e=[ev(r,max(8,13-a),int(T[a-1]*1.1)) for r in D[k,a,b]]; o.append('TD%d%%'%(100*sum(x is not None for x in e)//len(e))); o.append('|')
      print(k,a,*o)
