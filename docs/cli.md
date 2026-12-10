# Command Line and MCP

Mist ships a `mist` command for uploading from the terminal and scripts, and
an MCP server so AI agents can upload through it. Both use the hosts,
compression and EXIF settings you configured in Mist, add uploads to Mist's
history, and work whether or not the menu bar app is running.

## Install the Command

The command is Mist's own executable: run through a link named `mist`, it
handles the command and exits instead of opening the app.

**Homebrew** installs the link for you:

```bash
brew install owo-network/brew/mist
```

**Manual install**: link it into a folder on your `PATH`:

```bash
sudo ln -sf /Applications/Mist.app/Contents/MacOS/Mist /usr/local/bin/mist
```

Check it with `mist version`.

## Commands

```text
mist upload <file>...   Upload files and print their URLs ("-" reads stdin)
mist hosts              List the configured hosts
mist history            List recent uploads
mist mcp                Run the MCP server over stdin/stdout
mist help               Show usage
mist version            Print Mist's version
```

### upload

```bash
mist upload screenshot.png                  # uploads to the default host
mist upload *.jpg --host "My R2"            # by host name or id
mist upload diagram.png --format markdown   # ![image](https://...)
mist upload --clipboard --copy              # clipboard in, URL back out
pbpaste | mist upload - --name notes.txt    # standard input
mist upload a.png b.png --json              # machine-readable results
```

| Option | Meaning |
| --- | --- |
| `--host <name\|id>` | Upload to this host instead of the default one. Names match case-insensitively; use the id from `mist hosts` when two hosts share a name. |
| `--format <format>` | `url` (default), `markdown`, `html` or `ubb`. The menu bar's output format setting does not apply here, so scripts get plain URLs unless they ask. |
| `--name <filename>` | Filename for standard input. Without it, images are named `stdin.<ext>` from their detected type and anything else `stdin`. |
| `--clipboard` | Upload the image or file on the clipboard, like **Upload from Clipboard** in the menu. |
| `--copy` | Also copy the results, one per line, to the clipboard. |
| `--json` | Print an array of `{source, host, url, formatted}` objects, or `{source, host, error}` for failures. |

Results print one per line in argument order as they finish; failures go to
standard error as `mist: <file>: <reason>`.

### hosts and history

```bash
mist hosts            # * marks the default host
mist hosts --json     # id, name, provider, default, bucket, endpoint, url_prefix
mist history -n 5     # the five newest uploads
mist history --json
```

Credentials are never printed.

### Exit Status

| Status | Meaning |
| --- | --- |
| 0 | Everything succeeded |
| 1 | At least one upload failed, or no host is configured |
| 64 | Usage error (unknown option, missing argument) |

Set `MIST_DEBUG=1` to see the diagnostic logs Mist's upload code writes; they
are hidden otherwise.

## MCP Server

`mist mcp` is a [Model Context Protocol](https://modelcontextprotocol.io)
server on standard input and output. It offers these tools:

| Tool | Does |
| --- | --- |
| `upload_files` | Upload local files by absolute path; returns each URL |
| `upload_content` | Upload text, or base64 binary data, under a filename |
| `upload_clipboard` | Upload the image or file on the clipboard |
| `list_hosts` | List hosts and which one is the default |
| `list_history` | List recent uploads, newest first |

The upload tools take optional `host` and `format` arguments, like the CLI.
Each call rereads Mist's settings, so hosts you add in the app are available
without restarting the server.

The quickest setup is **Settings → AI Agents** in Mist: copy the setup
prompt into your agent and it registers the server itself. The same page has
ready-made commands and JSON for the clients below, filled in with the path of
your copy of Mist.

### Claude Code

```bash
claude mcp add mist -- mist mcp
```

### Codex

```bash
codex mcp add mist -- mist mcp
```

### Claude Desktop and Other Clients

Apps launched from the Dock do not see your shell's `PATH`, so give the full
path to the executable:

```json
{
  "mcpServers": {
    "mist": {
      "command": "/Applications/Mist.app/Contents/MacOS/Mist",
      "args": ["mcp"]
    }
  }
}
```

Anything uploaded is reachable by anyone with its URL. Agents are told this,
but review what you let them upload.

## How It Works

- `main.m` checks how it was launched: as `mist` (through the link), or with
  a known subcommand as the first argument, it runs `MSTCommandLineMain`
  (`Mist/CLI/MSTCommandLine.m`) and never starts `NSApplication`. Every
  other launch opens the app as before.
- `Mist/CLI/MSTUploadRunner.m` holds what the CLI and the MCP server share:
  host lookup, uploads through `MSTS3Uploader`, URL formatting, and history
  recording with ImageIO thumbnails.
- Settings and history live in the `group.nz.owo.Mist` defaults suite the
  app already uses. The CLI only reads settings; it never writes them.
- History is shared across processes: `MSTUploadHistoryManager` reloads
  before each change and posts a Darwin notification after saving, so the
  app's History window picks up uploads made from the terminal, and the app
  does not overwrite them with its older copy.
