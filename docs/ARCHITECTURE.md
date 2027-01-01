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
- Prompt processing, AI transports and editing tools are not present yet.

## Expected future boundaries

The Studio UI should not own AI provider credentials or mutate the game
hierarchy directly. A future controller can translate user requests into
validated editing operations, show previews, request permission before
potentially destructive actions and apply changes through Studio services.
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
