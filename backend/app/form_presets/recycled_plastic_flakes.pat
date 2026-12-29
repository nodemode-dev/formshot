# Recycled plastic sheet, 40 cm across: pressed from shredded bottles, melted flakes in white, blue, green and red swirling into each other
colourful = 0.5    # share of coloured flakes
gloss = 0.5        # how glossy it is
w    = warp(worley(scale=16, bend=0.8, seed=405).id, amount=0.03, freq=7, octaves=3, seed=412)
v    = worley(scale=34, bend=0.8, seed=421)
rv   = tile_random(v.id, seed=429).value
r    = tile_random(worley(scale=13, bend=0.9, stretch=1, seed=440).id, seed=447).value
bend_ = warp(aniso_noise(scale=(8, 40), octaves=4, gain=0.65, seed=456), amount=0.14, freq=3, octaves=4, seed=464)
pal_ = [(0, "#dfe2df"), (0.3, "#c9d3d6"), (0.5, "#3e7fae"), (0.62, "#5ca37c"), (0.72, "#efece4"), (0.82, "#c8493f"), (0.89, "#e3bb45"), (0.95, "#3a3d42")]
a    = ramp(w * (0.4 + 0.6 * colourful) + 0.12 * (bend_ - 0.5), pal_, interpolation="constant")
b    = ramp(rv * (0.4 + 0.6 * colourful), pal_, interpolation="constant")
sm   = (r - 0.62).smoothstep(0, 0.02)
soft = fbm(freq=6, octaves=6, gain=0.62, seed=475)
fine = fbm(freq=100, octaves=4, gain=0.85, seed=482)
scr  = scratches(count=120, length=(0.02, 0.15), width=0.0007, angle_spread=180, curve=0.3, seed=491)
material(relief=0.0014, tile_size=0.4, base=surface(albedo=mix(a, b, sm) * (0.86 + 0.14 * bend_ + 0.08 * fine),
    roughness=((0.26 + 0.16 * soft + 0.15 * scr) * (1.5 - gloss)).clamp(0.02, 1), height=0.6 + 0.15 * bend_ + 0.1 * soft - 0.2 * scr + 0.05 * fine))
