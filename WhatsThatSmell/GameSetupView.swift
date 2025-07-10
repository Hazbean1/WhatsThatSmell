import SwiftUI
import PhotosUI

struct GameSetupView: View {
    @EnvironmentObject var gameManager: GameManager

    @Binding var scentBoxes: [ScentBox]
    @Binding var rideLogos: [RideLogo]
    @State private var newBoxLabel = ""
    @State private var newRideName = ""
    @State private var showRideName = true
    @State private var showAddRideSheet = false

    @State private var imagePickerPresented: Bool = false
    @State private var imagePickerTargetIndex: Int? = nil
    @State private var selectedPhotoItem: PhotosPickerItem? = nil
    @State private var showAssetPickerDialog: Bool = false

    var body: some View {
        VStack(alignment: .leading) {
            ScentBoxesSection(scentBoxes: $scentBoxes, newBoxLabel: $newBoxLabel)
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
    @Binding var newBoxLabel: String

    var body: some View {
        VStack(alignment: .leading) {
            Text("Scent Boxes")
                .font(.title2.bold())
            let rideChoices: [RideLogo] = [] // This will be passed down from GameSetupView if needed in future
            ForEach($scentBoxes) { $box in
                ScentBoxRow(box: $box, rideChoices: rideChoices, onRemove: {
                    if let index = scentBoxes.firstIndex(where: { $0.id == box.id }) {
                        scentBoxes.remove(at: index)
                    }
                })
            }
            HStack {
                TextField("Box Label", text: $newBoxLabel)
                    .textFieldStyle(.roundedBorder)
                Button("Add Box") {
                    guard !newBoxLabel.isEmpty else { return }
                    scentBoxes.append(ScentBox(id: UUID(), label: newBoxLabel, correctRide: nil))
                    newBoxLabel = ""
                }
            }
            Divider().padding(.vertical)
        }
    }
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

    var body: some View {
        VStack(alignment: .leading) {
            Text("Ride/Attraction Logos")
                .font(.title2.bold())
            ForEach(Array(rideLogos.enumerated()), id: \.element.id) { idx, logo in
                RideLogoRow(
                    logo: logo,
                    backgroundColor: backgroundColorBinding(at: idx),
                    name: nameBinding(at: idx),
                    showName: showNameBinding(at: idx),
                    onChangeImage: {
                        imagePickerTargetIndex = idx
                        showAssetPickerDialog = true
                    },
                    onRemove: {
                        rideLogos.remove(at: idx)
                        DispatchQueue.main.async { gameManager.saveGameSetup() }
                    }
                )
            }
            Button {
                showAddRideSheet = true
            } label: {
                Label("Add Ride", systemImage: "plus")
                    .font(.headline)
                    .padding(8)
                    .background(Color.accentColor.opacity(0.1))
                    .clipShape(RoundedRectangle(cornerRadius: 8))
            }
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
                    }
                )
            }
        }
    }

    private func backgroundColorBinding(at idx: Int) -> Binding<Color> {
        Binding<Color>(
            get: {
                guard rideLogos.indices.contains(idx) else { return .clear }
                return rideLogos[idx].backgroundColor.swiftUIColor
            },
            set: { newColor in
                guard rideLogos.indices.contains(idx) else { return }
                var newArray = rideLogos
                newArray[idx].backgroundColor = CodableColor(newColor)
                rideLogos = newArray
            }
        )
    }

    private func nameBinding(at idx: Int) -> Binding<String> {
        Binding<String>(
            get: {
                guard rideLogos.indices.contains(idx) else { return "" }
                return rideLogos[idx].name
            },
            set: { newName in
                guard rideLogos.indices.contains(idx) else { return }
                var newArray = rideLogos
                newArray[idx].name = newName
                rideLogos = newArray
            }
        )
    }

    private func showNameBinding(at idx: Int) -> Binding<Bool> {
        Binding<Bool>(
            get: {
                guard rideLogos.indices.contains(idx) else { return false }
                return rideLogos[idx].showName
            },
            set: { newValue in
                guard rideLogos.indices.contains(idx) else { return }
                var newArray = rideLogos
                newArray[idx].showName = newValue
                rideLogos = newArray
            }
        )
    }

    private struct RideLogoRow: View {
        let logo: RideLogo
        var backgroundColor: Binding<Color>
        var name: Binding<String>
        var showName: Binding<Bool>
        var onChangeImage: () -> Void
        var onRemove: () -> Void

        var body: some View {
            HStack {
                logo.displayedImage
                    .resizable()
                    .scaledToFit()
                    .frame(height: 32)
                Button("Change Image", action: onChangeImage)
                ColorPicker("Background Color", selection: backgroundColor)
                    .labelsHidden()
                    .frame(width: 60)
                TextField("Name", text: name)
                Toggle("Show Name", isOn: showName)
                Button("Remove", action: onRemove)
                    .foregroundColor(.red)
            }
            .padding(.vertical, 4)
        }
    }
}

struct ScentBoxRow: View {
    @Binding var box: ScentBox
    let rideChoices: [RideLogo]
    let onRemove: () -> Void

    var body: some View {
        HStack {
            Text(box.label)
            Spacer()
            Picker("Correct Ride", selection: $box.correctRide) {
                ForEach(rideChoices, id: \.self) { logo in
                    Text(logo.name).tag(Optional(logo))
                }
            }
            .labelsHidden()
            Button("Remove", action: onRemove)
                .foregroundColor(.red)
        }
        .padding(.vertical, 4)
    }
}

struct AddRideSheet: View {
    @Binding var isPresented: Bool
    var onAdd: (String, Bool, Color, String, Data?) -> Void

    @State private var name: String = ""
    @State private var showName: Bool = true
    @State private var color: Color = .gray
    @State private var selectedAsset: String = ""
    @State private var customImageData: Data? = nil
    @State private var photoPickerItem: PhotosPickerItem? = nil
    @State private var showAddCustomDialog: Bool = false
    @State private var showPhotoPicker: Bool = false
    @State private var showFileImporter: Bool = false

    // Default assets colors correspond to RideLogo.defaultRideLogos()
    var defaultAssets: [(name: String, image: String)] {
        [
            ("The Curse at Alton Manor", "altonmanor-logo"),
            ("Gangsta Granny", "gangsta-logo"),
            ("Hex", "hex-logo"),
            ("Splash Landings Hotel", "splash-logo"),
            ("Wicker Man", "wickerman-logo")
        ]
    }
    
    var logoAssetPickerView: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack {
                ForEach(self.defaultAssets, id: \.1) { asset in
                    Button(action: {
                        self.selectedAsset = asset.1
                        self.customImageData = nil
                        // Set name to default for asset, but DO NOT set color
                        self.name = asset.0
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
                // Show custom image preview
                if let customData = self.customImageData, let uiImage = UIImage(data: customData) {
                    Image(uiImage: uiImage)
                        .resizable()
                        .scaledToFit()
                        .frame(width: 75, height: 75)
                        .overlay(
                            RoundedRectangle(cornerRadius: 8)
                                .stroke(Color.accentColor, lineWidth: 3)
                        )
                }
                Button(action: { showAddCustomDialog = true }) {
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
            }
            .padding(.vertical, 8)
            .padding(.horizontal, 2)
        }
        .frame(height: 91)
    }

    var body: some View {
        NavigationView {
            Form {
                Section(header: Text("Ride Logo")) {
                    logoAssetPickerView
                }
                .onChange(of: photoPickerItem) { oldItem, newItem in
                    if let newItem {
                        Task {
                            if let data = try? await newItem.loadTransferable(type: Data.self) {
                                customImageData = data
                                selectedAsset = ""
                                photoPickerItem = nil
                            }
                        }
                    }
                }
                .fileImporter(isPresented: $showFileImporter, allowedContentTypes: [.data], allowsMultipleSelection: false) { result in
                    switch result {
                    case .success(let urls):
                        if let url = urls.first, let data = try? Data(contentsOf: url) {
                            customImageData = data
                            selectedAsset = ""
                        }
                        showFileImporter = false
                    case .failure:
                        showFileImporter = false
                    }
                }
                Section(header: Text("Details")) {
                    TextField("Ride Name", text: $name)
                    Toggle("Show Name", isOn: $showName)
                    ColorPicker("Colour", selection: $color)
                }
            }
            .navigationTitle("Add New Ride")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        isPresented = false
                        showAddCustomDialog = false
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
                        showAddCustomDialog = false
                        showPhotoPicker = false
                        showFileImporter = false
                        photoPickerItem = nil
                    }
                    .disabled(name.isEmpty || (selectedAsset.isEmpty && customImageData == nil))
                }
            }
            .confirmationDialog("Add Custom Logo", isPresented: $showAddCustomDialog) {
                Button("Upload Photo") {
                    photoPickerItem = nil
                    showPhotoPicker = true
                }
                Button("Upload File") {
                    showFileImporter = true
                }
                Button("Cancel", role: .cancel) { }
            }
            .photosPicker(isPresented: $showPhotoPicker, selection: $photoPickerItem, matching: .images)
        }
    }
}

