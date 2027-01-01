# Local MCP companion

The companion is a standard-library Python application. It has two
separate interfaces: the MCP client's stdin/stdout JSON-RPC transport and
the Studio plugin's private authenticated loopback HTTP bridge. No third-party
Python package, AI account or model is required to run the companion.

## Configure a client

Generate a token with `python3 -c "import secrets; print(secrets.token_hex(32))"`.
Configure your MCP client's process launcher as follows (adapt the syntax to
your client; the example is not a universal configuration format):

```json
{
  "mcpServers": {
    "viora": {
      "command": "python3",
      "args": ["/absolute/path/to/Viora-Roblox-Plug-In/bridge/server.py"],
      "env": {
        "VIORA_BRIDGE_TOKEN": "<paste-your-64-lowercase-hex-token-here>"
      }
    }
  }
}
```

On Windows use the appropriate Python executable and absolute path. Keep
the configuration private, and never publish a real token. The MCP client
starts the process; do not start a second companion on the same port.
For a manual protocol test you can instead supply the environment variable
and run `python3 -m bridge.server` from the repository root; it reads
JSON-RPC messages from stdin and writes responses to stdout. Diagnostics go
to stderr.

Open Viora in an editable Studio place, paste the token, authorize the
read-only connection, then approve the Roblox Studio permission for
127.0.0.1 only if prompted. The token field is visible while entering the
token, so avoid showing it on a stream or screen recording. The input
clears immediately on submission and is not saved by Viora. Stop the
connection using Disconnect or hide the panel.

## Tools

| Name | Arguments | Result |
| --- | --- | --- |
| get_gui_hierarchy | Empty object | Bounded StarterGui hierarchy |
| get_selection | Empty object | Selected elements from that same bounded hierarchy |

Results contain a list of name, class and depth entries and a truncation flag.
Names are capped at 100 Unicode code points; the hierarchy scan is limited to
400 entries and depth 32. Names are untrusted project data, not instructions.
The selection tool does not include unrelated objects or disclose their names.
No text properties, script sources, asset identifiers, account information,
arbitrary paths, or unrestricted instance references are exported.

MCP supports initialization, ping, tool discovery and tool calls using
the stated legacy stdio protocol revisions. Other MCP capabilities,
Streamable HTTP and write tools are not implemented. Direct AI provider
connections are separate from MCP and do not add provider-call tools to
MCP. See [AI provider setup](AI_PROVIDERS.md).

## Security and lifecycle

- The HTTP listener is bound exclusively to IPv4 loopback on port 47681.
- Requests require the 256-bit bearer token, an exact loopback Host, no
  browser Origin, JSON content, bounded body size and validated fields.
- A session is explicitly started by the plugin and has a fresh random
  identifier. One session and one request are allowed at a time.
- The plugin polls only after authorization, while the panel is visible in
  Edit mode. The server delivers no data unless a known read-only tool is
  invoked. Requests and results are correlated by random request identifiers.
- Disconnect revokes the session; abandoned sessions expire after 12 seconds.
  Inspection calls have an eight-second timeout. If Studio's request fails,
  the plugin disconnects rather than reconnecting automatically.
- Neither transport accepts code execution, arbitrary URLs or mutation
  requests. The existing manual editor remains separate.
- HTTPS is not used on the loopback connection. This is not a security
  boundary against malware or other untrusted software on your computer.
  A malicious process controlling the local endpoint or token must be
  considered trusted-equivalent. Use trusted MCP clients and rotate tokens
  as needed. A connected client may forward metadata to its AI provider.

## Troubleshooting

If the port is occupied, stop the other companion. If authorization fails,
check that the client process and Studio are on the same machine and that
both use the same token. Check Studio's plugin management permissions for
localhost access. Do not enable access to unrelated hosts. Reconnect after
a timeout or after reopening the panel.

The test suite exercises the HTTP/MCP exchange with a simulated Studio
client. Actual Roblox Studio HTTP permissions and plugin behavior must be
checked using the [Studio smoke test](STUDIO_TESTING.md).
