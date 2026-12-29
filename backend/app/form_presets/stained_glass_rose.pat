# Rose window glass, 1.6 m across: round window of petals and roundels in ruby, blue and gold, lead lines between, small quatrefoil corners
light = 0.55       # light through the glass
@pixel(units=2, out="e id c")
def rose(x, y):
    i, j = floor(x), floor(y)
    px, py = x - i - 0.5, y - j - 0.5
    r, a = hypot(px, py), atan2(py, px) / 6.2832
    k0 = 100 * (i % 2 + 2 * (j % 2))
    e, me, c = 9, 0, 0
    if r > 0.475:
        qx, qy = 0.5 - abs(px), 0.5 - abs(py)
        q = hypot(qx, qy)
        d4 = min(hypot(qx - 0.055, qy), hypot(qx, qy - 0.055)) - 0.05
        e = min(abs(d4), r - 0.475)
        me, c = 90 + (d4 < 0), 2 + (d4 < 0)
        e = min(e, max(0, 9))
        return e, k0 * 0 + me + 10 * (d4 >= 0) * (1 + (px > 0) + 2 * (py > 0)), c
    e = 0.475 - r
    if r > 0.425:
        t = a * 32
        n = floor(t)
        e = min(min(e, r - 0.425), (0.5 - abs(t - n - 0.5)) * 6.2832 / 32 * r)
        return e, k0 + 40 + n % 32, (n % 2)
    n_ = 12
    t = a * n_
    n = floor(t + 0.5)
    f = (t - n) * 6.2832 / n_
    qx, qy = r * cos(f) - 0.345, r * sin(f)
    d = hypot(qx, qy)
    if d < 0.062:
        return 0.062 - d, k0 + 20 + n % 12, 3 + (d < 0.03) * 0
    e = min(0.425 - r, d - 0.062)
    t2 = a * n_ + 0.5
    if r > 0.12:
        lim = 0.27
        pv = abs(r * sin(f)) 
        w = 0.062 * sqrt(max(1 - ((r - 0.19) / 0.085) ** 2, 0))
        if abs(r - 0.19) < 0.085 and pv < w:
            return min(w - pv, 0.085 - abs(r - 0.19)), k0 + n % 12, 4
        e = min(e, r - 0.12)
        if abs(r - 0.19) < 0.095:
            e = min(e, max(pv - w, 0))
        e = min(e, (0.5 - abs(t2 - floor(t2) - 0.5)) * 6.2832 / n_ * r)
        if r > 0.28:
            return min(e, r - 0.28), k0 + 60 + floor(t2) % 12, 1
        return min(e, 0.28 - r), k0 + 75 + floor(t2) % 12, 0
    e = 0.12 - r
    s = 0.055 + 0.03 * cos(6 * a * 6.2832)
    e = min(e, abs(r - s))
    return e, k0 + 97 + (r < s), 2 + (r < s)
s    = rose()
r    = tile_random(s.id, seed=2081).value
sw   = warp(fbm(freq=10, octaves=5, gain=0.55, seed=2082), amount=0.05, freq=7, seed=2083)
hue  = ramp(s.c / 5, [(0, "#23479c"), (0.1, "#b8242c"), (0.3, "#2f8a6a"), (0.5, "#e8b03a"), (0.7, "#7a3f9a")], interpolation="constant")
gl   = hue * (0.62 + 0.45 * r + 0.55 * (sw - 0.3))
lead = (0.0065 - s.e).smoothstep(0, 0.002)
came = (0.0065 - s.e).smoothstep(0, 0.0065).pow(0.5)
fine = fbm(freq=80, octaves=4, gain=0.8, seed=2084)
material(relief=0.012, tile_size=1.6, base=surface(albedo=mix(gl, mix("#3c3d3f", "#66686a", fine), lead), roughness=mix(0.06 + 0.1 * sw, 0.55, lead), height=mix(0.3 + 0.2 * sw + 0.12 * r, 0.55 + 0.4 * came, lead), emissive=gl * (1 - lead) * light))
