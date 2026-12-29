# City at night from the air, 1000 m across: glowing street grid with bright avenues, amber lamps strung in lines, lit windows and dark parks
power = 0.6        # brightness of the lights
@pixel(units=16, out="lamp glow win roof id")
def town(x, y):

    lamp, glow = 0, 0
    for ax in range(2):
        u, v = (x, y) if ax == 0 else (y, x)
        n = round(u)
        m = n % 16
        big = 1 if m % 4 == 0 else 0
        on = 1 if big > 0 or rnd(m, floor(v) % 16, 121 + ax) > 0.22 else 0
        e = abs(u - n)
        s = v * (5 if big > 0 else 4)
        g = hypot(e - 0.05 * big, (s - floor(s) - 0.5) / (5 if big > 0 else 4))
        lamp = max(lamp, on * smoothstep(g, 0.045 + 0.02 * big, 0.012) * (0.55 + 0.45 * big))
        glow = max(glow, on * smoothstep(e, 0.1 + 0.13 * big, 0) * (0.4 + 0.6 * big))
    dg = (x + y) / 16
    e = abs(dg - round(dg)) * 11.3
    glow = max(glow, smoothstep(e, 0.3, 0))
    s = (x - y) * 3
    lamp = max(lamp, smoothstep(hypot(abs(e) - 0.07, (s - floor(s) - 0.5) / 4.2), 0.07, 0.015))
    gx, gy = floor(x * 3), floor(y * 3)
    me = 1 + gx % 48 + 48 * (gy % 48)
    fx, fy = x * 3 - gx - 0.5, y * 3 - gy - 0.5
    rf = smoothstep(max(abs(fx), abs(fy)), 0.4, 0.34) * (1 - smoothstep(glow, 0.05, 0.2))
    wx, wy = floor(x * 18), floor(y * 18)
    wn = smoothstep(rnd(wx % 288, wy % 288, 124), 0.8, 0.82) * smoothstep(max(abs(x * 18 - wx - 0.5), abs(y * 18 - wy - 0.5)), 0.36, 0.2) * rf
    return lamp, glow, wn, rf, me
t    = town()
r    = tile_random(t.id, seed=125).value
core = fbm(freq=2, octaves=3, gain=0.5, seed=126).smoothstep(0.35, 0.65)
park = (fbm(freq=4, octaves=2, gain=0.3, seed=127) - 0.66).smoothstep(0, 0.01)
live = (1 - park) * (0.35 + 0.65 * core)
fine = fbm(freq=80, octaves=4, gain=0.9, seed=128)
warm = ramp(r, ["#ffb35a", "#ffe2ad", "#cfe4ff"])
em   = mix("#000000", "#ff9a3c", t.glow * 0.28 * live) + mix("#000000", "#ffd596", t.lamp * live) * 1.6 + mix("#000000", warm, t.win * live * r)
col  = mix(mix("#26282d", "#3f4249", r), "#2a2f2a", park) * (0.85 + 0.3 * fine)
col  = mix(col, "#6b5138", t.glow * 0.5 * live)
material(relief=0.012, tile_size=1000, base=surface(albedo=col, roughness=0.85, height=0.15 + t.roof * (0.1 + 0.8 * r * r * core) * (1 - park) + 0.1 * park * fine, emissive=em * (0.4 + 2.6 * power)))
