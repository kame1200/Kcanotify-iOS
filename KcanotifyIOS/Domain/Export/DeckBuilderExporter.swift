import Foundation

public struct DeckBuilderExporter: Sendable {
    public init() {}

    @MainActor
    public func generateJSON(from store: GameStateStore) -> String {
        var root: [String: Any] = [
            "version": 4,
            "hqlv": store.admiral?.api_level ?? 120
        ]

        for deck in store.decks {
            var fleetDict: [String: Any] = [:]
            let ships = store.ships(inDeck: deck.api_id)

            for (idx, ship) in ships.enumerated() {
                var itemsDict: [String: Any] = [:]
                var allSlots = ship.api_slot.filter { $0 > 0 }
                if ship.api_slot_ex > 0 {
                    allSlots.append(ship.api_slot_ex)
                }

                for (slotIdx, itemUid) in allSlots.enumerated() {
                    if let owned = store.ownedSlotItems[itemUid] {
                        let key = (slotIdx == ship.api_slot.filter({ $0 > 0 }).count && ship.api_slot_ex > 0)
                            ? "ix"
                            : "i\(slotIdx + 1)"
                        var itemPayload: [String: Any] = [
                            "id": owned.api_slotitem_id,
                            "rf": owned.api_level ?? 0
                        ]
                        if let alv = owned.api_alv, alv > 0 {
                            itemPayload["mas"] = alv
                        }
                        itemsDict[key] = itemPayload
                    }
                }

                fleetDict["s\(idx + 1)"] = [
                    "id": ship.api_ship_id,
                    "lv": ship.api_lv,
                    "luck": ship.api_lucky.first ?? -1,
                    "items": itemsDict
                ]
            }

            root["f\(deck.api_id)"] = fleetDict
        }

        guard JSONSerialization.isValidJSONObject(root),
              let data = try? JSONSerialization.data(withJSONObject: root, options: [.sortedKeys]),
              let jsonString = String(data: data, encoding: .utf8) else {
            return "{}"
        }
        return jsonString
    }
}
