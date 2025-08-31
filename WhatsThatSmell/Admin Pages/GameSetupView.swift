import SwiftUI
import PhotosUI
import UniformTypeIdentifiers

struct GameSetupView: View {
    @EnvironmentObject var gameManager: GameManager

    @Binding var scentBoxes: [ScentBox]
    @Binding var rideLogos: [RideLogo]
    @State private var newRideName = ""
    @State private var showRideName = true
    @State private var showAddRideSheet = false

    @State private var imagePickerPresented: Bool = false
    @State private var imagePickerTargetIndex: Int? = nil
    @State private var selectedPhotoItem: PhotosPickerItem? = nil
    @State private var showAssetPickerDialog: Bool = false

    @State private var revealAnswers: Bool = false

    // New state for reorder sheet
    @State private var showReorderSheet = false

    // Sheet detent selections (start large)
    @State private var reorderDetent: PresentationDetent = .large
    @State private var addRideDetent: PresentationDetent = .large

    var body: some View {
        ScrollView(.vertical) {
            VStack {
                AdminPageHeader(
                    icon: "gamecontroller",
                    title: "Game Setup",
                    description: "Configure your game by selecting which rides will appear in the game and assigning physical scent boxes to each one. This setup determines how the game board and scent cards will behave during gameplay."
                )
                .frame(maxWidth: .infinity, alignment: .leading)
                
                .padding(.bottom, 18)

                ScentBoxesSection(
                    scentBoxes: $scentBoxes,
                    rideChoices: rideLogos,
                    revealAnswers: $revealAnswers,
                    showReorderSheet: $showReorderSheet
                )
                RideLogosSection(
                    rideLogos: $rideLogos,
                    newRideName: $newRideName,
                    showRideName: $showRideName,
                    imagePickerTargetIndex: $imagePickerTargetIndex,
                    showAssetPickerDialog: $showAssetPickerDialog,
                    imagePickerPresented: $imagePickerPresented,
                    selectedPhotoItem: $selectedPhotoItem,
                    showAddRideSheet: $showAddRideSheet
                )
            }
            .padding()
        }
        .onAppear {
            if rideLogos.isEmpty {
                rideLogos = RideLogo.defaultRideLogos()
            }
        }
        .confirmationDialog("Pick Image Source", isPresented: $showAssetPickerDialog, titleVisibility: .visible) {
            if let targetIndex = imagePickerTargetIndex {
                ForEach(RideLogo.defaultRideLogos(), id: \.imageName) { asset in
                    Button(asset.name) {
                        var newArray = rideLogos
                        newArray[targetIndex].imageName = asset.imageName
                        newArray[targetIndex].customImageData = nil
                        rideLogos = newArray
                        DispatchQueue.main.async {
                            gameManager.saveGameSetup()
                        }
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
        .photosPicker(isPresented: $imagePickerPresented, selection: $selectedPhotoItem, matching: .images)
        .onChange(of: selectedPhotoItem) { oldItem, newItem in
            guard let targetIndex = imagePickerTargetIndex else { return }
            guard let newItem else { return }
            Task {
                if let data = try? await newItem.loadTransferable(type: Data.self) {
                    DispatchQueue.main.async {
                        var newArray = rideLogos
                        newArray[targetIndex].customImageData = data
                        newArray[targetIndex].imageName = ""
                        rideLogos = newArray
                        DispatchQueue.main.async {
                            gameManager.saveGameSetup()
                        }
                        imagePickerTargetIndex = nil
                        selectedPhotoItem = nil
                    }
                }
            }
        }
        // Present reorder sheet
        .sheet(isPresented: $showReorderSheet) {
            ScentBoxReorderSheet(
                scentBoxes: $scentBoxes,
                rideChoices: rideLogos,
                isPresented: $showReorderSheet
            )
            .environmentObject(gameManager)
            .presentationDetents([.medium, .large], selection: $reorderDetent)
            .presentationCornerRadius(24)
            .presentationBackground(.thinMaterial)
            .presentationDragIndicator(.visible)
            .onAppear { reorderDetent = .large }
        }
        // Add Ride sheet
        .sheet(isPresented: $showAddRideSheet) {
            AddRideSheet(
                isPresented: $showAddRideSheet,
                onAdd: { name, showName, color, logoName, customImageData in
                    rideLogos.append(
                        RideLogo(
                            id: UUID(),
                            imageName: logoName,
                            customImageData: customImageData,
                            name: name,
                            showName: showName,
                            backgroundColor: CodableColor(color)
                        )
                    )
                    DispatchQueue.main.async { gameManager.saveGameSetup() }
                }
            )
            .presentationDetents([.medium, .large], selection: $addRideDetent)
            .presentationCornerRadius(24)
            .presentationBackground(.thinMaterial)
            .presentationDragIndicator(.visible)
            .onAppear { addRideDetent = .large }
        }
    }
}

extension CodableColor {
    init(_ color: Color) {
        let uiColor = UIColor(color)
        self.init(uiColor)
    }
    var swiftUIColor: Color {
        Color(self.color)
    }
}

extension RideLogo {
    var displayedImage: Image {
        if let data = customImageData, let uiImage = UIImage(data: data) {
            return Image(uiImage: uiImage)
        } else if !imageName.isEmpty {
            return Image(imageName)
        } else {
            return Image(systemName: "photo")
        }
    }
}

private struct ScentBoxesSection: View {
    @Binding var scentBoxes: [ScentBox]
    let rideChoices: [RideLogo]
    @Binding var revealAnswers: Bool
    @Binding var showReorderSheet: Bool

    @State private var editingNewBoxID: UUID? = nil
    @State private var pendingRemoveBoxID: UUID? = nil

    var body: some View {
        VStack(alignment: .leading) {
            HStack {
                Text("Scent Boxes")
                    .font(.title2.bold())
                Spacer()
                HStack(spacing: 9) {
                    Toggle("", isOn: $revealAnswers)
                        .toggleStyle(.switch)
                        .labelsHidden()
                    ZStack(alignment: .trailing) {
                        Text("Reveal Answers")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                            .opacity(0) // Reserve space
                        Text(revealAnswers ? "Hide Answers" : "Reveal Answers")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                            .frame(maxWidth: .infinity, alignment: .trailing)
                    }
                    .frame(width: 110)
                }
            }
            .padding(.bottom, 4)
            Button {
                showReorderSheet = true
            } label: {
                Label("Reorder Scent Boxes", systemImage: "arrow.up.arrow.down")
                    .font(.subheadline.weight(.semibold))
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .buttonStyle(.borderedProminent)
            .tint(Color.accentColor.opacity(0.13))
            .foregroundColor(.accentColor)
            .padding(.vertical, 6)
            .padding(.bottom, 2)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 24) {
                    ForEach(scentBoxes.indices, id: \.self) { idx in
                        ScentBoxRow(
                            box: $scentBoxes[idx],
                            rideChoices: rideChoices,
                            onRemove: {
                                if let index = scentBoxes.firstIndex(where: { $0.id == scentBoxes[idx].id }) {
                                    scentBoxes.remove(at: index)
                                }
                            },
                            onCancelNewBox: {
                                pendingRemoveBoxID = scentBoxes[idx].id
                                editingNewBoxID = nil
                            },
                            editingNewBoxID: $editingNewBoxID,
                            revealAnswers: revealAnswers
                        )
                        .padding(.leading, idx == 0 ? 10 : 0)
                    }
                    AddScentBoxCard {
                        let newID = UUID()
                        scentBoxes.append(ScentBox(id: newID, label: "New Box", correctRideID: nil))
                        editingNewBoxID = newID
                    }
                    .frame(width: 170, height: 220)
                }
            }
            .contentMargins(.vertical, 14)

            Divider().padding(.vertical)
        }
        .onChange(of: editingNewBoxID) { _, newValue in
            if newValue == nil, let removeID = pendingRemoveBoxID {
                if let index = scentBoxes.firstIndex(where: { $0.id == removeID }) {
                    scentBoxes.remove(at: index)
                }
                pendingRemoveBoxID = nil
            }
        }
    }

    private struct AddScentBoxCard: View {
        let onTap: () -> Void

        var body: some View {
            Button(action: onTap) {
                VStack(spacing: 8) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 28, style: .continuous)
                            .fill(Color.accentColor.opacity(0.2))
                            .frame(width: 120, height: 120)
                            .shadow(color: .black.opacity(0.15), radius: 5, x: 0, y: 3)
                        Image(systemName: "plus")
                            .font(.system(size: 40, weight: .bold))
                            .foregroundColor(Color.accentColor)
                    }
                    Text("Add Box")
                        .font(.headline)
                        .foregroundColor(Color.accentColor)
                        .multilineTextAlignment(.center)
                }
                .frame(width: 170, height: 220)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
    }
}

// MARK: - ScentBoxReorderSheet
struct ScentBoxReorderSheet: View {
    @EnvironmentObject var gameManager: GameManager

    @Binding var scentBoxes: [ScentBox]
    let rideChoices: [RideLogo]
    @Binding var isPresented: Bool

    @Environment(\.dismiss) private var dismiss
    @State private var workingBoxes: [ScentBox] = []
    @State private var editMode: EditMode = .active

    var body: some View {
        NavigationStack {
            List {
                Section(header: Text("Drag to reorder boxes")
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .padding(.top, 2)
                ) {
                    ForEach(workingBoxes) { box in
                        HStack(spacing: 12) {
                            Text(box.label)
                                .font(.body.weight(.medium))
                            Spacer()
                            if let rideID = box.correctRideID,
                               let ride = rideChoices.first(where: { $0.id == rideID }) {
                                VStack(alignment: .trailing, spacing: 1) {
                                    Text(ride.name)
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                }
                            }
                        }
                        .padding(.vertical, 6)
                    }
                    .onMove(perform: move)
                }
            }
            .listStyle(.insetGrouped)
            .environment(\.editMode, .constant(.active))
            .scrollContentBackground(.visible)
            .background(.thinMaterial)
            .navigationTitle("Reorder Boxes")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        isPresented = false
                        dismiss()
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        scentBoxes = workingBoxes
                        gameManager.saveGameSetup()
                        isPresented = false
                        dismiss()
                    }
                }
            }
        }
        .onAppear {
            self.workingBoxes = scentBoxes
        }
    }

    private func move(from source: IndexSet, to destination: Int) {
        workingBoxes.move(fromOffsets: source, toOffset: destination)
    }
}

struct ScentBoxRow: View {
    @EnvironmentObject var gameManager: GameManager

    @Binding var box: ScentBox
    let rideChoices: [RideLogo]
    let onRemove: () -> Void
    let onCancelNewBox: () -> Void
    @Binding var editingNewBoxID: UUID?
    let revealAnswers: Bool

    @State private var showEditRideSheet = false
    // Detent selection for the edit sheet
    @State private var editBoxDetent: PresentationDetent = .large

    var body: some View {
        let isNewBox = editingNewBoxID == box.id
        ZStack {
            if revealAnswers {
                ZStack {
                    RoundedRectangle(cornerRadius: 28, style: .continuous)
                        .fill(.ultraThinMaterial)
                    if let rideID = box.correctRideID,
                       let rideLogo = rideChoices.first(where: { $0.id == rideID }) {
                        RoundedRectangle(cornerRadius: 28, style: .continuous)
                            .fill(rideLogo.backgroundColor.swiftUIColor.opacity(0.18))
                    }
                }
            } else {
                RoundedRectangle(cornerRadius: 28, style: .continuous)
                    .fill(Color.gray.opacity(0.18))
            }
        }
        .overlay(
            VStack(spacing: revealAnswers ? 10 : 14) {
                if revealAnswers {
                    Group {
                        if let rideID = box.correctRideID,
                           let rideLogo = rideChoices.first(where: { $0.id == rideID }) {
                            rideLogo.displayedImage
                                .resizable()
                                .scaledToFit()
                                .frame(width: 70, height: 70)
                                .clipShape(RoundedRectangle(cornerRadius: 12))
                                .shadow(radius: 3)
                        } else {
                            Image(systemName: "photo")
                                .resizable()
                                .scaledToFit()
                                .frame(width: 70, height: 70)
                                .foregroundColor(.secondary)
                        }
                    }
                    Text(rideChoices.first(where: { $0.id == box.correctRideID })?.name ?? "No Ride Assigned")
                        .font(.subheadline)
                        .foregroundColor(box.correctRideID == nil ? .secondary : .primary)
                        .lineLimit(1)
                        .frame(maxWidth: 150)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Text(box.label)
                    .font(.headline)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 150)
                if revealAnswers {
                    Button("Edit") {
                        editBoxDetent = .large
                        showEditRideSheet = true
                    }
                    .buttonStyle(.bordered)
                    .help("Edit Scent Box Ride Assignment")
                    .frame(maxWidth: .infinity)
                    .padding(.top, 4)
                }
            }
            .padding(12)
            .frame(width: 170, height: 220)
            , alignment: .center
        )
        .frame(width: 170, height: 220)
        .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
        .shadow(color: .black.opacity(revealAnswers ? 0.15 : 0.10), radius: revealAnswers ? 5 : 3, x: 0, y: revealAnswers ? 3 : 2)
        .sheet(isPresented: Binding(
            get: {
                showEditRideSheet || (editingNewBoxID == box.id)
            },
            set: { newVal in
                showEditRideSheet = newVal
                if !newVal && editingNewBoxID == box.id {
                    editingNewBoxID = nil
                }
            }
        )) {
            NavigationStack {
                ScrollView(.vertical) {
                    VStack(spacing: 0) {
                        Group {
                            if let rideID = box.correctRideID,
                               let rideLogo = rideChoices.first(where: { $0.id == rideID }) {
                                rideLogo.displayedImage
                                    .resizable()
                                    .scaledToFit()
                                    .frame(width: 150, height: 150)
                                    .clipShape(RoundedRectangle(cornerRadius: 16))
                                    .shadow(radius: 5)
                                    .padding(.top)
                                    .padding(.bottom, 8)
                            } else {
                                Image(systemName: "photo")
                                    .resizable()
                                    .scaledToFit()
                                    .foregroundColor(.secondary)
                                    .frame(width: 150, height: 150)
                                    .clipShape(RoundedRectangle(cornerRadius: 16))
                                    .shadow(radius: 5)
                                    .padding(.top)
                                    .padding(.bottom, 8)
                            }
                        }

                        Button {
                            withAnimation {
                                showRideGrid.toggle()
                            }
                        } label: {
                            Text(showRideGrid ? "Cancel" : "Change Ride")
                        }
                        .buttonStyle(.bordered)
                        .padding(.top, 4)

                        if showRideGrid {
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 14) {
                                    ForEach(rideChoices, id: \.id) { ride in
                                        Button(action: {
                                            box.correctRideID = ride.id
                                            withAnimation {
                                                showRideGrid = false
                                            }
                                        }) {
                                            VStack(spacing: 8) {
                                                ride.displayedImage
                                                    .resizable()
                                                    .scaledToFit()
                                                    .frame(height: 75)
                                                    .frame(maxWidth: 80, alignment: .center)
                                                    .clipShape(RoundedRectangle(cornerRadius: 16))
                                                    .padding(.top, 8)
                                                    .padding(.horizontal, 8)
                                                Text(ride.name)
                                                    .font(.caption)
                                                    .foregroundColor(.primary)
                                                    .lineLimit(2)
                                                    .multilineTextAlignment(.center)
                                                    .frame(maxWidth: 100, alignment: .center)
                                            }
                                            .frame(width: 120, height: 130, alignment: .top)
                                            .padding(10)
                                            .background(
                                                ZStack {
                                                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                                                        .fill(Color.white)
                                                        .shadow(color: .black.opacity(0.09), radius: 4, x: 0, y: 2)
                                                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                                                        .fill(ride.backgroundColor.swiftUIColor.opacity(0.18))
                                                        .padding(5)
                                                }
                                            )
                                        }
                                        .contentShape(RoundedRectangle(cornerRadius: 18))
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 18)
                                                .stroke(box.correctRideID == ride.id ? Color.accentColor : Color.clear, lineWidth: 3)
                                        )
                                        .buttonStyle(.plain)
                                    }
                                    Button(action: {
                                        box.correctRideID = nil
                                        withAnimation {
                                            showRideGrid = false
                                        }
                                    }) {
                                        VStack(spacing: 8) {
                                            ZStack {
                                                RoundedRectangle(cornerRadius: 16)
                                                    .fill(Color.gray.opacity(0.15))
                                                    .frame(height: 75)
                                                    .frame(maxWidth: 80)
                                                    .padding(.top, 8)
                                                    .padding(.horizontal, 8)
                                                Image(systemName: "nosign")
                                                    .resizable()
                                                    .scaledToFit()
                                                    .foregroundColor(.gray)
                                                    .frame(width: 50, height: 50)
                                            }
                                            Text("No Ride")
                                                .font(.caption)
                                                .foregroundColor(.primary)
                                                .lineLimit(2)
                                                .multilineTextAlignment(.center)
                                                .frame(maxWidth: 100, alignment: .center)
                                        }
                                        .frame(width: 120, height: 130, alignment: .top)
                                        .padding(10)
                                        .background(
                                            ZStack {
                                                RoundedRectangle(cornerRadius: 18, style: .continuous)
                                                    .fill(Color.white)
                                                    .shadow(color: .black.opacity(0.09), radius: 4, x: 0, y: 2)
                                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                                    .fill(Color.gray.opacity(0.13))
                                                    .padding(5)
                                            }
                                        )
                                    }
                                    .contentShape(RoundedRectangle(cornerRadius: 18))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 18)
                                            .stroke(box.correctRideID == nil ? Color.accentColor : Color.clear, lineWidth: 3)
                                    )
                                    .buttonStyle(.plain)
                                }
                                .padding(.vertical, 6)
                                .padding(.horizontal)
                            }
                        }

                        VStack(alignment: .leading, spacing: 12) {
                            Text("Details")
                                .font(.headline)
                                .padding(.top, 6)

                            TextField("Box Label", text: $editLabel)
                                .textFieldStyle(.roundedBorder)
                        }
                        .padding()
                        .background(
                            RoundedRectangle(cornerRadius: 20, style: .continuous)
                                .fill(.ultraThinMaterial)
                        )
                        .padding(.horizontal)
                        .padding(.top, 12)

                        Button(role: .destructive) {
                            onRemove()
                            showEditRideSheet = false
                        } label: {
                            Text("Remove Scent Box")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.bordered)
                        .padding(.horizontal)
                        .padding(.top, 12)

                    }
                }
                .navigationTitle("Edit Scent Box")
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done") {
                            box.label = editLabel
                            gameManager.saveGameSetup()
                            showEditRideSheet = false
                            if editingNewBoxID == box.id {
                                editingNewBoxID = nil
                            }
                        }
                        .disabled(editLabel.isEmpty)
                    }
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Cancel") {
                            if isNewBox {
                                onCancelNewBox()
                                showEditRideSheet = false
                            } else {
                                showEditRideSheet = false
                            }
                        }
                    }
                }
                .padding(.bottom)
                .background(
                    Group {
                        if let rideID = box.correctRideID,
                           let rideLogo = rideChoices.first(where: { $0.id == rideID }) {
                            rideLogo.backgroundColor.swiftUIColor.opacity(0.18)
                        } else {
                            Color.gray.opacity(0.18)
                        }
                    }
                    .ignoresSafeArea()
                )
            }
            .presentationDetents([.medium, .large], selection: $editBoxDetent)
            .presentationCornerRadius(24)
            .presentationBackground(.thinMaterial)
            .presentationDragIndicator(.visible)
            .onAppear {
                editBoxDetent = .large
                editLabel = box.label
            }
        }
    }

    @State private var editLabel: String = ""
    @State private var showRideGrid: Bool = false
}

private struct RideLogosSection: View {
    @EnvironmentObject var gameManager: GameManager

    @Binding var rideLogos: [RideLogo]
    @Binding var newRideName: String
    @Binding var showRideName: Bool

    @Binding var imagePickerTargetIndex: Int?
    @Binding var showAssetPickerDialog: Bool
    @Binding var imagePickerPresented: Bool
    @Binding var selectedPhotoItem: PhotosPickerItem?
    @Binding var showAddRideSheet: Bool

    @State private var showAddCustomDialog: Bool = false
    @State private var showPhotoPicker: Bool = false
    @State private var showFileImporter: Bool = false

    @State private var editingIndex: Int? = nil
    @State private var showEditSheet: Bool = false

    // Detent selections
    @State private var addRideDetent: PresentationDetent = .large
    @State private var editRideDetent: PresentationDetent = .large

    // New: popover control for image row “Add custom”
    @State private var showAddCustomPopoverRow: Bool = false

    var body: some View {
        VStack(alignment: .leading) {
            Text("Ride & Attractions")
                .font(.title2.bold())
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 24) {
                    ForEach(Array(rideLogos.enumerated()), id: \.element.id) { idx, logo in
                        RideLogoCard(
                            logo: logo,
                            showNameGlobal: showRideName,
                            onChangeImage: {
                                // Removed per instructions
                            },
                            onEdit: {
                                editingIndex = idx
                                editRideDetent = .large
                                showEditSheet = true
                            },
                            onDelete: {
                                // Removed delete logic per instructions
                            }
                        )
                        .frame(width: 170, height: 220)
                        .padding(.leading, idx == 0 ? 10 : 0)
                    }
                    AddRideCard {
                        addRideDetent = .large
                        showAddRideSheet = true
                    }
                    .frame(width: 170, height: 220)
                }
            }
            .contentMargins(.vertical, 14)
            .sheet(isPresented: $showAddRideSheet) {
                AddRideSheet(
                    isPresented: $showAddRideSheet,
                    onAdd: { name, showName, color, logoName, customImageData in
                        rideLogos.append(
                            RideLogo(
                                id: UUID(),
                                imageName: logoName,
                                customImageData: customImageData,
                                name: name,
                                showName: showName,
                                backgroundColor: CodableColor(color)
                            )
                        )
                        DispatchQueue.main.async { gameManager.saveGameSetup() }
                    }
                )
                .presentationDetents([.medium, .large], selection: $addRideDetent)
                .presentationCornerRadius(24)
                .presentationBackground(.thinMaterial)
                .presentationDragIndicator(.visible)
                .onAppear { addRideDetent = .large }
            }
            .sheet(isPresented: $showEditSheet) {
                if let idx = editingIndex, rideLogos.indices.contains(idx) {
                    EditRideLogoSheet(
                        logo: $rideLogos[idx],
                        onSave: {
                            DispatchQueue.main.async { gameManager.saveGameSetup() }
                            showEditSheet = false
                            editingIndex = nil
                        },
                        onDiscard: {
                            showEditSheet = false
                            editingIndex = nil
                        },
                        onDelete: {
                            if let idx = editingIndex, rideLogos.indices.contains(idx) {
                                rideLogos.remove(at: idx)
                                DispatchQueue.main.async { gameManager.saveGameSetup() }
                            }
                            showEditSheet = false
                            editingIndex = nil
                        }
                    )
                    .presentationDetents([.medium, .large], selection: $editRideDetent)
                    .presentationCornerRadius(24)
                    .presentationBackground(.thinMaterial)
                    .presentationDragIndicator(.visible)
                    .onAppear { editRideDetent = .large }
                } else {
                    EmptyView()
                }
            }
        }
    }

    private struct RideLogoCard: View {
        let logo: RideLogo
        let showNameGlobal: Bool
        let onChangeImage: () -> Void
        let onEdit: () -> Void
        let onDelete: () -> Void

        var body: some View {
            VStack(spacing: 8) {
                logo.displayedImage
                    .resizable()
                    .scaledToFit()
                    .frame(width: 120, height: 120)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                    .shadow(radius: 4)
                Text(logo.name)
                    .font(.headline)
                    .multilineTextAlignment(.center)
                    .foregroundColor(logo.showName ? .primary : .gray)
                    .frame(maxWidth: 150)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 12) {
                    Button {
                        onEdit()
                    } label: {
                        Text("Edit")
                    }
                    .buttonStyle(.bordered)
                    .help("Edit Ride")
                }
            }
            .padding()
            .frame(width: 170, height: 220)
            .background(
                ZStack {
                    RoundedRectangle(cornerRadius: 28, style: .continuous)
                        .fill(.ultraThinMaterial)
                    RoundedRectangle(cornerRadius: 28, style: .continuous)
                        .fill(logo.backgroundColor.swiftUIColor.opacity(0.18))
                }
            )
            .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
            .shadow(color: .black.opacity(0.15), radius: 5, x: 0, y: 3)
        }
    }

    private struct AddRideCard: View {
        let onTap: () -> Void

        var body: some View {
            Button(action: onTap) {
                VStack(spacing: 8) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 28, style: .continuous)
                            .fill(Color.accentColor.opacity(0.2))
                            .frame(width: 120, height: 120)
                            .shadow(color: .black.opacity(0.15), radius: 5, x: 0, y: 3)
                        Image(systemName: "plus")
                            .font(.system(size: 40, weight: .bold))
                            .foregroundColor(Color.accentColor)
                    }
                    Text("Add Ride")
                        .font(.headline)
                        .foregroundColor(Color.accentColor)
                        .multilineTextAlignment(.center)
                }
                .frame(width: 170, height: 220)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
    }

    private struct EditRideLogoSheet: View {
        @Binding var logo: RideLogo
        var onSave: () -> Void
        var onDiscard: () -> Void
        var onDelete: () -> Void

        @State private var name: String
        @State private var showName: Bool
        @State private var color: Color
        @State private var selectedAsset: String
        @State private var customImageData: Data?

        @State private var photoPickerItem: PhotosPickerItem? = nil
        @State private var showPhotoPicker: Bool = false
        @State private var showFileImporter: Bool = false
        @State private var showImagePickerRow: Bool = false

        // Previously confirmationDialog; now popover anchored to the button
        @State private var showAddCustomPopover: Bool = false

        @State private var showingDeleteConfirmation: Bool = false

        init(logo: Binding<RideLogo>, onSave: @escaping () -> Void, onDiscard: @escaping () -> Void, onDelete: @escaping () -> Void) {
            self._logo = logo
            self.onSave = onSave
            self.onDiscard = onDiscard
            self.onDelete = onDelete
            _name = State(initialValue: logo.wrappedValue.name)
            _showName = State(initialValue: logo.wrappedValue.showName)
            _color = State(initialValue: logo.wrappedValue.backgroundColor.swiftUIColor)
            _selectedAsset = State(initialValue: logo.wrappedValue.imageName)
            _customImageData = State(initialValue: logo.wrappedValue.customImageData)
        }

        var body: some View {
            NavigationStack {
                ScrollView(.vertical) {
                    VStack(spacing: 0) {
                        VStack(spacing: 16) {
                            logoImageView
                                .frame(width: 150, height: 150)
                                .clipShape(RoundedRectangle(cornerRadius: 16))
                                .shadow(radius: 5)

                            Button {
                                if showImagePickerRow {
                                    showImagePickerRow = false
                                } else {
                                    withAnimation {
                                        showImagePickerRow = true
                                    }
                                }
                            } label: {
                                Text(showImagePickerRow ? "Don't Change" : "Change Image")
                            }
                            .buttonStyle(.bordered)

                            if showImagePickerRow {
                                ScrollView(.horizontal, showsIndicators: false) {
                                    HStack(spacing: 12) {
                                        ForEach(RideLogo.defaultRideLogos(), id: \.imageName) { asset in
                                            Button(action: {
                                                selectedAsset = asset.imageName
                                                customImageData = nil
                                                withAnimation {
                                                    showImagePickerRow = false
                                                }
                                            }) {
                                                Image(asset.imageName)
                                                    .resizable()
                                                    .aspectRatio(contentMode: .fit)
                                                    .frame(width: 75, height: 75)
                                                    .overlay(
                                                        RoundedRectangle(cornerRadius: 8)
                                                            .stroke(
                                                                (selectedAsset == asset.imageName && customImageData == nil)
                                                                    ? Color.accentColor
                                                                    : .clear,
                                                                lineWidth: 3
                                                            )
                                                    )
                                            }
                                            .buttonStyle(.plain)
                                        }
                                        if let customData = customImageData, let uiImage = UIImage(data: customData) {
                                            Button(action: {
                                                selectedAsset = ""
                                                withAnimation {
                                                    showImagePickerRow = false
                                                }
                                            }) {
                                                Image(uiImage: uiImage)
                                                    .resizable()
                                                    .scaledToFit()
                                                    .frame(width: 75, height: 75)
                                                    .overlay(
                                                        RoundedRectangle(cornerRadius: 8)
                                                            .stroke(Color.accentColor, lineWidth: 3)
                                                    )
                                            }
                                            .buttonStyle(.plain)
                                        }
                                        // Add custom button with an anchored popover
                                        Button(action: {
                                            showAddCustomPopover = true
                                        }) {
                                            VStack {
                                                Image(systemName: "plus")
                                                    .font(.largeTitle)
                                                    .frame(width: 40, height: 40)
                                                Text("Add custom")
                                                    .font(.caption)
                                            }
                                            .frame(width: 75, height: 75)
                                            .background(Color.accentColor.opacity(0.1))
                                            .clipShape(RoundedRectangle(cornerRadius: 8))
                                        }
                                        .buttonStyle(.plain)
                                        .popover(isPresented: $showAddCustomPopover, attachmentAnchor: .rect(.bounds), arrowEdge: .top) {
                                            VStack(spacing: 8) {
                                                Button("Upload Photo") {
                                                    showAddCustomPopover = false
                                                    photoPickerItem = nil
                                                    showPhotoPicker = true
                                                }
                                                .buttonStyle(.bordered)
                                                Button("Upload File") {
                                                    showAddCustomPopover = false
                                                    showFileImporter = true
                                                }
                                                .buttonStyle(.bordered)
                                            }
                                            .padding(10)
                                            .frame(minWidth: 180)
                                        }
                                    }
                                    .padding(.vertical, 8)
                                    .padding(.horizontal, 2)
                                }
                                .frame(height: 91)
                            }
                        }
                        .padding(.horizontal)
                        .padding(.top)

                        VStack(alignment: .leading, spacing: 12) {
                            Text("Details")
                                .font(.headline)
                                .padding(.top, 6)

                            TextField("Ride Name", text: $name)
                                .textFieldStyle(.roundedBorder)

                            Toggle("Show Name", isOn: $showName)

                            ColorPicker("Background Colour", selection: $color)
                        }
                        .padding()
                        .background(
                            RoundedRectangle(cornerRadius: 20, style: .continuous)
                                .fill(.ultraThinMaterial)
                        )
                        .padding(.horizontal)
                        .padding(.top, 12)

                        Button(role: .destructive) {
                            showingDeleteConfirmation = true
                        } label: {
                            Text("Delete Ride")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.bordered)
                        .padding(.horizontal)
                        .padding(.top, 12)
                    }
                }
                .background(Color.clear)
                .background(color.opacity(0.18))
                .background(.ultraThinMaterial)
                .ignoresSafeArea(edges: .bottom)
                .navigationTitle("Edit Ride")
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Discard Changes") {
                            resetStateAndDiscard()
                        }
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Save Changes") {
                            logo.name = name
                            logo.showName = showName
                            logo.backgroundColor = CodableColor(color)
                            logo.imageName = selectedAsset
                            logo.customImageData = customImageData
                            onSave()
                        }
                        .disabled(name.isEmpty || (selectedAsset.isEmpty && customImageData == nil))
                    }
                }
                .photosPicker(isPresented: $showPhotoPicker, selection: $photoPickerItem, matching: .images)
                .onChange(of: photoPickerItem) { oldItem, newItem in
                    if let newItem {
                        Task {
                            if let data = try? await newItem.loadTransferable(type: Data.self) {
                                customImageData = data
                                selectedAsset = ""
                                photoPickerItem = nil
                                showImagePickerRow = false
                            }
                        }
                    }
                }
                .fileImporter(isPresented: $showFileImporter, allowedContentTypes: [UTType.image], allowsMultipleSelection: false) { result in
                    switch result {
                    case .success(let urls):
                        if let url = urls.first {
                            let didAccess = url.startAccessingSecurityScopedResource()
                            defer { if didAccess { url.stopAccessingSecurityScopedResource() } }
                            if let data = try? Data(contentsOf: url) {
                                customImageData = data
                                selectedAsset = ""
                                showImagePickerRow = false
                            } else {
                                print("Failed to read image data from selected file: \(url)")
                            }
                        }
                        showFileImporter = false
                    case .failure(let error):
                        print("File import failed: \(error.localizedDescription)")
                        showFileImporter = false
                    }
                }
                .confirmationDialog("Delete ride?", isPresented: $showingDeleteConfirmation, titleVisibility: .visible) {
                    Button("Delete", role: .destructive) {
                        onDelete()
                    }
                    Button("Cancel", role: .cancel) { }
                }
                .onAppear {
                    name = logo.name
                    showName = logo.showName
                    color = logo.backgroundColor.swiftUIColor
                    selectedAsset = logo.imageName
                    customImageData = logo.customImageData
                }
            }
        }

        private func resetStateAndDiscard() {
            name = logo.name
            showName = logo.showName
            color = logo.backgroundColor.swiftUIColor
            selectedAsset = logo.imageName
            customImageData = logo.customImageData
            onDiscard()
        }

        @ViewBuilder
        private var logoImageView: some View {
            if let data = customImageData, let uiImage = UIImage(data: data) {
                Image(uiImage: uiImage)
                    .resizable()
                    .scaledToFit()
            } else if !selectedAsset.isEmpty {
                Image(selectedAsset)
                    .resizable()
                    .scaledToFit()
            } else {
                Image(systemName: "photo")
                    .resizable()
                    .scaledToFit()
                    .foregroundColor(.secondary)
            }
        }
    }
}

struct AddRideSheet: View {
    @Binding var isPresented: Bool
    var onAdd: (String, Bool, Color, String, Data?) -> Void

    @State private var name: String = ""
    @State private var showName: Bool = true
    @State private var color: Color = AddRideSheet.randomColor()
    @State private var selectedAsset: String = ""
    @State private var customImageData: Data? = nil
    @State private var photoPickerItem: PhotosPickerItem? = nil
    // Previously confirmationDialog; now popover anchored to the button
    @State private var showAddCustomPopover: Bool = false
    @State private var showPhotoPicker: Bool = false
    @State private var showFileImporter: Bool = false
    @State private var showImagePickerRow: Bool = true  // Changed: true by default

    var defaultAssets: [(name: String, image: String)] {
        [
            ("The Curse at Alton Manor", "altonmanor-logo"),
            ("Gangsta Granny", "gangsta-logo"),
            ("Hex", "hex-logo"),
            ("Splash Landings Hotel", "splash-logo"),
            ("Wicker Man", "wickerman-logo")
        ]
    }

    var body: some View {
        NavigationStack {
            ScrollView(.vertical) {
                VStack(spacing: 0) {
                    VStack(spacing: 16) {
                        logoImageView
                            .frame(width: 150, height: 150)
                            .clipShape(RoundedRectangle(cornerRadius: 16))
                            .shadow(radius: 5)

                        Button {
                            if selectedAsset.isEmpty && customImageData == nil {
                                // do nothing, picker is already visible
                            } else {
                                if showImagePickerRow {
                                    showImagePickerRow = false
                                } else {
                                    withAnimation {
                                        showImagePickerRow = true
                                    }
                                }
                            }
                        } label: {
                            Text(buttonLabel)
                        }
                        .buttonStyle(.bordered)

                        if showImagePickerRow {
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 12) {
                                    ForEach(self.defaultAssets, id: \.1) { asset in
                                        Button(action: {
                                            self.selectedAsset = asset.1
                                            self.customImageData = nil
                                            self.name = asset.0
                                            withAnimation {
                                                showImagePickerRow = false
                                            }
                                        }) {
                                            Image(asset.1)
                                                .resizable()
                                                .aspectRatio(contentMode: .fit)
                                                .frame(width: 75, height: 75)
                                                .overlay(
                                                    RoundedRectangle(cornerRadius: 8)
                                                        .stroke(
                                                            self.selectedAsset == asset.1 && self.customImageData == nil
                                                                ? Color.accentColor
                                                                : .clear,
                                                            lineWidth: 3
                                                        )
                                                )
                                        }
                                        .buttonStyle(.plain)
                                    }
                                    if let customData = self.customImageData, let uiImage = UIImage(data: customData) {
                                        Button(action: {
                                            self.selectedAsset = ""
                                            withAnimation {
                                                showImagePickerRow = false
                                            }
                                        }) {
                                            Image(uiImage: uiImage)
                                                .resizable()
                                                .scaledToFit()
                                                .frame(width: 75, height: 75)
                                                .overlay(
                                                    RoundedRectangle(cornerRadius: 8)
                                                        .stroke(Color.accentColor, lineWidth: 3)
                                                )
                                        }
                                        .buttonStyle(.plain)
                                    }
                                    // Add custom button with an anchored popover
                                    Button(action: {
                                        showAddCustomPopover = true
                                    }) {
                                        VStack {
                                            Image(systemName: "plus")
                                                .font(.largeTitle)
                                                .frame(width: 40, height: 40)
                                            Text("Add custom")
                                                .font(.caption)
                                        }
                                        .frame(width: 75, height: 75)
                                        .background(Color.accentColor.opacity(0.1))
                                        .clipShape(RoundedRectangle(cornerRadius: 8))
                                    }
                                    .buttonStyle(.plain)
                                    .popover(isPresented: $showAddCustomPopover, attachmentAnchor: .rect(.bounds), arrowEdge: .top) {
                                        VStack(spacing: 8) {
                                            Button("Upload Photo") {
                                                showAddCustomPopover = false
                                                photoPickerItem = nil
                                                showPhotoPicker = true
                                            }
                                            .buttonStyle(.bordered)
                                            Button("Upload File") {
                                                showAddCustomPopover = false
                                                showFileImporter = true
                                            }
                                            .buttonStyle(.bordered)
                                        }
                                        .padding(10)
                                        .frame(minWidth: 180)
                                    }
                                }
                                .padding(.vertical, 8)
                                .padding(.horizontal, 2)
                            }
                            .frame(height: 91)
                        }
                    }
                    .padding(.horizontal)
                    .padding(.top)

                    VStack(alignment: .leading, spacing: 12) {
                        Text("Details")
                            .font(.headline)
                            .padding(.top, 6)

                        TextField("Ride Name", text: $name)
                            .textFieldStyle(.roundedBorder)

                        Toggle("Show Name", isOn: $showName)

                        ColorPicker("Background Colour", selection: $color)
                    }
                    .padding()
                    .background(
                        RoundedRectangle(cornerRadius: 20, style: .continuous)
                            .fill(.ultraThinMaterial)
                    )
                    .padding(.horizontal)
                    .padding(.top, 12)
                }
            }
            .background(Color.clear)
            .background(color.opacity(0.18))
            .background(.ultraThinMaterial)
            .ignoresSafeArea(edges: .bottom)
            .navigationTitle("Add New Ride")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        isPresented = false
                        showAddCustomPopover = false
                        showPhotoPicker = false
                        showFileImporter = false
                        photoPickerItem = nil
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Add") {
                        onAdd(
                            name,
                            showName,
                            color,
                            selectedAsset,
                            customImageData
                        )
                        isPresented = false
                        showAddCustomPopover = false
                        showPhotoPicker = false
                        showFileImporter = false
                        photoPickerItem = nil
                    }
                    .disabled(name.isEmpty || (selectedAsset.isEmpty && customImageData == nil))
                }
            }
            .photosPicker(isPresented: $showPhotoPicker, selection: $photoPickerItem, matching: .images)
            .onChange(of: photoPickerItem) { oldItem, newItem in
                if let newItem {
                    Task {
                        if let data = try? await newItem.loadTransferable(type: Data.self) {
                            customImageData = data
                            selectedAsset = ""
                            photoPickerItem = nil
                            showImagePickerRow = false
                        }
                    }
                }
            }
            .fileImporter(isPresented: $showFileImporter, allowedContentTypes: [UTType.image], allowsMultipleSelection: false) { result in
                switch result {
                case .success(let urls):
                    if let url = urls.first {
                        let didAccess = url.startAccessingSecurityScopedResource()
                        defer { if didAccess { url.stopAccessingSecurityScopedResource() } }
                        if let data = try? Data(contentsOf: url) {
                            customImageData = data
                            selectedAsset = ""
                            showImagePickerRow = false
                        } else {
                            print("Failed to read image data from selected file: \(url)")
                        }
                    }
                    showFileImporter = false
                case .failure(let error):
                    print("File import failed: \(error.localizedDescription)")
                    showFileImporter = false
                }
            }
        }
    }

    private var buttonLabel: String {
        if showImagePickerRow {
            return "Don't Change"
        } else if selectedAsset.isEmpty && customImageData == nil {
            return "Add Image"
        } else {
            return "Change Image"
        }
    }

    @ViewBuilder
    private var logoImageView: some View {
        if let data = customImageData, let uiImage = UIImage(data: data) {
            Image(uiImage: uiImage)
                .resizable()
                .scaledToFit()
        } else if !selectedAsset.isEmpty {
            Image(selectedAsset)
                .resizable()
                .scaledToFit()
        } else {
            Image(systemName: "photo")
                .resizable()
                .scaledToFit()
                .foregroundColor(.secondary)
        }
    }

    static func randomColor() -> Color {
        Color(hue: Double.random(in: 0...1),
              saturation: Double.random(in: 0.5...1),
              brightness: Double.random(in: 0.7...1))
    }
}
