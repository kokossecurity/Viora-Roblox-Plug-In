"""Fast, dependency-free checks for the Viora source foundation."""

import json
from pathlib import Path
import re
import tomllib
import unittest


ROOT = Path(__file__).resolve().parents[1]


def source(path: str) -> str:
    return (ROOT / path).read_text(encoding="utf-8")


class ScaffoldTests(unittest.TestCase):
    def test_rojo_project_maps_to_plugin_script(self) -> None:
        project = json.loads(source("default.project.json"))
        self.assertEqual(project["name"], "Viora")
        self.assertEqual(project["tree"], {"$path": "src"})
        self.assertTrue((ROOT / "src/init.server.luau").is_file())

    def test_entrypoint_requires_bootstrap_and_passes_plugin(self) -> None:
        entrypoint = source("src/init.server.luau")
        self.assertIn("require(script.Core.Bootstrap)", entrypoint)
        self.assertIn("Bootstrap.start(plugin)", entrypoint)
        self.assertIn("--!strict", entrypoint)

    def test_core_modules_exist_and_are_strict(self) -> None:
        for name in ("Bootstrap", "Config", "Logger"):
            with self.subTest(module=name):
                self.assertIn(
                    "--!strict", source(f"src/Core/{name}.luau")
                )

    def test_bootstrap_initialization_is_idempotent(self) -> None:
        bootstrap = source("src/Core/Bootstrap.luau")
        self.assertIn("if initialized then", bootstrap)
        self.assertIn("initialized = true", bootstrap)

    def test_studio_plugin_not_assumed_in_core_modules(self) -> None:
        for path in (ROOT / "src/Core").glob("*.luau"):
            with self.subTest(path=path.name):
                self.assertNotRegex(
                    path.read_text(encoding="utf-8"),
                    r"(?m)^\s*(?:local\s+\w+\s*=\s*)?plugin\s*[:=]",
                )

    def test_network_is_isolated_and_no_dynamic_execution(self) -> None:
        for path in (ROOT / "src").rglob("*.luau"):
            runtime = path.read_text(encoding="utf-8")
            self.assertNotRegex(runtime, r"loadstring")
            if path.name != "BridgeController.luau":
                self.assertNotRegex(runtime, r"HttpService|HttpGet|PostAsync|RequestAsync")

    def test_dock_controller_wiring(self) -> None:
        controller = source("src/Studio/DockController.luau")
        for token in (
            "CreateDockWidgetPluginGuiAsync(Config.WidgetId, info)",
            "Enum.InitialDockState.Right",
            "CreateToolbar(Config.Name)",
            'GetPropertyChangedSignal("Enabled")',
            "button:SetActive(createdWidget.Enabled)",
            "createdWidget:BindToClose",
            "setVisible(not createdWidget.Enabled)",
            "view.CloseButton.Activated:Connect",
        ):
            self.assertIn(token, controller)

    def test_unload_cleanup(self) -> None:
        controller = source("src/Studio/DockController.luau")
        self.assertLess(controller.index("Unloading:Connect(dispose)"),
                        controller.index("CreateDockWidgetPluginGuiAsync"))
        for token in ("connection:Disconnect()", "widget:Destroy()",
                      "toolbar:Destroy()", "createdWidget:Destroy()",
                      "if disposed then", "dispose()"):
            self.assertIn(token, controller)

    def test_panel_is_scrollable_and_mounted_inside_widget(self) -> None:
        panel = source("src/UI/Panel.luau")
        self.assertIn('Instance.new("ScrollingFrame")', panel)
        self.assertIn("Enum.AutomaticSize.Y", panel)
        self.assertIn("root.Parent = widget", panel)
        self.assertIn("CloseButton = close", panel)
        self.assertNotRegex(panel, r"game:GetService|workspace\.|StarterGui")

    def test_bootstrap_connects_existing_architecture(self) -> None:
        self.assertIn("pcall(DockController.start, studioPlugin)",
                      source("src/Core/Bootstrap.luau"))

    def test_toolchain_is_pinned(self) -> None:
        tools = tomllib.loads(source("rokit.toml"))["tools"]
        self.assertEqual(tools["rojo"], "rojo-rbx/rojo@7.8.1")

    def test_license_remains_gplv3(self) -> None:
        license_text = source("LICENSE")
        self.assertIn("GNU GENERAL PUBLIC LICENSE", license_text)
        self.assertIn("Version 3, 29 June 2007", license_text)

    def test_readme_is_extended_and_has_no_internal_roadmap(self) -> None:
        readme = source("README.md")
        self.assertGreater(len(readme.splitlines()), 100)
        self.assertIsNone(
            re.search(r"(?i)\bbricks?\b|\broadmap\b|\bmilestones?\b", readme)
        )
        self.assertIn("does not yet include", readme)
        self.assertIn("GNU General Public License", readme)

    def test_ci_validates_and_builds_rojo_plugin(self) -> None:
        workflow = source(".github/workflows/validate.yml")
        self.assertIn("unittest discover -s tests -v", workflow)
        self.assertIn("rojo build default.project.json", workflow)
        self.assertIn("test -s build/Viora.rbxm", workflow)


if __name__ == "__main__":
    unittest.main()
