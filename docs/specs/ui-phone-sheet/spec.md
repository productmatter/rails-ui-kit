---
slug: ui-phone-sheet
type: feature
status: ratified
decider: Jonathan Simmons
blast_radius: medium
size: small
target_model: standard
created: 2026-12-01
loop_budget: 4
---

## Intent

A panel anchored to a button is the wrong shape on a phone. The kit offered no other, so a host
built its own: SALT restyled Dropdown panels into bottom sheets with `!important` utilities
fighting the inline position `ui--anchor` writes, and turned a centred Modal into one with a
stylesheet rule of its own. Both stand-ins broke the same way. A tap on the dimmed page also
clicked whatever was underneath, because a popover's `::backdrop` is painted but never
hit-tested.

Decided 2026-12-01 by Jonathan Simmons: **a sheet on a phone is one option on the components
that float beside a trigger, and on the centred Modal. The breakpoint lives in CSS alone, and the
primitives learn from two CSS custom properties that CSS has taken over.** `--ui-anchor: none`
tells the anchor to stand aside, and `--ui-overlay: scrim` tells the overlay that a press outside
is a press on a scrim. These signals are the reusable part. They follow the ruling that removed
the `matchMedia` primitive (`ui-positioning-and-navigation` § Primitive F): a component that swaps
on a media query carries the query in its own CSS.

Appetite: one option on three components, one frame they share, and the two signals as public
primitive contract.

## Goal

With `sheet_on_phone: true`, a Dropdown, a Popover or a centred Modal is a bottom sheet below the
host's `sm` breakpoint and renders exactly as without the option from `sm` up. All three sheets
share one frame. A tap on a Dropdown or Popover sheet's dimmed page closes it and reaches nothing
underneath. A layer inside a sheet still positions and dismisses as its own.

## Non-goals

- **No change without the option.** Every class the option adds is `max-sm:`-prefixed, and the
  title row is `sm:hidden`.
- **No JavaScript breakpoint.** No `matchMedia`, and no width read in a controller. The
  primitives read only the two custom properties.
- **No swipe-to-dismiss.** A tap on the scrim, the close button, Escape and light dismiss close a
  sheet. Dragging a sheet down is gesture code, and no host has asked for it.
- **No configurable breakpoint.** The breakpoint is the host theme's `sm`. Tailwind needs every
  class written out in the source, so another breakpoint would mean shipping another class set.
- **No global default.** The option is per instance.
- **No keyboard compensation.** A sheet with a field leaves the on-screen keyboard to the
  platform, which handles it (§ Assumptions).
- **Not on Tooltip, Confirm Dialog, or a non-centred Modal.** A hint isn't a sheet, a
  confirmation is an alert, and `:bottom`/`:bottom_full` are already sheets.

## Behavior

### The sheet

1. **`sheet_on_phone: true`** on `Ui::DropdownComponent`, `Ui::PopoverComponent` and
   `Ui::ModalComponent` (`position: :center` only; any other position raises `ArgumentError`).
   Below `sm` the component is full width, docked to the bottom edge, rounded at the top with the
   theme's radius (`rounded-t-xl`), without side or bottom borders, at most `90dvh` tall, and
   scrolls inside. It rises from the bottom edge instead of scaling in. One frame,
   `Ui::PhoneSheet::FRAME_CLASSES`, is used by all three.
2. **From `sm` up, nothing changes.** The rendered classes are the classes without the option,
   plus `max-sm:` classes only.
3. **A Dropdown or Popover sheet dims the page** with its own `::backdrop`, the same scrim as the
   Modal's (`bg-black/50`, `backdrop-blur-sm`). Its padding clears the home indicator
   (`env(safe-area-inset-bottom)`). A Modal sheet adds no bottom padding: as in every docked
   position, the content clears it, and `Ui::ModalContentComponent`'s footer does.
4. **A caller's `max-sm:` class wins** over the sheet's own (`ui-component-library` § Business
   rules, rule 5): `with_panel(class: "max-sm:px-6")` on a Dropdown or Popover, `class:` on a
   Modal.

### The title row

5. **`sheet_title:`** (Dropdown and Popover) adds a row shown only as a sheet: the title
   (`data-slot="<component>-sheet-title"`) and an icon close button, which is
   `Ui::ModalContentComponent`'s. On a Dropdown the title names the panel through
   `aria-labelledby`, at every width, so `label:` with it raises. In a `kind: :menu` the close
   button is a menu item, and the caller's own items are still the ones whose roles the kit
   fills in. `sheet_title:` without `sheet_on_phone: true` raises. The close button's name is the
   chrome string `rails_ui_kit.sheet.close_label`, with `sheet_close_label:` per instance.

### The signals

6. **`ui--anchor` stands aside while its floating element computes `--ui-anchor: none`.** It
   clears the `position`, `left` and `top` it wrote (and a `matchWidth` width), removes
   `data-side` and `data-align`, and writes nothing until the property stops applying. It reads
   the property on every update, so an open panel resized across the breakpoint docks and
   anchors again.
7. **Neither property inherits.** Both are registered with `@property … inherits: false`, so a
   Select inside a sheet still anchors its popup under its control, and a choice in that popup is
   a press inside the sheet.
8. **`ui--overlay` treats a `layer` whose content computes `--ui-overlay: scrim` as one over a
   scrim.** While it is open, a press outside the content is the scrim's. It moves no focus, no
   page handler sees it, and the click it becomes is swallowed. The browser's light dismiss
   closes the layer as it always does. A press on the trigger, which the popover's `source` counts
   as inside, closes it too. The click is swallowed whenever it arrives, because a tap's click
   comes after the touch ends; only the next press, or a cancelled one, ends the swallow. Presses inside a layer opened above it are that layer's own. This is
   `ui--overlay`'s second named document-level listener (`ui-presence-and-overlay-stack`
   § Business rules, rule 3).
9. **Both signals are public.** The primitives' docs pages and the README document them, so a
   host's own widget can hand placement to CSS or sit over a scrim.

### Docs

10. A Sheets on a phone demo page (`/demos/sheets`), linked from the Dropdown, Popover and Modal
    pages, has a menu sheet, a dialog sheet containing a field and a Select, a popover sheet and a
    modal sheet. The README's components and primitives tables and an "On a phone" usage section say
    what the option does and how to override it.

## Business rules

**Must**

1. **One sheet.** Every component offering the option takes its frame from
   `Ui::PhoneSheet::FRAME_CLASSES`. A second definition of the sheet's shape is a defect.
2. **Tokens, not literals** (`ui-component-library` § Business rules, rule 1). The radius is the
   theme's. The close button is sized by the control scale.
3. **Logical utilities only** (`ui-localization-rtl` § Business rules, rule 1).
4. **Chrome in every shipped locale.** The close button's name is in `en`, the `fr` fixture and on
   the Internationalization page (`ui-localization`).
5. **Accessibility is definition of done.** An axe audit passes on an open menu sheet and an open
   dialog sheet. Focus, Escape, light dismiss and the trigger's ARIA behave as they do without the
   option.

**Should**

6. **A host's stand-in comes out.** A host that restyled panels into sheets replaces the restyle
   with the option.

## Assumptions

Inherits `ui-component-library` § Assumptions.

- **Engines that support popover `::backdrop` and registered custom properties** (`@property`):
  Chrome and Edge 114+, Safari 17+, Firefox 125+. In an engine without `@property`, the
  properties inherit, and a layer nested in a sheet would be placed by CSS too. **At a
  contradiction**, raise it with the decider. Don't add a JavaScript breakpoint.
- **The on-screen keyboard is the platform's.** In iOS Safari (iPhone 18 Pro in Device Hub,
  2026-12-01) a focused field in a sheet brings the sheet up above the keyboard with the field in
  view. With a 14px field Safari also zoomed, and the close button went off-screen; the 16px rule
  below prevents the zoom, which hasn't been re-checked on iOS. **At a contradiction** on a physical device (the
  focused field or the close button is unreachable), a keyboard inset is a new scope for every
  docked overlay, the existing `:bottom` Modal positions included, not a patch to this one.
- **A field in a sheet has 16px text on a phone.** iOS Safari zooms the page into a focused
  field with smaller text, and the zoomed sheet runs off the side of the screen, its close
  button with it. The kit's `size: :"2xl"` controls are 16px. The demo's hand-written field is
  `text-base sm:text-sm`, and the README tells hosts.

## Critical files

- `app/components/ui/phone_sheet.rb`: the frame, the Dropdown/Popover sheet, the title row.
- `app/components/ui/dropdown_component.rb`, `popover_component.rb`, `modal_component.rb` and
  their templates.
- `app/assets/stylesheets/rails_ui_kit/components.css`: the `@property` registrations, and the
  centred Modal's transform reading `--modal-center-*`.
- `app/javascript/rails_ui_kit/controllers/anchor_controller.js`, `overlay_controller.js`,
  `dropdown_controller.js`.
- `config/locales/rails_ui_kit.en.yml`, `test/fixtures/locales/rails_ui_kit.fr.yml`.
- `examples/app/views/docs/sheet_demo.html.erb`, the Dropdown, Popover, Modal, i18n and
  primitives pages, `README.md`.
- `test/system/phone_sheet_test.rb`, `test/components/ui/{dropdown,popover,modal}_component_test.rb`,
  `test/javascript/overlay_primitives_test.rb`.

## Acceptance checks

### agent-loopable

- The option adds only `max-sm:` classes; without it there are none; a caller's `max-sm:` class wins; Modal and the Dropdown/Popover sheets share `FRAME_CLASSES`, and the Modal sheet adds no bottom padding; `sheet_title:` renders a title row that names a Dropdown panel and raises beside `label:` or without the option; a menu sheet's close is a menu item; a non-centred Modal raises — run: `bundle exec rake test TEST="test/components/ui/{dropdown,popover,modal}_component_test.rb"`
- `ui--overlay`'s document-level listeners are only the two named ones — run: `bundle exec rake test TEST=test/javascript/overlay_primitives_test.rb`
- The close label is chrome in `en` and `fr` and documented — run: `bundle exec rake test TEST=test/i18n/chrome_contract_test.rb`
- Below `sm` a dropdown dialog sheet is docked, with no anchor-written style, a rounded top and a painted backdrop, and passes axe; a tap on the scrim closes it and no page listener sees the press or the click; a tap on the trigger under the scrim closes it; the close button closes it and focus returns; from `sm` up it is anchored, with no title row and no backdrop, and named by the hidden title; resizing an open panel across `sm` docks and anchors it again; a menu sheet keeps the caller's items, its close is focusable and Arrow/Escape work, and it passes axe; a popover is a sheet below `sm` and anchored above; a centred Modal is docked below `sm` and centred above; a Select inside a sheet anchors its popup and a choice keeps the sheet open — run: `bundle exec rake test:system TEST=test/system/phone_sheet_test.rb`
- A touch tap on the scrim over a link closes the sheet, and no click reaches the page — run: `bundle exec rake test:system TEST=test/system/phone_sheet_test.rb` (PS9)
- Every other browser test stays green — run: `bundle exec rake test:system`

### judgeable

- The README and the primitives pages describe both signals well enough for a host to build its own sheet on them. Judge against § Behavior, items 6–9.

### human-gate

- Jonathan opens `/demos/sheets` on a physical iPhone, taps "Sheet dialog" and then its field:
  the field stays in view above the keyboard, and the sheet can still be closed. A tap on the
  dimmed page over a link closes the sheet and follows nothing. (Device Hub showed the keyboard
  behaviour, and the click-through PS9 now fixes; neither fix is re-checked on iOS.)
- Jonathan judges the four demo sheets as a host's default phone sheet.

## Out of scope / deferred

- **Select's popup as a sheet.** Select-only mode already hands a touch screen the native picker.
  Search mode would be the consumer, and no host needs a searchable select on a phone yet
  (`ui-component-library` § Business rules, rule 0: eligible is not scheduled). The keyboard
  behaviour it depends on is recorded in § Assumptions.
- **Swipe-to-dismiss, a configurable breakpoint, a global default.** See § Non-goals.
