# Rain-fluted limestone, 1 m across: bare mountain limestone cut by rain into sharp ridges and round runnels running down side by side

runnels = 13       # runnels across (8 to 20)
@pixel(units=20, out="h2 f who")
def rill(x, y, n):
    b = 1.1 * noise(x, y, 5, 9, 1241) + 0.4 * noise(x, y, 2, 5, 1242) + 0.12 * fbm(x, y, 0.8, 1.2, 1243, 4)
    t = (x + b) * n / 20
    k = floor(t)
    f = (t - k) * 2 - 1
    u = (k + 4 * n) % n
    lift = noise(u * 3.3, y, 1, 7, 1244)
    e = 0.5 + 0.5 * f
    a, c = rnd(u, 0, 1245), rnd((u + 1) % n, 0, 1245)
    ridge = mix(a, c, e)
    return f * f * (0.65 + 0.5 * ridge) + 0.12 * lift * (1 - f * f), f, u + 1
r = rill(runnels)
pit = worley(scale=26, stretch=2, along="y", bend=0.4, seed=1246)
hole = (0.3 - pit.f1).smoothstep(0, 0.2) * (tile_random(pit.id, seed=1247).value > 0.78)
d = fine_detail(size=0.025, specks=0.5, pits=0.35, cracks=0.2, seed=1248)
rough_ = fbm(freq=12, octaves=8, gain=0.7, seed=1249)
stone = palette(colors=[(0, "#b4b3ad"), (0.45, "#c6c4bc"), (0.75, "#9d9d99"), (0.92, "#a99c86")], size=0.2, seed=1250)
stone = mix(stone * 0.72, "#d9d7cf", 0.75 * r.h2.smoothstep(0.1, 0.9)) * (0.58 + 0.84 * d.tone) * (1 - 0.5 * hole)
material(relief=0.1, tile_size=1, base=surface(albedo=stone, roughness=0.84 + 0.12 * d.tone, height=0.1 + 0.7 * r.h2 + 0.1 * rough_ + 0.05 * d.height - 0.25 * hole))
