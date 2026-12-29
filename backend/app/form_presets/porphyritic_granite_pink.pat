# Porphyritic granite, 50 cm across: big pink feldspar blocks with straight sides and pale growth lines, strewn in fine black and white grain

pinkness = 0.7     # pink of the large crystals
zones = 4          # growth lines in a crystal (1 to 8)
@pixel(units=6, out="side id half")
def blocks(x, y):
    top, dd, who, hh = -1, 1, 0, 0
    i0, j0 = floor(x), floor(y)
    for m in range(3):
        for n in range(3):
            i, j = i0 + m - 1, j0 + n - 1
            u, v = (i + 12) % 6, (j + 12) % 6
            if rnd(u, v, 58) < 0.8:
                me = 1 + u + 6 * v
                px, py = x - i - 0.5 - 1.0 * (rnd(u, v, 55) - 0.5), y - j - 0.5 - 1.0 * (rnd(u, v, 56) - 0.5)
                an = 6.2832 * rnd(u, v, 57)
                qx, qy = px * cos(an) + py * sin(an), py * cos(an) - px * sin(an)
                w, l = 0.12 + 0.14 * rnd(u, v, 51), 0.26 + 0.3 * rnd(u, v, 52)
                e = box(qx, qy, l, w, 0.03) + 0.035 * fbm(x, y, 0.15, 0.15, 53, 4)
                if e < 0 and rnd(u, v, 54) > top:
                    top, dd, who, hh = rnd(u, v, 54), e / w, me, qy > 0.01
    return dd, who, hh
bedw = worley(scale=90, bend=0.5, seed=61)
bed = ramp(tile_random(bedw.id, seed=62).value, [(0, "#dcd7cf"), (0.4, "#b9b5af"), (0.62, "#2c2b2b"), (0.84, "#8f8c8a")], interpolation="constant")
b = blocks()
d = fine_detail(size=0.01, specks=0.5, pits=0.05, seed=63)
zone = (0.5 + 0.5 * sin(b.side * 6.2832 * zones)).pow(3)
own = tile_random(b.id, seed=64).value
pink = mix("#cdbfb2", mix("#b97462", "#d39c88", own), pinkness) * (0.85 + 0.2 * b.half)
pink = mix(pink, "#ead9cc", 0.45 * zone)
cut = (b.side + 0.02 < 0) * 1.0
stone = mix(bed, pink, cut) * (0.6 + 0.8 * d.tone)
material(relief=0.0005, tile_size=0.5, base=surface(albedo=stone, roughness=0.12 + 0.12 * d.tone, height=0.5 + 0.1 * d.height + 0.03 * own * cut))
