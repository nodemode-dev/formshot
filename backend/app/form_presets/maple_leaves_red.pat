# Red maple leaves, 60 cm across: scarlet, orange and wine leaves lying over each other, veins raised
dry  = 0.3         # brown, dry leaves
a    = scatter(count=70, shape="leaf", size=0.18, aspect=0.75, scale=(0.6, 1), softness=0.5, rough=0.45, evenness=0.5, seed=1)
b    = scatter(count=90, shape="leaf", size=0.18, aspect=0.75, scale=(0.6, 1), softness=0.5, rough=0.45, evenness=0.5, seed=2)
c    = scatter(count=130, shape="leaf", size=0.17, aspect=0.75, scale=(0.6, 1), softness=0.5, rough=0.45, evenness=0.5, seed=3)
ra, rb, rc = tile_random(a.id, seed=4).value, tile_random(b.id, seed=5).value, tile_random(c.id, seed=6).value
on_a, on_b = a.height.smoothstep(0.02, 0.08), b.height.smoothstep(0.02, 0.08)
r    = mix(mix(rc, rb, on_b), ra, on_a)
net  = fractures(mode="network", scale=26, width=0.0022, wiggle=0.3, branches=0.5, seed=7).depth
mott = fbm(freq=20, octaves=6, gain=0.68, seed=8)
h    = mix(mix(0.25 * c.height, 0.3 + 0.22 * b.height, on_b), 0.6 + 0.25 * a.height, on_a)
col  = ramp((0.8 * r + 0.25 * mott - 0.02).clamp(), [(0, "#5a1a1c"), (0.3, "#a3231f"), (0.55, "#c8452a"), (0.8, "#d97a32"), (1, "#c9a04a")])
col  = mix(col, "#6b4630", (mott + 0.3 * r - 1 + 0.7 * dry).smoothstep(0, 0.12))
material(relief=0.05, tile_size=0.6, base=surface(albedo=mix(col, "#d9a068", net * 0.3) * (0.6 + 0.45 * h), roughness=0.58 + 0.2 * mott, height=h + 0.03 * net + 0.03 * mott))
