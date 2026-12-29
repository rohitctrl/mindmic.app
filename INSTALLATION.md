# MindMic Installation Guide

Mindmic is free of Apple's $99 a year membership, so Apple hasn't checked it. The one line install is the easiest way in. With a normal download, macOS asks you once to allow the app.

## System Requirements

- **macOS 14.0 or later** (Sonoma or newer)
- **Apple Silicon Mac (M1 or newer)**
- **Microphone access** for voice recording
- **Screen recording permission** for Power Mode features

## Installation Methods

### One line in Terminal (recommended)

Open Terminal, paste this line and press Return:

```bash
curl -fsSL https://github.com/rohitctrl/mindmic.app/releases/latest/download/install.sh | bash
```

It downloads Mindmic from the release page, checks that it is the published file, puts it in Applications and opens it. It asks for no password. Run the same line again to update. Your settings, transcripts and permissions stay. You can [read the script](./install.template.sh) first.

---

### Homebrew

Homebrew provides the easiest installation and update experience.

#### Installation

```bash
# Tap, trust and install in one command
brew install --cask rohitctrl/tap/mindmic
```

Homebrew 6.0.0 and newer require explicit trust for third-party taps. Installing with the full tap name (as above) taps this repository, trusts the cask and installs MindMic in one step. If you prefer to tap first, run `brew tap rohitctrl/homebrew-tap`, then `brew trust --cask rohitctrl/tap/mindmic`, then `brew install --cask mindmic`.

#### First Launch

1. Open Finder and go to Applications folder
2. Double-click MindMic.app. macOS says it can't verify the app. Click **Done**
3. Open **System Settings → Privacy & Security**, scroll down, and click **Open Anyway** next to the MindMic message
4. If macOS says something else, for example that the app is **"damaged"**, don't open it and [tell us](https://github.com/rohitctrl/mindmic.app/issues)
5. Grant permissions when prompted:
   - Microphone access
   - Screen recording access (for Power Mode)

#### Updates

```bash
# Check for updates
brew upgrade --cask mindmic
```

#### Uninstallation

```bash
brew uninstall --cask mindmic
```

---

### Normal download

#### Step 1: Download

Visit the [GitHub Releases page](https://github.com/rohitctrl/mindmic.app/releases) and download the latest:
- `MindMic-2.1.0.dmg` (recommended) or
- `MindMic-2.1.0.zip`

#### Step 2: Verify Download (Optional but Recommended)

Check the SHA256 checksum matches the one in the release notes:

```bash
# For DMG
shasum -a 256 ~/Downloads/MindMic-2.1.0.dmg

# For ZIP
shasum -a 256 ~/Downloads/MindMic-2.1.0.zip
```

#### Step 3: Install

**Using DMG:**
1. Double-click the downloaded DMG file
2. Drag MindMic.app to your Applications folder
3. Eject the DMG

**Using ZIP:**
1. Double-click the ZIP file to extract it
2. Move MindMic.app to your Applications folder

#### Step 4: First Launch (Important!)

1. Open Finder → Applications folder
2. Double-click MindMic.app. macOS says it can't verify the app (*"Apple could not verify MindMic is free of malware"*). Click **Done**
3. Open **System Settings → Privacy & Security**, scroll down, and click **Open Anyway** next to the MindMic message
4. If macOS says something else, for example that the app is **"damaged"**, don't open it and [tell us](https://github.com/rohitctrl/mindmic.app/issues)
5. Grant permissions when prompted

---

## Understanding Security Warnings

### Why Do I See Security Warnings?

MindMic is signed with its own certificate instead of one from Apple, to avoid the $99/year Apple Developer fee. This means:

- **Gatekeeper Warning**: macOS shows "Apple could not verify mindmic is free of malware"
- **This is normal** for apps that Apple has not checked
- **The source code is public**, so anyone can check it

### How to Bypass Security Warnings

1. Try to open MindMic.app (you'll see the warning)
2. Open System Settings → Privacy & Security
3. Find the security section about MindMic
4. Click "Open Anyway" and confirm with your password

> On macOS 15 (Sequoia) and later, right-click → Open no longer bypasses this check. Use Open Anyway.

### After First Launch

Once you've successfully opened MindMic this way, macOS will remember your choice and you can launch it normally (double-click) in the future.

## Granting Permissions

MindMic requires several permissions to function properly:

### Microphone Access

1. When you first try to record, macOS will ask for microphone access
2. Click "OK" to grant access
3. If you accidentally clicked "Don't Allow":
   - Go to System Settings → Privacy & Security → Microphone
   - Find MindMic and enable the toggle

### Screen Recording (Power Mode)

1. Power Mode requires screen recording to analyze active applications
2. When you first enable Power Mode, macOS will ask for screen recording permission
3. Click "Open System Settings" or "Open System Preferences"
4. Find MindMic in the Screen Recording list and enable it
5. Restart MindMic after granting permission

### Apple Events

MindMic uses Apple Events to integrate with browsers and other applications. This is usually granted automatically, but if you encounter issues:

1. Go to System Settings → Privacy & Security → Automation
2. Find MindMic and enable the necessary applications

## Troubleshooting

### App Won't Open

**Problem**: "mindmic" Not Opened. Apple could not verify "mindmic" is free of malware

**Solution**:
1. Open System Settings → Privacy & Security and click "Open Anyway" next to the MindMic message
2. If it says the app is "damaged", don't open it. Delete it, download it again, and [tell us](https://github.com/rohitctrl/mindmic.app/issues) if it stays
3. This is only required on first launch

### Permission Issues

**Problem**: Microphone or screen recording not working

**Solution**:
1. Go to System Settings → Privacy & Security
2. Find the relevant permission (Microphone, Screen Recording)
3. Enable MindMic
4. Restart the app

### App Crashes on Launch

**Problem**: App crashes immediately after opening

**Solutions**:
1. **Check macOS version**: Ensure you're running macOS 14.0 or later
2. **Check architecture**: MindMic is optimized for Apple Silicon (M1/M2/M3)
3. **Reset permissions**: Remove from Applications and reinstall
4. **Check logs**: Open Console.app and look for MindMic errors

### Homebrew Installation Fails

**Problem**: `brew install --cask rohitctrl/tap/mindmic` fails

**Solutions**:
1. **Untrusted tap error**: On Homebrew 6.0.0 or newer, use the full install command `brew install --cask rohitctrl/tap/mindmic`, or run `brew trust --cask rohitctrl/tap/mindmic` after tapping
2. **Update Homebrew**: `brew update && brew upgrade`
3. **Check tap**: `brew tap rohitctrl/homebrew-tap`
4. **Check internet connection**: Ensure you can access GitHub
5. **Try manual installation**: Use direct download method

### DMG Won't Mount

**Problem**: Downloaded DMG shows as damaged

**Solutions**:
1. **Redownload**: The file may be corrupted
2. **Check checksum**: Verify SHA256 matches release notes
3. **Try ZIP version**: Download the ZIP instead of DMG

## Advanced Installation

### Building from Source

If you want to build MindMic yourself:

```bash
# Clone the repository
git clone https://github.com/rohitctrl/mindmic.app.git
cd mindmic.app

# Open in Xcode
open mindmic.xcodeproj

# Build and run from Xcode
# Or use command line:
xcodebuild -project mindmic.xcodeproj -scheme mindmic -configuration Release build
```

### Command Line Usage

After installation via Homebrew, you can also use command line tools:

```bash
# Check if MindMic is properly installed
brew list --cask | grep mindmic

# Get installation information
brew info --cask mindmic
```

## Verification and Security

### Verifying Download Integrity

Always verify your download using SHA256 checksums:

1. Go to the [GitHub Releases page](https://github.com/rohitctrl/mindmic.app/releases)
2. Copy the SHA256 checksum from the release notes
3. Run this command in Terminal:
   ```bash
   shasum -a 256 ~/Downloads/MindMic-2.1.0.dmg
   ```
4. Compare the output with the checksum from the release notes

### Code Review

MindMic is open source! You can review the code at:
- **Main repository**: https://github.com/rohitctrl/mindmic.app
- **Issues and discussions**: https://github.com/rohitctrl/mindmic.app/issues

## Support

### Getting Help

- **Documentation**: Check the main README.md in the repository
- **Issues**: Report bugs at https://github.com/rohitctrl/mindmic.app/issues
- **Discussions**: Ask questions at https://github.com/rohitctrl/mindmic.app/discussions

### Contributing

If you experience issues and have solutions:
1. Check existing issues first
2. Create detailed bug reports
3. Include macOS version and error messages
4. Consider contributing fixes

## FAQ

**Q: Is MindMic safe to use?**
A: The code is public, so anyone can review it. The warning appears because Apple has not checked the app.

**Q: Why hasn't Apple checked MindMic?**
A: That needs the Apple Developer Program, which costs $99/year.

**Q: Will this affect my computer's security?**
A: No. MindMic only requests permissions it needs for transcription and enhancement features.

**Q: How do updates work?**
A: With Homebrew: `brew upgrade --cask mindmic`. Otherwise Mindmic tells you when there is a new version, or you run the one line install again.

**Q: Can I use this on an Intel Mac?**
A: Not with the current build. Releases are Apple Silicon only (M1 or newer), macOS 14.0+.

---

**Thank you for installing MindMic!** If you find the app useful, consider starring the repository on GitHub or contributing to the project.
