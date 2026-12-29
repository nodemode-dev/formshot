# Crawling glaze tile, 50 cm across: cracked white glaze has drawn back into lichen-like islands on dark slip, long hexagon tiles
pooling = 0.4      # how dark the glaze lies in the hollows
vary    = 0.3      # how much one tile differs from the next
@pixel(units=5, out="height id lift isle")
def lay(x, y):
    e, i, j, px, py = -9, 0, 0, 0, 0
    for m in range(9):
        b = floor(y / 1.25) + m % 3 - 1
        a = floor(x - 0.5 * (b % 2)) + floor(m / 3) - 1
        u, v = x - 0.5 * (b % 2) - a - 0.5, y - 1.25 * b - 0.625
        q = min(0.5 - abs(u), 0.73 - abs(v) - 0.42 * abs(u))
        if q > e:
            e, i, j, px, py = q, a, b, u, v
    e = e
    d1, who = cells(x, y, 0.13, 97)
    d2, who2 = cells(x + 0.4, y, 0.06, 98)
    w = 0.018 + 0.02 * fbm(x, y, 0.8, 0.8, 99, 3)
    isle = smoothstep(min(d1, d2 + 0.022 + 0.05 * fbm(x, y, 1.2, 1.2, 96, 2)), w * 0.6, w * 0.6 + 0.014)
    lift = 0.3 + isle * (0.35 + 0.3 * smoothstep(d1, 0.02, 0.06))
    return smoothstep(e, 0.008, 0.038), 1 + (i + 5) % 5 + 5 * ((j + 8) % 8), lift, isle
t    = lay()
r    = tile_random(t.id, seed=715).value
flow = fbm(freq=9, octaves=6, gain=0.62, seed=341)
d    = fine_detail(id=t.id, size=0.03, specks=0.3, pits=0.25, seed=119)
face = t.height.smoothstep(0.05, 0.45)
shape = 0.25 * t.height + 1.0 * t.lift * face
low  = (1 - cavity(shape, radius=0.012, strength=16)).clamp()
top  = curvature(shape, radius=0.005, strength=8).convex.clamp()
glaze = ramp((0.5 + vary * (r - 0.5) + 0.7 * (flow - 0.5)).clamp(), [(0.0, "#3b302a"), (0.5, "#483a31"), (1.0, "#56463a")]) * (0.8 + 0.4 * d.tone)
glaze = mix(glaze, mix("#cdc9bb", "#e0dccf", r) * (0.88 + 0.24 * d.tone), t.isle)
glaze = mix(glaze, "#2a221e", (low * pooling).clamp(0, 0.85))
glaze = mix(glaze, "#d9cfb8", top * 0.05)
joint = mix("#8d8779", "#b3ac9d", d.tint)
material(relief=0.008, tile_size=0.5, base=surface(albedo=mix(joint, glaze, face),
    roughness=mix(0.9, 0.35 + 0.1 * flow + 0.08 * d.tone, face), height=shape + 0.02 * flow + 0.012 * d.height))
