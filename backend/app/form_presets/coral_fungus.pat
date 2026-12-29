# Coral fungus, 15 cm across: crowded upright fingers forking to blunt twin tips, salmon at the ends and cream below, like a reef on the forest floor

pink = 0.5         # from ochre to salmon pink
depth = 0.5        # how deep it is, from flat to strong
rain = 0.08        # wet after rain
@pixel(units=10, out="h id c")
def fingers(x, y):
    best, me, cc = 0, 0, 0
    for lay in range(3):
        for m in range(3):
            for n in range(3):
                px, py = x + 0.33 * lay, y + 0.57 * lay
                i, j = floor(px) + m - 1, floor(py) + n - 1
                a, b = (i + 10) % 10, (j + 10) % 10
                s = 4331 + 9 * lay
                ox, oy = px - i - 0.15 - 0.7 * rnd(a, b, s), py - j - 0.15 - 0.7 * rnd(a, b, s + 1)
                t = 6.2832 * rnd(a, b, s + 2)
                g = 0.1 + 0.13 * rnd(a, b, s + 3)
                w = 0.15 + 0.1 * rnd(a, b, s + 4)
                for k in range(3):
                    t2 = t + 2.0944 * k
                    r = hypot(ox - g * cos(t2), oy - g * sin(t2)) / w
                    if r < 1:
                        z = 0.12 + 0.2 * lay + 0.22 * rnd(a, b, s + 5) + 0.12 * rnd(a + 10 * k, b, s + 6) + 0.24 * sqrt(1 - r * r)
                        if z > best:
                            best, me, cc = z, 1 + a + 10 * b + 100 * lay, 1 - r
    return best, me, cc
f    = fingers()
r    = tile_random(f.id, seed=4361).value
fib  = fbm(freq=45, octaves=4, gain=0.7, seed=4362)
soft = fbm(freq=3, octaves=4, seed=4363)
d    = fine_detail(id=f.id, size=0.03, specks=0.3, pits=0.15, seed=4364)
tip  = mix(mix("#d9a24a", "#e8c27a", r), mix("#d97a66", "#eba893", r), (pink + 0.8 * (soft - 0.5)).clamp())
col  = mix("#a8794a", mix("#e2cfa6", tip, f.h.smoothstep(0.35, 0.75)), f.h.smoothstep(0.1, 0.4)) * (0.4 + 0.65 * f.h.smoothstep(0.05, 0.8)) * (0.78 + 0.35 * d.tone)
material(relief=0.13 * (0.5 + depth), tile_size=0.15, base=surface(albedo=mix("#2f2218", col, f.h.smoothstep(0.03, 0.12)), roughness=0.55, height=f.h + 0.025 * fib), layers=[
    layer("rain", surface(albedo="#a9aaa6", roughness=0.1), mask=0.8 * rain, blend_albedo="multiply")])
