import Foundation
import SwiftData
import Testing
@testable import mindmic

/// Checks how license keys are verified. Nothing leaves the Mac: `PolarStub` answers in place of Polar.
@Suite(.serialized)
struct LicenseTests {

    // MARK: - Talking to Polar

    struct Service {
        private let organization = "6b1b7d44-f402-497f-88b0-d3b61c3f378a"

        @Test func checkingAKeySendsNoAccessToken() async throws {
            _ = try await PolarStub.service(.key(limit: "2")).validateLicenseKeyWithEnhancedErrors("KEY-1")

            let sent = try #require(PolarStub.sent.first)
            #expect(sent.path == "/v1/customer-portal/license-keys/validate")
            #expect(!sent.hasAuthorization)
            #expect(sent.body["key"] as? String == "KEY-1")
            #expect(sent.body["organization_id"] as? String == organization)
            #expect(sent.body["activation_id"] == nil)
        }

        @Test func checkingAnActivatedKeySendsTheActivationAndNoAccessToken() async throws {
            _ = try await PolarStub.service(.key(limit: "2")).validateLicenseKeyWithActivation("KEY-1", activationId: "ACT-9")

            let sent = try #require(PolarStub.sent.first)
            #expect(sent.path == "/v1/customer-portal/license-keys/validate")
            #expect(!sent.hasAuthorization)
            #expect(sent.body["key"] as? String == "KEY-1")
            #expect(sent.body["organization_id"] as? String == organization)
            #expect(sent.body["activation_id"] as? String == "ACT-9")
        }

        @Test func activatingAKeySendsThisMacAndNoAccessToken() async throws {
            _ = try await PolarStub.service(.activation).activateLicenseKey("KEY-1")

            let sent = try #require(PolarStub.sent.first)
            #expect(sent.path == "/v1/customer-portal/license-keys/activate")
            #expect(!sent.hasAuthorization)
            #expect(sent.body["key"] as? String == "KEY-1")
            #expect(sent.body["organization_id"] as? String == organization)
            #expect((sent.body["label"] as? String)?.isEmpty == false)
            #expect((sent.body["meta"] as? [String: String])?["device_id"]?.isEmpty == false)
        }

        @Test func aKeyWithADeviceLimitNeedsActivation() async throws {
            let check = try await PolarStub.service(.key(limit: "2")).validateLicenseKeyWithEnhancedErrors("KEY-1")

            #expect(check.isValid)
            #expect(check.requiresActivation)
            #expect(check.activationsLimit == 2)
        }

        @Test func aKeyWithoutADeviceLimitNeedsNoActivation() async throws {
            let check = try await PolarStub.service(.key(limit: "null")).validateLicenseKeyWithEnhancedErrors("KEY-1")

            #expect(check.isValid)
            #expect(!check.requiresActivation)
            #expect(check.activationsLimit == nil)
        }

        @Test func anUnknownKeyIsInvalidAndNotAnError() async throws {
            let check = try await PolarStub.service(.notFound).validateLicenseKeyWithEnhancedErrors("KEY-1")

            #expect(!check.isValid)
        }

        @Test func anActivationThatWasRemovedIsInvalidAndNotAnError() async throws {
            let stillActive = try await PolarStub.service(.notFound).validateLicenseKeyWithActivation("KEY-1", activationId: "ACT-9")

            #expect(!stillActive)
        }

        @Test func aProblemAtPolarIsReportedAndNotTakenForAnInvalidKey() async {
            await #expect(throws: LicenseError.self) {
                try await PolarStub.service(.serverError).validateLicenseKeyWithEnhancedErrors("KEY-1")
            }
        }

        @Test(arguments: [URLError.Code.notConnectedToInternet, .timedOut, .cannotFindHost])
        func aConnectionProblemIsReportedAsSuch(problem: URLError.Code) async {
            await expectNetworkError { try await PolarStub.service(.failure(problem)).validateLicenseKeyWithEnhancedErrors("KEY-1") }
            await expectNetworkError { try await PolarStub.service(.failure(problem)).activateLicenseKey("KEY-1") }
        }

        @Test func activatingReturnsTheActivationAndTheDeviceLimit() async throws {
            let result = try await PolarStub.service(.activation).activateLicenseKey("KEY-1")

            #expect(result.activationId == "ACT-9")
            #expect(result.activationsLimit == 2)
        }

        @Test func aFullDeviceLimitIsReportedAsSuch() async {
            do {
                _ = try await PolarStub.service(.limitReached).activateLicenseKey("KEY-1")
                Issue.record("Activation went through although the limit was reached")
            } catch LicenseError.activationLimitReached(let details) {
                #expect(!details.contains("{"), "Customers would see Polar's raw answer: \(details)")
            } catch {
                Issue.record("Reported as something else: \(error)")
            }
        }

        @Test func aKeyThatNeedsNoActivationIsReportedAsSuch() async {
            do {
                _ = try await PolarStub.service(.activationNotSupported).activateLicenseKey("KEY-1")
                Issue.record("Activation went through although the key has none")
            } catch LicenseError.activationNotRequired {
            } catch {
                Issue.record("Reported as something else: \(error)")
            }
        }

        private func expectNetworkError<Result>(_ call: () async throws -> Result) async {
            do {
                _ = try await call()
                Issue.record("Went through without a connection")
            } catch LicenseError.networkError {
            } catch {
                Issue.record("Reported as something else: \(error)")
            }
        }
    }

    // MARK: - Entering a key in the app

    @MainActor
    struct EnteringAKey {
        private let settings = TemporarySettings()

        /// The license page with a key typed in. `launch` alone is what the app sees at its next start.
        private func enter(_ key: String, answers: PolarStub.Answer...) async -> LicenseViewModel {
            let model = LicenseViewModel(polarService: PolarStub.service(answers), userDefaults: settings.defaults)
            model.licenseKey = key
            await model.validateLicense()
            return model
        }

        private func launch() -> LicenseViewModel {
            LicenseViewModel(polarService: PolarStub.service(), userDefaults: settings.defaults)
        }

        @Test func aKeyWithoutADeviceLimitUnlocksProForGood() async {
            let model = await enter("KEY-1", answers: .key(limit: "null"))

            #expect(model.licenseState == .licensed)
            #expect(launch().licenseState == .licensed)
        }

        @Test func aKeyWithADeviceLimitUnlocksProForGood() async {
            let model = await enter("KEY-1", answers: .key(limit: "2"), .activation)

            #expect(model.licenseState == .licensed)
            #expect(launch().licenseState == .licensed)
            #expect(launch().activationsLimit == 2)
        }

        @Test func aKeyThatIsInUseOnAllItsDevicesUnlocksNothing() async {
            let model = await enter("KEY-1", answers: .key(limit: "2"), .limitReached)

            #expect(model.licenseState != .licensed)
            #expect(model.validationMessage != nil)
            #expect(launch().licenseState != .licensed, "The key counts as licensed after a restart")
        }

        @Test func anUnknownKeyIsCalledInvalidAndUnlocksNothing() async {
            let model = await enter("KEY-1", answers: .notFound)

            #expect(model.licenseState != .licensed)
            #expect(model.validationMessage?.localizedCaseInsensitiveContains("invalid") == true, "Shown: \(model.validationMessage ?? "nothing")")
            #expect(launch().licenseState != .licensed)
        }

        @Test func losingTheConnectionHalfwayUnlocksNothing() async {
            let model = await enter("KEY-1", answers: .key(limit: "2"), .failure(.networkConnectionLost))

            #expect(model.licenseState != .licensed)
            #expect(model.validationMessage != nil)
            #expect(launch().licenseState != .licensed)
        }

        @Test func aMacWhoseActivationWasRemovedIsActivatedAgain() async {
            settings.defaults.activationId = "ACT-OLD"

            let model = await enter("KEY-1", answers: .key(limit: "2"), .notFound, .activation)

            #expect(model.licenseState == .licensed)
            #expect(settings.defaults.activationId == "ACT-9")
        }
    }

    // MARK: - The free trial

    @MainActor
    struct Trial {
        private let settings = TemporarySettings()

        private func launch(firstOpened days: Double? = nil) -> LicenseViewModel {
            if let days {
                settings.defaults.trialStartDate = Date(timeIntervalSinceNow: -days * 86_400)
                settings.defaults.set(true, forKey: "MindmicHasLaunchedBefore")
            }
            return LicenseViewModel(polarService: PolarStub.service(), userDefaults: settings.defaults)
        }

        @Test func theFirstLaunchStartsFourteenDays() {
            #expect(launch().licenseState == .trial(daysRemaining: 14))
            #expect(settings.defaults.trialStartDate != nil)
        }

        /// Whole days of 24 hours. The times stay clear of the exact end, because the clocks may change in between.
        @Test func itEndsAfterFourteenFullDays() {
            #expect(launch(firstOpened: 13.9).licenseState == .trial(daysRemaining: 1))
            #expect(launch(firstOpened: 13.9).canUseApp)
            #expect(launch(firstOpened: 14.1).licenseState == .trialExpired)
            #expect(!launch(firstOpened: 14.1).canUseApp)
        }

        @Test func aSevenDayTrialThatJustEndedGetsTheOtherDays() {
            #expect(launch(firstOpened: 8.5).licenseState == .trial(daysRemaining: 6))
        }

        @Test func theEndIsNoticedWithoutARestart() {
            let model = launch(firstOpened: 13.9)
            settings.defaults.trialStartDate = Date(timeIntervalSinceNow: -14.1 * 86_400)

            model.refresh()

            #expect(!model.canUseApp)
        }

        @Test func aPaidLicenseIsNeverBlocked() {
            settings.defaults.licenseKey = "KEY-1"
            let model = launch(firstOpened: 400)
            #expect(model.canUseApp)
            model.refresh()
            #expect(model.licenseState == .licensed)

            settings.defaults.set(true, forKey: "MindmicLicenseRequiresActivation")
            settings.defaults.activationId = "ACT-9"
            #expect(launch(firstOpened: 400).licenseState == .licensed)
        }

        @Test func removingALicenseStartsNoNewTrial() {
            settings.defaults.licenseKey = "KEY-1"
            let old = launch(firstOpened: 400)
            old.removeLicense()
            #expect(old.licenseState == .trialExpired)
            #expect(launch().licenseState == .trialExpired)
        }

        @Test func removingALicenseKeepsTheRestOfTheTrial() {
            settings.defaults.licenseKey = "KEY-1"
            let recent = launch(firstOpened: 3.5)
            recent.removeLicense()
            #expect(recent.licenseState == .trial(daysRemaining: 11))
        }

        @Test func noDictationStartsAfterTheTrial() async throws {
            let container = try ModelContainer(for: Transcription.self, configurations: ModelConfiguration(isStoredInMemoryOnly: true))
            let state = WhisperState(modelContext: container.mainContext)
            state.licenseViewModel = launch(firstOpened: 15)

            await state.toggleMiniRecorder()
            #expect(!state.isMiniRecorderVisible)
            await state.toggleMiniRecorder(forAssistant: true)
            #expect(!state.isMiniRecorderVisible)
            #expect(!state.isAskingAssistant)
            #expect(state.recordingState == .idle)
        }
    }
}

/// Settings that exist only in memory during one test. The app's own are never touched, and nothing is written to disk.
private final class TemporarySettings {
    let defaults: UserDefaults = InMemory()

    private final class InMemory: UserDefaults {
        private var values: [String: Any] = [:]
        override func object(forKey key: String) -> Any? { values[key] }
        override func string(forKey key: String) -> String? { values[key] as? String }
        override func bool(forKey key: String) -> Bool { values[key] as? Bool ?? false }
        override func set(_ value: Any?, forKey key: String) { values[key] = value }
        override func set(_ value: Bool, forKey key: String) { values[key] = value }
        override func removeObject(forKey key: String) { values[key] = nil }
    }
}

/// Answers the app's requests in order. Keeps only whether an Authorization header was there, never its value.
private final class PolarStub: URLProtocol {
    struct Sent {
        let path: String
        let hasAuthorization: Bool
        let body: [String: Any]
    }

    /// Polar's answers, complete as in its API reference.
    enum Answer {
        case http(Int, String)
        case failure(URLError.Code)

        static func key(limit: String) -> Answer { .http(200, keyBody(limit: limit)) }
        static let activation = Answer.http(200, #"{"id":"ACT-9","license_key_id":"LK-1","label":"Test Mac","meta":{},"created_at":"2026-01-01T00:00:00Z","modified_at":null,"license_key":"# + keyBody(limit: "2") + "}")
        static let notFound = Answer.http(404, #"{"error":"ResourceNotFound","detail":"Not found"}"#)
        static let limitReached = Answer.http(403, #"{"error":"NotPermitted","detail":"License key activation limit already reached"}"#)
        static let activationNotSupported = Answer.http(403, #"{"error":"NotPermitted","detail":"This license key does not support activations. Use the /validate endpoint instead to check license validity."}"#)
        static let serverError = Answer.http(500, "Internal Server Error")

        private static func keyBody(limit: String) -> String {
            #"{"id":"LK-1","created_at":"2026-01-01T00:00:00Z","modified_at":null,"organization_id":"6b1b7d44-f402-497f-88b0-d3b61c3f378a","customer_id":"CU-1","customer":{"id":"CU-1","email":"customer@example.com","name":"Jane Doe"},"benefit_id":"BE-1","key":"KEY-1","display_key":"****-KEY-1","status":"granted","limit_activations":\#(limit),"usage":0,"limit_usage":null,"validations":1,"last_validated_at":"2026-01-01T00:00:00Z","expires_at":null,"activation":null}"#
        }
    }

    nonisolated(unsafe) static var sent: [Sent] = []
    nonisolated(unsafe) private static var answers: [Answer] = []

    static func service(_ answers: Answer...) -> PolarService { service(answers) }

    static func service(_ answers: [Answer]) -> PolarService {
        sent = []
        self.answers = answers
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [PolarStub.self]
        return PolarService(session: URLSession(configuration: configuration))
    }

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func stopLoading() {}

    override func startLoading() {
        Self.sent.append(Sent(
            path: request.url?.path ?? "",
            hasAuthorization: request.value(forHTTPHeaderField: "Authorization") != nil,
            body: (try? JSONSerialization.jsonObject(with: Self.body(of: request)) as? [String: Any]) ?? [:]
        ))
        switch Self.answers.isEmpty ? .failure(.resourceUnavailable) : Self.answers.removeFirst() {
        case .http(let status, let body):
            let response = HTTPURLResponse(url: request.url!, statusCode: status, httpVersion: nil, headerFields: ["Content-Type": "application/json"])!
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: Data(body.utf8))
            client?.urlProtocolDidFinishLoading(self)
        case .failure(let code):
            client?.urlProtocol(self, didFailWithError: URLError(code))
        }
    }

    private static func body(of request: URLRequest) -> Data {
        if let data = request.httpBody { return data }
        guard let stream = request.httpBodyStream else { return Data() }
        stream.open()
        defer { stream.close() }
        var data = Data()
        var buffer = [UInt8](repeating: 0, count: 4096)
        while stream.hasBytesAvailable {
            let count = stream.read(&buffer, maxLength: buffer.count)
            if count <= 0 { break }
            data.append(buffer, count: count)
        }
        return data
    }
}
