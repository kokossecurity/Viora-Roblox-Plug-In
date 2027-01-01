# AI provider configuration

Viora can request plain-text UI design advice or validated GUI mockups
through the local Python companion. AI is optional and disabled by default. MCP clients retain their
two read-only inspection tools; they cannot invoke the configured provider.

## Configure the companion

Set these variables in the environment of the companion process (or the
environment section of a trusted MCP client's launcher). Restart the
companion after changing configuration.

| Variable | Meaning |
| --- | --- |
| VIORA_BRIDGE_TOKEN | Required fresh 64-character lowercase hex bridge token |
| VIORA_AI_PROVIDER | disabled (default), local, openai, or router |
| VIORA_AI_ROUTES | Ordered local model list in router mode (JSON) |
| VIORA_AI_MODEL | Model identifier recognized by the selected provider |
| VIORA_AI_LOCAL_PORT | Local service port; defaults to 11434 |
| VIORA_AI_API_KEY | Hosted OpenAI credential; ignored in local mode |

Use the same bridge token in Studio. Do not copy real credentials into source
files, place files, public client configurations or shell history. Use the
operating system or trusted client launcher to inject environment variables.
The provider key is distinct from the bridge token. Environment variables
are not a vault and can be accessible to trusted same-user processes.
Rotate exposed credentials. No provider account is required for local mode.

### Local models

Install a trusted local OpenAI-compatible service such as Ollama and a
supported, locally downloaded model. Select the local provider mode and
set the exact installed model name. Viora connects only to
`http://127.0.0.1:<port>/v1/chat/completions`. It does not download or start
models. Model performance depends on available RAM, hardware and the model.
Local inference need not have per-request API charges. The local service is
trusted: some services or models can relay requests externally. Use a locally
loaded model if you intend offline inference; Viora rejects model names
ending in known cloud suffixes but cannot enforce the service's own behavior.

### Hosted OpenAI

Set the provider to openai, and configure a Chat Completions-compatible
model available to your authorized API account. Supply the credential
through the companion environment only. Viora connects to
`https://api.openai.com/v1/chat/completions` with certificate verification.
Requests set store=false, but provider data policies still apply. API usage
and pricing depend on the account and model; Viora does not provide free
hosted inference, account access or billing controls.

No arbitrary remote endpoint is accepted. Provider type, model and local
port are configured in the companion rather than by a Studio place or
model response. The companion never follows redirects or uses proxy
environment variables for provider connections.

## Launch and consent

With the variables set, from the repository root run:

```sh
python3 -m bridge.server --studio
```

This keeps the companion running without an MCP client. Stop it with
Ctrl+C. For simultaneous MCP and provider use, launch the companion through
the MCP client as described in [MCP.md](MCP.md), providing the same provider
variables; do not start a second companion.

1. Open Viora in Studio Edit mode, enter the bridge token and explicitly
   authorize the read-only local session.
2. Review the provider and model displayed by Viora. Connection alone does
   not contact the provider.
3. Enter a question (maximum 2,000 Unicode code points).
4. **Send prompt only** shares just the question. **Send prompt + GUI
   hierarchy** also shares bounded StarterGui names, classes, nesting
   and the truncation flag. Do not enter secrets in a question or include
   secret-bearing GUI names.
5. Review the plain-text answer, or switch to GUI proposal mode to receive a
   validated disposable preview. Nothing is applied automatically; the local
   approval button can create a new ScreenGui without executing code. Each send
   is independent; previous questions and answers are not included. See
   [GUI proposal format](GUI_PROPOSALS.md).

## Safety and limitations

Only one provider job can be outstanding, with no automatic retries in single-provider mode. Router mode permits bounded fallback as described below. Advice requests ask for at most 1,024 output tokens; proposal requests ask
for at most 4,096 using the appropriate provider field. Advice text is capped
at 8,000 Unicode code points; proposal JSON is limited to 32 KiB and is never
truncated or repaired. The received response body is capped at 256 KiB. Provider requests
have a 60-second socket timeout and the panel stops waiting after about
90 seconds (210 seconds in router mode). Tool responses, invalid proposal JSON and incomplete proposals are rejected. No provider tool calls,
code execution, file access or automatic GUI mutations are available.

The companion polls job status independently of MCP inspections, so a slow
model does not block the Studio session heartbeat. Closing the panel,
disconnecting or leaving Edit mode invalidates the authorized session.
Pending answers are discarded on disconnect or expiry. A request already
transmitted cannot be recalled, and the companion waits for an in-flight
provider call to finish before accepting another. Provider secrets are
never serialized to Studio, and provider error bodies are never displayed.

Tests use a simulated loopback HTTP model service and mocked HTTPS transport;
no network requests to paid providers are made by CI. Live provider and
Studio integration should be verified before relying on them.

Provider protocol references:
- [Ollama OpenAI-compatible Chat Completions](https://docs.ollama.com/api/openai-chat-completions)
- [OpenAI Chat Completions](https://developers.openai.com/api/reference/resources/chat/subresources/completions/methods/create)

## Optional free local router

The companion can try up to three trusted, locally running OpenAI-compatible
model services in a configured preference order. Provider fees are not incurred
by offline inference; hardware, electricity and model license requirements still
apply. Hosted free-tier APIs are not bundled or automatically selected. No
vendor accounts, API credentials or paid routes are used by router mode.

Set `VIORA_AI_PROVIDER=router` and set `VIORA_AI_ROUTES` to an ordered JSON array,
for example:

```json
[
  {"kind":"local","model":"your-preferred-model","port":11434},
  {"kind":"local","model":"your-backup-model","port":11435}
]
```

Replace the model names and ports with installed local services. List your best
Roblox GUI model first, based on testing its structured proposals, then your
alternatives. This is a configurable ranking rather than an invented benchmark.
The router uses only loopback endpoints; configure only services that perform
inference locally and do not forward prompts elsewhere.

Studio lists the entire ranked configuration before sending. Clicking a send
or preview button labeled **allow fallback** authorizes that one prompt (and
only optionally the GUI hierarchy) to be sent to the listed routes. The panel
reports the active route during processing and on completion. Disconnecting
prevents further fallback attempts, but cannot undo an already transmitted
request.

Only HTTP 429, 502, 503, 504 and refused connections permit automatic fallback.
An endpoint enters cooldown for at least 60 seconds after a rate limit or 15
seconds after a temporary outage; valid longer Retry-After headers take
precedence. Cooldowns are shared across models on the same endpoint and last
for the lifetime of the companion process. No retries on authentication,
billing, invalid responses, invalid proposals, ambiguous network errors or
redirects. All routes can be temporarily unavailable; wait before resubmitting.
The router does not claim unlimited quotas or verify the local service's own
internal behavior. Advice and proposal responses retain their existing validation
and never apply edits automatically.

For existing GUI changes, use the separate [selected GUI edit mode](GUI_EDITS.md). It requires consent to share the selected properties and text, and local approval before any changes. MCP stays read-only.
