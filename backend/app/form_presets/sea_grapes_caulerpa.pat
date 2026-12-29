# Sea grapes, 8 cm across: glassy green beads clustered round creeping stems, wet and full of light like tiny grapes

clear = 0.6        # how much light comes through
depth = 0.5        # how deep it is, from flat to strong
@pixel(units=9, out="h id lit")
def beads(x, y):
    best, me, li = 0, 0, 0
    for lay in range(3):
        for m in range(3):
            for n in range(3):
                px, py = x * 1.0 + 0.4 * lay, y + 0.7 * lay
                i, j = floor(px) + m - 1, floor(py) + n - 1
                a, b = (i + 9) % 9, (j + 9) % 9
                s = 4561 + 9 * lay
                stem = noise(i + 0.5, j + 0.5, 3.2, 3.2, 4590 + lay)
                if stem > -0.32:
                    dx, dy = px - i - 0.2 - 0.6 * rnd(a, b, s), py - j - 0.2 - 0.6 * rnd(a, b, s + 1)
                    rad = 0.36 + 0.24 * rnd(a, b, s + 2)
                    r = hypot(dx, dy) / rad
                    if r < 1:
                        z = 0.12 + 0.2 * lay + 0.22 * stem + 0.1 * rnd(a, b, s + 3) + 0.62 * rad * sqrt(1 - r * r)
                        if z > best:
                            best, me = z, 1 + a + 9 * b + 81 * lay
                            li = sqrt(1 - r * r) * clamp(0.75 + 0.45 * (dx * 0.6 + dy * 0.8) / rad, 0, 1)
    return best, me, li
f    = beads()
r    = tile_random(f.id, seed=4595).value
d    = fine_detail(id=f.id, size=0.03, specks=0.25, pits=0.05, seed=4596)
body = ramp(r, [(0, "#2f6b2c"), (0.5, "#4f8f35"), (1, "#86b548")])
col  = mix(body * 0.5, mix(body, "#c3e07c", clear), f.lit.smoothstep(0.1, 0.95)) * (0.35 + 0.7 * f.h.smoothstep(0.05, 0.85)) * (0.88 + 0.2 * d.tone)
on   = f.h.smoothstep(0.03, 0.1)
material(relief=0.11 * (0.5 + depth), tile_size=0.08, base=surface(albedo=mix("#1f2a1a", col, on), roughness=mix(0.6, 0.07 + 0.08 * d.tone, on), height=f.h))
