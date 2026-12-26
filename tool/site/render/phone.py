"""Studio pictures of the app on a phone, for the website. Needs `bpy` (Blender).

    python tool/site/render/phone.py SCENE OUT.png [--size W H] [--samples N] [--frame T]

The screens are the real captures in docs/site/shots/. The phone is a plain
shape of our own, no maker's model.
"""
import argparse
import math
import pathlib
import sys

import bpy
from mathutils import Euler, Vector

ROOT = pathlib.Path(__file__).resolve().parents[3]
SHOTS = ROOT / "docs/site/shots"
W, H, D = 7.6, 16.1, .82          # centimetres, near a real phone
R, BEZEL = 1.22, .2


def rounded(w, h, r, n=24):
    pts = []
    for cx, cy, a0 in ((w/2-r, h/2-r, 0), (-w/2+r, h/2-r, 90), (-w/2+r, -h/2+r, 180), (w/2-r, -h/2+r, 270)):
        for i in range(n + 1):
            a = math.radians(a0 + 90 * i / n)
            # Slightly squarer than a circle, as phones are.
            c, s = math.cos(a), math.sin(a)
            k = (abs(c) ** 2.35 + abs(s) ** 2.35) ** (-1 / 2.35)
            pts.append((cx + r * c * k, cy + r * s * k))
    return pts


def slab(name, w, h, r, z0, z1, mat, bevel=0.0, seg=6, uv=False):
    pts = rounded(w, h, r)
    n = len(pts)
    verts = [(x, y, z0) for x, y in pts] + [(x, y, z1) for x, y in pts]
    faces = [tuple(range(n))[::-1], tuple(range(n, 2 * n))]
    faces += [(i, (i + 1) % n, n + (i + 1) % n, n + i) for i in range(n)]
    me = bpy.data.meshes.new(name)
    me.from_pydata(verts, [], faces)
    if uv:
        layer = me.uv_layers.new()
        for loop in me.loops:
            v = me.vertices[loop.vertex_index].co
            layer.data[loop.index].uv = (v.x / w + .5, v.y / h + .5)
    ob = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(ob)
    me.materials.append(mat)
    if bevel:
        b = ob.modifiers.new("b", "BEVEL")
        b.width, b.segments, b.limit_method, b.angle_limit = bevel, seg, "ANGLE", math.radians(50)
        for p in me.polygons:
            p.use_smooth = True
        ob.modifiers.new("n", "WEIGHTED_NORMAL").keep_sharp = False
    return ob


def principled(name, **kw):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    for k, v in kw.items():
        b.inputs[k.replace("_", " ")].default_value = v
    return m


def srgb(hexa, a=1):
    c = [int(hexa[i:i+2], 16) / 255 for i in (1, 3, 5)]
    return tuple(x / 12.92 if x <= .04045 else ((x + .055) / 1.055) ** 2.4 for x in c) + (a,)


def screen_mat(path, glare):
    """The capture shows its own colours; the glass over it only adds light."""
    m = bpy.data.materials.new("screen")
    m.use_nodes = True
    t = m.node_tree
    t.nodes.clear()
    tex = t.nodes.new("ShaderNodeTexImage")
    tex.image = bpy.data.images.load(str(path))
    tex.interpolation = "Cubic"
    em = t.nodes.new("ShaderNodeEmission")
    gl = t.nodes.new("ShaderNodeBsdfGlossy")
    gl.inputs["Roughness"].default_value = .04
    gl.inputs["Color"].default_value = (glare, glare, glare, 1)
    add = t.nodes.new("ShaderNodeAddShader")
    out = t.nodes.new("ShaderNodeOutputMaterial")
    t.links.new(tex.outputs["Color"], em.inputs["Color"])
    t.links.new(em.outputs[0], add.inputs[0])
    t.links.new(gl.outputs[0], add.inputs[1])
    t.links.new(add.outputs[0], out.inputs[0])
    return m


def phone(shot, loc=(0, 0, 0), rot=(0, 0, 0), frame="#cbb3bd", scale=1, glare=.04):
    root = bpy.data.objects.new("phone", None)
    bpy.context.collection.objects.link(root)
    metal = principled("metal", Base_Color=srgb(frame), Metallic=1.0, Roughness=.24)
    black = principled("black", Base_Color=(.004, .003, .004, 1), Roughness=.08)
    back = principled("back", Base_Color=srgb(frame), Roughness=.35, Metallic=.2)
    path = next((SHOTS / f"{shot}.{e}" for e in ("png", "webp") if (SHOTS / f"{shot}.{e}").exists()), pathlib.Path(shot))
    sw, sh = W - 2 * BEZEL, H - 2 * BEZEL
    parts = [
        slab("body", W, H, R, -D/2, D/2, metal, .16),
        slab("glass", W - .1, H - .1, R - .05, D/2 - .02, D/2 + .025, black, .02, 3),
        slab("back", W - .16, H - .16, R - .08, -D/2 - .02, -D/2 + .02, back, .02, 3),
        slab("screen", sw, sh, R - BEZEL, D/2 + .02, D/2 + .027, screen_mat(path, glare), uv=True),
        slab("key1", .12, 1.9, .05, -.16, .16, metal, .03, 3),
        slab("key2", .12, 1.1, .05, -.16, .16, metal, .03, 3),
    ]
    parts[4].location = (W/2 + .015, 2.2, 0)
    parts[5].location = (W/2 + .015, 4.3, 0)
    bpy.ops.mesh.primitive_cylinder_add(radius=.15, depth=.01, location=(0, H/2 - .62, D/2 + .03), vertices=48)
    cam = bpy.context.object
    cam.data.materials.append(black)
    parts.append(cam)
    for p in parts:
        p.parent = root
    root.location, root.rotation_euler, root.scale = loc, Euler([math.radians(a) for a in rot]), (scale,) * 3
    return root


def area(loc, target, size, power, color="#ffffff", sy=None):
    d = bpy.data.lights.new("l", "AREA")
    d.shape, d.size, d.size_y, d.energy, d.color = "RECTANGLE", size, sy or size, power, srgb(color)[:3]
    o = bpy.data.objects.new("l", d)
    o.location = loc
    o.rotation_euler = (Vector(target) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
    bpy.context.collection.objects.link(o)
    return o


def camera(loc, target, lens):
    c = bpy.data.cameras.new("c")
    c.lens = lens
    o = bpy.data.objects.new("c", c)
    o.location = loc
    o.rotation_euler = (Vector(target) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
    bpy.context.collection.objects.link(o)
    bpy.context.scene.camera = o


def studio(dark=False, sweep=0):
    """Soft boxes around the phone. Shadows are added by pictures.py."""
    w = bpy.data.worlds.new("w")
    w.use_nodes = True
    w.node_tree.nodes["Background"].inputs[0].default_value = srgb("#2a1420" if dark else "#fbeef2")
    w.node_tree.nodes["Background"].inputs[1].default_value = .5 if dark else .55
    bpy.context.scene.world = w
    if dark:
        area((-40, 4, 2), (0, 0, 0), 16, 26000, "#ffd2e0", 44)
        area((-14 + 30 * sweep, 30, -14), (0, 0, 0), 26, 16000, "#ffe6ee", 6)
        area((36, -4, -10), (0, 0, 0), 8, 14000, "#d6b4f0", 40)
        return
    area((-26, 16, 26), (0, 0, 0), 14, 9000, "#fff6f2", 26)
    area((30, 6, 10), (0, 0, 0), 5, 5200, "#ffe3ec", 30)
    area((0, 34, 8), (0, 0, 0), 30, 5000, "#ffffff", 6)


def ease(t):
    t = min(1, max(0, t))
    return 1 - (1 - t) ** 3


# Where each scene puts the phone: (place, turn, glare, camera, look at, lens).
SCENES = {
    "front": ((0, 0, 0), (0, 0, 0), .0, (0, 0, 90), (0, 0, 0), 150),
    "hero-mid": ((0, 0, 1.6), (0, 0, 0), .03, (0, -1, 60), (0, -.4, 0), 72),
    "hero-left": ((-8.9, -1.5, -2.6), (0, 24, 0), .02, (0, -1, 60), (0, -.4, 0), 72),
    "hero-right": ((8.9, -1.5, -2.6), (0, -24, 0), .008, (0, -1, 60), (0, -.4, 0), 72),
    "left": ((0, 0, 0), (-8, 30, 7), .02, (0, 0, 58), (0, 0, 0), 95),
    "right": ((0, 0, 0), (-8, -30, -7), .012, (0, 0, 58), (0, 0, 0), 95),
    "flat": ((0, 0, 0), (-40, 6, 34), .012, (0, 0, 58), (0, 0, 0), 95),
}


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("scene"); ap.add_argument("out")
    ap.add_argument("--shot", default="home-light")
    ap.add_argument("--size", nargs=2, type=int, default=(900, 1200))
    ap.add_argument("--samples", type=int, default=48)
    ap.add_argument("--frame", type=float, default=1)
    ap.add_argument("--threads", type=int, default=0)
    ap.add_argument("--crop", nargs=4, type=float, help="left right bottom top, 0 to 1")
    a = ap.parse_args(sys.argv[1:])
    bpy.ops.wm.read_factory_settings(use_empty=True)
    s = bpy.context.scene
    if a.scene == "turn":            # one frame of the private phone's film
        k = a.frame * a.frame * (3 - 2 * a.frame)
        studio(True, a.frame)
        phone(a.shot, (0, 0, 0), (-4, 70 - 44 * k, 3), "#d9b3c2", glare=.006)
        camera((0, 0, 58), (0, 0, 0), 112)
    else:
        place, turn, glare, eye, look, lens = SCENES[a.scene]
        studio()
        phone(a.shot, place, turn, scale=.93 if a.scene in ("hero-left", "hero-right") else 1, glare=glare)
        camera(eye, look, lens)
    s.render.engine = "CYCLES"
    s.cycles.samples, s.cycles.use_denoising, s.cycles.max_bounces = a.samples, True, 6
    if a.threads:
        s.render.threads_mode, s.render.threads = "FIXED", a.threads
    if a.crop:
        s.render.use_border = s.render.use_crop_to_border = True
        s.render.border_min_x, s.render.border_max_x, s.render.border_min_y, s.render.border_max_y = a.crop
    s.render.film_transparent = True
    s.view_settings.view_transform = "Standard"
    s.render.resolution_x, s.render.resolution_y = a.size
    s.render.image_settings.file_format, s.render.image_settings.color_mode = "PNG", "RGBA"
    s.render.filepath = str(pathlib.Path(a.out).resolve())
    bpy.ops.render.render(write_still=True)
