"""Masken und Umrisse der Teile in Max' Vorbild. ORT = Ordner mit den Arbeitsdateien (nicht im Repo: Projektdateien look/ashen_v2/werkzeug/teile).
Aufruf aller Skripte hier aus dem Projektordner: python3 tools/look/bild/<baeume|kulisse|boden>.py ORDNER, danach godot --headless --import"""
import cv2,gzip,pickle,sys,numpy as np
ORT=sys.argv[1].rstrip('/')+'/'
C=cv2.imread(ORT+'cold_hi.png');T,F,TB,turm,tv=pickle.load(gzip.open(ORT+'teile2.pkl.gz'));z=np.load(ORT+'masks.npz');mid=z['mid']>0
R=cv2.imread(ORT+'ref1920.png');R2=cv2.resize(R,(3840,2152),interpolation=cv2.INTER_CUBIC)
def poly(p):
    m=np.zeros((1076,1920),np.uint8);cv2.fillPoly(m,[np.array(p,np.int32)],1);return m>0
P={
'ruine':(mid&poly([(380,30),(735,30),(735,350),(790,430),(800,520),(835,540),(835,638),(780,655),(700,705),(640,690),(560,700),(420,695),(385,600)])),
'altar':(mid&poly([(1140,445),(1140,290),(1180,120),(1345,120),(1400,190),(1480,200),(1500,330),(1390,355),(1440,380),(1445,480),(1350,540),(1240,520),(1230,460)])),
'bank':poly([(1195,1076),(1190,810),(1290,780),(1380,735),(1400,690),(1520,675),(1700,670),(1860,690),(1860,1076)]),
'buckel':poly([(1590,700),(1590,600),(1740,470),(1745,400),(1800,378),(1860,378),(1885,410),(1885,700)]),
'links':poly([(0,1000),(0,640),(60,645),(130,700),(180,760),(200,840),(200,940),(120,1000)]),
'wrack':mid&poly([(940,500),(930,440),(1130,360),(1140,450),(1000,500)]),
'baum_gross':turm}
for k in T: P.setdefault(k,T[k])
for k in F: P['f_'+k]=F[k]
