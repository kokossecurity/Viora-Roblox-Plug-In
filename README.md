# Viora

**Viora** is an open-source, AI-oriented user interface builder for **Roblox
Studio**. It is designed to help developers turn descriptions and visual
references into editable Roblox GUI instances, while keeping control over
generated interfaces, code and changes within Studio.

The goal is to make polished interface development more accessible without
forcing developers to abandon Roblox's native UI objects or the Luau
ecosystem. Viora aims to assist with layout creation, styling, refinement,
transitions and interaction logic rather than locking a project into a
proprietary UI format.

> **Development status:** Viora currently contains its plugin project
> foundation, a dockable Studio workspace, a GUI hierarchy inspector and
> manual GUI editing, an optional local read-only MCP connection, and
> opt-in text advice and structured GUI design proposals with review and approved creation
> from a configured AI model.
> It also supports reviewed AI-assisted edits to a selected GUI object.
> It does not yet include image understanding, multi-object AI editing, or code generation.
> Those capabilities are design goals, not features of this build.

## Intended capabilities

### Describe an interface

Viora can interpret natural-language requests into validated designs for
frames, text labels and buttons in a disposable preview. A review lists
each proposed element and its properties. The preview does not create authored instances. After explicit approval,
Viora creates a separate ScreenGui under StarterGui in one undoable edit. Manual editing remains available in
Studio's Explorer, Properties and Viora's editor.

### Work from visual references

The planned reference workflow will help developers recreate the layout,
hierarchy and style of an existing design or screenshot. Results will be
approximations made from available native UI primitives, with an opportunity
to review and refine the output before applying changes.

### Refine in an editor

The editor currently supports selecting and editing individual elements,
creating children and deleting GUI-only subtrees. More advanced visual layout,
spacing and styling workflows are intended capabilities.

### Add animation and interaction

Viora aims to support simple transitions, responsive states and interactive
behavior using Roblox's UI systems and Luau. Generated behavior should be
reviewable, understandable and testable by the developer.

### Connect optional AI providers

The local Model Context Protocol (MCP) companion can expose bounded GUI
hierarchy and selection metadata to a compatible MCP client. The companion also supports direct text requests to OpenAI or a local
OpenAI-compatible model service such as Ollama. A developer can send a
question alone or explicitly include bounded GUI hierarchy metadata.
Results are plain-text design advice or validated proposals for review and optional creation,
not executable instructions or changes.
Model availability and costs depend on the configured service; local
inference can run without a hosted API key.

## Current functionality

This repository can be built as a Roblox plugin model. The entry script
loads a modular bootstrap, creates a Viora toolbar and mounts a dockable
workspace panel. The window can be opened, hidden, resized, floated or docked.
The toolbar button reflects its visibility. The GUI hierarchy inspector lists
StarterGui folders, UI containers, GUI objects and UI components. It updates
on hierarchy changes and highlights Studio's selection. Clicking a row selects
the corresponding instance in Explorer without changing the place.
The editor can create supported native GUI classes, apply validated properties,
and delete a selected GUI after explicit confirmation. Edits are restricted to
StarterGui in Studio Edit mode and recorded in Studio's Undo / Redo history.
No network requests are made until a developer explicitly authorizes the
optional localhost bridge in Viora.

The code is intentionally minimal so future functionality can be added
without coupling Studio controls, AI communication and game editing.

## Requirements

- Roblox Studio for loading and testing the plugin.
- [Rojo](https://rojo.space/) for building the plugin from source (not needed to install a prebuilt `.rbxm`).
- [Rokit](https://github.com/rojo-rbx/rokit) (recommended) for installing
  the tool versions declared in `rokit.toml`.
- Python 3.11 or newer for the optional local MCP server and repository tests.
  The server uses only the Python standard library.

## Download and installation

For a ready-to-install plugin, download `Viora.rbxm` from the [GitHub releases](https://github.com/kokossecurity/Viora-Roblox-Plug-In/releases) when a release is available. No Rojo or terminal is required. In Roblox Studio, open the **Plugins Folder** from the Plugins tab, copy `Viora.rbxm` there, and restart Studio if necessary. Viora then appears in the Plugins toolbar. This is a local plugin, not a Marketplace listing. Optional AI features still require the separately configured local companion service.

For development builds, each successful push to `main` uploads a `Viora-rbxm` artifact to its GitHub Actions run. GitHub may require sign-in to download workflow artifacts. The first alpha and subsequent version-tagged builds (`v*`) are published as release assets after validation passes. Each release includes a SHA-256 checksum for verifying the plugin file. If no release has been published yet, use the Actions artifact or build from source below.

## Build from source

Clone the project and enter its folder:

```sh
git clone https://github.com/kokossecurity/Viora-Roblox-Plug-In.git
cd Viora-Roblox-Plug-In
```

With Rokit installed, install the pinned toolchain:

```sh
rokit install
```

Build the plugin as a Roblox model:

```sh
rojo build default.project.json -o Viora.rbxm
```

Move the generated `Viora.rbxm` into the **Plugins Folder** opened from
Roblox Studio's Plugins tab, and restart or reload plugins as needed.
Alternatively, Rojo can install the build directly into the local Studio
plugins directory:

```sh
rojo build default.project.json --plugin Viora.rbxm
```

This is a local development build, **not** a published Marketplace plugin.
A successful build alone does not mean all future features are available.

## Usage

1. Open Roblox Studio with the local Viora plugin installed.
2. In the **Plugins** tab, click the **Viora** toolbar button.
3. Dock, float or resize the panel with Studio's window controls.
4. Hide it using the toolbar, the window close control or **Hide panel**.
5. Inspect StarterGui in the GUI hierarchy section. Click any row to select it in Studio.
   Select items in Studio to see matching rows highlighted; use Refresh hierarchy if needed.
6. Select StarterGui (or clear selection) to create a ScreenGui. Select a GUI container or object to create a compatible child. Click the Class control to cycle compatible classes, then Create child.
7. Select one GUI instance, cycle the Property control, enter a value and click Apply property. Use Studio Undo / Redo to reverse or restore changes.
8. To remove an instance, click Delete selected GUI, review the name and descendant count, then confirm or cancel.
9. If initialization fails, open **View → Output** and check for a Viora warning.

The panel shows its status and version. Inspection is limited to authored
StarterGui content, excludes scripts and unrelated objects, and displays up to
400 items and 32 nesting levels (root children are level zero). World-space
GUI outside StarterGui and live PlayerGui instances are not inspected. AI
proposals remain in the preview until explicitly approved for creation.

### Supported editing

Creation includes ScreenGui, Frame, TextLabel, TextButton, TextBox,
ImageLabel, ImageButton, ScrollingFrame, UICorner, UIStroke, UIListLayout
and UIPadding. Parent compatibility is checked before creation. Property
availability depends on the selected class: Name, Enabled, Visible,
BackgroundTransparency, BackgroundColor3, Position, Size, Text, TextSize,
TextColor3 and TextTransparency. Enter colors as six-digit RGB hex
(e.g. #A080FF), booleans as true or false, and Position or Size as
four comma-separated values (xScale, xOffset, yScale, yOffset).
The editor only changes a single target at a time. Deletion is blocked
if a subtree contains scripts or other non-GUI objects. If a valid Studio
history recording cannot start, no change is attempted.

## Optional local MCP connection

Viora provides a Python stdio MCP server with a private localhost HTTP bridge
for Roblox Studio. It is disabled until explicitly authorized inside the
plugin. The only tools are `get_gui_hierarchy` and `get_selection`, which
return bounded GUI names, classes and nesting from StarterGui. The companion
cannot generate, edit or delete instances or read scripts or text properties.

1. Generate a fresh authorization token locally:

   ```sh
   python3 -c "import secrets; print(secrets.token_hex(32))"
   ```

2. Configure a compatible MCP client to launch `python3` with the absolute
   path to `bridge/server.py` as its argument, and set its
   `VIORA_BRIDGE_TOKEN` environment variable to that token. Do not commit
   the token or put it in a place file. The client owns the server process.
3. Open Viora in Studio Edit mode, paste the same token into **Local MCP
   connection**, click **Authorize read-only session**, and review Studio's
   localhost permission prompt if shown. The input clears after submission.
4. Discover and invoke the tools from the MCP client. Click Disconnect, hide
   the panel, or unload the plugin to stop inspection. A lost session expires
   automatically; reconnect explicitly if needed.

The companion binds only to `127.0.0.1:47681`. The plugin does not accept
arbitrary addresses. MCP runs over newline-delimited stdio JSON-RPC using the
2025-11-25, 2025-06-18 or 2024-11-05 protocol revision; the local HTTP endpoints
are private to the Studio plugin and are not an MCP HTTP transport.
See [local bridge setup and security details](docs/MCP.md).

## Optional AI provider connection

The Prompt to GUI composer is always visible and defaults to GUI proposal mode. You can draft a prompt while disconnected; sending is disabled until an authorized companion reports a configured AI provider. An MCP-only connection does not enable AI. Reconnect after configuring a provider.

AI is disabled by default. Configure a provider or the optional local model router in the companion process
environment before starting it. Set `VIORA_AI_PROVIDER` to `local` for a
locally installed model service or `openai` for the hosted OpenAI API; set
`VIORA_AI_MODEL` to the model identifier. Hosted requests require an API
credential in `VIORA_AI_API_KEY`; it never enters Studio. Router mode uses an explicitly ordered list of trusted local models, endpoint cooldowns and consent for automatic fallback. Hosted free-tier APIs are not bundled. To use the panel
without an external MCP client, start the companion with
`python3 -m bridge.server --studio` from the repository root, with the
bridge token and provider variables already set.

Authorize the local connection in Studio. The panel displays the configured
provider and model. Write a question and choose **Send prompt only** or
**Send prompt + GUI hierarchy**. Each click explicitly authorizes one request
and the indicated data sharing; nothing is sent just by connecting. Advice
is displayed as text and cannot change GUI objects. Switch the mode control
to **GUI proposal (preview)** to ask for a structured design instead.
Disconnecting discards
pending answers, but cannot undo data already transmitted to a provider.

Local mode targets a loopback service (default port 11434) and requires no
hosted credential. Use an installed local model rather than a cloud-backed
model; a local service can itself forward data. Hosted requests may incur
charges and are subject to the provider's data policies. See
[AI provider setup, limitations and privacy](docs/AI_PROVIDERS.md).

## Review and preview AI designs

In GUI proposal mode, describe a new interface and choose **Preview from
prompt only** or **Preview from prompt + GUI hierarchy**. The first sends
only the question; the second explicitly includes the same bounded metadata
as the inspection tools. No request is sent by switching modes.

The companion validates the model's JSON against a versioned allowlist.
Studio independently validates it again before rendering. Supported
proposals contain a single root Frame and up to 19 nested Frame, TextLabel
or TextButton elements. Position and size are normalized to the parent;
colors, transparency and text properties are bounded. Version 2 additionally
supports rounded corners, border strokes, two-color gradients, proportional
padding and responsive horizontal or vertical stacks. Older version 1
proposals remain supported. Managed stacks validate child sizes, spacing and
padding against their parent before rendering. The preview switches between
desktop (16:9) and portrait (9:16) aspect ratios with inert buttons and
approximate text scaling. The review lists names, classes, parent indices,
relative bounds and styling properties.
Invalid or truncated proposals are rejected rather than repaired or executed.

Click **Discard proposal** to remove the temporary preview. Starting a new
request, changing mode, or disconnecting also clears it. The preview never
writes to StarterGui or creates a Studio history entry. Click **Approve and
create new ScreenGui** to create the reviewed hierarchy as a separate GUI.
Existing objects are not replaced. Use Studio Undo / Redo to reverse or restore
the entire creation. If generation fails, Viora cancels the recording and
attempts to remove any newly created objects. See the
[proposal format and validation rules](docs/GUI_PROPOSALS.md).

## AI-assisted editing of existing GUIs

Select one Frame, TextLabel or TextButton under StarterGui in Edit mode.
Cycle the AI mode to **Edit selected GUI**, enter the change you want, and
choose **Send prompt + selected properties & text**. This explicitly shares
the selected object's bounded position, size, background, visibility and
(where applicable) text and text styling with the configured provider, not
its path, descendants or scripts. Do not select objects containing secrets.
Router mode also explicitly authorizes fallback to the listed local services.

Viora shows an approximate before-and-after visual comparison and the exact
proposed property differences. Click **Approve changes to selected GUI**
to apply the review in one undoable history recording. A stale selection,
moved target, or changed original property blocks approval. Discarding,
disconnecting or switching modes clears the review. No AI request can edit
Studio directly; approval is a local action. The scope is one selected
object, not its children, and preview does not reproduce existing decoration
or layout constraints. See [AI editing details](docs/GUI_EDITS.md).

## Project structure

```text
Viora-Roblox-Plug-In/
├── .github/workflows/validate.yml
├── default.project.json
├── bridge/ (server.py, providers.py, proposals.py)
├── rokit.toml
├── src/
│   ├── init.server.luau
│   ├── Core/
│   │   ├── Bootstrap.luau
│   │   ├── Config.luau
│   │   ├── Logger.luau
│   │   ├── HierarchyModel.luau
│   │   ├── PropertyRules.luau
│   │   ├── HistoryTransaction.luau
│   │   ├── BridgeProtocol.luau
│   │   └── ProposalValidator.luau
│   ├── Studio/
│   │   ├── DockController.luau
│   │   ├── HierarchyController.luau
│   │   ├── EditorController.luau
│   │   ├── GuiMutator.luau
│   │   └── BridgeController.luau
│   └── UI/
│       ├── HierarchyView.luau
│       ├── EditorView.luau
│       ├── BridgeView.luau
│       ├── ProposalView.luau
│       ├── Panel.luau
│       └── Theme.luau
├── docs/ARCHITECTURE.md
├── tests/
│   ├── test_scaffold.py
│   ├── test_hierarchy.py
│   ├── test_editor.py
│   ├── test_bridge.py
│   ├── test_providers.py
│   ├── test_proposals.py
│   ├── fixtures/proposals.json
│   └── luau/ (editor.luau, bridge.luau, proposals.luau, generation.luau)
├── LICENSE
└── README.md
```

The root entry script delegates startup to independent Luau modules.
The [architecture notes](docs/ARCHITECTURE.md) describe the module
boundaries and how future systems can be integrated.

## Testing

Run the repository checks from its root:

```sh
python3 -m unittest discover -s tests -v
lune run tests/luau/editor
lune run tests/luau/bridge
lune run tests/luau/proposals
lune run tests/luau/generation
lune run tests/luau/edits
```

These tests verify the Rojo mapping, required files, licensing,
documentation, panel wiring, hierarchy inspection, editing and lifecycle structure.
Python also executes localhost HTTP, MCP protocol and simulated AI provider integration tests without using paid APIs.
Lune executes pure Luau validation, bridge protocol and mocked history transaction tests. Python and Luau share proposal contract fixtures. GitHub Actions additionally
builds the Rojo model. These checks do **not** replace testing the
loaded plugin in Roblox Studio. See the [Studio smoke test](docs/STUDIO_TESTING.md).

## Privacy and safety principles

Viora is designed around developer control. Future network-enabled
features should request access transparently, avoid embedding secrets
into generated game content, and provide review before applying
potentially destructive edits. AI-generated code should never be
treated as automatically trusted.

Viora has no persisted credential storage. The optional local connection
holds its authorization token only in process memory; the token is never
part of generated game objects. Hosted provider credentials are supplied
only to the companion process environment. Viora does not automatically
share prompts or metadata, and does not execute provider output. A connected MCP client receives
project metadata and may forward it to a model provider under its own policies.
Use only clients and local programs you trust.

## Contributing

Issues, bug reports and pull requests are welcome. Keep new features
modular, document observable behavior and include checks when
appropriate. Please do not commit authentication tokens, private place
data or generated binary build artifacts to the repository.

## License

Viora is released under the **GNU General Public License, version 3.0
(GPL-3.0)**. See [LICENSE](LICENSE) for the full text. Redistribution
and modifications must comply with its terms.
