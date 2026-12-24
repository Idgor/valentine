import Foundation
import SwiftData

@Model
final class StoredAccount {
    @Attribute(.unique) var userID: String
    var username: String
    var fullName: String
    var avatarURL: String
    var followerCount: Int
    var followingCount: Int
    var lastSync: Date
    @Relationship(deleteRule: .cascade, inverse: \StoredMember.owner) var members: [StoredMember] = []
    @Relationship(deleteRule: .cascade, inverse: \StoredDay.owner) var days: [StoredDay] = []

    init(
        userID: String, username: String, fullName: String?, avatarURL: String?,
        followerCount: Int, followingCount: Int, lastSync: Date
    ) {
        self.userID = userID
        self.username = username
        self.fullName = fullName ?? ""
        self.avatarURL = avatarURL ?? ""
        self.followerCount = followerCount
        self.followingCount = followingCount
        self.lastSync = lastSync
    }

    var profile: ConnectedProfile {
        ConnectedProfile(
            userID: userID, username: username, fullName: fullName.isEmpty ? nil : fullName,
            avatarURL: avatarURL.isEmpty ? nil : URL(string: avatarURL),
            followerCount: followerCount, followingCount: followingCount, lastSync: lastSync)
    }
}

@Model
final class StoredMember {
    var owner: StoredAccount?
    var memberID: String
    var username: String
    var fullName: String
    var avatarURL: String
    var isFollower: Bool
    var isFollowing: Bool

    init(
        owner: StoredAccount, id: String, username: String, fullName: String?, avatarURL: String?,
        isFollower: Bool, isFollowing: Bool
    ) {
        self.owner = owner
        memberID = id
        self.username = username
        self.fullName = fullName ?? ""
        self.avatarURL = avatarURL ?? ""
        self.isFollower = isFollower
        self.isFollowing = isFollowing
    }

    var person: AudienceFeed.Person {
        AudienceFeed.Person(
            id: memberID, username: username, name: fullName.isEmpty ? nil : fullName,
            avatar: avatarURL.isEmpty ? nil : URL(string: avatarURL))
    }
}

@Model
final class StoredDay {
    var owner: StoredAccount?
    var day: Date
    var gained: Int
    var lost: Int

    init(owner: StoredAccount, day: Date, gained: Int, lost: Int) {
        self.owner = owner
        self.day = day
        self.gained = gained
        self.lost = lost
    }
}
