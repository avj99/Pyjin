import Foundation
import CloudKit
import CoreLocation

/// A letter handed off to a recipient. The sender writes one of these when they
/// release a letter; the recipient claims it by token when they open the invite
/// link, and it becomes an incoming letter on their device.
struct Delivery: Codable {
    var token: String
    var senderName: String
    var senderCity: String
    var senderCountry: String
    var lat: Double
    var lon: Double
    var distanceKm: Double
    var totalHours: Double
    var releasedAt: Date
    var dueAt: Date
    var title: String
    var body: String
}

/// Delivers letters across devices with no custom backend: CloudKit's public
/// database is the channel, and a local outbox makes the flow demoable on a
/// single device (and a fallback when CloudKit isn't configured yet).
enum DeliveryService {
    private static let recordType = "Delivery"
    private static let outboxKey = "pigeon.outbox"
    private static let containerID = "iCloud.com.avnishjadhav.pigeon"

    /// The CloudKit container, or nil if this build isn't entitled for it.
    /// Creating a `CKContainer` for a container the app isn't entitled for is a
    /// hard trap (not a catchable error), so we first confirm the container id is
    /// actually in the signed entitlements. Simulator/dev builds and any build
    /// made before the CloudKit capability is provisioned get nil here and fall
    /// back to the local outbox — no crash.
    private static let container: CKContainer? = {
        guard ExceptionCatcher.entitlementsContain(containerID) else { return nil }
        var c: CKContainer?
        guard ExceptionCatcher.runCatching({ c = CKContainer(identifier: containerID) }) else { return nil }
        return c
    }()

    // MARK: Send
    static func send(_ delivery: Delivery) {
        stashLocally(delivery)                 // demo/fallback path
        guard container != nil else { return }
        Task { await pushToCloud(delivery) }   // real cross-device path (best effort)
    }

    private static func pushToCloud(_ delivery: Delivery) async {
        guard let container else { return }
        let record = CKRecord(recordType: recordType, recordID: CKRecord.ID(recordName: delivery.token))
        record["senderName"] = delivery.senderName as CKRecordValue
        record["senderCity"] = delivery.senderCity as CKRecordValue
        record["senderCountry"] = delivery.senderCountry as CKRecordValue
        record["lat"] = delivery.lat as CKRecordValue
        record["lon"] = delivery.lon as CKRecordValue
        record["distanceKm"] = delivery.distanceKm as CKRecordValue
        record["totalHours"] = delivery.totalHours as CKRecordValue
        record["releasedAt"] = delivery.releasedAt as CKRecordValue
        record["dueAt"] = delivery.dueAt as CKRecordValue
        record["title"] = delivery.title as CKRecordValue
        record["body"] = delivery.body as CKRecordValue
        _ = try? await container.publicCloudDatabase.save(record)
    }

    // MARK: Claim
    static func claim(token: String) async -> Delivery? {
        if let local = localOutbox()[token] { return local }
        return await pullFromCloud(token)
    }

    private static func pullFromCloud(_ token: String) async -> Delivery? {
        guard let container else { return nil }
        guard let record = try? await container.publicCloudDatabase.record(for: CKRecord.ID(recordName: token)) else {
            return nil
        }
        return Delivery(
            token: token,
            senderName: record["senderName"] as? String ?? "A friend",
            senderCity: record["senderCity"] as? String ?? "",
            senderCountry: record["senderCountry"] as? String ?? "",
            lat: record["lat"] as? Double ?? 0,
            lon: record["lon"] as? Double ?? 0,
            distanceKm: record["distanceKm"] as? Double ?? 0,
            totalHours: record["totalHours"] as? Double ?? 0,
            releasedAt: record["releasedAt"] as? Date ?? Date(),
            dueAt: record["dueAt"] as? Date ?? Date(),
            title: record["title"] as? String ?? "",
            body: record["body"] as? String ?? "")
    }

    // MARK: Local outbox (single-device demo + fallback)
    private static func stashLocally(_ delivery: Delivery) {
        var box = localOutbox()
        box[delivery.token] = delivery
        if let data = try? JSONEncoder().encode(box) {
            UserDefaults.standard.set(data, forKey: outboxKey)
        }
    }

    private static func localOutbox() -> [String: Delivery] {
        guard let data = UserDefaults.standard.data(forKey: outboxKey),
              let box = try? JSONDecoder().decode([String: Delivery].self, from: data) else { return [:] }
        return box
    }

    static func coordinate(_ d: Delivery) -> CLLocationCoordinate2D { .init(latitude: d.lat, longitude: d.lon) }

    // MARK: Claim de-duplication (so re-opening a link doesn't duplicate a letter)
    private static let claimedKey = "pigeon.claimed"
    static func isClaimed(_ token: String) -> Bool { claimedTokens().contains(token) }
    static func markClaimed(_ token: String) {
        var s = claimedTokens(); s.insert(token)
        UserDefaults.standard.set(Array(s), forKey: claimedKey)
    }
    private static func claimedTokens() -> Set<String> {
        Set(UserDefaults.standard.stringArray(forKey: claimedKey) ?? [])
    }
}

/// The `pigeon://receive?token=…` link carried in the invite message.
enum InviteLink {
    static func url(token: String) -> URL {
        URL(string: "pigeon://receive?token=\(token)")!
    }

    static func token(from url: URL) -> String? {
        guard url.scheme == "pigeon", url.host == "receive" else { return nil }
        return URLComponents(url: url, resolvingAgainstBaseURL: false)?
            .queryItems?.first(where: { $0.name == "token" })?.value
    }

    static func message(senderName: String, recipientName: String, distanceKm: Double, token: String) -> String {
        let sender = senderName.isEmpty ? "A friend" : senderName
        return """
        \(recipientName.firstNameOnly), you have a Pigeon. \(sender) sent you a letter — it is flying the \(FlightMath.kmText(distanceKm)) between you right now. Sign in to watch it arrive and write back: \(url(token: token).absoluteString)
        """
    }
}

private extension String {
    var firstNameOnly: String { split(separator: " ").first.map(String.init) ?? self }
}
