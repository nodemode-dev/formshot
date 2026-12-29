# Cosmatesque floor of slabs and mosaic strips, 1.6 m across: square white marble slabs framed by strips of little lozenges in porphyry, green and gold smalti
polish = 0.6       # how much shine is left
veins  = 0.6       # how strongly the stone is veined
shades = ["#d9d4c8", "#6a2c33", "#c79a48", "#ddd5c2", "#3a5c49", "#6f2f36"]
@pixel(units=3, out="height id edge kind_color uv")
def lay(x, y):
    i, j = floor(x), floor(y)
    p, q = x - i - 0.5, y - j - 0.5
    a, b = abs(p), abs(q)
    s = max(a, b)
    k, me, e = 0, 1 + i + 3 * j, 0.29 - s
    side = a > b
    if s > 0.29:
        t, z = q, a
        if not side:
            t, z = p, b
        if s < 0.33:
            e, me, k = min(s - 0.29, 0.33 - s), 20 + side + 2 * (p > 0) + 4 * (q > 0) + 9 * (i + 3 * j), 0
        elif min(a, b) > 0.33:
            e, k, me = min(a, b) - 0.33, 1, 200 + floor(x + 0.5) % 3 + 3 * (floor(y + 0.5) % 3)
            w = (0.5 - a) + (0.5 - b)
            if w < 0.12:
                e, k, me = 0.12 - w, 2, me + 20
            else:
                e = min(e, w - 0.12) * 0.8
        else:
            c, d = (t + 0.5) * 9 + (z - 0.5) * 9, (t + 0.5) * 9 - (z - 0.5) * 9
            f, g = floor(c), floor(d)
            k = 3 + (f + g + 40) % 2
            if k > 3.5 and (f + 40) % 2 == 0:
                k = 5
            e = min(min(min(c - f, f + 1 - c), min(d - g, g + 1 - d)) / 12.8, s - 0.33)
            me = 400 + f + 20 + 41 * (g + 20) + 2000 * (side + 2 * (floor(x + 0.5 * side) % 3) + 6 * (floor(y + 0.5 - 0.5 * side) % 3))
    return smoothstep(e, 0.004, 0.012), me, e, shades[k], (p, q)
t    = lay()
r    = tile_random(t.id, seed=194).value
d    = fine_detail(id=t.id, size=0.04, specks=0.35, pits=0.2, cracks=0.15, seed=72)
vein = warp(fbm(freq=6, octaves=7, gain=0.6, mode="ridged", seed=150), amount=0.05, freq=6, octaves=4, seed=835).smoothstep(0.6, 0.95)
cloud = fbm(freq=13, octaves=6, gain=0.62, seed=665)
stone = t.kind_color * (0.62 + 0.76 * d.tone) * (1 + 0.35 * (r - 0.5) + 0.5 * (cloud - 0.5))
stone = mix(stone, mix("#8f9294", "#7d7f82", r.threshold(0.75)), vein * veins * (0.3 + 0.7 * tile_random(t.id, seed=751).value))
joint = mix("#7d776b", "#a39c8e", d.tint)
material(relief=0.0025, tile_size=1.6, base=surface(albedo=mix(joint, stone, t.height),
    roughness=mix(0.92, 0.5 - 0.36 * polish + 0.12 * d.tone + 0.08 * cloud, t.height), height=0.8 * t.height + 0.08 * d.height + 0.07 * r))
