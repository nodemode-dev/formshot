# Floral lace, 20 cm across: cotton flowers and leaves held in a fine hexagon net, scalloped cords round every petal
@pixel(units=2, out="cloth cord")
def lace(x, y):
    best, cd = -1, 0
    for k in range(2):
        px = x - 0.5 - k
        px -= 2 * round(px / 2)
        py = y - 0.5 - k
        py -= 2 * round(py / 2)
        r, a = hypot(px, py), atan2(py, px)
        petal = 0.36 + 0.1 * cos(6 * a) - r
        inner = 0.2 + 0.055 * cos(6 * a) - r
        eye = 0.07 - r
        cd = max(cd, max(smoothstep(abs(petal), 0.022, 0.01), max(smoothstep(abs(inner), 0.018, 0.008), smoothstep(abs(eye), 0.016, 0.007))))
        ring = min(petal, -inner)
        best = max(best, max(ring - 0.02, eye))
        qx, qy = abs(px) - 0.5, abs(py) - 0.5
        lx, ly = (qx + qy) * 0.7071, (qx - qy) * 0.7071
        leaf = 0.1 * (1 - (lx / 0.24) ** 2) - abs(ly)
        if abs(lx) < 0.24:
            best = max(best, leaf - 0.012)
            cd = max(cd, max(smoothstep(abs(leaf), 0.02, 0.009), smoothstep(abs(ly), 0.012, 0.005) * (leaf > 0)))
    return smoothstep(best, 0, 0.01), cd
l0   = lace()
cloth = repeat(l0.cloth, count=2)
cord = repeat(l0.cord, count=2)
net  = hex(count=(46, 53), gap=0.004, bevel=0.002, seed=1)
mesh = (1 - net.height.smoothstep(0.2, 0.7)) * 0.4
w    = weave(count=220, width=0.85, rough=0.5, fibres=6, hairs=0.1, seed=2)
puff = 0.6         # height of the cords
h    = max(max(mesh, cloth * (0.42 + 0.14 * w.height)), cord * (0.4 + puff))
on   = h.smoothstep(0.1, 0.25)
fine = fbm(freq=128, octaves=4, gain=0.95, seed=3)
col  = mix("#d3ccba", "#f7f3e9", 0.6 * h + 0.35 * fine)
material(relief=0.008, tile_size=0.2, base=surface(albedo=mix("#3b3532", col, on), roughness=0.88, height=h, opacity=on))
