import Foundation

/// Adopt this protocol in `LibraryView` to get index-backed instant filtering.
public protocol LibraryViewIndexing {
    var searchController: LibrarySearchController { get }

    /// Call when the text query changes.
    func updateSearchQuery(_ query: String)

    /// Call when the filter controls change.
    func updateSearchFilters(_ filters: ArchiveIndexFilters)
}

public extension LibraryViewIndexing {
    func updateSearchQuery(_ query: String) {
        searchController.query = query
    }

    func updateSearchFilters(_ filters: ArchiveIndexFilters) {
        searchController.filters = filters
    }
}
