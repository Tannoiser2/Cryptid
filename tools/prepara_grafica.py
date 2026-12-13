#!/usr/bin/env python3
"""Ricava dal modulo TTS di Cryptid la grafica del gioco.

Uso: python3 tools/prepara_grafica.py <cartella del modulo estratto (quella con Mods/)>

- assets/img/tessere/tessera_<n>.webp : le 6 tessere della mappa, ritagliate esattamente sulla griglia
  (6 colonne x 3 righe di esagoni "a punta piatta", colonne dispari spostate in basso di mezzo esagono),
  larghe 9,5 R e alte 3,5 radice(3) R con R = 100 pixel.
- assets/modelli/capanna.obj, pietra.obj, disco.obj : i modelli 3D di capanne, pietre e dischi.
- assets/img/copertina.webp e ludoteca/copertina.webp : copertina composta con le tessere e il titolo.
"""
import glob, json, math, os, re, shutil, sys
from PIL import Image, ImageDraw, ImageFont, ImageFilter

R = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
MOD = sys.argv[1] if len(sys.argv) > 1 else '/home/claude/tts/mod'
RAGGIO = 100
W = round(9.5 * RAGGIO)
H = round(3.5 * math.sqrt(3) * RAGGIO)

d = json.load(open(glob.glob(MOD + '/Mods/Workshop/*.json')[0]))
file = {}
for f in glob.glob(MOD + '/Mods/Images/*') + glob.glob(MOD + '/Mods/Models/*'):
    file[os.path.basename(f).rsplit('.', 1)[0][-40:].upper()] = f


def trova(u):
    m = re.search(r'([0-9A-Fa-f]{40})/?$', (u or '').strip())
    return file.get(m.group(1).upper()) if m else None


os.makedirs(R + '/assets/img/tessere', exist_ok=True)
os.makedirs(R + '/assets/modelli', exist_ok=True)
modelli = {}
for o in d['ObjectStates']:
    n = o.get('Nickname') or ''
    m = re.match(r'Tile (\d)', n)
    if m:
        im = Image.open(trova(o['CustomImage']['ImageURL'])).convert('RGBA')
        im = im.crop(im.getchannel('A').getbbox()).resize((W, H), Image.LANCZOS)
        im.save(R + f'/assets/img/tessere/tessera_{m.group(1)}.webp', quality=90)
    if 'Shack' in n:
        modelli['capanna'] = trova(o['CustomMesh']['MeshURL'])
    if 'Standing Stone' in n:
        modelli['pietra'] = trova(o['CustomMesh']['MeshURL'])
    for c in o.get('ContainedObjects', [])[:1]:
        if c.get('CustomMesh'):
            modelli['disco'] = trova(c['CustomMesh']['MeshURL'])
for k, f in modelli.items():
    if f:
        shutil.copy(f, R + f'/assets/modelli/{k}.obj')

# ---- copertina: le sei tessere in diagonale, ombra e titolo
cop = Image.new('RGB', (600, 800), (20, 24, 18))
sfondo = Image.open(R + '/assets/img/tessere/tessera_1.webp').convert('RGBA')
dr = ImageDraw.Draw(cop)
for y in range(800):
    t = y / 800
    dr.line([(0, y), (600, y)], fill=(int(18 + 20 * t), int(24 + 14 * t), int(18 + 8 * t)))
pos = [(-140, 120), (220, 40), (-60, 330), (300, 260), (-200, 540), (180, 500)]
for i, (x, y) in enumerate(pos):
    t = Image.open(R + f'/assets/img/tessere/tessera_{i + 1}.webp').convert('RGBA').resize((520, 332))
    ombra = Image.new('RGBA', t.size, (0, 0, 0, 0))
    ombra.putalpha(t.getchannel('A').point(lambda a: int(a * 0.6)))
    ombra = ombra.filter(ImageFilter.GaussianBlur(10))
    cop.paste(ombra, (x + 10, y + 14), ombra)
    cop.paste(t, (x, y), t)
velo = Image.new('RGBA', cop.size, (0, 0, 0, 0))
dv = ImageDraw.Draw(velo)
for y in range(800):
    a = int(200 * max(0, 1 - y / 330)) if y < 330 else int(170 * max(0, (y - 600) / 200))
    dv.line([(0, y), (600, y)], fill=(12, 14, 10, a))
cop = Image.alpha_composite(cop.convert('RGBA'), velo)
dc = ImageDraw.Draw(cop)
f1 = ImageFont.truetype(R + '/assets/font/OldStandard-Bold.ttf', 118)
f2 = ImageFont.truetype(R + '/assets/font/SpecialElite-Regular.ttf', 30)
def centra(testo, font, y, col, ombra=True):
    w = dc.textlength(testo, font=font)
    if ombra:
        dc.text(((600 - w) / 2 + 4, y + 5), testo, font=font, fill=(0, 0, 0, 230))
    dc.text(((600 - w) / 2, y), testo, font=font, fill=col)
centra('CRYPTID', f1, 40, (232, 196, 108))
centra('la caccia alla creatura', f2, 178, (240, 232, 214))
centra('Ruth Veevers  &  Hal Duncan', f2, 740, (230, 222, 200))
cop = cop.convert('RGB')
cop.save(R + '/assets/img/copertina.webp', quality=88)
cop.resize((480, 640), Image.LANCZOS).save(R + '/ludoteca/copertina.webp', quality=88)
print('Grafica pronta:', W, 'x', H, 'per tessera; modelli', sorted(modelli))
