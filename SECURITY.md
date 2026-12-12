# Security policy

## Supported versions

Security fixes go into `main` and ship in the next release; please check the newest
release and the newest `main` before reporting.

| Version | Supported |
| --- | --- |
| `main` (0.23.0, unreleased) | Yes |
| 0.16.1 (latest release) | Yes |
| Anything older | No |

## Reporting a vulnerability

**Do not open a public issue for a security problem.** Use GitHub's private
reporting instead: on the repository's **Security** tab, choose **Report a
vulnerability**. Include what you found, the steps to reproduce it, the version and
platform, and what an attacker could do with it.

You can expect an acknowledgement within a week. We will keep you informed while it
is fixed and credit you in the release notes, unless you would rather not be named.

## What counts

FormShot runs on your own machine, so the things that matter most are the ways
something outside it could get in:

- **The service** binds to loopback (127.0.0.1, port 8300 from source). Anything
  that makes it reachable from another machine, lets a web page you visit call it, or
  changes anything without the window's key.
- **The render farm's worker** (`formshot-engine worker`): the one socket in
  FormShot that may take a network address, and only by the `--bind` flag; it
  listens on 127.0.0.1 otherwise, and no setting, window or service starts one.
  A worker that listens on anything but loopback without the flag, accepts a
  dispatcher that does not hold the farm token, takes a connection past its
  handshake with a wrong or replayed record, writes outside its bundle cache and
  spool folder, unpacks a bundle member outside the cache, or lets the token
  appear in a log, a reply, an argument list or a file readable by others
  (`docs/FARM.md`). Someone who holds the token can send a worker projects to
  render by design; that alone is not a vulnerability.
- **Agents over MCP** (`./formshot mcp` and the service's `/mcp` endpoint): an
  agent changing the scene without the person's yes in the window, with no window
  open and no earlier permission, or after the person chose Blocked.
- **The scripting channel** (`FORMSHOT_SCRIPTING_PORT` and
  `FORMSHOT_SCRIPTING_TOKEN`): a loopback socket whose token FormShot makes for each
  session and writes to `~/.formshot/scripting.json` for your own scripts, and passes
  in the environment only to the plugins it runs itself. You never set the token
  and it is not a credential for any outside service. The token is new at every
  start. One that still works after the service stopped, appears in a log or a
  reply, or sits in a discovery file another user on the machine can read is a
  vulnerability (`docs/SCRIPTING.md`).
- **The agent dock and its programs** (Claude Code, Codex, Cursor, Antigravity, Grok):
  starting a shell or a program there from anywhere but the app's own window, a plain
  shell tab getting an agent token, or a tab's token still working after its tab has
  closed.
- **Files**: opening or importing a project (`.fshot`), a model (glTF, GLB, OBJ) or
  an image in a way that crashes the engine, exhausts memory or reads or writes
  outside where it should; and the project library and its Trash moving, restoring or
  deleting anything outside the projects folder.
- **The command line** (`formshot-engine`): a crafted input file or command that
  makes it write outside the output path it was given.

Bugs that need someone to already control your machine, or to run a modified build
of FormShot, are ordinary bugs: please open an issue for those.
