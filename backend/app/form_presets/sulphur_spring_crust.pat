# Sulphur crust, 90 cm across: lemon yellow needles and crusts round little gas vents, orange and white altered ground
@pixel(units=4, out="cone hole red")
def vent(x, y):
    cone, hole, red = 0, 0, 0
    for j in range(-1, 2):
        for i in range(-1, 2):
            gx, gy = floor(x) + i, floor(y) + j
            a, b = gx % 4, gy % 4
            dx = x - gx - 0.5 - 0.8 * (rnd(a, b, 113) - 0.5)
            dy = y - gy - 0.5 - 0.8 * (rnd(a, b, 114) - 0.5)
            q, w = rnd(a, b, 115), rnd(a, b, 116)
            t = 0.0 + 6.283 * (rnd(a, b, 117) - 0.5)
            u, v = dx * cos(t) + dy * sin(t), dy * cos(t) - dx * sin(t)
            r, me = hypot(u, v), 1 + a + b * 4
            if w > 0.35:
                rad = 0.24 + 0.24 * q
                e = r + 0.09 * fbm(x, y, 0.3, 0.3, 111)
                cone = max(cone, smoothstep(e, rad, rad * 0.25))
                hole = max(hole, smoothstep(e, rad * 0.26, rad * 0.14))
                red = max(red, smoothstep(e, rad * 1.5, rad * 0.9))
    return cone, hole, red
v    = vent()
gas  = 0.55        # how much sulphur has settled
soft = fbm(freq=5, octaves=9, gain=0.68, seed=121)
a    = worley(scale=70, bend=0.2, stretch=2, along="y", seed=122)
q    = tile_random(a.id, seed=123).value
cry  = (1 - a.f1).clamp() * (0.4 + 0.8 * q)
g    = rocks(size=0.06, smallest=0.005, large=0.1, amount=0.85, chunky=0.5, rough=0.6, rounding=0.2, seed=124)
d    = fine_detail(id=g.id, size=0.02, specks=0.4, pits=0.5, seed=125)
sul  = (soft + 0.5 * v.cone - 0.82 + 0.4 * gas).smoothstep(0, 0.12)
base_ = palette(id=g.id, colors=[(0, "#c9b8a0"), (0.35, "#ddd3c3"), (0.6, "#b98d6a"), (0.8, "#a8694a"), (1, "#cfc6b8")], size=0.15, seed=126) * (0.5 + d.tone)
base_ = mix(base_, "#c5703a", v.red * (1 - sul) * 0.45)
yel  = ramp(0.6 * q + 0.4 * d.tone, ["#c9a516", "#e0c42c", "#ecd85a", "#d6b81e"]) * (0.65 + 0.5 * cry)
h    = 0.35 * g.height + 0.55 * v.cone + sul * (0.1 + 0.16 * cry) - 0.75 * v.hole + 0.03 * d.height
material(relief=0.06, tile_size=0.9, base=surface(albedo=mix(mix(base_, yel, sul), "#4a3318", v.hole * 0.9), roughness=0.9 - 0.35 * sul * q, height=h))
