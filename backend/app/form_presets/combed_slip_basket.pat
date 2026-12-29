# Combed slipware, 20 cm across: wet white slip dragged with a toothed comb in crossing arcs over dark clay, ridges of slip at the ends
clean = 0.6        # how clean the comb cut
gloss = 0.5        # how glossy it is
@pixel(units=4, out="cut ridge")
def combing(x, y):
    x, y = x + 0.4, y + 0.4
    i, j = floor(x), floor(y)
    fx, fy = x - i, y - j
    if (i + j) % 2 < 0.5:
        px, py = fx, fy
    else:
        px, py = 1 - fx, fy
    r = hypot(px, py) if rnd(i % 4, j % 4, 39) > 0.5 else hypot(1 - px, 1 - py)
    r = r + 0.012 * noise(x, y, 0.3, 0.3, 50)
    v = r * 11
    c = abs(v - floor(v) - 0.5)
    on = smoothstep(r, 0.08, 0.12) * smoothstep(r, 1.18, 1.1)
    return smoothstep(c, 0.3, 0.17) * on, smoothstep(abs(c - 0.36), 0.12, 0.02) * on
p    = combing()
soft = fbm(freq=6, octaves=6, gain=0.62, seed=57)
fine = fbm(freq=100, octaves=4, gain=0.85, seed=66)
drag = fbm(freq=50, octaves=4, gain=0.75, seed=74)
cut  = (p.cut * (1.45 - 1.5 * drag * (1.3 - clean))).smoothstep(0.35, 0.6)
material(relief=0.007, tile_size=0.2, base=surface(albedo=mix(mix("#d8d0bb", "#efe8d6", 0.5 * soft + 0.3 * drag + 0.3 * p.ridge), mix("#3c2a22", "#62473a", 0.6 * soft + 0.4 * fine), cut),
    roughness=((0.2 + 0.1 * soft + 0.08 * drag) * (1.5 - gloss)).clamp(0.02, 1), height=0.55 - 0.35 * cut + 0.25 * p.ridge + 0.08 * soft))
