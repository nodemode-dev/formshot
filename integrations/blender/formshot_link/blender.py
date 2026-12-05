"""The Blender side of the live link: scene reading, operators, the panel, the handlers and the timer."""

import array
import json
import os
import time
import uuid

import bpy
from bpy.app.handlers import persistent
from bpy.props import BoolProperty, EnumProperty, StringProperty

from . import channel as fs_channel
from . import sync as fs_sync

KEY_PROP = "formshot_link_key"
ELIGIBLE = {"MESH", "CURVE", "SURFACE", "META", "FONT"}
IDLE_SECONDS = 0.25
CAMERA_SECONDS = 0.05
TICK_SECONDS = 0.05
VIEWPORT_SENSOR_MM = 72.0
ADDON_VERSION = (0, 13, 0)
NO_INSTANCE = 0x7FFFFFFF


class Link:
    channel = None
    builder = None
    status = "Not connected"
    group = None
    pending = False
    last_change = 0.0
    inflight = 0
    camera_sig = None
    last_camera = 0.0
    dirty = set()
    dirty_all = False
    redraw = False
    timer = False


def client_name():
    return "formshot_link %s (Blender %s)" % (".".join(str(v) for v in ADDON_VERSION), bpy.app.version_string)


def set_status(text):
    Link.status = text
    Link.redraw = True


def source_name(scene):
    custom = scene.formshot_link_source.strip()
    if custom:
        return custom
    path = bpy.data.filepath
    stem = os.path.splitext(os.path.basename(path))[0] if path else "untitled"
    return "blender:%s" % stem


def connected():
    return Link.channel is not None and Link.channel.connected


def _on_closed(reason):
    Link.inflight = 0
    set_status(reason or "Disconnected")


def connect(scene):
    disconnect()
    info = fs_channel.read_discovery()
    channel = fs_channel.Channel(info, on_closed=_on_closed).connect()
    try:
        hello = channel.call("hello", {"client": client_name(), "capabilities": ["link"]}, timeout=5.0)
        if "link" not in (hello or {}).get("capabilities", []):
            raise fs_channel.ChannelError("no_link", "This FormShot has no live link")
        source = source_name(scene)
        linked = channel.call("link.hello", {"source": source, "client": client_name(), "protocol": 1}, timeout=5.0)
    except Exception:
        channel.close("Connection refused")
        raise
    Link.channel = channel
    Link.builder = fs_sync.SyncBuilder(source)
    Link.group = (linked or {}).get("group")
    Link.inflight = 0
    Link.camera_sig = None
    Link.dirty.clear()
    Link.dirty_all = False
    set_status("Connected to FormShot %s%s" % (hello.get("version", ""), " (headless)" if hello.get("headless") else ""))
    ensure_timer()


def disconnect():
    channel, Link.channel = Link.channel, None
    Link.builder = None
    Link.inflight = 0
    if channel is not None:
        channel.close("Disconnected")
    set_status("Not connected")


def assign_keys(view_layer):
    owners = [o for o in view_layer.objects if o is not None and (o.type in ELIGIBLE or o.is_instancer)]
    by_key = {}
    for obj in owners:
        key = obj.get(KEY_PROP) if obj.library is None else None
        by_key.setdefault(key, []).append(obj)
    keys = {}
    for key, objects in by_key.items():
        if key and len(objects) > 1:
            known = Link.builder.known_name(key) if Link.builder else None
            objects.sort(key=lambda o: o.name != known)
        for position, obj in enumerate(objects):
            if obj.library is not None or obj.override_library is not None and not obj.is_editable:
                keys[obj.name_full] = "lib:" + obj.name_full
                continue
            if not key or position > 0:
                obj[KEY_PROP] = uuid.uuid4().hex
            keys[obj.name_full] = obj[KEY_PROP]
    return keys


def matrix_rows(matrix):
    return [list(row) for row in matrix]


def principled(material):
    tree = material.node_tree if material.use_nodes else None
    if tree is None:
        return None
    output = next((n for n in tree.nodes if n.type == "OUTPUT_MATERIAL" and n.is_active_output), None)
    if output is not None and output.inputs["Surface"].is_linked:
        node = output.inputs["Surface"].links[0].from_node
        if node.type == "BSDF_PRINCIPLED":
            return node
    return next((n for n in tree.nodes if n.type == "BSDF_PRINCIPLED"), None)


def _input(node, *names):
    for name in names:
        socket = node.inputs.get(name)
        if socket is not None:
            return socket
    return None


def material_info(material):
    if material is None:
        return None
    info = {
        "name": material.name,
        "base_color": list(material.diffuse_color[:3]),
        "metallic": material.metallic,
        "roughness": material.roughness,
        "opacity": material.diffuse_color[3],
    }
    node = principled(material)
    if node is None:
        return info
    base = _input(node, "Base Color")
    if base is not None and not base.is_linked:
        info["base_color"] = list(base.default_value[:3])
    for field, names in (("metallic", ("Metallic",)), ("roughness", ("Roughness",)), ("opacity", ("Alpha",))):
        socket = _input(node, *names)
        if socket is not None and not socket.is_linked:
            info[field] = socket.default_value
    colour = _input(node, "Emission Color", "Emission")
    strength = _input(node, "Emission Strength")
    if colour is not None and not colour.is_linked:
        scale = strength.default_value if strength is not None else 1.0
        info["emission"] = [c * scale for c in colour.default_value[:3]]
    return info


def metadata_of(obj):
    out = {}
    for name in obj.keys():
        if name == KEY_PROP or name.startswith(("_", "link.", "source.")):
            continue
        value = obj[name]
        if isinstance(value, (str, int, float, bool)):
            out[name] = str(value)
            continue
        try:
            out[name] = json.dumps(value.to_dict() if hasattr(value, "to_dict") else list(value))
        except (TypeError, ValueError):
            out[name] = str(value)
    return out


def mesh_of(obj_eval):
    try:
        mesh = obj_eval.to_mesh()
    except RuntimeError:
        return None
    if mesh is None:
        return None
    try:
        mesh.calc_loop_triangles()
        vertices, corners, triangles = len(mesh.vertices), len(mesh.loops), len(mesh.loop_triangles)
        if triangles == 0:
            return None
        co = array.array("f", bytes(4 * vertices * 3))
        mesh.vertices.foreach_get("co", co)
        corner_vertex = array.array("i", bytes(4 * corners))
        mesh.loops.foreach_get("vertex_index", corner_vertex)
        points = list(zip(co[0::3], co[1::3], co[2::3]))
        positions = array.array("f", [c for i in corner_vertex for c in points[i]])
        normals = array.array("f", bytes(4 * corners * 3))
        mesh.corner_normals.foreach_get("vector", normals)
        uvs = None
        layer = mesh.uv_layers.active
        if layer is not None:
            uvs = array.array("f", bytes(4 * corners * 2))
            layer.data.foreach_get("uv", uvs)
        indices = array.array("i", bytes(4 * triangles * 3))
        mesh.loop_triangles.foreach_get("loops", indices)
        slots = array.array("i", bytes(4 * triangles))
        mesh.loop_triangles.foreach_get("material_index", slots)
        return fs_sync.Mesh(positions, normals, uvs, indices, slots)
    finally:
        obj_eval.to_mesh_clear()


def collect(context, selected_only=False, force_mesh=False, only_known=False):
    keys = assign_keys(context.view_layer)
    depsgraph = context.evaluated_depsgraph_get()
    unit_scale = context.scene.unit_settings.scale_length or 1.0
    selected = {o.name_full for o in context.selected_objects} if selected_only else None
    builder = Link.builder
    parts, present, cache = [], [], {}
    for inst in depsgraph.object_instances:
        obj = inst.instance_object if inst.is_instance else inst.object
        if obj is None or obj.type not in ELIGIBLE:
            continue
        owner = (inst.parent if inst.is_instance else inst.object).original
        owner_key = keys.get(owner.name_full)
        if owner_key is None or inst.is_instance and obj.original == owner:
            continue
        if inst.is_instance:
            key = "%s:%s" % (owner_key, ".".join(str(i) for i in inst.persistent_id if i != NO_INSTANCE))
            name = "%s %s" % (owner.name, obj.original.name)
            parent = owner_key
        else:
            key = owner_key
            name = owner.name
            parent = keys.get(owner.parent.name_full) if owner.parent is not None else None
        present.append(key)
        if selected is not None and owner.name_full not in selected:
            continue
        if only_known and key not in builder.object_keys:
            continue
        needs_mesh = force_mesh or Link.dirty_all or owner_key in Link.dirty or key not in builder.object_keys
        mesh, materials = None, []
        if needs_mesh:
            cache_key = obj.original.name_full if inst.is_instance else None
            if cache_key is not None and cache_key in cache:
                mesh, materials = cache[cache_key]
            else:
                mesh = mesh_of(obj)
                materials = [material_info(slot.material) for slot in obj.material_slots]
                if cache_key is not None:
                    cache[cache_key] = (mesh, materials)
            if mesh is None:
                continue
        matrix = fs_sync.convert_matrix(matrix_rows(inst.matrix_world), unit_scale)
        parts.append(fs_sync.Part(key, name, matrix, parent, mesh, materials, metadata_of(owner)))
    return parts, present


def _sync_reply(count, hidden):
    def reply(result, error):
        Link.inflight = max(0, Link.inflight - 1)
        if error is not None:
            if Link.builder is not None:
                Link.builder.reset()
            set_status("Sync refused: %s" % error.get("message", error.get("code", "error")))
            return
        if isinstance(result, dict) and result.get("group") is not None:
            Link.group = result.get("group")
        text = "Synced %d part%s" % (count, "" if count == 1 else "s")
        set_status(text + (", hid %d" % hidden if hidden else ""))
    return reply


def send(context, label, selected_only=False, complete=False, only_known=False, extract_all=False):
    parts, present = collect(context, selected_only, force_mesh=extract_all, only_known=only_known)
    if not selected_only:
        Link.dirty.clear()
        Link.dirty_all = False
    message = Link.builder.build(parts, label, complete=complete, present=None if selected_only else present)
    if message is None:
        return 0
    try:
        Link.channel.request("link.sync", message, _sync_reply(len(message["upserts"]), len(message["deletes"])))
    except fs_channel.ChannelError as exc:
        Link.builder.reset()
        set_status(exc.message)
        return -1
    Link.inflight += 1
    return len(message["upserts"])


def find_view3d():
    for window in bpy.context.window_manager.windows:
        for area in window.screen.areas:
            if area.type == "VIEW_3D":
                return area.spaces.active
    return None


def camera_state(context):
    scene = context.scene
    unit_scale = scene.unit_settings.scale_length or 1.0
    wm = context.window_manager
    space = find_view3d() if wm.formshot_link_camera_source == "VIEW" else None
    region = space.region_3d if space is not None else None
    if region is not None and region.view_perspective != "CAMERA":
        rows = matrix_rows(region.view_matrix.inverted())
        return fs_sync.camera_message(Link.builder.source, rows, space.lens, VIEWPORT_SENSOR_MM,
                                      unit_scale, region.view_distance)
    camera = scene.camera
    if camera is None or camera.type != "CAMERA":
        return None
    data = camera.data
    render = scene.render
    aspect = (render.resolution_x * render.pixel_aspect_x) / max(1e-6, render.resolution_y * render.pixel_aspect_y)
    sensor = data.sensor_width
    if data.sensor_fit == "VERTICAL":
        sensor = data.sensor_height * aspect
    elif data.sensor_fit == "AUTO" and aspect < 1.0:
        sensor = data.sensor_width * aspect
    distance = data.dof.focus_distance if data.dof.focus_distance > 0 else 1.0
    rows = matrix_rows(camera.matrix_world)
    return fs_sync.camera_message(Link.builder.source, rows, data.lens, sensor, unit_scale, distance)


def mirror_camera(context, force=False):
    message = camera_state(context)
    if message is None:
        return False
    signature = json.dumps(message, sort_keys=True)
    if signature == Link.camera_sig and not force:
        return False
    Link.camera_sig = signature

    def reply(result, error):
        if error is not None:
            set_status("Camera refused: %s" % error.get("message", error.get("code", "error")))

    try:
        Link.channel.request("link.camera", message, reply)
    except fs_channel.ChannelError as exc:
        set_status(exc.message)
        return False
    return True


def auto_sync(context):
    only_known = context.window_manager.formshot_link_scope == "SENT"
    return send(context, "Auto sync", only_known=only_known)


def tick():
    if not connected():
        Link.timer = False
        _redraw()
        return None
    context = bpy.context
    wm = context.window_manager
    now = time.monotonic()
    try:
        if Link.pending and wm.formshot_link_auto and Link.inflight == 0 and now - Link.last_change >= IDLE_SECONDS:
            Link.pending = False
            auto_sync(context)
        if wm.formshot_link_camera and now - Link.last_camera >= CAMERA_SECONDS:
            Link.last_camera = now
            mirror_camera(context)
    except fs_channel.ChannelError as exc:
        set_status(exc.message)
    _redraw()
    return TICK_SECONDS


def _redraw():
    if not Link.redraw:
        return
    Link.redraw = False
    for window in bpy.context.window_manager.windows:
        for area in window.screen.areas:
            if area.type == "VIEW_3D":
                area.tag_redraw()


def ensure_timer():
    if not Link.timer:
        Link.timer = True
        bpy.app.timers.register(tick, first_interval=TICK_SECONDS, persistent=True)


@persistent
def on_depsgraph_update(scene, depsgraph):
    if not connected():
        return
    for update in depsgraph.updates:
        original = update.id.original
        if isinstance(original, bpy.types.Object):
            key = original.get(KEY_PROP)
            if update.is_updated_geometry:
                if key:
                    Link.dirty.add(key)
                else:
                    Link.dirty_all = True
        elif update.is_updated_geometry and not isinstance(original, (bpy.types.Material, bpy.types.World)):
            Link.dirty_all = True
    Link.pending = True
    Link.last_change = time.monotonic()


@persistent
def on_load_post(*_args):
    if not connected():
        return
    source = source_name(bpy.context.scene)
    Link.builder = fs_sync.SyncBuilder(source)
    Link.camera_sig = None
    try:
        Link.channel.request("link.hello", {"source": source, "client": client_name(), "protocol": 1})
    except fs_channel.ChannelError as exc:
        set_status(exc.message)


class FORMSHOT_OT_link_connect(bpy.types.Operator):
    bl_idname = "formshot_link.connect"
    bl_label = "Connect"
    bl_description = "Connect to FormShot running on this computer"

    def execute(self, context):
        try:
            connect(context.scene)
        except fs_channel.ChannelError as exc:
            set_status(exc.message)
            self.report({"ERROR"}, exc.message)
            return {"CANCELLED"}
        if context.window_manager.formshot_link_camera:
            mirror_camera(context, force=True)
        return {"FINISHED"}


class FORMSHOT_OT_link_disconnect(bpy.types.Operator):
    bl_idname = "formshot_link.disconnect"
    bl_label = "Disconnect"
    bl_description = "Close the connection to FormShot; the parts stay in FormShot"

    def execute(self, context):
        disconnect()
        return {"FINISHED"}


class FORMSHOT_OT_link_send(bpy.types.Operator):
    bl_idname = "formshot_link.send"
    bl_label = "Send"
    bl_description = "Send meshes, placement and first materials to FormShot as one undo step"

    selected_only: BoolProperty(name="Selected Only", default=False)

    def execute(self, context):
        if not connected():
            try:
                connect(context.scene)
            except fs_channel.ChannelError as exc:
                set_status(exc.message)
                self.report({"ERROR"}, exc.message)
                return {"CANCELLED"}
        label = "Send Selected" if self.selected_only else "Send All"
        count = send(context, label, selected_only=self.selected_only, complete=not self.selected_only,
                     extract_all=True)
        if count < 0:
            self.report({"ERROR"}, Link.status)
            return {"CANCELLED"}
        set_status("Sending %d part%s" % (count, "" if count == 1 else "s") if count else "Nothing changed since the last send")
        return {"FINISHED"}


class FORMSHOT_PT_link(bpy.types.Panel):
    bl_idname = "FORMSHOT_PT_link"
    bl_label = "FormShot Link"
    bl_space_type = "VIEW_3D"
    bl_region_type = "UI"
    bl_category = "FormShot"

    def draw(self, context):
        layout = self.layout
        wm = context.window_manager
        layout.label(text=Link.status)
        row = layout.row(align=True)
        if connected():
            row.operator(FORMSHOT_OT_link_disconnect.bl_idname)
        else:
            row.operator(FORMSHOT_OT_link_connect.bl_idname)
        col = layout.column(align=True)
        col.operator(FORMSHOT_OT_link_send.bl_idname, text="Send All").selected_only = False
        col.operator(FORMSHOT_OT_link_send.bl_idname, text="Send Selected").selected_only = True
        col = layout.column()
        col.prop(wm, "formshot_link_auto")
        sub = col.row()
        sub.enabled = wm.formshot_link_auto
        sub.prop(wm, "formshot_link_scope", expand=True)
        col.prop(wm, "formshot_link_camera")
        sub = col.row()
        sub.enabled = wm.formshot_link_camera
        sub.prop(wm, "formshot_link_camera_source", expand=True)
        layout.prop(context.scene, "formshot_link_source")


def _on_auto(self, context):
    if self.formshot_link_auto and connected():
        Link.dirty_all = True
        Link.pending = True
        Link.last_change = time.monotonic()


def _on_camera(self, context):
    Link.camera_sig = None


CLASSES = (FORMSHOT_OT_link_connect, FORMSHOT_OT_link_disconnect, FORMSHOT_OT_link_send, FORMSHOT_PT_link)


def register():
    for cls in CLASSES:
        bpy.utils.register_class(cls)
    wm = bpy.types.WindowManager
    wm.formshot_link_auto = BoolProperty(
        name="Auto Sync", default=False, update=_on_auto,
        description="Send changes to FormShot after a quarter second without edits")
    wm.formshot_link_scope = EnumProperty(
        name="Scope", default="SCENE",
        items=(("SCENE", "Scene", "Keep every visible object in step, new ones included"),
               ("SENT", "Sent", "Keep only objects already sent in step")))
    wm.formshot_link_camera = BoolProperty(
        name="Mirror Camera", default=False, update=_on_camera,
        description="Drive FormShot's active camera from Blender")
    wm.formshot_link_camera_source = EnumProperty(
        name="Camera", default="SCENE", update=_on_camera,
        items=(("SCENE", "Scene Camera", "Follow the scene's active camera"),
               ("VIEW", "Viewport", "Follow the 3D viewport's view")))
    bpy.types.Scene.formshot_link_source = StringProperty(
        name="Source", default="",
        description="Name of this link in FormShot; empty uses the file name")
    bpy.app.handlers.depsgraph_update_post.append(on_depsgraph_update)
    bpy.app.handlers.load_post.append(on_load_post)


def unregister():
    disconnect()
    if bpy.app.timers.is_registered(tick):
        bpy.app.timers.unregister(tick)
    Link.timer = False
    for handlers, fn in ((bpy.app.handlers.depsgraph_update_post, on_depsgraph_update),
                         (bpy.app.handlers.load_post, on_load_post)):
        if fn in handlers:
            handlers.remove(fn)
    del bpy.types.Scene.formshot_link_source
    wm = bpy.types.WindowManager
    for name in ("formshot_link_camera_source", "formshot_link_camera", "formshot_link_scope", "formshot_link_auto"):
        delattr(wm, name)
    for cls in reversed(CLASSES):
        bpy.utils.unregister_class(cls)
