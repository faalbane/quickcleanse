/// Finds the apps that a file or folder in Library belongs to, from its name.
struct OwnerIndex: Sendable {
    let apps: [AppRef]

    /// An ID can be the start of another one ("com.example.app" and "com.example.app.beta"). The longest wins.
    func owner(byIDOf item: String) -> AppRef? {
        apps.filter { BundleID.owns($0.bundleID, itemNamed: item) }.max { $0.bundleID.count < $1.bundleID.count }
    }

    /// Also understands folders named after an app, or after a company that makes several.
    func owners(ofItemNamed item: String) -> [AppRef] {
        let owners = ownersByIDOrName(of: item)
        return owners.isEmpty ? apps(madeBy: item) : owners
    }

    /// Whether only the name of a company connects this item with an app. Nobody can tell what is in such a folder.
    func isNamedAfterCompany(_ item: String) -> Bool {
        ownersByIDOrName(of: item).isEmpty && !apps(madeBy: item).isEmpty
    }

    private func ownersByIDOrName(of item: String) -> [AppRef] {
        if let owner = owner(byIDOf: item) { return [owner] }
        let name = item.lowercased()
        return apps.filter { $0.name.lowercased() == name }
    }

    private func apps(madeBy company: String) -> [AppRef] {
        let company = company.lowercased()
        return apps.filter { app in
            let parts = app.bundleID.lowercased().split(separator: ".")
            return parts.count >= 3 && parts[1] == company
        }
    }
}
