# Flowstone, 2 m across: cave drapery: wet honey-coloured folds hanging side by side, ribbed across where the water paused

folds = 9          # folds across (5 to 14)
iron = 0.5         # brown iron stripes
@pixel(units=12, out="fold t who")
def drape(x, y, n):
    x1 = (x + 0.5 * noise(x, y, 3, 8, 1201) + 0.12 * noise(x, y, 1, 3, 1202)) * n / 12
    k = floor(x1)
    f = x1 - k
    u = (k + 4 * n) % n
    w = 0.5 + 0.5 * cos(6.2832 * (f - 0.5))
    return pow(max(w, 0), 0.6) * (0.6 + 0.4 * rnd(u, 0, 1203)), y - 0.55 * w + 3 * rnd(u, 1, 1203), u + 1
c = drape(folds)
@pixel(units=12, out="rib slow")
def pause(x, y, t, who):
    return noise(who * 2.3, t, 12, 0.16, 1204) + 0.5 * noise(who * 1.7, t, 12, 0.07, 1205), noise(who * 3.1, t, 12, 1.6, 1206)
p = pause(c.t, c.who)
own = tile_random(c.who, seed=1207).value
bumps = fbm(freq=30, octaves=5, gain=0.65, seed=1208)
d = fine_detail(size=0.02, specks=0.3, pits=0.05, seed=1209)
hue = ramp(0.5 + 0.35 * p.slow + 0.3 * (own - 0.5) + 0.12 * p.rib, [(0.1, "#9a5f34"), (0.35, "#c4925a"), (0.6, "#e3c79a"), (0.9, "#efe4cc")])
stone = mix(hue, "#7a4326", iron * 0.7 * (p.rib - 0.2 + 0.3 * p.slow).smoothstep(0, 0.6)) * (0.68 + 0.4 * c.fold) * (0.75 + 0.5 * d.tone)
material(relief=0.1, tile_size=2, base=surface(albedo=stone, roughness=0.16 + 0.14 * d.tone + 0.1 * bumps, height=0.2 + 0.62 * c.fold + 0.05 * p.rib + 0.05 * bumps + 0.03 * d.height))
