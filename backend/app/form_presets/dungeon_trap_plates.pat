# Dungeon trap floor, 2 m across: square flagstones, some sunk as pressure plates with a brass rim, others pierced by a grid of dark holes, dust in the joints
traps = 0.5        # share of trapped slabs
t    = tiles(count=(4, 4), gap=0.008, bevel=0.01, height_var=0.12, wear=0.5, seed=1061)
q    = tile_random(t.id, seed=1062).value
@pixel(units=1, out="hole rim_ press")
def trap(x, y):
    u, v = t.uv.x - 0.5, t.uv.y - 0.5
    k = q(x, y)
    m = max(abs(u), abs(v))
    if k < 0.42 * traps + 0.05:
        a, b = u * 6.4 + 0.5, v * 6.4 + 0.5
        d = hypot(a - floor(a) - 0.5, b - floor(b) - 0.5)
        on = m < 0.39
        return smoothstep(d, 0.27, 0.23) * on, smoothstep(abs(d - 0.32), 0.07, 0.04) * on, 0
    if k > 1 - 0.42 * traps - 0.05:
        c = max(m, (abs(u) + abs(v)) * 0.78)
        e = smoothstep(abs(max(abs(u) + abs(v) - 0.12, 0) * 0 + hypot(u, v) - 0.13), 0.02, 0.01)
        return 0, max(smoothstep(abs(c - 0.36), 0.022, 0.014), e), smoothstep(c, 0.35, 0.34)
    return 0, 0, 0
c    = trap()
d    = fine_detail(id=t.id, size=0.03, specks=0.4, pits=0.45, cracks=0.35, seed=1063)
soft = fbm(freq=5, octaves=7, gain=0.62, seed=1064)
crk  = crack_line(count=(4, 4), start=(0.2, 0.1), end=(0.7, 0.9), chance=0.3, width=0.004, jagged=0.6, seed=1065).depth
st   = palette(id=t.id, colors=["#77736c", "#86806f", "#6a6a6a", "#8f8676"], size=0.15, seed=1066) * (0.5 + d.tone)
st   = mix(mix(st, "#3c3834", max(t.edge.smoothstep(0.6, 1), crk * 0.7)), "#5f594e", soft.smoothstep(0.5, 0.7) * 0.5)
st   = mix(st, "#232120", c.hole)
g    = (c.rim_ * c.press.smoothstep(-1, 0) * (fbm(freq=20, octaves=4, seed=1067) + 0.25)).threshold(0.5) * (1 - c.hole.threshold(0.3))
fine = fbm(freq=50, octaves=4, gain=0.8, seed=1068)
material(relief=0.035, tile_size=2.0, base=surface(albedo=mix(st, mix("#a9854a", "#d0ad6a", fine), g), roughness=mix(0.84, 0.36 + 0.2 * fine, g), height=0.75 * t.height + 0.08 * d.height - 0.7 * c.hole - 0.2 * c.press + 0.05 * g - 0.12 * crk, metallic=g))
