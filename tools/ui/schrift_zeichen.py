## Schrift „Ashen“ aus Max' Musterbild, Schritt 1: Lage jedes Buchstabens im Bild finden (Zeilen fest, Zeichen = zusammenhängende Flecken).
## Aufruf: python3 schrift_zeichen.py docs/konzept/ki/ui/schrift_vorlage.jpg zeichen.json
import cv2, numpy as np, json, sys
im=cv2.imread(sys.argv[1],0)
out=sys.argv[2]
X0,X1=150,1560
rows={'U1':(800,940,"ABCDEFG"),'U2':(953,1093,"HIJKLMN"),'U3':(1113,1250,"OPQRSTU"),'U4':(1266,1405,"VWXYZ"),
'l1':(1500,1608,"abcdefghijklm"),'l2':(1612,1708,"nopqrstuvwxyz"),'n':(1800,1880,"0123456789"),'p':(1890,1990,".,:;!?&-_+=/*#")}
res={}
for k,(y0,y1,chars) in rows.items():
    sub=(im[y0:y1,X0:X1]>130).astype(np.uint8)
    n,lab,st,_=cv2.connectedComponentsWithStats(sub,8)
    comps=[st[i] for i in range(1,n) if st[i][4]>15]
    comps.sort(key=lambda s:s[0])
    groups=[]
    for s in comps:
        x,y,w,h,a=s
        if groups and x < groups[-1][1]+2 and x+w>groups[-1][0]-2:
            g=groups[-1]; g[0]=min(g[0],x); g[1]=max(g[1],x+w)
        else: groups.append([x,x+w])
    print(k,len(groups),len(chars))
    for (a,b),c in zip(groups,chars):
        col=sub[:,a:b]
        ys=np.where(col.any(1))[0]
        res[c]={'row':k,'x':int(a+X0),'w':int(b-a),'top':int(ys[0]+y0),'bot':int(ys[-1]+y0)}
json.dump(res,open(out,'w'),indent=0)
