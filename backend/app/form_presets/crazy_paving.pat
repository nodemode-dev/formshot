# Crazy paving, 2 m across: broken sandstone slabs fitted like a puzzle, wide cement joints, ripple marks in the stone
@pixel(units=6, out="edge id")
def slab(x, y):
    d, who = cells(x + 0.05 * noise(x, y, 0.8, 0.8, 1), y + 0.05 * noise(x, y, 0.8, 0.8, 2), 1.3, 3)
    d2, w2 = cells(x, y, 0.7, 4)
    if w2 > 0.8 and who > 0.4:
        d, who = min(d, d2), who * 0.5 + w2 * 0.37
    return d + 0.02 * fbm(x, y, 0.2, 0.2, 5), 1 + floor(who * 9999)
s    = slab()
lift = 0.5         # unevenness of the slabs
r, q = tile_random(s.id, seed=2).value, tile_random(s.id, seed=3).value
face = s.edge.smoothstep(0.045, 0.085)
lam  = warp(aniso_noise(scale=(5, 26), octaves=5, gain=0.62, seed=4), amount=0.05, freq=4, octaves=4, seed=5)
d    = fine_detail(id=s.id, size=0.04, specks=0.45, pits=0.3, seed=6)
stone = ramp(r, [(0, "#a88b66"), (0.25, "#8f7a64"), (0.45, "#b9a07c"), (0.65, "#8a8178"), (0.85, "#9f6f50")]) * (0.55 + 0.3 * lam + 0.65 * d.tone)
mort = mix("#8d887e", "#b5afa3", fbm(freq=100, octaves=5, gain=0.9, seed=7))
material(relief=0.012, tile_size=2.0, base=surface(albedo=mix(mort, stone, face), roughness=0.84 + 0.08 * (1 - face), height=mix(0.3, 0.55 + 0.25 * lift * q + 0.22 * lam, face) + 0.08 * d.height))
