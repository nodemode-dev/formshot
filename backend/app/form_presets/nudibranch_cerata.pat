# Sea slug fingers, 4 cm across: soft blue-violet fingers in a dense mane, each banded gold and tipped in white
band = 0.6         # strength of the gold bands
@pixel(units=13, out="height id t s")
def locks(x, y):
    best, me, tt, ss = 0, 0, 0, 0
    for k in range(4):
        for g in range(5):
            i, j = floor(x) + g - 2, floor(y / 1.4444) - k
            u, v = i % 13, j % 9
            t = (y / 1.4444 - j - rnd(u, v, 2251)) / 2.4
            if t > 0 and t < 1:
                c = x - i - rnd(u, v, 2252) - 0.9 * (2 * rnd(u, v, 2253) - 1) * t * t + 0.1 * sin(6.2832 * (1.5 * t + rnd(u, v, 2260)))
                w = 0.475 * (1 - t) ** 0.22 * smoothstep(t, -0.1, 0.2)
                if abs(c) < w:
                    z = 0.15 + 0.45 * t + 0.2 * sqrt(1 - (c / w) ** 2) + 0.2 * rnd(u, v, 2254)
                    if z > best:
                        best, me, tt, ss = z, 1 + u + 13 * v, t, c
    return best, me, tt, 0.5 + 0.5 * noise(ss, tt * 2, 0.19, 0.9, me % 97 + 2251)

f    = locks()
r    = tile_random(f.id, seed=2261).value
fine = fbm(freq=50, octaves=4, gain=0.7, seed=2262)
t    = f.t + 0.05 * (r - 0.5)
hue  = ramp(t, [(0.0, "#2f3f8f"), (0.4, "#4a6fc9"), (0.62, "#8a7fd6"), (0.72, "#6a4fb8")])
hue  = mix(hue, "#eda02f", t.smoothstep(0.7, 0.74) * band)
hue  = mix(hue, "#f0ece6", t.smoothstep(0.88, 0.92))
lit  = curvature(f.height, radius=0.02, strength=8).signed
col  = hue * (0.6 + 0.3 * f.height + 0.35 * lit + 0.1 * fine)
gap  = f.height.smoothstep(0.25, 0.05)
material(relief=0.09, tile_size=0.04, base=surface(albedo=mix(col, "#26284a", gap), roughness=0.2 + 0.12 * fine, height=f.height))
