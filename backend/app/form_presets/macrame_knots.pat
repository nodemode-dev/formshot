# Macrame, 25 cm across: rows of square knots in thick cotton cord, open diamonds between
@pixel(units=6, out="height id tw")
def knots(x, y):
    best, me, tw = 0, 0, 0
    for k in range(3):
        j = floor(y) + k - 1
        jj = (j + 6) % 6
        off = 0.5 * (jj % 2)
        for m in range(3):
            i = floor(x - off) + m - 1
            ii = (i + 6) % 6
            px, py = x - i - off - 0.5, y - j - 0.5
            for s in range(3):
                ky = py + 0.26 - 0.26 * s
                bow = ky + 0.35 * px * px * (1 - 2 * (s % 2))
                if abs(px) < 0.36 and abs(bow) < 0.13:
                    h = 0.5 + 0.36 * sqrt(1 - (bow / 0.13) ** 2) * sqrt(max(1 - (px / 0.37) ** 2, 0)) + 0.04 * (s % 2)
                    if h > best:
                        best, me, tw = h, 1 + ii + 6 * jj + 40 * s, px * 2 + bow
            for s in (-1, 1):
                for q in (0.1, 0.24):
                    d, t = line(px, py, s * q, 0.33, s * 0.5 + (s * q - s * 0.5) * 0.0 + 0.0 - s * (0.5 - (0.5 - q) * 0.0) * 0.0, 0.67)
                    d2, t2 = line(px, py, s * q, 0.3, s * (0.5 - q), 0.7)
                    if d2 < 0.075:
                        h = 0.3 + 0.24 * sqrt(1 - (d2 / 0.075) ** 2)
                        if h > best:
                            best, me, tw = h, 200 + ii + 6 * jj + 40 * (s > 0) + 90 * (q > 0.2), t2 * 0.8 + d2
    return best, me, tw
k    = knots()
ply  = 0.5 + 0.5 * sin(k.tw * 70)
r    = tile_random(k.id, seed=1).value
fuzz = fbm(freq=128, octaves=5, gain=1.0, seed=2)
fluff = 0.4        # loose cotton
on   = k.height.smoothstep(0.1, 0.32)
hair = scratches(count=int(1200 * fluff), length=(0.01, 0.04), width=0.0009, angle_spread=180, curve=1.0, seed=3)
cord = mix("#a8977a", "#f2e7d0", 0.4 * k.height + 0.25 * ply + 0.25 * fuzz + 0.1 * r)
material(relief=0.045, tile_size=0.25, base=surface(albedo=mix("#4a4034", mix(cord, "#f7efdd", hair * 0.4), on), roughness=0.92, height=0.88 * k.height + (0.05 * ply + 0.04 * fuzz) * on, opacity=on))
