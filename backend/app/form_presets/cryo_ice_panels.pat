# Cryo panels, 1.5 m across: white insulated panels rimed with frost at the seams, small icicle fringes, clear round windows with blue light
frost = 0.5        # how much frost
@pixel(units=6, out="z win seam ice")
def cryo(x, y):
    i, j = floor(x / 2), floor(y / 3)
    px, py = x - 2 * i - 1, y - 3 * j - 1.5
    q = box(px, py, 0.96, 1.46, 0.18)
    z = 0.6 * smoothstep(q, 0.0, -0.09)
    a = box(px, py - 0.95, 0.62, 0.24, 0.1)
    z -= 0.12 * smoothstep(a, 0.03, -0.03)
    r = hypot(px, py + 0.42)
    k = (i + j) % 2
    w = 0
    if k == 0:
        w = smoothstep(r, 0.5, 0.47)
        z += 0.16 * smoothstep(abs(r - 0.56), 0.075, 0.045) - 0.2 * w
        t = atan2(py + 0.42, px) / 6.2832 * 8
        z += 0.06 * smoothstep(hypot((t - round(t)) * 0.7854 * r, r - 0.56), 0.035, 0.02)
    else:
        f = py * 4
        z += 0.12 * smoothstep(abs(f - floor(f) - 0.5), 0.3, 0.2) * smoothstep(box(px, py + 0.45, 0.6, 0.62, 0.05), 0, -0.03)
    c = floor(x * 4)
    f = x * 4 - c - 0.5
    ln = 0.15 + 0.75 * rnd(c % 24, j % 2, 1461)
    d = (py + 1.42) / ln
    ic = 0
    if d > 0 and d < 1:
        ww = 0.42 * (1 - d)
        ic = sqrt(max(1 - (f / max(ww, 0.02)) ** 2, 0)) * (abs(f) < ww) * (1 - 0.4 * d)
    return z, w, smoothstep(q, -0.42, 0.02), ic
s    = cryo()
soft = fbm(freq=5, octaves=6, gain=0.62, seed=1462)
fine = fbm(freq=60, octaves=4, gain=0.85, seed=1463)
fer  = warp(fbm(freq=16, octaves=5, gain=0.7, mode="ridged", seed=1464), amount=0.03, freq=9, octaves=3, seed=1465)
fz   = (s.seam + 0.7 * (soft - 0.5) + 0.35 * (fer - 0.5) - 1.0 + 0.75 * frost).smoothstep(0, 0.35)
im   = s.ice.smoothstep(0.02, 0.12)
pan  = mix("#aab8c0", "#ccd6d8", soft) * (0.95 + 0.08 * fine)
col  = mix(pan, mix("#3f8fc8", "#8fd0f0", fer), s.win)
col  = mix(col, mix("#dfe9ec", "#f0f0ec", fine), fz * 0.92)
material(relief=0.035, tile_size=1.5, base=surface(albedo=mix(col, mix("#a4d0e6", "#e4f2f4", s.ice), im), roughness=mix(mix(mix(0.3, 0.05, s.win), 0.85, fz), 0.06, im), height=s.z + 0.12 * fz * (0.5 + 0.6 * fer) + 0.22 * s.ice, emissive="#3fb0ff" * (s.win * (1 - 0.8 * fz) * (1 - im) * (0.5 + 0.7 * fer) + 0.12 * im) * 1.6))
