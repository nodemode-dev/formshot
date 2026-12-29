# Sawn stone, 80 cm across: block fresh from the big saw: wide sweeping arcs over the face, some deeper, with pale stone flour in them

marks = 0.6        # depth of the saw marks
@pixel(units=8, out="arc deep")
def saw(x, y):
    px = x - 4
    s = y - 0.075 * px * px * 1.0 + 0.012 * noise(x, y, 0.3, 0.3, 1371)
    fine_ = noise(3.1, s, 8, 0.045, 1372)
    big = noise(5.7, s, 8, 0.4, 1373)
    n = floor(s / 0.8)
    f = s / 0.8 - n
    u = (n + 40) % 10
    step = rnd(u, 0, 1374)
    return 0.5 + 0.35 * fine_ + 0.2 * big, step * smoothstep(f, 0, 0.03) + rnd((u + 9) % 10, 0, 1374) * (1 - smoothstep(f, 0, 0.03))
s = saw()
d = fine_detail(size=0.02, specks=0.4, pits=0.08, seed=1376)
rock_ = palette(colors=[(0, "#7d8470"), (0.45, "#8f957f"), (0.75, "#6c7363"), (0.93, "#9c957a")], size=0.35, seed=1377) * (0.58 + 0.84 * d.tone)
vein = fbm(freq=4, octaves=8, gain=0.6, mode="ridged", seed=1378).smoothstep(0.75, 1)
stone = mix(rock_, "#c3c3b3", 0.5 * vein)
stone = mix(stone, "#dddccf", marks * 0.55 * (0.5 - s.arc).smoothstep(0, 0.25))
material(relief=0.006, tile_size=0.8, base=surface(albedo=stone, roughness=0.62 + 0.16 * s.arc + 0.1 * d.tone, height=0.3 + marks * (0.5 * s.arc + 0.4 * s.deep) + 0.06 * d.height))
