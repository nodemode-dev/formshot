# Biomechanical ribs, 1.4 m across: ribbed tubes, vertebrae and tendons fused with machine conduit, bone grey into gunmetal, slick and shadowed
slick = 0.6        # wetness
@pixel(units=6, out="height id ring_")
def ribs(x, y):
    sw = 0.22 * sin(y * 1.0472) + 0.08 * sin(y * 3.1416 + 1)
    p = (x + sw) / 3
    f = (p - floor(p)) * 3 - 1.5
    c = abs(f)
    best, me, rg = 0.12, 1, 0
    if c < 0.36:
        t = y * 2
        q = t - floor(t) - 0.5
        a = c / 0.36
        hh = 0.62 + 0.3 * sqrt(max(1 - a * a, 0)) * (1 - 1.7 * q * q) + 0.14 * smoothstep(c, 0.1, 0.03) * (1 - 3 * q * q)
        best, me, rg = hh, 2, smoothstep(abs(q), 0.4, 0.48)
    t = y * 1.5 + c * c * 0.9 + 0.25 * noise(x, y, 1.5, 1.5, 1331)
    q = t - floor(t) - 0.5
    w = 0.34 * (1 - 0.3 * c)
    if abs(q) < w and c > 0.3 and c < 1.2:
        hh = 0.3 + 0.42 * sqrt(1 - (q / w) ** 2) * (1.15 - 0.62 * c)
        if hh > best:
            best, me, rg = hh, 3 + floor(t) % 9, 0
    for k in range(2):
        d = (c - 1.22 - 0.16 * k - 0.03 * sin(y * 2.0944 + 3 * k)) / 0.1
        if abs(d) < 1:
            z = y * (9 - 3 * k)
            hh = 0.42 + 0.1 * k + 0.13 * sqrt(1 - d * d) + 0.045 * abs(sin(z * 3.14159))
            if hh > best:
                best, me, rg = hh, 20 + k, 0.4
    return best, me, rg
s    = ribs()
d    = fine_detail(size=0.02, specks=0.25, pits=0.35, cracks=0.2, seed=1332)
soft = fbm(freq=5, octaves=6, gain=0.6, seed=1333)
vein = warp(fbm(freq=9, octaves=4, gain=0.55, mode="ridged", seed=1334), amount=0.05, freq=4, seed=1335).smoothstep(0.65, 0.95)
occ  = s.height.smoothstep(0.12, 0.6)
bone = mix("#5a5a58", "#a39e90", (0.5 * soft + 0.5 * occ + 0.2 * (d.tone - 0.5)).clamp())
metl = mix("#4c545c", "#7f8a92", soft)
mk   = (s.id == 20) + (s.id == 21)
material(relief=0.09, tile_size=1.4, base=surface(albedo=mix("#25282a", mix(mix(bone, metl, mk), "#5a4a44", vein * 0.4), occ * 0.9 + 0.1) * (0.85 + 0.3 * d.tone), roughness=0.48 - 0.32 * slick + 0.2 * d.tone, height=s.height + 0.03 * vein * (1 - mk) + 0.012 * d.height))
