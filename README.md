# Arogya - Mobile-Based IoT Health & Environment Monitoring System

This repository contains the full source code for the **Arogya** project, structured as a monorepo with two independent peer sub-projects:

---

## 📁 Repository Structure

```text
Arogya/
├── arogya.code-workspace   # VS Code multi-root workspace configuration
├── .gitignore              # Unified repository gitignore
├── README.md               # Main project documentation
│
├── iot/                    # ESP32 Firmware (PlatformIO / C++)
│   ├── include/            # Sensor drivers and BLE headers
│   │   ├── BLEHandler.h    # Bluetooth Low Energy handler
│   │   ├── MQ135Sensor.h   # Air quality sensor driver
│   │   ├── MQ3Sensor.h     # Alcohol / gas sensor driver
│   │   └── TDSSensor.h     # Water quality / TDS sensor driver
│   ├── src/                # Firmware entry point
│   │   └── main.cpp
│   └── platformio.ini      # PlatformIO environment configuration
│
└── mobile_app/             # Mobile Application (Flutter / Dart)
    ├── lib/
    │   ├── models/         # Data models (sensor metrics)
    │   ├── providers/      # State management (BLE provider)
    │   ├── screens/        # UI screens (Dashboard, Scan)
    │   ├── services/       # BLE communication services
    │   ├── theme/          # UI theme & styling
    │   ├── widgets/        # Reusable UI widgets
    │   └── main.dart       # App entry point
    └── pubspec.yaml        # Flutter dependencies and assets
```

---

## ⚡ 1. IoT Firmware (`iot/`)

* **Target Device**: ESP32 Dev Module
* **Framework**: Arduino / PlatformIO
* **Sensors**:
  * **TDS Sensor**: Water quality measurement (Pin 34)
  * **MQ-3 Sensor**: Alcohol / gas detection (Pin 32)
  * **MQ-135 Sensor**: Air quality measurement (Pin 35)
* **Connectivity**: BLE Advertising under the name `Arogya`

### Build & Flash:
Open the `iot/` directory in VS Code with PlatformIO extension or run:
```bash
cd iot
pio run --target upload
```

---

## 📱 2. Mobile App (`mobile_app/`)

* **Framework**: Flutter (Dart)
* **Platforms**: Android & iOS
* **State Management**: Provider
* **Bluetooth**: `flutter_blue_plus`

### Run App:
```bash
cd mobile_app
flutter pub get
flutter run
```

---

## 🛠️ Development in VS Code
Open the `arogya.code-workspace` file in VS Code (`File` -> `Open Workspace from File...`) to work on both the mobile app and firmware simultaneously with full IDE and extension support.
