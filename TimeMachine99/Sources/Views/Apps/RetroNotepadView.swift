import SwiftUI

struct RetroNotepadView: View {
    @EnvironmentObject var store: TimeMachineStore
    @State private var selectedNoteID: String?

    private var selectedIndex: Int? {
        guard let id = selectedNoteID ?? store.notes.first?.id else { return nil }
        return store.notes.firstIndex { $0.id == id }
    }

    var body: some View {
        VStack(spacing: 0) {
            // Toolbar
            HStack(spacing: 6) {
                Menu {
                    ForEach(store.notes) { note in
                        Button(note.title) {
                            selectedNoteID = note.id
                        }
                    }
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "doc.text")
                        Text(currentTitle)
                            .lineLimit(1)
                        Image(systemName: "chevron.down")
                            .font(.system(size: 9))
                    }
                }
                .buttonStyle(RetroButtonStyle(surface: store.currentOS.windowSurface))

                Spacer()

                Button("+ New") {
                    let note = RetroNote(title: "NOTE_\(store.notes.count + 1).TXT", body: "")
                    store.notes.insert(note, at: 0)
                    selectedNoteID = note.id
                }
                .buttonStyle(RetroButtonStyle(surface: store.currentOS.windowSurface))

                if store.notes.count > 1, let idx = selectedIndex {
                    Button("Delete") {
                        store.notes.remove(at: idx)
                        selectedNoteID = store.notes.first?.id
                    }
                    .buttonStyle(RetroButtonStyle(surface: store.currentOS.windowSurface))
                }
            }
            .padding(6)
            .background(store.currentOS == .iPhoneOS1 ? Color(red: 0.42, green: 0.25, blue: 0.14) : store.currentOS.windowSurface)

            if let idx = selectedIndex {
                VStack(spacing: 0) {
                    TextField("Filename", text: $store.notes[idx].title)
                        .font(.system(size: 13, weight: .bold, design: store.currentOS == .iPhoneOS1 ? .serif : .monospaced))
                        .foregroundColor(.black)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(noteBackground)
                        .overlay(Rectangle().frame(height: 1).foregroundColor(Color.red.opacity(store.currentOS == .iPhoneOS1 ? 0.35 : 0.15)), alignment: .bottom)

                    TextEditor(text: $store.notes[idx].body)
                        .font(.system(size: 14, design: store.currentOS == .iPhoneOS1 ? .rounded : .monospaced))
                        .foregroundColor(store.currentOS == .iPhoneOS1 ? Color(red: 0.25, green: 0.16, blue: 0.08) : .black)
                        .scrollContentBackground(.hidden)
                        .padding(8)
                        .background(noteBackground)
                }
            }
        }
        .onAppear {
            if selectedNoteID == nil {
                selectedNoteID = store.notes.first?.id
            }
        }
    }

    private var currentTitle: String {
        if let idx = selectedIndex {
            return store.notes[idx].title
        }
        return "Untitled"
    }

    private var noteBackground: Color {
        store.currentOS == .iPhoneOS1
            ? Color(red: 0.99, green: 0.96, blue: 0.78) // Classic 2007 yellow legal pad!
            : Color.white
    }
}
