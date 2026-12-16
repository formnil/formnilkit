/// Direct USB 2 host observations only. No device identifiers or input reports.
public enum Socket: String, Sendable {
    case leftFront = "left-front"
    case leftRear = "left-rear"
    case right
}

extension Machine {
    /// Require agreement between the tested host route, direct child and firmware label.
    /// PortNumber and usb-c-port-number are different numbering systems.
    public func directUSB2Socket(osVersion: String, portNumber: Int, ordinal: Int,
                                 hostLocation: UInt32, deviceLocation: UInt32,
                                 controller: String, firmwareLocation: String) -> Socket? {
        guard self == HardwareCatalog.baseM5, osVersion == "27.2.1",
              hostLocation == deviceLocation else { return nil }
        let position: Socket
        switch (portNumber, ordinal, hostLocation, controller) {
        case (1, 1, 0x00100000, "hpm0"): position = .leftFront
        case (2, 2, 0x01100000, "hpm1"): position = .leftRear
        case (4, 3, 0x03100000, "hpm3"): position = .right
        default: return nil
        }
        return position.rawValue == firmwareLocation ? position : nil
    }
}
