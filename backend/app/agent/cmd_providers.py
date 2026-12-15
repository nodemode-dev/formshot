from app.agent import providers
from app.agent.commands import CommandError, command


def _view() -> dict:
    data, assistant = providers.load()
    return {"providers": data, "assistant": assistant, "keys": providers.key_views(data), "where": providers.where_kept()}


def _guard(fn, *args):
    try:
        return fn(*args)
    except providers.ProviderError as error:
        raise CommandError(str(error)) from None


@command("providers.get", "Providers", description="The language model providers: every preset and your own, which one Chat uses, whether a key is saved "
         "for each (its last four characters only) and where keys are kept. The window only.")
def get() -> dict:
    return _view()


@command("providers.save", "Save Providers", {"value": {"type": "object"}},
         description="Saves the providers list and the chosen one ({active, list}); presets keep their names, your own need a name and an address. The window only.")
def save(value: dict | None = None) -> dict:
    _guard(providers.save, value or {})
    return _view()


@command("providers.key", "Save a Provider Key", {"id": {"type": "string"}, "key": {"type": "string"}},
         description="Saves a provider's key in the system's password store or the sealed key file; an empty key removes it. The window only.")
def key(id: str = "", key: str = "") -> dict:
    if key.strip():
        _guard(providers.key_set, id, key)
    else:
        _guard(providers.key_clear, id)
    return _view()


@command("providers.models", "Provider Models", {"id": {"type": "string"}},
         description="Asks a provider for its models (GET /models) with its saved address and key. The window only.")
def models(id: str = "") -> dict:
    data, _ = providers.load()
    found = providers.find(data, id)
    if found is None:
        raise CommandError(f"No provider {id!r}", 404)
    return {"id": id, "models": [m["id"] for m in _guard(providers.models, found)]}


@command("providers.assistant", "Chat Through a Provider", {"enabled": {"type": "boolean"}},
         description="Turns on or off Chat's answers through the chosen provider (off: Claude Code answers). The window only.")
def assistant(enabled: bool = False) -> dict:
    providers.set_assistant(enabled)
    return _view()
