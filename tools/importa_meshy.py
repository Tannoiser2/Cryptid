#!/usr/bin/env python3
"""Alleggerisce i modelli Meshy (FBX convertiti in GLB con tools/fbx_in_glb.gd) per il gioco web:
riduce i triangoli conservando la texture, base a quota 0, lato maggiore 1, texture JPEG 1024.
Uso: dalla cartella dei GLB convertiti, python3 /percorso/tools/importa_meshy.py [nomi]
Serve pymeshlab (su Linux senza libOpenGL.so.0 basta un collegamento a libGL.so.1)."""
import os, sys, io, tempfile, shutil, time
import trimesh, pymeshlab
from PIL import Image, ImageEnhance
OUT = '/home/claude/cryptid/assets/modelli'
LAVORI = {
    'Craggy_Peaks': ('montagna', 9000, 1024),
    'Celestial_Obelisk': ('menhir', 5000, 1024),
    'Golden_Stalker': ('puma', 9000, 1024),
    'Thatched_Hamlet': ('villaggio', 14000, 1024),
    'Braunb_R': ('orso', 10000, 1024),
}
def lavora(f, nome, facce, texlato):
    t0 = time.time()
    s = trimesh.load(f)
    m = s.dump(concatenate=True) if hasattr(s, 'dump') else s
    g = list(s.geometry.values())[0]
    tex = g.visual.material.baseColorTexture
    tmp = tempfile.mkdtemp()
    obj = os.path.join(tmp, 'm.obj')
    trimesh.Trimesh(m.vertices, m.faces, visual=trimesh.visual.TextureVisuals(uv=m.visual.uv, image=tex.resize((512, 512))), process=False).export(obj)
    ms = pymeshlab.MeshSet()
    ms.load_new_mesh(obj)
    ms.meshing_merge_close_vertices(threshold=pymeshlab.PercentageValue(0.001))
    for _ in range(6):
        n = ms.current_mesh().face_number()
        obiettivo = max(facce, n // 6)
        ms.meshing_decimation_quadric_edge_collapse_with_texture(targetfacenum=obiettivo, qualitythr=0.3, preserveboundary=True,
                                                                 boundaryweight=0.5, optimalplacement=True, extratcoordw=0.5)
        if ms.current_mesh().face_number() <= facce * 1.15:
            break
    out = os.path.join(tmp, 'r.obj')
    ms.save_current_mesh(out)
    r = trimesh.load(out, process=False)
    if isinstance(r, trimesh.Scene):
        r = list(r.geometry.values())[0]
    y0 = r.bounds[0][1]
    cx, cz = (r.bounds[0][0] + r.bounds[1][0]) / 2, (r.bounds[0][2] + r.bounds[1][2]) / 2
    r.apply_translation([-cx, -y0, -cz])
    r.apply_scale(1.0 / max(r.extents))
    img = tex.convert('RGB')
    img = ImageEnhance.Color(img).enhance(1.15).resize((texlato, texlato), Image.LANCZOS)
    buf = io.BytesIO(); img.save(buf, 'JPEG', quality=85); buf.seek(0); img = Image.open(buf)
    mat = trimesh.visual.material.PBRMaterial(baseColorTexture=img, metallicFactor=0.0, roughnessFactor=0.85)
    r.visual = trimesh.visual.TextureVisuals(uv=r.visual.uv, material=mat)
    _ = r.vertex_normals
    p = os.path.join(OUT, nome + '.glb')
    r.export(p, include_normals=True)
    shutil.rmtree(tmp, ignore_errors=True)
    print(nome, len(r.faces), r.extents.round(3), os.path.getsize(p) // 1024, 'kB', round(time.time() - t0), 's', flush=True)
for k, (nome, facce, tl) in LAVORI.items():
    if len(sys.argv) > 1 and nome not in sys.argv[1:]:
        continue
    f = [x for x in os.listdir('.') if k in x and x.endswith('.glb')][0]
    lavora(f, nome, facce, tl)
