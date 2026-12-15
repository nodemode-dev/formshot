"""FormShot's keys through the family's shared store (app/form_secrets.py, CONTRACTS.md C5).

start() runs once when the service starts, before any key is read: it configures the store, then seals the one key an
earlier FormShot kept in plain text (localModelKey in prefs.json, the Chat tab's local model key) under
provider:local, removing the plain copy only after migrate_plain returned. A key that cannot be sealed stays where it
was and is reported when read, never treated as absent."""

from app import form_secrets
from app.agent import config

APP_ID = "formshot"
LEGACY = {"localModelKey": "provider:local"}
SecretsError = form_secrets.SecretsError
_failed: dict[str, str] = {}
_started = {"done": False}


def migrate() -> None:
    _failed.clear()
    prefs = config.load_prefs()
    for pref, name in LEGACY.items():
        value = prefs.get(pref)
        if not isinstance(value, str):
            continue
        if not value.strip():
            config.drop_prefs([pref])
            continue
        try:
            form_secrets.migrate_plain(name, value.strip())
        except SecretsError as err:
            _failed[name] = f"The key kept in plain text in prefs.json could not be sealed, so it was left there: {err}"
            continue
        config.drop_prefs([pref])


def start(android_key=None) -> None:
    form_secrets.configure(APP_ID, config.data_dir(), android_key=android_key)
    _started["done"] = True
    migrate()


def ensure() -> None:
    if _started["done"]:
        return
    if config.android():
        raise SecretsError("the engine was started without its Android data key, so keys cannot be opened")
    start()


def get(name: str) -> str | None:
    ensure()
    value = form_secrets.get(name)
    if value is None and name in _failed:
        raise SecretsError(_failed[name])
    return value or None


def put(name: str, value: str) -> None:
    ensure()
    form_secrets.set(name, value)
    _failed.pop(name, None)


def delete(name: str) -> None:
    ensure()
    form_secrets.delete(name)
    _failed.pop(name, None)


def where() -> dict:
    ensure()
    found = form_secrets.where()
    if found["store"] == "system":
        return {**found, "message": "Keys are kept in this computer's password store."}
    if config.android():
        return {**found, "message": "Keys are kept in an encrypted file in FormShot's own storage, its key held by the Android Keystore."}
    return {**found, "message": "No system password store answers here, so keys are kept in an encrypted file in the FormShot data folder, "
                                "readable only by your account, with its key in your config folder."}
