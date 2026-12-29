# Painted majolica, 60 cm across: a cobalt flower and corner leaves brushed on a warm white glaze, no two brush loads alike
ink_ = 0.8         # strength of the blue
@pixel(units=3, out="height id ink")
def painted(x, y):
    i, j = floor(x), floor(y)
    wob = 0.022 * fbm(x, y, 0.16, 0.16, 11)
    px, py = x - i - 0.5, y - j - 0.5
    e = 0.5 - max(abs(px), abs(py))
    r, a = hypot(px, py) + wob, atan2(py, px)
    leaf = 0.24 + 0.13 * cos(8 * a)
    ink = smoothstep(leaf - r, 0, 0.02) * (0.45 + 0.55 * smoothstep(abs(leaf - r), 0.05, 0.0))
    ink = ink * smoothstep(r, 0.055, 0.075)
    ink = max(ink, smoothstep(0.03 - abs(r - 0.045), 0, 0.01) * 0.9)
    qx, qy = 0.5 - abs(px), 0.5 - abs(py)
    q, b = hypot(qx, qy) + wob, atan2(qy, qx)
    arch = abs(q - 0.3)
    ink = max(ink, smoothstep(0.016 - arch, 0, 0.012))
    bud = 0.15 + 0.08 * cos(4 * b + 3.1416)
    ink = max(ink, smoothstep(bud - q, 0, 0.02) * 0.75)
    ink = max(ink, smoothstep(0.012 - abs(e - 0.035 + wob * 0.4), 0, 0.01) * 0.8)
    return smoothstep(e, 0.008, 0.03), 1 + i + 3 * j, ink
t    = painted()
r    = tile_random(t.id, seed=2).value
load = fbm(freq=26, octaves=6, gain=0.7, seed=3)
d    = fine_detail(id=t.id, size=0.03, specks=0.4, pits=0.35, cracks=0.2, seed=4)
white = mix("#d8d2c2", "#efeadd", 0.4 * r + 0.6 * d.tone)
blue = mix("#5f7fb8", "#1c3576", (load + 0.4 * t.ink).smoothstep(0.35, 0.95))
face = t.height.smoothstep(0.05, 0.4)
material(relief=0.004, tile_size=0.6, base=surface(albedo=mix(mix("#8b8375", "#aca393", d.tint), mix(white, blue, ink_ * 1.25 * t.ink * (0.55 + 0.45 * load.smoothstep(0.25, 0.6))), face),
    roughness=mix(0.9, 0.12 + 0.1 * load + 0.1 * d.tone, face), height=0.9 * t.height + 0.05 * d.height + 0.02 * t.ink))
