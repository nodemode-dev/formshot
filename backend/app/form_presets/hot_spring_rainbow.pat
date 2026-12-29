# Rainbow hot spring, 60 m across: deep blue pool ringed by turquoise, yellow, orange and rust bacteria mats, runoff fingers over white sinter
heat = 0.55        # size of the hot blue water
@pixel(units=1, out="d ray")
def pool(x, y):
    dx, dy = x - 0.5, y - 0.52
    r = hypot(dx, dy * 1.12) + 0.05 * noise(x, y, 0.3, 0.3, 151) + 0.022 * fbm(x, y, 0.1, 0.1, 152, 5)
    a = atan2(dy, dx) / 6.2832
    c, s = cos(6.2832 * a), sin(6.2832 * a)
    ray = noise(c * 0.5 + 0.5, s * 0.5 + 0.5, 0.055, 0.055, 153) + 0.5 * noise(c * 0.5 + 0.5 + 0.1 * r, s * 0.5 + 0.5, 0.022, 0.022, 154)
    return r, ray
p    = pool()
size = 0.12 + 0.15 * heat
e    = p.d - size - 0.045 * p.ray.smoothstep(-0.2, 0.9) * (p.d - size).smoothstep(0, 0.1)
soft = fbm(freq=8, octaves=8, gain=0.68, seed=155)
z    = (e * 5 + 0.25 * (soft - 0.5) + 0.35).clamp()
mat_ = ramp(z, [(0, "#1f5f8c"), (0.2, "#2f8fae"), (0.33, "#6cc3b8"), (0.4, "#b8c95a"), (0.46, "#e2b52e"), (0.56, "#d4801f"), (0.68, "#a9501f"), (0.8, "#7d4630"), (0.92, "#a3907c"), (1, "#cfc6ba")])
d    = fine_detail(size=0.015, specks=0.35, pits=0.4, seed=156)
wat  = (0.02 - e).smoothstep(0, 0.02)
rip  = fbm(freq=40, octaves=3, gain=0.5, seed=157)
fan  = (e.smoothstep(0, 0.02)) * (0.06 - abs(fract(e * 26 + 0.8 * soft) - 0.5) * 0.12)
col  = mat_ * mix(0.55 + 0.9 * d.tone, 0.9 + 0.2 * rip, wat)
damp = z.smoothstep(0.95, 0.5)
material(relief=0.012, tile_size=60, base=surface(albedo=col, roughness=mix(0.9 - 0.5 * damp, 0.05, wat), height=0.4 + 0.5 * e.smoothstep(0, 0.35) + fan * 2 + 0.05 * d.height * (1 - wat) + 0.02 * rip * wat))
