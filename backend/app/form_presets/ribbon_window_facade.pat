# Ribbon window facade, 8 m across: long level strips of windows with half-drawn blinds between bands of cream tiles, 1930s modern factory
grime = 0.35       # rain streaks below the sills
open_blinds = 0.4  # how many blinds are up
@pixel(units=16, out="part id b s")
def lay(x, y):
    x, y = (x + 0.8) % 16, (y + 1.4) % 16
    v = y / 5.3333333
    j = floor(v)
    f = (v - j) * 5.3333333
    if f < 2.5:
        i = floor(x / 1.6 )
        e = min(min(x - 1.6 * i, 1.6 * i + 1.6 - x), min(f, 2.5 - f))
        fr = e < 0.10 or abs(f - 0.75) < 0.05
        return 1 + fr, 1 + i + 10 * j, f / 2.5, e
    if f < 2.72:
        return 3, 100 + j, (f - 2.5) / 0.22, 1
    i, k = floor(x * 2), floor((f - 2.72) * 2.2957)
    a, b = x * 2 - i, (f - 2.72) * 2.2957 - k
    return 4, 200 + i + 32 * k + 500 * j, 0, min(min(a, 1 - a), min(b, 1 - b))
w    = lay()
own  = tile_random(w.id, seed=1641).value
o2   = tile_random(w.id, seed=1642).value
d    = fine_detail(size=0.02, specks=0.3, pits=0.2, seed=1644)
glass = ramp((0.6 * fbm(freq=4, octaves=5, seed=1645) + 0.5 * own).clamp(), ["#26343b", "#455a63", "#8ba0a6"])
drop = (o2 - open_blinds).clamp() * 1.3
slat = (w.b * 22).fract()
blind = mix("#b9b4a4", "#dcd8ca", slat)
glass = mix(glass, blind * 0.85, (drop - w.b).smoothstep(0, 0.01) * (w.part == 1).clamp())
tile = mix("#d8ccae", "#e6dcc3", own) * (0.75 + 0.5 * d.tone)
tile = mix("#8d846f", tile, w.s.smoothstep(0.02, 0.06))
is1, is2, is3 = (w.part == 1).clamp(), (w.part == 2).clamp(), (w.part == 3).clamp()
wall = mix(mix(mix(tile, glass, is1), "#3d4a44", is2), "#a7a08f" * (0.6 + 0.8 * d.tone), is3)
run  = water_stains(source=is3, length=0.16, width=0.02, strength=1, seed=1646).out * (w.part == 4).clamp()
wall = mix(wall, "#6d6350", grime * 0.9 * run)
material(relief=0.015, tile_size=8, base=surface(albedo=wall, roughness=mix(0.35 + 0.3 * run, 0.08, is1) + 0.25 * is3, height=0.25 * is2 + 1.05 * is3 + (w.part == 4).clamp() * (0.62 + 0.15 * w.s.smoothstep(0.01, 0.06)) + 0.02 * d.height))
