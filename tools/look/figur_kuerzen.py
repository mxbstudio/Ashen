## 42. Chat: behält in einer .glb nur die genannten Animationen. Danach `npx @gltf-transform/cli prune ein.glb aus.glb`.
## python3 tools/look/figur_kuerzen.py UAL2_Standard.glb /tmp/a.glb Idle_Lantern_Loop,Sword_Regular_A,… [ohne_mesh]
## ohne_mesh: nur die Animationen (arbeit.glb, bewegung.glb), danach noch `gltf-transform resample`.
import json,struct,sys
src,dst=sys.argv[1],sys.argv[2]; keep=set(sys.argv[3].split(','))
d=open(src,'rb').read(); l=struct.unpack('<I',d[12:16])[0]; j=json.loads(d[20:20+l]); rest=d[20+l:]
j['animations']=[a for a in j['animations'] if a['name'] in keep]
if sys.argv[4:]==['ohne_mesh']:
    for n in j['nodes']:
        n.pop('mesh',None); n.pop('skin',None)
    j.pop('meshes',None); j.pop('skins',None)
js=json.dumps(j,separators=(',',':')).encode(); js+=b' '*((4-len(js)%4)%4)
out=struct.pack('<III',0x46546C67,2,12+8+len(js)+len(rest))+struct.pack('<I',len(js))+b'JSON'+js+rest
open(dst,'wb').write(out)
