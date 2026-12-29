# Cell screen facade, 2.4 m across: white cast screen of rounded cells like bone or foam in front of a shadowed wall, thick smooth ribs
thick = 0.45       # how thick the ribs are
dust = 0.3         # rain dust
@pixel(units=8, out="h1 id")
def lay(x, y):
    d, who = cells(x, y, 1.0, 17)
    t = 0.07 + 0.14 * thick
    q = d - t - 0.03 * who
    r = 1 - clamp(d / t, 0, 1)
    return smoothstep(q, 0.03, -0.01) * (0.55 + 0.45 * sqrt(max(1 - (1 - r) ** 2, 0))), 1 + floor(who * 999)
w    = lay()
sm   = w.h1.blur(0.0025)
on   = sm.smoothstep(0.15, 0.5)
soft = fbm(freq=5, octaves=9, gain=0.67, seed=1731)
d    = fine_detail(size=0.02, specks=0.3, pits=0.3, seed=1732)
face = mix("#cfccc3", "#e8e5dc", soft) * (0.72 + 0.56 * d.tone)
face = mix(face, "#8f8776", dust * soft.smoothstep(0.42, 0.75) * 0.9)
back = mix("#3a3f42", "#565b5c", tile_random(w.id, seed=1733).value) * (0.6 + 0.8 * d.tone)
wall = mix(back, face, on)
material(relief=0.075, tile_size=2.4, base=surface(albedo=wall, roughness=mix(0.9, 0.6, on), height=sm + 0.02 * d.height * on))
