# Rain pits, 30 cm across: fine sand stippled by the first heavy drops, little craters with raised crumbly rims
@pixel(units=13, out="h wet")
def drop(x, y):
    h, wet = 0, 0
    for j in range(-1, 2):
        for i in range(-1, 2):
            gx, gy = floor(x) + i, floor(y) + j
            a, b = gx % 13, gy % 13
            dx = x - gx - 0.5 - 0.95 * (rnd(a, b, 203) - 0.5)
            dy = y - gy - 0.5 - 0.95 * (rnd(a, b, 204) - 0.5)
            q, w = rnd(a, b, 205), rnd(a, b, 206)
            t = 0.0 + 6.283 * (rnd(a, b, 207) - 0.5)
            u, v = dx * cos(t) + dy * sin(t), dy * cos(t) - dx * sin(t)
            r, me = hypot(u, v), 1 + a + b * 13
            s = 0.2 + 0.36 * q * q
            e = r / s + 0.12 * noise(x, y, 0.12, 0.12, 201)
            if w > 0.25 and e < 1.8:
                z = 0.75 * smoothstep(abs(e - 1.05), 0.42, 0) - 1.2 * smoothstep(e, 0.95, 0.2)
                h += z * s * 1.4
                wet = max(wet, smoothstep(e, 1.5, 1.1))
    return h, wet
rain = 0.5         # how dark the wet spots are
s    = drop()
sand = fbm(freq=100, octaves=5, gain=1.0, seed=211)
gr   = worley(scale=190, seed=212)
q    = tile_random(gr.id, seed=213).value
soft = fbm(freq=4, octaves=5, gain=0.5, seed=214)
dry  = ramp(q, ["#d2b88e", "#c3a578", "#e0cba6", "#a98d67"]) * (0.75 + 0.3 * sand)
col  = mix(dry, dry * 0.55, s.wet * (0.3 + 0.7 * rain))
material(relief=0.05, tile_size=0.3, base=surface(albedo=col, roughness=0.94 - 0.25 * s.wet, height=0.5 + 0.7 * s.h + 0.25 * soft + 0.04 * sand + 0.03 * q))
