# Honeycomb, 12 cm across: beeswax cells with thick soft rims, most full of amber honey, some capped in pale wax
full = 0.7         # share of cells with honey
h    = hex(count=(9, 10), gap=0.008, bevel=0.012, wear=0.25, seed=1)
r, q = tile_random(h.id, seed=2).value, tile_random(h.id, seed=3).value
wall = 1 - h.height.smoothstep(0.15, 0.85)
cap  = (0.14 - q).smoothstep(0, 0.01)
fill = (full - r).smoothstep(0, 0.01) * (1 - cap)
lev  = 0.45 + 0.3 * q
fine = fbm(freq=50, octaves=5, gain=0.72, seed=4)
soft = fbm(freq=10, octaves=4, gain=0.5, seed=5)
wax  = mix("#c98e32", "#f0ca74", 0.5 * fine + 0.5 * wall)
honey = mix("#8f4306", "#d98a1a", 0.5 * r + 0.5 * soft)
dark = mix("#4a2c0c", "#7a4d18", fine)
well = mix(mix(dark, honey, fill), mix("#d9b26a", "#f0d9a4", fine), cap)
inner = 1 - wall.smoothstep(0.2, 0.5)
material(relief=0.055, tile_size=0.12, base=surface(albedo=mix(wax, well, inner), roughness=mix(0.46 + 0.12 * fine, mix(0.6, 0.05, fill), inner), height=mix(0.85 + 0.12 * soft, mix(mix(0.1, lev, fill), 0.8 + 0.12 * fine, cap), inner)))
