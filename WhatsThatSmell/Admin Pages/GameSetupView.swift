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

    // Selection affordances for cards in setup
    @State private var selectedBoxID: UUID? = nil
    @State private var selectedRideID: UUID? = nil

    // Shared card sizing tuned to match gameplay defaults
    private let cardHeight: CGFloat = 180
    private let cardWidth: CGFloat = 140
    private let cardCornerRadius: CGFloat = 24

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

                // Card-based boxes section (drag a ride card to set correct answer)
                SetupScentBoxesCardsSection(
                    scentBoxes: $scentBoxes,
                    rideChoices: rideLogos,
                    selectedBoxID: $selectedBoxID,
                    onReorderTapped: { showReorderSheet = true },
                    onAddBox: addBox,
                    onDeleteBox: deleteBox(at:),
                    onDuplicateBox: duplicateBox(at:),
                    cardHeight: cardHeight,
                    cardWidth: cardWidth,
                    cardCornerRadius: cardCornerRadius
                )

                // Card-based rides section (draggable cards with inline edit controls)
                SetupRideLogosCardsSection(
                    rideLogos: $rideLogos,
                    selectedRideID: $selectedRideID,
                    onChangeImage: { idx in
                        imagePickerTargetIndex = idx
                        showAssetPickerDialog = true
                    },
                    onAddRide: { showAddRideSheet = true },
                    onDeleteRide: deleteRide(at:),
                    onDuplicateRide: duplicateRide(at:),
                    onEditRide: { idx in editingRideID = rideLogos[idx].id },
                    cardHeight: cardHeight,
                    cardWidth: cardWidth,
                    cardCornerRadius: cardCornerRadius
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

// MARK: - Scent Boxes Card Section (drag from rides to assign)

private struct SetupScentBoxesCardsSection: View {
    @Binding var scentBoxes: [ScentBox]
    let rideChoices: [RideLogo]

    @Binding var selectedBoxID: UUID?

    var onReorderTapped: () -> Void
    var onAddBox: () -> Void
    var onDeleteBox: (Int) -> Void
    var onDuplicateBox: (Int) -> Void

    let cardHeight: CGFloat
    let cardWidth: CGFloat
    let cardCornerRadius: CGFloat

    var body: some View {
        AdminCard(title: "Scent Boxes", icon: "shippingbox") {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("Drag a ride onto a box to set its correct answer, or use the menu.")
                        .foregroundColor(.secondary)
                    Spacer()
                    Button { onReorderTapped() } label: {
                        Label("Reorder", systemImage: "arrow.up.arrow.down")
                    }
                    .buttonStyle(.bordered)
                    Button { onAddBox() } label: {
                        Label("Add Box", systemImage: "plus")
                    }
                    .buttonStyle(.borderedProminent)
                }

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 18) {
                        ForEach(scentBoxes.indices, id: \.self) { idx in
                            let box = scentBoxes[idx]
                            VStack(spacing: 8) {
                                ZStack {
                                    ScentBoxCard(
                                        box: box,
                                        height: cardHeight,
                                        width: cardWidth,
                                        cornerRadius: cardCornerRadius
                                    )
                                    // If a correct ride is chosen, show its card inside (as a preview)
                                    if let rideID = box.correctRideID,
                                       let ride = rideChoices.first(where: { $0.id == rideID }) {
                                        RideLogoCard(
                                            logo: ride,
                                            height: cardHeight,
                                            width: cardWidth,
                                            cornerRadius: cardCornerRadius
                                        )
                                        .shadow(color: .black.opacity(0.06), radius: 3, y: 2)
                                        .allowsHitTesting(false)
                                    }
                                }
                                .contentShape(RoundedRectangle(cornerRadius: cardCornerRadius))
                                .onTapGesture {
                                    withAnimation(.easeInOut(duration: 0.2)) {
                                        selectedBoxID = (selectedBoxID == box.id) ? nil : box.id
                                    }
                                }
                                .modifier(SetupBoxDropTarget(assignToIndex: idx, scentBoxes: $scentBoxes))

                                // Editable label + per-box menu
                                HStack(spacing: 8) {
                                    TextField("Box Label", text: Binding(
                                        get: { scentBoxes[idx].label },
                                        set: { scentBoxes[idx].label = $0 }
                                    ))
                                    .textFieldStyle(.roundedBorder)
                                    .frame(width: max(cardWidth, 160))

                                    Menu {
                                        // Quick clear
                                        Button("Set Correct: None") {
                                            scentBoxes[idx].correctRideID = nil
                                        }
                                        // Choose from rides
                                        ForEach(rideChoices) { ride in
                                            Button("Set Correct: \(ride.name)") {
                                                scentBoxes[idx].correctRideID = ride.id
                                            }
                                        }
                                        Divider()
                                        Button("Duplicate", action: { onDuplicateBox(idx) })
                                        Button("Delete", role: .destructive, action: { onDeleteBox(idx) })
                                    } label: {
                                        Image(systemName: "ellipsis.circle")
                                            .font(.title3)
                                    }
                                }
                                .frame(width: max(cardWidth, 200))
                            }
                        }
                    }
                    .padding(.vertical, 6)
                }
            }
        }
    }
}

// Drag target for assigning correct ride to a box in setup
private struct SetupBoxDropTarget: ViewModifier {
    let assignToIndex: Int
    @Binding var scentBoxes: [ScentBox]

    func body(content: Content) -> some View {
        if #available(iOS 16.0, *) {
            content.dropDestination(for: RideCardPayload.self) { items, _ in
                guard let payload = items.first else { return false }
                guard scentBoxes.indices.contains(assignToIndex) else { return false }
                scentBoxes[assignToIndex].correctRideID = payload.id
                return true
            }
        } else {
            content
        }
    }
}

// MARK: - Ride Logos Card Section

private struct SetupRideLogosCardsSection: View {
    @Binding var rideLogos: [RideLogo]

    @Binding var selectedRideID: UUID?

    var onChangeImage: (Int) -> Void
    var onAddRide: () -> Void
    var onDeleteRide: (Int) -> Void
    var onDuplicateRide: (Int) -> Void
    var onEditRide: (Int) -> Void

    let cardHeight: CGFloat
    let cardWidth: CGFloat
    let cardCornerRadius: CGFloat

    // Simple adaptive columns for iPad
    private var columns: [GridItem] {
        [
            GridItem(.adaptive(minimum: cardWidth + 40, maximum: cardWidth + 80), spacing: 16, alignment: .top)
        ]
    }

    var body: some View {
        AdminCard(title: "Ride Logos", icon: "photo") {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("Manage rides and their appearance. Drag to assign to boxes.")
                        .foregroundColor(.secondary)
                    Spacer()
                    Button(action: onAddRide) {
                        Label("Add Ride", systemImage: "plus")
                    }
                    .buttonStyle(.borderedProminent)
                }

                LazyVGrid(columns: columns, spacing: 18) {
                    ForEach(rideLogos.indices, id: \.self) { idx in
                        let ride = rideLogos[idx]
                        VStack(alignment: .leading, spacing: 10) {
                            // Draggable ride card
                            Group {
                                if #available(iOS 16.0, *) {
                                    RideLogoCard(
                                        logo: ride,
                                        height: cardHeight,
                                        width: cardWidth,
                                        cornerRadius: cardCornerRadius
                                    )
                                    .draggable(RideCardPayload(id: ride.id)) {
                                        RideLogoCard(
                                            logo: ride,
                                            height: cardHeight,
                                            width: cardWidth,
                                            cornerRadius: cardCornerRadius
                                        )
                                    }
                                } else {
                                    RideLogoCard(
                                        logo: ride,
                                        height: cardHeight,
                                        width: cardWidth,
                                        cornerRadius: cardCornerRadius
                                    )
                                }
                            }
                            .onTapGesture {
                                withAnimation(.easeInOut(duration: 0.2)) {
                                    selectedRideID = (selectedRideID == ride.id) ? nil : ride.id
                                }
                            }

                            // Inline edit controls (same fields as before)
                            VStack(alignment: .leading, spacing: 8) {
                                TextField("Ride Name", text: Binding(
                                    get: { rideLogos[idx].name },
                                    set: { rideLogos[idx].name = $0 }
                                ))
                                .textFieldStyle(.roundedBorder)

                                Toggle("Show Name on Card", isOn: Binding(
                                    get: { rideLogos[idx].showName },
                                    set: { rideLogos[idx].showName = $0 }
                                ))

                                HStack(spacing: 8) {
                                    ColorPicker("Color", selection: Binding(
                                        get: { rideLogos[idx].backgroundColor.swiftUIColor },
                                        set: { newColor in rideLogos[idx].backgroundColor = CodableColor(newColor) }
                                    ))
                                    .labelsHidden()

                                    Spacer()

                                    Button(action: { onChangeImage(idx) }) {
                                        Label("Change Image", systemImage: "photo.on.rectangle")
                                    }
                                    .buttonStyle(.bordered)
                                }

                                HStack {
                                    Spacer()
                                    Menu {
                                        Button("Duplicate", action: { onDuplicateRide(idx) })
                                        Button("Delete", role: .destructive, action: { onDeleteRide(idx) })
                                    } label: {
                                        Image(systemName: "ellipsis.circle")
                                            .font(.title3)
                                    }
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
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
            }
        }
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
