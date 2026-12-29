# Rose petals, 30 cm across: velvety red petals strewn thick, darker at the root, edges curling pale
wilt = 0.25        # dry, darkened petals
a    = scatter(count=170, shape="leaf", size=0.13, aspect=0.8, scale=(0.6, 1), softness=1, rough=0.15, evenness=0.5, seed=1)
b    = scatter(count=190, shape="leaf", size=0.12, aspect=0.8, scale=(0.6, 1), softness=1, rough=0.15, evenness=0.5, seed=2)
c    = scatter(count=210, shape="leaf", size=0.12, aspect=0.8, scale=(0.6, 1), softness=1, rough=0.15, evenness=0.5, seed=3)
ra, rb, rc = tile_random(a.id, seed=4).value, tile_random(b.id, seed=5).value, tile_random(c.id, seed=6).value
vein = fbm(freq=60, octaves=4, gain=0.7, seed=7)
on_a = a.height.smoothstep(0.02, 0.1)
on_b = b.height.smoothstep(0.02, 0.1)
r    = mix(mix(rc, rb, on_b), ra, on_a)
h    = mix(mix(0.28 * c.height, 0.3 + 0.28 * b.height, on_b), 0.6 + 0.3 * a.height, on_a)
lift = mix(mix(c.height, b.height, on_b), a.height, on_a)
col  = ramp((0.55 * r + 0.3 * lift + 0.15 * vein).clamp(), [(0.05, "#5e0f16"), (0.4, "#92141f"), (0.75, "#bb2a35"), (1, "#d9636a")])
col  = mix(col, "#4a1f1a", (r - 1 + wilt).smoothstep(0, 0.02) * 0.7)
material(relief=0.045, tile_size=0.3, base=surface(albedo=col * (0.6 + 0.45 * h), roughness=0.68 + 0.12 * vein, height=h + 0.02 * vein))
