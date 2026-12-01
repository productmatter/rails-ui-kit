# frozen_string_literal: true

require 'test_helper'

module Ui
  class DropdownComponentTest < ViewComponent::TestCase
    test 'renders trigger and panel slots' do
      render_inline(Ui::DropdownComponent.new) do |dropdown|
        dropdown.with_trigger { '<button>Toggle</button>'.html_safe }
        dropdown.with_panel { "<a href='#'>Item</a>".html_safe }
      end

      assert_selector "div[data-controller~='ui--dropdown'][data-controller~='ui--anchor']"
      assert_selector "div[data-ui--dropdown-target='trigger'][data-ui--anchor-target='anchor'] button", text: 'Toggle'
      assert_selector "div[data-ui--dropdown-target='content'][data-ui--anchor-target='floating'] a", text: 'Item', visible: :all
    end

    test 'default kind is menu' do
      render_inline(Ui::DropdownComponent.new) do |dropdown|
        dropdown.with_trigger { 'x' }
        dropdown.with_panel { 'y' }
      end

      assert_selector "div[data-ui--dropdown-kind-value='menu']"
      # A menu's keyboard navigation is ui--roving-focus's.
      assert_selector "div[role='menu'][data-controller='ui--roving-focus']", visible: :all
    end

    # Behaves as Ui::DropdownComponent does outside development and test.
    class LenientDropdownComponent < Ui::DropdownComponent
      def self.raise_on_unknown_variant?
        false
      end
    end

    # kind: :listbox is gone (Ui::SelectComponent replaces it). Falling back silently rendered a
    # wrong-role menu, so an unknown kind is loud where it can be seen.
    test 'an unknown kind, including the removed :listbox, raises in development and test' do
      error = assert_raises(Ui::Base::UnknownVariantError) { Ui::DropdownComponent.new(kind: :listbox) }

      assert_includes error.message, 'kind: :listbox'
      assert_includes error.message, ':menu, :dialog'
    end

    test 'outside development and test an unknown kind logs and renders a menu' do
      log = StringIO.new
      original_logger = Rails.logger
      Rails.logger = ActiveSupport::Logger.new(log)

      render_inline(LenientDropdownComponent.new(kind: :listbox)) do |dropdown|
        dropdown.with_trigger { 'x' }
        dropdown.with_panel { 'y' }
      end

      assert_selector "div[data-ui--dropdown-kind-value='menu']"
      assert_selector "div[role='menu']", visible: :all
      assert_match(/kind: :listbox/, log.string)
    ensure
      Rails.logger = original_logger
    end

    test 'kind and placement accept strings and symbols' do
      render_inline(Ui::DropdownComponent.new(kind: 'dialog', placement: :top_end)) do |dropdown|
        dropdown.with_trigger { 'x' }
        dropdown.with_panel { 'y' }
      end

      assert_selector "div[data-ui--dropdown-kind-value='dialog'][data-ui--anchor-placement-value='top-end']"
    end

    test 'an unknown placement raises in development and test' do
      assert_raises(Ui::Base::UnknownVariantError) { Ui::DropdownComponent.new(placement: 'below') }
    end

    # Opening, closing, light dismiss and the lifecycle events are ui--overlay's, in layer mode.
    test 'the panel is a ui--overlay layer, hidden until opened, and the trigger is its trigger' do
      render_inline(Ui::DropdownComponent.new) do |dropdown|
        dropdown.with_trigger { '<button>Toggle</button>'.html_safe }
        dropdown.with_panel { 'y' }
      end

      assert_selector "div[data-controller~='ui--overlay'][data-ui--overlay-mode-value='layer']" \
                      "[data-ui--overlay-move-focus-value='false'][data-ui--anchor-strategy-value='fixed']"
      assert_selector "div[data-ui--dropdown-target='trigger'][data-ui--overlay-target='trigger']"
      assert_selector "div[data-ui--overlay-target='content'][data-slot='dropdown-panel'][hidden]", visible: :all
      refute_includes page.find("[data-slot='dropdown-panel']", visible: :all)[:class].split, 'z-50'
      assert_nil page.find("[data-ui--dropdown-target='trigger']")['data-action']
    end

    test 'the root carries data-slot, a caller class and forwarded data without losing its controllers' do
      render_inline(Ui::DropdownComponent.new(class: 'inline-block', data: { action: 'ui--overlay:opened->host#track' })) do |dropdown|
        dropdown.with_trigger { 'x' }
        dropdown.with_panel { 'y' }
      end

      root = page.find("div[data-slot='dropdown']")
      assert_selector "[data-slot='dropdown-trigger'] + [data-slot='dropdown-panel']", visible: :all
      assert_equal 'inline-block', root[:class]
      assert_equal 'ui--overlay:opened->host#track', root['data-action']
      assert_equal %w[ui--dropdown ui--overlay ui--anchor], root['data-controller'].split
    end

    test 'with_panel(class:) merges over the panel defaults' do
      render_inline(Ui::DropdownComponent.new) do |dropdown|
        dropdown.with_trigger { 'x' }
        dropdown.with_panel(class: 'bg-muted rounded-none') { 'y' }
      end

      classes = page.find("[data-slot='dropdown-panel']", visible: :all)[:class].split
      assert_includes classes, 'bg-muted'
      refute_includes classes, 'bg-popover'
      refute_includes classes, 'rounded-md'
    end

    test 'content_classes is deprecated, and merges rather than racing the defaults' do
      assert_deprecated(/content_classes: is deprecated; pass with_panel\(class: \.\.\.\)/, RailsUiKit.deprecator) do
        render_inline(Ui::DropdownComponent.new(content_classes: 'bg-muted w-64')) do |dropdown|
          dropdown.with_trigger { 'x' }
          dropdown.with_panel { 'y' }
        end
      end

      classes = page.find("[data-slot='dropdown-panel']", visible: :all)[:class].split
      assert_includes classes, 'bg-muted'
      assert_includes classes, 'w-64'
      refute_includes classes, 'bg-popover'
    end

    test 'with_menu is a deprecated alias of with_panel' do
      assert_deprecated(/with_menu is deprecated; call with_panel/, RailsUiKit.deprecator) do
        render_inline(Ui::DropdownComponent.new) do |dropdown|
          dropdown.with_trigger { 'x' }
          dropdown.with_menu(class: 'w-64') { "<a href='#'>Item</a>".html_safe }
        end
      end

      assert_selector "[data-slot='dropdown-panel'].w-64 a", text: 'Item', visible: :all
    end

    test 'passes placement and offset values' do
      render_inline(Ui::DropdownComponent.new(placement: 'top-end', offset: 8)) do |dropdown|
        dropdown.with_trigger { 'x' }
        dropdown.with_panel { 'y' }
      end

      # Geometry is ui--anchor's, so placement and offset are its values.
      assert_selector "div[data-ui--anchor-placement-value='top-end']"
      assert_selector "div[data-ui--anchor-offset-value='8']"
    end

    test 'label names the content' do
      render_inline(Ui::DropdownComponent.new(kind: :dialog, label: 'Filter results')) do |dropdown|
        dropdown.with_trigger { 'x' }
        dropdown.with_panel { 'y' }
      end

      assert_selector "div[role='dialog'][aria-label='Filter results']", visible: :all
    end

    test 'content has no aria-label without a label' do
      render_inline(Ui::DropdownComponent.new) do |dropdown|
        dropdown.with_trigger { 'x' }
        dropdown.with_panel { 'y' }
      end

      assert_no_selector '[aria-label]', visible: :all
    end

    # sheet_on_phone: (Ui::PhoneSheet) -- a bottom sheet below sm, the anchored panel from sm up.
    test 'sheet_on_phone adds only max-sm classes, and hands placement to CSS through --ui-anchor' do
      render_inline(Ui::DropdownComponent.new(sheet_on_phone: true)) do |dropdown|
        dropdown.with_trigger { '<button>Toggle</button>'.html_safe }
        dropdown.with_panel(class: 'w-72 p-1.5') { 'y' }
      end

      plain = Ui::DropdownComponent.new.panel_wrapper_classes.split
      classes = page.find("[data-slot='dropdown-panel']", visible: :all)['class'].split
      added = classes - plain - %w[w-72 p-1.5]

      assert_includes classes, 'max-sm:[--ui-anchor:none]'
      assert_includes classes, 'max-sm:bottom-0'
      assert_includes classes, 'max-sm:backdrop:bg-black/40'
      # The caller's width and padding stay for sm and up; the sheet's own apply below it.
      assert_includes classes, 'w-72'
      assert_includes classes, 'p-1.5'
      assert(added.all? { |name| name.start_with?('max-sm:') }, "unprefixed sheet classes: #{added.grep_v(/\Amax-sm:/)}")
      assert_no_selector "[data-slot='dropdown-sheet-header']", visible: :all
    end

    test 'without sheet_on_phone the panel carries no sheet classes' do
      render_inline(Ui::DropdownComponent.new) do |dropdown|
        dropdown.with_trigger { 'x' }
        dropdown.with_panel { 'y' }
      end

      refute_match(/max-sm:/, page.find("[data-slot='dropdown-panel']", visible: :all)['class'])
    end

    test 'sheet_title renders a title row the sheet alone shows, and names the panel' do
      render_inline(Ui::DropdownComponent.new(kind: :dialog, sheet_on_phone: true, sheet_title: 'Add person')) do |dropdown|
        dropdown.with_trigger { '<button>Add person</button>'.html_safe }
        dropdown.with_panel { '<input type="search">'.html_safe }
      end

      panel = page.find("[data-slot='dropdown-panel']", visible: :all)
      header = panel.find("[data-slot='dropdown-sheet-header']", visible: :all)
      title = header.find('p', visible: :all)

      assert_includes header['class'].split, 'sm:hidden'
      assert_equal 'Add person', title.text(:all)
      assert_equal title['id'], panel['aria-labelledby']
      assert_nil panel['aria-label']
      close = header.find("button[aria-label='Close']", visible: :all)
      assert_equal 'ui--dropdown#close', close['data-action']
      assert_nil close['role']
      # The header comes first, ahead of the caller's content.
      assert_equal 'dropdown-sheet-header', panel.all('*', visible: :all).first['data-slot']
    end

    test "in a menu the sheet's close is a menu item ui--roving-focus moves to" do
      render_inline(Ui::DropdownComponent.new(sheet_on_phone: true, sheet_title: 'Project')) do |dropdown|
        dropdown.with_trigger { 'x' }
        dropdown.with_panel { "<a href='#'>Edit</a>".html_safe }
      end

      close = page.find("[data-slot='dropdown-sheet-header'] button", visible: :all)
      assert_equal 'menuitem', close['role']
      assert_equal 'item', close['data-ui--roving-focus-target']
    end

    test 'sheet_close_label names the close button' do
      render_inline(Ui::DropdownComponent.new(sheet_on_phone: true, sheet_title: 'Filter', sheet_close_label: 'Done')) do |dropdown|
        dropdown.with_trigger { 'x' }
        dropdown.with_panel { 'y' }
      end

      assert_selector "[data-slot='dropdown-sheet-header'] button[aria-label='Done']", visible: :all
    end

    test 'sheet_title needs sheet_on_phone, and replaces label' do
      error = assert_raises(ArgumentError) { Ui::DropdownComponent.new(sheet_title: 'Filter') }
      assert_includes error.message, 'sheet_on_phone: true'

      error = assert_raises(ArgumentError) { Ui::DropdownComponent.new(sheet_on_phone: true, sheet_title: 'Filter', label: 'Filter') }
      assert_includes error.message, 'label: and sheet_title:'
    end
  end
end
