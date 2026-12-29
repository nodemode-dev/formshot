# Star and cross tiles, 80 cm across: eight-point stars in lustre blue between turquoise crosses, deep joints
polish = 0.7       # gloss of the glaze
@pixel(units=6, out="height kind id r")
def star_cross(x, y):
    px, py = x - floor(x) - 0.5, y - floor(y) - 0.5
    ax, ay = abs(px), abs(py)
    sq = max(ax, ay) - 0.354
    di = (ax + ay) * 0.7071 - 0.354
    s = min(sq, di)
    e = abs(s) - 0.02
    cx, cy = floor(x), floor(y)
    if s > 0:
        cx, cy = floor(x + 0.5) % 6, floor(y + 0.5) % 6
        return smoothstep(e, 0, 0.03), 1, 101 + cx + 6 * cy, hypot(ax - 0.5, ay - 0.5)
    return smoothstep(e, 0, 0.03), 0, 1 + cx + 6 * cy, hypot(ax, ay)
t    = star_cross()
r    = tile_random(t.id, seed=2).value
pool = fbm(freq=14, octaves=6, gain=0.62, seed=3)
d    = fine_detail(id=t.id, size=0.025, specks=0.35, pits=0.25, seed=4)
star = ramp(0.5 * r + 0.5 * pool, [(0, "#14295c"), (0.5, "#24458c"), (1, "#4a6db5")])
star = mix(star, "#d9b36a", (0.13 - t.r).smoothstep(0, 0.012))
cross = ramp(0.5 * r + 0.5 * pool, [(0, "#1f7f86"), (0.5, "#3aa3a3"), (1, "#8fcfc3")])
face = t.height.smoothstep(0.05, 0.4)
glaze = mix(star, cross, t.kind) * (0.75 + 0.5 * d.tone)
grout = mix("#6f675b", "#968d7f", fbm(freq=110, octaves=4, gain=0.85, seed=5))
material(relief=0.007, tile_size=0.8, base=surface(albedo=mix(grout, glaze, face),
    roughness=mix(0.92, 0.55 - 0.46 * polish + 0.14 * pool, face), height=0.8 * t.height + 0.1 * r * face + 0.06 * pool))
