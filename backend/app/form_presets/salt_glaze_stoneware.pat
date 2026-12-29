# Salt-glazed stoneware, 12 cm across: grey jug with a pitted orange-peel glaze, brown flashes from the kiln, brushed cobalt blue strokes
peel = 0.6         # depth of the orange peel
gloss = 0.5        # how glossy it is
a    = scatter(count=5200, size=0.0105, scale=(0.35, 1), evenness=0.3, softness=1, seed=357)
b    = worley(scale=74, jitter=0.9, bend=0.3, seed=366)
@pixel(units=1, out="blue")
def strokes(x, y):
    t = 0
    for k in range(3):
        c = (k + 0.5) / 3 + 0.045 * sin(6.2832 * (x * 2 + 0.33 * k))
        d = y - c
        d -= round(d)
        w = 0.018 + 0.016 * (0.5 + 0.5 * sin(6.2832 * (x * 4 + 0.2 * k)))
        t = max(t, smoothstep(abs(d) + 0.007 * noise(x, y, 0.03, 0.03, 374), w, w - 0.012))
    return t
p    = strokes()
soft = fbm(freq=6, octaves=6, gain=0.62, seed=385)
fine = fbm(freq=100, octaves=4, gain=0.85, seed=392)
flash = warp(fbm(freq=4, octaves=5, gain=0.6, seed=401), amount=0.1, seed=409).smoothstep(0.5, 0.72)
body = mix(mix("#8f8b80", "#c4beae", 0.55 * a.height + 0.3 * soft + 0.15 * fine), "#94663c", flash * 0.6)
material(relief=0.005, tile_size=0.12, base=surface(albedo=mix(body, mix("#24407c", "#4a6cab", 0.6 * a.height + 0.4 * soft), p.blue * (0.75 + 0.25 * a.height)),
    roughness=((0.16 + 0.14 * (1 - a.height)) * (1.5 - gloss)).clamp(0.02, 1), height=0.2 + peel * (0.7 * a.height + 0.3 * (1 - b.f1).clamp()) + 0.1 * soft))
