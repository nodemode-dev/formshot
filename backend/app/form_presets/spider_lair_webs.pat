# Spider lair, 1.2 m across: round webs of silver thread hung in rows over dark cave rock, dew beads on the threads, wrapped cocoons
dew  = 0.5         # beads of dew
@pixel(units=2, out="thr bead coc")
def webs(x, y):
    t_, b_, c_ = 0, 0, 0
    for w in range(2):
        xx, yy = x + 0.5 * w, y + 0.5 * w
        i, j = floor(xx), floor(yy)
        k = i % 2 + 2 * (j % 2) + 20 * w
        px, py = xx - i - 0.5 - 0.12 * (rnd(k, 1, 1031) - 0.5), yy - j - 0.5 - 0.12 * (rnd(k, 2, 1031) - 0.5)
        r, a = hypot(px, py), atan2(py, px)
        n = 9 + floor(5 * rnd(k, 3, 1031))
        s = a / 6.2832 * n + 0.18 * noise(x, y, 0.6, 0.6, 1032)
        f = s - floor(s) - 0.5
        rad = abs(abs(f) - 0.5) * 6.2832 / n * r
        lim = 0.47 + 0.1 * (rnd(floor(s) % n, k, 1033) - 0.5) - 0.0
        sag = r * (1 + 0.16 * (1 - 4 * f * f) * -1) * 17 + 0.5 * rnd(k, 4, 1031)
        q = abs(sag - floor(sag) - 0.5)
        hole = rnd(floor(sag), floor(s) % n + 20 * k, 1034) > 0.12
        th = max(smoothstep(rad, 0.0055, 0.002) * (r < 0.62), smoothstep(q / 17, 0.0045, 0.0015) * (r < lim) * (r > 0.05) * hole)
        z = s * 9
        bd = smoothstep(hypot((z - floor(z) - 0.5) * 6.2832 * r / n / 9, q / 17), 0.011, 0.006) * (r < lim) * (r > 0.12) * hole * (rnd(floor(z) % 200, floor(sag) + 40 * k, 1035) < dew)
        t_, b_ = max(t_, th), max(b_, bd)
        if rnd(k, 5, 1031) > 0.55:
            u, v = px - 0.2, py + 0.12
            e = 1 - (u / 0.055) ** 2 - (v / 0.1) ** 2
            c_ = max(c_, sqrt(max(e, 0)))
    return t_, b_, c_
s    = webs()
rk   = broken_plates(size=0.28, stretch=1.5, amount=0.7, seed=1036)
d    = fine_detail(size=0.03, specks=0.4, pits=0.4, cracks=0.4, seed=1037)
st   = mix("#2f2f38", "#565460", (0.5 * rk.height + 0.5 * d.tone).clamp())
wrap_ = warp(waves(shape="triangle", freq=(20, 46)), amount=0.02, freq=8, seed=1039)
cm   = s.coc.smoothstep(0.02, 0.1)
wh   = max(s.thr * 0.85, s.bead)
material(relief=0.03, tile_size=1.2, base=surface(albedo=mix(mix(st, mix("#a8a498", "#dcd8cc", wrap_), cm), "#dfe4e8", wh), roughness=mix(mix(0.82, 0.6, cm), 0.2, wh), height=mix(0.5 * rk.height, 0.6 + 0.4 * s.coc + 0.03 * wrap_, cm) + 0.06 * s.thr + 0.12 * s.bead + 0.04 * d.height))
