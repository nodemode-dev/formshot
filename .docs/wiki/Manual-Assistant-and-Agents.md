# Manual: Assistant and agents

FormShot works with AI in three ways: Chat inside the window, agent programs in the agent dock, and outside agents that connect over MCP. All of them run the same commands as the menus, so every change shows in the window and Edit > Undo takes it back.

## Chat

Agent > Chat with Claude (Alt+Mod+J) opens Chat in the agent dock. Ask in words ("put the shoe on the bright catalogue studio and render the On white shot") and it does the work with FormShot's tools (through a provider it uses FormShot's curated tools).

Chat answers with Claude Code, or with a language model provider you choose:

1. Preferences > Agent Programs > Providers: pick OpenCode, OpenCode Go, Anthropic, OpenAI, xAI, Google, OpenRouter, Ollama, LM Studio, or add your own OpenAI-compatible address. Enter its key and model (typed, or picked from the provider's list).
2. Preferences > Agent Programs > Chat > Chat answers with: choose the provider.

Keys are kept in your system's password store, or, where there is none, in an encrypted file only your account can read. A key is sent only to its own provider.

## The agent dock

Agent menu or Mod+J. Its tabs run the real programs installed on your computer, each with a token of its own that ends when the tab closes:

- **Terminal:** a shell (View > Terminal, New Terminal).
- **Claude Code** (Shift+Mod+J), **Codex**, **OpenCode**, **Grok Build**, **Cursor**, **Antigravity:** each starts already connected to FormShot.
- **Ollama:** the model you chose under Providers.

A program that is not installed shows its install line and an Install button, which runs its maker's installer in a dock tab with the command shown. Agent > Show Me Around the Agent Dock gives a short tour.

## Outside agents

An agent you start yourself can drive FormShot over MCP. Agent > Outside Agents... opens the page that chooses whether outside agents are asked about, allowed or blocked. The first time an outside agent tries to change something, FormShot asks you in the window. When no FormShot window is open, Preferences > Agents and Scripting > When no window is open decides whether changes are allowed. Tools offered to agents picks how many tools they see.

To register FormShot with every agent on this computer, run in the FormShot folder:

```bash
./formshot agents install --dry-run   # what would change
./formshot agents install
```

It sets up Claude Code, Codex, OpenCode, Cursor, Antigravity and Grok Build. See [Agents and MCP](Agents-and-MCP) for the details.

## Scripts and the console

View > Console (Mod+`) shows what scripts, plugins, live links and agents do, and runs a command you type. See [Agents and Scripting](Agents-and-Scripting).

## On Android

Chat through a provider works. Claude Code, Codex, OpenCode and Grok Build run in Termux, from the dock's Termux tab; Ollama is reached by its address. See [Manual: Android and touch](Manual-Android-and-Touch).

## Related

[User manual](User-Manual) · [Agents and MCP](Agents-and-MCP)
