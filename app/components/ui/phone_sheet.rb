# frozen_string_literal: true

module Ui
  # `sheet_on_phone: true`: below the host's `sm` breakpoint the component is a bottom sheet -- the
  # window's full width, docked to its foot with a rounded top, never taller than 90% of the visible
  # viewport (it scrolls inside), rising from the edge over a dimmed page. From `sm` up nothing
  # changes: every class the option adds is `max-sm:`, so the component renders exactly as without
  # it. Dropdown and Popover include this module; Modal shares FRAME_CLASSES (ui-phone-sheet).
  #
  # The breakpoint lives in CSS alone. A Dropdown or Popover sheet sets `--ui-anchor: none` below
  # `sm`, and ui--anchor stands aside while its floating element computes that, clearing the
  # position it wrote inline, so the sheet's placement is ordinary utilities rather than a fight
  # with inline styles. The dimmed page is the panel's own ::backdrop -- it sits in the top layer as
  # a popover. A ::backdrop is never hit-tested, so the sheet also sets `--ui-overlay: scrim`, and
  # ui--overlay takes a press outside the sheet as a press on the scrim: it closes the sheet and
  # reaches nothing underneath.
  #
  # `sheet_title:` adds a row above the panel's content, shown only as a sheet: the title, which
  # names the panel, and an icon close button (`sheet_close_label:`, chrome).
  module PhoneSheet
    # The sheet's shape, the same on every component that offers it. The radius is the theme's
    # (rounded-xl is --radius plus 4px), and 90dvh is the cap every docked Modal position has.
    FRAME_CLASSES = %w[
      max-sm:inset-x-0 max-sm:top-auto max-sm:bottom-0 max-sm:m-0
      max-sm:w-full max-sm:max-w-none max-sm:max-h-[90dvh] max-sm:overflow-y-auto
      max-sm:rounded-t-xl max-sm:rounded-b-none max-sm:border-x-0 max-sm:border-b-0
    ].join(' ').freeze

    # What a Dropdown or Popover panel adds to the frame: the two signals, its own position, padding
    # clear of the home indicator, the rise from the edge in place of the anchored scale-in, and the
    # dimmed page, which is the Modal's backdrop.
    SHEET_CLASSES = [FRAME_CLASSES, %w[
      max-sm:[--ui-anchor:none] max-sm:[--ui-overlay:scrim] max-sm:fixed
      max-sm:p-4 max-sm:pb-[max(1rem,env(safe-area-inset-bottom))]
      max-sm:origin-bottom max-sm:duration-200
      max-sm:data-[state=closed]:scale-100 max-sm:data-[state=closed]:translate-y-full
      max-sm:data-[state=closing]:scale-100 max-sm:data-[state=closing]:translate-y-full
      max-sm:backdrop:bg-black/50 max-sm:backdrop:backdrop-blur-sm
      max-sm:backdrop:opacity-0 max-sm:data-[state=open]:backdrop:opacity-100
      max-sm:backdrop:transition-opacity max-sm:backdrop:duration-200
    ].join(' ')].join(' ').freeze

    SHEET_HEADER_CLASSES = 'mb-2 flex items-center justify-between gap-3 sm:hidden'
    SHEET_TITLE_CLASSES = 'min-w-0 text-base font-semibold text-popover-foreground'

    def self.included(base)
      base.include(Ui::Glyphs)
      base.include(Ui::Chrome)
      base.chrome_string :sheet_close_label, key: 'sheet.close_label'
    end

    attr_reader :sheet_on_phone, :sheet_title

    def sheet_title_id
      @sheet_title_id ||= "ui-sheet-#{SecureRandom.hex(6)}-title"
    end

    private

    def initialize_sheet(sheet_on_phone, sheet_title, sheet_close_label)
      @sheet_on_phone = sheet_on_phone
      @sheet_title = sheet_title.presence
      @sheet_close_label = sheet_close_label
      return if sheet_on_phone || @sheet_title.nil?

      raise ArgumentError, "#{self.class.name}: sheet_title: is the sheet's title row; it needs sheet_on_phone: true."
    end

    def sheet_classes
      SHEET_CLASSES if sheet_on_phone
    end

    # The title row: shown only as a sheet, so the anchored panel above `sm` is unchanged. The close
    # button is Ui::ModalContentComponent's, so a sheet and a modal close the same way.
    def sheet_header(slot:, action:, role: nil, data: {})
      return unless sheet_title

      close = Ui::ButtonComponent.new(variant: :ghost, size: :icon, class: '-my-1 -me-2 shrink-0', role: role,
                                      aria: { label: sheet_close_label }, data: data.merge(action: action))

      tag.div(data: { slot: slot }, class: SHEET_HEADER_CLASSES) do
        safe_join([tag.p(sheet_title, id: sheet_title_id, class: SHEET_TITLE_CLASSES, data: { slot: "#{slot}-title" }),
                   render(close) { close_glyph }])
      end
    end

    def close_glyph
      render_glyph(safe_join([tag.path(d: 'M18 6 6 18'), tag.path(d: 'm6 6 12 12')]))
    end
  end
end
