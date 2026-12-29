# Snake plant, 40 cm across: stiff upright sword leaves crossed by wavering grey-green bands, every one edged in butter yellow
yellow = 0.5       # width of the yellow edge
depth = 0.5        # how deep it is, from flat to strong
rain = 0.08        # wet after rain
@pixel(units=6, out="h id c band")
def swords(x, y):
    best, me, cc, ba = 0, 0, 0, 0
    for lay in range(4):
        px = x + 0.37 * lay + 0.35 * noise(x, y, 6, 6, 2971 + lay)
        q = px / 1.2
        i = floor(q)
        a = (i + 10) % 5
        s = 2980 + 7 * lay
        c0 = (q - i - 0.5 - 0.3 * (rnd(a, 0, s) - 0.5)) * 1.2
        t = (y / 6 + rnd(a, 1, s))
        t = t - floor(t)
        w = (0.42 + 0.1 * rnd(a, 2, s)) * min(1, 3.2 * t) ** 0.6
        c = c0 / max(w, 0.02)
        if abs(c) < 1:
            z = 0.14 + 0.18 * lay + 0.14 * rnd(a, 3, s) + 0.16 * c * c + 0.06 * (1 - t) - 0.06 * smoothstep(abs(c), 0.9, 1)
            if z > best:
                best, me, cc = z, 1 + a + 5 * lay, abs(c)
                k = noise(x * 1.0, y, 1.6, 0.34, s + 5) + 0.35 * noise(x, y, 0.4, 0.13, s + 6)
                ba = smoothstep(k, -0.05, 0.18)
    return best, me, cc, ba
f    = swords()
r    = tile_random(f.id, seed=3001).value
fib  = aniso_noise(scale=(160, 5), octaves=4, gain=0.7, seed=3002)
d    = fine_detail(id=f.id, size=0.03, specks=0.3, pits=0.12, seed=3003)
col  = mix(mix("#1f3f2a", "#305638", r), mix("#7f9a80", "#a5b89c", d.tint), f.band * 0.85) * (0.78 + 0.2 * fib + 0.25 * d.tone)
rim  = f.c.smoothstep(0.98 - 0.35 * yellow, 1.0 - 0.33 * yellow)
col  = mix(col, mix("#c9b54a", "#e4d583", fib), rim)
on   = f.h.smoothstep(0.03, 0.12)
material(relief=0.075 * (0.5 + depth), tile_size=0.4, base=surface(albedo=mix("#1f1d15", col * (0.55 + 0.5 * f.h.smoothstep(0.1, 0.9)), on), roughness=0.32 + 0.14 * d.tone, height=f.h + 0.012 * fib), layers=[
    layer("rain", surface(albedo="#a9aaa6", roughness=0.1), mask=0.8 * rain, blend_albedo="multiply")])
