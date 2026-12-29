# Blue John, 15 cm across: banded fluorspar: violet, honey and clear zones in zigzag crystal rows, ray after ray grown side by side

violet = 0.6       # strength of the violet
@pixel(units=6, out="t ray who")
def john(x, y):
    s = x * 2 + 0.25 * noise(x, y, 1.5, 2.5, 3501)
    k = floor(s)
    f = s - k
    u = (k + 48) % 12
    e = abs(f - 0.5) * 2
    ed = rnd(u, 0, 3502)
    return y + (0.16 + 0.2 * ed) * e + 0.35 * noise(x, y, 3, 3, 3503) + 0.12 * (rnd(u, 1, 3502) - 0.5), noise(x * 1.0, y, 0.06, 1.2, 3504), u + 1
j = john()
@pixel(units=6, out="wide thin")
def zone_(x, y, t):
    return noise(0.5, t, 6, 0.42, 3505), noise(1.5, t, 6, 0.09, 3506)
z = zone_(j.t)
d = fine_detail(size=0.015, specks=0.25, pits=0.03, seed=3507)
own = tile_random(j.who, seed=3508).value
veil = fbm(freq=6, octaves=7, gain=0.6, seed=3509)
v = 0.5 + 0.5 * z.wide + 0.22 * z.thin + 0.12 * j.ray
warm = ramp(v, [(0.1, "#a8762f"), (0.35, "#dcb873"), (0.55, "#efe6d2"), (0.8, "#e2cfa0")])
stone = mix(warm, "#4a2f78", min(1, violet * 1.4) * (z.wide + 0.35 * z.thin + 0.1).smoothstep(0, 0.3).clamp() * (0.7 + 0.6 * veil).clamp())
stone = mix(stone, "#8d77b8", 0.4 * (0.25 - abs(z.wide)).smoothstep(0, 0.2))
stone = stone * (0.88 + 0.12 * own + 0.12 * j.ray) * (0.8 + 0.4 * d.tone)
material(relief=0.0004, tile_size=0.15, base=surface(albedo=stone, roughness=0.07 + 0.06 * d.tone, height=0.5 + 0.06 * d.height))
