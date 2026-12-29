# Leaded diamond window, 80 cm across: diamond panes of pale green and straw glass in thin lead with small ruby and blue squares at the crossings, a painted leaf spray on every other pane
light = 0.5        # light through the glass
@pixel(units=6, out="e id leaf")
def quar(x, y):
    a, b = x + y * 0.75, x - y * 0.75
    u, v = x + y * 2 / 3, x - y * 2 / 3
    i, j = floor(u / 2), floor(v / 2)
    f, g = u / 2 - i - 0.5, v / 2 - j - 0.5
    e = 0.5 - max(abs(f), abs(g))
    k = 1 + (i + j) % 6 + 7 * ((i - j) % 4)
    px, py = f + g, (f - g) * 1.5
    qx, qy = 0.5 - abs(f), 0.5 - abs(g)
    w = 0.17 - max(qx, qy)
    st_ = w > 0
    if st_:
        return min(w, 9), 60 + (floor(u / 2 + 0.5) + floor(v / 2 + 0.5)) % 2, 0
    e = min(e, -w)
    lf = 0
    if (i % 2 == 0) == (j % 2 == 0):
        st = smoothstep(abs(px - 0.05 * sin(py * 6)), 0.014, 0.007) * (abs(py) < 0.42)
        lf = st
        for n in range(5):
            c = 0.3 - 0.16 * n
            s = 1 - 2 * (n % 2)
            qx, qy = (px - 0.02) * s, py - c
            p, q = qx * 0.8 - qy * 0.6, qy * 0.8 + qx * 0.6
            t = p / 0.24
            if t > 0 and t < 1:
                w = 0.055 * sin(3.1416 * t ** 0.8)
                lf = max(lf, smoothstep(abs(abs(q) - w), 0.012, 0.005) + 0.35 * (abs(q) < w))
    return e, k, clamp(lf, 0, 1)
s    = quar()
r, q = tile_random(s.id, seed=2071).value, tile_random(s.id, seed=2072).value
wavy = warp(fbm(freq=9, octaves=3, gain=0.45, seed=2073), amount=0.03, freq=6, seed=2074)
seed_ = scatter(count=500, size=0.003, scale=(0.2, 1), softness=1, seed=2075).height
lead = (0.045 - s.e).smoothstep(0, 0.008)
came = (0.045 - s.e).smoothstep(0, 0.045).pow(0.5)
fine = fbm(freq=80, octaves=4, gain=0.8, seed=2076)
gl   = ramp(r, [(0, "#c4d8b0"), (0.3, "#dcd8a0"), (0.55, "#b4d0c0"), (0.78, "#e4d8b4"), (0.92, "#a8c8d0")], interpolation="constant") * (0.8 + 0.4 * wavy)
gl   = mix(mix(gl, "#b8323a", (s.id == 60) * 1.0), "#2f5a9c", (s.id == 61) * 1.0)
gl   = mix(gl, "#5a3f24", s.leaf * (0.75 + 0.3 * fine))
dirt = (0.12 - s.e).smoothstep(0, 0.1) * 0.35
material(relief=0.01, tile_size=0.8, base=surface(albedo=mix(mix(gl, "#6a6450", dirt), mix("#4a4b4c", "#74767a", fine), lead), roughness=mix(0.06 + 0.08 * wavy + 0.25 * s.leaf, 0.55, lead), height=mix(0.3 + 0.25 * wavy + 0.1 * q + 0.04 * seed_, 0.6 + 0.4 * came, lead), emissive=gl * (1 - lead) * light * 0.5))
