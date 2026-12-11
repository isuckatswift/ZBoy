import SwiftUI
import UniformTypeIdentifiers

struct ContentView: View {
    @State private var cartridge: Cartridge?
    @State private var isImporterPresented = false
    @State private var isLoading = false
    @State private var importError: String?

    private var supportedROMTypes: [UTType] {
        [UTType(filenameExtension: "gb"), UTType(filenameExtension: "gbc")].compactMap { $0 }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                Color.black
                    .ignoresSafeArea()
                VStack(spacing: 0) {
                    header
                    Spacer(minLength: 32)
                    if isLoading {
                        loadingState
                    } else if let cartridge {
                        cartridgeDetails(cartridge)
                    } else {
                        emptyState
                    }
                    Spacer(minLength: 32)
                    footer
                }
                .padding(.horizontal, 24)
                .padding(.vertical, 20)
                .frame(maxWidth: 720)
            }
            .toolbar(.hidden, for: .navigationBar)
        }
        .preferredColorScheme(.dark)
        .fileImporter(
            isPresented: $isImporterPresented,
            allowedContentTypes: supportedROMTypes,
            allowsMultipleSelection: false,
            onCompletion: handleImport
        )
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("ZBoy")
                    .font(.system(size: 34, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                Spacer()
                Text("EARLY BUILD")
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .tracking(1.2)
                    .foregroundStyle(.gray)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7)
                    .background(Color.white.opacity(0.08))
                    .clipShape(Capsule())
            }
            Text("Game Boy Emulator")
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(.gray)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var emptyState: some View {
        VStack(spacing: 20) {
            Image(systemName: "gamecontroller")
                .font(.system(size: 42, weight: .light))
                .foregroundStyle(.white.opacity(0.75))
                .frame(width: 104, height: 104)
                .background(Color.white.opacity(0.06))
                .clipShape(RoundedRectangle(cornerRadius: 28))
            VStack(spacing: 8) {
                Text("No Game Loaded")
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundStyle(.white)
                Text("Import a .gb or .gbc file to inspect its cartridge information. Games cannot run yet.")
                    .font(.system(size: 14))
                    .foregroundStyle(.gray)
                    .multilineTextAlignment(.center)
                    .lineSpacing(4)
                    .frame(maxWidth: 360)
            }
            importButton
        }
        .frame(maxWidth: .infinity)
    }

    private var loadingState: some View {
        VStack(spacing: 16) {
            ProgressView()
                .tint(.white)
                .scaleEffect(1.2)
            Text("Reading cartridge…")
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(.gray)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }

    private func cartridgeDetails(_ cartridge: Cartridge) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                statusCard(for: cartridge)
                VStack(alignment: .leading, spacing: 12) {
                    Text(cartridge.header.title)
                        .font(.system(size: 26, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(cartridge.filename)
                        .font(.system(size: 13, weight: .regular, design: .monospaced))
                        .foregroundStyle(.gray)
                        .textSelection(.enabled)
                    Divider().overlay(Color.white.opacity(0.12))
                    detailRow("Cartridge type", value: cartridge.header.cartridgeTypeDescription)
                    detailRow("Declared ROM", value: formattedSize(cartridge.header.declaredROMSizeBytes))
                    detailRow("Actual file size", value: formattedSize(cartridge.actualFileSizeBytes))
                    detailRow("RAM", value: formattedSize(cartridge.header.declaredRAMSizeBytes))
                    detailRow("Game Boy Color", value: cartridge.header.supportsGameBoyColor ? "Supported" : "Not declared")
                    detailRow("Super Game Boy", value: cartridge.header.supportsSuperGameBoy ? "Supported" : "Not declared")
                    detailRow("Destination", value: cartridge.header.destinationRegion)
                    detailRow("ROM version", value: "\(cartridge.header.romVersion)")
                }
                .padding(18)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.white.opacity(0.05))
                .clipShape(RoundedRectangle(cornerRadius: 20))
                importButton
            }
            .frame(maxWidth: 560)
            .frame(maxWidth: .infinity)
        }
    }

    private func statusCard(for cartridge: Cartridge) -> some View {
        let hasWarnings = !cartridge.matchesDeclaredROMSize || !cartridge.isHeaderChecksumValid
        return VStack(alignment: .leading, spacing: 8) {
            Label(
                hasWarnings ? "Loaded with warnings" : "ROM loaded and inspected",
                systemImage: hasWarnings ? "exclamationmark.triangle.fill" : "checkmark.circle.fill"
            )
            .font(.system(size: 15, weight: .semibold))
            .foregroundStyle(hasWarnings ? .yellow : .green)
            Text("Cartridge inspection only — game execution is not implemented.")
                .font(.system(size: 13))
                .foregroundStyle(.gray)
            if !cartridge.matchesDeclaredROMSize {
                Text("File size differs from the ROM size declared in its header.")
                    .font(.system(size: 13))
                    .foregroundStyle(.yellow)
            }
            if !cartridge.isHeaderChecksumValid {
                Text("The header checksum is invalid. The ROM was loaded, but its header may be damaged.")
                    .font(.system(size: 13))
                    .foregroundStyle(.yellow)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background((hasWarnings ? Color.yellow : Color.green).opacity(0.08))
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    private func detailRow(_ title: String, value: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Text(title)
                .foregroundStyle(.gray)
            Spacer(minLength: 8)
            Text(value)
                .foregroundStyle(.white)
                .multilineTextAlignment(.trailing)
        }
        .font(.system(size: 14))
        .accessibilityElement(children: .combine)
    }

    private var importButton: some View {
        Button {
            isImporterPresented = true
        } label: {
            Label(cartridge == nil ? "Import ROM" : "Import Another ROM", systemImage: "square.and.arrow.down")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(.black)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 15)
                .background(Color.white)
                .clipShape(RoundedRectangle(cornerRadius: 14))
        }
        .disabled(isLoading)
        .accessibilityHint("Choose a Game Boy ROM file to inspect")
    }

    private var footer: some View {
        VStack(spacing: 6) {
            if let importError {
                Text(importError)
                    .font(.system(size: 13))
                    .foregroundStyle(.red.opacity(0.9))
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 560)
                    .padding(.bottom, 8)
            }
            Text("ZBOY")
                .font(.system(size: 10, weight: .bold, design: .monospaced))
                .tracking(2)
                .foregroundStyle(.gray.opacity(0.8))
            Text("A Game Boy emulator for iOS")
                .font(.system(size: 12))
                .foregroundStyle(.gray.opacity(0.65))
        }
        .frame(maxWidth: .infinity)
    }

    private func formattedSize(_ byteCount: Int) -> String {
        ByteCountFormatter.string(fromByteCount: Int64(byteCount), countStyle: .file)
    }

    private func handleImport(_ result: Result<[URL], Error>) {
        switch result {
        case .success(let urls):
            guard let url = urls.first else { return }
            isLoading = true
            importError = nil
            cartridge = nil
            Task {
                do {
                    let loadedCartridge = try await Task.detached(priority: .userInitiated) {
                        try CartridgeLoader().load(from: url)
                    }.value
                    cartridge = loadedCartridge
                } catch let error as CartridgeError {
                    importError = error.localizedDescription
                } catch {
                    importError = "The selected ROM could not be imported. Please try again."
                }
                isLoading = false
            }
        case .failure:
            importError = "The ROM could not be selected. Please try again."
        }
    }
}

#Preview {
    ContentView()
}
