import Foundation

extension URL {
    /// Downloaded media can be fetched again. Apply the attribute on existing directories too.
    func excludeFromDeviceBackup() throws {
        var directory = self
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try directory.setResourceValues(values)
    }
}
