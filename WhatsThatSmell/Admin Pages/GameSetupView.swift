import SwiftUI
import PhotosUI
import UniformTypeIdentifiers

struct GameSetupView: View {
    @EnvironmentObject var gameManager: GameManager

    @Binding var scentBoxes: [ScentBox]
    @Binding var rideLogos: [RideLogo]

    // Tie-breaker
    @State private var tieBreakerCorrectAnswerText: String = ""

    // Add/Edit Rides
    @State private var showAddRideSheet = false
    @State private var editingRideID: UUID? = nil

    // Asset picking
    @State private var imagePickerPresented: Bool = false
    @State private var imagePickerTargetIndex: Int? = nil
    @State private var selectedPhotoItem: PhotosPickerItem? = nil
    @State private var showAssetPickerDialog: Bool = false

    // Reorder boxes
    @State private var showReorderSheet = false
    @State private var reorderDetent: PresentationDetent = .large

    // Add ride sheet detent
    @State private var addRideDetent: PresentationDetent = .large

    var body: some View {
        ScrollView(.vertical) {
            VStack(spacing: 16) {
                AdminPageHeader(
                    icon: "gamecontroller",
                    title: "Game Setup",
                    description: "Configure the rides and scent boxes for gameplay. Assign correct answers, manage images, names, and colors."
                )
                .frame(maxWidth: .infinity, alignment: .leading)

                TieBreakerSection(
                    tieBreakerEnabled: $gameManager.tieBreakerEnabled,
                    tieBreakerQuestion: $gameManager.tieBreakerQuestion,
                    tieBreakerCorrectAnswerText: $tieBreakerCorrectAnswerText
                )

                SetupScentBoxesSection(
                    scentBoxes: $scentBoxes,
                    rideChoices: rideLogos,
                    onReorderTapped: { showReorderSheet = true },
                    onAddBox: addBox,
                    onDeleteBox: deleteBox(at:),
                    onDuplicateBox: duplicateBox(at:)
                )

                SetupRideLogosSection(
                    rideLogos: $rideLogos,
                    onChangeImage: { idx in
                        imagePickerTargetIndex = idx
                        showAssetPickerDialog = true
                    },
                    onAddRide: { showAddRideSheet = true },
                    onDeleteRide: deleteRide(at:),
                    onDuplicateRide: duplicateRide(at:),
                    onEditRide: { idx in editingRideID = rideLogos[idx].id }
                )
            }
            .padding(.horizontal)
            .padding(.bottom, 16)
        }
        .onAppear {
            if rideLogos.isEmpty {
                rideLogos = RideLogo.defaultRideLogos()
            }
            tieBreakerCorrectAnswerText = {
                if let v = gameManager.tieBreakerCorrectAnswer {
                    return String(v)
                } else {
                    return ""
                }
            }()
        }
        .onChange(of: tieBreakerCorrectAnswerText) { newText in
            let trimmed = newText.trimmingCharacters(in: .whitespacesAndNewlines)
            gameManager.tieBreakerCorrectAnswer = Double(trimmed)
        }
        // Asset picking dialog for a specific ride
        .confirmationDialog("Pick Image Source", isPresented: $showAssetPickerDialog, titleVisibility: .visible) {
            if let targetIndex = imagePickerTargetIndex {
                // Offer built-in defaults
                ForEach(RideLogo.defaultRideLogos(), id: \.imageName) { asset in
                    Button(asset.name) {
                        var newArray = rideLogos
                        newArray[targetIndex].imageName = asset.imageName
                        newArray[targetIndex].customImageData = nil
                        rideLogos = newArray
                        DispatchQueue.main.async { gameManager.saveGameSetup() }
                        imagePickerTargetIndex = nil
                    }
                }
                Button("Upload New Image") {
                    selectedPhotoItem = nil
                    imagePickerPresented = true
                }
                Button("Cancel", role: .cancel) {
                    imagePickerTargetIndex = nil
                }
            }
        }
        // Photos picker
        .photosPicker(isPresented: $imagePickerPresented, selection: $selectedPhotoItem, matching: .images)
        .onChange(of: selectedPhotoItem) { newItem in
            guard let targetIndex = imagePickerTargetIndex else { return }
            guard let newItem else { return }
            Task {
                if let data = try? await newItem.loadTransferable(type: Data.self) {
                    await MainActor.run {
                        var newArray = rideLogos
                        newArray[targetIndex].customImageData = data
                        newArray[targetIndex].imageName = "" // custom overrides
                        rideLogos = newArray
                        gameManager.saveGameSetup()
                        imagePickerTargetIndex = nil
                        selectedPhotoItem = nil
                    }
                }
            }
        }
        // Reorder sheet
        .sheet(isPresented: $showReorderSheet) {
            SetupReorderBoxesSheet(scentBoxes: $scentBoxes, isPresented: $showReorderSheet)
                .environmentObject(gameManager)
                .modifier(SheetPresentationStyling(selection: $reorderDetent))
                .onAppear { reorderDetent = .large }
        }
        // Add/Edit ride sheet
        .sheet(isPresented: $showAddRideSheet) {
            SetupAddRideSheet(isPresented: $showAddRideSheet) { name, showName, color, assetName, customImageData in
                rideLogos.append(
                    RideLogo(
                        id: UUID(),
                        imageName: assetName,
                        customImageData: customImageData,
                        name: name,
                        showName: showName,
                        backgroundColor: CodableColor(color)
                    )
                )
                DispatchQueue.main.async { gameManager.saveGameSetup() }
            }
            .modifier(SheetPresentationStyling(selection: $addRideDetent))
            .onAppear { addRideDetent = .large }
        }
    }

    // MARK: - Box actions

    private func addBox() {
        let nextIndex = scentBoxes.count + 1
        let label = "Box \(nextIndex)"
        scentBoxes.append(ScentBox(id: UUID(), label: label, correctRideID: nil))
        gameManager.saveGameSetup()
    }

    private func deleteBox(at index: Int) {
        guard scentBoxes.indices.contains(index) else { return }
        scentBoxes.remove(at: index)
        gameManager.saveGameSetup()
    }

    private func duplicateBox(at index: Int) {
        guard scentBoxes.indices.contains(index) else { return }
        let box = scentBoxes[index]
        let copy = ScentBox(id: UUID(), label: box.label + " Copy", correctRideID: box.correctRideID)
        scentBoxes.insert(copy, at: min(index + 1, scentBoxes.count))
        gameManager.saveGameSetup()
    }

    // MARK: - Ride actions

    private func deleteRide(at index: Int) {
        guard rideLogos.indices.contains(index) else { return }
        rideLogos.remove(at: index)
        gameManager.saveGameSetup()
    }

    private func duplicateRide(at index: Int) {
        guard rideLogos.indices.contains(index) else { return }
        let base = rideLogos[index]
        let copy = RideLogo(
            id: UUID(),
            imageName: base.imageName,
            customImageData: base.customImageData,
            name: base.name + " Copy",
            showName: base.showName,
            backgroundColor: base.backgroundColor,
            customImageStored: base.customImageStored
        )
        rideLogos.insert(copy, at: min(index + 1, rideLogos.count))
        gameManager.saveGameSetup()
    }
}

// MARK: - Tie Breaker Section

private struct TieBreakerSection: View {
    @Binding var tieBreakerEnabled: Bool
    @Binding var tieBreakerQuestion: String
    @Binding var tieBreakerCorrectAnswerText: String

    var body: some View {
        AdminCard(title: "Tie Breaker", icon: "number") {
            VStack(alignment: .leading, spacing: 12) {
                Toggle("Enable Tie Breaker Question", isOn: $tieBreakerEnabled)
                VStack(alignment: .leading, spacing: 6) {
                    Text("Question")
                        .font(.subheadline.weight(.semibold))
                        .foregroundColor(.secondary)
                    TextField("Enter the tie breaker question", text: $tieBreakerQuestion, axis: .vertical)
                        .textFieldStyle(.roundedBorder)
                        .disabled(!tieBreakerEnabled)
                }
                VStack(alignment: .leading, spacing: 6) {
                    Text("Correct Answer (optional)")
                        .font(.subheadline.weight(.semibold))
                        .foregroundColor(.secondary)
                    TextField("Enter the correct numeric answer", text: $tieBreakerCorrectAnswerText)
                        .keyboardType(.decimalPad)
                        .textFieldStyle(.roundedBorder)
                        .disabled(!tieBreakerEnabled)
                }
                Text("Players will be asked this numeric question after submitting their score if enabled.")
                    .font(.footnote)
                    .foregroundColor(.secondary)
            }
        }
    }
}

// MARK: - Scent Boxes Section

private struct SetupScentBoxesSection: View {
    @Binding var scentBoxes: [ScentBox]
    let rideChoices: [RideLogo]

    var onReorderTapped: () -> Void
    var onAddBox: () -> Void
    var onDeleteBox: (Int) -> Void
    var onDuplicateBox: (Int) -> Void

    var body: some View {
        AdminCard(title: "Scent Boxes", icon: "shippingbox") {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("Manage boxes and assign the correct ride for each one.")
                        .foregroundColor(.secondary)
                    Spacer()
                    Button {
                        onReorderTapped()
                    } label: {
                        Label("Reorder", systemImage: "arrow.up.arrow.down")
                    }
                    .buttonStyle(.bordered)
                    Button {
                        onAddBox()
                    } label: {
                        Label("Add Box", systemImage: "plus")
                    }
                    .buttonStyle(.borderedProminent)
                }
                ForEach(scentBoxes.indices, id: \.self) { idx in
                    SetupBoxRow(
                        box: Binding(
                            get: { scentBoxes[idx] },
                            set: { scentBoxes[idx] = $0 }
                        ),
                        rideChoices: rideChoices,
                        onDelete: { onDeleteBox(idx) },
                        onDuplicate: { onDuplicateBox(idx) }
                    )
                }
            }
        }
    }
}

private struct SetupBoxRow: View {
    @Binding var box: ScentBox
    let rideChoices: [RideLogo]
    var onDelete: () -> Void
    var onDuplicate: () -> Void

    private var selectedRideName: String {
        if let id = box.correctRideID, let ride = rideChoices.first(where: { $0.id == id }) {
            return ride.name
        }
        return "None"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                TextField("Box Label", text: $box.label)
                    .textFieldStyle(.roundedBorder)
                Spacer()
                Menu {
                    Button("Duplicate", action: onDuplicate)
                    Button("Delete", role: .destructive, action: onDelete)
                } label: {
                    Image(systemName: "ellipsis.circle")
                        .font(.title3)
                }
            }
            HStack(spacing: 10) {
                Text("Correct Ride")
                    .font(.subheadline.weight(.semibold))
                    .foregroundColor(.secondary)
                Spacer()
                Menu(selectedRideName) {
                    Button("None") { box.correctRideID = nil }
                    ForEach(rideChoices) { ride in
                        Button(ride.name) { box.correctRideID = ride.id }
                    }
                }
                .buttonStyle(.bordered)
            }
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color(.secondarySystemBackground))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(.white.opacity(0.08))
        )
    }
}

// MARK: - Ride Logos Section

private struct SetupRideLogosSection: View {
    @Binding var rideLogos: [RideLogo]

    var onChangeImage: (Int) -> Void
    var onAddRide: () -> Void
    var onDeleteRide: (Int) -> Void
    var onDuplicateRide: (Int) -> Void
    var onEditRide: (Int) -> Void

    var body: some View {
        AdminCard(title: "Ride Logos", icon: "photo") {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("Manage rides and their appearance in the game.")
                        .foregroundColor(.secondary)
                    Spacer()
                    Button(action: onAddRide) {
                        Label("Add Ride", systemImage: "plus")
                    }
                    .buttonStyle(.borderedProminent)
                }
                ForEach(rideLogos.indices, id: \.self) { idx in
                    SetupRideRow(
                        ride: Binding(
                            get: { rideLogos[idx] },
                            set: { rideLogos[idx] = $0 }
                        ),
                        onChangeImage: { onChangeImage(idx) },
                        onDelete: { onDeleteRide(idx) },
                        onDuplicate: { onDuplicateRide(idx) },
                        onEdit: { onEditRide(idx) }
                    )
                }
            }
        }
    }
}

private struct SetupRideRow: View {
    @Binding var ride: RideLogo

    var onChangeImage: () -> Void
    var onDelete: () -> Void
    var onDuplicate: () -> Void
    var onEdit: () -> Void

    private var thumbnail: some View {
        ride.displayedImage
            .resizable()
            .scaledToFill()
            .frame(width: 54, height: 54)
            .background(ride.backgroundColor.swiftUIColor.opacity(0.15))
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(.white.opacity(0.08))
            )
    }

    var body: some View {
        VStack(spacing: 8) {
            HStack(spacing: 12) {
                thumbnail
                VStack(alignment: .leading, spacing: 6) {
                    TextField("Ride Name", text: $ride.name)
                        .textFieldStyle(.roundedBorder)
                    Toggle("Show Name on Card", isOn: $ride.showName)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 6) {
                    ColorPicker("Color", selection: Binding(
                        get: { ride.backgroundColor.swiftUIColor },
                        set: { newColor in ride.backgroundColor = CodableColor(newColor) }
                    ))
                    .labelsHidden()
                    Button(action: onChangeImage) {
                        Label("Change Image", systemImage: "photo.on.rectangle")
                    }
                    .buttonStyle(.bordered)
                }
            }
            HStack {
                Spacer()
                Menu {
                    Button("Duplicate", action: onDuplicate)
                    Button("Delete", role: .destructive, action: onDelete)
                } label: {
                    Image(systemName: "ellipsis.circle")
                        .font(.title3)
                }
            }
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color(.secondarySystemBackground))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(.white.opacity(0.08))
        )
    }
}

// MARK: - Reorder Boxes Sheet

private struct SetupReorderBoxesSheet: View {
    @Binding var scentBoxes: [ScentBox]
    @Binding var isPresented: Bool

    var body: some View {
        NavigationStack {
            List {
                ForEach(scentBoxes.indices, id: \.self) { idx in
                    Text(scentBoxes[idx].label)
                }
                .onMove { indices, newOffset in
                    scentBoxes.move(fromOffsets: indices, toOffset: newOffset)
                }
            }
            .navigationTitle("Reorder Boxes")
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    EditButton()
                }
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") { isPresented = false }
                }
            }
        }
    }
}

// MARK: - Add Ride Sheet

private struct SetupAddRideSheet: View {
    @Binding var isPresented: Bool
    var onAdd: (_ name: String, _ showName: Bool, _ color: Color, _ logoName: String, _ customImageData: Data?) -> Void

    @State private var name: String = ""
    @State private var showName: Bool = true
    @State private var color: Color = .blue
    @State private var logoName: String = ""
    @State private var customImageData: Data? = nil
    @State private var showAssetPickerDialog: Bool = false
    @State private var imagePickerPresented: Bool = false
    @State private var selectedPhotoItem: PhotosPickerItem? = nil

    var body: some View {
        NavigationStack {
            Form {
                Section("Ride") {
                    TextField("Name", text: $name)
                    Toggle("Show Name on Card", isOn: $showName)
                    ColorPicker("Background Color", selection: $color)
                }
                Section("Logo") {
                    HStack {
                        Text(logoName.isEmpty ? "No asset selected" : logoName)
                            .foregroundColor(.secondary)
                        Spacer()
                        Button("Choose") { showAssetPickerDialog = true }
                    }
                    if let data = customImageData, let ui = UIImage(data: data) {
                        Image(uiImage: ui).resizable().scaledToFit().frame(height: 120).cornerRadius(10)
                    } else if !logoName.isEmpty {
                        Image(logoName).resizable().scaledToFit().frame(height: 120).cornerRadius(10)
                    }
                }
            }
            .navigationTitle("Add Ride")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { isPresented = false }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Add") {
                        onAdd(name, showName, color, logoName, customImageData)
                        isPresented = false
                    }
                    .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
        .confirmationDialog("Pick Image Source", isPresented: $showAssetPickerDialog, titleVisibility: .visible) {
            ForEach(RideLogo.defaultRideLogos(), id: \.imageName) { asset in
                Button(asset.name) {
                    logoName = asset.imageName
                    customImageData = nil
                }
            }
            Button("Upload New Image") {
                selectedPhotoItem = nil
                imagePickerPresented = true
            }
            Button("Cancel", role: .cancel) {}
        }
        .photosPicker(isPresented: $imagePickerPresented, selection: $selectedPhotoItem, matching: .images)
        .onChange(of: selectedPhotoItem) { newItem in
            guard let newItem else { return }
            Task {
                if let data = try? await newItem.loadTransferable(type: Data.self) {
                    await MainActor.run {
                        customImageData = data
                        logoName = "" // prefer custom image
                    }
                }
            }
        }
    }
}

// MARK: - Availability-gated sheet styling

private struct SheetPresentationStyling: ViewModifier {
    @Binding var selection: PresentationDetent
    init(selection: Binding<PresentationDetent>) {
        self._selection = selection
    }
    func body(content: Content) -> some View {
        if #available(iOS 16.0, *) {
            content
                .presentationDetents([.medium, .large], selection: $selection)
                .presentationCornerRadius(24)
                .presentationBackground(.thinMaterial)
                .presentationDragIndicator(.visible)
        } else {
            content
        }
    }
}

