# Stone-look porcelain laid in herringbone, 1.2 m across: long matt tiles in four greys with cloudy veins
vary = 0.7         # how much one tile differs from the next
@pixel(units=16, out="height id uv")
def lay(x, y):
    i, j = floor(x), floor(y)
    k = (i - j) % 8
    if k < 4:
        a, b, s, t, o = x - i + k, y - j, i - k, j, 0
    else:
        a, b, s, t, o = y - j + 7 - k, x - i, i, j - 7 + k, 1
    e = min(min(a, 4 - a), min(b, 1 - b))
    return smoothstep(e, 0.025, 0.065), 1 + o + 2 * ((s + 16) % 16 + 16 * ((t + 16) % 16)), (a / 4, b)
t    = lay()
r    = tile_random(t.id, seed=2).value
d    = fine_detail(id=t.id, size=0.06, specks=0.35, pits=0.12, seed=3)
vein = fbm(freq=5, octaves=8, gain=0.62, mode="ridged", seed=4).smoothstep(0.62, 0.95)
base = ramp(0.5 + vary * (r - 0.5), [(0, "#6f6c68"), (0.35, "#8d8983"), (0.7, "#a39e95"), (1, "#b9b3a8")])
stone = mix(base * (0.6 + 0.8 * d.tone), "#cfc9bd", 0.35 * vein)
joint = mix("#5b5853", "#7c7871", d.tint)
material(relief=0.003, tile_size=1.2, base=surface(albedo=mix(joint, stone, t.height),
    roughness=mix(0.92, 0.42 + 0.14 * d.tone - 0.08 * vein, t.height), height=0.85 * t.height + 0.08 * d.height + 0.05 * r))
