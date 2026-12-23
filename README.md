# agent-workspace

One Docker image for AI coding agents (Claude Code, Codex, OpenCode, OMP). The current directory is mounted as `/workspace`, and you work as user `agent`.

## Setup
```bash
cp .env.sample .env          # adjust AGENT_HOME, uid/gid, API keys
mkdir -p $PWD/home
chmod +x agent-workspace
# optional :
mkdir -p ~/.local/bin/
ln -s "$PWD/agent-workspace" ~/.local/bin/agent-workspace
```

## Usage
```bash
agent-workspace claude           # or codex, opencode, omp
agent-workspace                  # plain bash
agent-workspace --build claude   # rebuild the image first
agent-workspace -m ../lib -m ~/data:ro claude   # mount extra directories
```
The docker image is built on first use. Agents can be left out of the image by setting `INSTALL_CLAUDE`, `INSTALL_CODEX`, `INSTALL_OPENCODE` or `INSTALL_OMP` to `false` in `.env`; rebuild with `--build` afterwards. `AGENT_HOME` (default `~/Docker/agent-workspace/home`) is mounted as `/home/agent` and keeps logins, sessions and config.

## Included Tools
python (uv), ruff, node LTS, bun, tectonic, pandoc, ffmpeg, imagemagick, poppler, git, gh, glab, ripgrep, fd, jq, yq, pdf-reader-mcp, and standard build and debug tools.

The container is read-only, runs without capabilities, and has memory, CPU and pid limits. See `docker-compose.yml`.

## Optional Tools
Enable in `.env`, then rebuild with `--build`.

| `.env` | Adds |
|---|---|
| `INSTALL_FREECAD_MCP=true` | [freecad-mcp](https://github.com/neka-nat/freecad-mcp) server |
| `INSTALL_FREECAD=true` | FreeCAD `freecadcmd` (alternative to using the FreeCAD MCP server) |
| `INSTALL_KICAD=true` | KiCad `kicad-cli` |
| `INSTALL_LEAN=true` | [elan](https://github.com/leanprover/elan) with `lean` and `lake` for Lean 4 |

MCP Servers need to be registered with your agent, e.g. `claude mcp add freecad -- freecad-mcp --host host.docker.internal`.
