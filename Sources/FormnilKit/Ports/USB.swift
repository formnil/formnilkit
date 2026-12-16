/// Direct USB 2 host observations only. No device identifiers or input reports.
public enum Socket: String, Sendable {
    case leftFront = "left-front"
    case leftRear = "left-rear"
    case right
}

struct USBRoute: Hashable, Sendable {
    let port: Int
    let ordinal: Int
    let location: UInt32
    let controller: String
}

extension Machine {
    /// Require agreement between the tested host route, direct child and firmware label.
    /// PortNumber and usb-c-port-number are different numbering systems.
    public func directUSB2Socket(osVersion: String, portNumber: Int, ordinal: Int,
                                 hostLocation: UInt32, deviceLocation: UInt32,
                                 controller: String, firmwareLocation: String) -> Socket? {
        guard hostLocation == deviceLocation else { return nil }
        let route = USBRoute(port: portNumber, ordinal: ordinal, location: hostLocation, controller: controller)
        guard let socket = HardwareCatalog.usbRoutes[self]?[osVersion]?[route],
              socket.rawValue == firmwareLocation else { return nil }
        return socket
    }
}
