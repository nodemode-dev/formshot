# Holographic lame, 30 cm across: stretch foil cloth with rainbow bands that move over soft wrinkles
bands = 0.6        # strength of the rainbow
flow = vec2(fbm(freq=3, octaves=2, gain=0.4, seed=1) - 0.5, fbm(freq=3, octaves=2, gain=0.4, seed=2) - 0.5)
wrin = warp(aniso_noise(scale=(4, 9), octaves=3, gain=0.45, seed=3), by=flow, amount=0.12)
hue  = (wrin * 3.2 + 0.4 * fbm(freq=4, octaves=3, seed=4)).fract()
rain = ramp(hue, [(0, "#e3a6c8"), (0.18, "#e8c59a"), (0.36, "#d3e0a0"), (0.54, "#9fdcc8"), (0.72, "#9fc0ea"), (0.88, "#bfa8e6"), (1, "#e3a6c8")])
dot  = worley(scale=150, jitter=0.2, seed=5)
bead = (1 - dot.f1).clamp()
w    = fbm(freq=128, octaves=3, gain=0.9, seed=6)
material(relief=0.028, tile_size=0.3, base=surface(albedo=mix("#c9ccd2", rain, bands) * (0.9 + 0.12 * bead), metallic=1, roughness=0.2 + 0.1 * w + 0.08 * bead, height=0.85 * wrin + 0.02 * bead))
