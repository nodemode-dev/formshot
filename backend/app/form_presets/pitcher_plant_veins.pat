# Pitcher plant, 15 cm across: upright trumpets of lime and cream, lined with a branching net of blood-red veins, a flared lip on each

veins = 0.6        # how red the veins are
depth = 0.5        # how deep it is, from flat to strong
rain = 0.08        # wet after rain
@pixel(units=5, out="h id lip c along")
def pitchers(x, y):
    best, me, li, cc, al = 0, 0, 0, 0, 0
    for lay in range(3):
        px, py = x + 0.5 * (lay % 2) + 0.2 * lay, y + 0.83 * lay
        for m in range(3):
            i = floor(px) + m - 1
            a = (i + 10) % 5
            q = (py + 5 * rnd(a, lay, 2951)) / 2.5
            for n in range(2):
                j = floor(q) + n
                b = (j + 4) % 2
                t = (q - j) + 0.0
                up = 1 - (j - q + 1)
                s = j - q + 0.0
                s = 1 - (j - q)
                dx = px - i - 0.5 - 0.25 * (rnd(a, b, 2952 + lay) - 0.5) + 0.12 * sin(3 * s + 6 * rnd(a, b, 2953))
                s2 = s if n == 0 else s
                if s2 > 0.0 and s2 < 1.0:
                    w = 0.2 + 0.32 * (1 - s2) ** 0.8
                    r = abs(dx) / w
                    if r < 1:
                        z = 0.15 + 0.22 * lay + 0.35 * sqrt(1 - r * r) * (0.6 + 0.4 * (1 - s2))
                        lp = smoothstep(s2, 0.09, 0.03)
                        mouth = smoothstep(hypot(dx / w, (s2 - 0.07) * 7), 0.95, 0.75)
                        z += 0.14 * lp - 0.32 * mouth
                        if z > best:
                            best, me, li, cc, al = z, 1 + a + 5 * b + 10 * lay, lp + 2 * mouth, dx / w, s2
    return best, me, li, cc, al
t    = pitchers()
r    = tile_random(t.id, seed=2961).value
n1   = warp(worley(scale=14, stretch=2, along="y", bend=0.4, seed=2962).border, amount=0.02, freq=6, seed=2963)
n2   = worley(scale=32, stretch=2, along="y", bend=0.5, seed=2964).border
net  = max((0.13 - n1).smoothstep(0, 0.1), 0.6 * (0.12 - n2).smoothstep(0, 0.1))
d    = fine_detail(id=t.id, size=0.03, specks=0.3, pits=0.1, seed=2965)
body = mix(mix("#8fae4a", "#c3cf7a", r), "#e6e2c4", (1 - t.along).smoothstep(0.55, 0.9) * 0.7) * (0.75 + 0.4 * d.tone)
body = mix(body, mix("#7a1626", "#a82a35", r), net * veins * (1.35 - 0.6 * t.along).clamp())
body = mix(body, "#c23a42", (t.lip - 2 * (t.lip - 1).clamp()).clamp() * 0.6)
body = mix(body, "#331820", (t.lip - 1).clamp().smoothstep(0.2, 0.9) * 0.85)
on   = t.h.smoothstep(0.03, 0.12)
material(relief=0.12 * (0.5 + depth), tile_size=0.15, base=surface(albedo=mix("#26301a", body, on), roughness=0.36 + 0.14 * d.tone, height=t.h + 0.012 * net * on), layers=[
    layer("rain", surface(albedo="#a9aaa6", roughness=0.1), mask=0.8 * rain, blend_albedo="multiply")])
