# Crushed scrap bale, 1 m across: cans and sheet pressed into a block, crumpled layers of coloured tin, torn edges, all squeezed flat
colour_ = 0.6      # share of painted tin
a    = broken_plates(size=0.16, smallest=0.03, stretch=3, stray=0.25, tilt=0.8, amount=1, small=0.6, ragged=0.7, worn=0.1, seed=123)
f    = folded(count=(7, 9), fold=0.3, rumple=0.8, crumple=1, stiff=0.9, uneven=1, seed=130)
w    = worley(scale=16, bend=0.35, stretch=2, along="x", seed=137)
r, s = tile_random(a.id, seed=144).value, tile_random(a.id, seed=151).value
d    = fine_detail(id=a.id, size=0.02, specks=0.3, pits=0.2, seed=158)
tin  = mix("#a4a6a7", "#dcdddc", 0.5 * s + 0.5 * d.tone)
paint = ramp(s, [(0, "#a8322b"), (0.16, "#2f5f97"), (0.32, "#d8d5ca"), (0.46, "#3f7a4f"), (0.6, "#d9a52e"), (0.74, "#7a3a5e"), (0.86, "#cf6a2c")], interpolation="constant")
crease = f.crease
scuffed = (crease + 0.4 * d.tone - 0.6).smoothstep(0, 0.1)
on   = ((colour_ - r).threshold(0) * (1 - scuffed)).threshold(0.5)
h    = 0.6 * a.height + 0.35 * f.height + 0.3 * w.f1 * (r - 0.3)
low  = 1 - cavity(h, radius=0.02, strength=7)
dirt = (low + 0.2 * d.tone - 0.55).smoothstep(0, 0.15).threshold(0.5)
material(relief=0.1, tile_size=1, base=surface(albedo=mix(mix(tin, paint * (0.75 + 0.4 * d.tone), on), mix("#37302a", "#5c5046", d.tone), dirt), metallic=(1 - on) * (1 - dirt), roughness=mix(mix(0.24 + 0.14 * d.tone, 0.36 + 0.14 * d.tone, on), 0.9, dirt), height=h))
