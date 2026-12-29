# Soft pastel, 30 cm across: powdery slanted strokes of peach, lilac and leaf green on dark toned paper, grain of the sheet breaking every edge
press = 0.6        # pressure of the hand
tooth = fbm(freq=64, octaves=4, gain=0.8, seed=1801)
z    = warp(fbm(freq=3, octaves=3, gain=0.45, seed=1802), amount=0.08, freq=3, seed=1803)
def lay_(ang, seed):
    return scratches(count=900, length=(0.06, 0.24), width=0.028, width_var=0.5, angle=ang, angle_spread=14, curve=0.15, profile="round", depth=(0.4, 1), seed=seed)
a, b, c, e = lay_(-55, 1804), lay_(-48, 1805), lay_(-60, 1806), lay_(-40, 1807)
def dust(f, m):
    return (f * m * (0.75 + 0.7 * press) + 0.9 * (tooth - 0.5) - 0.24).smoothstep(0, 0.25)
ma   = dust(a, z.smoothstep(0.6, 0.45) + 0.15)
mb   = dust(b, (0.16 - abs(z - 0.5)).smoothstep(0, 0.08))
mc   = dust(c, z.smoothstep(0.48, 0.62) + 0.1)
me   = dust(e, z.smoothstep(0.56, 0.72))
paper = mix("#3c4048", "#565a62", tooth)
col  = mix(paper, mix("#6a5a9a", "#8a78b8", a), ma * 0.9)
col  = mix(col, mix("#5f8f5a", "#8fb878", b), mb * 0.88)
col  = mix(col, mix("#e08a68", "#f0b494", c), mc * 0.9)
col  = mix(col, "#efe0bc", me * 0.85)
material(relief=0.0025, tile_size=0.3, base=surface(albedo=col, roughness=0.94 - 0.04 * tooth, height=0.7 * tooth + 0.12 * (ma + mb + mc + me)))
