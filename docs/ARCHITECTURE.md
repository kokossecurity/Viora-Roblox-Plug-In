# Viora architecture

Viora is a Roblox Studio plugin written in Luau and built with Rojo. The root
of `src/` becomes one plugin `Script`. Its child ModuleScripts are required
relative to that root, so no modules need to live inside a game service.

## Runtime boundaries

- `src/init.server.luau` is the only script that reads the Studio `plugin`
  global. It passes the Plugin instance to the bootstrap explicitly.
- `src/Core/Bootstrap.luau` owns one-time initialization and will eventually
  compose independent subsystems.
- `src/Core/Config.luau` holds stable names, versions and widget identifiers.
- `src/Core/Logger.luau` standardizes diagnostics.
- `src/Studio/DockController.luau` owns the widget, toolbar, visibility
  synchronization, event connections and unload cleanup.
- `src/UI/Panel.luau` mounts native widget content without accessing the
  place hierarchy. `src/UI/Theme.luau` defines its palette.
- `src/Core/HierarchyModel.luau` builds bounded hierarchy snapshots from
  supported StarterGui descendants, without mutations or Studio globals.
- `src/Studio/HierarchyController.luau` owns the StarterGui and Selection
  services, coalesces changes, validates row targets and disconnects listeners
  when hidden or unloaded. Only Studio selection is written.
- `src/UI/HierarchyView.luau` renders snapshots and selection highlights.
- `src/Core/PropertyRules.luau` validates raw values using an explicit property
  allowlist; `src/Core/HistoryTransaction.luau` wraps Studio history recording.
- `src/Studio/GuiMutator.luau` is the only module that mutates authored GUI.
  It checks scope, class compatibility, allowed properties and Edit mode.
  Delete plans bind the selected identity, parent, name and descendant set.
- `src/Studio/EditorController.luau` connects the editor view to selection,
  history and mutation operations, and discards confirmation on selection or
  visibility changes. `src/UI/EditorView.luau` owns editor controls only.
- `src/Core/BridgeProtocol.luau` validates the narrow companion protocol.
- `src/Studio/BridgeController.luau` is the only network-enabled plugin module;
  it creates explicitly authorized, visible/Edit-mode loopback sessions and
  serializes bounded GUI metadata. `src/UI/BridgeView.luau` supplies controls.
- `bridge/server.py` implements MCP stdio request handling and an isolated
  authenticated HTTP bridge with expiring sessions. It does not call editing
  modules or execute model output.
- `bridge/providers.py` implements optional advice and proposal provider connections with
  immutable process configuration, fixed destinations, TLS for hosted requests,
  bounded responses and no model tools. The companion handles one in-flight
  provider request asynchronously, tied to the authorized Studio session.
- The Studio bridge exposes two explicit send actions (prompt only or prompt
  plus bounded hierarchy). Advice remains untrusted display text.
- `bridge/proposals.py` validates versioned, bounded proposal JSON.
  `src/Core/ProposalValidator.luau` independently validates the same contract
  before rendering, with shared test fixtures. `src/UI/ProposalView.luau`
  builds only disposable native widget children using fixed classes; buttons
  are inert TextLabels. No reference to authored place instances is accepted.
  There is no remote proposal apply endpoint or generated code execution.
  The local explicit approval action consumes a frozen reviewed proposal;
  ProposalApplicator and ProposalGeneration build a create-only ScreenGui
  and publish it in one history recording. ProposalStyle maps validated v2
  component data to fixed native classes using a shared adapter for preview
  and generation; both validators enforce layout bounds and style allowlists.

## Expected future boundaries

The Studio UI should not own AI provider credentials or mutate the game
hierarchy directly. The editor controller already uses validated editing operations and explicit
deletion confirmation. Future AI operations must pass through similarly
validated and reviewable boundaries.
Remote AI or MCP connections should be optional, explicit and separate from
the editing layer.

Keep user secrets outside source control and built plugin assets. Never
execute model-generated Luau solely because a provider returned it.

## Repository layout

- `default.project.json`: Rojo plugin model mapping.
- `rokit.toml`: pinned local Rojo toolchain.
- `src/`: plugin runtime entry and modules.
- `tests/`: dependency-free checks for repository structure.
- `.github/workflows/validate.yml`: scaffold checks and Rojo build.

A successful Rojo build confirms packaging, not correct behavior inside
Roblox Studio. Interactive plugin behavior requires the [Studio smoke test](STUDIO_TESTING.md).
The widget is initially closed and lets Studio restore its previous state.
Unloading disconnects listeners and destroys owned UI, including on failed
initialization or unloading during asynchronous widget creation.

The selected-object edit path uses bridge/edits.py and Core/GuiEditPlan.luau
for a separate validated property-diff contract. GuiEditApplicator captures
local instance identity and raw properties; GuiEditView previews isolated
mockups. Only explicit local approval may invoke a single history-recorded
edit transaction. There is no remote mutation endpoint.
