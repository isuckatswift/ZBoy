import Foundation

struct CartridgeLoader {
    func load(from url: URL) throws -> Cartridge {
        let fileExtension = url.pathExtension.lowercased()
        guard fileExtension == "gb" || fileExtension == "gbc" else {
            throw CartridgeError.unsupportedFileExtension(fileExtension)
        }

        let didStartAccessing = url.startAccessingSecurityScopedResource()
        defer {
            if didStartAccessing {
                url.stopAccessingSecurityScopedResource()
            }
        }

        let romData: Data
        do {
            romData = try Data(contentsOf: url, options: [.mappedIfSafe])
        } catch {
            throw CartridgeError.unreadableFile
        }

        guard romData.count >= 0x150 else {
            throw CartridgeError.fileTooSmall(actualSize: romData.count)
        }

        let header = try CartridgeHeader(data: romData)
        return Cartridge(
            filename: url.lastPathComponent,
            header: header,
            romData: romData,
            actualFileSizeBytes: romData.count
        )
    }
}
