# Nail art, 30 cm across: hundreds of round nail heads of brass, steel and copper hammered into black board, flowing in curved rows, some standing proud, dented
proud = 0.5        # how unevenly they stand
@pixel(units=18, out="z id a b")
def nails(x, y):
    best, me, uu, vv = 0, 0, 0, 0
    fx = x + 1.2 * sin(y * 0.34907) + 0.5 * sin(y * 0.69813 + 1)
    fy = y + 0.7 * sin(x * 0.34907 + 2)
    for m in range(3):
        for n in range(3):
            j = floor(fy) + n - 1
            i = floor(fx - 0.5 * (j % 2)) + m - 1
            a, b = i % 18, j % 18
            px, py = fx - i - 0.5 - 0.5 * (b % 2), fy - j - 0.5
            r = 0.4 + 0.17 * rnd(a, b, 2331)
            d = hypot(px, py)
            if d < r:
                tx, ty = rnd(a, b, 2332) - 0.5, rnd(a, b, 2333) - 0.5
                hh = 0.35 + 0.3 * proud * rnd(a, b, 2334) + 0.28 * sqrt(1 - (d / r) ** 2) * (0.35 + 0.65 * rnd(a, b, 2335)) + 0.16 * (tx * px + ty * py) / r
                if hh > best:
                    best, me, uu, vv = hh, 1 + a + 18 * b, px / r, py / r
    return best, me, uu, vv
s    = nails()
r, q = tile_random(s.id, seed=2336).value, tile_random(s.id, seed=2337).value
z    = warp(fbm(freq=2, octaves=2, seed=2338), amount=0.1, freq=3, seed=2339)
dent = worley(scale=60, seed=2340).f1
fine = fbm(freq=60, octaves=4, gain=0.8, seed=2341)
sc   = scratches(count=2400, length=(0.004, 0.02), width=0.0008, angle_spread=360, seed=2342)
on   = s.z.threshold(0.1)
met  = ramp((z + 0.22 * (r - 0.5)), [(0, "#c9cbcc"), (0.42, "#dcb868"), (0.55, "#d08a64"), (0.66, "#a6a9ac")], interpolation="constant") * (0.82 + 0.2 * q + 0.1 * fine)
wood = mix("#29292b", "#403d3c", aniso_noise(scale=(6, 90), octaves=5, gain=0.7, seed=2343))
material(relief=.04, tile_size=0.3, base=surface(albedo=mix(wood, met, on), roughness=mix(0.74, 0.18 + 0.22 * q + 0.25 * sc, on), height=max(s.z - 0.05 * dent * on, 0.05 + 0.05 * fine), metallic=on))
