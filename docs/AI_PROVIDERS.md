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
| VIORA_AI_PROVIDER | disabled (default), local, or openai |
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
   validated disposable preview. Nothing is applied or executed. Each send
   is independent; previous questions and answers are not included. See
   [GUI proposal format](GUI_PROPOSALS.md).

## Safety and limitations

Only one provider job can be outstanding, with no automatic retries or
fallback providers. Advice requests ask for at most 1,024 output tokens; proposal requests ask
for at most 4,096 using the appropriate provider field. Advice text is capped
at 8,000 Unicode code points; proposal JSON is limited to 32 KiB and is never
truncated or repaired. The received response body is capped at 256 KiB. Provider requests
have a 60-second socket timeout and the panel stops waiting after about
90 seconds. Tool responses, invalid proposal JSON and incomplete proposals are rejected. No provider tool calls,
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
