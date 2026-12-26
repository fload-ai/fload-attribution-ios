import XCTest
@testable import FloadAttribution

/// `PrivacyInfo.xcprivacy` names every kind of data the SDK sends, and nothing else.
final class PrivacyManifestTests: XCTestCase {
    private enum Kind: String {
        case deviceID = "NSPrivacyCollectedDataTypeDeviceID"
        case advertisingData = "NSPrivacyCollectedDataTypeAdvertisingData"
        case userID = "NSPrivacyCollectedDataTypeUserID"
        case other = "NSPrivacyCollectedDataTypeOtherDataTypes"
        /// Says nothing about the person or their phone.
        case notCollected = ""
    }

    /// Every field the SDK sends. A new one goes here with its kind, and a new kind goes into the manifest and the
    /// README's Privacy section too.
    private static let kinds: [String: Kind] = [
        "requestId": .notCollected,   // random, a new one for each request
        "platform": .notCollected,
        "appId": .notCollected,
        "sdk.name": .notCollected,
        "sdk.version": .notCollected,
        "sdk.wrapper.name": .notCollected,
        "sdk.wrapper.version": .notCollected,
        "installReference": .deviceID,
        "appVersion": .other,
        "appBuild": .other,
        "osVersion": .other,
        "deviceModel": .other,
        "locale": .other,
        "firstLaunchAt": .other,
        "appleAds.status": .advertisingData,
        "appleAds.token": .advertisingData,
        "appleAds.tokenCreatedAt": .advertisingData,
        "appUserId": .userID,
    ]

    private let sdk = Wire.SDK(wrapper: FloadWrapper(name: "flutter", version: "1.1.0"))

    private var install: Wire.Install {
        Wire.Install(
            requestId: "req-00000001", installReference: "ins-00000001", appId: "com.example.app", appVersion: "1.0",
            appBuild: "1", osVersion: "18.0", deviceModel: "iPhone16,2", locale: "en_US", sdk: sdk,
            firstLaunchAt: "2026-01-01T00:00:00.000Z", appleAds: Wire.appleAds(.token("YQ=="), at: Date()), appUserId: "u"
        )
    }

    private var identify: Wire.Identify {
        Wire.Identify(requestId: "req-00000001", installReference: "ins-00000001", appUserId: "u", sdk: sdk)
    }

    func testEveryFieldThatIsSentHasItsKind() {
        let sent = fields(of: install).union(fields(of: identify))
        XCTAssertEqual(sent, Set(Self.kinds.keys))
    }

    func testTheManifestNamesEveryKindThatIsSent() throws {
        let url = try XCTUnwrap(Bundle.module.url(forResource: "PrivacyInfo", withExtension: "xcprivacy"))
        let plist = try XCTUnwrap(PropertyListSerialization.propertyList(from: Data(contentsOf: url), format: nil) as? [String: Any])
        let entries = try XCTUnwrap(plist["NSPrivacyCollectedDataTypes"] as? [[String: Any]])
        XCTAssertEqual(
            entries.compactMap { $0["NSPrivacyCollectedDataType"] as? String }.sorted(),
            Set(Self.kinds.values).subtracting([.notCollected]).map(\.rawValue).sorted()
        )
        for entry in entries {
            XCTAssertEqual(entry["NSPrivacyCollectedDataTypeLinked"] as? Bool, true)
            XCTAssertEqual(entry["NSPrivacyCollectedDataTypeTracking"] as? Bool, false)
            XCTAssertEqual(entry["NSPrivacyCollectedDataTypePurposes"] as? [String], ["NSPrivacyCollectedDataTypePurposeAnalytics"])
        }
    }

    /// The names of all stored fields, nested ones as `outer.inner`. An empty optional fails: its field would be missed.
    private func fields(of value: Any, at path: [String] = []) -> Set<String> {
        let name = path.joined(separator: ".")
        if value is String { return [name] }
        let mirror = Mirror(reflecting: value)
        if mirror.displayStyle == .optional {
            guard let filled = mirror.children.first?.value else {
                XCTFail("\(name) is empty in this test's example: give it a value")
                return [name]
            }
            return fields(of: filled, at: path)
        }
        guard !mirror.children.isEmpty else { return [name] }
        return mirror.children.reduce(into: []) { names, child in
            names.formUnion(fields(of: child.value, at: path + [child.label ?? "?"]))
        }
    }
}
