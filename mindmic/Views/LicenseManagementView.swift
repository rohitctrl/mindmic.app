import SwiftUI

struct LicenseManagementView: View {
    @StateObject private var licenseViewModel = LicenseViewModel()
    let appVersion = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "Unknown"
    
    private var isLicensed: Bool { licenseViewModel.licenseState == .licensed }

    var body: some View {
        InkPage(width: .infinity) {
            InkHeader(
                isLicensed ? "Mindmic Pro" : "Upgrade to Pro",
                subtitle: isLicensed ? "Thank you for supporting Mindmic" : "Transcribe what you say to text\ninstantly with AI",
                art: .rosette
            )
            .overlay(alignment: .topLeading) {
                Text("v\(appVersion)")
                    .ink(14, .semibold, line: 18)
                    .padding(.leading, 39)
                    .padding(.top, 14)
            }
        } content: {
            if isLicensed {
                activatedContent
            } else {
                purchaseContent
            }
        }
    }
    
    // MARK: - Not bought yet
    
    @ViewBuilder
    private var purchaseContent: some View {
        // Purchase Card
        VStack(alignment: .leading, spacing: 28) {
            InkTitle("Buy Once,", "Own Forever", size: 88, tracking: -0.06, leading: 0.84)
            InkButton("Upgrade to Mindmic Pro", icon: .right, size: .huge) {
                licenseViewModel.openPurchaseLink()
            }
        }
        .foregroundStyle(Ink.onPink)
        .padding(.horizontal, 36)
        .frame(maxWidth: .infinity, alignment: .leading)
        .frame(height: 274)
        .background {
            InkTone(spacing: 12, color: Ink.hot) { point, size in
                pow(max(0, (point.x - (size.width - 340)) / 340), 1.3) * 0.9
            }
        }
        .background(Ink.pink)
        .inkOnPink()
        InkRule(2)
        
        // Features Grid
        HStack(spacing: 0) {
            featureItem(icon: .chat, title: "Priority Support", isFirst: true)
            featureItem(icon: .loop, title: "Lifetime Access")
            featureItem(icon: .redo, title: "Free Updates")
            featureItem(icon: .mac, title: "Multiple Devices")
        }
        .fixedSize(horizontal: false, vertical: true)
        InkRule(2)
        
        HStack(alignment: .top, spacing: 0) {
            // License Activation
            VStack(alignment: .leading, spacing: 0) {
                Text("Already have a license?").inkHeading().accessibilityAddTraits(.isHeader)
                
                HStack(spacing: 8) {
                    InkField("Enter your license key", text: $licenseViewModel.licenseKey, width: 232)
                    
                    Button {
                        Task { await licenseViewModel.validateLicense() }
                    } label: {
                        Text("Activate")
                            .opacity(licenseViewModel.isValidating ? 0 : 1)
                            .overlay {
                                if licenseViewModel.isValidating {
                                    InkBusyDots(on: Ink.paper, off: Ink.paper.opacity(0.35))
                                }
                            }
                    }
                    .buttonStyle(InkButtonStyle(size: .medium, height: 40))
                    .disabled(licenseViewModel.isValidating)
                }
                .padding(.top, 12)
                
                if let message = licenseViewModel.validationMessage {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        InkSymbol(.cross, size: 15, weight: 2.8)
                        Text(message).ink(15, .semibold, line: 21).fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(.top, 10)
                }
            }
            .padding(.leading, 36)
            .padding(.trailing, 24)
            .padding(.top, 22)
            .frame(width: 400, alignment: .topLeading)
            .frame(maxHeight: .infinity, alignment: .topLeading)
            .overlay(alignment: .trailing) { Rectangle().fill(Ink.ink).frame(width: 2) }
            
            // Already Purchased Section
            VStack(alignment: .leading, spacing: 0) {
                Text("Already purchased?").inkHeading().accessibilityAddTraits(.isHeader)
                Text("Manage your license and device activations")
                    .inkNote()
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 6)
                    .padding(.bottom, 12)
                InkButton("License Management Portal", icon: .external, kind: .outlined, size: .medium) {
                    NSWorkspace.shared.open(AppLinks.licensePortal)
                }
            }
            .padding(.horizontal, 24)
            .padding(.top, 22)
        }
        .frame(minHeight: 236, maxHeight: .infinity, alignment: .topLeading)
    }
    
    private func featureItem(icon: InkIcon, title: String, isFirst: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            InkSymbol(icon, size: 26)
            Text(title).ink(16, .bold, tracking: -0.015, line: 20)
        }
        .padding(.leading, isFirst ? 36 : 22)
        .padding(.trailing, 8)
        .padding(.top, 18)
        .padding(.bottom, 16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .overlay(alignment: .leading) {
            if !isFirst { Rectangle().fill(Ink.ink).frame(width: 2) }
        }
        .accessibilityElement(children: .combine)
    }
    
    // MARK: - Bought
    
    @ViewBuilder
    private var activatedContent: some View {
        HStack(spacing: 0) {
            linkTile(icon: .list, title: "Changelog", isFirst: true) {
                NSWorkspace.shared.open(AppLinks.changelog)
            }
            linkTile(icon: .mail, title: "Email Support") {
                EmailSupport.openSupportEmail()
            }
            linkTile(icon: .book, title: "Docs") {
                if let url = URL(string: "https://www.mindmic.xyz") {
                    NSWorkspace.shared.open(url)
                }
            }
            linkTile(icon: .gift, title: "Tip Jar") {
                if let url = URL(string: "https://buymeacoffee.com/rohiit") {
                    NSWorkspace.shared.open(url)
                }
            }
        }
        InkRule(2)
        
        // Status Card
        HStack(spacing: 18) {
            InkSymbol(.seal, size: 30)
                .foregroundStyle(Ink.onGreen)
                .frame(width: 56, height: 56)
                .background(Ink.green)
            VStack(alignment: .leading, spacing: 3) {
                Text("License Active").ink(30, .heavy, tracking: -0.045, line: 32).accessibilityAddTraits(.isHeader)
                Text(licenseViewModel.activationsLimit > 0
                    ? "This license can be activated on up to \(licenseViewModel.activationsLimit) devices"
                    : "You can use Mindmic Pro on all your personal devices")
                    .ink(16, line: 22.4)
            }
            Spacer(minLength: 12)
            HStack(spacing: 8) {
                Circle().fill(Ink.green).frame(width: 11, height: 11)
                Text("Active").ink(15, .bold, line: 21)
            }
            .accessibilityElement(children: .combine)
        }
        .padding(.horizontal, 36)
        .padding(.vertical, 28)
        InkRule(2)
        
        // Deactivation Card
        VStack(alignment: .leading, spacing: 14) {
            Text("License Management").inkHeading().accessibilityAddTraits(.isHeader)
            InkButton("Deactivate License", icon: .cross, kind: .outlined) {
                licenseViewModel.removeLicense()
            }
        }
        .padding(.horizontal, 36)
        .padding(.vertical, 24)
        
        Spacer(minLength: 0)
        InkTone(spacing: 12) { point, _ in
            pow(max(0, (point.y - 14 + point.x * 0.05) / 210), 1.7) * 0.95
        }
        .frame(height: 190)
    }
    
    private func linkTile(icon: InkIcon, title: String, isFirst: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            LinkTile(icon: icon, title: title, isFirst: isFirst)
        }
        .buttonStyle(InkBareStyle())
    }
}

private struct LinkTile: View {
    let icon: InkIcon
    let title: String
    let isFirst: Bool
    @State private var isHovered = false
    
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top) {
                InkSymbol(icon, size: 30)
                Spacer()
                InkSymbol(.external, size: 15)
            }
            Spacer()
            Text(title).inkSubheading()
        }
        .padding(.leading, isFirst ? 36 : 22)
        .padding(.trailing, 16)
        .padding(.top, 18)
        .padding(.bottom, 16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .frame(height: 128)
        .foregroundStyle(isHovered ? Ink.onPink : Ink.ink)
        .background(isHovered ? Ink.pink : .clear)
        .overlay(alignment: .leading) {
            if !isFirst { Rectangle().fill(Ink.ink).frame(width: 2) }
        }
        .onHover { isHovered = $0 }
    }
}
