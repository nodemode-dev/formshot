from app import android
from app.agent import agent_programs
from app.agent.commands import CommandError, command

KINDS = ", ".join(agent_programs.PROGRAMS)


@command("agents.status", "Agent Programs", {"fresh": {"type": "boolean"}}, mutates=False,
         description="Whether Claude Code, Codex, OpenCode, Grok Build, Cursor, Antigravity and Ollama are installed on this computer, each with its version and an install line "
                     "(and for Ollama whether a server answers at the address under Providers), and the dock contract version.")
def status(fresh: bool | None = None) -> dict:
    if android.on():
        return {"contract": agent_programs.CONTRACT}
    return agent_programs.status(bool(fresh))


@command("agents.open", "Open an Agent Program", {"kind": {"type": "string", "description": KINDS}, "cols": {"type": "integer"}, "rows": {"type": "integer"}}, mutates=False,
         description="Starts Codex, OpenCode, Grok Build, Cursor or Antigravity in a terminal tab of FormShot's dock, connected to FormShot's MCP tools with a token that ends "
                     "when the tab closes, or Ollama running the model chosen under Providers. The window only.")
def open_(kind: str, cols: int | None = None, rows: int | None = None) -> dict:
    android.refuse_command(android.TERMINAL)
    try:
        return agent_programs.open_terminal(kind, max(10, min(int(cols or 100), 500)), max(4, min(int(rows or 30), 200)))
    except KeyError:
        raise CommandError(f"No agent program called {kind}; the dock offers {KINDS}", 400) from None
    except LookupError as exc:
        raise CommandError(str(exc), agent_programs.NOT_INSTALLED) from None
    except (OSError, ValueError) as exc:
        raise CommandError(str(exc), 400) from None


@command("agents.install", "Install an Agent Program", {"kind": {"type": "string", "description": "claude, " + KINDS}, "cols": {"type": "integer"}, "rows": {"type": "integer"}},
         mutates=False,
         description="Runs the maker's install command for Claude Code, Codex, OpenCode, Grok Build, Cursor, Antigravity or Ollama in a new terminal tab of FormShot's dock, "
                     "with the command shown at the top; refused for a program with no install command on this system. The window only.")
def install(kind: str, cols: int | None = None, rows: int | None = None) -> dict:
    android.refuse_command(android.TERMINAL)
    if kind != "claude" and kind not in agent_programs.PROGRAMS:
        raise CommandError(f"No agent program called {kind}; FormShot installs claude, {KINDS}", 400)
    try:
        return agent_programs.install_tab(kind, max(10, min(int(cols or 100), 500)), max(4, min(int(rows or 30), 200)))
    except LookupError as exc:
        raise CommandError(str(exc), 404) from None
    except OSError as exc:
        raise CommandError(str(exc), 400) from None
