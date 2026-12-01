import CoreBluetooth

/// A game's Switch 2 controllers setting (nxnative's DM_SW2): the game's host talks to Joy-Con 2 and the Pro Controller
/// 2 over Bluetooth LE itself, and macOS asks the app that started it, NX Play. NX Play's Info.plist gives macOS the
/// reason (nxnative's docs: a process that scans without one is ended), and NX Play asks before the game starts, as it
/// does for the microphone.
extension Library {
    /// The setting is on for this play (off is "0").
    static func wantsBluetooth(_ environment: [String: String]) -> Bool {
        guard let on = environment["DM_SW2"] else { return false }
        return !on.isEmpty && on != "0"
    }

    /// Asks once; afterwards macOS remembers the answer, and the log says what a refusal means.
    func askForBluetooth(_ job: Job) async {
        if await BluetoothAccess.request() { return }
        job.note(
            "Switch 2 controllers: NX Play may not use Bluetooth, so the game can't find them. Allow NX Play in "
                + "System Settings › Privacy & Security › Bluetooth, then play again.")
    }
}

/// CoreBluetooth has no call that only asks: the first central manager an app makes asks, and its state changes once
/// the player answers.
@MainActor final class BluetoothAccess: NSObject, CBCentralManagerDelegate {
    private var manager: CBCentralManager?
    private var answer: CheckedContinuation<Bool, Never>?

    static func request() async -> Bool {
        switch CBManager.authorization {
        case .allowedAlways: return true
        case .notDetermined: break
        default: return false
        }
        let access = BluetoothAccess()
        let allowed = await withCheckedContinuation { continuation in
            access.answer = continuation
            access.manager = CBCentralManager(
                delegate: access, queue: .main, options: [CBCentralManagerOptionShowPowerAlertKey: false])
        }
        return allowed
    }

    nonisolated func centralManagerDidUpdateState(_ central: CBCentralManager) {
        MainActor.assumeIsolated {
            // a first state can come while the question is still up
            guard CBManager.authorization != .notDetermined, let answer else { return }
            self.answer = nil
            manager = nil
            answer.resume(returning: CBManager.authorization == .allowedAlways)
        }
    }
}
