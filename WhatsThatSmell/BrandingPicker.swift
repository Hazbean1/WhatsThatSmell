import SwiftUI
import Foundation

struct BrandingPicker: View {
    @Binding var branding: Branding
    var body: some View {
        VStack {
            Text("Select Branding")
                .font(.title)
                .padding()
            Picker("Branding", selection: $branding) {
                ForEach(Branding.allCases, id: \.self) { brand in
                    Text(brand.rawValue).tag(brand)
                }
            }
            .pickerStyle(.segmented)
            .padding()
            Spacer()
        }
    }
}
