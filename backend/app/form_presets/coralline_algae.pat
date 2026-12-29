# Coralline algae, 15 cm across: stony pink crusts and jointed fans, plum to rose with chalk-white growing edges, knobbly as coral
bleach = 0.35      # white edges and tips
depth = 0.5        # how deep it is, from flat to strong
@pixel(units=5, out="h id vein gap")
def foliage(x, y):
    best, me, ve = 0, 0, 0
    q_gap = 0
    for lay in range(4):
        s = 4531 + 20 * lay
        px, py = x + 0.37 * lay, y + 0.61 * lay
        for m in range(3):
            for n in range(3):
                i, j = floor(px) + m - 1, floor(py) + n - 1
                a, b = (i + 20) % 5, (j + 20) % 5
                if rnd(a, b, s) < 1:
                    dx, dy = px - i - 0.5 - 0.7 * (rnd(a, b, s + 1) - 0.5), py - j - 0.5 - 0.7 * (rnd(a, b, s + 2) - 0.5)
                    t, c = 6.2832 * rnd(a, b, s + 3), 0.72 + 0.36 * rnd(a, b, s + 5)
                    u, v = (dx * cos(t) + dy * sin(t)) / c, (dy * cos(t) - dx * sin(t)) / c
                    if u * u + v * v < 1.1:
                        w, e, zz = 0, 0, 0
                        q = (u + 1) / 2
                        av = abs(v)
                        fz = 0.55 * q
                        k = av / max(fz, 0.04) * 3
                        j = clamp(round(k), 0, 3)
                        c = (k - j) * max(fz, 0.04) / 3
                        seg = q * 9 - 0.8 * av
                        sg = abs(seg - round(seg))
                        wd = 0.075 * smoothstep(q, 0.0, 0.25) * (0.62 + 0.55 * smoothstep(sg, 0.03, 0.25))
                        far = 0.97 - 0.1 * j * j * 0.35
                        e = min(wd - abs(c), (far - q) * 0.8)
                        w = smoothstep(q, far - 0.13, far - 0.03)
                        zz = 0.13 * sqrt(clamp(e / 0.07, 0, 1)) - 0.12 * av + 0.1 * q
                        if e > 0:
                            z = 0.1 + 0.17 * lay + 0.7 * 0.17 * rnd(a, b, s + 9) + zz
                            if z > best:
                                best, me, ve = z, 1 + a + 5 * b + 25 * lay, w
                                q_gap = smoothstep(sg, 0.12, 0.02)
    return best, me, ve, q_gap
cru  = colonies(size=0.14, levels=3, amount=1, lobes=0.8, edge=0.2, texture="smooth", rim_width=0.007, seed=4545)
kn   = worley(scale=40, bend=0.3, seed=4546).f1.clamp()
cc   = mix(mix("#8f4a66", "#c9869a", tile_random(cru.id, seed=4547).value), "#efe0e0", cru.rim * cru.mask * 0.8)
f    = foliage()
r    = tile_random(f.id, seed=4551).value
d    = fine_detail(id=f.id, size=0.03, specks=0.3, pits=0.15, seed=4553)
g    = fbm(freq=12, octaves=6, gain=0.65, seed=4554)
on   = f.h.smoothstep(0.02, 0.09)
col  = mix(mix(ramp(r, [(0, "#8a3f60"), (0.5, "#b8607f"), (1, "#d995a5")]), "#6b3048", f.gap * 0.6), "#d8b8bc", d.tint * 0.2)
col  = mix(col, "#f0e6e4", f.vein * bleach + 0.3) * (0.45 + 0.6 * f.h.smoothstep(0.1, 0.8)) * (0.72 + 0.5 * d.tone)
base = surface(albedo=mix(cc * (0.45 + 0.4 * (1 - kn) + 0.4 * d.tone), col, on), roughness=mix(0.92, 0.72, on), height=mix(0.12 * (1 - kn) + 0.12 * cru.height + 0.04 * d.height + 0.01 * g, f.h + 0.02 * d.height, on))
material(relief=0.055 * (0.5 + depth), tile_size=0.15, base=base)
