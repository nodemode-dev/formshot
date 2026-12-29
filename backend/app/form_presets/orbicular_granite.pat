# Orbicular granite, 60 cm across: round orbs of dark and pale shells grown about granite cores, set in coarse grey crystals

shells = 6         # shells round each core (3 to 10)
dark = 0.7         # how dark the mica shells are
@pixel(units=4, out="z id th")
def orbs(x, y):
    best, who, tt = 9, 0, 0
    i0, j0 = floor(x), floor(y)
    for m in range(3):
        for n in range(3):
            i, j = i0 + m - 1, j0 + n - 1
            u, v = (i + 8) % 4, (j + 8) % 4
            me = 1 + u + 4 * v
            px, py = x - i - 0.5 - 0.7 * (rnd(u, v, 14) - 0.5), y - j - 0.5 - 0.7 * (rnd(u, v, 15) - 0.5)
            an = 6.2832 * rnd(u, v, 16)
            qx, qy = px * cos(an) + py * sin(an), py * cos(an) - px * sin(an)
            r = hypot(px, py * (1 + 0.3 * rnd(u, v, 31))) + 0.07 * fbm(x, y, 0.5, 0.5, 32, 4)
            z = r / (0.36 + 0.24 * rnd(u, v, 33))
            if z < best:
                best, who, tt = z, me, atan2(py, px)
    return best, who, tt
bedw = worley(scale=46, bend=0.5, seed=41)
bed = ramp(tile_random(bedw.id, seed=42).value, [(0, "#c9c4bc"), (0.4, "#a8a39c"), (0.6, "#33312f"), (0.78, "#d8cfc4"), (0.92, "#8c7f74")], interpolation="constant")
o = orbs()
d = fine_detail(size=0.012, specks=0.5, pits=0.05, seed=43)
turn = 0.5 + 0.5 * sin(o.z * 6.2832 * shells + 5 * tile_random(o.id, seed=44).value)
ray = 0.5 + 0.5 * sin(o.th * 60 + 9 * fbm(freq=20, octaves=4, seed=45))
shell = mix(ramp(turn, [(0, "#2b2927"), (0.45, "#6f6861"), (0.7, "#b9afa4"), (1, "#d9d1c6")]), "#b4aaa0", 1 - dark) * (0.8 + 0.3 * ray)
inside = (1 - o.z).smoothstep(0, 0.03)
skin = inside * (o.z - 0.38).smoothstep(0, 0.05)
stone = mix(bed, shell, skin) * (0.62 + 0.76 * d.tone)
material(relief=0.0005, tile_size=0.6, base=surface(albedo=stone, roughness=0.13 + 0.12 * d.tone + 0.05 * turn * skin, height=0.5 + 0.1 * d.height))
