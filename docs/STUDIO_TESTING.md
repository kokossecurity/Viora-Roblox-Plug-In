# Studio smoke test

Test a local Viora model in a disposable blank place.

1. Confirm Viora loads without errors in Output.
2. On first installation, verify the panel is initially closed.
3. Click Viora in Plugins and check the active toolbar state, status and version.
4. Resize to minimum dimensions and check scrolling and text wrapping.
5. Float and dock the panel using Studio controls.
6. Hide via toolbar, window close and Hide panel; reopen after each and check the toolbar state.
7. Reload Studio with the panel open and closed; check restored layout and visibility.
8. Disable and re-enable the plugin; verify there is only one widget and toolbar.
9. Verify no game instances were added, edited or deleted.

## GUI hierarchy inspection

1. In StarterGui, create a ScreenGui with nested Frame, TextButton, UICorner and Folder. Add a LocalScript; verify it is not shown.
2. Open Viora; verify names, classes, nesting and item count. Duplicate names must remain distinct.
3. Click a row and verify Studio selects that exact instance. Select several items in Explorer and confirm their rows highlight. Select an unrelated part; verify zero matching rows.
4. Rename, add, remove and reparent GUI objects within StarterGui; verify the list updates without manually refreshing. Move a GUI out of StarterGui; verify it disappears.
5. Hide the panel, edit StarterGui, reopen and check the refreshed list. Check manual refresh.
6. Add more than 400 visible items or nest beyond depth 32; verify the limit notice and responsive scrolling.
7. Disable the plugin during a burst of hierarchy updates; verify no errors or retained UI.
8. Confirm selecting items does not mark the place dirty or change any instance properties; world GUI outside StarterGui and runtime PlayerGui are intentionally excluded.

CI validates source wiring and packaging; these interactive checks require Studio.
