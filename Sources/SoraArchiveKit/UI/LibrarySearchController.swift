import Combine
import Foundation

@MainActor
public final class LibrarySearchController: ObservableObject {
    @Published public var query: String = ""
    @Published public var filters: ArchiveIndexFilters = .none
    @Published public private(set) var results: [ArchiveEntityRecord] = []

    private let store: ArchiveIndexStore
    private var cancellables: Set<AnyCancellable> = []
    private let queue = DispatchQueue(label: "LibrarySearchController.search")

    public init(store: ArchiveIndexStore, debounceMilliseconds: Int = 200) {
        self.store = store

        Publishers.CombineLatest($query.removeDuplicates(), $filters.removeDuplicates())
            .debounce(for: .milliseconds(debounceMilliseconds), scheduler: queue)
            .sink { [weak self] query, filters in
                guard let self else { return }
                let request = ArchiveSearchRequest(query: query, filters: filters)
                do {
                    let rows = try store.search(request)
                    Task { @MainActor in
                        self.results = rows
                    }
                } catch {
                    Task { @MainActor in
                        self.results = []
                    }
                }
            }
            .store(in: &cancellables)
    }
}
