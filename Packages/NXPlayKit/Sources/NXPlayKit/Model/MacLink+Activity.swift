import Foundation

/// What the link to other Macs writes in NX Play's own log.
extension MacLink {
    /// Connected and lost only: a Mac that's away is looked for every few seconds.
    func logConnections(before: [String: Connection]) {
        for host in hosts {
            let was = before[host.id] == .connected, now = connections[host.id] == .connected
            // connecting again after a lost poll goes through .connecting
            guard was != now else { continue }
            library?.activity.record(.background, now ? "Mac Connected" : "Mac Disconnected", subject: host.name)
        }
    }

    /// A Mac that paired with this one, with the code shown here.
    func logClients(before: [PairedMac], now: [PairedMac]) {
        let known = Set(before.map(\.id))
        for client in now where !known.contains(client.id) {
            library?.activity.record(.remote, "Pair Mac", subject: client.name)
        }
    }
}
