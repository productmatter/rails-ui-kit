# frozen_string_literal: true

module Ui
  class ModalComponent < Ui::Base
    # Enter and exit are keyed off the data-state ui--presence sets, so the dialog and its
    # ::backdrop animate out before ui--overlay closes the dialog.
    BASE_CLASSES = %w[
      fixed p-0 m-0 max-h-none max-w-none
      bg-popover text-popover-foreground border border-border shadow-2xl
      opacity-0 data-[state=open]:opacity-100 transition-all duration-300 ease-in-out focus-visible:outline-none
      backdrop:bg-black/50 backdrop:backdrop-blur-sm backdrop:opacity-0 data-[state=open]:backdrop:opacity-100
      backdrop:transition-opacity backdrop:duration-300 backdrop:ease-in-out
    ].freeze

    DEFAULT_WIDE = 'w-full sm:w-[42rem]'
    DEFAULT_NARROW = 'w-full sm:w-[32rem]'
    MAX_WIDE = 'max-w-full sm:max-w-[42rem]'
    MAX_NARROW = 'max-w-full sm:max-w-[32rem]'

    # A sheet docked to the top or bottom edge stops short of the opposite edge and scrolls itself,
    # so a long one never pushes its header or footer out of reach under the scroll lock. dvh, not
    # vh: on a phone, vh is the viewport with the browser's toolbars hidden, which is taller than
    # what is visible while they show. The side panels are h-dvh for the same reason.
    SHEET_MAX_HEIGHT = 'max-h-[90dvh]'

    # Centred horizontally with auto inline margins, not `left-1/2` and a translate: a fixed
    # element's `left` follows the inline start in a right-to-left document, which put a centred
    # Modal half off-screen (docs/specs/ui-stress-page/status.md).
    POSITION_CLASSES = {
      center: [
        'top-1/2', 'inset-x-0', 'mx-auto', 'modal-center-hidden',
        DEFAULT_WIDE, MAX_WIDE, 'max-h-[90vh]',
        'rounded-none sm:rounded-lg', 'overflow-y-auto'
      ].freeze,
      full_screen: [
        'inset-4', 'sm:inset-6', 'modal-full-screen-hidden',
        'w-auto', 'h-auto', 'rounded-lg', 'overflow-y-auto'
      ].freeze,
      right: [
        'inset-y-0', 'right-0', 'left-auto', 'modal-right-hidden',
        'h-dvh', DEFAULT_NARROW, MAX_NARROW,
        'rounded-none', 'overflow-y-auto'
      ].freeze,
      left: [
        'inset-y-0', 'left-0', 'right-auto', 'modal-left-hidden',
        'h-dvh', DEFAULT_NARROW, MAX_NARROW,
        'rounded-none', 'overflow-y-auto'
      ].freeze,
      top: [
        'top-0', 'inset-x-0', 'mx-auto', 'modal-top-hidden',
        DEFAULT_WIDE, MAX_WIDE, SHEET_MAX_HEIGHT,
        'rounded-none sm:rounded-b-lg', 'overflow-y-auto'
      ].freeze,
      top_full: [
        'top-0', 'left-0', 'right-0', 'modal-top-full-hidden',
        'w-full', SHEET_MAX_HEIGHT, 'rounded-b-lg', 'overflow-y-auto'
      ].freeze,
      bottom: [
        'bottom-0', 'top-auto', 'inset-x-0', 'mx-auto', 'modal-bottom-hidden',
        DEFAULT_WIDE, MAX_WIDE, SHEET_MAX_HEIGHT,
        'rounded-none sm:rounded-t-lg', 'overflow-y-auto'
      ].freeze,
      bottom_full: [
        'bottom-0', 'top-auto', 'left-0', 'right-0', 'modal-bottom-full-hidden',
        'w-full', SHEET_MAX_HEIGHT, 'rounded-t-lg', 'overflow-y-auto'
      ].freeze
    }.freeze

    POSITIONS = POSITION_CLASSES.keys.freeze

    # sheet_on_phone: a centred dialog that is a bottom sheet below sm -- full width, docked to the
    # window's foot with a rounded top, padded clear of the home indicator, rising from the edge --
    # and the centred dialog from sm up. The rise moves the offsets modal-center-hidden's transform
    # reads (components.css); every class here is max-sm:, so the breakpoint is the host's sm.
    PHONE_SHEET_CLASSES = %w[
      max-sm:[--modal-center-from:100%] max-sm:[--modal-center-to:0%] max-sm:[--modal-center-scale:1]
      max-sm:top-auto max-sm:bottom-0 max-sm:max-h-[90dvh]
      max-sm:rounded-t-2xl max-sm:rounded-b-none max-sm:border-x-0 max-sm:border-b-0
      max-sm:pb-[env(safe-area-inset-bottom)]
    ].join(' ').freeze

    # Raised, when require_content_component is on, by a modal whose content isn't a
    # Ui::ModalContentComponent at its root.
    class MissingContentError < StandardError; end

    # Off by default, so nothing changes for a host that doesn't ask. On, it enforces structure:
    # a modal's content must start with a Ui::ModalContentComponent's <turbo-frame> -- the first
    # element inside the dialog, whitespace and comments aside -- or rendering raises. That catches
    # hand-rolled content, and a content component buried inside hand-rolled chrome.
    #
    # It does not, and can't, prevent a re-mount. A response that renders Ui::ModalComponent again
    # passes the check like any other modal; what prevents re-mounts is the pattern, in which every
    # response after the open renders the content component on its own (ui-modal-content
    # § Behavior, item 10). Set it where a reload re-runs it:
    #
    #   # config/initializers/rails_ui_kit.rb
    #   Rails.application.config.to_prepare do
    #     Ui::ModalComponent.require_content_component = Rails.env.local?
    #   end
    class_attribute :require_content_component, instance_writer: false, default: false

    # The <dialog> is the modal's root in Ui::Base's sense: `data-slot`, a caller's `class:` and any
    # forwarded attribute (aria: { labelledby: 'heading-id' } or { label: 'Command palette' } to name
    # it) land there. Its controllers sit on the wrapper, which is where ui--overlay's events fire.
    data_slot 'modal'

    class_variants(
      base: BASE_CLASSES.join(' '),
      variants: { position: POSITION_CLASSES.transform_values { |classes| classes.join(' ') } },
      defaults: { position: :center }
    )

    include Ui::Chrome

    # The prompt a dirty modal shows before it discards: chrome, so it falls through to
    # rails_ui_kit.modal.* when the call site doesn't name it (ui-localization § Behavior, item 2).
    chrome_string :unsaved_changes_title, key: 'modal.unsaved_changes_title'
    chrome_string :unsaved_changes_message, key: 'modal.unsaved_changes_message'

    attr_reader :position, :track_changes, :close_on_backdrop, :sheet_on_phone

    # max_width: is kept for one release, merged the way class: is rather than replacing the width.
    def initialize(position: :center, track_changes: false, close_on_backdrop: true, max_width: nil,
                   unsaved_changes_title: nil, unsaved_changes_message: nil, sheet_on_phone: false, **html_attributes)
      @unsaved_changes_title = unsaved_changes_title
      @unsaved_changes_message = unsaved_changes_message
      @position = position
      @track_changes = track_changes
      @close_on_backdrop = close_on_backdrop
      @sheet_on_phone = sheet_on_phone
      if sheet_on_phone && position.to_s != 'center'
        raise ArgumentError, "#{self.class.name}: sheet_on_phone: turns a centred dialog into a sheet on a phone; " \
                             "position: :#{position} doesn't take it (:bottom is already a sheet)."
      end

      # Ahead of the caller's class:, so a class: that contradicts max_width: or the sheet wins.
      max_width = deprecated_class_keyword(:max_width, max_width, 'class:')
      sheet = PHONE_SHEET_CLASSES if sheet_on_phone
      super(**html_attributes, class: [max_width, sheet, html_attributes[:class]].compact_blank.presence)
    end

    def variant_values
      { position: position }
    end

    # The content's opening tag, past any whitespace and HTML comments.
    CONTENT_ROOT = /\A(?:\s|<!--.*?-->)*<turbo-frame\b[^>]*\sdata-slot="modal-content"/m

    # Reads the rendered HTML rather than the block, so content a partial or another component
    # renders counts. Rendering content here memoizes it; the template doesn't render it twice.
    def before_render
      return unless require_content_component
      return if CONTENT_ROOT.match?(content.to_s)

      raise MissingContentError,
            "#{self.class.name}.require_content_component is on, and this modal's content doesn't start with a " \
            'Ui::ModalContentComponent. Render the content through ' \
            'Ui::ModalContentComponent.new(id: "<resource>_modal_content", title: ...) as the first thing inside ' \
            'the modal -- not wrapped in markup of your own -- and name the modal with ' \
            'aria: { labelledby: content.title_id }.'
    end

    def controller_data
      {
        data: {
          controller: 'ui--modal ui--overlay',
          'ui--modal-track-changes-value': track_changes,
          'ui--modal-close-on-backdrop-value': close_on_backdrop,
          'ui--modal-unsaved-changes-title-value': unsaved_changes_title,
          'ui--modal-unsaved-changes-message-value': unsaved_changes_message,
          'ui--overlay-mode-value': 'modal',
          'ui--overlay-open-value': true,
          'ui--overlay-scroll-lock-value': true,
          action: 'ui--overlay:dismiss->ui--modal#guardDismiss:self ' \
                  'ui--overlay:closed->ui--modal#remove:self'
        }
      }
    end

    def dialog_attributes
      root_attributes(data: { 'ui--overlay-target': 'content' })
    end
  end
end
