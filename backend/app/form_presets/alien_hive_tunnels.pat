# Hive tunnels, 2.5 m across: funnel mouths of many sizes with ribbed throats in amber wax, spiral lips running into each other
wax  = 0.5         # translucence of the wax
@pixel(units=5, out="z hole t id")
def mouths(x, y):
    best, zz, hl, tt, me = 9, 0, 0, 0, 0
    for m in range(5):
        for n in range(5):
            i, j = floor(x) + m - 2, floor(y) + n - 2
            a, b = i % 5, j % 5
            px, py = x - i - rnd(a, b, 1371), y - j - rnd(a, b, 1372)
            R = 0.28 + 0.5 * rnd(a, b, 1373) ** 2
            r, t = hypot(px, py), atan2(py, px)
            d = r / R * (1 + 0.06 * sin(3 * t + 6 * rnd(a, b, 1374)))
            if d < best:
                best = d
                s = t / 6.2832 + d * 5.5
                rb = 0.5 + 0.5 * cos(6.2832 * s)
                lip = smoothstep(abs(d - 0.72), 0.32, 0.0)
                th = smoothstep(d, 0.66, 0.15)
                zz = 0.35 + 0.45 * lip - 0.6 * th + 0.08 * rb * smoothstep(d, 0.1, 0.4)
                hl, tt, me = smoothstep(d, 0.4, 0.2), rb, 1 + a + 5 * b
    zz -= 0.1 * smoothstep(best, 1.0, 1.6)
    return zz, hl, tt, me
s    = mouths()
r    = tile_random(s.id, seed=1375).value
soft = fbm(freq=5, octaves=6, gain=0.6, seed=1376)
drip = warp(fbm(freq=10, octaves=4, gain=0.55, mode="ridged", seed=1377), amount=0.06, freq=5, seed=1378)
d    = fine_detail(size=0.02, specks=0.3, pits=0.4, seed=1379)
col  = ramp((0.55 * s.z + 0.3 * soft + 0.18 * r + 0.12 * s.t), [(0.05, "#3c2416"), (0.3, "#8a5424"), (0.55, "#c88a34"), (0.8, "#ecc878")]) * (0.75 + 0.45 * d.tone)
material(relief=0.1, tile_size=2.5, base=surface(albedo=mix(col, "#2a1c18", s.hole), roughness=0.36 + 0.2 * d.tone - 0.1 * soft, height=s.z + 0.04 * drip + 0.02 * d.height, emissive="#ff9a30" * (1 - s.hole) * soft * wax * 0.25))
