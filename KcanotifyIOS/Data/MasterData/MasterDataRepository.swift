import Foundation
import OSLog

@MainActor
@Observable
public final class MasterDataRepository {
    public private(set) var ships: [Int: MasterShipDTO] = [:]
    public private(set) var shipTypes: [Int: MasterShipTypeDTO] = [:]
    public private(set) var slotItems: [Int: MasterSlotItemDTO] = [:]
    public private(set) var equipTypes: [Int: MasterEquipTypeDTO] = [:]
    public private(set) var missions: [Int: MasterMissionDTO] = [:]
    public private(set) var isLoaded: Bool = false

    private let logger = Logger(subsystem: "com.kcanotify.ios", category: "MasterData")
    private let cacheFileURL: URL

    private struct CachedMasterBundle: Codable {
        let ships: [Int: MasterShipDTO]
        let shipTypes: [Int: MasterShipTypeDTO]
        let slotItems: [Int: MasterSlotItemDTO]
        let equipTypes: [Int: MasterEquipTypeDTO]
        let missions: [Int: MasterMissionDTO]
    }

    public init() {
        let supportDir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        try? FileManager.default.createDirectory(at: supportDir, withIntermediateDirectories: true)
        self.cacheFileURL = supportDir.appendingPathComponent("kcanotify_master_start2.json")
        loadFromDisk()
    }

    public func update(from start2: Start2DataDTO) {
        self.ships = Dictionary(uniqueKeysWithValues: start2.api_mst_ship.map { ($0.api_id, $0) })
        self.shipTypes = Dictionary(uniqueKeysWithValues: start2.api_mst_stype.map { ($0.api_id, $0) })
        self.slotItems = Dictionary(uniqueKeysWithValues: start2.api_mst_slotitem.map { ($0.api_id, $0) })
        self.equipTypes = Dictionary(uniqueKeysWithValues: start2.api_mst_slotitem_equiptype.map { ($0.api_id, $0) })
        if let missionList = start2.api_mst_mission {
            self.missions = Dictionary(uniqueKeysWithValues: missionList.map { ($0.api_id, $0) })
        }
        self.isLoaded = true
        saveToDisk()
        logger.info("Updated MasterData: \(self.ships.count) ships, \(self.slotItems.count) items")
    }

    public func shipName(for masterId: Int) -> String {
        ships[masterId]?.api_name ?? "艦娘#\(masterId)"
    }

    public func shipTypeName(for masterId: Int) -> String {
        guard let stype = ships[masterId]?.api_stype else { return "不明" }
        return shipTypes[stype]?.api_name ?? "艦種#\(stype)"
    }

    public func slotItemName(for masterId: Int) -> String {
        slotItems[masterId]?.api_name ?? "装備#\(masterId)"
    }

    public func missionName(for missionId: Int) -> String {
        if let m = missions[missionId] {
            if let disp = m.api_disp_no {
                return "[\(disp)] \(m.api_name)"
            }
            return m.api_name
        }
        return "遠征#\(missionId)"
    }

    private func saveToDisk() {
        let bundle = CachedMasterBundle(
            ships: ships,
            shipTypes: shipTypes,
            slotItems: slotItems,
            equipTypes: equipTypes,
            missions: missions
        )
        do {
            let data = try JSONEncoder().encode(bundle)
            try data.write(to: cacheFileURL, options: .atomic)
        } catch {
            logger.error("Failed to persist master data: \(error.localizedDescription)")
        }
    }

    private func loadFromDisk() {
        guard FileManager.default.fileExists(atPath: cacheFileURL.path),
              let data = try? Data(contentsOf: cacheFileURL),
              let bundle = try? JSONDecoder().decode(CachedMasterBundle.self, from: data) else {
            return
        }
        self.ships = bundle.ships
        self.shipTypes = bundle.shipTypes
        self.slotItems = bundle.slotItems
        self.equipTypes = bundle.equipTypes
        self.missions = bundle.missions
        self.isLoaded = !ships.isEmpty
    }
}
