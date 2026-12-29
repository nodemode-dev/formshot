# Pierced screen blocks, 1.2 m across: cast rings and petals in white-painted concrete, deep shadow, dust on every ledge
dust = 0.4         # dust on the ledges
@pixel(units=4, out="height id")
def screen(x, y):
    i, j = floor(x), floor(y)
    px, py = x - i - 0.5, y - j - 0.5
    ax, ay = abs(px), abs(py)
    r = hypot(px, py)
    frame = 0.055 - (0.5 - max(ax, ay))
    ring = 0.035 - abs(r - 0.4)
    q = hypot(0.5 - ax, 0.5 - ay)
    leaf = 9
    for (cx, cy) in ((0.4, 0), (-0.4, 0), (0, 0.4), (0, -0.4)):
        leaf = min(leaf, abs(hypot(px - cx, py - cy) - 0.4))
    petal = (0.03 - leaf) * (r < 0.41)
    if r >= 0.41:
        petal = -1
    e = max(max(frame, ring), petal)
    e += 0.004 * fbm(x, y, 0.1, 0.1, 5)
    return smoothstep(e, 0.0, 0.03) * (0.92 + 0.08 * rnd(i, j, 2)) - 0.12 * smoothstep(0.012 - min(0.5 - ax, 0.5 - ay), 0, 0.008), 1 + i + 4 * j
s    = screen()
on   = s.height.smoothstep(0.1, 0.5)
soft = fbm(freq=6, octaves=8, gain=0.68, seed=2)
d    = fine_detail(size=0.02, specks=0.35, pits=0.4, seed=3)
r    = tile_random(s.id, seed=4).value
white = mix("#cfcbc0", "#ebe7dc", 0.6 * d.tone + 0.4 * r)
white = mix(white, "#9a8f7c", soft.smoothstep(0.45, 0.75) * dust)
material(relief=0.05, tile_size=1.2, base=surface(albedo=mix("#2b2823", white, on), roughness=0.9, height=0.96 * s.height + 0.012 * d.height))
