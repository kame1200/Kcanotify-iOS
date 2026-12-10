import Foundation
import Observation
import OSLog

public struct ResourceState: Equatable, Sendable {
    public var fuel: Int = 0
    public var ammo: Int = 0
    public var steel: Int = 0
    public var bauxite: Int = 0
    public var instantBuild: Int = 0
    public var instantRepair: Int = 0
    public var devMaterial: Int = 0
    public var screw: Int = 0
}

@MainActor
@Observable
public final class GameStateStore {
    public private(set) var admiral: BasicAdmiralDTO?
    public private(set) var resources: ResourceState = ResourceState()
    public private(set) var combinedFlag: Int = 0

    public private(set) var ownedShips: [Int: OwnedShipDTO] = [:]
    public private(set) var ownedSlotItems: [Int: OwnedSlotItemDTO] = [:]
    public private(set) var decks: [DeckPortDTO] = []
    public private(set) var ndocks: [NDockDTO] = []

    public private(set) var isSortieing: Bool = false
    public private(set) var activeSortieDeckId: Int = 1
    public private(set) var lastUpdatedAt: Date?

    public private(set) var anchorageRepairStartDate: Date?
    public private(set) var fatigueRecoveryReferenceDate: Date = Date()

    public var onParsedEndpoint: (@MainActor (KCSAPIEndpoint, RawAPIPacket) -> Void)?

    private let decoder = SVDataDecoder()
    private let masterRepo: MasterDataRepository
    private let logger = Logger(subsystem: "com.kcanotify.ios", category: "GameStateStore")

    public init(masterRepo: MasterDataRepository) {
        self.masterRepo = masterRepo
    }

    public func ingest(packet: RawAPIPacket) {
        let endpoint = KCSAPIEndpoint(path: packet.endpoint)

        do {
            switch endpoint {
            case .start2GetData:
                let dto = try decoder.decode(Start2DataDTO.self, from: packet.responseText)
                masterRepo.update(from: dto)

            case .memberRequireInfo:
                let dto = try decoder.decode(RequireInfoDTO.self, from: packet.responseText)
                self.ownedSlotItems = Dictionary(uniqueKeysWithValues: dto.api_slot_item.map { ($0.api_id, $0) })

            case .port:
                let dto = try decoder.decode(PortDataDTO.self, from: packet.responseText)
                applyPortData(dto, timestamp: packet.timestamp)

            case .shipDeck:
                let dto = try decoder.decode(ShipDeckUpdateDTO.self, from: packet.responseText)
                for ship in dto.api_ship_data {
                    ownedShips[ship.api_id] = ship
                }
                self.decks = dto.api_deck_data.sorted { $0.api_id < $1.api_id }
                lastUpdatedAt = packet.timestamp

            case .ship3:
                let dto = try decoder.decode(Ship3UpdateDTO.self, from: packet.responseText)
                for ship in dto.api_ship_data {
                    ownedShips[ship.api_id] = ship
                }
                self.decks = dto.api_deck_data.sorted { $0.api_id < $1.api_id }
                lastUpdatedAt = packet.timestamp

            case .slotItem:
                let items = try decoder.decode([OwnedSlotItemDTO].self, from: packet.responseText)
                self.ownedSlotItems = Dictionary(uniqueKeysWithValues: items.map { ($0.api_id, $0) })

            case .hokyuCharge:
                let dto = try decoder.decode(HokyuChargeDTO.self, from: packet.responseText)
                applyChargePatch(dto)

            case .henseiChange:
                try decoder.verifySuccess(from: packet.responseText)
                applyHenseiChange(requestBody: packet.requestBody, timestamp: packet.timestamp)

            case .henseiPresetSelect:
                let dto = try decoder.decode(PresetSelectDTO.self, from: packet.responseText)
                applyPresetSelect(dto, timestamp: packet.timestamp)

            case .nyukyoStart:
                try decoder.verifySuccess(from: packet.responseText)
                applyNyukyoStart(requestBody: packet.requestBody)

            case .nyukyoSpeedChange:
                try decoder.verifySuccess(from: packet.responseText)
                applyNyukyoSpeedChange(requestBody: packet.requestBody)

            case .missionStart:
                let dto = try decoder.decode(MissionStartDTO.self, from: packet.responseText)
                applyMissionStart(dto, requestBody: packet.requestBody)

            case .mapStart:
                try decoder.verifySuccess(from: packet.responseText)
                let params = SVDataDecoder.parseFormBody(packet.requestBody)
                if let deckId = Int(params["api_deck_id"] ?? "1") {
                    self.activeSortieDeckId = deckId
                }
                self.isSortieing = true

            case .mapNext, .sortieBattle, .midnightBattle, .combinedBattle:
                self.isSortieing = true

            default:
                break
            }

            onParsedEndpoint?(endpoint, packet)
        } catch {
            logger.error("Failed to process \(packet.endpoint, privacy: .public): \(error.localizedDescription, privacy: .public)")
        }
    }

    private func applyPortData(_ port: PortDataDTO, timestamp: Date) {
        self.admiral = port.api_basic
        self.combinedFlag = port.api_combined_flag ?? 0
        self.isSortieing = false
        self.ownedShips = Dictionary(uniqueKeysWithValues: port.api_ship.map { ($0.api_id, $0) })
        self.decks = port.api_deck_port.sorted { $0.api_id < $1.api_id }
        self.ndocks = port.api_ndock.sorted { $0.api_id < $1.api_id }
        self.fatigueRecoveryReferenceDate = timestamp
        self.lastUpdatedAt = timestamp

        if anchorageRepairStartDate == nil {
            anchorageRepairStartDate = timestamp
        }

        for mat in port.api_material {
            switch mat.api_id {
            case 1: resources.fuel = mat.api_value
            case 2: resources.ammo = mat.api_value
            case 3: resources.steel = mat.api_value
            case 4: resources.bauxite = mat.api_value
            case 5: resources.instantBuild = mat.api_value
            case 6: resources.instantRepair = mat.api_value
            case 7: resources.devMaterial = mat.api_value
            case 8: resources.screw = mat.api_value
            default: break
            }
        }
    }

    private func applyChargePatch(_ charge: HokyuChargeDTO) {
        for patch in charge.api_ship {
            if let existing = ownedShips[patch.api_id] {
                ownedShips[patch.api_id] = OwnedShipDTO(
                    api_id: existing.api_id, api_ship_id: existing.api_ship_id, api_lv: existing.api_lv,
                    api_exp: existing.api_exp, api_nowhp: existing.api_nowhp, api_maxhp: existing.api_maxhp,
                    api_soku: existing.api_soku, api_leng: existing.api_leng, api_slot: existing.api_slot,
                    api_onslot: patch.api_onslot, api_slot_ex: existing.api_slot_ex, api_fuel: patch.api_fuel,
                    api_bull: patch.api_bull, api_slotnum: existing.api_slotnum, api_ndock_time: existing.api_ndock_time,
                    api_cond: existing.api_cond, api_karyoku: existing.api_karyoku, api_raisou: existing.api_raisou,
                    api_taiku: existing.api_taiku, api_soukou: existing.api_soukou, api_kaihi: existing.api_kaihi,
                    api_taisen: existing.api_taisen, api_sakuteki: existing.api_sakuteki, api_lucky: existing.api_lucky,
                    api_locked: existing.api_locked
                )
            }
        }
        if charge.api_material.count >= 4 {
            resources.fuel = charge.api_material[0]
            resources.ammo = charge.api_material[1]
            resources.steel = charge.api_material[2]
            resources.bauxite = charge.api_material[3]
        }
    }

    private func applyHenseiChange(requestBody: String, timestamp: Date) {
        let params = SVDataDecoder.parseFormBody(requestBody)
        guard let deckId = Int(params["api_id"] ?? ""),
              let shipIdx = Int(params["api_ship_idx"] ?? ""),
              let shipId = Int(params["api_ship_id"] ?? ""),
              let deckIndex = decks.firstIndex(where: { $0.api_id == deckId }) else {
            return
        }

        anchorageRepairStartDate = timestamp
        var updatedDecks = decks

        if shipId == -2 {
            var ships = updatedDecks[deckIndex].api_ship
            for i in 1..<ships.count {
                ships[i] = -1
            }
            updatedDecks[deckIndex] = DeckPortDTO(
                api_id: updatedDecks[deckIndex].api_id,
                api_name: updatedDecks[deckIndex].api_name,
                api_mission: updatedDecks[deckIndex].api_mission,
                api_ship: ships
            )
        } else if shipId == -1 {
            var ships = updatedDecks[deckIndex].api_ship
            if shipIdx >= 0 && shipIdx < ships.count {
                ships.remove(at: shipIdx)
                ships.append(-1)
            }
            updatedDecks[deckIndex] = DeckPortDTO(
                api_id: updatedDecks[deckIndex].api_id,
                api_name: updatedDecks[deckIndex].api_name,
                api_mission: updatedDecks[deckIndex].api_mission,
                api_ship: ships
            )
        } else {
            let oldShipId = updatedDecks[deckIndex].api_ship[safe: shipIdx] ?? -1
            for dIdx in updatedDecks.indices {
                if let existingPos = updatedDecks[dIdx].api_ship.firstIndex(of: shipId) {
                    var otherShips = updatedDecks[dIdx].api_ship
                    if oldShipId > 0 {
                        otherShips[existingPos] = oldShipId
                    } else {
                        otherShips.remove(at: existingPos)
                        otherShips.append(-1)
                    }
                    updatedDecks[dIdx] = DeckPortDTO(
                        api_id: updatedDecks[dIdx].api_id,
                        api_name: updatedDecks[dIdx].api_name,
                        api_mission: updatedDecks[dIdx].api_mission,
                        api_ship: otherShips
                    )
                    break
                }
            }

            var targetShips = updatedDecks[deckIndex].api_ship
            if shipIdx >= 0 && shipIdx < targetShips.count {
                targetShips[shipIdx] = shipId
            }
            updatedDecks[deckIndex] = DeckPortDTO(
                api_id: updatedDecks[deckIndex].api_id,
                api_name: updatedDecks[deckIndex].api_name,
                api_mission: updatedDecks[deckIndex].api_mission,
                api_ship: targetShips
            )
        }

        self.decks = updatedDecks
        self.lastUpdatedAt = timestamp
    }

    private func applyPresetSelect(_ preset: PresetSelectDTO, timestamp: Date) {
        guard let idx = decks.firstIndex(where: { $0.api_id == preset.api_id }) else { return }
        anchorageRepairStartDate = timestamp
        decks[idx] = DeckPortDTO(
            api_id: preset.api_id,
            api_name: preset.api_name,
            api_mission: decks[idx].api_mission,
            api_ship: preset.api_ship
        )
        self.lastUpdatedAt = timestamp
    }

    private func applyNyukyoStart(requestBody: String) {
        let params = SVDataDecoder.parseFormBody(requestBody)
        guard let ndockId = Int(params["api_ndock_id"] ?? ""),
              let shipId = Int(params["api_ship_id"] ?? ""),
              let highspeed = Int(params["api_highspeed"] ?? "0"),
              let ship = ownedShips[shipId] else {
            return
        }

        if highspeed == 1 {
            ownedShips[shipId] = OwnedShipDTO(
                api_id: ship.api_id, api_ship_id: ship.api_ship_id, api_lv: ship.api_lv,
                api_exp: ship.api_exp, api_nowhp: ship.api_maxhp, api_maxhp: ship.api_maxhp,
                api_soku: ship.api_soku, api_leng: ship.api_leng, api_slot: ship.api_slot,
                api_onslot: ship.api_onslot, api_slot_ex: ship.api_slot_ex, api_fuel: ship.api_fuel,
                api_bull: ship.api_bull, api_slotnum: ship.api_slotnum, api_ndock_time: 0,
                api_cond: max(ship.api_cond, 40), api_karyoku: ship.api_karyoku,
                api_raisou: ship.api_raisou, api_taiku: ship.api_taiku, api_soukou: ship.api_soukou,
                api_kaihi: ship.api_kaihi, api_taisen: ship.api_taisen, api_sakuteki: ship.api_sakuteki,
                api_lucky: ship.api_lucky, api_locked: ship.api_locked
            )
            resources.instantRepair = max(0, resources.instantRepair - 1)
        } else if let idx = ndocks.firstIndex(where: { $0.api_id == ndockId }) {
            let completeMs = Int64(Date().timeIntervalSince1970 * 1000.0) + ship.api_ndock_time
            ndocks[idx] = NDockDTO(
                api_id: ndockId,
                api_state: 1,
                api_ship_id: shipId,
                api_complete_time: completeMs
            )
        }
    }

    private func applyNyukyoSpeedChange(requestBody: String) {
        let params = SVDataDecoder.parseFormBody(requestBody)
        guard let ndockId = Int(params["api_ndock_id"] ?? ""),
              let idx = ndocks.firstIndex(where: { $0.api_id == ndockId }) else {
            return
        }
        let shipId = ndocks[idx].api_ship_id
        if let ship = ownedShips[shipId] {
            ownedShips[shipId] = OwnedShipDTO(
                api_id: ship.api_id, api_ship_id: ship.api_ship_id, api_lv: ship.api_lv,
                api_exp: ship.api_exp, api_nowhp: ship.api_maxhp, api_maxhp: ship.api_maxhp,
                api_soku: ship.api_soku, api_leng: ship.api_leng, api_slot: ship.api_slot,
                api_onslot: ship.api_onslot, api_slot_ex: ship.api_slot_ex, api_fuel: ship.api_fuel,
                api_bull: ship.api_bull, api_slotnum: ship.api_slotnum, api_ndock_time: 0,
                api_cond: max(ship.api_cond, 40), api_karyoku: ship.api_karyoku,
                api_raisou: ship.api_raisou, api_taiku: ship.api_taiku, api_soukou: ship.api_soukou,
                api_kaihi: ship.api_kaihi, api_taisen: ship.api_taisen, api_sakuteki: ship.api_sakuteki,
                api_lucky: ship.api_lucky, api_locked: ship.api_locked
            )
        }
        ndocks[idx] = NDockDTO(api_id: ndockId, api_state: 0, api_ship_id: 0, api_complete_time: 0)
        resources.instantRepair = max(0, resources.instantRepair - 1)
    }

    private func applyMissionStart(_ dto: MissionStartDTO, requestBody: String) {
        let params = SVDataDecoder.parseFormBody(requestBody)
        guard let deckId = Int(params["api_deck_id"] ?? ""),
              let missionId = Int(params["api_mission_id"] ?? ""),
              let idx = decks.firstIndex(where: { $0.api_id == deckId }) else {
            return
        }
        decks[idx] = DeckPortDTO(
            api_id: deckId,
            api_name: decks[idx].api_name,
            api_mission: [1, Int64(missionId), dto.api_complatetime, 0],
            api_ship: decks[idx].api_ship
        )
    }

    public func ships(inDeck deckId: Int) -> [OwnedShipDTO] {
        guard let deck = decks.first(where: { $0.api_id == deckId }) else { return [] }
        return deck.api_ship.compactMap { id in
            id > 0 ? ownedShips[id] : nil
        }
    }

    public func equips(for ship: OwnedShipDTO) -> [OwnedSlotItemDTO] {
        var allIds = ship.api_slot
        if ship.api_slot_ex > 0 {
            allIds.append(ship.api_slot_ex)
        }
        return allIds.compactMap { id in
            id > 0 ? ownedSlotItems[id] : nil
        }
    }
}

private extension Array {
    subscript(safe index: Int) -> Element? {
        indices.contains(index) ? self[index] : nil
    }
}
