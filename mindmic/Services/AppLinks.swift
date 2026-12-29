import Foundation

/// Mindmic's own web addresses.
enum AppLinks {
    /// Polar checkout for Mindmic Personal
    static let purchase = URL(string: "https://buy.polar.sh/polar_cl_401xIWxpmgizQiVbdopV4rgKfOGt4bckq8eaC2bCnCL")!

    /// Where customers find their license keys and remove devices
    static let licensePortal = URL(string: "https://polar.sh/rohits-workspace/portal/request")!

    static let changelog = URL(string: "https://github.com/rohitctrl/mindmic.app/releases")!

    /// The source code of every released version, which the GPL asks for
    static let sourceCode = URL(string: "https://github.com/rohitctrl/mindmic.app")!

    /// The announcements file in this repository's main branch
    static let announcements = URL(string: "https://raw.githubusercontent.com/rohitctrl/mindmic.app/main/announcements.json")!
}
