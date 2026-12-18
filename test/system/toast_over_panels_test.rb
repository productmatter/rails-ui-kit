# frozen_string_literal: true

require 'application_system_test_case'
require_relative 'toast_helpers'

# Toasts above an open panel (docs/specs/ui-toast, § Behavior, item 12, amended 2026-12-18). The
# toast container is a popover="manual" in the top layer, raised above every layer that opens after
# it; while a modal <dialog> is open it lives inside the topmost one, because a modal makes all
# else inert, and a toast that is merely painted on top can't be pressed or focused
# (toast_top_layer_probe_test.rb, TP1 and TP4). These drive the Toast page's Reminders panel.
class ToastOverPanelsTest < ApplicationSystemTestCase
  include ToastHelpers

  CONTAINER = '[data-slot=toast-container]'
  DIALOG = '#modal dialog'

  setup do
    visit toast_path
    wait_for_toast_api
  end

  teardown { emulate_media('prefers-reduced-motion', '') }

  def open_panel
    find('#toast-open-panel').click
    assert_selector DIALOG
    assert_state DIALOG, 'open'
  end

  def close_panel
    find('#reminders_panel_done').click
    assert_no_selector DIALOG
  end

  def container_parent
    page.evaluate_script("document.querySelector('#{CONTAINER}').parentElement.tagName.toLowerCase()")
  end

  def hosted_in_dialog?
    page.evaluate_script("!!document.querySelector('#{CONTAINER}').closest('dialog:modal')")
  end

  # What a press at the element's centre would land on: the element itself, or something inside it.
  def hit?(element)
    page.evaluate_script(<<~JS, element)
      (() => {
        const rect = arguments[0].getBoundingClientRect()
        if (rect.width === 0 || rect.height === 0) throw new Error('not laid out, so a hit proves nothing')
        const hit = document.elementFromPoint(rect.x + rect.width / 2, rect.y + rect.height / 2)
        return arguments[0].contains(hit)
      })()
    JS
  end

  # Stretches an open layer over the whole viewport, so a toast under it would lose the hit test:
  # without the overlap, "the press lands on the toast" proves nothing about which is on top.
  def cover_viewport_with(selector)
    page.execute_script(<<~JS, selector)
      const layer = document.querySelector(arguments[0])
      Object.assign(layer.style, { position: 'fixed', inset: '0', width: '100vw', height: '100vh', maxHeight: 'none', margin: '0', transform: 'none' })
    JS
  end

  def close_button(toast)
    toast.find("[data-action~='click->ui--toast#close']")
  end

  def record_region_writes
    page.execute_script(<<~JS)
      window.__regionWrites = []
      document.querySelectorAll('[data-ui--toast-container-target$="Region"]').forEach((region) => {
        new MutationObserver(() => { if (region.textContent) window.__regionWrites.push(region.textContent) })
          .observe(region, { childList: true, characterData: true, subtree: true })
      })
    JS
  end

  def region_writes
    page.evaluate_script('window.__regionWrites')
  end

  test 'TOP1 a toast arriving while a Modal is open is above it, pressable and reachable, and Escape closes the toast, not the Modal' do
    open_panel
    focused_before = focused_id
    trigger_toast(type: 'success', title: 'Saved', actions: [{ label: 'View', href: '#viewed' }])
    toast = settled_toast
    cover_viewport_with(DIALOG)

    assert hosted_in_dialog?, 'the container is outside the open modal, so the modal makes it inert'
    assert hit?(close_button(toast)), "the toast's close button is not what a press over it lands on"
    assert_equal focused_before, focused_id, 'a toast arriving took focus'

    press(:f8)
    assert_equal 'View', page.evaluate_script('document.activeElement.textContent.trim()'), 'F8 did not reach the action'
    press(:escape)
    assert_no_selector TOAST
    assert_selector DIALOG, visible: true
    assert_equal 'open', state_of(DIALOG), 'Escape on the toast also closed the Modal'
    assert_equal focused_before, focused_id, 'focus did not go back to where F8 came from'

    trigger_toast(type: 'info', description: 'Pressed', duration: 0)
    close_button(settled_toast).click
    assert_no_selector TOAST
    assert_equal 'open', state_of(DIALOG), 'pressing the toast closed the Modal'
  end

  test 'TOP2 a toast shown before the Modal opens moves inside it, keeps its countdown and is not announced again' do
    record_region_writes
    trigger_toast(type: 'success', description: 'Draft saved', duration: 6000)
    settled_toast
    sleep 1.5

    open_panel
    assert hosted_in_dialog?
    toast = find(TOAST, text: 'Draft saved')
    assert hit?(close_button(toast)), 'the earlier toast is covered by the Modal'
    assert_equal ['Draft saved'], region_writes, 'moving the toast announced it again'

    # Its countdown carried on: started 6s ago-ish, it is gone well before a restarted 6s would be.
    assert_no_selector TOAST, text: 'Draft saved', wait: 5.5
  end

  test 'TOP3 the Modal closing while a toast shows leaves the toast showing, back where the container lives' do
    home = page.evaluate_script("document.querySelector('#{CONTAINER}').parentElement === document.body")
    open_panel
    trigger_toast(type: 'success', description: 'Reminders off', duration: 0)
    toast = settled_toast

    close_panel
    assert_selector TOAST, text: 'Reminders off'
    assert_equal home, page.evaluate_script("document.querySelector('#{CONTAINER}').parentElement === document.body"),
                 'the container did not go back to where the layout put it'
    assert_equal 1, page.evaluate_script("document.querySelectorAll('#{CONTAINER}').length")
    assert_not hosted_in_dialog?
    assert hit?(close_button(toast)), 'the toast is not pressable once the Modal has closed'
    assert_equal 'open', state_of("#{TOAST}:last-of-type")
  end

  test 'TOP4 a confirm over the Modal hosts the toast while open, and hands it back to the Modal when it closes' do
    open_panel
    page.execute_script("window.__confirmed = window.defaultConfirmDialog({ title: 'Turn reminders off?', message: 'Dana stops.' })")
    assert_state '#default-confirm', 'open'

    trigger_toast(type: 'info', description: 'Over the confirm', duration: 0)
    toast = settled_toast
    assert page.evaluate_script("document.getElementById('default-confirm').contains(document.querySelector('#{CONTAINER}'))"),
           'the toast is not inside the topmost dialog, the confirm'
    assert hit?(close_button(toast))

    find('#default-confirm button[value=cancel]').click
    assert_no_selector '#default-confirm', visible: true
    assert page.evaluate_script("document.querySelector('#{DIALOG}').contains(document.querySelector('#{CONTAINER}'))"),
           'the toast did not move back into the Modal under the confirm'
    assert hit?(close_button(toast)), 'the toast is not pressable over the Modal once the confirm closed'
    assert_equal 'open', state_of(DIALOG)
  end

  test 'TOP5 over a phone sheet the toast is painted above the scrim and its press reaches it' do
    resize_viewport_to(390, 844)
    visit sheet_demo_path
    wait_for_toast_api
    click_on 'Sheet popover'
    assert_selector ':popover-open[popover=auto]', visible: true
    cover_viewport_with(':popover-open[popover=auto]')

    trigger_toast(type: 'info', description: 'Over the sheet', duration: 0)
    toast = settled_toast
    assert hit?(close_button(toast)), 'the toast is under the sheet or its scrim'
    close_button(toast).click
    assert_no_selector TOAST, text: 'Over the sheet'
    # The press is outside the sheet, so the browser's light dismiss closes it, as any press there
    # does (ui-toast § Behavior, item 12, amended 2026-12-18).
    assert_no_selector ':popover-open[popover=auto]'
  end

  test 'TOP6 a dropdown opened after a toast is raised over by the toast, and several toasts move together in order' do
    visit dropdown_path
    wait_for_toast_api
    trigger_toast(type: 'info', description: 'First', duration: 0)
    trigger_toast(type: 'info', description: 'Second', duration: 0)
    settled_toast

    page.execute_script(<<~JS)
      const trigger = document.querySelector('[data-controller~="ui--overlay"] [data-ui--overlay-target="trigger"]')
      trigger.scrollIntoView({ block: 'start' })
    JS
    first('[data-controller~="ui--overlay"] [data-ui--overlay-target="trigger"]').click
    assert_selector ':popover-open[popover=auto]', visible: true
    cover_viewport_with(':popover-open[popover=auto]')
    order = page.evaluate_script(<<~JS)
      (() => {
        const open = Array.from(document.querySelectorAll(':popover-open'))
        return open.map((element) => element.matches('[data-slot=toast-container]') ? 'toasts' : 'layer')
      })()
    JS
    assert_includes order, 'toasts'
    # The browser has no API for top-layer order, so it is read from what a press lands on.
    all(TOAST).each { |toast| assert hit?(close_button(toast)), 'a toast is under the dropdown' }
    assert_selector ':popover-open[popover=auto]', visible: :all, count: 1
    expanded = 'document.querySelector(\'[aria-expanded][aria-controls]\').getAttribute(\'aria-expanded\')'
    assert_equal 'true', page.evaluate_script(expanded), 'raising the toasts closed the dropdown'
    assert_equal(%w[First Second], all(TOAST).map(&:text).map { |text| text[/First|Second/] })
  end

  test 'TOP7 the live regions announce once, and are in the accessibility tree while the Modal is open' do
    record_region_writes
    open_panel
    choose_off = find('label', text: 'Off')
    choose_off.click
    assert_selector TOAST, text: 'Reminders off'
    sleep 0.3

    assert_equal ['Reminders off'], region_writes
    assert ax_node("[data-ui--toast-container-target='politeRegion']"),
           'the polite region is not in the accessibility tree while the Modal is open, so nothing is heard'
    region = page.evaluate_script(<<~JS)
      (() => { const stack = document.getElementById('ui-toasts'); return [stack.getAttribute('role'), stack.getAttribute('aria-keyshortcuts')] })()
    JS
    assert_equal %w[region F8], region
    assert ax_node('#ui-toasts'), 'the toast landmark is not exposed while the Modal is open'
  end

  test 'TOP8 under reduced motion a toast that moves in and out still closes on time' do
    emulate_media('prefers-reduced-motion', 'reduce')
    trigger_toast(type: 'info', description: 'Timed', duration: 3000)
    settled_toast
    open_panel
    close_panel
    assert_selector TOAST, text: 'Timed'
    assert_no_selector TOAST, text: 'Timed', wait: 3
  end

  test 'TOP9 a Turbo Stream toast sent while the Modal is open lands in the stack inside it' do
    open_panel
    page.execute_script(<<~JS)
      Turbo.renderStreamMessage('<turbo-stream action="append" target="ui-toasts"><template>' +
        document.querySelector('template[data-toast-type="success"]').innerHTML + '</template></turbo-stream>')
    JS
    toast = settled_toast
    assert hosted_in_dialog?
    assert hit?(close_button(toast))
  end

  test 'TOP11 a container the host rendered as its own popover keeps the attribute, and still moves into the Modal' do
    page.execute_script(<<~JS)
      const container = document.querySelector('#{CONTAINER}')
      container.setAttribute('popover', 'manual')
      container.showPopover()
    JS
    open_panel
    trigger_toast(type: 'info', description: 'Host popover', duration: 0)
    toast = settled_toast
    cover_viewport_with(DIALOG)
    assert hosted_in_dialog?
    assert hit?(close_button(toast))
    close_button(toast).click
    assert_no_selector TOAST
    assert_equal 'manual', page.evaluate_script("document.querySelector('#{CONTAINER}').getAttribute('popover')"),
                 "the kit took away a popover attribute it didn't add"
  end

  test 'TOP10 navigating away with a Modal open and a toast showing leaves one container, at home, and Back shows none' do
    install_error_capture
    open_panel
    trigger_toast(type: 'success', description: 'Leaving', duration: 0)
    settled_toast

    page.execute_script("Turbo.visit('#{dropdown_path}')")
    assert_current_path dropdown_path
    wait_for_toast_api
    assert_equal 1, page.evaluate_script("document.querySelectorAll('#{CONTAINER}').length")
    assert_equal 1, page.evaluate_script("document.querySelectorAll('#ui-toasts').length")

    page.go_back
    assert_current_path toast_path
    wait_for_toast_api
    assert_equal 1, page.evaluate_script("document.querySelectorAll('#{CONTAINER}').length")
    assert_no_selector TOAST
    assert_empty captured_errors
  end
end
