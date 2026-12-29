# River landscape glass, 1 m across: long wavy strips of opalescent glass as hills and water, green over blue over amber, thin copper foil seams
light = 0.5        # light through the glass
@pixel(units=10, out="e id lay")
def strips(x, y):
    lo, hi, me = -9, 9, 0
    for k in range(5):
        j = floor(y) + k - 2
        jj = j % 10
        c = 0.55 * sin(x * 0.6283 * (1 + floor(2.9 * rnd(jj, 1, 2091))) + 6.28 * rnd(jj, 2, 2091)) + 0.2 * sin(x * 0.6283 * 3 + 6.28 * rnd(jj, 3, 2091))
        d = y - j - c
        if d > 0:
            if d < hi:
                hi = d
            me = 1 + jj
            lo = 0
        else:
            lo = d
    e = 9
    for k in range(5):
        j = floor(y) + k - 2
        jj = j % 10
        c = 0.55 * sin(x * 0.6283 * (1 + floor(2.9 * rnd(jj, 1, 2091))) + 6.28 * rnd(jj, 2, 2091)) + 0.2 * sin(x * 0.6283 * 3 + 6.28 * rnd(jj, 3, 2091))
        e = min(e, abs(y - j - c) * 0.9)
    n = 2 + floor(3 * rnd(me, 5, 2092))
    u = (x + 0.3 * y) / 10 * n + rnd(me, 6, 2092)
    u = (x + 0.35 * sin(y * 1.8850)) / 10 * n + rnd(me, 6, 2092)
    p = floor(u)
    e = min(e, (0.5 - abs(u - p - 0.5)) * 10 / n)
    return e, me + 12 * (p % n), (me - 1) / 10
s    = strips()
r, q = tile_random(s.id, seed=2093).value, tile_random(s.id, seed=2094).value
st   = warp(aniso_noise(scale=(6, 40), octaves=4, gain=0.6, seed=2095), amount=0.1, freq=3, octaves=3, seed=2096)
hue  = ramp(s.lay, [(0, "#f0c46a"), (0.1, "#e89a4c"), (0.2, "#c86a4a"), (0.3, "#5a8a4c"), (0.4, "#2f6a48"), (0.5, "#86a858"), (0.6, "#3a7aa8"), (0.7, "#22508a"), (0.8, "#78b4cc"), (0.9, "#e4e0c8")], interpolation="constant")
gl   = mix(hue * (0.72 + 0.4 * r), "#efe9dc", (st - 0.5).smoothstep(0, 0.25) * 0.5)
lead = (0.07 - s.e).smoothstep(0, 0.02)
bead = (0.07 - s.e).smoothstep(0, 0.07).pow(0.5)
fine = fbm(freq=70, octaves=4, gain=0.8, seed=2097)
g    = lead.threshold(0.5)
material(relief=0.01, tile_size=1.0, base=surface(albedo=mix(gl, mix("#a8694c", "#d09a78", fine), g), roughness=mix(0.08 + 0.12 * st, 0.36 + 0.2 * fine, g), height=mix(0.35 + 0.2 * st + 0.1 * q, 0.5 + 0.4 * bead, lead), metallic=g, emissive=gl * (1 - lead) * light * 0.7))
