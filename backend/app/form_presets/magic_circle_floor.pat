# Magic circle, 2 m across: ritual ring drawn in light on dark flagstones, a many pointed star and linked rings inside circles, invented signs around the rim
glow = 0.6         # strength of the light
@pixel(units=1, out="ink")
def circle(x, y):
    px, py = x - 0.5, y - 0.5
    r, a = hypot(px, py), atan2(py, px)
    d = min(abs(r - 0.46), abs(r - 0.445) + 0.001)
    d = min(d, abs(r - 0.355))
    d = min(d, abs(r - 0.135))
    for k in range(10):
        a0, a1 = 6.2832 * k / 10 - 1.5708, 6.2832 * (k + 3) / 10 - 1.5708
        q, t = line(px, py, 0.35 * cos(a0), 0.35 * sin(a0), 0.35 * cos(a1), 0.35 * sin(a1))
        d = min(d, q)
        d = min(d, abs(hypot(px - 0.355 * cos(a0), py - 0.355 * sin(a0)) - 0.034))
    s = a / 6.2832 * 24
    i = floor(s) % 24
    u, v = (s - floor(s) - 0.5) * 0.105, r - 0.4
    e, t = line(u, v, -0.016, 0.022, 0.016 * (2 * (rnd(i, 1, 961) > 0.5) - 1), -0.022)
    d = min(d, e)
    e, t = line(u, v, 0.018, 0.022 * (2 * (rnd(i, 2, 961) > 0.5) - 1), 0.018, 0.0)
    d = min(d, e)
    if rnd(i, 3, 961) > 0.5:
        d = min(d, abs(hypot(u, v) - 0.011))
    for k in range(6):
        a0 = 1.0472 * k
        d = min(d, abs(hypot(px - 0.066 * cos(a0), py - 0.066 * sin(a0)) - 0.066))
    m = min(0.5 - abs(px), 0.5 - abs(py))
    c = hypot(0.5 - abs(px), 0.5 - abs(py))
    d = min(d, min(abs(c - 0.12), abs(c - 0.05)))
    return d
c    = circle()
ln   = (0.0042 - c.ink).smoothstep(0, 0.002)
t    = masonry(count=(5, 5), wear=0.5, mortar=0.3, uneven=0.2, row_offset=0.5, seed=962)
d    = fine_detail(id=t.id, size=0.03, specks=0.4, pits=0.4, cracks=0.3, seed=963)
soft = fbm(freq=9, octaves=5, gain=0.6, seed=964)
st   = palette(id=t.id, colors=["#4a4a56", "#5a5862", "#3f434e", "#625c60"], size=0.15, seed=965) * (0.55 + 0.9 * d.tone)
st   = mix(st, "#28282e", t.gap * 0.7)
lit  = ln * (0.55 + 0.6 * soft)
hal  = (0.03 - c.ink).smoothstep(0, 0.03)
material(relief=0.02, tile_size=2.0, base=surface(albedo=mix(st, "#c8a0ff", lit * 0.8), roughness=0.72 + 0.14 * d.tone, height=t.height + 0.08 * d.height, emissive=("#b070ff" * lit * 4 + "#5f2fd0" * hal * 0.35 * soft) * glow * 1.6))
