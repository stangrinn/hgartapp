//
//  ARTarget.swift
//  HGARt
//  model
//  Created by Stanislav Grinshpun on 2025-04-07.
//
import Foundation

struct ARTarget: Decodable {
    let id: String
    let name: String
    let imageUrl: String
    var videoUrl: String
    let physicalWidth: Float
    let videoRevision: String?
    let enabled: Bool
    let title: String?
    let subtitle: String?
    var productUrl: String?

    var productURL: URL? {
        guard let productUrl, let url = URL(string: productUrl),
              url.scheme == "https", url.host != nil else { return nil }
        return url
    }

    private enum CodingKeys: String, CodingKey {
        case id
        case name
        case imageUrl
        case videoUrl
        case physicalWidth
        case videoRevision
        case enabled
        case title
        case subtitle
        case productUrl
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        name = try container.decode(String.self, forKey: .name)
        if let configuredID = try container.decodeIfPresent(String.self, forKey: .id),
           !configuredID.isEmpty {
            id = configuredID
        } else {
            id = name
        }
        imageUrl = try container.decode(String.self, forKey: .imageUrl)
        videoUrl = try container.decode(String.self, forKey: .videoUrl)
        physicalWidth = try container.decode(Float.self, forKey: .physicalWidth)
        videoRevision = try container.decodeIfPresent(String.self, forKey: .videoRevision)
        enabled = try container.decodeIfPresent(Bool.self, forKey: .enabled) ?? true
        title = try container.decodeIfPresent(String.self, forKey: .title)
        subtitle = try container.decodeIfPresent(String.self, forKey: .subtitle)
        productUrl = try container.decodeIfPresent(String.self, forKey: .productUrl)
    }
}

struct ARTargetsConfig: Decodable {
    let targets: [ARTarget]

    var enabledTargets: [ARTarget] {
        targets.filter(\.enabled)
    }
}
