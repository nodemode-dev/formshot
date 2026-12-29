# Lead roof with rolls, 3 m across: church roof of soft lead sheet dressed over round wooden rolls, steps across the bays, white bloom and dark rain streaks
bloom = 0.45       # white lead carbonate
dent = 0.5         # beaten and sagging
@pixel(units=8, out="h1 id e")
def lay(x, y):
    x, y = (x + 1) % 8, (y + 1.5) % 8
    i = floor(x / 2)
    a = x - 2 * i - 1
    c = 1 - abs(a)
    roll = sqrt(max(1 - (c / 0.24) ** 2, 0))
    v = y / 4 + 0.5 * (i % 2)
    j = floor(v)
    f = v - j
    step = 0.10 * f + 0.10 * smoothstep(f, 0.97, 0.985) * 0
    wing = 0.10 * smoothstep(c, 0.50, 0.26)
    lap = smoothstep(abs(c - 0.40), 0.02, 0.0) * (a > 0)
    return 0.12 + 0.62 * roll + wing + 0.20 * f + 0.03 * lap, 1 + i + 4 * (j % 2), min(f, 1 - f)
w    = lay()
own  = tile_random(w.id, seed=1561).value
buck = warp(fbm(freq=9, octaves=4, gain=0.5, seed=1562), amount=0.03, freq=5, seed=1563)
tool = scatter(count=1500, size=0.018, scale=(0.4, 1), softness=1, seed=1564).height
soft = fbm(freq=4, octaves=9, gain=0.68, seed=1565)
run  = warp(aniso_noise(scale=(70, 3), octaves=5, gain=0.65, seed=1566), amount=0.012, freq=6, seed=1567)
d    = fine_detail(size=0.03, specks=0.3, pits=0.15, seed=1568)
wall = mix("#6c7075", "#858a8e", 0.5 * own + 0.5 * soft) * (0.65 + 0.7 * d.tone)
wall = mix(wall, "#b9bdbc", (bloom * (run.smoothstep(0.45, 0.75) + 0.6 * soft.smoothstep(0.5, 0.8))).clamp(0, 0.85))
wall = mix(wall, "#4a4c4f", 0.35 * run.smoothstep(0.42, 0.22))
material(relief=0.035, tile_size=3, base=surface(albedo=wall, roughness=0.62 + 0.2 * soft, height=w.h1 + 0.16 * dent * buck - 0.03 * dent * tool + 0.01 * d.height))
