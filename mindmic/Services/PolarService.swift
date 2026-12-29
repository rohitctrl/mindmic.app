import Foundation
import os

/// Checks license keys with Polar.
///
/// It only uses Polar's customer addresses, which work without an access token.
/// Never put a token in the app: anyone who downloads it can read what is inside.
class PolarService {
    private let organizationId = "6b1b7d44-f402-497f-88b0-d3b61c3f378a"
    private let baseURL: String
    private let session: URLSession
    private let logger = Logger(subsystem: "com.rohitk.Mindmic", category: "PolarService")

    init(session: URLSession = .shared) {
        self.session = session
        let isSandbox = ProcessInfo.processInfo.environment["POLAR_SANDBOX_MODE"] == "true"
        self.baseURL = isSandbox ? "https://sandbox-api.polar.sh" : "https://api.polar.sh"
    }

    private struct ValidationRequest: Encodable {
        let key: String
        let organization_id: String
        let activation_id: String?
    }

    private struct ActivationRequest: Encodable {
        let key: String
        let organization_id: String
        let label: String
        let meta: [String: String]
    }

    private struct LicenseKeyResponse: Decodable {
        let status: String
        let limit_activations: Int?
    }

    private struct ActivationResponse: Decodable {
        let id: String
        let license_key: LicenseKeyResponse
    }

    private struct ErrorResponse: Decodable {
        let detail: String
    }

    // Look up a license key. With an activation ID, the key must also still be active on that device.
    func validateLicenseKeyWithEnhancedErrors(_ key: String, activationId: String? = nil)
        async throws -> (isValid: Bool, requiresActivation: Bool, activationsLimit: Int?)
    {
        let (status, data) = try await send(
            ValidationRequest(key: key, organization_id: organizationId, activation_id: activationId),
            to: "validate")

        switch status {
        case 200...299:
            let license = try JSONDecoder().decode(LicenseKeyResponse.self, from: data)
            return (
                isValid: license.status == "granted",
                requiresActivation: (license.limit_activations ?? 0) > 0,
                activationsLimit: license.limit_activations
            )
        case 404:
            // Unknown, revoked or expired, or the activation was removed
            return (isValid: false, requiresActivation: false, activationsLimit: nil)
        default:
            throw LicenseError.validationFailed(explanation(status: status, data: data))
        }
    }

    // Validate a license key with an activation ID
    func validateLicenseKeyWithActivation(_ key: String, activationId: String) async throws -> Bool {
        try await validateLicenseKeyWithEnhancedErrors(key, activationId: activationId).isValid
    }

    // Activate a license key on this device
    func activateLicenseKey(_ key: String) async throws -> (activationId: String, activationsLimit: Int) {
        let (status, data) = try await send(
            ActivationRequest(
                key: key,
                organization_id: organizationId,
                label: Host.current().localizedName ?? "Unknown Mac",
                meta: ["device_id": Obfuscator.getDeviceIdentifier()]),
            to: "activate")

        guard (200...299).contains(status) else {
            let explanation = explanation(status: status, data: data)
            if explanation.contains("activation limit") {
                throw LicenseError.activationLimitReached(
                    "This license is already in use on as many devices as it allows. Remove one in the License Management Portal, then try again.")
            }
            if explanation.contains("does not support activations") {
                throw LicenseError.activationNotRequired
            }
            throw LicenseError.activationFailed(explanation)
        }

        let activation = try JSONDecoder().decode(ActivationResponse.self, from: data)
        return (activationId: activation.id, activationsLimit: activation.license_key.limit_activations ?? 0)
    }

    private func send(_ body: some Encodable, to endpoint: String) async throws -> (status: Int, data: Data) {
        var request = URLRequest(url: URL(string: "\(baseURL)/v1/customer-portal/license-keys/\(endpoint)")!)
        request.httpMethod = "POST"
        request.timeoutInterval = 30.0
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(
            "Mindmic/\(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0")",
            forHTTPHeaderField: "User-Agent")
        request.httpBody = try JSONEncoder().encode(body)

        do {
            let (data, response) = try await session.data(for: request)
            let status = (response as? HTTPURLResponse)?.statusCode ?? 0
            // The answer holds the license key and the customer's name and email, so only log its status
            logger.notice("🔑 License \(endpoint, privacy: .public) answered with HTTP \(status)")
            return (status, data)
        } catch let error as URLError {
            switch error.code {
            case .timedOut:
                throw LicenseError.networkError(
                    "Request timed out. Please check your internet connection and try again.")
            case .notConnectedToInternet:
                throw LicenseError.networkError(
                    "No internet connection. Please check your network and try again.")
            default:
                throw LicenseError.networkError(error.localizedDescription)
            }
        }
    }

    // Polar's own explanation of a problem, or a general one if there is none
    private func explanation(status: Int, data: Data) -> String {
        (try? JSONDecoder().decode(ErrorResponse.self, from: data))?.detail
            ?? "The license server answered with error \(status). Please try again in a few minutes."
    }
}

enum LicenseError: Error, LocalizedError {
    case activationFailed(String)
    case validationFailed(String)
    case activationLimitReached(String)
    case activationNotRequired
    case networkError(String)

    var errorDescription: String? {
        switch self {
        case .activationFailed(let details):
            return "Failed to activate license: \(details)"
        case .validationFailed(let details):
            return "License validation failed: \(details)"
        case .activationLimitReached(let details):
            return "Activation limit reached: \(details)"
        case .activationNotRequired:
            return "This license does not require activation."
        case .networkError(let details):
            return "Network error: \(details)"
        }
    }
}
