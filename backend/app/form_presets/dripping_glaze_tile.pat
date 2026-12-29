# Dripping glaze tile, 60 cm across: thick milk white glaze runs down in heavy drops over a rust brown matt tile, each one different
pooling = 0.35      # how dark the glaze lies in the hollows
vary    = 0.3      # how much one tile differs from the next
@pixel(units=4, out="height id lift run")
def lay(x, y):
    i, j = floor(x), floor(y)
    px, py = x - i - 0.5, y - j - 0.5
    e = 0.5 - max(abs(px), abs(py))
    b = 9
    u = px + 0.5
    for m in range(6):
        c = (m + 0.5) / 6
        l = 0.22 + 0.55 * rnd(m + 7 * i, j, 91)
        w = 0.055 + 0.045 * rnd(m + 7 * i, j, 92)
        v = max(0, py + 0.5 - l)
        b = min(b, hypot(u - c, v) - w - 0.03 * smoothstep(v, 0, 0.02))
    b = min(b, py + 0.5 - 0.24 - 0.03 * sin(u * 37.7 + i))
    run = smoothstep(b, 0.004, -0.008)
    lift = 0.25 + run * (0.35 + 0.4 * smoothstep(b, 0, -0.05) * (0.6 + 0.8 * smoothstep(py, -0.4, 0.3)))
    return smoothstep(e, 0.008, 0.038), 1 + i + 4 * j, lift, run
t    = lay()
r    = tile_random(t.id, seed=800).value
flow = fbm(freq=9, octaves=6, gain=0.62, seed=522)
d    = fine_detail(id=t.id, size=0.03, specks=0.3, pits=0.25, seed=388)
face = t.height.smoothstep(0.05, 0.45)
shape = 0.25 * t.height + 1.0 * t.lift * face
low  = (1 - cavity(shape, radius=0.012, strength=16)).clamp()
top  = curvature(shape, radius=0.005, strength=8).convex.clamp()
glaze = ramp((0.5 + vary * (r - 0.5) + 0.7 * (flow - 0.5)).clamp(), [(0.0, "#5a3224"), (0.5, "#6d3f2c"), (1.0, "#824f38")]) * (0.8 + 0.4 * d.tone)
glaze = mix(glaze, mix("#cfd3cb", "#e3e2d8", flow) * (0.9 + 0.2 * d.tone), t.run)
glaze = mix(glaze, "#3a2219", (low * pooling).clamp(0, 0.85))
glaze = mix(glaze, "#d9cfb8", top * 0.12)
joint = mix("#8d8779", "#b3ac9d", d.tint)
material(relief=0.012, tile_size=0.6, base=surface(albedo=mix(joint, glaze, face),
    roughness=mix(0.9, 0.3 + 0.1 * flow + 0.08 * d.tone, face), height=shape + 0.02 * flow + 0.012 * d.height))
