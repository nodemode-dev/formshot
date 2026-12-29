# Azurite malachite, 10 cm across: round eyes of midnight-blue azurite ringed with green malachite, merging like ink drops in water

blue = 0.55        # blue against green
@pixel(units=5, out="z id")
def drop(x, y):
    sm, who, f1 = 0, 0, 9
    i0, j0 = floor(x), floor(y)
    for m in range(3):
        for n in range(3):
            i, j = i0 + m - 1, j0 + n - 1
            u, v = (i + 10) % 5, (j + 10) % 5
            me = 1 + u + 5 * v
            px, py = x - i - 0.5 - 0.95 * (rnd(u, v, 3183) - 0.5), y - j - 0.5 - 0.95 * (rnd(u, v, 3184) - 0.5)
            r = hypot(px, py) * (1 + 0.12 * noise(x, y, 0.5, 0.5, 3181)) / (0.5 + 0.55 * rnd(u, v, 3182))
            sm += exp(0 - 7 * r)
            if r < f1:
                f1, who = r, me
    return (0 - log(sm + 0.0001)) / 7, who
e = drop()
d = fine_detail(size=0.015, specks=0.3, pits=0.05, seed=3187)
velvet = fbm(freq=36, octaves=5, gain=0.7, seed=3188)
t = e.z + 0.03 * (fbm(freq=8, octaves=5, seed=3189) - 0.5)
ring = 0.5 + 0.5 * sin(6.2832 * t * 11)
thin = 0.5 + 0.5 * sin(6.2832 * t * 31)
cut = 0.12 + 0.5 * blue
az = mix("#1c2a78", "#3f62c4", (0.35 * thin + 0.6 * velvet).clamp())
mal = mix("#1c6b4c", "#7ccb9b", (0.7 * ring + 0.3 * thin).clamp())
on = (cut - t).smoothstep(-0.006, 0.006)
hem = (0.018 - abs(cut - t)).smoothstep(0, 0.012)
stone = mix(mix(mal, az, on), "#bfe3cb", 0.6 * hem)
stone = mix(stone, "#6f8f4a", 0.35 * (t - 0.75).smoothstep(0, 0.2)) * (0.78 + 0.44 * d.tone)
material(relief=0.0004, tile_size=0.1, base=surface(albedo=stone, roughness=0.14 + 0.1 * velvet, height=0.5 + 0.06 * d.height))
