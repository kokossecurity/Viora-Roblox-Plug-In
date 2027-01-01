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

## Manual GUI editing

1. In Edit mode, clear selection, create a ScreenGui, and confirm selection and hierarchy update. Create a Frame and TextLabel underneath it.
2. Test class cycling and incompatible selections (e.g. select a Workspace part); verify no attempt to create or edit outside StarterGui.
3. Edit Name, Visible, Text, colors and Position/Size; verify exact values in Properties. Reject malformed colors, unsupported fields, invalid numbers and out-of-range values.
4. Undo and redo each successful creation/edit using Studio history; verify the hierarchy and current property value refresh. A failed operation must not add a successful history entry.
5. Request deletion of a GUI subtree. Cancel first and verify nothing changed; request again and confirm, then undo and redo the deletion.
6. Change selection, rename/reparent the target, add a descendant or hide the panel before confirming; verify stale confirmation cannot delete a changed target. Add a LocalScript or non-GUI object beneath the target; verify deletion is blocked.
7. Start a playtest; verify authored changes are refused. Stop the playtest and confirm normal editing resumes. Disable/reload the plugin and check that all controls and listeners are cleaned up.
8. If another plugin holds a history recording, try an edit and verify no mutation occurs when recording cannot start.

CI validates source wiring, pure Luau behavior and packaging; these interactive checks require Studio.

## Local MCP connection

1. Start a compatible MCP client with the companion configured as described in MCP.md. Verify Studio does not send requests before authorization.
2. Enter an invalid token and confirm it is rejected; use the correct token and approve only the localhost permission if prompted.
3. Discover both tools and inspect a ScreenGui with nested objects. Verify only names, classes and depths are returned; compare selection results to the hierarchy.
4. Select an unrelated Workspace instance and verify it is excluded. Confirm scripts and text property values are not exported.
5. Disconnect, hide the panel, enter Play mode, and unload the plugin in separate tests. Verify calls fail rather than returning data. Reopen and explicitly reconnect.
6. Stop the companion during inspection; confirm the plugin disconnects and no automatic reconnection occurs. Check existing editing and undo/redo behavior remains unchanged.

## AI provider connection

1. Start the companion with providers disabled; verify the manual editor and
   MCP inspection still work, and that no AI send controls appear.
2. Configure a locally installed model as described in AI_PROVIDERS.md and start
   the companion in Studio-only mode. Authorize the read-only session.
3. Check that the selected provider and model are displayed. Connect and wait
   without sending; the provider should receive no request.
4. Type a UI design question, choose Send prompt only, and verify a text answer
   appears. Use a disposable hierarchy, then choose Send prompt + GUI hierarchy;
   verify the request includes only names, classes, nesting and truncation.
5. Attempt a second submission while the first is running. Verify no second
   request is sent. Stop the model service and verify the error is displayed
   without revealing credentials or altering the place.
6. Disconnect, hide the panel, enter Play mode or unload while waiting for an
   answer. Verify no stale answer is shown and reconnect explicitly.
7. For hosted testing, use disposable metadata and an authorized test account
   only if you explicitly approve the potential charges. Verify the configured
   destination is displayed and no API credential appears in Studio.
8. Verify neither AI action modifies GUI objects or Studio history.

## Structured GUI proposal review

1. Configure a test model and authorize a read-only session. Switch to GUI
   proposal mode; verify no provider request occurs during the mode change.
2. Request a menu from prompt only. Verify a proposal has a summary, element
   count, 16:9 preview and per-element review after a valid response.
3. Check nested positions, sizes, colors, transparency and labels against the
   review. Proposed buttons must be inert. Resize the dock; verify scrolling
   and preview clipping and approximate text sizing remain usable.
4. Test a malformed/fenced JSON response, unsupported class, extra property,
   bad parent index and out-of-bounds geometry with a simulated provider.
   No preview should be shown for rejected output.
5. Discard a preview, request a replacement, switch to advice mode, disconnect,
   hide the panel, and unload in separate tests. Old mockups must disappear;
   an in-flight response must not reappear after disconnect.
6. Verify both prompt-only and opt-in metadata paths. Compare StarterGui
   and Studio undo history before and after the entire review. Neither should
   change. Manual editing must still work.

7. Review a valid proposal without approval; verify no authored instance is created.
8. Click **Approve and create new ScreenGui**. Verify exactly one new ScreenGui
   under StarterGui, correct nesting, native buttons, text and styling, and no
   edits to pre-existing GUI. Try another proposal with the same root name;
   verify a unique name.
9. Use Studio Undo, then Redo. Verify the whole hierarchy disappears and
   returns as one action, with existing GUIs unchanged. Double-click approval
   and verify only one GUI is created. Repeat after hiding the panel or
   starting playtest; stale approvals must not create anything.

## Advanced responsive GUI generation

1. Request a version 2 design with horizontal/vertical stacks, corners,
   border strokes, gradients and padding. Compare each property in the review
   and switch between desktop and portrait preview.
2. Reject invalid style ranges, unknown keys, nonzero managed-child position,
   or a layout whose children plus gaps exceed the available bounds.
3. Approve a valid proposal; inspect the native UIListLayout, UICorner,
   UIStroke, UIGradient and UIPadding instances and layout order in Explorer.
   Resize Studio's device emulator across aspect ratios and inspect layout.
4. Undo and redo once; verify the entire new ScreenGui including styling
   components disappears and returns, without touching existing GUIs.
5. Request a version 1 proposal and verify it still previews and creates.

## Selected GUI editing

1. Select one existing Frame or TextButton, request an edit, verify only
   its selected values and text are sent, and verify no changes yet.
2. Compare before/after mockups and diff. Approve; verify only listed
   properties changed, then Undo and Redo the entire batch.
3. Before approval, change a property, selection or parent; verify approval
   is rejected. Test playtest, disconnect, discard and mode change too.
4. Try invalid properties, unsupported objects and RichText, and verify no
   writes. Simulate a provider returning a path, extra key or code; reject.

## Prompt composer connection states

Open a fresh panel without starting the companion. Verify the prompt and GUI proposal mode are visible, drafting works, and send buttons cannot submit. Connect with AI disabled and confirm the draft remains visible and sending stays disabled. Connect with a configured model and confirm both send buttons become available, then disconnect and verify sending is disabled again.
