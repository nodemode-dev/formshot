# Roman floor mosaic, 60 cm across: hand-split cubes of limestone, slate and terracotta that follow a running wave
wavy = 2.6         # how far the pattern swings (0 to 4)
@pixel(units=40, out="height id edge band")
def cubes(x, y):
    wave = wavy * sin(x * 6.2832 / 20)
    v = y + wave * smoothstep(abs((y % 20) - 10), 9, 4)
    j = floor(v)
    u = x + 0.5 * (j % 2) + 0.3 * rnd(j % 40, 3, 5)
    i = floor(u)
    who = 1 + (i % 40) + 40 * ((j + 80) % 40)
    fx, fy = u - i - 0.5, v - j - 0.5
    w = 0.44 - 0.1 * rnd(who, 1, 2)
    hh = 0.45 - 0.08 * rnd(who, 2, 2)
    turn = (rnd(who, 3, 2) - 0.5) * 0.24
    px, py = fx + turn * fy, fy - turn * fx
    e = -box(px, py, w, hh, 0.09) + 0.035 * fbm(x, y, 0.5, 0.5, 7)
    return smoothstep(e, 0, 0.09), who, e, (j + 80) % 20
t    = cubes()
r, s = tile_random(t.id, seed=2).value, tile_random(t.id, seed=3).value
d    = fine_detail(id=t.id, size=0.02, specks=0.4, pits=0.35, seed=4)
line = (3.1 - abs(t.band - 10)).smoothstep(0, 0.02)
core = (1.1 - abs(t.band - 10)).smoothstep(0, 0.02)
field = ramp(r, [(0, "#d6ccb6"), (0.3, "#c5b89e"), (0.6, "#e2dac8"), (0.85, "#b3a68c")], interpolation="constant")
dark = ramp(r, [(0, "#34383c"), (0.5, "#44464a"), (0.8, "#2a2c30")], interpolation="constant")
red  = ramp(r, [(0, "#9b4b34"), (0.5, "#b4684a"), (0.8, "#83402e")], interpolation="constant")
cube = mix(mix(field, dark, line), red, core) * (0.55 + 0.9 * d.tone)
lime = palette(colors=[(0, "#96897a"), (0.5, "#b0a493"), (1, "#7f7467")], size=0.04, speckle=0.4, seed=5)
material(relief=0.006, tile_size=0.6, base=surface(albedo=mix(lime, cube, t.height.smoothstep(0.1, 0.6)),
    roughness=mix(0.93, 0.5 + 0.2 * d.tone + 0.12 * s, t.height), height=0.7 * t.height + 0.25 * s * t.height + 0.08 * d.height))
