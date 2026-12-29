# Interlocking foam puzzle mat, 1 m across: soft play mat squares joined with round jigsaw tabs, two greys and yellow, leaf grain on top
grain = 0.5        # embossed grain
depth = 0.5        # depth of the relief
vary = 0.4         # difference in tone from piece to piece
@pixel(units=4, out="edge id")
def puzzle(x, y):
    x, y = x + 0.42, y + 0.42
    i, j = floor(x), floor(y)
    fx, fy = x - i, y - j
    d = 9
    u, v = i, j
    for k in range(2):
        t = y if k == 0 else x
        s = x if k == 0 else y
        e = round(s)
        dd = s - e
        m = t * 3
        c = floor(m)
        q = (m - c - 0.5) / 3
        sg = 1 if c % 2 > 0.5 else -1
        dn = dd * sg
        near = min(abs(t - floor(t)), 1 - (t - floor(t)))
        kn = hypot(q, dn - 0.075) - 0.075
        nk = max(abs(q) - 0.05, max(-dn, dn - 0.08))
        tab = min(kn, nk)
        inside = (tab < 0) * (near > 0.05)
        cell = floor(s)
        own = e - 1 if sg > 0 else e
        if inside > 0.5:
            cell = own
        if k == 0:
            u = cell
        else:
            v = cell
        bd = abs(tab) if dn > -0.0 and near > 0.05 else 9
        ln = abs(dn) if (abs(q) > 0.05 or near < 0.05) else 9
        d = min(d, min(bd, ln))
    return smoothstep(d, 0.004, 0.02), 1 + u % 4 + 4 * (v % 4)
p    = puzzle()
soft = fbm(freq=6, octaves=6, gain=0.62, seed=442)
fine = fbm(freq=100, octaves=4, gain=0.85, seed=451)
hue  = ramp(tile_random(p.id, seed=459).value, [(0, "#8f979d"), (0.4, "#5c666e"), (0.75, "#e3b93a")], interpolation="constant")
g    = warp(worley(scale=60, bend=0.4, seed=470).border, amount=0.01, seed=477).smoothstep(0, 0.3)
scuff = scratches(count=90, length=(0.02, 0.1), width=0.0014, angle_spread=180, curve=0.4, seed=486)
material(relief=0.012, tile_size=1.0, base=surface(albedo=(mix(hue * (0.86 + 0.12 * g + 0.1 * soft), "#25282b", (1 - p.edge) * 0.8) + 0.05 * scuff) * (1 - 0.4 * vary * tile_random(p.id, seed=494).value),
    roughness=0.62 + 0.14 * fine - 0.08 * g, height=(0.55 * p.edge + 0.12 * grain * g + 0.06 * soft - 0.03 * scuff) * (0.4 + 1.2 * depth)))
