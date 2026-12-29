# Spanish S-tile roof, 1.8 m across: clay tiles with a high roll and a broad trough in one piece, flashed peach, rust and brown, cut ends in steps
grime = 0.35       # dark weathering
blend = 0.6        # how mixed the firing colours are
@pixel(units=6, out="h1 id lip")
def lay(x, y):
    x, y = (x + 0) % 6, (y + 0.6) % 6
    best, me, lip = -9, 0, 0
    for k in range(2):
        v = y * 0.8333333
        j = floor(v) - k
        f = v - j
        i = floor(x + 0.03 * rnd((j + 5) % 5, 1, 4))
        a = x + 0.03 * rnd((j + 5) % 5, 1, 4) - i
        roll = 0.52 * sqrt(max(1 - ((a - 0.30) / 0.29) ** 2, 0))
        pan = 0.10 * ((a - 0.78) / 0.22) ** 2
        p = max(roll, pan)
        edge = 1.09 - f
        if edge > 0:
            h = p + 0.17 * f + 0.03 * rnd((i + 6) % 6, (j + 5) % 5, 3)
            if h > best:
                best, me, lip = h, 1 + (i + 6) % 6 + 6 * ((j + 5) % 5), smoothstep(edge, 0.04, 0.01)
    return best, me, lip
w    = lay()
own  = tile_random(w.id, seed=1421).value
d    = fine_detail(id=w.id, size=0.03, specks=0.45, pits=0.35, seed=1422)
soft = fbm(freq=5, octaves=9, gain=0.67, seed=1423)
wall = ramp((own + 0.3 * (soft - 0.5)).clamp(), [(0, "#c07a50"), (0.2, "#d69a6e"), (0.4, "#a85a38"), (0.6, "#8a4a34"), (0.8, "#dcae84"), (1, "#b96a44")]) * (0.5 + d.tone)
flash = fbm(freq=8, octaves=6, gain=0.6, seed=1425).smoothstep(0.45, 0.7)
wall = mix("#bf7c54" * (0.5 + d.tone), wall, 0.3 + 0.7 * blend)
wall = mix(wall, "#5d382b", 0.55 * flash * blend)
low  = (0.30 - w.h1).smoothstep(0, 0.2)
wall = mix(wall, "#3f352c", (grime * (0.35 * low + soft.smoothstep(0.5, 0.8))).clamp(0, 0.7)) * (1.1 + 0.15 * w.lip)
material(relief=0.058, tile_size=1.8, base=surface(albedo=wall, roughness=0.88, height=w.h1 + 0.015 * d.height))
