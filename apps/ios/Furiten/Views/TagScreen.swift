import SwiftUI

/// Every card with a tag, from every deck (apps/web/src/TagScreen.tsx): a deck's page but for the tag filter and New
/// card, with the same tool row (view, sort) and search; tapping a card edits it, and Review crams what's listed.
struct TagScreen: View {
    @Environment(Library.self) private var library
    @Environment(\.palette) private var palette
    @Environment(\.showSidebar) private var showSidebar
    let tag: String
    @State private var cards: [CardView]?
    @State private var draft = ""
    @State private var searchPresented = false
    @State private var collapsed = false
    @State private var headerShown = true
    @State private var search = ""
    @State private var editing: Editing?
    @State private var cramming: Cram?
    /// The card whose history is open, as a sheet.
    @State private var history: CardHistoryTarget?
    /// The card open beside the list in the column view, on iPad.
    @State private var selected: String?

    var body: some View {
        let sort = library.sort(tagKey(tag))
        VStack(spacing: 0) {
            // 44 for the title row, and the 10 below it before the tool row.
            header
                .opacity(headerShown ? 1 : 0)
                .frame(height: collapsed ? 0 : 54, alignment: .top)
            ToolRow(page: tagKey(tag))
                .padding(.horizontal, 16)
                .padding(.bottom, 10)
            content
        }
            .background(palette.page)
            .refreshable { await library.refresh() }
            .navigationTitle("#\(tag)")
            .navigationBarTitleDisplayMode(.inline)
            // The tag's own header, in the page, so search can slide it and the tool row up as one.
            .toolbar(.hidden, for: .navigationBar)
            .searchable(text: $draft, isPresented: $searchPresented, prompt: "Search cards")
            .searchToolbarBehavior(.minimize)
            .task(id: searchPresented) {
                // A new transaction: the search presentation's own has animations off.
                try? await Task.sleep(for: .milliseconds(1))
                if searchPresented {
                    withAnimation(.smooth(duration: 0.18)) { headerShown = false }
                    withAnimation(.smooth(duration: 0.3)) { collapsed = true }
                } else {
                    withAnimation(.smooth(duration: 0.3)) { collapsed = false }
                    try? await Task.sleep(for: .milliseconds(220))
                    guard !Task.isCancelled else { return }
                    withAnimation(.smooth(duration: 0.14)) { headerShown = true }
                }
            }
            .toolbar {
                DefaultToolbarItem(kind: .search, placement: .bottomBar)
                ToolbarSpacer(.flexible, placement: .bottomBar)
                ToolbarItem(placement: .bottomBar) {
                    CramButton(cards: cards ?? []) { cramming = Cram(title: "#\(tag)", deck: nil, cards: cards ?? []) }
                }
                ToolbarSpacer(.flexible, placement: .bottomBar)
            }
            .navigationDestination(for: CardView.self) { card in
                CardDetail(card: card) { editing = .edit(card) }
            }
            .sheet(item: $editing) { CardEditor(editing: $0) }
            .cramSheet($cramming)
            .cardHistorySheet($history)
            .task(id: draft) {
                try? await Task.sleep(for: .milliseconds(150))
                if !Task.isCancelled { search = draft }
            }
            .task(id: "\(search) \(sort.by.rawValue) \(sort.desc) \(sort.seed) \(library.refreshed?.timeIntervalSince1970 ?? 0)") {
                guard let core = library.core else { return }
                do {
                    let found = try await core.cards(
                        deck: nil, query: search.trimmingCharacters(in: .whitespaces), tag: tag, sort: sort)
                    if !Task.isCancelled { cards = found }
                } catch {
                    library.fail(error)
                }
            }
    }

    /// The tag's name and the sidebar's button; the page's own header, so it can collapse with the tool row.
    private var header: some View {
        HStack(spacing: 8) {
            if let showSidebar {
                Button(action: showSidebar) {
                    Image(systemName: "sidebar.leading")
                        .font(.system(size: 17, weight: .semibold))
                        .frame(width: 44, height: 44)
                        .contentShape(.circle)
                }
                .buttonStyle(.plain)
                .glassEffect(.regular.interactive(), in: .circle)
                .accessibilityLabel("Decks")
            } else {
                Color.clear.frame(width: 44, height: 44)
            }
            Spacer(minLength: 8)
            Text("#\(tag)").font(.headline).lineLimit(1).layoutPriority(1)
            Spacer(minLength: 8)
            Color.clear.frame(width: 44, height: 44)
        }
        .padding(.horizontal, 16)
        .frame(height: 44)
    }

    @ViewBuilder
    private var content: some View {
        if let cards {
            if cards.isEmpty {
                ScrollView { empty.padding(.top, 48) }
            } else {
                CardList(
                    cards: cards, layout: library.layout(tagKey(tag)), selected: $selected, editing: $editing,
                    history: $history)
            }
        } else {
            ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    @ViewBuilder
    private var empty: some View {
        if search.isEmpty {
            ContentUnavailableView("No cards tagged #\(tag)", systemImage: "number")
        } else {
            ContentUnavailableView {
                Label("No cards match “\(search)” in #\(tag)", systemImage: "magnifyingglass")
            } actions: {
                Button("Clear search") {
                    draft = ""
                    search = ""
                }
                .buttonStyle(.glass)
            }
        }
    }
}
