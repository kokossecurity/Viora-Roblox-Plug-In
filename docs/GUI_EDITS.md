# AI-assisted GUI editing

The edit mode suggests property changes for one selected, existing Frame,
TextLabel or TextButton under StarterGui. The local companion is not a
mutation service and MCP remains read-only. Requests are optional and
require explicit consent; the provider receives bounded property values
including text when applicable, but no instance identifiers, names, paths,
children, scripts or attributes. Local review displays the selected name.

## Supported property contract

The selected-object metadata is an object containing exactly `class` and
`values`. Values contain all base properties and, for text classes, all
text properties:

| Property | Wire representation |
| --- | --- |
| BackgroundColor3, TextColor3 | Six-digit #RRGGBB |
| BackgroundTransparency, TextTransparency | Integer 0–1000 (thousandths) |
| Visible | Boolean |
| Position, Size | {xs, xo, ys, yo}, scales in thousandths, offsets in pixels |
| Text | At most 200 UTF-8 bytes, no control characters |
| TextSize | Integer 1–100 |

Position scales must be within ±10000 and Size scales within 0–10000.
Offsets are within ±100000. A size axis with zero scale cannot have a
negative offset. Existing unsupported values or RichText objects cannot
be edited in this mode. Colors, scale and transparency are quantized for
the wire contract; raw Roblox values are retained locally for staleness
checks and exact rollback. Property validation occurs independently in
Python and Luau.

The model returns only a versioned property diff:

```json
{"version":1,"summary":"Use a purple background","changes":{"BackgroundColor3":"#7650DD","BackgroundTransparency":100}}
```

Every change key must belong to the supplied selected object's property
allowlist. No creation, deletion, rename, reparent, dynamic property paths,
source code or arbitrary operations are accepted. Unknown keys and invalid
values fail closed; the model cannot invoke the apply action.

## Review and apply

1. Authorize the optional AI connection. Select one supported object in
   StarterGui and cycle to Edit selected GUI.
2. Enter a prompt. Click **Send prompt + selected properties & text**.
   This action explicitly consents to sharing those values with the selected
   provider. No hierarchy is sent for edit mode. Avoid secret-bearing UI.
3. Review the before and after visuals plus exact differences. The visual
   preview uses a reference parent; it does not clone descendants, styles,
   fonts or layout constraints. Layout-managed positions and sizes can be
   overridden in Roblox. It is an approximation, not a screenshot.
4. Approve once using **Approve changes to selected GUI**, or discard.
   A changed selection invalidates the review. The captured target's
   original editable raw property values, parent chain and name are checked
   again immediately before beginning writes. No change occurs if stale.
5. Studio's Undo / Redo reverses or restores the property batch via one
   ChangeHistoryService recording. If a write or commit fails, Viora cancels
   the recording and restores only attempted properties to their captured
   raw values. An uncertain rollback is reported rather than silently ignored.

Preview and remote responses never change the place. Only the local approval
button can invoke the edit transaction. The proposal and reviewed values are
frozen, and approval is consumed once. Switching mode, disconnecting, hiding
the dock, unloading or starting a new request clears review.
