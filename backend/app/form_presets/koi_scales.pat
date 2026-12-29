# Koi, 25 cm across: thin round scales with silver rims, orange and white patches, a drift of black ink
orange = 0.5       # how much is orange
@pixel(units=18, out="height id fan")
def lap(x, y):
    top, me, fn = 0, 0, 0
    for k in range(3):
        i = floor(x * 1.0) + k - 1
        off = 0.5 * (abs(i) % 2)
        for m in range(2):
            j = floor(y - off) + m
            dx, dy = x - i - 0.0, y - j - off - 0.0
            r = hypot(dx - 0.35, dy * 1.08)
            if r < 0.76:
                h = 0.25 + 0.4 * (dx + 0.45) + 0.15 * smoothstep(r, 0.76, 0.66)
                if h > top:
                    top, me, fn = h, 1 + (i + 18) % 18 + 18 * ((j + 18) % 18), r / 0.76
    return top, me, fn
s    = lap()
r    = tile_random(s.id, seed=2).value
patch = fbm(freq=2, octaves=6, gain=0.55, seed=3) + 0.05 * (r - 0.5)
ink  = fbm(freq=3, octaves=6, gain=0.6, seed=4) + 0.06 * (r - 0.5)
grow = 0.5 + 0.5 * sin(s.fan * 60)
white = mix("#cfcdc6", "#f3efe6", 0.6 * r + 0.4 * grow)
red  = mix("#c4471c", "#ee8433", 0.6 * r + 0.4 * grow)
col  = mix(white, red, (patch - 0.62 + 0.24 * orange).smoothstep(0, 0.02))
col  = mix(col, "#1f2226", (ink - 0.6).smoothstep(0, 0.02) * 0.92)
col  = mix(col, "#e8ebea", s.fan.smoothstep(0.84, 0.97) * 0.45)
material(relief=0.01, tile_size=0.25, base=surface(albedo=col, roughness=0.14 + 0.1 * grow, height=s.height + 0.012 * grow))
