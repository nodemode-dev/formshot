# Cracked fresco, 1.6 m across: faded wall painting of garlands on red and ochre fields, crossed by cracks, white fills and holes down to the lime
lost = 0.35        # how much of the painting is lost
cracks = 0.6       # cracks
@pixel(units=8, out="f leaf rose line")
def lay(x, y):
    j = floor(y / 4)
    v = y - 4 * j
    q = 0.02 * fbm(x, y, 0.25, 0.25, 3)
    c = 2 + 0.55 * cos(6.2831853 * x / 4) + 8 * q
    f = v < 0.5
    ln = min(abs(v - 0.5 + q), abs(v - 0.72 + q), abs(v - 3.85 + q))
    leaf, rose = 0, 0
    for k in range(3):
        i = floor(x / 0.25) + k - 1
        cx = 0.25 * i + 0.125
        cy = 2 + 0.55 * cos(6.2831853 * cx / 4)
        s = 1 - 2 * (abs(i) % 2)
        a = 0.6 * s + 0.35 * (rnd((i + 32) % 32, j, 4) - 0.5)
        dx, dy = x - cx, v - cy
        l, w1 = dx * cos(a) + dy * sin(a), -dx * sin(a) + dy * cos(a)
        w1 = w1 - s * 0.12
        leaf = max(leaf, smoothstep(1 - (l / 0.26) ** 2 - (w1 / 0.085) ** 2 + 6 * q, 0, 0.25) * (0.6 + 0.4 * rnd((i + 32) % 32, j, 5)))
    g = x - 2 * floor(x / 2) - 1
    d = hypot(g, v - 2 - 0.55 * cos(6.2831853 * (floor(x / 2) * 2 + 1) / 4))
    rose = smoothstep(d + 3 * q + 0.03 * cos(6 * atan2(v - 2 - 0.55 * cos(6.2831853 * (floor(x / 2) * 2 + 1) / 4), g)), 0.30, 0.26) * (0.55 + 0.45 * abs(cos(26 * d)))
    return f, leaf, rose, smoothstep(ln, 0.035, 0.02)
w    = lay()
d    = fine_detail(size=0.025, specks=0.5, pits=0.4, cracks=0.4, seed=1291)
soft = fbm(freq=4, octaves=9, gain=0.7, seed=1292)
wash = fbm(freq=9, octaves=7, gain=0.7, seed=1293)
pic  = mix(mix("#8f3f2c", "#a9573c", wash), mix("#b98a3f", "#cda35c", wash), w.f)
pic  = mix(pic, mix("#4f6a4c", "#8aa07a", wash), 0.85 * (w.leaf > 0.05).clamp() * (0.5 + 0.5 * w.leaf))
pic  = mix(pic, mix("#d8b9a0", "#efe0cc", w.rose), (w.rose > 0.1).clamp() * 0.9)
pic  = mix(pic, "#e3d6bd", 0.8 * w.line)
fade = (soft + 0.4 * (wash - 0.5) - 0.42).smoothstep(0, 0.4)
wall = mix(pic, "#cdbfa5", 0.42 * fade) * (0.6 + 0.8 * d.tone)
f1   = fractures(mode="network", scale=3, width=0.004, width_var=0.8, wiggle=0.6, branches=0.9, seed=1294).depth
k    = crack_open(f1, width=0.0035, crumb=0.005, reach=0.06, web=0.6, seed=1295)
hole = (fbm(freq=5, octaves=9, gain=0.62, seed=1296) + 0.25 * k.dist.smoothstep(0.05, 0) - 1.0 + 0.55 * lost).smoothstep(0, 0.008)
wall = mix(wall, mix("#b8a98d", "#d6cab2", d.tint) * (0.5 + d.tone), hole)
wall = mix(wall, "#e4dcca", 0.8 * k.chip * (1 - hole))
wall = mix(wall, "#4a3b2c", cracks * 0.85 * k.open)
material(relief=0.005, tile_size=1.6, base=surface(albedo=wall, roughness=0.92, height=0.6 - 0.45 * hole + 0.15 * soft - 0.35 * cracks * k.open - 0.15 * k.chip + 0.15 * d.height))
