"""Editor integration checks; behavior tests run separately in Luau."""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[1]
def read(path):
    return (ROOT / path).read_text(encoding="utf-8")

class EditorTests(unittest.TestCase):
    def test_edit_scope_and_native_history(self):
        source = read("src/Studio/GuiMutator.luau")
        for token in ("target:IsDescendantOf(root)", "Mutator.inScope(root, target)",
                      'game:GetService("RunService"):IsEdit()', 'game:GetService("ChangeHistoryService")',
                      "Enum.FinishRecordingOperation.Commit", "Enum.FinishRecordingOperation.Cancel"):
            self.assertIn(token, source)
        self.assertIn("Rules.parse(property, raw)", source)
        self.assertIn("table.find(Mutator.properties(target), property)", source)

    def test_creation_checks_class_and_parent_before_recording(self):
        source = read("src/Studio/GuiMutator.luau")
        self.assertIn("if not allowedClasses[class]", source)
        self.assertIn("if not Mutator.canCreate(root, parent, class)", source)
        self.assertIn('if class == "ScreenGui" then return parent == root', source)
        self.assertIn("created.Parent = parent", source)

    def test_delete_is_confirmed_and_revalidated(self):
        controller = read("src/Studio/EditorController.luau")
        mutator = read("src/Studio/GuiMutator.luau")
        for token in ("pending = plan", "ConfirmButton.Activated", "plan.Target ~= selected",
                      "cancelDelete", "Mutator.delete(root, plan)"):
            self.assertIn(token, controller)
        for token in ("current.Parent ~= plan.Parent", "current.Name ~= plan.Name",
                      "current.Count ~= plan.Count", "plan.Descendants[descendant]",
                      "if not isContainer(child)", "plan.Target:Destroy()"):
            self.assertIn(token, mutator)

    def test_editor_lifecycle_and_history_refresh(self):
        controller = read("src/Studio/EditorController.luau")
        dock = read("src/Studio/DockController.luau")
        for token in ("history.OnUndo:Connect", "history.OnRedo:Connect",
                      "selection.SelectionChanged:Connect", "connection:Disconnect()"):
            self.assertIn(token, controller)
        self.assertIn("EditorController.attach(createdWidget, view.Editor)", dock)
        self.assertLess(dock.index("stopEditor()"), dock.index("widget:Destroy()"))

    def test_ci_runs_real_luau_behavior_tests(self):
        workflow = read(".github/workflows/validate.yml")
        self.assertIn("lune run tests/luau/editor", workflow)
        self.assertIn('lune = "lune-org/lune@0.11.2"', read("rokit.toml"))
