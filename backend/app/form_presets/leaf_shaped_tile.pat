# Leaf-shaped tile, 70 cm across: pointed ceramic leaves with a pressed vein lie in slanting rows, laurel, moss and celadon glaze
pooling = 0.5      # how dark the glaze lies in the hollows
vary    = 0.9      # how much one tile differs from the next
@pixel(units=6, out="height id lift")
def lay(x, y):
    e, i, j, uu, vv = -9, 0, 0, 0, 0
    for m in range(15):
        b = floor(y / 0.75) + m % 3 - 1
        s = 1 - 2 * (b % 2)
        a = floor(x / 0.5) + floor(m / 3) - 2
        u, v = x - 0.5 * a - 0.25, y - 0.75 * b - 0.375
        u, v = u * 0.5 * s + v * 0.8660254, v * 0.5 - u * 0.8660254 * s
        q = 0.62 - hypot(u, abs(v) + 0.405)
        if q > e:
            e, i, j, uu, vv = q, (a + 12) % 12, (b + 8) % 8, u, v
    e = e
    lift = 0.45 + 0.5 * smoothstep(e, 0, 0.16) - 0.4 * smoothstep(abs(vv), 0.02, 0.0) - 0.16 * smoothstep(abs(uu * 5 - abs(vv) * 5 - floor(uu * 5 - abs(vv) * 5) - 0.5), 0.12, 0.0)
    return smoothstep(e, 0.0, 0.035), 1 + i + 12 * j, lift
t    = lay()
r    = tile_random(t.id, seed=168).value
flow = fbm(freq=9, octaves=6, gain=0.62, seed=434)
d    = fine_detail(id=t.id, size=0.03, specks=0.3, pits=0.25, seed=700)
face = t.height.smoothstep(0.05, 0.45)
shape = 0.25 * t.height + 1.0 * t.lift * face
low  = (1 - cavity(shape, radius=0.012, strength=16)).clamp()
top  = curvature(shape, radius=0.005, strength=8).convex.clamp()
glaze = ramp((0.5 + vary * (r - 0.5) + 0.7 * (r - 0.5)).clamp(), [(0.0, "#33543a"), (0.5, "#5d7d4c"), (1.0, "#8fae8a")]) * (0.8 + 0.4 * d.tone)
glaze = mix(glaze, "#1f2d1e", (low * pooling).clamp(0, 0.85))
glaze = mix(glaze, "#d9cfb8", top * 0.35)
joint = mix("#8d8779", "#b3ac9d", d.tint)
material(relief=0.016, tile_size=0.7, base=surface(albedo=mix(joint, glaze, face),
    roughness=mix(0.9, 0.1 + 0.1 * flow + 0.08 * d.tone, face), height=shape + 0.02 * flow + 0.012 * d.height))
