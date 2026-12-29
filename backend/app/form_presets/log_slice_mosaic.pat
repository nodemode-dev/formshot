# Log slice mosaic, 80 cm across: round branch slices of all sizes set in pale grout, bark rims, rings and star cracks
bark  = 0.7  # how much bark is left
gloss = 0.3  # varnish
@helper
def endgrain(p, q, me, dens):
    """growth rings of a sawn end: p, q from the pith; ring 0..1, distance, direction"""
    r = hypot(p, q * (0.88 + 0.24 * rnd(me, 1, 71)))
    r += 0.05 * noise(p + 3.7 * me, q, 0.9, 0.9, 72) + 0.012 * noise(p + 1.9 * me, q, 0.2, 0.2, 73)
    s = r * dens + 0.6 * noise(r * 5 + me, 0.5, 1, 9, 74)
    f = s - floor(s)
    return smoothstep(f, 0.15, 0.85) * (1 - smoothstep(f, 0.9, 1)), r, atan2(q, p) / 6.28319 + 0.5

@helper
def split_(ang, r, me, R):
    """drying cracks from the pith outwards"""
    c = 0
    for k in range(5):
        a = rnd(me, 10 + k, 75) + 0.012 * noise(r * 6, k + 0.5, 1, 1, 76)
        d = abs(ang - a - round(ang - a)) * 6.28319 * r
        w = R * 0.035 * rnd(me, 20 + k, 75) ** 2 * smoothstep(r, 0.02 * R, 0.4 * R) * smoothstep(r, R, 0.5 * R)
        c = max(c, smoothstep(d, w + 0.002, w * 0.4) * (w > 0.0015))
    return c


discs = [(4.451, 4.771, 0.838), (2.794, 5.66, 0.752), (5.405, 0.679, 0.842), (1.479, 3.263, 0.816), (1.257, 1.293, 0.874), (4.068, 2.027, 0.748), (5.808, 3.652, 0.886), (0.427, 5.393, 0.762), (3.07, 3.52, 0.749), (1.888, 4.61, 0.561), (2.755, 1.326, 0.55), (2.4, 2.29, 0.397), (1.538, 5.853, 0.411), (5.988, 1.966, 0.408), (3.972, 0.757, 0.441), (4.486, 3.327, 0.462), (5.346, 2.515, 0.33), (5.152, 1.853, 0.306), (3.832, 5.81, 0.295), (4.321, 5.951, 0.205), (2.666, 4.557, 0.215), (3.284, 4.692, 0.22), (5.333, 5.346, 0.194), (1.038, 4.444, 0.231), (3.296, 0.664, 0.213), (2.208, 0.558, 0.216), (5.55, 4.962, 0.148), (4.85, 5.729, 0.142), (4.962, 2.92, 0.149), (1.183, 4.899, 0.136), (0.394, 0.457, 0.137), (0.838, 4.021, 0.142), (0.414, 2.479, 0.14), (3.063, 2.394, 0.153), (1.426, 2.308, 0.134), (0.775, 0.253, 0.151), (1.713, 2.281, 0.144), (3.526, 1.234, 0.139), (4.71, 2.658, 0.148), (1.885, 0.352, 0.147)]
@pixel(units=6, out="d id ring rad crack")
def slices(x, y):
    d, me, p, q, R = 9, 0, 0, 0, 1
    wob = 0.03 * noise(x, y, 0.7, 0.7, 80)
    for k, (cx, cy, S) in enumerate(discs):
        dx, dy = x - cx, y - cy
        dx -= 6 * round(dx / 6)
        dy -= 6 * round(dy / 6)
        c = hypot(dx, dy) - S + wob * min(S * 2, 1)
        if c < d:
            d, me, p, q, R = c, 1 + k, dx, dy, S
    e, r, w = endgrain(p / R + 0.15 * (rnd(me, 5, 79) - 0.5), q / R, me, 4 + 9 * R)
    return d, me, e, clamp(-d / R, 0, 1), split_(w, r, me, 0.9)
b    = slices()
in_  = b.d.smoothstep(0.006, -0.006)
r, s = tile_random(b.id, seed=8344).value, tile_random(b.id, seed=1162).value
d    = fine_detail(size=0.02, specks=0.35, pits=0.2, seed=5388)
heart = (b.rad - 0.4 - 0.2 * s).smoothstep(0, 0.05)
wood = mix(mix("#dfbf8e", "#b88a55", b.ring), mix("#b8794a", "#8a502e", b.ring), heart * r.smoothstep(0.2, 0.5)) * (0.55 + 0.6 * d.tone + 0.3 * s)
rim  = (0.13 - b.rad).smoothstep(0, 0.02) * bark
wood = mix(mix(wood, "#4d3626", rim), "#22160e", b.crack)
grout = mix("#a59a88", "#cabfae", d.tone)
material(relief=0.006, tile_size=0.8, base=surface(albedo=mix(grout, wood, in_), roughness=mix(0.9, 0.7 - 0.45 * gloss + 0.2 * rim, in_), height=mix(0.35 + 0.1 * d.height, 0.8 + 0.05 * b.ring + 0.08 * r - 0.3 * b.crack - 0.12 * rim * d.tone, in_)))
