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
> manual GUI editing. It does not yet include
> AI connectivity, image understanding, GUI generation or code generation.
> Those capabilities are design goals, not features of this build.

## Intended capabilities

### Describe an interface

Viora is intended to interpret natural-language requests and generate native
Roblox UI components such as frames, text labels, buttons, scrolling
containers and layout constraints. Generated results should remain editable
in Roblox Studio's Explorer and Properties tools.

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

AI integration and Model Context Protocol (MCP) interoperability are
planned. Provider configuration, costs and model availability can vary.
Viora itself will not guarantee free inference, and it will not silently
send place content to a remote service. Provider credentials and permissions
will require careful handling.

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
No network requests are made.

The code is intentionally minimal so future functionality can be added
without coupling Studio controls, AI communication and game editing.

## Requirements

- Roblox Studio for loading and testing the plugin.
- [Rojo](https://rojo.space/) for turning the Luau source tree into a
  Roblox model.
- [Rokit](https://github.com/rojo-rbx/rokit) (recommended) for installing
  the tool versions declared in `rokit.toml`.
- Python 3.11 or newer only if you want to run the repository's tests.

## Build and installation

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
GUI outside StarterGui and live PlayerGui instances are not inspected. AI generation is not yet available.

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

## Project structure

```text
Viora-Roblox-Plug-In/
├── .github/workflows/validate.yml
├── default.project.json
├── rokit.toml
├── src/
│   ├── init.server.luau
│   ├── Core/
│   │   ├── Bootstrap.luau
│   │   ├── Config.luau
│   │   ├── Logger.luau
│   │   ├── HierarchyModel.luau
│   │   ├── PropertyRules.luau
│   │   └── HistoryTransaction.luau
│   ├── Studio/
│   │   ├── DockController.luau
│   │   ├── HierarchyController.luau
│   │   ├── EditorController.luau
│   │   └── GuiMutator.luau
│   └── UI/
│       ├── HierarchyView.luau
│       ├── EditorView.luau
│       ├── Panel.luau
│       └── Theme.luau
├── docs/ARCHITECTURE.md
├── tests/
│   ├── test_scaffold.py
│   ├── test_hierarchy.py
│   ├── test_editor.py
│   └── luau/editor.luau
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
```

These tests verify the Rojo mapping, required files, licensing,
documentation, panel wiring, hierarchy inspection, editing and lifecycle structure.
Lune executes pure Luau validation tests and mocked history transaction tests. GitHub Actions additionally
builds the Rojo model. These checks do **not** replace testing the
loaded plugin in Roblox Studio. See the [Studio smoke test](docs/STUDIO_TESTING.md).

## Privacy and safety principles

Viora is designed around developer control. Future network-enabled
features should request access transparently, avoid embedding secrets
into generated game content, and provide review before applying
potentially destructive edits. AI-generated code should never be
treated as automatically trusted.

This foundation has no AI backend, no credential storage and no network
client. You can inspect the complete source before installing it.

## Contributing

Issues, bug reports and pull requests are welcome. Keep new features
modular, document observable behavior and include checks when
appropriate. Please do not commit authentication tokens, private place
data or generated binary build artifacts to the repository.

## License

Viora is released under the **GNU General Public License, version 3.0
(GPL-3.0)**. See [LICENSE](LICENSE) for the full text. Redistribution
and modifications must comply with its terms.
