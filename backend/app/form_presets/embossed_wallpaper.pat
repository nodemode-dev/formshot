# Embossed damask paper, 60 cm across: raised leaves and flowers in sage on pale stripes, paper grain, faint seams
raise_ = 0.6       # height of the emboss
@pixel(units=2, out="leaf line")
def damask(x, y):
    best, ln = -1, 0
    for k in range(2):
        px = x - 0.5 - k
        px -= 2 * round(px / 2)
        py = y - 0.5 - k
        py -= 2 * round(py / 2)
        ax = abs(px)
        frame = 0.5 * (1 + cos(3.1416 * py))
        run = abs(ax - frame) * 0.62
        best = max(best, 0.03 + 0.022 * cos(py * 3.1416 * 10) - run)
        r, a = hypot(px, py + 0.12), atan2(px, -py - 0.12)
        rose = 0.21 + 0.055 * abs(cos(2.5 * a)) - r
        ln = max(ln, smoothstep(abs(r - 0.075), 0.014, 0.006))
        ln = max(ln, smoothstep(abs(sin(2.5 * a)) * r, 0.012, 0.004) * smoothstep(r, 0.09, 0.11) * smoothstep(r, 0.25, 0.2))
        stem = 0.016 - max(ax, abs(py - 0.32) - 0.24)
        best = max(best, max(rose, stem))
        for cy, tilt, long in ((0.36, -0.75, 0.2), (0.2, 0.35, 0.17), (-0.5, 1.15, 0.13)):
            qx, qy = ax - long * 0.85, py - cy
            u, v = qx * cos(tilt) + qy * sin(tilt), qy * cos(tilt) - qx * sin(tilt)
            leaf = 0.34 * long * (1 - (u / long) ** 2) - abs(v)
            if abs(u) < long:
                best = max(best, leaf)
                ln = max(ln, smoothstep(abs(v), 0.01, 0.004) * smoothstep(leaf, 0, 0.01))
    return smoothstep(best, 0, 0.012), ln
p    = damask()
leaf = repeat(p.leaf, count=2)
line = repeat(p.line, count=2)
grain = fbm(freq=128, octaves=5, gain=0.95, seed=2)
strp = waves(shape="square", freq=(8, 0)).blur(0.001)
soft = fbm(freq=4, octaves=6, gain=0.6, seed=3)
ground = mix("#d5d0bd", "#e6e1cf", strp) * (0.93 + 0.1 * grain)
sage = mix("#8f9f82", "#a9b79a", 0.5 * soft + 0.5 * grain)
material(relief=0.003, tile_size=0.6, base=surface(albedo=mix(ground, sage, leaf * (1 - 0.6 * line)), roughness=mix(0.82, 0.58, leaf), height=0.2 + raise_ * leaf * (1 - 0.45 * line) + 0.1 * grain))
