import Foundation

public struct QuestListResponseDTO: Decodable, Sendable {
    public let api_count: Int?
    public let api_completed_kind: Int?
    public let api_page_count: Int?
    public let api_disp_page: Int?
    public let api_list: [QuestItemOrSeparator]?
}

public enum QuestItemOrSeparator: Decodable, Sendable {
    case quest(QuestItemDTO)
    case empty

    public init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if let dto = try? container.decode(QuestItemDTO.self) {
            self = .quest(dto)
        } else {
            self = .empty
        }
    }
}

public struct QuestItemDTO: Codable, Identifiable, Sendable {
    public let api_no: Int
    public let api_category: Int
    public let api_type: Int
    public let api_state: Int
    public let api_title: String
    public let api_detail: String
    public let api_progress_flag: Int
    public let api_get_material: [Int]?

    public var id: Int { api_no }
}
