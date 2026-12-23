"""FormShot's keys through the family's shared store (app/form_secrets.py, CONTRACTS.md C5).

start() runs once when the service starts, before any key is read: it configures the store, then seals the one key an
earlier FormShot kept in plain text (localModelKey in prefs.json, the Chat tab's local model key) under
provider:local, removing the plain copy only after migrate_plain returned. A key that cannot be sealed stays where it
was and is reported when read, never treated as absent."""

from app import form_secrets, key_index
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
            key_index.get(name)
        except SecretsError as err:
            _failed[name] = f"The key kept in plain text in prefs.json could not be sealed, so it was left there: {err}"
            continue
        config.drop_prefs([pref])


def start(android_key=None) -> None:
    form_secrets.configure(APP_ID, config.data_dir(), android_key=android_key)
    key_index._held.clear()
    key_index._asked["once"] = False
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
    value = key_index.get(name)
    if value is None and name in _failed:
        raise SecretsError(_failed[name])
    return value or None


def summary(name: str) -> tuple[bool, str]:
    ensure()
    present, last4 = key_index.summary(name)
    if not present and name in _failed:
        raise SecretsError(_failed[name])
    return present, last4


def put(name: str, value: str) -> None:
    ensure()
    key_index.put(name, value)
    _failed.pop(name, None)


def delete(name: str) -> None:
    ensure()
    key_index.delete(name)
    _failed.pop(name, None)


def where() -> dict:
    ensure()
    if config.android():
        return {"store": "file", "message": "Keys are kept in an encrypted file in FormShot's own storage, its key held by the Android Keystore."}
    if key_index.store() == "system":
        return {"store": "system", "message": "Keys are kept in this computer's password store."}
    return {"store": "file", "message": "No system password store answers here, so keys are kept in an encrypted file in the FormShot data folder, "
                                "readable only by your account, with its key in your config folder."}
