# Spray paint fades, 1.5 m across: loose passes of the can over grey render, soft edges of fine droplets, fat dots, a few thin runs
dots = 0.5         # spatter from the nozzle
@pixel(units=8, out="a b c")
def form(x, y):
    q = [0, 0, 0]
    v0, v1, v2 = 0, 0, 0
    for k in range(9):
        cy = 8 * rnd(k, 1, 457)
        cx = 8 * rnd(k, 5, 464)
        a = 0.9 * (rnd(k, 2, 471) - 0.5)
        dy = y - cy - 0.7 * sin(6.2832 * x / 8 + 6 * rnd(k, 3, 478)) - 0.25 * sin(6.2832 * x / 4 + 6 * rnd(k, 6, 485))
        dy -= 8 * round(dy / 8)
        w = 0.35 + 0.35 * rnd(k, 4, 492)
        z = exp(-(dy / w) ** 2) * (0.75 + 0.35 * noise(x, y, 2.5, 2.5, 499))
        if k % 3 < 1:
            v0 = max(v0, z)
        elif k % 3 < 2:
            v1 = max(v1, z)
        else:
            v2 = max(v2, z)
    return v0, v1, v2
m    = form()
g1, g2, g3 = white_noise(cells=700, seed=506), white_noise(cells=700, seed=513), white_noise(cells=700, seed=520)
def mist(v, g):
    return (v * 1.35 - 0.75 * g).smoothstep(0, 0.35)
a, b, c = mist(m.a, g1), mist(m.b, g2), mist(m.c, g3)
run  = trickle((m.b * m.b).smoothstep(0.55, 0.9).threshold(0.5), length=0.22, spacing=0.02, chance=0.18, width=0.005, taper=0.2, falloff=0.2, seed=527)
sp   = scatter(count=int(100 + 900 * dots), size=0.006, scale=(0.1, 1), profile="flat", rough=0.4, seed=534)
r    = tile_random(sp.id, seed=541).value
d    = fine_detail(size=0.02, specks=0.45, pits=0.4, seed=548)
wall = palette(colors=["#b4b0a7", "#a39f96", "#c1bdb3"], size=0.2, seed=555) * (0.6 + 0.8 * d.tone)
col  = mix(mix(mix(wall, "#e5663a", a), "#2b4f9e", max(b, run.out)), "#efc83f", c)
col  = mix(col, ramp(r, [(0, "#e5663a"), (0.4, "#2b4f9e"), (0.75, "#f0ece0")], interpolation="constant"), sp.height)
material(relief=0.003, tile_size=1.5, base=surface(albedo=col, metallic=0, roughness=0.86 - 0.3 * max(max(a, b), c) + 0.08 * d.tone, height=0.5 + 0.3 * d.height + 0.1 * run.out + 0.05 * sp.height))
