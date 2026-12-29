# Studded leather, 20 cm across: rows of steel pyramids alternating with small brass domes on scuffed black hide
scuffs = 0.4       # scuffs in the hide
@pixel(units=6, out="stud face kind ring")
def studs(x, y):
    a, b = x - floor(x) - 0.5, y - floor(y) - 0.5
    m = max(abs(a), abs(b))
    pyr = 0
    fc = 0
    if m < 0.27:
        pyr = min((0.27 - m) / 0.2, 1) * 0.9 + 0.12
        fc = 1
    c, d = x - round(x), y - round(y)
    r = hypot(c, d)
    dome = 0
    if r < 0.12:
        dome = 0.12 + 0.55 * sqrt(1 - (r / 0.12) ** 2)
        fc = 2
    return max(pyr, dome), fc, (fc > 1.5) * 1.0, max(smoothstep(m, 0.33, 0.27), smoothstep(r, 0.17, 0.12)) * (fc < 0.5)
s    = studs()
gr   = worley(scale=70, bend=0.6, seed=2821).border.smoothstep(0, 0.16)
soft = fbm(freq=4, octaves=7, gain=0.6, seed=2822)
fine = fbm(freq=110, octaves=4, gain=0.85, seed=2823)
scr  = scratches(count=160, length=(0.02, 0.12), width=0.0009, angle_spread=180, curve=0.3, seed=2825)
hide = mix("#232225", "#434045", 0.55 * gr + 0.4 * soft) * (0.86 + 0.24 * fine)
hide = mix(hide, "#7a6f68", (scr * scuffs + (soft - 0.62).smoothstep(0, 0.12) * gr * scuffs).clamp() * 0.7)
hide = hide * (1 - 0.45 * s.ring)
m    = s.face.clamp()
met  = mix("#c4c6c8", "#d9b25a", s.kind) * (0.9 + 0.12 * fine)
met  = mix(met, "#8f8c88", scr * 0.4)
material(relief=0.045, tile_size=0.2, base=surface(albedo=mix(hide, met, m), metallic=m, roughness=mix(0.46 + 0.12 * fine, 0.2 + 0.1 * soft + 0.2 * scr, m), height=max(s.stud, (0.12 * gr + 0.1 * soft - 0.1 * s.ring) * (1 - m))))
