import os
import stat
from pathlib import Path

import pytest

from app.agent import paths
from app.mcptools import places, profiles


@pytest.fixture
def folders(scratch, monkeypatch):
    monkeypatch.setattr(paths, "library", lambda: [])
    outside = scratch["root"] / "outside"
    outside.mkdir()
    return {**scratch, "outside": outside, "output": paths.output_dir()}


def test_the_agent_output_folder_is_private(folders):
    out = folders["output"]
    assert out == folders["home"] / ".formshot" / "agent-output"
    if os.name != "nt":
        assert stat.S_IMODE(out.stat().st_mode) == 0o700
        assert stat.S_IMODE(out.parent.stat().st_mode) == 0o700


def test_paths_inside_the_allowed_folders_pass(folders):
    assert paths.refusal("render.still", {"path": str(folders["output"] / "a.png")}) is None
    assert paths.refusal("file.save", {"path": str(folders["projects"] / "deep" / "b.fshot")}) is None


@pytest.mark.parametrize("value", ["a.png", "./a.png", "~/a.png", "../a.png"])
def test_a_relative_path_is_refused(folders, value):
    assert "absolute path" in paths.refusal("render.still", {"path": value})


def test_a_path_outside_is_refused(folders):
    said = paths.refusal("file.save", {"path": str(folders["outside"] / "x.fshot")})
    assert said and "outside the folders" in said


def test_dot_dot_cannot_climb_out_of_an_allowed_folder(folders):
    sneaky = str(folders["projects"]) + "/../outside/x.fshot"
    assert paths.refusal("file.save", {"path": sneaky})


def test_a_sibling_folder_sharing_a_prefix_is_not_inside(folders):
    twin = Path(str(folders["projects"]) + "-twin")
    twin.mkdir()
    assert paths.refusal("file.save", {"path": str(twin / "x.fshot")})


@pytest.mark.skipif(os.name == "nt", reason="symlinks need privileges on Windows")
def test_a_symlink_inside_that_points_outside_is_refused(folders):
    link = folders["projects"] / "door"
    link.symlink_to(folders["outside"], target_is_directory=True)
    assert paths.refusal("file.save", {"path": str(link / "x.fshot")})


def test_paths_nested_inside_run_and_batch_are_found(folders):
    bad = str(folders["outside"] / "x.png")
    assert paths.refusal("formshot_run", {"name": "render.still", "args": {"path": bad}})
    batch = {"label": "b", "commands": [{"name": "scene.summary"}, {"name": "render.queue_add", "args": {"folder": str(folders["outside"])}}]}
    assert paths.refusal("formshot_batch", batch)
    assert paths.refusal("render.still", {"layers": [{"out": bad}]})


def test_an_ocio_config_outside_is_refused(folders):
    config = str(folders["outside"] / "studio.ocio")
    assert paths.refusal("image.set_style", {"view": "ocio:" + config + "#ACES"})
    assert paths.refusal("image.set_style", {"ocio": {"config": config}})


def test_a_studio_preset_path_outside_is_refused_but_an_id_is_not(folders):
    assert paths.refusal("studio.apply", {"preset": "/etc/passwd"})
    assert paths.refusal("formshot_studio_apply", {"preset": "/etc/passwd"})
    assert paths.refusal("formshot_studio_apply", {"preset": "bright-catalogue"}) is None


def test_a_project_member_reference_is_not_a_file_path(folders):
    assert paths.refusal("material.set_slot", {"path": "fshot:textures/wood.png"}) is None


def test_listed_folders_extend_the_allowed_set(folders, monkeypatch):
    extra = folders["outside"]
    monkeypatch.setenv("FORMSHOT_AGENT_PATHS", str(extra))
    assert paths.refusal("file.save", {"path": str(extra / "x.fshot")}) is None


def test_default_targets_land_in_the_output_folder_and_never_collide(folders):
    first = Path(paths.prepare("render.still", {})["path"])
    first.write_bytes(b"x")
    second = Path(paths.prepare("render.still", {})["path"])
    assert first.parent == second.parent == folders["output"]
    assert first != second and not second.exists()
    assert paths.prepare("render.still", {"path": "/given.png"}) == {"path": "/given.png"}
    assert Path(paths.prepare("export.model", {"format": "usdz"})["path"]).suffix == ".usdz"
    assert Path(paths.prepare("export.model", {"format": "../x"})["path"]).suffix == ".glb"


def test_only_the_person_handles_the_farm_token():
    for action in ("create", "import", "export", None):
        args = {"action": action} if action else {}
        assert paths.person_only("farm.token", args)
        assert paths.person_only_curated("formshot_run", {"name": "farm.token", "args": args})
        assert paths.person_only_curated("formshot_batch", {"commands": [{"name": "scene.summary"}, {"name": "farm.token", "args": args}]})
    assert paths.person_only("farm.token", {"action": "status"}) is None


@pytest.mark.parametrize("title, expected", [
    ("Racing helmet", "Racing-helmet"),
    ("../../etc/passwd", "etc-passwd"),
    ("..", "formshot"),
    ("", "formshot"),
    ("a/b\\c", "a-b-c"),
])
def test_a_title_becomes_a_safe_file_stem(title, expected):
    stem = places.stem(title)
    assert stem == expected
    assert "/" not in stem and "\\" not in stem and not stem.startswith(".")


def test_free_never_names_an_existing_file(tmp_path):
    (tmp_path / "shot.png").write_bytes(b"1")
    (tmp_path / "shot_2.png").write_bytes(b"2")
    assert places.free(tmp_path, "shot", ".png") == tmp_path / "shot_3.png"


def test_restricted_open_follows_real_locations(scratch, tmp_path):
    roots = places.roots()
    inside = scratch["projects"] / "p.fshot"
    assert places.inside(inside, roots)
    assert not places.inside(scratch["projects"] / ".." / "elsewhere.fshot", roots)


@pytest.mark.parametrize("name, args", [
    ("file.save", {}),
    ("document.save", {}),
    ("export.model", {}),
    ("prefs.set", {"key": "x"}),
    ("render.set_device", {"device": "cpu"}),
    ("library.save", {}),
    ("image.set_style", {"view": "ocio:/x.ocio#v"}),
    ("scene.set_metadata", {"values": {"nested": {"path": "/etc/x"}}}),
])
def test_restricted_refuses_commands_that_choose_paths(name, args):
    entry = {"name": name, "inputSchema": {"type": "object", "properties": {}}}
    assert profiles.restricted_refusal(name, args, entry, set())


def test_restricted_allows_a_plain_change_and_a_listed_studio():
    entry = {"name": "scene.rename", "inputSchema": {"type": "object", "properties": {"id": {}, "name": {}}}}
    assert profiles.restricted_refusal("scene.rename", {"id": 3, "name": "Lid"}, entry, set()) is None
    studio = {"name": "studio.apply", "inputSchema": {"type": "object", "properties": {"preset": {}}}}
    assert profiles.restricted_refusal("studio.apply", {"preset": "/lib/a.json"}, studio, {"/lib/a.json"}) is None
    assert profiles.restricted_refusal("studio.apply", {"preset": "/etc/passwd"}, studio, {"/lib/a.json"})
    assert profiles.restricted_refusal("nope", {}, None, set())


def test_a_profile_is_chosen_by_header_then_tab_then_setting(scratch):
    assert profiles.choose("Restricted", None, False) == "restricted"
    assert profiles.choose(None, "restricted", False) == "restricted"
    assert profiles.choose(None, None, True) == "full"
    assert profiles.choose(None, None, False) == "standard"
    with pytest.raises(profiles.UnknownProfile):
        profiles.choose("admin", None, True)
    (scratch["data"] / "settings.json").write_text('{"agents.mcp_profile": "restricted"}', encoding="utf-8")
    assert profiles.choose(None, None, False) == "restricted"


def test_standard_lists_only_read_only_commands_and_restricted_drops_their_paths():
    reads = {"name": "scene.summary", "annotations": {"readOnlyHint": True}, "inputSchema": {"properties": {}}}
    reads_path = {"name": "render.output_thumbnail", "annotations": {"readOnlyHint": True}, "inputSchema": {"properties": {"path": {}}}}
    writes = {"name": "scene.remove", "annotations": {"readOnlyHint": False}}
    assert [profiles.catalogue_tool(e, "full") for e in (reads, reads_path, writes)] == [True, True, True]
    assert [profiles.catalogue_tool(e, "standard") for e in (reads, reads_path, writes)] == [True, True, False]
    assert [profiles.catalogue_tool(e, "restricted") for e in (reads, reads_path, writes)] == [True, False, False]


@pytest.mark.parametrize("stored", ["standard", "restricted"])
@pytest.mark.parametrize("header,query", [("full", None), (None, "full"), ("FULL", "restricted")])
def test_a_header_or_query_never_widens_the_stored_profile(scratch, stored, header, query):
    (scratch["data"] / "settings.json").write_text('{"agents.mcp_profile": "%s"}' % stored, encoding="utf-8")
    assert profiles.choose(header, query, False) == stored


def test_a_header_may_narrow_the_stored_profile(scratch):
    (scratch["data"] / "settings.json").write_text('{"agents.mcp_profile": "standard"}', encoding="utf-8")
    assert profiles.choose("restricted", None, False) == "restricted"
    assert profiles.choose(None, None, True) == "full"
    assert profiles.choose("standard", None, True) == "standard"
    assert profiles.choose(None, "restricted", True) == "restricted"


def test_a_hard_link_into_an_allowed_folder_is_refused(folders):
    secret = folders["outside"] / "secret.fshot"
    secret.write_text("not for agents")
    linked = folders["projects"] / "linked.fshot"
    try:
        os.link(secret, linked)
    except OSError:
        pytest.skip("hard links are not available")
    refused = paths.refusal("file.open", {"path": str(linked)})
    assert refused and "hard link" in refused
