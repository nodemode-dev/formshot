# Seeded glass, 15 cm across: old hand-drawn window glass full of long bubbles, soft waves and strings, cool green tint
seeds_ = 0.5       # number of bubbles
depth = 0.5        # depth of the relief
wave = warp(aniso_noise(scale=(14, 4), octaves=3, gain=0.5, seed=661), amount=0.06, freq=3, octaves=2, seed=669)
a    = scatter(count=int(60 + 260 * seeds_), shape="disc", size=0.02, scale=(0.12, 1), softness=1, outline="natural", rough=0.1, seed=680)
b    = scatter(count=int(30 + 150 * seeds_), shape="line", size=0.045, scale=(0.3, 1), aspect=0.2, angle=90, angle_spread=14, softness=1, outline="clean", seed=687)
cord = scratches(count=26, length=(0.2, 0.5), width=0.006, angle=90, angle_spread=8, curve=0.3, profile="round", seed=696)
bub  = max(a.height, b.height)
ring_ = bub.smoothstep(0.02, 0.18) * bub.smoothstep(0.6, 0.25)
soft = fbm(freq=6, octaves=6, gain=0.62, seed=704)
material(relief=0.012, tile_size=0.15, base=surface(albedo=mix(mix("#8fb4a6", "#d3e6db", 0.6 * wave + 0.25 * soft + 0.2 * cord), mix("#4c7a6b", "#eef4ee", bub.smoothstep(0.3, 0.9)), max(ring_, bub.smoothstep(0.3, 0.9)) * 0.75),
    roughness=0.04 + 0.04 * soft, height=(0.6 * wave + 0.16 * cord + 0.28 * bub) * (0.4 + 1.2 * depth)))
