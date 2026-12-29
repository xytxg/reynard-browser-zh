import Foundation

enum DownloadFilter: Int, CaseIterable {
    case all, active, complete, issues

    var title: String {
        switch self {
        case .all: return NSLocalizedString("All", tableName: "BrowserLocalizable", comment: "")
        case .active: return NSLocalizedString("Active", tableName: "BrowserLocalizable", comment: "")
        case .complete: return NSLocalizedString("Finished", tableName: "BrowserLocalizable", comment: "")
        case .issues: return NSLocalizedString("Issues", tableName: "BrowserLocalizable", comment: "")
        }
    }

    func includes(_ item: DownloadItemSnapshot, matching term: String) -> Bool {
        let group: DownloadFilter
        switch item.state {
        case .downloading, .paused: group = .active
        case .completed: group = item.fileExists ? .complete : .issues
        case .failed, .cancelled: group = .issues
        }
        guard self == .all || self == group else { return false }
        return term.isEmpty || item.fileName.localizedCaseInsensitiveContains(term)
            || item.sourceURL.host?.localizedCaseInsensitiveContains(term) == true
    }
}
