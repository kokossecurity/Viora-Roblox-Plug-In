"""Static contract checks for read-only inspection; Studio smoke tests cover behavior."""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[1] / "src"


def source(path):
    return (ROOT / path).read_text(encoding="utf-8")


class HierarchyTests(unittest.TestCase):
    def test_model_excludes_unrelated_classes_and_bounds_traversal(self):
        model = source("Core/HierarchyModel.luau")
        for token in ('IsA("LayerCollector")', 'IsA("GuiObject")',
                      'IsA("UIComponent")', 'IsA("Folder")',
                      "#rows >= maxRows", "depth > maxDepth",
                      "Truncated = truncated", "table.sort(children"):
            self.assertIn(token, model)
        self.assertNotRegex(model, r"Instance\.new|:Destroy\(|:Clone\(|\.Parent\s*=")

    def test_controller_selection_is_read_only_for_place(self):
        controller = source("Studio/HierarchyController.luau")
        for token in ('game:GetService("StarterGui")', 'game:GetService("Selection")',
                      "target:IsDescendantOf(root)", "selection:Set({ target })",
                      "selection:Get()", "selection.SelectionChanged:Connect"):
            self.assertIn(token, controller)
        self.assertNotRegex(controller, r"Instance\.new|:Destroy\(|:Clone\(|\.Parent\s*=")

    def test_live_updates_are_coalesced_and_cancelled(self):
        controller = source("Studio/HierarchyController.luau")
        for token in ("root.DescendantAdded:Connect", "root.DescendantRemoving:Connect",
                      'GetPropertyChangedSignal("Name")', "AncestryChanged:Connect",
                      "task.delay(0.1", "ticket ~= generation",
                      "disconnectAll(nodeConnections)", "disconnectAll(connections)"):
            self.assertIn(token, controller)

    def test_view_wires_identity_and_multi_selection(self):
        view = source("UI/HierarchyView.luau")
        for token in ("buttons[target] = button", "onSelect(target)",
                      "selectedSet[instance]", "row.ClassName", "row.Depth",
                      "snapshot.Truncated", "RefreshButton = refresh"):
            self.assertIn(token, view)

    def test_dock_owns_inspection_cleanup(self):
        dock = source("Studio/DockController.luau")
        self.assertIn("HierarchyController.attach(createdWidget, view.Hierarchy)", dock)
        self.assertLess(dock.index("stopInspection()"), dock.index("widget:Destroy()"))
        panel = source("UI/Panel.luau")
        self.assertIn("HierarchyView.mount(root, 6)", panel)

    def test_config_has_explicit_limits(self):
        config = source("Core/Config.luau")
        self.assertIn("MaxHierarchyRows = 400", config)
        self.assertIn("MaxHierarchyDepth = 32", config)
