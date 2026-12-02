from PIL import Image
import numpy as np, os, sys
T=os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','Assets','Art','Characters','Player','rowan_tiers')
KEYS=['Idle','Walk','attack','Death','Hurt']
SWORD={(248,196,126),(224,152,78),(192,122,56),(150,88,40),(78,42,20),(225,234,242),(210,221,232),(135,108,125)}
def load(t,k): return np.array(Image.open(f'{T}/lvl{t}/Swordsman_lvl{t}_{k}_without_shadow.png').convert('RGBA'))
CORE={(248,196,126),(224,152,78),(192,122,56),(150,88,40)}
def mask(k):
    # Palette candidates, then keep only connected blobs that hold a blade-orange pixel (sword)
    # or are big (the slash arc). Isolated specks are hair/skin highlights and stay with the body.
    a=load(1,k); H,W=a.shape[:2]
    cand=np.zeros((H,W),bool); core=np.zeros((H,W),bool)
    for y in range(H):
        for x in range(W):
            if a[y,x,3]:
                c=tuple(int(v) for v in a[y,x,:3])
                if c in SWORD: cand[y,x]=True
                if c in CORE: core[y,x]=True
    m=np.zeros((H,W),bool); seen=np.zeros((H,W),bool)
    for y in range(H):
        for x in range(W):
            if cand[y,x] and not seen[y,x]:
                stack=[(y,x)]; seen[y,x]=True; comp=[]
                while stack:
                    cy,cx=stack.pop(); comp.append((cy,cx))
                    for dy in(-1,0,1):
                        for dx in(-1,0,1):
                            ny,nx=cy+dy,cx+dx
                            if 0<=ny<H and 0<=nx<W and cand[ny,nx] and not seen[ny,nx]:
                                # never let a blob cross into another 64x64 frame
                                if ny//64==y//64 and nx//64==x//64:
                                    seen[ny,nx]=True; stack.append((ny,nx))
                if any(core[p] for p in comp) or len(comp)>=14:
                    for p in comp: m[p]=True
    return m
def mix(armor,weapon,k,m):
    A=load(armor,k).copy(); W=load(weapon,k)
    A[m]=W[m]
    return A
if __name__=='__main__':
    d='/tmp/claude-0/-home-claude/c1a0601b-f1a5-5fd4-898a-22be62edeac3/scratchpad/'
    k='attack'; m=mask(k)
    combos=[(2,6),(6,1),(3,4),(1,5)]
    Z=6
    out=Image.new('RGBA',(64*Z*4,64*Z*len(combos)),(70,70,90,255))
    for i,(a,w) in enumerate(combos):
        im=Image.fromarray(mix(a,w,k,m))
        for j,(r,f) in enumerate([(2,1),(2,2),(0,2),(2,5)]):
            c=im.crop((f*64,r*64,f*64+64,r*64+64)).resize((64*Z,64*Z),Image.NEAREST)
            out.alpha_composite(c,(j*64*Z,i*64*Z))
    out.save(d+'mix_test.png')
