import SwiftUI

struct CalendarMonth: Equatable {
    var year: Int
    var month: Int // 0-based like the web app
}

struct ContentCalendarView: View {
    @EnvironmentObject var store: AppStore
    let list: [ContentItem]
    var brandFixed: String? = nil
    var onOpenExisting: (String) -> Void
    var onNewAt: (String) -> Void

    @State private var cal: CalendarMonth = {
        let c = Calendar.current.dateComponents([.year, .month], from: Date())
        return CalendarMonth(year: c.year ?? 2026, month: (c.month ?? 1) - 1)
    }()
    @State private var dragOverDay: String? = nil

    private let dayCols = Array(repeating: GridItem(.flexible(), spacing: 0), count: 7)

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(monthTitle).font(.system(size: 16, weight: .semibold)).foregroundStyle(Theme.text)
                Spacer()
                HStack(spacing: 6) {
                    Button("‹") { shift(-1) }.buttonStyle(PillButtonStyle())
                    Button("Today") { goToday() }.buttonStyle(PillButtonStyle())
                    Button("›") { shift(1) }.buttonStyle(PillButtonStyle())
                }
            }

            VStack(spacing: 0) {
                LazyVGrid(columns: dayCols, spacing: 0) {
                    ForEach(["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"], id: \.self) { d in
                        Text(d).font(.system(size: 12)).foregroundStyle(Theme.faint)
                            .frame(maxWidth: .infinity).padding(8)
                            .background(Theme.panel2)
                    }
                }
                LazyVGrid(columns: dayCols, spacing: 0) {
                    ForEach(dayModels) { day in
                        dayCell(day)
                    }
                }
            }
            .background(Theme.panel)
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(Theme.border, lineWidth: 1))

            let undated = list.filter { $0.date.isEmpty && $0.statusEnum != .published }
            if !undated.isEmpty {
                HStack {
                    Text("No date yet (\(undated.count))").font(.system(size: 14, weight: .semibold)).foregroundStyle(Theme.text)
                    Spacer()
                    Text("Drag one onto a day to plan it").font(.system(size: 12)).foregroundStyle(Theme.faint)
                }
                .padding(.top, 8)
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 220), spacing: 10)], spacing: 10) {
                    ForEach(undated) { c in
                        ItemCardView(content: c, showBrand: brandFixed == nil, onOpen: { onOpenExisting(c.id) })
                            .draggable(c.id) { DragCardPreview(content: c) }
                    }
                }
            }
        }
    }

    private struct DayModel: Identifiable {
        let id: String // iso date
        let dayNum: Int
        let inMonth: Bool
        let isToday: Bool
        let items: [ContentItem]
    }

    private var monthTitle: String {
        var comps = DateComponents(); comps.year = cal.year; comps.month = cal.month + 1; comps.day = 1
        guard let d = Calendar.current.date(from: comps) else { return "" }
        let f = DateFormatter(); f.dateFormat = "LLLL yyyy"
        return f.string(from: d)
    }

    private var dayModels: [DayModel] {
        var comps = DateComponents(); comps.year = cal.year; comps.month = cal.month + 1; comps.day = 1
        guard let first = Calendar.current.date(from: comps) else { return [] }
        let weekday = Calendar.current.component(.weekday, from: first) // 1=Sun...7=Sat
        let mondayFirstOffset = (weekday + 5) % 7 // days since Monday
        guard let start = Calendar.current.date(byAdding: .day, value: -mondayFirstOffset, to: first) else { return [] }
        let today = todayISODate()
        var out: [DayModel] = []
        for i in 0..<42 {
            guard let d = Calendar.current.date(byAdding: .day, value: i, to: start) else { continue }
            let iso = formatISODate(d)
            let inMonth = Calendar.current.component(.month, from: d) - 1 == cal.month
            let items = list.filter { $0.date == iso }
            out.append(DayModel(id: iso, dayNum: Calendar.current.component(.day, from: d), inMonth: inMonth, isToday: iso == today, items: items))
        }
        return out
    }

    private func dayCell(_ day: DayModel) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            if day.isToday {
                Text("\(day.dayNum)")
                    .font(.system(size: 12, weight: .bold)).foregroundStyle(.white)
                    .frame(width: 20, height: 20).background(Theme.accent).clipShape(Circle())
            } else {
                Text("\(day.dayNum)").font(.system(size: 12)).foregroundStyle(Theme.muted)
            }
            ForEach(day.items) { c in
                let b = Brand.byID(c.brand)
                Text("\(c.statusEnum.emoji) \(c.name.isEmpty ? "Untitled" : c.name)")
                    .font(.system(size: 11.5))
                    .lineLimit(1)
                    .strikethrough(c.statusEnum == .published)
                    .padding(.horizontal, 6).padding(.vertical, 2)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Theme.panel2)
                    .overlay(Rectangle().fill(b?.color ?? Theme.accent).frame(width: 3), alignment: .leading)
                    .clipShape(RoundedRectangle(cornerRadius: 5))
                    .onTapGesture { onOpenExisting(c.id) }
            }
            Spacer(minLength: 0)
        }
        .padding(6)
        .frame(maxWidth: .infinity, minHeight: 96, alignment: .topLeading)
        .opacity(day.inMonth ? 1 : 0.4)
        .background(dragOverDay == day.id ? Theme.accentSoft : .clear)
        .overlay(Rectangle().stroke(Theme.border, lineWidth: 0.5))
        .contentShape(Rectangle())
        .onTapGesture { onNewAt(day.id) }
        .dropDestination(for: String.self) { ids, _ in
            guard let id = ids.first else { return false }
            store.setContentDate(id, date: day.id)
            return true
        } isTargeted: { targeted in
            dragOverDay = targeted ? day.id : (dragOverDay == day.id ? nil : dragOverDay)
        }
    }

    private func shift(_ delta: Int) {
        var comps = DateComponents(); comps.year = cal.year; comps.month = cal.month + 1 + delta; comps.day = 1
        guard let d = Calendar.current.date(from: comps) else { return }
        let c = Calendar.current.dateComponents([.year, .month], from: d)
        cal = CalendarMonth(year: c.year ?? cal.year, month: (c.month ?? 1) - 1)
    }

    private func goToday() {
        let c = Calendar.current.dateComponents([.year, .month], from: Date())
        cal = CalendarMonth(year: c.year ?? 2026, month: (c.month ?? 1) - 1)
    }
}
