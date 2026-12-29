# Cracked leather chair, 30 cm across: an old club chair: brown finish split into islands, pale dry fibres in the cracks, shine left on top
cracks = 0.5       # how far it has cracked
c1   = worley(scale=14, bend=0.8, seed=2863)
c2   = worley(scale=34, bend=0.8, seed=2864)
wear = fbm(freq=2, octaves=5, gain=0.55, seed=2865)
z    = (wear - 0.62 + 0.42 * cracks)
e1   = (0.02 + 0.55 * z - c1.border).smoothstep(-0.03, 0.03)
e2   = (0.02 + 0.45 * z - c2.border).smoothstep(-0.03, 0.03) * z.smoothstep(-0.05, 0.12)
open_ = max(e1, e2)
gr   = worley(scale=110, bend=0.6, seed=2866).border.smoothstep(0, 0.16)
soft = fbm(freq=4, octaves=7, gain=0.6, seed=2867)
fine = fbm(freq=110, octaves=4, gain=0.85, seed=2868)
fib  = fbm(freq=50, octaves=6, gain=0.85, seed=2870)
r    = tile_random(c2.id, seed=2871).value
top  = mix("#4a2a1a", "#8a5433", 0.5 * soft + 0.25 * gr + 0.25 * r) * (0.86 + 0.22 * fine)
top  = mix(top, "#a87750", z.smoothstep(0, 0.25) * 0.45)
raw  = mix("#a8855c", "#dcc29a", fib)
material(relief=0.018, tile_size=0.3, base=surface(albedo=mix(top, raw, open_), roughness=mix(0.3 + 0.14 * fine, 0.92, open_), height=0.6 * (1 - open_) + 0.1 * r * (1 - open_) + 0.05 * gr + 0.12 * soft + 0.1 * fib * open_))
