# Penny floor, 25 cm across: copper coins laid edge to edge in resin, every tone from bright to near black, glossy pour on top
@pixel(units=12, out="height id r")
def penny(x, y):
    h = 12 / 14
    best, me = 9, 0
    for k in range(3):
        j = floor(y / h) + k - 1
        off = 0.5 * (abs(j) % 2)
        i = floor(x - off)
        for q in range(3):
            c = i + q - 1
            r = hypot(x - (c + off + 0.5), y - (j + 0.5) * h)
            if r < best:
                best, me = r, 1 + (c + 12) % 12 + 12 * ((j + 14) % 14)
    rim = smoothstep(abs(best - 0.455), 0.03, 0.01)
    return smoothstep(best, 0.492, 0.478) * (0.8 + 0.2 * rim), me, best
c    = penny()
r, q = tile_random(c.id, seed=1).value, tile_random(c.id, seed=2).value
new  = 0.3         # share of bright coins
relief_ = fbm(freq=44, octaves=4, gain=0.55, seed=3).smoothstep(0.4, 0.62) * (0.36 - c.r).smoothstep(0, 0.04)
soft = fbm(freq=60, octaves=4, gain=0.7, seed=4)
on   = c.height.threshold(0.4)
tone = (q - 0.5 * new).clamp()
cu   = ramp(tone, [(0, "#e8a87e"), (0.3, "#c98660"), (0.6, "#a56f50"), (0.85, "#8d6249")]) * (0.95 + 0.1 * soft)
material(relief=0.003, tile_size=0.25, base=surface(albedo=mix("#3a2b22", mix(cu, cu * 1.12, relief_), on), metallic=on, roughness=mix(0.12, 0.2 + 0.2 * r + 0.08 * soft - 0.08 * relief_, on), height=0.75 * c.height + 0.2 * relief_))
