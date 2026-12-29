# Lapis fans in brass, 40 cm across: fans of lapis, jade, onyx and mother rock set between thin brass strips, each blade a stone of its own

blades = 7         # blades in a fan (5 to 11)
@pixel(units=4, out="metal id edge band")
def fan_(x, y, n):
    y += 0.23
    row = floor(y * 2) + 1
    r = (row + 16) % 8
    s = x + 0.5 * (r % 2)
    k = floor(s)
    px, py = s - k - 0.5, row * 0.5 - y
    rr = hypot(px, py)
    if rr > 0.5:
        return (1 if rr < 0.512 else 0), 0, rr - 0.5, rr
    a = atan2(py, px) / 3.1416 * n
    b = min(floor(a), n - 1)
    f = a - b
    e = min(f, 1 - f) * 3.1416 / n * rr
    edge = min(e, min(0.5 - rr, min(abs(rr - 0.15), abs(rr - 0.4))))
    if rr < 0.15:
        edge, b = 0.15 - rr, 30
    elif rr > 0.4:
        b += 40
    return (1 if edge < 0.009 else 0), 1 + (k + 8) % 4 + 4 * r + 40 * b, edge, rr
f = fan_(blades)
flow = vec2(fbm(freq=3, octaves=5, seed=1651) - 0.5, fbm(freq=3, octaves=5, seed=1652) - 0.5)
vein = warp(fbm(freq=4, octaves=8, gain=0.58, mode="ridged", seed=1653), by=flow, amount=0.2)
cloud = fbm(freq=11, octaves=7, gain=0.64, seed=1654)
own, two = tile_random(f.id, seed=1656).value, tile_random(f.id, seed=1657).value
d = fine_detail(id=f.id, size=0.02, specks=0.35, pits=0.03, seed=1658)
lapis = mix(mix("#1b2b74", "#3657ae", cloud), "#b9c4d6", 0.5 * vein.smoothstep(0.75, 1))
jade = mix(mix("#3f6b53", "#8fb394", cloud), "#d5e0c8", 0.5 * vein.smoothstep(0.7, 1))
onyx = mix("#1f1f22", "#38383c", cloud)
pale = mix("#d9ccb0", "#efe7d6", cloud)
stone = mix(lapis, jade, own > 0.42)
stone = mix(stone, onyx, own > 0.66)
stone = mix(mix(stone, pale, own > 0.86), onyx, f.id == 0) * (0.7 + 0.6 * d.tone) * (0.85 + 0.3 * two)
brass = mix("#d3ab62", "#ecd092", fbm(freq=30, octaves=5, seed=1659))
material(relief=0.0015, tile_size=0.4, base=surface(albedo=mix(stone, brass, f.metal), metallic=f.metal, roughness=mix(0.1 + 0.08 * d.tone, 0.26, f.metal), height=0.5 + 0.06 * d.height + 0.1 * f.metal))
