# Swimming bath stud tile, 60 cm across: round non-slip studs in rows on buff and blue vitrified tiles, water stains between them
pooling = 0.6      # how dark the glaze lies in the hollows
vary    = 0.3      # how much one tile differs from the next
@pixel(units=4, out="height id lift blue")
def lay(x, y):
    i, j = floor(x), floor(y)
    px, py = x - i - 0.5, y - j - 0.5
    e = 0.5 - max(abs(px), abs(py))
    u, v = (px + 0.5) * 6 - floor((px + 0.5) * 6) - 0.5, (py + 0.5) * 6 - floor((py + 0.5) * 6) - 0.5
    lift = 0.2 + 0.7 * smoothstep(hypot(u, v), 0.36, 0.22) * smoothstep(e, 0.02, 0.05)
    blue = 1 * ((i + j) % 4 == 0 or (i - j + 4) % 4 == 0)
    return smoothstep(e, 0.01, 0.04), 1 + i + 4 * j, lift, blue
t    = lay()
r    = tile_random(t.id, seed=454).value
flow = fbm(freq=9, octaves=6, gain=0.62, seed=476)
d    = fine_detail(id=t.id, size=0.03, specks=0.3, pits=0.4, seed=290)
face = t.height.smoothstep(0.05, 0.45)
shape = 0.25 * t.height + 1.0 * t.lift * face
low  = (1 - cavity(shape, radius=0.012, strength=16)).clamp()
top  = curvature(shape, radius=0.005, strength=8).convex.clamp()
glaze = ramp((0.5 + vary * (r - 0.5) + 0.7 * (flow - 0.5)).clamp(), [(0.0, "#b09a72"), (0.5, "#bfaa82"), (1.0, "#ccb991")]) * (0.8 + 0.4 * d.tone)
glaze = mix(glaze, "#355a78" * (0.75 + 0.5 * d.tone), t.blue)
glaze = mix(glaze, "#5d5442", (low * pooling).clamp(0, 0.85))
glaze = mix(glaze, "#d9cfb8", top * 0.3)
joint = mix("#8d8779", "#b3ac9d", d.tint)
material(relief=0.009, tile_size=0.6, base=surface(albedo=mix(joint, glaze, face),
    roughness=mix(0.9, 0.38 + 0.1 * flow + 0.08 * d.tone, face), height=shape + 0.02 * flow + 0.012 * d.height))
