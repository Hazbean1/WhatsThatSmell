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

    static let defaultRideLogos: [RideLogo] = [
        RideLogo(imageName: "altonmanor-logo", name: "The Curse at Alton Manor", showName: false, backgroundColor: .purple),
        RideLogo(imageName: "gangsta-logo", name: "Gangsta Granny", showName: false, backgroundColor: .yellow),
        RideLogo(imageName: "hex-logo", name: "Hex", showName: false, backgroundColor: .green),
        RideLogo(imageName: "splash-logo", name: "Splash Landings Hotel", showName: false, backgroundColor: .orange),
        RideLogo(imageName: "wickerman-logo", name: "Wicker Man", showName: false, backgroundColor: .red)
    ]

    var body: some View {
        VStack(alignment: .leading) {
            Text("Scent Boxes")
                .font(.title2.bold())
            ForEach($scentBoxes) { $box in
                HStack {
                    Text(box.label)
                    Spacer()
                    Picker("Correct Ride", selection: $box.correctRide) {
                        ForEach(rideLogos, id: \.self) { logo in
                            Text(logo.name).tag(Optional(logo))
                        }
                    }
                    .labelsHidden()
                    Button("Remove") {
                        if let index = scentBoxes.firstIndex(of: box) {
                            scentBoxes.remove(at: index)
                        }
                    }
                    .foregroundColor(.red)
                }
                .padding(.vertical, 4)
            }
            HStack {
                TextField("Box Label", text: $newBoxLabel)
                    .textFieldStyle(.roundedBorder)
                Button("Add Box") {
                    guard !newBoxLabel.isEmpty else { return }
                    scentBoxes.append(ScentBox(label: newBoxLabel, correctRide: nil))
                    newBoxLabel = ""
                }
            }
            Divider().padding(.vertical)

            Text("Ride/Attraction Logos")
                .font(.title2.bold())
            ForEach(Array($rideLogos.enumerated()), id: \.element.id) { index, $logo in
                HStack {
                    logo.displayedImage
                        .resizable()
                        .scaledToFit()
                        .frame(height: 32)
                    Button("Change Image") {
                        imagePickerTargetIndex = index
                        showAssetPickerDialog = true
                    }
                    ColorPicker("Background Color", selection: $logo.backgroundColor)
                        .labelsHidden()
                        .frame(width: 60)
                    TextField("Name", text: $logo.name)
                    Toggle("Show Name", isOn: $logo.showName)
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
                    rideLogos.append(RideLogo(imageName: "", name: newRideName, showName: showRideName))
                    newRideName = ""
                }
            }
        }
        .padding()
        .onAppear {
            if rideLogos.isEmpty {
                rideLogos = Self.defaultRideLogos
            }
        }
        .confirmationDialog("Pick Image Source", isPresented: $showAssetPickerDialog, titleVisibility: .visible) {
            if let targetIndex = imagePickerTargetIndex {
                ForEach(Self.defaultRideLogos, id: \.imageName) { asset in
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
        .onChange(of: selectedPhotoItem) { newItem in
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
