# frozen_string_literal: true

require 'test_helper'

module Ui
  # Choices' `variant: :rows` (ui-choices § Behavior, item 16, amended 2026-12-18): list's markup
  # in one bordered box, with a quieter value at each row's inline-end from `trailing_method:`. The
  # inputs, names, ids, hidden field and carriers are list's; list, card, segmented and chips
  # markup are pinned by ChoicesComponentTest and ChoicesCompactVariantsTest, which nothing here
  # may change.
  class ChoicesRowsTest < ViewComponent::TestCase
    Cadence = Struct.new(:id, :name, :next_one, :note)
    CADENCES = [Cadence.new('on', 'On', 'Next one Thursday', nil),
                Cadence.new('wait', 'Wait 3 days', 'Next one Sunday', 'Pauses after three days'),
                Cadence.new('off', 'Off', nil, nil)].freeze

    def render_rows(**)
      render_inline(Ui::ChoicesComponent.new(name: 'reminders[cadence]', variant: :rows, collection: CADENCES,
                                             value_method: :id, text_method: :name, trailing_method: :next_one, **))
    end

    test 'rows are real radios in a radiogroup, with the indicator and the names and ids list renders' do
      render_rows(checked: 'wait')

      assert_selector "fieldset[role='radiogroup']"
      radios = page.all("input[type='radio'][name='reminders[cadence]']", visible: :all)
      assert_equal %w[on wait off], radios.map(&:value)
      assert_equal(%w[reminders_cadence_on reminders_cadence_wait reminders_cadence_off], radios.map { |r| r[:id] })
      assert radios[1].checked?
      assert_selector "input[type='hidden'][name='reminders[cadence]'][value='']", visible: :all
      assert_selector 'label svg[aria-hidden=true]', count: 3, visible: :all
      radios.each { |radio| refute_includes radio[:class].split, 'sr-only', 'a row keeps its visible indicator' }
    end

    test 'the box is one bordered root with no gap, a rule above every row but the first' do
      render_rows

      classes = page.find('fieldset')[:class].split
      assert_includes classes, 'border'
      assert_includes classes, 'border-border'
      assert_includes classes, 'gap-0'
      refute_includes classes, 'gap-2', 'the stacking gap gives way to the box'
      assert_includes classes, 'grid'

      label = page.first('label')[:class].split
      assert_includes label, 'border-t'
      assert_includes label, 'first-of-type:border-t-0'
    end

    test 'a trailing value sits after the text column and describes its input' do
      render_rows

      label = page.find('label', text: 'On')
      assert_equal 'Next one Thursday', label.find('#reminders_cadence_on-trailing').text
      radio = page.find('#reminders_cadence_on', visible: :all)
      assert_equal 'reminders_cadence_on-label', radio['aria-labelledby'], 'the trailing value is not part of the name'
      assert_equal 'reminders_cadence_on-trailing', radio['aria-describedby']
      assert_equal 'reminders_cadence_on-trailing', label.all('span').last[:id], 'the trailing value is the last thing in the row'
    end

    test 'a row with no trailing value renders none and has no description' do
      render_rows

      assert_no_selector '#reminders_cadence_off-trailing'
      assert_nil page.find('#reminders_cadence_off', visible: :all)['aria-describedby']
    end

    test 'a description line and a trailing value both describe the input, description first' do
      render_rows(description_method: :note)

      radio = page.find('#reminders_cadence_wait', visible: :all)
      assert_equal 'reminders_cadence_wait-description reminders_cadence_wait-trailing', radio['aria-describedby']
      assert_equal 'Pauses after three days', page.find('#reminders_cadence_wait-description').text
    end

    test 'rows without trailing_method: are a boxed list' do
      render_inline(Ui::ChoicesComponent.new(name: 'p', variant: :rows, options: [%w[One 1], %w[Two 2]]))

      assert_selector 'label', count: 2
      assert_no_selector '[id$=-trailing]'
    end

    test 'multiple rows are checkboxes posting name[] with the hidden empty field and a locked carrier' do
      render_rows(multiple: true, checked: %w[on off], disabled_values: ['off'])

      hidden = page.all("input[type='hidden'][name='reminders[cadence][]']", visible: :all).map(&:value)
      assert_equal ['', 'off'], hidden
      boxes = page.all("input[type='checkbox'][name='reminders[cadence][]']", visible: :all)
      assert_equal [true, false, true], boxes.map(&:checked?)
      assert boxes.last.disabled?
      assert_no_selector "fieldset[role='radiogroup']"
    end

    test 'required, disabled and invalid are routed exactly as for list' do
      render_rows(required: true)
      page.all("input[type='radio']", visible: :all).each { |radio| assert radio[:required] }

      render_rows(multiple: true, required: true)
      assert_selector "fieldset[data-controller='ui--choices']"
      assert_no_selector 'input[required]', visible: :all

      render_rows(disabled: true)
      assert_selector 'fieldset[disabled]'

      render_rows(aria: { invalid: true })
      assert_includes page.find('fieldset')[:class].split, 'aria-invalid:border-destructive'
    end

    test 'the row draws the keyboard ring and the input does not, as a card does' do
      render_rows

      label = page.first('label')[:class].split
      assert_includes label, 'has-focus-visible:outline-ring'
      input = page.first("input[type='radio']", visible: :all)[:class].split
      assert_includes input, 'focus-visible:outline-none'
      refute_includes input, 'focus-visible:outline-offset-2'
    end

    test 'size: is accepted at every step and changes nothing on rows' do
      render_rows
      baseline = rendered_content

      %i[xs sm lg xl].push(:'2xl').each do |step|
        render_rows(size: step)
        assert_equal baseline, rendered_content, "rows at size #{step}"
      end
    end

    test 'trailing_method: is refused outside rows, and needs a collection' do
      %i[list card chips].each do |variant|
        error = assert_raises(ArgumentError) do
          render_inline(Ui::ChoicesComponent.new(name: 's', variant: variant, collection: CADENCES, value_method: :id,
                                                 text_method: :name, trailing_method: :next_one))
        end
        assert_includes error.message, 'trailing_method:'
      end

      error = assert_raises(ArgumentError) do
        render_inline(Ui::ChoicesComponent.new(name: 's', variant: :rows, options: %w[A B], trailing_method: :upcase))
      end
      assert_includes error.message, 'trailing_method:'
    end
  end
end
