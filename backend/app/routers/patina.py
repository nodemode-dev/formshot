"""The FormMaterials routes in FormShot: the family's router with FormShot's window key, Android sentence and event stream."""

from app import android, form_patina_routes, window_key
from app.agent import events


def unavailable() -> str:
    return android.DOWNLOADS.format(what="FormMaterials") if android.on() else ""


router = form_patina_routes.make_router(window_key.require, unavailable, lambda job: events.publish("patina.job", **job))
