# Roman tegula and imbrex, 2 m across: flat flanged clay pans side by side, half-round cover tiles over every seam in tapering rows, brick orange and yellow
grime = 0.4        # dirt and moss stains
crooked = 0.5      # how loosely the tiles lie
@pixel(units=5, out="h1 id cov")
def lay(x, y):
    x, y = (x + 0) % 5, (y + 0.5) % 5
    i = floor(x)
    v = y / 1.25
    s = floor(x + 0.5)
    ii = s % 5
    j = floor(v + 0.35)
    f = v + 0.35 - j
    lean = crooked * 0.07 * (rnd(ii, j % 4, 1) - 0.5) + crooked * 0.10 * (rnd(ii, j % 4, 2) - 0.5) * (f - 0.5)
    b = x + 0.5 - s - 0.5 - lean
    r = 0.155 + 0.035 * f
    if abs(b) < r:
        return 0.32 + 0.42 * sqrt(max(1 - (b / r) ** 2, 0)) + 0.13 * f, 1 + ii + 5 * (j % 4), 1
    a = x - i - 0.5
    jj = floor(v + 0.03 * rnd(i, 3, 3))
    g = v + 0.03 * rnd(i, 3, 3) - jj
    rim = 0.13 * smoothstep(abs(a), 0.36, 0.40)
    arc = 0.02 * smoothstep(abs(hypot(a, (g - 0.95) * 1.25) - 0.18), 0.02, 0.0)
    return 0.08 + rim + 0.17 * g - arc + 0.04 * crooked * rnd(i, jj % 4, 7), 30 + i + 5 * (jj % 4), 0
w    = lay()
own  = tile_random(w.id, seed=1441).value
d    = fine_detail(id=w.id, size=0.03, specks=0.45, pits=0.35, seed=1442)
soft = fbm(freq=5, octaves=9, gain=0.67, seed=1443)
wall = ramp((own + 0.3 * (soft - 0.5)).clamp(), [(0, "#a9583a"), (0.25, "#c07048"), (0.5, "#cf9a68"), (0.75, "#94452f"), (1, "#b8854f")]) * (0.5 + d.tone)
lich = colonies(size=0.022, amount=0.55 * 0.4, levels=3, form="rosette", porosity=0.35, grain=0.005, seed=1445)
wall = mix(wall, mix("#8c927c", "#c2c0a4", lich.interior), 0.85 * lich.mask)
age  = weather(w.h1, id=w.id, amount=grime, scale=0.012, run_length=0.1, seed=1447)
wall = mix(wall, wall * mix("#ffffff", "#6d6454", 0.85), max(0.7 * age.grime, age.runs))
material(relief=0.075, tile_size=2, base=surface(albedo=wall, roughness=0.9, height=w.h1 + 0.015 * d.height))
