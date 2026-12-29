# Puzzle tile, 70 cm across: jigsaw tiles with round knobs lock into each other, sky blue, white and yellow playroom floor
pooling = 0.5      # how dark the glaze lies in the hollows
vary    = 1.0      # how much one tile differs from the next
@pixel(units=6, out="height id lift")
def lay(x, y):
    a, b = floor(x), floor(y)
    e = 9
    i, j = a, b
    for m in range(4):
        ex, ey = (m == 0) - (m == 1), (m == 2) - (m == 3)
        qx, qy = i + 0.5 + 0.5 * ex, j + 0.5 + 0.5 * ey
        s = 1 - 2 * (rnd((i + (m == 0) + 6) % 6, (j + (m == 2) + 6) % 6, 71 + (m > 1)) > 0.5)
        ox, oy = qx + 0.13 * s * (m < 2), qy + 0.13 * s * (m > 1)
        d = hypot(x - ox, y - oy) - 0.115
        out = (x - qx) * ex + (y - qy) * ey
        neck = max(abs((x - qx) * ey + (y - qy) * ex) - 0.06, abs(out * (ex + ey) * s - 0.03) - 0.05)
        d = min(d, neck)
        inward = s * (ex + ey) < 0
        if inward:
            e = min(e, abs(d))
            if d < 0:
                a, b = i + ex, j + ey
        else:
            e = min(e, abs(d))
        if d > 0:
            e = min(e, max(abs(out), 0 - d) + 9 * (neck < 0.0))
    e = e
    lift = 0.7
    return smoothstep(e, 0.012, 0.047), 1 + (a + 6) % 6 + 6 * ((b + 6) % 6), lift
t    = lay()
r    = tile_random(t.id, seed=506).value
flow = fbm(freq=9, octaves=6, gain=0.62, seed=224)
d    = fine_detail(id=t.id, size=0.03, specks=0.3, pits=0.25, seed=846)
face = t.height.smoothstep(0.05, 0.45)
shape = 0.25 * t.height + 1.0 * t.lift * face
low  = (1 - cavity(shape, radius=0.012, strength=16)).clamp()
top  = curvature(shape, radius=0.005, strength=8).convex.clamp()
glaze = ramp((0.5 + vary * (r - 0.5) + 0.7 * (r - 0.5)).clamp(), [(0.0, "#5f97b8"), (0.33, "#d9d6cb"), (0.67, "#d9b04a"), (1.0, "#c9685a")]) * (0.8 + 0.4 * d.tone)
glaze = mix(glaze, "#20262a", (low * pooling).clamp(0, 0.85))
glaze = mix(glaze, "#d9cfb8", top * 0.35)
joint = mix("#8d8779", "#b3ac9d", d.tint)
material(relief=0.008, tile_size=0.7, base=surface(albedo=mix(joint, glaze, face),
    roughness=mix(0.9, 0.12 + 0.1 * flow + 0.08 * d.tone, face), height=shape + 0.02 * flow + 0.012 * d.height))
