import pytest

from app.mcptools import curated, profiles

HINTS = ("readOnlyHint", "destructiveHint", "idempotentHint", "openWorldHint")
WRITES_FILES = ("formshot_save", "formshot_save_as", "formshot_render", "formshot_export")
REPLACES_DOCUMENT = ("formshot_open",)
PROFILES = ("full", "standard", "restricted")


def all_tools():
    return list(curated.TOOLS.values())


def test_the_curated_set_is_the_documented_twenty_five():
    names = {t.name for t in all_tools()}
    assert len(names) == 25
    assert all(name.startswith("formshot_") for name in names)


@pytest.mark.parametrize("spec", all_tools(), ids=lambda t: t.name)
@pytest.mark.parametrize("profile", PROFILES)
def test_every_listing_carries_four_boolean_hints(spec, profile):
    hints = spec.listing(profile)["annotations"]
    for key in HINTS:
        assert isinstance(hints.get(key), bool), f"{spec.name} {key} is {hints.get(key)!r}"
    assert hints["openWorldHint"] is False
    assert not (hints["readOnlyHint"] and hints["destructiveHint"])


@pytest.mark.parametrize("name", WRITES_FILES + REPLACES_DOCUMENT + ("formshot_stop", "formshot_run", "formshot_batch"))
def test_tools_undo_cannot_reverse_are_destructive(name):
    hints = curated.TOOLS[name].listing("full")["annotations"]
    assert hints["destructiveHint"] is True and hints["readOnlyHint"] is False


@pytest.mark.parametrize("spec", all_tools(), ids=lambda t: t.name)
def test_schema_is_closed_and_required_arguments_exist(spec):
    for profile in PROFILES:
        schema = spec.schema(profile)
        assert schema["type"] == "object"
        assert schema["additionalProperties"] is False
        assert set(schema["required"]) <= set(schema["properties"]), f"{spec.name} requires an argument it does not list"


def test_restricted_profile_hides_tools_and_caller_paths():
    restricted = {t.name for t in curated.available("restricted")}
    for name in ("formshot_run", "formshot_import", "formshot_save_as", "formshot_export"):
        assert name not in restricted
    assert "path" not in curated.TOOLS["formshot_render"].schema("restricted")["properties"]
    assert "path" in curated.TOOLS["formshot_render"].schema("standard")["properties"]
    with pytest.raises(curated.ToolError):
        curated.check(curated.TOOLS["formshot_render"], {"path": "/tmp/x.png"}, "restricted")


@pytest.mark.parametrize("hints", [
    {"readOnlyHint": True, "destructiveHint": False, "idempotentHint": True},
    {"readOnlyHint": True, "destructiveHint": False, "idempotentHint": True, "openWorldHint": "no"},
    {"readOnlyHint": True, "destructiveHint": True, "idempotentHint": True, "openWorldHint": False},
])
def test_the_decorator_refuses_a_missing_wrong_or_contradictory_hint(hints):
    with pytest.raises(TypeError):
        curated.tool("formshot_probe", "Probe", "probe", **hints)(lambda args, ctx: None)
    assert "formshot_probe" not in curated.TOOLS


def test_check_refuses_unknown_missing_and_wrongly_typed_arguments():
    spec = curated.TOOLS["formshot_nodes"]
    curated.check(spec, {"query": "lid", "kind": "part", "limit": 5}, "full")
    with pytest.raises(curated.ToolError, match="does not take"):
        curated.check(spec, {"color": "red"}, "full")
    with pytest.raises(curated.ToolError, match="must be integer"):
        curated.check(spec, {"limit": "5"}, "full")
    with pytest.raises(curated.ToolError, match="must be integer"):
        curated.check(spec, {"limit": True}, "full")
    with pytest.raises(curated.ToolError, match="needs id"):
        curated.check(curated.TOOLS["formshot_library_apply"], {"nodes": [1]}, "full")


def test_read_only_tools_never_ask_and_changing_tools_always_do():
    for spec in all_tools():
        if spec.name in ("formshot_run", "formshot_batch"):
            continue
        assert curated.needs_consent(spec, {}) is (not spec.read_only), spec.name


def test_run_and_batch_ask_unless_every_carried_command_is_read_only(monkeypatch):
    monkeypatch.setattr(curated.engine, "read_only", lambda name: name in ("scene.summary", "view.bounds"))
    run, batch = curated.TOOLS["formshot_run"], curated.TOOLS["formshot_batch"]
    assert curated.needs_consent(run, {"name": "scene.summary"}) is False
    assert curated.needs_consent(run, {"name": "file.save"}) is True
    assert curated.needs_consent(run, {}) is True
    assert curated.needs_consent(batch, {"commands": [{"name": "scene.summary"}, {"name": "view.bounds"}]}) is False
    assert curated.needs_consent(batch, {"commands": [{"name": "scene.summary"}, {"name": "scene.remove"}]}) is True
    assert curated.needs_consent(batch, {"commands": ["scene.summary"]}) is True


@pytest.mark.parametrize("entry, expected", [
    ({"name": "scene.summary", "annotations": {"readOnlyHint": True}}, (True, False, True, False)),
    ({"name": "scene.remove", "annotations": {"readOnlyHint": False}}, (False, True, False, False)),
    ({"name": "scene.remove"}, (False, True, False, False)),
    ({"name": "selection.set", "annotations": {"destructiveHint": False, "idempotentHint": True}}, (False, False, True, False)),
    ({"name": "odd", "annotations": {"readOnlyHint": True, "destructiveHint": True}}, (True, False, True, False)),
    ({"name": "odd", "annotations": {"destructiveHint": "yes"}}, (False, True, False, False)),
])
def test_catalogue_commands_get_all_four_hints(entry, expected):
    hints = profiles.hints(entry)
    assert tuple(hints[k] for k in HINTS) == expected


@pytest.mark.parametrize("value, expected", [
    ("#ffffff", [1.0, 1.0, 1.0]),
    ("#000000", [0.0, 0.0, 0.0]),
    ("FFFFFF", [1.0, 1.0, 1.0]),
    ([0.25, 0.5, 0.75], [0.25, 0.5, 0.75]),
])
def test_tint_converts_display_hex_to_acescg(value, expected):
    assert curated.to_acescg(value) == pytest.approx(expected, abs=1e-5)


def test_tint_of_a_display_grey_is_a_neutral_linear_grey():
    grey = curated.to_acescg("#808080")
    assert grey == pytest.approx([0.21586] * 3, abs=2e-4)


def test_tint_of_pure_red_keeps_red_dominant_and_positive():
    red = curated.to_acescg("#ff0000")
    assert red[0] > red[1] > 0 and red[0] > red[2] > 0


@pytest.mark.parametrize("bad", ["#fff", "#gggggg", "red", None, [1, 2], [1, "2", 3]])
def test_tint_refuses_what_is_not_a_colour(bad):
    with pytest.raises(curated.ToolError):
        curated.to_acescg(bad)


@pytest.mark.parametrize("name", ["formshot_undo", "formshot_redo"])
def test_undo_and_redo_are_not_destructive(name):
    hints = curated.TOOLS[name].listing("full")["annotations"]
    assert hints["destructiveHint"] is False and hints["readOnlyHint"] is False
