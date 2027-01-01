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

CI validates source wiring and packaging; these interactive checks require Studio.
