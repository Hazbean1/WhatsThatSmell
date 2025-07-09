import SwiftUI
import PhotosUI

struct GameSetupView: View {
    @EnvironmentObject var gameManager: GameManager

    @Binding var scentBoxes: [ScentBox]
    @Binding var rideLogos: [RideLogo]
    @State private var newBoxLabel = ""
    @State private var newRideName = ""
    @State private var showRideName = true

    @State private var imagePickerPresented: Bool = false
    @State private var imagePickerTargetIndex: Int? = nil
    @State private var selectedPhotoItem: PhotosPickerItem? = nil
    @State private var showAssetPickerDialog: Bool = false

    static func makeDefaultRideLogos() -> [RideLogo] {
        let purpleColor = CodableColor(UIColor.purple)
        let yellowColor = CodableColor(UIColor.yellow)
        let greenColor = CodableColor(UIColor.green)
        let orangeColor = CodableColor(UIColor.orange)
        let redColor = CodableColor(UIColor.red)

        let altonManor = RideLogo(id: UUID(), imageName: "altonmanor-logo", name: "The Curse at Alton Manor", showName: false, backgroundColor: purpleColor)
        let gangstaGranny = RideLogo(id: UUID(), imageName: "gangsta-logo", name: "Gangsta Granny", showName: false, backgroundColor: yellowColor)
        let hex = RideLogo(id: UUID(), imageName: "hex-logo", name: "Hex", showName: false, backgroundColor: greenColor)
        let splash = RideLogo(id: UUID(), imageName: "splash-logo", name: "Splash Landings Hotel", showName: false, backgroundColor: orangeColor)
        let wickerMan = RideLogo(id: UUID(), imageName: "wickerman-logo", name: "Wicker Man", showName: false, backgroundColor: redColor)

        return [
            altonManor,
            gangstaGranny,
            hex,
            splash,
            wickerMan
        ]
    }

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
                selectedPhotoItem: $selectedPhotoItem
            )
        }
        .padding()
        .onAppear {
            if rideLogos.isEmpty {
                rideLogos = Self.makeDefaultRideLogos()
            }
        }
        .confirmationDialog("Pick Image Source", isPresented: $showAssetPickerDialog, titleVisibility: .visible) {
            if let targetIndex = imagePickerTargetIndex {
                ForEach(Self.makeDefaultRideLogos(), id: \.imageName) { asset in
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

    var body: some View {
        VStack(alignment: .leading) {
            Text("Ride/Attraction Logos")
                .font(.title2.bold())
            ForEach(rideLogos) { logo in
                HStack {
                    logo.displayedImage
                        .resizable()
                        .scaledToFit()
                        .frame(height: 32)
                    Button("Change Image") {
                        if let idx = rideLogos.firstIndex(where: { $0.id == logo.id }) {
                            imagePickerTargetIndex = idx
                            showAssetPickerDialog = true
                        }
                    }
                    ColorPicker("Background Color", selection: Binding(
                        get: {
                            if let idx = rideLogos.firstIndex(where: { $0.id == logo.id }) {
                                return rideLogos[idx].backgroundColor.swiftUIColor
                            } else {
                                return .clear
                            }
                        },
                        set: { newColor in
                            if let idx = rideLogos.firstIndex(where: { $0.id == logo.id }) {
                                var newArray = rideLogos
                                newArray[idx].backgroundColor = CodableColor(newColor)
                                rideLogos = newArray
                            }
                        }
                    ))
                    .labelsHidden()
                    .frame(width: 60)
                    TextField("Name", text: Binding(
                        get: {
                            if let idx = rideLogos.firstIndex(where: { $0.id == logo.id }) {
                                return rideLogos[idx].name
                            } else {
                                return ""
                            }
                        },
                        set: { newName in
                            if let idx = rideLogos.firstIndex(where: { $0.id == logo.id }) {
                                var newArray = rideLogos
                                newArray[idx].name = newName
                                rideLogos = newArray
                            }
                        }
                    ))
                    Toggle("Show Name", isOn: Binding(
                        get: {
                            if let idx = rideLogos.firstIndex(where: { $0.id == logo.id }) {
                                return rideLogos[idx].showName
                            } else {
                                return false
                            }
                        },
                        set: { newValue in
                            if let idx = rideLogos.firstIndex(where: { $0.id == logo.id }) {
                                var newArray = rideLogos
                                newArray[idx].showName = newValue
                                rideLogos = newArray
                            }
                        }
                    ))
                    Button("Remove") {
                        if let idx = rideLogos.firstIndex(where: { $0.id == logo.id }) {
                            rideLogos.remove(at: idx)
                            DispatchQueue.main.async {
                                gameManager.saveGameSetup()
                            }
                        }
                    }
                    .foregroundColor(.red)
                }
                .padding(.vertical, 4)
            }
            HStack {
                TextField("New Ride Name", text: $newRideName)
                    .textFieldStyle(.roundedBorder)
                Toggle("Show Name", isOn: $showRideName)
                Button("Add Ride") {
                    guard !newRideName.isEmpty else { return }
                    rideLogos.append(RideLogo(id: UUID(), imageName: "", customImageData: nil, name: newRideName, showName: showRideName, backgroundColor: CodableColor(Color.gray)))
                    newRideName = ""
                }
            }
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

