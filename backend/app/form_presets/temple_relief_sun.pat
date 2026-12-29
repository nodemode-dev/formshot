# Temple sun relief, 1.6 m across: square stone panels with a rayed disc, stepped corners and a bead border, warm sandstone worn round
worn = 0.4         # how worn it is
@pixel(units=2, out="z")
def sun(x, y):
    px, py = x - floor(x) - 0.5, y - floor(y) - 0.5
    m = max(abs(px), abs(py))
    r, a = hypot(px, py), atan2(py, px) / 6.2832
    if m > 0.485:
        return 0
    if m > 0.455:
        return 0.85
    if m > 0.405:
        f = (abs(px) + abs(py) - m) * 20
        return 0.35 + 0.5 * sqrt(max(1 - (hypot(f - floor(f) - 0.5, (m - 0.43) * 20) / 0.46) ** 2, 0))
    st = floor((abs(px) + abs(py)) * 14)
    z = 0.2
    c = (0.405 - abs(px)) + (0.405 - abs(py))
    if c < 0.24:
        z = 0.3 + 0.14 * floor((0.24 - c) * 17)
    t = a * 16
    f = abs(t - floor(t) - 0.5) * 2
    lg = 0.33 + 0.05 * (floor(t) % 2)
    if r > 0.175 and r < lg:
        w = (lg - r) / (lg - 0.175)
        if f < 0.25 + 0.7 * w:
            z = max(z, 0.5 + 0.3 * (1 - f / (0.25 + 0.7 * w)))
    if r < 0.165:
        z = 0.72 + 0.24 * sqrt(max(1 - (r / 0.19) ** 2, 0))
        q = abs(r - 0.125)
        z -= 0.2 * smoothstep(q, 0.014, 0.006)
        s = a * 9 * 2
        if r > 0.045 and r < 0.11:
            z -= 0.16 * smoothstep(abs(s / 2 - floor(s / 2) - 0.5), 0.1, 0.03)
        if r < 0.04:
            z += 0.12
    return z
raw  = sun().z
d    = fine_detail(size=0.03, specks=0.5, pits=0.5, cracks=0.2, seed=1051)
soft = fbm(freq=5, octaves=7, gain=0.62, seed=1052)
z    = mix(raw, raw.blur(0.008), 0.35 + 0.6 * worn)
chip = scatter(count=30, size=0.04, scale=(0.2, 1), softness=1, rough=1, seed=1053).height * worn
cav  = 1 - cavity(z, radius=0.015, strength=5)
st   = palette(colors=[(0, "#c49a6a"), (0.5, "#d4ae7e"), (0.8, "#b0825a"), (1, "#dcc094")], size=0.25, seed=1054) * (0.55 + 0.85 * d.tone)
bed  = aniso_noise(scale=(5, 50), octaves=5, seed=1055)
material(relief=0.055, tile_size=1.6, base=surface(albedo=mix(mix(st, "#a0704c", bed.smoothstep(0.52, 0.7) * 0.4), "#5a4030", (cav * 1.4).clamp() * 0.65), roughness=0.88 + 0.06 * d.tone, height=z - 0.25 * chip + 0.05 * d.height + 0.05 * soft + 0.03 * bed))
