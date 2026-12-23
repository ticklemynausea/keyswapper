import Foundation

/// Applies key mappings with macOS's own `hidutil`, the same mechanism the original keystickr.sh used.
/// Mappings live in the HID event system itself; no process sits between the keyboard and the OS.
final class MappingApplier {
    struct Step {
        let device: KeyboardDevice?
        let mappings: [KeyMapping]
    }

    private let queue = DispatchQueue(label: "keyswapper.hidutil")

    /// Runs the steps serially and returns a list of error messages (empty on success).
    func apply(_ steps: [Step]) async -> [String] {
        await withCheckedContinuation { continuation in
            queue.async {
                let errors = steps.compactMap { step -> String? in
                    guard let error = Self.run(step) else { return nil }
                    return "\(step.device?.name ?? "All devices"): \(error)"
                }
                continuation.resume(returning: errors)
            }
        }
    }

    private static func run(_ step: Step) -> String? {
        let mappingList = step.mappings.map {
            ["HIDKeyboardModifierMappingSrc": $0.src, "HIDKeyboardModifierMappingDst": $0.dst]
        }
        var arguments = ["property"]
        if let device = step.device {
            arguments += ["--matching", json(["VendorID": device.vendorID, "ProductID": device.productID])]
        }
        arguments += ["--set", json(["UserKeyMapping": mappingList])]

        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/hidutil")
        process.arguments = arguments
        process.standardOutput = FileHandle.nullDevice
        let stderr = Pipe()
        process.standardError = stderr

        do {
            try process.run()
        } catch {
            return error.localizedDescription
        }
        let output = stderr.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()

        guard process.terminationStatus != 0 else { return nil }
        let message = String(decoding: output, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
        return message.isEmpty ? "hidutil exited with status \(process.terminationStatus)" : message
    }

    private static func json(_ object: Any) -> String {
        let data = (try? JSONSerialization.data(withJSONObject: object, options: [.sortedKeys])) ?? Data()
        return String(decoding: data, as: UTF8.self)
    }
}
