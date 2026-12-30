from ar import *
z=sys.argv[1]
def go(m):
    M.clear(); s=scene(900,1400,32); h=hero(); lights(); cam((0.03,0,.94),5.0,-18,4,86)
    if m: h.is_holdout=True; piece(z,m)
    shoot(OUT+f'/{z}_{m}.png' if m else OUT+'/hero.png')
if z=='hero': go(None)
else: [go(m) for m in (sys.argv[2:] or ('lining','leather','mail','lamellar','plate'))]
