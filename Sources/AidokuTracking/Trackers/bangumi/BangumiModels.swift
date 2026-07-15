//
//  BangumiModels.swift
//  AidokuTracking
//

import Foundation

public struct BangumiSearchResponse: Codable, Sendable {
    public var data: [BangumiSubject]?
    public var total: Int?
    public var limit: Int?
    public var offset: Int?
    public var results: Int?
    public var list: [BangumiSubject]?

    public init(
        data: [BangumiSubject]? = nil,
        total: Int? = nil,
        limit: Int? = nil,
        offset: Int? = nil,
        results: Int? = nil,
        list: [BangumiSubject]? = nil
    ) {
        self.data = data
        self.total = total
        self.limit = limit
        self.offset = offset
        self.results = results
        self.list = list
    }

    public var subjects: [BangumiSubject]? {
        data ?? list
    }
}

public struct BangumiSubject: Codable, Sendable {
    public var id: Int
    public var type: Int
    public var name: String?
    public var name_cn: String?
    public var summary: String?
    public var nsfw: Bool?
    public var date: String?
    public var air_date: String?
    public var air_weekday: String?
    public var platform: String?
    public var series: Bool?
    public var images: BangumiImages?
    public var volumes: Int?
    public var eps: Int?
    public var total_episodes: Int?
    public var rating: BangumiRating?

    public init(
        id: Int,
        type: Int,
        name: String? = nil,
        name_cn: String? = nil,
        summary: String? = nil,
        nsfw: Bool? = nil,
        date: String? = nil,
        air_date: String? = nil,
        air_weekday: String? = nil,
        platform: String? = nil,
        series: Bool? = nil,
        images: BangumiImages? = nil,
        volumes: Int? = nil,
        eps: Int? = nil,
        total_episodes: Int? = nil,
        rating: BangumiRating? = nil
    ) {
        self.id = id
        self.type = type
        self.name = name
        self.name_cn = name_cn
        self.summary = summary
        self.nsfw = nsfw
        self.date = date
        self.air_date = air_date
        self.air_weekday = air_weekday
        self.platform = platform
        self.series = series
        self.images = images
        self.volumes = volumes
        self.eps = eps
        self.total_episodes = total_episodes
        self.rating = rating
    }
}

public struct BangumiImages: Codable, Sendable {
    public var large: String?
    public var common: String?
    public var medium: String?
    public var small: String?
    public var grid: String?

    public init(
        large: String? = nil,
        common: String? = nil,
        medium: String? = nil,
        small: String? = nil,
        grid: String? = nil
    ) {
        self.large = large
        self.common = common
        self.medium = medium
        self.small = small
        self.grid = grid
    }
}

public struct BangumiRating: Codable, Sendable {
    public var rank: Int
    public var total: Int
    public var count: BangumiRatingCount?
    public var score: Float

    public init(rank: Int, total: Int, count: BangumiRatingCount? = nil, score: Float) {
        self.rank = rank
        self.total = total
        self.count = count
        self.score = score
    }
}

public struct BangumiRatingCount: Codable, Sendable {
    public var `1`: Int
    public var `2`: Int
    public var `3`: Int
    public var `4`: Int
    public var `5`: Int
    public var `6`: Int
    public var `7`: Int
    public var `8`: Int
    public var `9`: Int
    public var `10`: Int

    public init(
        _1: Int,
        _2: Int,
        _3: Int,
        _4: Int,
        _5: Int,
        _6: Int,
        _7: Int,
        _8: Int,
        _9: Int,
        _10: Int
    ) {
        self.`1` = _1
        self.`2` = _2
        self.`3` = _3
        self.`4` = _4
        self.`5` = _5
        self.`6` = _6
        self.`7` = _7
        self.`8` = _8
        self.`9` = _9
        self.`10` = _10
    }
}

public struct BangumiCollection: Codable, Sendable {
    public var subject_id: Int
    public var subject_type: Int
    public var type: Int
    public var rate: Int?
    public var ep_status: Int?
    public var vol_status: Int?
    public var updated_at: String?
    public var `private`: Bool?
    public var comment: String?
    public var tags: [String]?

    public init(
        subject_id: Int,
        subject_type: Int,
        type: Int,
        rate: Int? = nil,
        ep_status: Int? = nil,
        vol_status: Int? = nil,
        updated_at: String? = nil,
        private: Bool? = nil,
        comment: String? = nil,
        tags: [String]? = nil
    ) {
        self.subject_id = subject_id
        self.subject_type = subject_type
        self.type = type
        self.rate = rate
        self.ep_status = ep_status
        self.vol_status = vol_status
        self.updated_at = updated_at
        self.`private` = `private`
        self.comment = comment
        self.tags = tags
    }

    public var collect: String? {
        switch type {
        case 1: return "wish"
        case 2: return "collect"
        case 3: return "do"
        case 4: return "on_hold"
        case 5: return "dropped"
        default: return nil
        }
    }
}

public enum BangumiCollectionStatus: Int, Codable, Sendable {
    case wish = 1
    case collect = 2
    case doing = 3
    case on_hold = 4
    case dropped = 5
}

public struct BangumiUser: Codable, Sendable {
    public var id: Int
    public var username: String
    public var nickname: String?
    public var sign: String?
    public var avatar: BangumiImages?

    public init(
        id: Int,
        username: String,
        nickname: String? = nil,
        sign: String? = nil,
        avatar: BangumiImages? = nil
    ) {
        self.id = id
        self.username = username
        self.nickname = nickname
        self.sign = sign
        self.avatar = avatar
    }
}

public struct BangumiCollectionUpdate: Codable, Sendable {
    public var type: BangumiCollectionStatus?
    public var rate: Int?
    public var comment: String?
    public var tags: [String]?
    public var vol_status: Int?
    public var ep_status: Int?

    public init(
        type: BangumiCollectionStatus? = nil,
        rate: Int? = nil,
        comment: String? = nil,
        tags: [String]? = nil,
        vol_status: Int? = nil,
        ep_status: Int? = nil
    ) {
        self.type = type
        self.rate = rate
        self.comment = comment
        self.tags = tags
        self.vol_status = vol_status
        self.ep_status = ep_status
    }
}
