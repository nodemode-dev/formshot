# Graptolite shale, 15 cm across: black shale scribbled with silver saw-blade fossils, straight, curved and forked like pencil marks

marks = 0.7        # how many fossils
@pixel(units=5, out="on id")
def saw(x, y):
    best, who = 0, 0
    i0, j0 = floor(x), floor(y)
    for m in range(3):
        for n in range(3):
            i, j = i0 + m - 1, j0 + n - 1
            u, v = (i + 10) % 5, (j + 10) % 5
            if rnd(u, v, 909) < 0.9:
                me = 1 + u + 5 * v
                px, py = x - i - 0.5 - 1.0 * (rnd(u, v, 906) - 0.5), y - j - 0.5 - 1.0 * (rnd(u, v, 907) - 0.5)
                an = 6.2832 * rnd(u, v, 908)
                qx, qy = px * cos(an) + py * sin(an), py * cos(an) - px * sin(an)
                l = 0.45 + 0.5 * rnd(u, v, 901)
                w = 0.02 + 0.022 * rnd(u, v, 902)
                bend = 1.2 * (rnd(u, v, 903) - 0.5)
                two = rnd(u, v, 904) > 0.6
                yy = qy - bend * qx * qx
                if two:
                    yy = abs(qy) - 0.45 * abs(qx + l) * (0.3 + rnd(u, v, 905))
                s = qx / 0.05
                tooth = s - floor(s)
                top_ = w * (0.55 + 1.5 * tooth)
                if abs(qx) < l and yy > -w * 0.5 and yy < top_:
                    best, who = 0.6 + 0.4 * smoothstep(abs(yy), 0, w * 0.4), me
    return best, who
s = saw()
own = tile_random(s.id, seed=911).value
worn = fbm(freq=14, octaves=6, gain=0.65, seed=912)
on = s.on * (marks + 0.05 > own) * (worn + 0.25).smoothstep(0.5, 0.62)
leafy = broken_plates(size=0.2, stretch=2, tilt=0, amount=0.35, stray=1, seed=913)
sheet = tile_random(leafy.id, seed=914).value
d = fine_detail(size=0.02, specks=0.35, pits=0.08, seed=915)
shale = mix("#2f3032", "#45464a", 0.5 * sheet + 0.5 * worn)
shale = mix(shale, "#6a5038", 0.4 * worn.smoothstep(0.6, 0.75))
stone = mix(shale, "#b9bcbd", 0.85 * on) * (0.62 + 0.76 * d.tone)
material(relief=0.008, tile_size=0.15, base=surface(albedo=stone, roughness=0.6 + 0.15 * d.tone - 0.3 * on, height=0.4 + 0.3 * leafy.height + 0.08 * d.height + 0.05 * on))
