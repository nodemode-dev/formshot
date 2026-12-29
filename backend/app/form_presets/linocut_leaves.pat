# Linocut leaves, 30 cm across: bold cut leaf sprays in forest green on oatmeal paper, wide white veins, rows of gouge marks in the cleared ground
inked = 0.7        # how full the ink lies
@pixel(units=3, out="ink")
def spray(x, y):
    best = 0
    lf = 0
    out = 9
    for m in range(3):
        for n in range(3):
            i, j = floor(x) + m - 1, floor(y) + n - 1
            a, b = i % 3, j % 3
            px, py = x - i - 0.5, y - j - 0.5
            an = 0.5 + 6.2832 * rnd(a, b, 1911)
            u, v = px * cos(an) + py * sin(an), py * cos(an) - px * sin(an)
            v += 0.35 * u * u - 0.04
            if abs(u) < 0.72:
                w = 0.017 + 0.009 * u
                if abs(v) < w * 1.4:
                    best = max(best, smoothstep(abs(v), w, w * 0.6))
                out = min(out, abs(v) - w)
            for k in range(6):
                s = 1 - 2 * (k % 2)
                c = -0.52 + 0.2 * k
                qx, qy = u - c, v * s
                g = 0.85
                p, q = qx * cos(g) + qy * sin(g), qy * cos(g) - qx * sin(g)
                ln = 0.47 - 0.025 * k
                t = p / ln
                if t > 0 and t < 1:
                    w = 0.125 * sin(3.1416 * t ** 0.75)
                    d = abs(q) - w
                    out = min(out, d)
                    if d < 0:
                        r = t * 7 - abs(q) * 7
                        vn = max(smoothstep(abs(q), 0.011 * (1.2 - t), 0.005), smoothstep(abs(r - floor(r) - 0.5), 0.13, 0.07) * smoothstep(abs(q), 0.012, 0.022))
                        best = max(best, smoothstep(d, 0, -0.008) * (1 - vn))
    g1, g2 = floor(y * 13), 0
    f = y * 13 - g1 - 0.5
    h2 = x * 4 + 0.37 * (g1 % 39) + 0.5 * noise(x, y, 0.8, 0.8, 1912)
    k = h2 - floor(h2)
    gm = smoothstep(abs(f), 0.17 * sin(3.1416 * k), 0.17 * sin(3.1416 * k) - 0.08) * (k > 0.1) * (rnd(floor(h2) % 60, g1 % 39, 1913) > 0.3) * smoothstep(out, 0.03, 0.05)
    return max(best, gm * 0.9)
ik   = spray().ink
tooth = fbm(freq=60, octaves=4, gain=0.8, seed=1914)
soft = fbm(freq=5, octaves=6, gain=0.6, seed=1915)
salt = (0.6 * tooth + 0.5 * soft - 0.6 + 0.4 * inked).smoothstep(0, 0.12)
v    = ik * salt
paper = mix("#dccfb4", "#ebe2cc", tooth) * (1 - 0.08 * scatter(count=500, shape="line", size=0.006, seed=1916).height)
material(relief=0.0018, tile_size=0.3, base=surface(albedo=mix(paper, mix("#23492f", "#33603e", soft), v * 0.95), roughness=0.84 - 0.18 * v, height=0.5 + 0.3 * tooth + 0.18 * v))
