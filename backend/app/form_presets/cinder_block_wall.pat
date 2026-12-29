# Concrete block wall, 1.6 m across: open-pored grey blocks, tooled joints, a paler repair and damp at the foot
pores = 0.6        # openness of the block face
t    = tiles(count=(4, 8), row_offset=0.5, gap=0.007, bevel=0.004, height_var=0.1, wear=0.55, seed=1)
r    = tile_random(t.id, seed=2).value
g    = worley(scale=120, bend=0.6, seed=3)
grit = (1 - g.f1).clamp()
hole = fbm(freq=64, octaves=5, gain=0.8, seed=4).smoothstep(0.62 - 0.14 * pores, 0.72)
d    = fine_detail(id=t.id, size=0.04, specks=0.55, pits=0.5, seed=5)
face = t.height.smoothstep(0.1, 0.5)
damp = fbm(freq=4, octaves=8, gain=0.66, seed=6).smoothstep(0.5, 0.75)
grey = mix("#8c8983", "#adaaa3", r) * (0.5 + 0.35 * grit + 0.55 * d.tone - 0.3 * hole)
mort = mix("#9c978d", "#c1bcb1", fbm(freq=100, octaves=4, gain=0.85, seed=7))
material(relief=0.009, tile_size=1.6, base=surface(albedo=mix(mort, grey, face) * (1 - 0.25 * damp), roughness=0.92, height=mix(0.25 + 0.08 * grit, 0.7 * t.height + 0.12 * grit - 0.3 * hole, face)))
