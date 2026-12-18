# frozen_string_literal: true

require 'application_system_test_case'
require_relative 'choices_helpers'

# Choices' `variant: :rows` in the browser (ui-choices § Behavior, item 16, amended 2026-12-18), on
# the Choices page's rows demo: list's inputs in one bordered box, each row a 56px target the whole
# row answers to, with a trailing value at the inline-end. What these prove is the geometry, the
# measured colours and that nothing the platform gives a list was lost.
class ChoicesRowsTest < ApplicationSystemTestCase
  include ChoicesHelpers

  LONG_LABEL = 'Every weekday morning, unless the office is closed for a public holiday in your state'
  LONG_TRAILING = 'Next one Thursday the twenty-fourth of December, after nine in the morning'

  teardown { page.driver.browser.execute_cdp('Emulation.clearDeviceMetricsOverride') }

  setup do
    visit choices_path
    disable_transitions
    page.execute_script("document.getElementById('choices-rows-preview').scrollIntoView({ block: 'center' })")
  end

  def row_of(id)
    "label:has(##{id})"
  end

  def rect(selector)
    box = page.evaluate_script('document.querySelector(arguments[0]).getBoundingClientRect().toJSON()', selector)
    assert_operator box['width'], :>, 0, "#{selector} has no width, so its geometry proves nothing"
    box
  end

  def token(name)
    page.evaluate_script(<<~JS, name)
      (() => {
        const probe = document.createElement('span')
        probe.style.color = `var(${arguments[0]})`
        document.body.appendChild(probe)
        const color = getComputedStyle(probe).color
        probe.remove()
        return color
      })()
    JS
  end

  def style_of(selector, property)
    page.evaluate_script('getComputedStyle(document.querySelector(arguments[0]))[arguments[1]]', selector, property)
  end

  test 'CR1 a one-line row is 56px, and the trailing value sits at its inline-end on the same line' do
    row = rect(row_of('reminders_cadence_on'))
    assert_in_delta 56, row['height'], 1, 'a one-line row is not the 56px target'

    label = rect('#reminders_cadence_on-label')
    trailing = rect('#reminders_cadence_on-trailing')
    assert_operator trailing['left'], :>, label['right'], 'the trailing value is not after the label'
    assert_in_delta row['right'] - 16, trailing['right'], 1, 'the trailing value is not at the row inline-end padding'
    assert_in_delta label['top'], trailing['top'], 1, 'the trailing value is not on the label line'
    assert_equal token('--muted-foreground'), style_of('#reminders_cadence_on-trailing', 'color')
  end

  test 'CR2 the group is one bordered box, rows ruled apart, the first row with no rule' do
    group = '#reminders_cadence'
    assert_equal '1px', style_of(group, 'borderTopWidth')
    assert_equal token('--border'), style_of(group, 'borderTopColor')
    assert_equal '0px', style_of(row_of('reminders_cadence_on'), 'borderTopWidth')
    assert_equal '1px', style_of(row_of('reminders_cadence_wait'), 'borderTopWidth')
    assert_equal token('--border'), style_of(row_of('reminders_cadence_wait'), 'borderTopColor')
    assert_equal rect(row_of('reminders_cadence_on'))['bottom'], rect(row_of('reminders_cadence_wait'))['top'],
                 'the rows have a gap between them'
  end

  test 'CR3 a click anywhere on a row checks it: the label, the trailing value and the padding' do
    find('#reminders_cadence_wait-trailing').click
    assert_equal 'wait', checked_values('#reminders_cadence').first
    assert_equal 'reminders_cadence_wait', focused_id

    row = rect(row_of('reminders_cadence_off'))
    page.driver.browser.action.move_to_location(row['right'] - 4, row['top'] + 4).click.perform
    assert_equal ['off'], checked_values('#reminders_cadence')

    find('#reminders_cadence_on-label').click
    assert_equal ['on'], checked_values('#reminders_cadence')
  end

  test 'CR4 arrow keys move and check, with wrap-around, and the ring is the row, for the keyboard only' do
    find('#reminders_cadence_on-label').click
    assert_equal 'none', style_of(row_of('reminders_cadence_on'), 'outlineStyle'), 'a pointer click rang the row'

    press(:arrow_down)
    assert_equal 'reminders_cadence_wait', focused_id
    assert_equal ['wait'], checked_values('#reminders_cadence')
    assert_equal 'solid', style_of(row_of('reminders_cadence_wait'), 'outlineStyle')
    assert_equal token('--ring'), style_of(row_of('reminders_cadence_wait'), 'outlineColor')
    assert_equal 'none', style_of('#reminders_cadence_wait', 'outlineStyle'), 'the input drew its own ring too'

    press(:arrow_down, :arrow_down)
    assert_equal ['on'], checked_values('#reminders_cadence'), 'the arrows did not wrap'
  end

  test 'CR5 checked is the primary indicator; an invalid group turns the box and the indicators destructive' do
    assert_equal token('--primary'), style_of('#reminders_cadence_on', 'backgroundColor')

    page.execute_script("document.getElementById('reminders_cadence').setAttribute('aria-invalid', 'true')")
    assert_equal token('--destructive'), style_of('#reminders_cadence', 'borderTopColor')
    assert_equal token('--destructive'), style_of('#reminders_cadence_wait', 'borderTopColor')
  end

  test 'CR6 checkbox rows toggle with Space, and a locked row stays locked and dimmed' do
    page.execute_script("document.getElementById('reminders_channels_sms').focus()")
    press(:space)
    assert_equal %w[email sms], checked_values('#reminders_channels')

    assert page.evaluate_script("document.getElementById('reminders_channels_post').disabled")
    assert_equal '0.5', style_of(row_of('reminders_channels_post'), 'opacity')
    assert_equal 'not-allowed', style_of(row_of('reminders_channels_post'), 'cursor')
  end

  test 'CR7 at 320px a long label and a long trailing value wrap inside the box, and the indicator stays on line one' do
    # Headless Chrome won't size a window under 500px, so a 320px viewport is emulated.
    page.driver.browser.execute_cdp('Emulation.setDeviceMetricsOverride', width: 320, height: 900, deviceScaleFactor: 1, mobile: false)
    assert_equal 320, page.evaluate_script('innerWidth'), 'the viewport is not 320px wide, so this proves nothing about a phone'
    page.execute_script(<<~JS, LONG_LABEL, LONG_TRAILING)
      document.getElementById('reminders_cadence_wait-label').textContent = arguments[0]
      document.getElementById('reminders_cadence_wait-trailing').textContent = arguments[1]
    JS

    group = rect('#reminders_cadence')
    row = rect(row_of('reminders_cadence_wait'))
    assert_operator row['right'], :<=, group['right'] + 1, 'a row overflows the box'
    assert_equal 0, page.evaluate_script(<<~JS), 'something inside the box is wider than it'
      (() => {
        const group = document.getElementById('reminders_cadence')
        const row = group.querySelector('label:has(#reminders_cadence_wait)')
        return Math.max(0, group.scrollWidth - group.clientWidth, row.scrollWidth - row.clientWidth)
      })()
    JS

    label = rect('#reminders_cadence_wait-label')
    trailing = rect('#reminders_cadence_wait-trailing')
    indicator = rect('#reminders_cadence_wait')
    assert_operator label['height'], :>, 20, 'the label did not wrap, so this proves nothing'
    assert_operator trailing['height'], :>, 20, 'the trailing value did not wrap, so this proves nothing'
    assert_operator trailing['width'], :<=, (row['width'] * 0.6) + 1, 'the trailing value took more than three-fifths of the row'
    assert_in_delta 16, indicator['width'], 0.5, 'the indicator shrank beside long text'
    assert_operator indicator['bottom'], :<=, label['top'] + 24, 'the indicator left the first line'
    assert_in_delta label['top'], trailing['top'], 1, 'the trailing value left the first line'

    # A short label leaves its trailing value its own width, on one line; a row with no trailing
    # value is unchanged by its neighbours.
    assert_operator rect('#reminders_cadence_on-trailing')['height'], :<=, 21, '"Next one Thursday" wrapped beside "On"'
    assert_in_delta 56, rect(row_of('reminders_cadence_off'))['height'], 1
  end

  test 'CR8 the rows preview passes axe in light and dark, and each radio is named and described' do
    [false, true].each do |dark|
      use_dark_mode(dark)
      assert_accessible within: '#choices-rows-preview'
    end
    use_dark_mode(false)

    name = page.evaluate_script(<<~JS)
      (() => {
        const input = document.getElementById('reminders_cadence_on')
        const text = (attr) => input.getAttribute(attr).split(' ').map((id) => document.getElementById(id).textContent).join(' ')
        return [text('aria-labelledby'), text('aria-describedby')]
      })()
    JS
    assert_equal ['On', 'Next one Thursday'], name
  end
end
