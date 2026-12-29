# Rubber grip with mushroom ribs, 10 cm across: handle grip with thin soft fins, a band of diamonds and a smooth palm panel, black and red
worn = 0.4         # wear on the high spots
depth = 0.5        # depth of the relief
@pixel(units=8, out="height kind")
def grip(x, y):
    k = floor(y / 4)
    f = y - 4 * k
    if f < 1.9:
        v = f * 3.684
        a = abs(v - floor(v) - 0.5)
        n = 0.5 + 0.5 * cos(x * 6.2832 * 2 + 3 * floor(v) * 1.57)
        return 0.15 + 0.75 * smoothstep(a, 0.24, 0.17) * (0.85 + 0.15 * smoothstep(n, 0.2, 0.4)), 0
    if f < 3.2:
        u, w = (x + f * 1.0) * 1.5, (x - f * 1.0) * 1.5
        a, b = abs(u - floor(u) - 0.5), abs(w - floor(w) - 0.5)
        e = min(0.5 - max(a, b), min(f - 1.95, 3.15 - f))
        return 0.15 + 0.6 * smoothstep(e, 0.04, 0.16), 1
    e = min(f - 3.25, 3.95 - f)
    return 0.15 + 0.5 * smoothstep(e, 0, 0.12), 2
p    = grip()
soft = fbm(freq=6, octaves=6, gain=0.62, seed=30)
fine = fbm(freq=100, octaves=4, gain=0.85, seed=37)
wv   = (p.height * 0.7 + 0.5 * soft - 0.85 + 0.35 * worn).smoothstep(0, 0.25)
red  = (1 - abs(p.kind - 1)).clamp()
material(relief=0.025, tile_size=0.1, base=surface(albedo=mix(mix(mix("#27282a", "#3e4043", fine), mix("#9e1f22", "#c8393a", fine), red) * (0.8 + 0.25 * p.height), "#77797b", wv * 0.4),
    roughness=0.72 - 0.25 * wv + 0.1 * fine, height=(p.height + 0.02 * fine) * (0.4 + 1.2 * depth)))
