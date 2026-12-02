# frozen_string_literal: true

require 'application_system_test_case'

# sheet_on_phone: on Dropdown, Popover and Modal (Ui::PhoneSheet). Below sm each is a bottom sheet
# -- the viewport's full width, on its bottom edge, over a dimmed page -- and from sm up exactly
# the anchored panel or centred dialog it was. Driven on /demos/sheets.
class PhoneSheetTest < ApplicationSystemTestCase
  PHONE = [390, 844].freeze

  test 'PS1: below sm a dropdown opens as a bottom sheet the anchor leaves alone' do
    resize_viewport_to(*PHONE)
    visit sheet_demo_path
    trigger = find('button', text: 'Sheet dialog')
    trigger.click
    assert_expanded 'true', trigger

    panel = open_panel('dropdown')
    assert_docked panel
    # ui--anchor stood aside: nothing it writes is on the element.
    style = panel['style'].to_s
    refute_match(/\b(left|top|position):/, style)
    assert_nil panel['data-side']

    radius = page.evaluate_script('getComputedStyle(arguments[0]).borderTopLeftRadius', panel)
    assert_operator radius.to_f, :>, 0
    assert_equal '0px', page.evaluate_script('getComputedStyle(arguments[0]).borderBottomLeftRadius', panel)
    backdrop = page.evaluate_script("getComputedStyle(arguments[0], '::backdrop').backgroundColor", panel)
    refute_includes ['rgba(0, 0, 0, 0)', 'transparent'], backdrop

    # The title row shows, names the panel, and focus lands as a dialog dropdown's always does: on
    # its first focusable element.
    title = panel.find("[data-slot='dropdown-sheet-header'] p")
    assert_equal 'Filter', title.text
    assert_equal title['id'], panel['aria-labelledby']
    assert_focused panel.find("button[aria-label='Close']")
    assert_accessible within: "[data-slot='dropdown-panel']"
  end

  # A popover's ::backdrop is painted but never hit-tested: without ui--overlay taking the press,
  # the tap that closes the sheet would also follow the docs layout's home link underneath.
  test 'PS2: a tap on the dimmed page closes the sheet and reaches nothing under it' do
    resize_viewport_to(*PHONE)
    visit sheet_demo_path
    trigger = find('button', text: 'Sheet dialog')
    page.execute_script(<<~JS)
      window.__pagePresses = 0
      document.body.addEventListener('pointerdown', () => { window.__pagePresses += 1 })
      document.body.addEventListener('click', () => { window.__pagePresses += 1 })
    JS
    home = page.evaluate_script(<<~JS)
      (() => { const link = document.querySelector("a[href='/']"); const box = link.getBoundingClientRect();
               return [box.left + box.width / 2, box.top + box.height / 2] })()
    JS

    trigger.click
    assert_expanded 'true', trigger
    open_panel('dropdown')
    page.execute_script('window.__pagePresses = 0')
    click_at(*home)
    assert_expanded 'false', trigger
    assert_closed('dropdown')
    assert_selector 'h1', text: 'Sheets on a phone'
    assert_equal 0, page.evaluate_script('window.__pagePresses')

    # The trigger sits under the scrim too, and counts as inside the popover for the browser's
    # light dismiss: a tap there still only closes.
    trigger.click
    assert_expanded 'true', trigger
    open_panel('dropdown')
    box = rect_of_element(trigger)
    click_at(box['left'] + 4, box['top'] + 4)
    assert_expanded 'false', trigger
    assert_closed('dropdown')

    trigger.click
    assert_expanded 'true', trigger
    open_panel('dropdown').find("button[aria-label='Close']").click
    assert_expanded 'false', trigger
    assert_focused trigger
  end

  test 'PS3: from sm up the same dropdown is the anchored panel, with no title row' do
    visit sheet_demo_path
    trigger = find('button', text: 'Sheet dialog')
    trigger.click
    assert_expanded 'true', trigger

    panel = open_panel('dropdown')
    panel.synchronize { raise Capybara::ExpectationNotMet, 'not anchored' unless panel['data-side'] }
    box = rect_of_element(panel)
    anchor = rect_of_element(trigger)

    assert_operator box['top'], :>=, anchor['bottom']
    assert_operator box['width'], :<, page.evaluate_script('innerWidth') / 2
    assert_no_selector "[data-slot='dropdown-sheet-header']", visible: true
    assert_equal 'rgba(0, 0, 0, 0)', page.evaluate_script("getComputedStyle(arguments[0], '::backdrop').backgroundColor", panel)
    # Unnamed by anything else, the hidden title still names it.
    assert_equal 'Filter', ax_name(panel)
  end

  test 'PS4: an open panel crossing the breakpoint docks and anchors again' do
    visit sheet_demo_path
    trigger = find('button', text: 'Sheet dialog')
    trigger.click
    panel = open_panel('dropdown')
    panel.synchronize { raise Capybara::ExpectationNotMet, 'not anchored' unless panel['data-side'] }

    resize_viewport_to(*PHONE)
    assert_docked panel
    refute_match(/\bleft:/, panel['style'].to_s)

    resize_viewport_to(*SCREEN_SIZE)
    panel.synchronize { raise Capybara::ExpectationNotMet, 'not anchored again' unless panel['data-side'] }
    assert_operator rect_of_element(panel)['top'], :>=, rect_of_element(trigger)['bottom']
  end

  test "PS5: in a menu sheet the caller's links are still the items, and the close is one of them" do
    resize_viewport_to(*PHONE)
    visit sheet_demo_path
    # axe reads colours, which mid-fade are still on their way in.
    disable_transitions
    trigger = find('button', text: 'Sheet menu')
    trigger.click
    assert_expanded 'true', trigger

    panel = open_panel('dropdown')
    assert_docked panel
    assert_equal %w[Edit Duplicate], panel.all("a[role='menuitem']").map(&:text)
    close = panel.find("button[role='menuitem'][aria-label='Close']")
    assert_focused close

    press :arrow_down
    assert_focused panel.find('a', text: 'Edit')
    press :escape
    assert_expanded 'false', trigger
    assert_focused trigger
    assert_accessible within: '#sheet-preview'
  end

  test 'PS6: a popover is a sheet below sm and anchored from sm up' do
    resize_viewport_to(*PHONE)
    visit sheet_demo_path
    trigger = find('button', text: 'Sheet popover')
    trigger.click
    assert_expanded 'true', trigger

    panel = open_panel('popover')
    assert_docked panel
    assert_equal 'Details', panel.find("[data-slot='popover-sheet-header'] p").text
    panel.find("button[aria-label='Close']").click
    assert_expanded 'false', trigger
    # A press during the exit animation means "stay closed" (ui--overlay#toggle); wait it out.
    assert_closed('popover')

    resize_viewport_to(*SCREEN_SIZE)
    trigger.click
    panel = open_panel('popover')
    panel.synchronize { raise Capybara::ExpectationNotMet, 'not anchored' unless panel['data-side'] }
    assert_no_selector "[data-slot='popover-sheet-header']", visible: true
  end

  test 'PS7: a centred modal with sheet_on_phone sits on the bottom edge below sm, centred from sm up' do
    resize_viewport_to(*PHONE)
    visit sheet_demo_path
    click_on 'Sheet modal'
    dialog = find('#modal dialog[data-state="open"]')
    disable_transitions
    assert_docked dialog
    assert_equal '0px', page.evaluate_script('getComputedStyle(arguments[0]).borderBottomLeftRadius', dialog)
    within('#modal') { click_on 'Cancel' }
    assert_no_selector '#modal dialog'

    resize_viewport_to(*SCREEN_SIZE)
    click_on 'Sheet modal'
    dialog = find('#modal dialog[data-state="open"]')
    box = settled_rect(dialog)
    viewport_height = page.evaluate_script('innerHeight')
    assert_in_delta viewport_height / 2.0, box['top'] + (box['height'] / 2.0), 2
    assert_operator box['width'], :<, page.evaluate_script('innerWidth')
  end

  # A finger, not a mouse. A tap's click is dispatched after the touch ends, a task or more later
  # -- on iOS it reached the link under the scrim, found in Device Hub on 2026-12-01 -- so the
  # click is swallowed whenever it arrives, not only within the release's own task.
  test 'PS9: a touch tap on the dimmed page closes the sheet and follows nothing under it' do
    resize_viewport_to(*PHONE)
    visit sheet_demo_path
    trigger = find('button', text: 'Sheet dialog')
    trigger.click
    open_panel('dropdown')
    page.execute_script(<<~JS)
      window.__pageClicks = 0
      document.body.addEventListener('click', () => { window.__pageClicks += 1 })
    JS
    home = page.evaluate_script(<<~JS)
      (() => { const box = document.querySelector("a[href='/']").getBoundingClientRect();
               return { x: box.left + box.width / 2, y: box.top + box.height / 2 } })()
    JS

    browser = page.driver.browser
    browser.execute_cdp('Input.dispatchTouchEvent', type: 'touchStart', touchPoints: [home])
    browser.execute_cdp('Input.dispatchTouchEvent', type: 'touchEnd', touchPoints: [])

    assert_expanded 'false', trigger
    assert_closed('dropdown')
    assert_selector 'h1', text: 'Sheets on a phone'
    assert_equal 0, page.evaluate_script('window.__pageClicks')
  end

  # Neither signal inherits, so a layer inside a sheet is still a layer of its own (ui-phone-sheet
  # § Behavior, item 7): the Select's popup is anchored under its control, and a choice in it is a
  # press inside the sheet, not one on the scrim.
  test 'PS8: a select inside a sheet anchors its own popup, and choosing keeps the sheet open' do
    resize_viewport_to(*PHONE)
    visit sheet_demo_path
    trigger = find('button', text: 'Sheet dialog')
    trigger.click
    panel = open_panel('dropdown')
    assert_docked panel

    control = panel.find("[role='combobox'][aria-label='Status']")
    control.click
    popup = panel.find("[data-ui--select-target='popup'][data-state='open']")
    popup.synchronize { raise Capybara::ExpectationNotMet, 'popup not anchored' unless popup['data-side'] }
    style = popup['style'].to_s
    assert_match(/\bleft:/, style)
    assert_match(/\btop:/, style)

    popup.find("[role='option']", text: 'Closed').click
    assert_equal 'Closed', control.text
    assert_expanded 'true', trigger
    assert_docked panel
  end

  private

  # Open and at rest. data-state turns open as the sheet starts to rise; a click aimed at its close
  # button mid-rise was computed against where the button had been, and under load it landed on
  # the field below it instead -- PS2's intermittent failure.
  # Closed and done: presence sets hidden once the exit animation has finished. Not "invisible",
  # which Selenium decides at opacity 0, while the overlay is still closing -- and a trigger press
  # during the exit means "stay closed" (ui--overlay#active), which failed PS6 in CI.
  def assert_closed(component)
    assert_selector "[data-slot='#{component}-panel'][data-state='closed'][hidden]", visible: :all
  end

  def open_panel(component)
    panel = find("[data-slot='#{component}-panel'][data-state='open']")
    panel.synchronize do
      moving = page.evaluate_script('arguments[0].getAnimations().length', panel).positive?
      raise Capybara::ExpectationNotMet, 'the panel is still moving' if moving
    end
    panel
  end

  def rect_of_element(element)
    page.evaluate_script('arguments[0].getBoundingClientRect().toJSON()', element)
  end

  # Waits out the enter animation, then reads where the element came to rest.
  def settled_rect(element)
    previous = nil
    element.synchronize do
      box = rect_of_element(element)
      settled = previous == box
      previous = box
      raise Capybara::ExpectationNotMet, 'still moving' unless settled
    end
    previous
  end

  # Against the viewport without its scrollbars: the docs page is wider than a phone, and where
  # scrollbars take room (Linux, so CI) a fixed sheet sits on top of the horizontal one, inside
  # innerHeight. Read on every retry: after a resize the scrollbar arrives with the reflow.
  def assert_docked(element)
    element.synchronize do
      width, height = page.evaluate_script('[document.documentElement.clientWidth, document.documentElement.clientHeight]')
      box = rect_of_element(element)
      docked = box['left'].abs < 1 && (box['right'] - width).abs < 1 && (box['bottom'] - height).abs < 1
      unless docked
        raise Capybara::ExpectationNotMet, "not docked: #{box.slice('left', 'right', 'top', 'bottom')} " \
                                           "in #{width}x#{height}"
      end
    end
  end

  def ax_name(element)
    ax_node_for(element)&.dig('name', 'value')
  end

  def ax_node_for(element)
    id = element['id']
    ax_node("##{id}")
  end

  def assert_expanded(expected, trigger)
    trigger.synchronize do
      actual = trigger['aria-expanded']
      raise Capybara::ExpectationNotMet, "aria-expanded is #{actual.inspect}" unless actual == expected
    end
    assert_equal expected, trigger['aria-expanded']
  end

  def assert_focused(element)
    element.synchronize { raise Capybara::ExpectationNotMet, 'not focused' unless focused?(element) }
    assert focused?(element)
  end
end
