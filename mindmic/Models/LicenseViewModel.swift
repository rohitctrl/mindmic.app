import Foundation
import AppKit

@MainActor
class LicenseViewModel: ObservableObject {
    enum LicenseState: Equatable {
        case trial(daysRemaining: Int)
        case trialExpired
        case licensed
    }
    
    @Published private(set) var licenseState: LicenseState = .trial(daysRemaining: LicenseViewModel.trialPeriodDays)  // Default to trial
    @Published var licenseKey: String = ""
    @Published var isValidating = false
    @Published var validationMessage: String?
    @Published private(set) var activationsLimit: Int = 0
    
    static let trialPeriodDays = 14
    private let polarService: PolarService
    private let userDefaults: UserDefaults
    
    init(polarService: PolarService = PolarService(), userDefaults: UserDefaults = .standard) {
        self.polarService = polarService
        self.userDefaults = userDefaults
        loadLicenseState()
    }
    
    func startTrial() {
        // Only set trial start date if it hasn't been set before
        if userDefaults.trialStartDate == nil {
            userDefaults.trialStartDate = Date()
            licenseState = .trial(daysRemaining: Self.trialPeriodDays)
            NotificationCenter.default.post(name: .licenseStatusChanged, object: nil)
        }
    }
    
    private func loadLicenseState() {
        // Check for existing license key
        if let licenseKey = userDefaults.licenseKey {
            self.licenseKey = licenseKey
            
            // If we have a license key, trust that it's licensed
            // Skip server validation on startup
            if userDefaults.activationId != nil || !userDefaults.bool(forKey: "MindmicLicenseRequiresActivation") {
                licenseState = .licensed
                activationsLimit = userDefaults.activationsLimit
                return
            }
        }
        
        // Check if this is first launch
        let hasLaunchedBefore = userDefaults.bool(forKey: "MindmicHasLaunchedBefore")
        if !hasLaunchedBefore {
            // First launch - start trial automatically
            userDefaults.set(true, forKey: "MindmicHasLaunchedBefore")
            startTrial()
            return
        }
        
        // Only check trial if not licensed and not first launch
        if let trialStartDate = userDefaults.trialStartDate {
            let daysSinceTrialStart = Calendar.current.dateComponents([.day], from: trialStartDate, to: Date()).day ?? 0
            
            if daysSinceTrialStart >= Self.trialPeriodDays {
                licenseState = .trialExpired
            } else {
                licenseState = .trial(daysRemaining: Self.trialPeriodDays - daysSinceTrialStart)
            }
        } else {
            // No trial has been started yet - start it now
            startTrial()
        }
    }
    
    /// Notices a trial that ended since the app was opened.
    func refresh() {
        loadLicenseState()
    }

    /// Whether a new dictation can start.
    var canUseApp: Bool {
        switch licenseState {
        case .licensed, .trial:
            return true
        case .trialExpired:
            return false
        }
    }
    
    func openPurchaseLink() {
        NSWorkspace.shared.open(AppLinks.purchase)
    }
    
    func validateLicense() async {
        guard !licenseKey.isEmpty else {
            validationMessage = "Please enter a license key"
            return
        }

        isValidating = true
        validationMessage = nil

        do {
            // Use enhanced validation with better error handling
            let licenseCheck = try await polarService.validateLicenseKeyWithEnhancedErrors(licenseKey)

            if !licenseCheck.isValid {
                validationMessage = "Invalid license key"
                isValidating = false
                return
            }

            // Handle based on whether activation is required
            if licenseCheck.requiresActivation {
                // If we already have an activation ID, validate with it
                if let activationId = userDefaults.activationId {
                    let isValid = try await polarService.validateLicenseKeyWithActivation(licenseKey, activationId: activationId)
                    if isValid {
                        // Existing activation is valid
                        userDefaults.licenseKey = licenseKey
                        licenseState = .licensed
                        validationMessage = "License activated successfully!"
                        NotificationCenter.default.post(name: .licenseStatusChanged, object: nil)
                        isValidating = false
                        return
                    }
                }

                // Need to create a new activation
                let (activationId, limit) = try await polarService.activateLicenseKey(licenseKey)

                // Store the key only now, because a stored key counts as licensed at the next launch
                userDefaults.licenseKey = licenseKey
                userDefaults.activationId = activationId
                userDefaults.set(true, forKey: "MindmicLicenseRequiresActivation")
                self.activationsLimit = limit
                userDefaults.activationsLimit = limit

            } else {
                // This license doesn't require activation (unlimited devices)
                userDefaults.licenseKey = licenseKey
                userDefaults.activationId = nil
                userDefaults.set(false, forKey: "MindmicLicenseRequiresActivation")
                self.activationsLimit = licenseCheck.activationsLimit ?? 0
                userDefaults.activationsLimit = licenseCheck.activationsLimit ?? 0

                // Update the license state for unlimited license
                licenseState = .licensed
                validationMessage = "License validated successfully!"
                NotificationCenter.default.post(name: .licenseStatusChanged, object: nil)
                isValidating = false
                return
            }

            // Update the license state for activated license
            licenseState = .licensed
            validationMessage = "License activated successfully!"
            NotificationCenter.default.post(name: .licenseStatusChanged, object: nil)

        } catch LicenseError.activationLimitReached(let details) {
            validationMessage = "Activation limit reached: \(details)"
        } catch LicenseError.activationNotRequired {
            // This is actually a success case for unlimited licenses
            userDefaults.licenseKey = licenseKey
            userDefaults.activationId = nil
            userDefaults.set(false, forKey: "MindmicLicenseRequiresActivation")
            self.activationsLimit = 0
            userDefaults.activationsLimit = 0

            licenseState = .licensed
            validationMessage = "License activated successfully!"
            NotificationCenter.default.post(name: .licenseStatusChanged, object: nil)
        } catch LicenseError.networkError(let details) {
            validationMessage = "Network error: \(details)"
        } catch {
            validationMessage = error.localizedDescription
        }

        isValidating = false
    }
    
    func removeLicense() {
        // The start of the trial stays, so removing a license does not begin a new one.
        userDefaults.licenseKey = nil
        userDefaults.activationId = nil
        userDefaults.set(false, forKey: "MindmicLicenseRequiresActivation")
        userDefaults.activationsLimit = 0
        
        licenseKey = ""
        validationMessage = nil
        activationsLimit = 0
        loadLicenseState()
        NotificationCenter.default.post(name: .licenseStatusChanged, object: nil)
    }
}


// Add UserDefaults extensions for storing activation ID
extension UserDefaults {
    var activationId: String? {
        get { string(forKey: "MindmicActivationId") }
        set { set(newValue, forKey: "MindmicActivationId") }
    }
    
    var activationsLimit: Int {
        get { integer(forKey: "MindmicActivationsLimit") }
        set { set(newValue, forKey: "MindmicActivationsLimit") }
    }
}
