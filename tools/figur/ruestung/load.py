import numpy as np, json
import os
ROOT=os.path.abspath(os.path.dirname(os.path.abspath(__file__))+'/../../..')
S=ROOT+'/tools/figur/quelle/waechter_teile'
i=json.load(open(S+'.json')); n=i['punkte']; m=i['dreiecke']
b=open(S+'.bin','rb').read()
V=np.frombuffer(b,'<f4',n*3,0).reshape(-1,3); N=np.frombuffer(b,'<f4',n*3,n*12).reshape(-1,3)
UV=np.frombuffer(b,'<f4',n*2,n*36).reshape(-1,2)
F=np.frombuffer(b,'<i4',m*3,n*(36+8+16+16)).reshape(-1,3)
BI=np.frombuffer(b,'<i4',n*4,n*44).reshape(-1,4); BW=np.frombuffer(b,'<f4',n*4,n*60).reshape(-1,4)
