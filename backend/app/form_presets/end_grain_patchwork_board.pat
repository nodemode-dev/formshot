# Patchwork end-grain board, 40 cm across: columns of different widths cut from maple, cherry and walnut ends, no block like its neighbour, oiled for the kitchen
cuts  = 0.35  # knife marks
oil   = 0.5  # how wet the oil still looks
@helper
def endgrain(p, q, me, dens):
    """growth rings of a sawn end: p, q from the pith; ring 0..1, distance, direction"""
    r = hypot(p, q * (0.88 + 0.24 * rnd(me, 1, 71)))
    r += 0.05 * noise(p + 3.7 * me, q, 0.9, 0.9, 72) + 0.012 * noise(p + 1.9 * me, q, 0.2, 0.2, 73)
    s = r * dens + 0.6 * noise(r * 5 + me, 0.5, 1, 9, 74)
    f = s - floor(s)
    return smoothstep(f, 0.15, 0.85) * (1 - smoothstep(f, 0.9, 1)), r, atan2(q, p) / 6.28319 + 0.5


cols = [(0, 1.3, 5), (1.3, 1.85, 8), (1.85, 3, 4), (3, 3.4, 11), (3.4, 4.7, 6), (4.7, 5.5, 5), (5.5, 5.9, 9), (5.9, 7.2, 7), (7.2, 8, 6)]
@pixel(units=8, out="height id ring dark ray")
def ends(x, y):
    c, x0, x1, n = 0, 0, 1, 4
    for m, (p, q, k) in enumerate(cols):
        if x >= p and x < q:
            c, x0, x1, n = m, p, q, k
    z = y * n / 8 + 7 * rnd(c, 1, 77)
    j = floor(z)
    H = 8 / n
    f = z - j
    u, v = (x - x0) - (x1 - x0) / 2, (f - 0.5) * H
    me = c * 12 + j % n
    a = floor(rnd(me, 2, 77) * 4) * 1.5708 + 0.5 * (rnd(me, 3, 77) - 0.5)
    k = 0.6 + 2 * rnd(me, 4, 77)
    g, r, w = endgrain(u - k * cos(a), v - k * sin(a), me, 5 + 6 * rnd(me, 5, 77))
    return smoothstep(min((x1 - x0) / 2 - abs(u), H / 2 - abs(v)), 0.002, 0.014), 1 + me, g, floor(rnd(me, 6, 77) * 3), 0.5 + 0.5 * fbm(w * 40, r, 0.12, 4, 78 + me % 5, 3)
b    = ends()
r    = tile_random(b.id, seed=7284).value
pore = scatter(count=9000, size=0.0016, scale=(0.5, 1), evenness=0.3, seed=4022).height
knife = scratches(count=int(600 * cuts + 1), length=(0.05, 0.3), width=0.001, angle_spread=60, curve=0.05, breakup=0.2, seed=6464)
pale = mix("#dcc092", "#bd9663", b.ring) * (0.86 + 0.2 * r + 0.1 * b.ray)
dark = mix("#74513a", "#3f291d", b.ring) * (0.82 + 0.3 * r + 0.15 * b.ray)
red  = mix("#b87348", "#7f4427", b.ring) * (0.84 + 0.25 * r + 0.12 * b.ray)
wood = mix(mix(mix(pale, dark, b.dark.threshold(0.5)), red, b.dark.threshold(1.5)), "#2b1a10", pore * (0.25 + 0.3 * b.dark.threshold(0.5))) * (1.1 - 0.25 * oil)
material(relief=0.0012, tile_size=0.4, base=surface(albedo=mix("#2f1e12", wood + 0.05 * knife, b.height), roughness=0.66 - 0.34 * oil + 0.12 * knife, height=0.75 * b.height + 0.06 * b.ring - 0.12 * knife - 0.05 * pore))
