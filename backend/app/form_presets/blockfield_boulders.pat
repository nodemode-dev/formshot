# Blockfield, 9 m across: a sea of angular granite blocks split by frost, map lichen on the tops, black holes between
lichen = 0.4       # lichen on the blocks
p    = rocks(size=0.2, smallest=0.03, large=0.9, amount=1, patchy=0.1, chunky=0.95, rough=0.25, rounding=0.12, seed=81)
r, f = tile_random(p.id, seed=82).value, tile_random(p.face, seed=83).value
d    = fine_detail(id=p.id, size=0.02, specks=0.7, pits=0.35, cracks=0.35, seed=84)
c    = colonies(density=p.height.smoothstep(0.35, 0.7), size=0.024, levels=3, amount=0.1 + 0.7 * lichen, form="rosette", texture="cracked", seed=85)
deep = p.height.smoothstep(0.32, 0.08)
st   = ramp(r, ["#98938c", "#85827e", "#aaa39a", "#918478"]) * (0.42 + 0.35 * f + 0.6 * d.tone)
li   = mix("#a9b38c", "#c4b44e", (c.random - 0.6).smoothstep(0, 0.1)) * (0.6 + 0.6 * c.interior)
col  = mix(mix(st, li, c.mask * 0.85), "#2a2927", deep * 0.8)
material(relief=0.15, tile_size=9, base=surface(albedo=col, roughness=0.92, height=p.height + 0.01 * d.height))
