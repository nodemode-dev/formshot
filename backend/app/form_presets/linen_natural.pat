# Natural linen, 15 cm across: slubby flax yarn in a plain weave, thick and thin places, two shades of oat
slub = 0.6         # thick places in the yarn
w    = weave(count=150, rows=140, width=0.92, across_width=0.92, rough=0.75, fibres=10, twist=0.35, hairs=0.35, seed=1)
sx   = aniso_noise(scale=(6, 140), octaves=2, gain=0.6, seed=2)
sy   = aniso_noise(scale=(150, 6), octaves=2, gain=0.6, seed=3)
thick = mix(sy, sx, w.across).smoothstep(0.55, 0.85) * slub
r    = tile_random(w.id, seed=4).value
yarn = mix("#8c7a5e", "#dccdae", w.tone) * (0.78 + 0.3 * r + 0.25 * thick)
material(relief=0.0045, tile_size=0.15, base=surface(albedo=mix("#4d4232", yarn, w.height.smoothstep(0.02, 0.3)), roughness=0.82 + 0.08 * w.fray, height=w.height * (0.8 + 0.2 * thick)))
