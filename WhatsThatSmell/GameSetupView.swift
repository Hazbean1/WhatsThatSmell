import SwiftUI

struct GameSetupView: View {
    @Binding var scentBoxes: [ScentBox]
    @Binding var rideLogos: [RideLogo]
    @State private var newBoxLabel = ""
    @State private var newRideName = ""
    @State private var showRideName = true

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
            ForEach($rideLogos) { $logo in
                HStack {
                    Image(logo.imageName)
                        .resizable()
                        .frame(width: 32, height: 32)
                    TextField("Name", text: $logo.name)
                    Toggle("Show Name", isOn: $logo.showName)
                    Button("Remove") {
                        if let index = rideLogos.firstIndex(of: logo) {
                            rideLogos.remove(at: index)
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
                    rideLogos.append(RideLogo(imageName: "", name: newRideName, showName: showRideName))
                    newRideName = ""
                }
            }
        }
        .padding()
    }
}
