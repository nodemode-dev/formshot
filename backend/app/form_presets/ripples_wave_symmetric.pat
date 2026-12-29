# Wave ripples, 1.1 m across: even sharp-crested ripples of the sea bed that fork like tuning forks, shell crumbs in the troughs
@pixel(units=1, out="ph a")
def rip(x, y):
    c, s = 0, 0
    b = 1.5 * noise(x, y, 0.333, 0.333, 11)
    for i, j, w, p in ((0, 13, 1, 0.1), (1, 12, 0.55, 0.4), (-1, 14, 0.6, 0.7), (2, 13, 0.3, 0.2)):
        q = 6.28318 * (i * x + j * y + p) + b
        c += w * cos(q)
        s += w * sin(q)
    return atan2(s, c) / 6.28318 + 0.5, hypot(c, s)
steep = 0.6        # height of the crests
r    = rip()
c    = 1 - abs(r.ph * 2 - 1)
crest = c.pow(1.5) * r.a.smoothstep(0.1, 0.6)
slow = fbm(freq=4, octaves=5, gain=0.5, seed=12)
sand = fbm(freq=128, octaves=5, gain=1.0, seed=13)
sh   = scatter(density=1 - crest.smoothstep(0.1, 0.4), count=900, shape="chip", size=0.009, scale=(0.2, 1), seed=14)
q    = tile_random(sh.id, seed=15).value
on   = sh.height.smoothstep(0.15, 0.4)
col  = mix(palette(colors=[(0, "#a08d6c"), (0.5, "#b5a27f"), (1, "#8f7c5d")], size=0.2, seed=16), "#d3c4a4", crest * 0.7) * (0.65 + 0.6 * sand)
material(relief=0.045, tile_size=1.1, base=surface(albedo=mix(col, ramp(q, ["#e9e2d4", "#b9a08a", "#6f625a", "#d8b9a2"]), on), roughness=0.88, height=steep * crest + 0.2 * slow + 0.08 * sh.height + 0.03 * sand))
