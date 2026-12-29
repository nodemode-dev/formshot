# Laced leather, 25 cm across: black panels drawn together by crossed red cord through brass eyelets, soft lining showing
cord = 0.6         # thickness of the cord
@pixel(units=1, out="panel ring hole lace over edge")
def lacing(x, y):
    a = abs(x - 0.5)
    v = y * 6
    j = floor(v)
    f = v - j
    r = hypot(a - 0.17, (f - 0.5) / 6)
    ring = smoothstep(abs(r - 0.021), 0.0075, 0.004)
    w = 0.008 + 0.008 * cord
    best, ov = 0, 0
    for k in range(2):
        for s in range(3):
            y0 = (j + s - 1 + 0.5) / 6
            d, t = 0, 0
            if k == 0:
                d, t = line(x, y, 0.33, y0, 0.67, y0 + 1 / 6)
            else:
                d, t = line(x, y, 0.67, y0, 0.33, y0 + 1 / 6)
            z = sqrt(max(1 - (d / w) ** 2, 0)) * (0.75 + 0.25 * cos(6.2832 * (t - 0.5 * k)))
            if d < w and z > best:
                best, ov = z, 0.5 + 0.5 * sin(t * 90 + d * 260)
    return smoothstep(a, 0.095, 0.112), ring, smoothstep(r, 0.016, 0.012), best, ov, smoothstep(abs(a - 0.127), 0.0028, 0.001) 
s    = lacing()
gr   = worley(scale=90, bend=0.6, seed=2801).border.smoothstep(0, 0.16)
soft = fbm(freq=4, octaves=7, gain=0.6, seed=2802)
fine = fbm(freq=110, octaves=4, gain=0.85, seed=2803)
rib  = aniso_noise(scale=(90, 3), octaves=2, seed=2805)
hide = mix("#242326", "#454247", 0.5 * gr + 0.4 * soft) * (0.86 + 0.24 * fine)
lin  = mix("#5a1a22", "#8a2f38", 0.6 * soft + 0.4 * fine)
col  = mix(lin * (0.7 + 0.3 * rib), hide, s.panel)
col  = mix(col, "#6b6468", s.edge * 0.6 * s.panel)
col  = mix(col, "#1f1c1e", s.hole)
brass = s.ring * (1 - s.lace.smoothstep(0, 0.1))
m    = brass.smoothstep(0.4, 0.6)
col  = mix(col, "#d9b25a", m)
red  = mix("#a81f2a", "#dc4a4a", s.over) * (0.8 + 0.25 * fine)
on   = s.lace.smoothstep(0.02, 0.2)
material(relief=0.05, tile_size=0.25, base=surface(albedo=mix(col, red, on), metallic=m * (1 - on), roughness=mix(0.42 + 0.1 * fine, 0.26, m) + 0.3 * on * (1 - m), height=max(0.42 * s.panel + 0.05 * gr + 0.03 * s.panel * soft - 0.2 * s.hole + 0.12 * s.ring - 0.04 * s.edge, on * (0.5 + 0.4 * s.lace))))
