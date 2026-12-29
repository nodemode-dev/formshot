# Ruined brick wall, 1.6 m across: bricks fallen out in ragged holes down to the rough core, crumbling edges, dust and small weeds on the ledges
fallen = 0.45      # how many bricks have fallen out
@pixel(units=28, out="id core_id gone")
def lay(x, y):
    j = floor(y / 1.4)
    i = floor((x + 2 * (j % 2)) / 4) % 7
    k = floor((x + 1.0 + 1 * (j % 2)) / 2) % 14
    cx, cy = 4 * i + 2 - 2 * (j % 2), 1.4 * j + 0.7
    near = fbm(cx, cy, 9, 9, 541, 3) + 0.35 * (rnd(i, j, 6) - 0.5)
    out = near > 0.62 - 0.95 * fallen
    deep = fbm(2 * k - j % 2, cy, 8, 8, 541, 3) + 0.2 * (rnd(k, j, 7) - 0.5) > 0.95 - 0.8 * fallen
    if out:
        return 0, (500 + k + 14 * j) * (1 - deep), 1
    return 1 + i + 7 * j, 500 + k + 14 * j, 0
w    = lay()
b    = bricks(id=w.id, size=0.05, joint=0.006, variety=0.6, chips=0.9, pits=0.2, recess=0.3, hollow=0.35, smear=0.08, aged=0.8, worn=0.4, spalled=0.25, seed=543)
own  = tile_random(b.piece, seed=544)
clay = ramp(own, [(0, "#855040"), (0.25, "#98624e"), (0.5, "#77473b"), (0.75, "#a77661"), (1, "#694c43")]) * 4 * mix("#a4a6ab", "#d2ccc5", b.mottle) * mix("#a9a7a5", "#cbcac8", b.speck)
clay = mix(mix(clay, "#332a28", 0.6 * b.spots), "#b98a70", 0.5 * b.chip) * (0.5 + b.tone)
lime = "#b0a48e" * (0.5 + b.tone)
wall = mix(lime, mix(clay, lime, 0.3 * b.film), b.brick)
c    = bricks(id=w.core_id, size=0.05, joint=0.008, chips=1, spalled=0.5, worn=0.5, recess=0.6, seed=547)
d    = fine_detail(size=0.03, specks=0.5, pits=0.5, seed=548)
rough_lime = fbm(freq=30, octaves=6, gain=0.7, seed=549)
hole = w.gone.blur(0.0012).smoothstep(0.35, 0.65)
core = mix(mix("#8f8370", "#b3a68f", rough_lime) * (0.45 + 0.7 * d.tone), ramp(tile_random(w.core_id, seed=550), [(0, "#7c4536"), (1, "#a26a52")]) * (0.4 + 0.8 * d.tone), c.brick)
wall = mix(wall, core * 0.8, hole)
hh   = mix(b.height, 0.8 * c.height + 0.4 * rough_lime - 1.9, hole)
ledge = hole * hole.offset(shift=(0, -0.03)) * (1 - hole.offset(shift=(0, 0.012)))
weed = plants(density=ledge * 0.9, habit="grass", count=260, size=0.05, leaf=0.003, fullness=0.4, dead=0.5, seed=551)
on   = weed.height.smoothstep(0.05, 0.15)
wall = mix(wall, mix("#5f6f35", "#b3a564", weed.dry) * (0.6 + 0.6 * weed.tip), on)
material(relief=0.05, tile_size=1.6, base=surface(albedo=wall, roughness=0.92, height=hh + 0.5 * weed.height))
