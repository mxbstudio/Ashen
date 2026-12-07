from PIL import Image, ImageDraw, ImageFont
F = ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSerif-Bold.ttf', 30)
f = ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSerif-Bold.ttf', 20)
names = {
 'held': ['A  Aschenritter', 'B  Laternenträger', 'C  Wächter mit Schild'],
 'lost': ['A  Der Ausgezehrte', 'B  Der Gefallene', 'C  Der Aschekoloss'],
 'kiste': ['A  Eisenbeschlagen', 'B  Verkohlt mit Glut', 'C  Verflucht (Ketten, Kerzen)'],
}
titles = {'held': 'Held', 'lost': 'Verlorener', 'kiste': 'Gegenstand: Warenkiste'}
for pre, labs in names.items():
    big = [Image.open(f'out/{pre}_{k}.png').resize((540, 675)) for k in 'abc']
    sm = [Image.open(f'out/{pre}_{k}_spiel.png').resize((270, 270)) for k in 'abc']
    W = 540 * 3; H = 60 + 675 + 270
    s = Image.new('RGB', (W, H), (8, 8, 10))
    d = ImageDraw.Draw(s)
    d.text((16, 14), titles[pre] + '  –  Stilprobe Blender (Großansicht oben, Spielabstand unten)', font=F, fill=(220, 200, 170))
    for i in range(3):
        s.paste(big[i], (i * 540, 60))
        s.paste(sm[i], (i * 540 + 135, 60 + 675))
        d.text((i * 540 + 16, 70), labs[i], font=F, fill=(235, 215, 185))
    s.save(f'/home/user/Ashen/docs/stilprobe_blender/{pre}.jpg', quality=88)
