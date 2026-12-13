#!/usr/bin/env python3
"""Capanna abbandonata da STL Meshy (senza texture): riduzione a 6000 triangoli, Y in alto, lato maggiore 1.
Il colore lo dà il gioco secondo la struttura (bianca, blu, verde, nera)."""
import trimesh, numpy as np, fast_simplification, time
t0 = time.time()
m = trimesh.load('/mnt/user-data/uploads/Meshy_AI_The_Horned_Skull_Hut_20261202_texture.stl')
m.merge_vertices()
v, f = fast_simplification.simplify(m.vertices.astype(np.float32), m.faces, target_count=6000)
r = trimesh.Trimesh(v, f, process=True)
print('ridotta', len(r.faces), round(time.time() - t0), 's')
# da Z in alto a Y in alto
r.apply_transform(trimesh.transformations.rotation_matrix(-np.pi / 2, [1, 0, 0]))
y0 = r.bounds[0][1]
cx, cz = (r.bounds[0][0] + r.bounds[1][0]) / 2, (r.bounds[0][2] + r.bounds[1][2]) / 2
r.apply_translation([-cx, -y0, -cz])
r.apply_scale(1.0 / max(r.extents))
r.visual = trimesh.visual.TextureVisuals(material=trimesh.visual.material.PBRMaterial(baseColorFactor=[220, 214, 200, 255], metallicFactor=0.0, roughnessFactor=0.85))
_ = r.vertex_normals
r.export('/home/claude/cryptid/assets/modelli/capanna_teschio.glb', include_normals=True)
print(r.extents.round(3), len(r.faces))
