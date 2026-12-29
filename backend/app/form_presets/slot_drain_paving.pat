# Channel drain in paving, 1.6 m across: cast iron channel grating with slanted slots running through square concrete pavers, rust, silt and leaves
rust = 0.45        # rust on the iron
silt = 0.35        # silt in the slots
@pixel(units=16, out="part id e hole")
def lay(x, y):
    x, y = (x + 1.7) % 16, (y + 0) % 16
    if abs(y - 8) < 2.0:
        j = floor(x / 8)
        a = x - 8 * j
        v = y - 8
        s = floor(a)
        u = a - s - 0.5
        sl = 0.35 * v
        c = (a + sl) - floor(a + sl) - 0.5
        slot = box(c, v, 0.20, 1.32, 0.20)
        ed = min(min(a, 8 - a), 2.0 - abs(v))
        ends = min(a, 8 - a) < 0.55 + 0.0
        slot = max(slot, 0.62 + abs(sl) * 0 - min(a, 8 - a))
        return 1, 900 + j, ed, smoothstep(slot, 0.03, -0.03)
    vv = y - 10 if y > 10 else y + 6
    i = floor(x / 4)
    j = floor(vv / 4)
    a, b = x - 4 * i, vv - 4 * j
    return 0, 1 + i + 4 * j, min(min(a, 4 - a), min(b, 4 - b)), 0
w    = lay()
own  = tile_random(w.id, seed=2001).value
d    = fine_detail(id=w.id, size=0.02, specks=0.6, pits=0.4, seed=2002)
soft = fbm(freq=5, octaves=9, gain=0.68, seed=2003)
fine = fbm(freq=70, octaves=6, gain=0.85, seed=2004)
gap  = w.e.smoothstep(0.09, 0.05)
pav  = mix("#8d8a84", "#a8a49b", own) * (0.5 + d.tone)
r    = (0.6 * soft + 0.45 * fine - 0.70 + 0.5 * rust).smoothstep(0, 0.15)
iron = mix("#3f4144" * (0.7 + 0.6 * fine), ramp(fine, ["#5b3422", "#8a4f2e", "#ad7345"]), r)
wall = mix(pav, iron, w.part)
wall = mix(wall, "#3b342b", 0.9 * gap)
wall = mix(wall, mix("#1f1e1c", "#6f6048", silt * soft.smoothstep(0.35, 0.6)), w.hole)
leaf = scatter(count=16, shape="leaf", size=0.03, scale=(0.5, 1), aspect=0.55, profile="flat", seed=2005)
ol   = leaf.height.smoothstep(0.1, 0.2) * 0.9
wall = mix(wall, ramp(tile_random(leaf.id, seed=2006).value, ["#8a5a2c", "#b0803a", "#6e4a2a"]), ol)
material(relief=0.022, tile_size=1.6, base=surface(albedo=wall, roughness=mix(0.92, 0.6 + 0.3 * r, w.part), height=(0.75 + 0.08 * own + 0.06 * fine * w.part) * (1 - w.hole) - 0.35 * gap * (1 - w.hole) + 0.04 * d.height + 0.05 * ol))
