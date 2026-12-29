# Cooling vents, 1.6 m across: panels of slanted louvres turned this way and that, bolted frames, a round fan grille in every fourth, heat stain
heat = 0.4         # heat stain and dust
@pixel(units=4, out="z slot bolt_")
def vent(x, y):
    x, y = x + 0.5, y + 0.5
    i, j = floor(x), floor(y)
    a, b = i % 4, j % 4
    px, py = x - i - 0.5, y - j - 0.5
    m = max(abs(px), abs(py))
    z = 0.6 * smoothstep(m, 0.495, 0.48)
    bt = smoothstep(hypot(abs(px) - 0.44, abs(py) - 0.44), 0.026, 0.018)
    k = (a + 2 * b) % 4
    sl = 0
    q = box(px, py, 0.39, 0.39, 0.06)
    if q < 0:
        if k == 0:
            r, t = hypot(px, py), atan2(py, px)
            f = r * 15
            g = smoothstep(abs(f - floor(f) - 0.5), 0.18, 0.24)
            sp = t / 6.2832 * 6
            g = max(g, smoothstep(abs(sp - round(sp)) * 1.0472 * r, 0.02, 0.014))
            if r > 0.37:
                g = 1
            if r < 0.07:
                g = 1
            bl = t / 6.2832 * 7 + r * 1.6
            z = mix(0.05 + 0.22 * (bl - floor(bl)), 0.62, g)
            sl = 1 - g
        else:
            u = px
            if k == 1:
                u = py
            if k == 3:
                u = (px + py) * 0.7071
            f = u * 13
            w = f - floor(f)
            z = 0.12 + 0.55 * w
            sl = smoothstep(w, 0.4, 0.05)
            v = 1 - smoothstep(-q, 0.0, 0.02)
            z = max(z, 0.6 * v)
    return z + 0.1 * bt, sl, bt
s    = vent()
soft = fbm(freq=4, octaves=7, gain=0.64, seed=1241)
fine = fbm(freq=70, octaves=4, gain=0.8, seed=1242)
t    = tiles(count=(4, 4), gap=0, bevel=0, seed=1243)
r    = tile_random(t.id, seed=1244).value
st   = mix("#7f8a90", "#a4adb0", 0.5 * r + 0.3 * fine + 0.3 * soft)
st   = mix(st, "#8a6a4c", (soft - 0.62 + 0.3 * heat).smoothstep(0, 0.2) * 0.6)
material(relief=0.06, tile_size=1.6, base=surface(albedo=mix(st, "#25282b", s.slot * 0.85), roughness=0.42 + 0.16 * fine, height=s.z + 0.008 * fine))
