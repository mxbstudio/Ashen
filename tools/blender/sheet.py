import sys
from PIL import Image
pre=sys.argv[1]
ims=[Image.open(f'out/{pre}_{k}.png') for k in 'abc']
w,h=ims[0].size; s=Image.new('RGB',(w*3,h))
for i,im in enumerate(ims): s.paste(im,(i*w,0))
s.resize((w*3//2,h//2)).save(f'out/_{pre}.png')
