from app import settings

NAMES = ("full", "standard", "restricted")
HEADER = "x-formshot-mcp-profile"
QUERY = "profile"
SETTING = "agents.mcp_profile"
PATH_KEYS = frozenset({"path", "folder", "out", "project", "file", "config"})
DENIED_PREFIXES = ("file.", "document.", "export.", "import.", "handoff.", "video.", "prefs.")
DENIED = frozenset({"library.save", "library.remove", "template.save", "template.remove", "graph.setup_save", "graph.setup_remove",
                    "studio.capture", "studio.apply_preset", "render.set_device"})
RESTRICTED_REFUSAL = ("The restricted profile does not let a caller choose file paths: {name} is not available here. "
                      "Renders go to the agent output folder through formshot_render.")


class UnknownProfile(ValueError):
    pass


def _stored() -> str:
    stored = settings.read().get(SETTING)
    return stored if stored in NAMES else "standard"


def choose(header: str | None, query: str | None, tab: bool) -> str:
    base = "full" if tab else _stored()
    asked = (header or query or "").strip()
    if not asked:
        return base
    name = asked.lower()
    if name not in NAMES:
        raise UnknownProfile(f"Unknown MCP profile {asked!r}: the profiles are full, standard and restricted")
    return name if NAMES.index(name) >= NAMES.index(base) else base


def schema_paths(entry: dict) -> bool:
    schema = entry.get("inputSchema") if isinstance(entry.get("inputSchema"), dict) else entry.get("args")
    props = schema.get("properties") if isinstance(schema, dict) else None
    return bool(isinstance(props, dict) and PATH_KEYS & set(props))


def read_only(entry: dict) -> bool:
    hints = entry.get("annotations") if isinstance(entry.get("annotations"), dict) else {}
    return bool(hints.get("readOnlyHint") or entry.get("readOnly"))


def hints(entry: dict) -> dict:
    given = entry.get("annotations") if isinstance(entry.get("annotations"), dict) else {}
    reads = read_only(entry)
    flag = lambda key, default: given[key] if isinstance(given.get(key), bool) else default
    return {"readOnlyHint": reads, "destructiveHint": False if reads else flag("destructiveHint", True),
            "idempotentHint": flag("idempotentHint", reads), "openWorldHint": flag("openWorldHint", False)}


def catalogue_tool(entry: dict, profile: str) -> bool:
    if profile == "full":
        return True
    if not read_only(entry):
        return False
    return profile == "standard" or not schema_paths(entry)


def _carries_path(value) -> bool:
    if isinstance(value, dict):
        return any((key in PATH_KEYS and isinstance(item, str)) or _carries_path(item) for key, item in value.items())
    if isinstance(value, list):
        return any(_carries_path(item) for item in value)
    return isinstance(value, str) and value.startswith("ocio:")


def restricted_refusal(name: str, args: dict, entry: dict | None, studio_paths: set[str]) -> str | None:
    if entry is None:
        return f"No command named {name}"
    if name.startswith(DENIED_PREFIXES) or name in DENIED:
        return RESTRICTED_REFUSAL.format(name=name)
    if name == "studio.apply" and isinstance(args.get("preset"), str):
        return None if args["preset"] in studio_paths else "In the restricted profile a studio preset is named by formshot_studio_list's id; use formshot_studio_apply."
    if schema_paths(entry) or _carries_path(args):
        return RESTRICTED_REFUSAL.format(name=name)
    return None
