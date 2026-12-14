import AppKit

/// The icon in the menu bar. Its symbol follows the timer state.
@MainActor
final class StatusItemController: NSObject, NSMenuDelegate {
    private let item: NSStatusItem
    private let model: TimerModel
    private let menuProvider: @MainActor () -> NSMenu
    private var symbol = ""

    init(model: TimerModel, menuProvider: @escaping @MainActor () -> NSMenu) {
        self.item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        self.model = model
        self.menuProvider = menuProvider
        super.init()
        let menu = NSMenu()
        menu.delegate = self
        item.menu = menu
        refresh()
    }

    func refresh() {
        let display = model.display
        if display.symbol != symbol {
            symbol = display.symbol
            let image = NSImage(systemSymbolName: symbol, accessibilityDescription: "Mindfulness Timer")?
                .withSymbolConfiguration(NSImage.SymbolConfiguration(pointSize: 15, weight: .regular))
            image?.isTemplate = true
            item.button?.image = image
        }
        item.button?.toolTip = display.summary
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        let fresh = menuProvider()
        let items = fresh.items
        fresh.removeAllItems()
        for entry in items {
            menu.addItem(entry)
        }
    }
}
