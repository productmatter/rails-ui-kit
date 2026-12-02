## State

ready-for-review

Built 2026-12-01 on `feature/phone-sheet` (PR #14). A first pass shipped the option for SALT. This
pass shaped it as a kit feature: one frame, the signals made public, the spec, and the fixes below.
Every § Acceptance check outside the human gate runs green. Jonathan's check on a physical iPhone
(§ Acceptance checks, human-gate) is still open.

## Done

- **The option.** `sheet_on_phone:` on Dropdown, Popover and a centred Modal; `sheet_title:` and
  `sheet_close_label:` on Dropdown and Popover; the `rails_ui_kit.sheet.close_label` chrome string
  in `en`, the `fr` fixture and on the Internationalization page.
- **One frame.** `Ui::PhoneSheet::FRAME_CLASSES`, used by all three. It replaced two definitions:
  Dropdown and Popover were `85dvh`, Modal `90dvh`.
- **The signals.** `ui--anchor` stands aside on `--ui-anchor: none`, and `ui--overlay` takes a
  press over a `--ui-overlay: scrim` layer. Both are registered as not inheriting, documented in the
  README and on the primitives pages, and recorded in both primitives' specs.
- **Docs.** `/demos/sheets`, linked from the Dropdown, Popover and Modal pages, plus an "On a
  phone" section in the README.
- **Tests.** `test/system/phone_sheet_test.rb` PS1–PS9, the three components' unit tests, and the
  overlay guard test.
- **Checked in iOS Safari** (iPhone 18 Pro in Device Hub). A focused field in a sheet brings the
  sheet up above the keyboard. The click-through and zoom fixes below aren't re-checked on iOS:
  the only way to tap the simulator here moves the user's cursor, and `safaridriver` doesn't see
  the simulator as an automation host. PS9 proves the click-through fix with Chrome touch events.

## In progress

None.

## Last green checkpoint

2026-12-01, `feature/phone-sheet`: `bundle exec rake test`, `bundle exec rake test:system` and
`bundle exec rubocop` green; `specline check` reports nothing for this scope.

## Dead ends

- **Testing the keyboard with the old Simulator app.** On macOS 27 the iOS simulator UI is Device
  Hub (`Xcode.app/Contents/Applications/DeviceHub.app`). A CGEvent clicker taps it, but it moves
  the user's real cursor, so don't use it while someone is at the machine. A headless route
  (`safaridriver` with `safari:useSimulator`) needs Remote Automation switched on in the
  simulator's Safari settings first.

## Corrections

- **Two sheet definitions** (85dvh and 90dvh), a literal `rounded-2xl` radius and a literal
  `size-9` close button, against `ui-component-library` rule 1. Fixed by one frame on the theme's
  radius. — provable — PO review.
- **Double bottom padding** on a Modal sheet: the dialog and `Ui::ModalContentComponent`'s footer
  both cleared the home indicator. The dialog no longer pads. — provable — PO review.
- **A tap on the scrim followed the link under it on iOS.** The click arrived after a swallow that
  ended one task after the release. Fixed by swallowing it until the next press; PS9 taps with a
  touch and failed before the fix. — provable — Device Hub.
- **iOS zoomed into the demo's 14px field** and pushed the close button off-screen. The demo's
  field is 16px below `sm`, and the README says so. — tasteable — Device Hub.
- **`test-system` was red in CI, and wasn't environmental.** Chrome 158 rejects Capybara 3.40's
  `Storage.clearDataForOrigin(origin: '*')`, so every browser test errored in teardown. The harness
  clears storage itself, and pins headless Chrome to light so a Mac in Dark mode gives the same
  answers. — provable — PO review.
