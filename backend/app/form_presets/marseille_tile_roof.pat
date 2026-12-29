# Marseille tile roof, 1.6 m across: pressed interlocking clay tiles, a long keel down the middle, two sunk channels and a pointed rib at the head of each
soot = 0.3         # city soot
fade = 0.4         # sun-bleached and lichen grey
@pixel(units=6, out="h1 id lip")
def lay(x, y):
    x, y = (x + 0) % 6, (y + 0.7) % 6
    v = y / 1.5
    j = floor(v)
    f = v - j
    u = x + 0.5 * (j % 2)
    i = floor(u)
    a = u - i - 0.5
    b = abs(a)
    keel = 0.20 * smoothstep(b, 0.085, 0.045) * smoothstep(f, 0.10, 0.22)
    sidee = 0.26 * smoothstep(b, 0.40, 0.445)
    ch = 0.13 * smoothstep(abs(b - 0.235), 0.115, 0.065) * smoothstep(f, 0.06, 0.13) * smoothstep(f, 0.94, 0.86)
    dia = 0.12 * smoothstep(b + abs(f - 0.12) * 1.5, 0.15, 0.09)
    lock = 0.05 * smoothstep(abs(b - 0.42), 0.012, 0.004)
    return 0.22 + max(keel, dia) + sidee - ch - lock + 0.24 * f + 0.03 * rnd(i % 6, j, 5), 1 + i % 6 + 6 * j, smoothstep(f, 0.965, 0.985)
w    = lay()
own  = tile_random(w.id, seed=1451).value
d    = fine_detail(id=w.id, size=0.03, specks=0.45, pits=0.35, seed=1452)
soft = fbm(freq=5, octaves=9, gain=0.67, seed=1453)
wall = ramp((own + 0.3 * (soft - 0.5)).clamp(), [(0, "#b1553a"), (0.333, "#bf6545"), (0.667, "#a14a33"), (1, "#c97a56")]) * (0.5 + d.tone)
lich = colonies(size=0.022, amount=0.55 * 0.3 + 0.6 * fade, levels=3, form="rosette", porosity=0.35, grain=0.005, seed=1455)
wall = mix(wall, mix("#8c927c", "#c2c0a4", lich.interior), 0.85 * lich.mask)
wall = mix(wall, "#b9a08a" * (0.5 + d.tone), 0.45 * fade * soft.smoothstep(0.35, 0.7))
low  = 1 - cavity(w.h1, radius=0.012, strength=5)
wall = mix(wall, "#3a322c", (soot * (0.9 * low + soft.smoothstep(0.5, 0.8))).clamp(0, 0.8)) * (1 + 0.2 * w.lip)
material(relief=0.05, tile_size=1.6, base=surface(albedo=wall, roughness=0.86, height=w.h1 + 0.015 * d.height))
