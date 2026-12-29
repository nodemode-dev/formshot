# Split firewood stack, 1.4 m across: quartered logs piled for winter, wedge ends with rings running to one corner, bark on the backs, dark gaps
dry   = 0.5  # greyed by a year of drying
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


logs = [(3.359, 5.545, 0.651), (3.047, 3.524, 0.652), (0.565, 1.82, 0.69), (4.858, 4.161, 0.609), (5.893, 5.789, 0.603), (3.693, 0.945, 0.674), (1.452, 0.18, 0.62), (0.421, 4.598, 0.632), (5.08, 2.319, 0.645), (1.615, 2.674, 0.6), (1.741, 4.373, 0.659), (0.395, 3.232, 0.678), (5.581, 0.96, 0.604), (2.55, 1.752, 0.622), (3.789, 2.38, 0.647), (4.564, 5.545, 0.513), (2.213, 5.46, 0.391), (3.794, 4.535, 0.419), (4.408, 3.312, 0.32), (2.707, 0.303, 0.3), (2.629, 4.875, 0.318), (0.79, 5.503, 0.319), (4.958, 0.281, 0.302), (0.511, 0.768, 0.301), (4.669, 0.917, 0.23), (4.314, 1.627, 0.247), (3.894, 3.87, 0.253), (1.614, 5.273, 0.235), (5.212, 4.937, 0.227), (1.547, 1.615, 0.243), (2.847, 2.64, 0.245), (2.177, 0.911, 0.233), (2.179, 3.291, 0.221), (5.578, 3.556, 0.179), (5.586, 4.766, 0.165), (1.573, 1.167, 0.183), (5.498, 3.113, 0.166), (5.167, 3.136, 0.162), (1.448, 3.492, 0.176), (4.281, 0.302, 0.178), (4.883, 1.41, 0.181), (2.238, 0.068, 0.16), (2.592, 4.281, 0.172)]
@pixel(units=6, out="d id ring crack skin")
def heap(x, y):
    d, k, u, v, R = 9, 0, 0, 0, 1
    for n, (cx, cy, S) in enumerate(logs):
        dx, dy = x - cx, y - cy
        dx -= 6 * round(dx / 6)
        dy -= 6 * round(dy / 6)
        c = hypot(dx, dy) - S
        if c < d:
            d, k, u, v, R = c, n, dx, dy, S
    t_ = 3.14159 * rnd(k, 1, 81)
    p, q = (u * cos(t_) + v * sin(t_)) / R, (v * cos(t_) - u * sin(t_)) / R
    edge = -d
    sx, sy = 0, 0
    if R > 0.3:
        sy = sign(q)
        edge = min(edge, abs(q) * R - 0.03)
        if rnd(k, 5 + sy, 81) > 0.4:
            sx = sign(p)
            edge = min(edge, abs(p) * R - 0.03)
    me = 1 + k * 9 + (sx + 1) + 3 * (sy + 1)
    edge += 0.014 * fbm(x, y, 0.2, 0.2, 82, 4)
    g, w, ang = endgrain(p + 0.1 * (rnd(me, 6, 81) - 0.5), q, me, 4 + 6 * R)
    return edge, me, g, split_(ang, w, me, 1), smoothstep(-d, 0.055, 0.045)
b    = heap()
r, s = tile_random(b.id, seed=6730).value, tile_random(b.id, seed=3600).value
f    = fine_detail(id=b.id, size=0.02, specks=0.4, pits=0.3, seed=2862)
top  = b.d.smoothstep(0, 0.02)
fresh = mix(mix("#e0bb80", "#c08e52", b.ring), mix("#cf8f58", "#a5653a", b.ring), r)
grey = mix("#b3a48e", "#83735f", b.ring)
wood = mix(fresh, grey, (dry * 1.3 * s + 0.2 * f.tint).clamp()) * (0.55 + 0.75 * f.tone)
wood = mix(mix(wood, mix("#3b2c22", "#75604d", f.tone), b.skin), "#1f150e", b.crack)
material(relief=0.05, tile_size=1.4, base=surface(albedo=mix("#383029", wood, top), roughness=0.86, height=top * (0.45 + 0.4 * r + 0.05 * b.ring + 0.12 * f.height - 0.15 * b.crack)))
