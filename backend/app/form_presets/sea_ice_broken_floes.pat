# Broken ice floes, 300 m across: sharp-cornered white floes drifting apart on black water, brash ice and thin grey new ice in the leads
@pixel(units=4, out="edge id u v")
def floe(x, y):
    X = x + 0.012 * fbm(x, y, 0.2, 0.2, 88, 4)
    Y = y + 0.012 * fbm(x, y, 0.2, 0.2, 89, 4)
    f1, f2, me, uu, vv = 9, 9, 0, 0, 0
    for j in range(-1, 2):
        for i in range(-1, 2):
            gx, gy = floor(X) + i, floor(Y) + j
            a, b = gx % 4, gy % 4
            dx = X - gx - 0.5 - 0.9 * (rnd(a, b, 81) - 0.5)
            dy = Y - gy - 0.5 - 0.9 * (rnd(a, b, 82) - 0.5)
            d = hypot(dx, 1.0 * dy)
            if d < f1:
                t = 6.283 * rnd(a, b, 83)
                f2, f1, me = f1, d, 1 + a + b * 4
                uu, vv = dx * cos(t) + dy * sin(t), dy * cos(t) - dx * sin(t)
            elif d < f2:
                f2 = d
    return f2 - f1, me, uu, vv
@pixel(units=17, out="edge id u v")
def chip(x, y):
    X = x + 0.01 * fbm(x, y, 0.2, 0.2, 98, 4)
    Y = y + 0.01 * fbm(x, y, 0.2, 0.2, 99, 4)
    f1, f2, me, su, sv = 9, 9, 0, 0, 0
    for j in range(-1, 2):
        for i in range(-1, 2):
            gx, gy = floor(X) + i, floor(Y) + j
            a, b = gx % 17, gy % 17
            dx = X - gx - 0.5 - 0.9 * (rnd(a, b, 91) - 0.5)
            dy = Y - gy - 0.5 - 0.9 * (rnd(a, b, 92) - 0.5)
            d = hypot(dx, 1.0 * dy)
            if d < f1:
                t = 6.283 * rnd(a, b, 93)
                f2, f1, me = f1, d, 1 + a + b * 17
                su, sv = dx * cos(t) + dy * sin(t), dy * cos(t) - dx * sin(t)
            elif d < f2:
                f2 = d
    return f2 - f1, me, su, sv
apart = 0.5        # how far the floes have drifted
a, b = floe(), chip()
r, k = tile_random(a.id, seed=101).value, tile_random(b.id, seed=102).value
k2   = tile_random(b.id, seed=103).value
big  = (a.edge - 0.06 - 0.26 * apart * r).smoothstep(0, 0.008)
brk  = (b.edge - 0.05 - 0.4 * k2).smoothstep(0, 0.02) * (k - 0.35).smoothstep(0, 0.01)
near = (0.5 - a.edge).smoothstep(0, 0.1)
brash = brk * (1 - big) * near
ridge = fractures(mode="network", scale=6, width=0.006, width_var=0.8, wiggle=0.3, branches=0.6, seed=104).depth
soft = fbm(freq=6, octaves=8, gain=0.66, seed=105)
grit = fbm(freq=100, octaves=5, gain=0.95, seed=106)
nil  = (fbm(freq=4, octaves=5, gain=0.55, seed=107) - 0.5).smoothstep(0, 0.02)
pond = (soft - 0.62).smoothstep(0, 0.03) * big
sea  = mix("#1f2c36", "#54646e", nil * (0.5 + 0.4 * soft))
ice  = mix("#dbe3e7", "#f0f0ee", 0.5 * grit + 0.5 * soft) * (0.93 + 0.07 * r)
ice  = mix(mix(ice, "#b9c9d3", ridge * 0.5), "#6fa9bd", pond * 0.8)
on   = max(big, brash)
h    = 0.12 + on * (0.5 + 0.12 * r + 0.08 * soft + 0.35 * ridge * big) + 0.02 * grit * on - 0.12 * pond
material(relief=0.016, tile_size=300, base=surface(albedo=mix(sea, mix(ice, "#cbd8df", brash * (1 - big) * k), on), roughness=mix(0.07 + 0.2 * nil, 0.75 - 0.65 * pond, on), height=h))
