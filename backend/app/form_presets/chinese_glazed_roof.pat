# Chinese glazed roof, 1.6 m across: temple-hall yellow, tight rows of glazed half tubes with round nail caps, narrow curved pans between them, dripping glaze
dust = 0.35        # dust in the channels
wear = 0.3         # glaze worn off
@pixel(units=8, out="h1 id tube cap")
def lay(x, y):
    i = floor(x)
    a = x - i - 0.5
    v = y / 2 + 0.02 * rnd(i, 1, 2)
    j = floor(v) % 4
    f = v - floor(v)
    if abs(a) < 0.29:
        c = sqrt(max(1 - (a / 0.29) ** 2, 0))
        k = hypot(a, (f - 0.18) * 2)
        cap = sqrt(max(1 - (k / 0.15) ** 2, 0))
        joint = smoothstep(min(f, 1 - f), 0.0, 0.012)
        return 0.38 + 0.42 * c * (0.96 + 0.04 * joint) + 0.05 * f + 0.17 * cap - 0.05 * (1 - joint), 1 + i + 8 * j, 1, cap
    b = 0.5 - abs(a)
    g = y * 1.5
    q = floor(g)
    return 0.12 + 0.12 * (g - q) + 0.15 * (1 - b / 0.21) ** 2, 100 + (i + (a > 0)) % 8 + 8 * (q % 12), 0, 0
w    = lay()
own  = tile_random(w.id, seed=1401).value
d    = fine_detail(id=w.id, size=0.03, specks=0.45, pits=0.35, seed=1402)
soft = fbm(freq=5, octaves=9, gain=0.67, seed=1403)
wall = ramp((own + 0.3 * (soft - 0.5)).clamp(), [(0, "#b9801f"), (0.25, "#d09a2c"), (0.5, "#e0b045"), (0.75, "#a86d1c"), (1, "#c98b2a")]) * (0.5 + d.tone)
flow = warp(aniso_noise(scale=(70, 6), octaves=4, gain=0.6, seed=1405), amount=0.008, freq=10, seed=1406)
wall = wall * (0.75 + 0.5 * flow)
bare = peel_off(w.h1, id=w.id, amount=0.35 * wear, size=0.02, rough=0.7, curl=0, seed=1407).gone
wall = mix(wall, "#a9714c" * (0.5 + d.tone), bare)
mud  = (dust * (1 - w.tube) * (0.4 + 1.2 * soft)).clamp()
wall = mix(wall, "#6d5d45" * (0.5 + d.tone), mud)
material(relief=0.09, tile_size=1.6, base=surface(albedo=wall, roughness=mix(0.16 + 0.12 * flow, 0.9, max(mud, bare)), height=w.h1 + 0.015 * d.height))
