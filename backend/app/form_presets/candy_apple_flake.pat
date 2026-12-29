# Candy red over silver flake, 25 cm across: big sparkles under a sunk, wet-looking lacquer
size_ = 90         # flakes across the tile (40 to 150)
f    = worley(scale=size_, seed=1)
g    = worley(scale=150, seed=2)
r, s = tile_random(f.id, seed=3).value, tile_random(g.id, seed=4).value
on   = f.border.smoothstep(0.05, 0.12) * (r - 0.45).smoothstep(0, 0.05)
soft = fbm(freq=3, octaves=4, gain=0.5, seed=5)
bright = (r - 0.45) * 1.8
col  = mix(mix("#5d060b", "#a3121a", 0.6 * soft + 0.4 * s), mix("#dc4a44", "#ff9d8c", bright.clamp()), on)
material(relief=0.0006, tile_size=0.25, base=surface(albedo=col, metallic=on.threshold(0.5), roughness=0.08 + 0.12 * on * s, height=0.6 + 0.14 * fbm(freq=30, octaves=2, seed=6)))
