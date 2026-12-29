# Iron meteorite, etched slice, 12 cm across: long nickel-iron crystals crossing in triangles, bright rims, fine dark fields between them
etch_ = 0.5        # depth of the etching
@pixel(units=8, out="tone id rim fill")
def form(x, y):
    best, me, rm, tn = -1, 0, 0, 0
    wx, wy = x + 0.04 * noise(x, y, 1.6, 1.6, 43), y + 0.04 * noise(x, y, 1.6, 1.6, 50)
    dirs = [(1, 0, 2.0), (0.5, 1, 1.0), (0.5, -1, 1.0)]
    for k, (ax, ay, st) in enumerate(dirs):
        for lay in range(3):
            f = 1.5 + 0.5 * lay
            c = (wx * ax + wy * ay) * f
            l = (wy if k == 0 else wx) * 0.5
            i = floor(c)
            per = round(8 * f * (1 if k == 0 else 0.5))
            q = i % per
            s = l + 4 * rnd(q, k, 57 + lay)
            n = floor(s)
            u = s - n
            z = rnd(q * 13 + n % 4, k + 3 * lay, 64)
            wd = 0.16 + 0.24 * rnd(q * 13 + n % 4, k + 3 * lay, 71)
            e = min(wd - abs(c - i - 0.5), min(u, 0.92 - u) * 3)
            if e > 0 and z > 0.42 and z > best:
                best, me, rm, tn = z, 1 + k + 3 * lay + 9 * (q * 4 + n % 4), smoothstep(e, 0.05, 0.02), rnd(q * 13 + n % 4, k + 5, 78)
    return tn, me, rm, 1 if best > 0 else 0
m    = form()
fine = fbm(freq=100, octaves=4, gain=0.85, seed=85)
neum = scratches(count=700, length=(0.01, 0.05), width=0.0008, angle=27, angle_spread=130, seed=92)
rust = 0.2         # rust creeping in at the rims
soft = fbm(freq=6, octaves=8, gain=0.68, seed=99)
red  = (soft + 0.2 * m.rim - 0.86 + 0.4 * rust).smoothstep(0, 0.12)
crys = mix(mix("#8e9195", "#dfe1e2", 0.15 + 0.8 * m.tone), "#e6dfca", m.rim * 0.8)
material(relief=0.0025, tile_size=0.12, base=surface(albedo=mix(mix(mix("#77797c", "#97999b", fine), crys * (0.93 + 0.1 * fine), m.fill), "#9b6b48", red * 0.7), metallic=1, roughness=mix(0.44 + 0.1 * fine, 0.16 + 0.22 * m.tone + 0.06 * neum, m.fill) + 0.2 * red, height=0.4 + etch_ * (0.25 * m.fill + 0.2 * m.rim + 0.1 * m.tone) - 0.06 * neum + 0.03 * fine))
