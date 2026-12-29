# Marbled chocolate glaze, 20 cm across: white and dark chocolate lines dragged with a needle into feathers, mirror-smooth mousse glaze
drag = 0.6         # how far the needle pulled the lines
gloss = 0.5        # how glossy it is
@pixel(units=6, out="band dir")
def feather(x, y):
    f = x - floor(x)
    s = floor(x) % 2
    k = 1 - abs(2 * f - 1)
    pull = k ** 2.2 * (1 if s > 0.5 else -1)
    v = y * 2 + drag * 1.3 * pull + 0.12 * noise(x, y, 1.6, 1.6, 872) + 0.04 * noise(x, y, 0.4, 0.4, 881)
    f2 = v - floor(v) - 0.5
    return smoothstep(abs(f2), 0.24, 0.2) * (0.75 + 0.25 * smoothstep(abs(f2), 0.0, 0.1)), pull
p    = feather()
soft = fbm(freq=6, octaves=6, gain=0.62, seed=889)
bub  = scatter(count=60, size=0.004, scale=(0.3, 1), softness=1, seed=900)
material(relief=0.003, tile_size=0.2, base=surface(albedo=mix(mix("#3a2016", "#52301f", soft), mix("#e5d2ae", "#f0e5cd", soft), p.band),
    roughness=((0.07 + 0.09 * soft + 0.05 * p.band) * (1.5 - gloss)).clamp(0.02, 1), height=0.5 + 0.15 * p.band + 0.3 * soft - 0.4 * bub.height))
