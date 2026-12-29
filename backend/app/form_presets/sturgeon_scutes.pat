# Sturgeon scutes, 40 cm across: lines of sharp bony shields down smooth grey skin roughened with tiny stars
wet = 0.5          # wet shine
@pixel(units=3, out="height id keel e")
def shields(x, y):
    best, me, kl, ed = 0, 0, 0, -1
    i = floor(x)
    n = 8
    for k in range(2):
        v = y / 3 * n + 0.37 * (i % 3)
        j = floor(v) - k
        t = (v - j) / 1.35
        q = j % n
        dx = x - i - 0.5
        if t < 1:
            w = (0.2 + 0.03 * rnd(i % 3, q, 1561)) * sin(3.14159 * t) ** 0.7
            e = w - abs(dx) + 0.012 * noise(x, y, 0.08, 0.08, 1562)
            if e > 0:
                c = smoothstep(abs(dx), 0.05, 0.0) * smoothstep(t, 0.0, 0.7)
                z = 0.2 + 0.3 * t + 0.2 * smoothstep(e, 0, 0.1) + 0.35 * c
                if z > best:
                    best, me, kl, ed = z, 1 + i % 3 + 3 * q, c, e
    return best, me, kl, ed

s    = shields()
star = scatter(count=900, evenness=0.4, size=0.0055, scale=(0.4, 1), shape="star", profile="cone", softness=1, seed=1571).height
soft = fbm(freq=4, octaves=6, gain=0.6, seed=1572)
d    = fine_detail(id=s.id, size=0.02, specks=0.3, pits=0.5, seed=1573)
ray  = aniso_noise(scale=(150, 30), octaves=3, gain=0.7, seed=1574)
on   = s.height.smoothstep(0, 0.15)
skin = mix("#4a5054", "#87908f", 0.7 * soft + 0.4 * star)
bone = mix("#a39a82", "#e0d9c2", 0.4 * ray + 0.4 * s.keel) * (0.55 + 0.9 * d.tone)
material(relief=0.045, tile_size=0.4, base=surface(albedo=mix(skin, bone, on), roughness=(0.62 - 0.35 * wet * (1 - on) + 0.12 * d.tint).clamp(0.1, 1), height=0.1 * soft + 0.1 * star * (1 - on) + s.height + 0.05 * ray * on))
