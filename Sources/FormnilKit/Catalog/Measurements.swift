extension HardwareCatalog {
    private static let mac17_2 = Machine(model: "Mac17,2", processor: "Apple M5")

    static let measurements: [Machine: SensorMap] = [
        mac17_2: SensorMap([
            (.formnilM5, [
                .cpu: ["Tp00", "Tp04", "Tp0C", "Tp0G", "Tp0O", "Tp0R", "Tp0X", "Tp0a"],
                .gpu: ["Tg04", "Tg0C", "Tg0G", "Tg0K", "Tg0O", "Tg0R", "Tg0U", "Tg0X",
                       "Tg0d", "Tg0g", "Tg0j", "Tg0m", "Tg0p", "Tg12", "Tg16", "Tg1A",
                       "Tg1I", "Tg1M", "Tg1Y", "Tg1c", "Tg1g", "Tg1o", "Tg1s"],
            ]),
            (.m5Efficiency, [.cpu: ["Te04", "Te08", "Te0C"]]),
            (.m5Battery, [.battery: ["TB1T", "TB2T"]]),
            (.m5Storage, [.storage: ["TH0x"]]),
            (.m5WiFi, [.wifi: ["TW0P"]]),
        ]),
    ]

    static let layouts: [Machine: Layout] = [mac17_2: .m5Pro14]

    static let usbRoutes: [Machine: [String: [USBRoute: Socket]]] = [
        mac17_2: [
            "27.2.1": [
                USBRoute(port: 1, ordinal: 1, location: 0x00100000, controller: "hpm0"): .leftFront,
                USBRoute(port: 2, ordinal: 2, location: 0x01100000, controller: "hpm1"): .leftRear,
                USBRoute(port: 4, ordinal: 3, location: 0x03100000, controller: "hpm3"): .right,
            ],
        ],
    ]
}
