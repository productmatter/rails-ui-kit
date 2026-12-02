# frozen_string_literal: true

require 'test_helper'

module Ui
  class ModalComponentTest < ViewComponent::TestCase
    # The wrapper's own behaviour, rendered with throwaway content. The docs app runs with
    # require_content_component on; the strict-mode tests below set it explicitly.
    setup do
      @require_content_component = Ui::ModalComponent.require_content_component
      Ui::ModalComponent.require_content_component = false
    end

    teardown { Ui::ModalComponent.require_content_component = @require_content_component }

    test 'renders a dialog with default center position' do
      render_inline(Ui::ModalComponent.new) { 'hello' }

      assert_selector "div[data-controller~='ui--modal'][data-controller~='ui--overlay']" \
                      "[data-ui--overlay-mode-value='modal'][data-ui--overlay-open-value='true']" \
                      "[data-ui--overlay-scroll-lock-value='true']"
      assert_selector "dialog[data-ui--overlay-target='content']"
      assert_includes page.find('dialog')[:class], 'backdrop:bg-black/50'
      assert_includes page.find('dialog')[:class], 'modal-center-hidden'
      assert_text 'hello'
    end

    test 'applies position-specific class for :right' do
      render_inline(Ui::ModalComponent.new(position: :right))

      assert_includes page.find('dialog')[:class], 'modal-right-hidden'
    end

    test 'honors custom max_width' do
      assert_deprecated(RailsUiKit.deprecator) { render_inline(Ui::ModalComponent.new(max_width: 'max-w-2xl')) }

      assert_includes page.find('dialog')[:class], 'max-w-2xl'
    end

    # Behaves as Ui::ModalComponent does outside development and test.
    class LenientModalComponent < Ui::ModalComponent
      def self.raise_on_unknown_variant?
        false
      end
    end

    test 'an unknown position raises in development and test, naming the positions' do
      error = assert_raises(Ui::Base::UnknownVariantError) { render_inline(Ui::ModalComponent.new(position: :nope)) }

      assert_includes error.message, 'position: :nope'
      assert_includes error.message, ':bottom_full'
    end

    test 'outside development and test an unknown position logs and renders center' do
      log = StringIO.new
      original_logger = Rails.logger
      Rails.logger = ActiveSupport::Logger.new(log)

      render_inline(LenientModalComponent.new(position: :nope))

      assert_includes page.find('dialog')[:class], 'modal-center-hidden'
      assert_match(/position: :nope/, log.string)
    ensure
      Rails.logger = original_logger
    end

    test 'a position given as a string resolves' do
      render_inline(Ui::ModalComponent.new(position: 'right'))

      assert_includes page.find('dialog')[:class], 'modal-right-hidden'
    end

    test 'the dialog carries data-slot and a caller class merged over its defaults' do
      render_inline(Ui::ModalComponent.new(class: 'sm:w-96 sm:rounded-none'))

      classes = page.find("dialog[data-slot='modal']")[:class].split
      assert_includes classes, 'sm:w-96'
      refute_includes classes, 'sm:w-[42rem]'
      refute_includes classes, 'sm:rounded-lg'
    end

    test 'data and aria attributes forward to the dialog without detaching its overlay target' do
      render_inline(Ui::ModalComponent.new(data: { testid: 'edit' }, aria: { describedby: 'hint' }))

      assert_selector "dialog[data-testid='edit'][aria-describedby='hint'][data-ui--overlay-target='content']"
    end

    test 'max_width is deprecated, and merges ahead of class' do
      assert_deprecated(/max_width: is deprecated; pass class:/, RailsUiKit.deprecator) do
        render_inline(Ui::ModalComponent.new(max_width: 'max-w-md sm:max-w-md', class: 'sm:max-w-lg'))
      end

      classes = page.find('dialog')[:class].split
      assert_includes classes, 'max-w-md'
      assert_includes classes, 'sm:max-w-lg'
      refute_includes classes, 'max-w-full'
      refute_includes classes, 'sm:max-w-md'
    end

    test 'passes track_changes through to data values' do
      render_inline(Ui::ModalComponent.new(track_changes: true))

      assert_selector "div[data-ui--modal-track-changes-value='true']"
    end

    test 'names the dialog from a heading id via aria labelledby' do
      render_inline(Ui::ModalComponent.new(aria: { labelledby: 'edit-title' })) { '<h2 id="edit-title">Edit</h2>'.html_safe }

      assert_selector "dialog[aria-labelledby='edit-title']"
      assert_no_selector 'dialog[aria-label]'
    end

    test 'renders no aria naming attributes by default' do
      render_inline(Ui::ModalComponent.new)

      assert_no_selector 'dialog[aria-labelledby], dialog[aria-label]'
    end

    test 'names the dialog with an aria label when there is no visible title' do
      render_inline(Ui::ModalComponent.new(aria: { label: 'Command palette' }))

      assert_selector "dialog[aria-label='Command palette']"
      assert_no_selector 'dialog[aria-labelledby]'
    end

    test 'carries the translated unsaved-changes confirm title and message for ui--modal to read' do
      render_inline(Ui::ModalComponent.new(track_changes: true)) { 'hello' }

      assert_selector "div[data-ui--modal-unsaved-changes-title-value='#{I18n.t('rails_ui_kit.modal.unsaved_changes_title')}']"
      assert_selector "div[data-ui--modal-unsaved-changes-message-value='#{I18n.t('rails_ui_kit.modal.unsaved_changes_message')}']"
    end

    # require_content_component (ui-modal-content § Behavior, item 10): it enforces structure. The
    # content must start with the content component's frame, past whitespace and comments, however
    # the content was rendered.

    def with_required_content(value: true)
      original = Ui::ModalComponent.require_content_component
      Ui::ModalComponent.require_content_component = value
      yield
    ensure
      Ui::ModalComponent.require_content_component = original
    end

    def render_in_view(template)
      vc_test_controller.view_context.render(inline: template)
    end

    test 'the docs app keeps its own rule: strict mode is on in development and test' do
      # Read before this file's setup turned it off.
      assert @require_content_component, 'examples/config/initializers/rails_ui_kit.rb turns it on'
    end

    test 'strict mode off renders any content' do
      with_required_content(value: false) do
        render_inline(Ui::ModalComponent.new) { '<div class="p-6">Hand-rolled</div>'.html_safe }
      end

      assert_text 'Hand-rolled'
    end

    test 'strict mode raises for content without Ui::ModalContentComponent, naming the fix' do
      with_required_content do
        error = assert_raises(Ui::ModalComponent::MissingContentError) do
          render_inline(Ui::ModalComponent.new) { '<div class="p-6">Hand-rolled</div>'.html_safe }
        end

        assert_includes error.message, 'Ui::ModalContentComponent.new(id:'
        assert_includes error.message, 'require_content_component'
      end
    end

    test 'strict mode raises for a modal with no content at all' do
      with_required_content do
        assert_raises(Ui::ModalComponent::MissingContentError) { render_inline(Ui::ModalComponent.new) }
      end
    end

    test 'strict mode renders a modal whose content is Ui::ModalContentComponent' do
      with_required_content do
        content = Ui::ModalContentComponent.new(id: 'project_modal_content', title: 'Edit project')
        render_inline(Ui::ModalComponent.new(aria: { labelledby: content.title_id })) do
          content.render_in(vc_test_controller.view_context)
        end

        assert_selector "dialog[aria-labelledby='project_modal_content_title'] > turbo-frame#project_modal_content"
        assert_selector '#project_modal_content_title', text: 'Edit project'
      end
    end

    test 'strict mode counts the content component however it was rendered, past whitespace and comments' do
      with_required_content do
        render_inline(Ui::ModalComponent.new) do
          render_in_view(%(\n  <!-- from a partial -->\n  <%= render Ui::ModalContentComponent.new(id: "from_a_template") %>))
        end

        assert_selector "dialog > turbo-frame#from_a_template[data-slot='modal-content']"
      end
    end

    test 'strict mode raises for a content component buried inside hand-rolled chrome' do
      with_required_content do
        assert_raises(Ui::ModalComponent::MissingContentError) do
          render_inline(Ui::ModalComponent.new) do
            render_in_view('<div class="p-6"><h2>Mine</h2><%= render Ui::ModalContentComponent.new(id: "buried") %></div>')
          end
        end
      end
    end

    test 'a subclass inherits the setting' do
      with_required_content do
        assert LenientModalComponent.require_content_component
      end
    end

    test 'switching I18n.locale changes the confirm title and message values' do
      I18n.with_locale(:fr) do
        render_inline(Ui::ModalComponent.new(track_changes: true)) { 'hello' }

        assert_selector "div[data-ui--modal-unsaved-changes-title-value='Modifications non enregistrées']"
        assert_selector "div[data-ui--modal-unsaved-changes-message-value='Vous avez des modifications non enregistrées. Voulez-vous vraiment fermer ?']"
      end
    end

    # sheet_on_phone: a centred dialog below sm is a bottom sheet; from sm up the classes are the
    # centred dialog's.
    test 'sheet_on_phone adds max-sm classes only' do
      render_inline(Ui::ModalComponent.new(sheet_on_phone: true, class: 'w-full sm:w-[28rem]')) { 'hello' }
      sheet = page.find('dialog', visible: :all)['class'].split

      render_inline(Ui::ModalComponent.new(class: 'w-full sm:w-[28rem]')) { 'hello' }
      plain = page.find('dialog', visible: :all)['class'].split

      added = sheet - plain
      assert_includes added, 'max-sm:bottom-0'
      assert_includes added, 'max-sm:[--modal-center-from:100%]'
      assert_includes sheet, 'modal-center-hidden'
      assert_empty plain - sheet
      assert(added.all? { |name| name.start_with?('max-sm:') })
    end

    # One sheet (ui-phone-sheet § Business rules, rule 1): the Modal's frame is the Dropdown's and
    # Popover's, and the home indicator is the content's to clear, not the dialog's.
    test "a modal sheet is in the same frame as a dropdown's, with no bottom padding of its own" do
      render_inline(Ui::ModalComponent.new(sheet_on_phone: true)) { 'hello' }
      classes = page.find('dialog', visible: :all)['class'].split

      frame = Ui::PhoneSheet::FRAME_CLASSES.split
      assert_empty frame - classes
      assert_empty frame - Ui::PhoneSheet::SHEET_CLASSES.split
      assert_includes frame, 'max-sm:rounded-t-xl'
      refute(classes.any? { |name| name.include?('safe-area') }, 'the dialog pads for the home indicator')
    end

    test "a caller's max-sm class wins over the sheet's own" do
      render_inline(Ui::ModalComponent.new(sheet_on_phone: true, class: 'max-sm:rounded-t-[22px]')) { 'hello' }
      classes = page.find('dialog', visible: :all)['class'].split

      assert_includes classes, 'max-sm:rounded-t-[22px]'
      refute_includes classes, 'max-sm:rounded-t-xl'
    end

    test 'sheet_on_phone is for the centred dialog only' do
      error = assert_raises(ArgumentError) { Ui::ModalComponent.new(position: :right, sheet_on_phone: true) }
      assert_includes error.message, 'position: :right'
    end
  end
end
