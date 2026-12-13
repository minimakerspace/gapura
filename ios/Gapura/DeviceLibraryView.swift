import SwiftUI

@MainActor
struct DeviceLibraryView: View {
    @ObservedObject var library: DeviceLibrary
    @State private var editor: Editor?
    @State private var removal: SavedDevice?
    @State private var removalFailed = false

    var body: some View {
        NavigationStack {
            Group {
                if library.unavailable {
                    ContentUnavailableView {
                        Label("Couldn’t read saved devices", systemImage: "exclamationmark.circle")
                    } description: {
                        EmptyView()
                    } actions: {
                        Button("Try again") { library.load() }
                            .buttonStyle(.bordered)
                    }
                } else if library.devices.isEmpty {
                    ContentUnavailableView(
                        "No saved devices",
                        systemImage: "network",
                        description: Text("Join your device’s network, then add its web address.")
                    )
                } else {
                    List(library.devices) { device in
                        NavigationLink(value: device.id) {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(device.name)
                                    .font(.headline)
                                Text(device.address.url.absoluteString)
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                                    .truncationMode(.middle)
                            }
                        }
                        .swipeActions(allowsFullSwipe: false) {
                            Button("Remove", systemImage: "trash", role: .destructive) {
                                removal = device
                            }
                            Button("Edit", systemImage: "pencil") {
                                editor = Editor(device: device)
                            }
                            .tint(Color.accentColor)
                        }
                        .contextMenu {
                            Button("Edit device", systemImage: "pencil") {
                                editor = Editor(device: device)
                            }
                            Button("Remove device", systemImage: "trash", role: .destructive) {
                                removal = device
                            }
                        }
                    }
                }
            }
            .navigationTitle("Gapura")
            .navigationDestination(for: UUID.self) { id in
                if let device = library.devices.first(where: { $0.id == id }) {
                    DeviceView(device: device)
                } else {
                    ContentUnavailableView("Device unavailable", systemImage: "network.slash")
                }
            }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Add device", systemImage: "plus") { editor = Editor(device: nil) }
                        .disabled(library.unavailable)
                }
            }
        }
        .sheet(item: $editor) { editor in
            DeviceEditor(library: library, device: editor.device)
        }
        .confirmationDialog(
            "Remove device?",
            isPresented: Binding(get: { removal != nil }, set: { if !$0 { removal = nil } }),
            titleVisibility: .visible,
            presenting: removal
        ) { device in
            Button("Remove", role: .destructive) {
                do {
                    try library.remove(id: device.id)
                } catch {
                    removalFailed = true
                }
            }
        } message: { device in
            Text("\(device.name) will be removed from this phone.")
        }
        .alert("Couldn’t remove the device", isPresented: $removalFailed) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Try again.")
        }
    }

    private struct Editor: Identifiable {
        let id = UUID()
        let device: SavedDevice?
    }
}

@MainActor
private struct DeviceEditor: View {
    let library: DeviceLibrary
    let device: SavedDevice?

    @Environment(\.dismiss) private var dismiss
    @State private var name: String
    @State private var address: String
    @State private var errorMessage: String?

    init(library: DeviceLibrary, device: SavedDevice?) {
        self.library = library
        self.device = device
        _name = State(initialValue: device?.name ?? "")
        _address = State(initialValue: device?.address.url.absoluteString ?? "")
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Device name", text: $name)
                        .textInputAutocapitalization(.words)
                    TextField("Web address", text: $address)
                        .keyboardType(.URL)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .privacySensitive()
                } footer: {
                    Text("For example, http://192.168.4.1/")
                }

                if let errorMessage {
                    Text(errorMessage)
                        .foregroundStyle(.red)
                }
            }
            .navigationTitle(device == nil ? "Add device" : "Edit device")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", action: save)
                }
            }
        }
    }

    private func save() {
        let displayName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !displayName.isEmpty else {
            errorMessage = "Enter a name for this device."
            return
        }
        guard let parsed = DeviceAddress(address) else {
            errorMessage = "Enter a full HTTP or HTTPS address without a username or password."
            return
        }

        do {
            try library.save(id: device?.id, name: displayName, address: parsed)
            dismiss()
        } catch {
            errorMessage = "Couldn’t save your changes. Try again."
        }
    }
}
