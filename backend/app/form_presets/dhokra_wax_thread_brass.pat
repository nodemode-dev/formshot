# Lost-wax thread brass, 15 cm across: folk casting built from wax threads, flat coils in squares of parallel cords, plaits between, rough and golden
soot = 0.4         # casting soot left in the grooves
@pixel(units=4, out="height id")
def form(x, y):
    x, y = (x + 0.4) % 4, (y + 0.4) % 4
    wx, wy = x + 0.02 * noise(x, y, 0.5, 0.5, 735), y + 0.02 * noise(x, y, 0.5, 0.5, 742)
    i, j = floor(wx), floor(wy)
    a, b = wx - i - 0.5, wy - j - 0.5
    c = i % 4 + 4 * (j % 4)
    r, t = hypot(a, b), atan2(b, a) / 6.2832
    m = max(abs(a), abs(b))
    th = 0.075
    if m > 0.42:
        q = (a if abs(b) > abs(a) else b) * 12
        s = 1 if (a if abs(b) > abs(a) else b) > 0 else -1
        v = (0.5 - m) / 0.08
        p = q + v * 0.9
        return 0.45 + 0.35 * abs(sin(3.1416 * p)) ** 0.7 * sqrt(max(1 - (v * 0.95) ** 2, 0)), 1 + c
    if r < 0.36:
        k = r / th - (t if (i + j) % 2 > 0.5 else -t)
        f = (k - round(k)) * 2
        return 0.4 + 0.45 * sqrt(max(1 - f * f, 0)) + 0.2 * smoothstep(r, 0.06, 0.02), 20 + c
    d = (m - 0.36) / th if (i + j) % 2 > 0.5 else (abs(a) + abs(b)) / th * 0.7
    f = (d - floor(d) - 0.5) * 2
    return 0.25 + 0.35 * sqrt(max(1 - f * f, 0)), 40 + c
m    = form()
h    = m.height.blur(0.0015)
d    = fine_detail(size=0.02, specks=0.4, pits=0.5, seed=749)
soft = fbm(freq=6, octaves=8, gain=0.68, seed=756)
low  = ((0.62 - h) * 1.6 + soft - 0.6 + 0.4 * soot).smoothstep(0, 0.35)
blk  = (low + 0.2 * d.tone - 0.75).smoothstep(0, 0.1).threshold(0.5)
material(relief=0.05, tile_size=0.15, base=surface(albedo=mix(mix(mix("#c79a4c", "#edcf8a", 0.5 * d.tone + 0.5 * h), "#94703e", low * 0.7), mix("#372c20", "#594731", d.tone), blk), metallic=1 - blk, roughness=mix(0.3 + 0.18 * d.tone + 0.1 * low, 0.88, blk), height=h + 0.05 * d.height))
