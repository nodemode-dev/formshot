# Chipmunk back, 8 cm across: black and cream racing stripes between russet flanks, fine ticked hair
stripes = 0.85     # strength of the stripes
flow = vec2(fbm(freq=3, octaves=3, gain=0.5, seed=281) - 0.5, 0.35 * (fbm(freq=4, octaves=3, gain=0.5, seed=282) - 0.5))
hair = warp(aniso_noise(scale=(190, 20), octaves=3, gain=0.75, seed=283), by=flow, amount=0.05)
tuft = warp(aniso_noise(scale=(38, 13), octaves=3, gain=0.6, seed=284), by=flow, amount=0.05)

@pixel(units=1, out="dark pale")
def lines(x, y):
    a = abs(x - 0.5) + 0.012 * noise(x, y, 0.2, 0.3, 285)
    d = smoothstep(a, 0.032, 0.022) + smoothstep(abs(a - 0.125), 0.03, 0.02) + smoothstep(abs(a - 0.245), 0.026, 0.016)
    return min(d, 1), smoothstep(abs(a - 0.185), 0.042, 0.03)
b    = lines()
dark = warp(b.dark, by=vec2(0.15 * (tuft - 0.5), hair - 0.5), amount=0.03)
pale = warp(b.pale, by=vec2(0.15 * (tuft - 0.5), hair - 0.5), amount=0.03)
tick = scratches(count=1500, length=(0.03, 0.06), width=0.0022, angle=92, angle_spread=20, curve=0.3, seed=286)
rust = mix("#8e5a2f", "#c68a4c", 0.6 * tuft + 0.3 * hair)
col  = mix(rust, "#efe2c6", pale * stripes)
col  = mix(col, "#352b26", dark * stripes) * (0.6 + 0.7 * hair)
material(relief=0.022, tile_size=0.08, base=surface(albedo=mix(col, "#e9d9ba", tick * 0.3 * (1 - dark)), roughness=0.78, height=0.5 * hair + 0.35 * tuft + 0.12 * tick))
