# Spruce cone, 6 cm across: thin papery scales lapped like shingles, each with a gnawed wavy tip and fine lines, amber to chestnut
open_cone = 0.4    # how far the scales stand off
depth = 0.5        # how deep it is, from flat to strong
rain = 0.08        # wet after rain
@pixel(units=6, out="h id t dx")
def scale_rows(x, y):
    best, me = 0, 0
    q_t = 0
    q_dx = 0
    yy = y * 1.33333
    for k in range(4):
        j = floor(yy) + k - 2
        off = 0.5 * ((j + 32) % 2)
        for m in range(2):
            i = floor(x - off) + m
            a, b = (i + 24) % 6, (j + 32) % 8
            dx, dy = x - i - off, yy - j - 0.5
            r1, r2 = rnd(a, b, 5701), rnd(a, b, 5702)
            e, z = 0, 0
            t = dy + 0.95
            wd = 0.62 * min(1, 1.6 * t + 0.2) * sqrt(clamp((1.62 - t) / 0.8, 0, 1))
            far = 1.52 - 0.9 * dx * dx + 0.05 * sin(dx * 24 + 6 * r1) - 0.1 * smoothstep(abs(dx), 0.08, 0) + 0.03 * noise(x, y, 0.12, 0.12, 5703)
            e = min(wd - abs(dx), far - t)
            if t < 0:
                e = 0
            z = 0.15 + 0.38 * t + 0.35 * open_cone * smoothstep(t, 0.6, 1.5) + 0.22 * (1 - dx * dx * 3) + 0.05 * r2
            if e > 0 and z > best:
                best, me = z, 1 + a + 6 * b
                q_t = t / 1.45
                q_dx = dx
    return best, me, q_t, q_dx
s    = scale_rows()
r    = tile_random(s.id, seed=5705).value
fib  = aniso_noise(scale=(190, 12), octaves=4, gain=0.7, seed=5706)
d    = fine_detail(id=s.id, size=0.03, specks=0.3, pits=0.15, cracks=0.3, seed=5707)
col  = mix(ramp(0.5 * r + 0.5 * s.t, [(0, "#5a3320"), (0.45, "#94592f"), (0.8, "#bd8347"), (1, "#d9ac70")]), "#6b3d22", (0.5 - fib).clamp()) * (0.62 + 0.6 * d.tone)
col  = mix(col, "#e0c08e", s.t.smoothstep(0.9, 1.0) * 0.55)
material(relief=0.055 * (0.5 + depth), tile_size=0.06, base=surface(albedo=mix("#2a1810", col, s.h.smoothstep(0.05, 0.4)), roughness=0.52 + 0.15 * fib, height=s.h + 0.03 * fib), layers=[
    layer("rain", surface(albedo="#a9aaa6", roughness=0.1), mask=0.8 * rain, blend_albedo="multiply")])
