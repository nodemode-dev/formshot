# String of pearls, 15 cm across: round pea-green beads threaded on thin trailing stems, each with a clear window line and a tiny tip
dry = 0.12         # shrivelled beads
depth = 0.5        # how deep it is, from flat to strong
rain = 0.08        # wet after rain
@pixel(units=9, out="h id win stem")
def pearls(x, y):
    best, me, wi, st = 0, 0, 0, 0
    for lay in range(4):
        px = x + 0.55 * noise(x, y, 4.5, 4.5, 3361 + lay) + 0.25 * lay
        q = px
        i = floor(q)
        a = (i + 18) % 9
        c = q - i - 0.5
        if abs(c) < 0.06:
            z = 0.1 + 0.17 * lay + 0.05
            if z > best:
                best, me, wi, st = z, 0, 0, 1
        t = y * 1.3333 + 12 * rnd(a, lay, 3371)
        for n in range(2):
            j = floor(t) + n
            b = (j + 24) % 12
            side = 1 if (j % 2) < 1 else -1
            cx = 0.2 * side + 0.16 * (rnd(a, b, 3372 + lay) - 0.5)
            cy = (t - j - 0.5 + 0.0) * 0.75
            rad = 0.3 + 0.11 * rnd(a, b, 3376 + lay)
            dx, dy = c - cx, cy
            r = hypot(dx, dy) / rad
            if r < 1:
                z = 0.14 + 0.17 * lay + 0.42 * sqrt(1 - r * r)
                if z > best:
                    an = 6.2832 * rnd(a, b, 3380 + lay)
                    best, me, st = z, 1 + a + 9 * b + 108 * lay, 0
                    wi = smoothstep(abs(dx * cos(an) + dy * sin(an)) / rad, 0.13, 0.05) + 2 * smoothstep(hypot(dx / rad - 0.75 * sin(an), dy / rad + 0.75 * cos(an)), 0.13, 0.06)
    return best, me, wi, st
f    = pearls()
r, s = tile_random(f.id, seed=3385).value, tile_random(f.id, seed=3386).value
d    = fine_detail(id=f.id, size=0.03, specks=0.3, pits=0.1, seed=3387)
wr   = worley(scale=60, bend=0.6, seed=3388).border.smoothstep(0, 0.3)
old  = (dry - s).smoothstep(0, 0.01)
col  = mix(mix(ramp(r, [(0, "#4f8a3a"), (0.6, "#74a94e"), (1, "#9cc36c")]), "#9a7a4a", old * 0.8), "#c9dfa0", f.win.clamp() * 0.5) * (0.78 + 0.35 * d.tone)
col  = mix(mix(col, "#7a5a3a", (f.win - 1).clamp()), "#8a7a4f", f.stem) * (0.35 + 0.7 * f.h.smoothstep(0.1, 1))
on   = f.h.smoothstep(0.03, 0.1)
material(relief=0.12 * (0.5 + depth), tile_size=0.15, base=surface(albedo=mix("#1f1b14", col, on), roughness=0.28 + 0.14 * d.tone + 0.3 * old, height=f.h - 0.05 * old * (1 - wr)), layers=[
    layer("rain", surface(albedo="#a9aaa6", roughness=0.1), mask=0.8 * rain, blend_albedo="multiply")])
