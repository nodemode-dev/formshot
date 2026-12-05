"""FormShot Link: keep a FormShot scene in step with Blender through FormShot's local scripting channel."""

bl_info = {
    "name": "FormShot Link",
    "author": "nodemode-ai",
    "version": (0, 13, 0),
    "blender": (4, 2, 0),
    "location": "3D Viewport > Sidebar > FormShot",
    "description": "Send meshes, placement, first materials and the camera to FormShot running on this computer",
    "doc_url": "https://github.com/nodemode-dev/formshot/tree/main/integrations/blender",
    "category": "Import-Export",
}


def register():
    from . import blender

    blender.register()


def unregister():
    from . import blender

    blender.unregister()
