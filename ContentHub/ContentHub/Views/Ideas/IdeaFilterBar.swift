import SwiftUI

struct IdeaFilterBar: View {
    @Binding var query: String
    @Binding var brand: String // "all" or brand id; pass .constant("all") + showBrandChips=false to hide
    @Binding var used: String // all | no | yes
    @Binding var topic: String // "" means all
    var showBrandChips: Bool = true

    var body: some View {
        FlowLayout(spacing: 8) {
            DarkTextField(placeholder: "Search ideas…", text: $query)
                .frame(width: 220)

            if showBrandChips {
                HStack(spacing: 6) {
                    Button("All brands") { brand = "all" }.buttonStyle(ChipButtonStyle(on: brand == "all"))
                    ForEach(Brand.all) { b in
                        Button {
                            brand = b.id
                        } label: {
                            HStack(spacing: 5) { Circle().fill(b.color).frame(width: 7, height: 7); Text(b.name) }
                        }.buttonStyle(ChipButtonStyle(on: brand == b.id))
                    }
                }
            }

            SegmentedChips(options: [("all", "All"), ("no", "Not yet used"), ("yes", "Used")], selection: $used)

            StringPicker(placeholder: "All topic types", selection: $topic, options: Catalog.topics.map { ($0, $0) })
        }
    }
}
