# Crystalline glaze tile, 50 cm across: icy blue zinc crystals bloom as fans and discs in honey coloured glass, large square studio tiles
pooling = 0.5      # how dark the glaze lies in the hollows
vary    = 0.3      # how much one tile differs from the next
@pixel(units=3, out="height id lift tint")
def lay(x, y):
    i, j = floor(x), floor(y)
    px, py = x - i - 0.5, y - j - 0.5
    e = 0.5 - max(abs(px), abs(py))
    lift, tint, best = 0.7, 0, 0
    gx, gy = floor(x * 4), floor(y * 4)
    for m in range(25):
        a, b = gx + m % 5 - 2, gy + floor(m / 5) - 2
        u, v = (a + rnd((a + 12) % 12, (b + 12) % 12, 81)) / 4, (b + rnd((a + 12) % 12, (b + 12) % 12, 82)) / 4
        s = rnd((a + 12) % 12, (b + 12) % 12, 83)
        if floor(u) == i and floor(v) == j and s > 0.7:
            q = hypot(x - u, y - v) / (0.4 * s)
            w = atan2(y - v, x - u)
            fan = 0.5 + 0.25 * sin(w * 23 + s * 90) + 0.25 * sin(w * 47 + s * 40 + q * 3)
            c = smoothstep(q, 1.0, 0.94 - 0.1 * fan) * (0.5 + 0.5 * s)
            if c * (1.1 - q * 0.5) > best:
                best, tint = c * (1.1 - q * 0.5), c * (0.45 + 0.55 * fan) * (0.8 + 0.2 * cos(q * 20))
    return smoothstep(e, 0.008, 0.058), 1 + i + 3 * j, lift, tint
t    = lay()
r    = tile_random(t.id, seed=241).value
flow = fbm(freq=9, octaves=6, gain=0.62, seed=551)
d    = fine_detail(id=t.id, size=0.03, specks=0.3, pits=0.25, seed=693)
face = t.height.smoothstep(0.05, 0.45)
shape = 0.25 * t.height + 1.0 * t.lift * face
low  = (1 - cavity(shape, radius=0.012, strength=16)).clamp()
top  = curvature(shape, radius=0.005, strength=8).convex.clamp()
glaze = ramp((0.5 + vary * (r - 0.5) + 0.7 * (flow - 0.5)).clamp(), [(0.0, "#b98a3f"), (0.5, "#c99c52"), (1.0, "#d9b06a")]) * (0.8 + 0.4 * d.tone)
glaze = mix(glaze, mix("#5f8fb5", "#cfe0e6", t.tint), t.tint.smoothstep(0.05, 0.4))
glaze = mix(glaze, "#20262a", (low * pooling).clamp(0, 0.85))
glaze = mix(glaze, "#d9cfb8", top * 0.1)
joint = mix("#6f6a60", "#928b7e", d.tint)
material(relief=0.006, tile_size=0.5, base=surface(albedo=mix(joint, glaze, face),
    roughness=mix(0.9, 0.05 + 0.1 * flow + 0.08 * d.tone, face), height=shape + 0.02 * flow + 0.012 * d.height))
