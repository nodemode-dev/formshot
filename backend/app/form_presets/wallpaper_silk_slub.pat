# Silk wallcovering, 90 cm across: champagne silk threads laid upright on paper with long thick slubs, cut in panels that shade differently
sheen = 0.5   # shine of the threads
uneven = 0.5   # how many slubs
@pixel(units=2, out="shade seam")
def panels(x, y):
    x += 0.5
    i = floor(x)
    f = x - i
    return rnd(i % 2, 3, 71), smoothstep(min(f, 1 - f), 0.006, 0.002)
q    = panels()
t1   = aniso_noise(scale=(260, 5), octaves=3, gain=0.8, seed=72)
t2   = aniso_noise(scale=(500, 14), octaves=2, gain=0.8, seed=73)
slub = aniso_noise(scale=(190, 7), octaves=2, gain=0.6, seed=74).smoothstep(0.72 - 0.16 * uneven, 0.86 - 0.12 * uneven)
band = aniso_noise(scale=(24, 1), octaves=4, gain=0.7, seed=75)
dust = fbm(freq=120, octaves=3, gain=1.0, seed=76)
col  = mix("#a68c62", "#dcc9a0", (0.45 * t1 + 0.3 * t2 + 0.35 * band + 0.12 * (q.shade - 0.5)).clamp())
col  = mix(col, "#ecdfc0", 0.6 * slub) * (0.9 + 0.12 * dust)
material(relief=0.0016, tile_size=0.9, base=surface(albedo=mix(col, "#8a744f", 0.7 * q.seam), roughness=(0.66 - 0.36 * sheen + 0.16 * t1 + 0.1 * dust - 0.08 * slub).clamp(0.15, 1), height=0.3 * t1 + 0.18 * t2 + 0.5 * slub - 0.4 * q.seam))
