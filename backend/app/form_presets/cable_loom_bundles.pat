# Cable loom, 50 cm across: dozens of coloured wires combed into parallel bends, tied every few centimetres, crossing over a black tray
@pixel(units=20, out="height id a tie_")
def loom(x, y):
    sh = 2.4 * sin(y * 0.314159) + 1.1 * sin(y * 0.628318 + 1.3)
    p = x + sh
    sl = 0.314159 * 2.4 * cos(y * 0.314159) + 1.1 * 0.628318 * cos(y * 0.628318 + 1.3)
    c = sqrt(1 + sl * sl)
    best, me, aa = 0.05, 0, 0
    for k in range(2):
        q = p * 1.2 + 0.5 * k + 0.35 * noise(x, y, 4, 3, 1251 + k)
        i = floor(q)
        f = (q - i - 0.5) / 0.5
        ii = i % 24
        w = 0.72 + 0.28 * rnd(ii, k, 1253)
        on = rnd(ii, k, 1254) > 0.3 * k
        z = 1 - (f / w) ** 2
        if z > 0 and on:
            hh = 0.25 + 0.22 * k + 0.22 * w * sqrt(z) + 0.06 * noise(ii * 3.1, y, 3, 2.5, 1255)
            if hh > best:
                best, me, aa = hh, 1 + ii + 30 * k, f / w
    g = y / 5 + 0.12 * sin(p * 0.6)
    t = abs(g - floor(g) - 0.5) * 5
    te = 0
    if t < 0.42 and best > 0.1:
        te = 1
        best = max(best, 0.6) + 0.12 * smoothstep(t, 0.42, 0.34) + 0.03 * sin(p * 12)
    return best, me, aa, te
sheen = 0.6        # gloss of the insulation
s    = loom()
r    = tile_random(s.id, seed=1256).value
soft = fbm(freq=6, octaves=6, seed=1257)
fine = fbm(freq=60, octaves=4, gain=0.8, seed=1258)
col  = ramp(r, [(0, "#c8382e"), (0.13, "#2f2f33"), (0.3, "#e0b030"), (0.42, "#2f66b0"), (0.56, "#dcdad2"), (0.66, "#3a8a4c"), (0.78, "#d87a2c"), (0.88, "#7a4a9a")], interpolation="constant")
lin  = (0.14 - abs(s.a - 0.1)).smoothstep(0, 0.05) * (tile_random(s.id, seed=1259).value - 0.7).smoothstep(0, 0.01)
col  = mix(col * (0.85 + 0.2 * soft), "#e8e4d6", lin)
on   = s.height.smoothstep(0.1, 0.16)
material(relief=0.06, tile_size=0.5, base=surface(albedo=mix(mix("#2a2b2e", col, on), mix("#dcdcd4", "#c4c2b8", fine), s.tie_), roughness=0.55 - 0.32 * sheen * on + 0.1 * fine, height=s.height))
