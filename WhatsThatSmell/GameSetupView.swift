import SwiftUI
import PhotosUI

struct GameSetupView: View {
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
                        rideLogos[targetIndex].imageName = asset.imageName
                        rideLogos[targetIndex].customImageData = nil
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
                        rideLogos[targetIndex].customImageData = data
                        rideLogos[targetIndex].imageName = ""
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
            ForEach(Array(rideLogos.enumerated()), id: \.element.id) { index, logo in
                HStack {
                    logo.displayedImage
                        .resizable()
                        .scaledToFit()
                        .frame(height: 32)
                    Button("Change Image") {
                        imagePickerTargetIndex = index
                        showAssetPickerDialog = true
                    }
                    ColorPicker("Background Color", selection: Binding(
                        get: { rideLogos[index].backgroundColor.swiftUIColor },
                        set: { rideLogos[index].backgroundColor = CodableColor($0) }
                    ))
                    .labelsHidden()
                    .frame(width: 60)
                    TextField("Name", text: Binding(
                        get: { rideLogos[index].name },
                        set: { rideLogos[index].name = $0 }
                    ))
                    Toggle("Show Name", isOn: Binding(
                        get: { rideLogos[index].showName },
                        set: { rideLogos[index].showName = $0 }
                    ))
                    Button("Remove") {
                        rideLogos.remove(at: index)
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
