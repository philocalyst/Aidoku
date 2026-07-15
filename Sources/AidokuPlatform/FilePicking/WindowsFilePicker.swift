//
//  WindowsFilePicker.swift
//  AidokuPlatform
//
//  Windows file picker: PowerShell + System.Windows.Forms dialogs by default,
//  with optional Win32/WinUI backend injection.
//

import Foundation

/// Optional Win32/WinUI backend for file dialogs.
public protocol WindowsFileDialogBackend: Sendable {
    func openFiles(options: FileOpenOptions) async throws -> [PickedFile]
    func saveFile(options: FileSaveOptions) async throws -> URL?
}

/// Null Windows dialog backend (explicitly unconfigured).
public struct NullWindowsFileDialogBackend: WindowsFileDialogBackend {
    public init() {}

    public func openFiles(options: FileOpenOptions) async throws -> [PickedFile] {
        throw PlatformError.unsupported("Windows file dialog backend not configured")
    }

    public func saveFile(options: FileSaveOptions) async throws -> URL? {
        throw PlatformError.unsupported("Windows file dialog backend not configured")
    }
}

/// PowerShell + WinForms dialog backend (works on desktop Windows without WinUI).
public struct PowerShellWindowsFileDialogBackend: WindowsFileDialogBackend {
    public init() {}

    public func openFiles(options: FileOpenOptions) async throws -> [PickedFile] {
#if os(Windows)
        let filter = Self.makeFilter(options.allowedTypes)
        let multi = options.allowsMultipleSelection
        let title = options.prompt ?? "Open"
        let script: String
        if options.canChooseDirectories {
            script = """
            Add-Type -AssemblyName System.Windows.Forms
            $d = New-Object System.Windows.Forms.FolderBrowserDialog
            $d.Description = '\(Self.escape(title))'
            if ($d.ShowDialog() -eq [System.Windows.Forms.DialogResult]::OK) {
              Write-Output $d.SelectedPath
            }
            """
        } else {
            script = """
            Add-Type -AssemblyName System.Windows.Forms
            $d = New-Object System.Windows.Forms.OpenFileDialog
            $d.Title = '\(Self.escape(title))'
            $d.Multiselect = $\(multi ? "true" : "false")
            $d.Filter = '\(Self.escape(filter))'
            if ($d.ShowDialog() -eq [System.Windows.Forms.DialogResult]::OK) {
              if ($d.Multiselect) { $d.FileNames | ForEach-Object { Write-Output $_ } }
              else { Write-Output $d.FileName }
            }
            """
        }
        let output = try await Self.runPowerShell(script)
        let paths = output
            .split(whereSeparator: \.isNewline)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        return paths.map { PickedFile(url: URL(fileURLWithPath: $0), requiresSecurityScope: false) }
#else
        throw PlatformError.unsupported("PowerShellWindowsFileDialogBackend requires Windows")
#endif
    }

    public func saveFile(options: FileSaveOptions) async throws -> URL? {
#if os(Windows)
        let filter = Self.makeFilter(options.allowedTypes)
        let title = options.prompt ?? "Save"
        let script = """
        Add-Type -AssemblyName System.Windows.Forms
        $d = New-Object System.Windows.Forms.SaveFileDialog
        $d.Title = '\(Self.escape(title))'
        $d.FileName = '\(Self.escape(options.suggestedName))'
        $d.Filter = '\(Self.escape(filter))'
        $d.OverwritePrompt = $true
        if ($d.ShowDialog() -eq [System.Windows.Forms.DialogResult]::OK) {
          Write-Output $d.FileName
        }
        """
        let output = try await Self.runPowerShell(script)
        let path = output.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !path.isEmpty else { return nil }
        return URL(fileURLWithPath: path)
#else
        throw PlatformError.unsupported("PowerShellWindowsFileDialogBackend requires Windows")
#endif
    }

    // MARK: - Helpers

    private static func makeFilter(_ filter: FileTypeFilter) -> String {
        if filter.extensions.isEmpty {
            return "All files (*.*)|*.*"
        }
        let patterns = filter.extensions.map { "*.\($0)" }.joined(separator: ";")
        let label = filter.extensions.map { $0.uppercased() }.joined(separator: ", ")
        return "\(label) (\(patterns))|\(patterns)|All files (*.*)|*.*"
    }

    private static func escape(_ value: String) -> String {
        value
            .replacingOccurrences(of: "'", with: "''")
            .replacingOccurrences(of: "\r", with: " ")
            .replacingOccurrences(of: "\n", with: " ")
    }

#if os(Windows)
    private static func runPowerShell(_ script: String) async throws -> String {
        try await withCheckedThrowingContinuation { continuation in
            let process = Process()
            process.executableURL = URL(fileURLWithPath: "powershell.exe")
            process.arguments = [
                "-NoProfile",
                "-NonInteractive",
                "-ExecutionPolicy", "Bypass",
                "-Command", script,
            ]
            let pipe = Pipe()
            process.standardOutput = pipe
            process.standardError = Pipe()
            do {
                try process.run()
            } catch {
                continuation.resume(throwing: PlatformError.io(error.localizedDescription))
                return
            }
            process.terminationHandler = { proc in
                let data = pipe.fileHandleForReading.readDataToEndOfFile()
                let text = String(data: data, encoding: .utf8) ?? ""
                if proc.terminationStatus == 0 {
                    continuation.resume(returning: text)
                } else {
                    // Cancel / dialog close often exits non-zero with empty output.
                    continuation.resume(returning: text)
                }
            }
        }
    }
#endif
}

/// Windows file picker. Defaults to PowerShell WinForms dialogs on Windows.
public actor WindowsFilePicker: FilePickingService {
    private let backend: any WindowsFileDialogBackend

    public init(backend: (any WindowsFileDialogBackend)? = nil) {
#if os(Windows)
        self.backend = backend ?? PowerShellWindowsFileDialogBackend()
#else
        self.backend = backend ?? NullWindowsFileDialogBackend()
#endif
    }

    public func openFiles(options: FileOpenOptions) async throws -> [PickedFile] {
#if os(Windows)
        return try await backend.openFiles(options: options)
#else
        throw PlatformError.unsupported("WindowsFilePicker is only functional on Windows")
#endif
    }

    public func saveFile(options: FileSaveOptions, data: Data?) async throws -> URL? {
#if os(Windows)
        let url = try await backend.saveFile(options: options)
        if let url, let data {
            try data.write(to: url, options: .atomic)
        }
        return url
#else
        throw PlatformError.unsupported("WindowsFilePicker is only functional on Windows")
#endif
    }
}
