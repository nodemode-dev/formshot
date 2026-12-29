# Banana leaf, 70 cm across: one huge leaf with a pale grooved midrib, hundreds of fine cross veins and rips where the wind has torn it

torn = 0.45        # rips from the wind
depth = 0.5        # how deep it is, from flat to strong
rain = 0.08        # wet after rain
@pixel(units=8, out="rib side wave cut")
def blade(x, y):
    a = abs(x - 4)
    s = y + 0.1 * a * a * 0.28 + 0.05 * noise(x, y, 2, 1.5, 2441) + (0.15 * (1 - a / 4) if x > 4 else 0)
    fine = abs(sin(3.14159 * s * 6))
    w = 0.5 + 0.5 * sin(6.2832 * s + 1.5 * noise(x, y, 3, 1, 2442))
    k = s * 1.0
    n = floor(k)
    cut = 0
    for m in range(2):
        c = n + m
        b = (c + 32) % 8 + (10 if x > 4 else 0)
        if rnd(b, 0, 2443) < 0.75 * torn:
            start = 0.9 + 2.2 * rnd(b, 1, 2443)
            off = 0.5 * (rnd(b, 2, 2443) - 0.5)
            open_w = 0.05 + 0.17 * smoothstep(a, start, 4.2)
            cut = max(cut, smoothstep(abs(k - c - off + 0.04 * noise(x, y, 0.6, 0.3, 2444)), open_w, open_w * 0.6) * smoothstep(a, start, start + 0.12))
    cut = max(cut, smoothstep(a, 3.8 + 0.05 * w, 3.92))
    return smoothstep(a, 0.42, 0.28), smoothstep(fine, 0.35, 0.0), w, cut
b    = blade()
d    = fine_detail(size=0.03, specks=0.3, pits=0.1, cracks=0.05, seed=2446)
soft = fbm(freq=4, octaves=5, gain=0.55, seed=2447)
g2   = scatter(count=26, shape="leaf", size=0.1, aspect=0.4, seed=2448)
leaf = ramp(0.6 * soft + 0.4 * b.wave, [(0.15, "#3f7a22"), (0.5, "#64a032"), (0.85, "#93c04c")])
leaf = mix(leaf, "#c3d98a", b.side * 0.3) * (0.8 + 0.35 * d.tone)
rib  = mix("#b7c97a", "#dfe3a8", d.tone)
edge = b.cut * (1 - b.cut) * 4
col  = mix(mix(leaf, rib, b.rib), "#8a6a35", edge * 0.7 * (1 - b.rib))
deep = mix("#1d2a14", "#35481f", g2.height)
material(relief=0.05 * (0.5 + depth), tile_size=0.7, base=surface(albedo=mix(col, deep, b.cut * (1 - b.rib)), roughness=0.34 + 0.12 * d.tone, height=(0.55 + 0.16 * b.wave + 0.03 * b.side) * (1 - b.cut) + 0.3 * b.rib + 0.1 * g2.height * b.cut + 0.01 * d.height), layers=[
    layer("rain", surface(albedo="#a9aaa6", roughness=0.1), mask=0.8 * rain, blend_albedo="multiply")])
