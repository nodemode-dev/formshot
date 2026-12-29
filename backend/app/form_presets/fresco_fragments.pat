# Fresco fragments, 80 cm across: broken pieces of old wall painting set back into bare lime mortar, bands of ochre, brick red and blue-green with leaf scrolls, faded
lost = 0.4         # how much is lost
f    = fractures(mode="network", scale=6, width=0.012, width_var=0.6, wiggle=0.3, branches=0.5, seed=2441)
r    = tile_random(f.id, seed=2442).value
@pixel(units=4, out="c ln")
def paint_(x, y):
    q = y - 0.0
    b = y / 2 - floor(y / 2)
    c, l = 0, 0
    if b > 0.62:
        c = 1
    if b > 0.68 and b < 0.94:
        c = 2
    l = max(smoothstep(abs(b - 0.62), 0.008, 0.004), smoothstep(abs(b - 0.68), 0.006, 0.003))
    l = max(l, max(smoothstep(abs(b - 0.94), 0.006, 0.003), smoothstep(min(b, 1 - b), 0.008, 0.004)))
    yy = (b - 0.31) * 2
    s = 0.2 * sin(x * 3.1416)
    l = max(l, smoothstep(abs(yy - s), 0.022, 0.012) * (b < 0.6))
    for m in range(3):
        k = floor(x * 2) + m - 1
        cx = (k + 0.5) / 2
        sd = 1 - 2 * (k % 2)
        px, py = x - cx, yy - 0.2 * sin(cx * 3.1416)
        u, v = px * 0.7 + py * sd * 0.7, py * sd * 0.7 - px * 0.7
        t = u / 0.34
        if t > 0 and t < 1:
            w = 0.085 * sin(3.1416 * t ** 0.8)
            if abs(v) < w and b < 0.6:
                c = 3 + (v > 0)
    g = x * 4
    if b > 0.7 and b < 0.92:
        z = hypot((g - floor(g) - 0.5) / 4, (b - 0.81) * 2)
        if z < 0.09:
            c = 5
        l = max(l, smoothstep(abs(z - 0.09), 0.012, 0.006))
    return c, l
p    = paint_()
soft = fbm(freq=5, octaves=8, gain=0.65, seed=2443)
fine = fbm(freq=60, octaves=4, gain=0.8, seed=2444)
d    = fine_detail(size=0.02, specks=0.4, pits=0.4, cracks=0.3, seed=2445)
wn   = (soft + 0.3 * (fine - 0.5) - 0.62 + 0.15 * lost).smoothstep(0, 0.14)
hue  = ramp(p.c / 6, [(0, "#d8c08a"), (0.0833, "#e4dcc4"), (0.25, "#9a3c2a"), (0.4167, "#4f7a68"), (0.5833, "#7fa08a"), (0.75, "#dca648")], interpolation="constant")
hue  = mix(hue, "#5a3a2c", p.ln * 0.7)
hue  = mix(hue, "#d8cdb6", wn * 0.65) * (0.7 + 0.55 * d.tone)
gone = max(f.depth.smoothstep(0.15, 0.4), (0.75 * lost - r).smoothstep(0, 0.01))
mort = mix("#a89c88", "#c8bda6", d.tone) * (0.85 + 0.25 * soft)
material(relief=.012, tile_size=0.8, base=surface(albedo=mix(hue, mort, gone), roughness=0.86 + 0.06 * d.tone, height=0.7 + 0.12 * r - 0.4 * gone + 0.08 * d.height - 0.05 * wn))
