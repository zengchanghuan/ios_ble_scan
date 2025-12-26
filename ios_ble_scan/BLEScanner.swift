//
//  BLEScanner.swift
//  BLEScanDemo
//
//  蓝牙扫描核心功能封装
//  提供简洁的 API 用于扫描、连接、断开 BLE 设备
//

import Foundation
import CoreBluetooth

/// 蓝牙扫描器 - 封装 CoreBluetooth 扫描功能
class BLEScanner: NSObject {
    
    // MARK: - Singleton
    static let shared = BLEScanner()
    
    // MARK: - Properties
    
    private var centralManager: CBCentralManager!
    
    /// 已发现的设备列表（按 RSSI 降序排序）
    private(set) var discoveredDevices: [BLEDeviceInfo] = []
    
    /// 当前连接的设备
    private(set) var connectedPeripheral: CBPeripheral?
    
    /// 是否正在扫描
    private(set) var isScanning: Bool = false
    
    /// 扫描选项
    var scanOptions: [String: Any] = [
        CBCentralManagerScanOptionAllowDuplicatesKey: false  // 不允许重复，每个设备只回调一次
    ]
    
    // MARK: - Delegate
    
    /// 扫描结果回调
    weak var delegate: BLEScannerDelegate?
    
    // MARK: - Initialization
    
    override init() {
        super.init()
        centralManager = CBCentralManager(delegate: nil, queue: nil)
        centralManager.delegate = self
    }
    
    // MARK: - Public Methods
    
    /// 开始扫描
    /// - Parameter serviceUUIDs: 要扫描的服务 UUID 列表，nil 表示扫描所有设备
    func startScanning(serviceUUIDs: [CBUUID]? = nil) {
        guard centralManager.state == .poweredOn else {
            print("⚠️ 蓝牙未开启，无法开始扫描")
            delegate?.scanner(self, didFailWithError: BLEScannerError.bluetoothNotPoweredOn)
            return
        }
        
        guard !isScanning else {
            print("⚠️ 已在扫描中")
            return
        }
        
        isScanning = true
        discoveredDevices.removeAll()
        centralManager.scanForPeripherals(withServices: serviceUUIDs, options: scanOptions)
        print("🔍 开始扫描 BLE 设备...")
        delegate?.scannerDidStartScanning(self)
    }
    
    /// 停止扫描
    func stopScanning() {
        guard isScanning else { return }
        
        isScanning = false
        centralManager.stopScan()
        print("⏹️ 停止扫描")
        delegate?.scannerDidStopScanning(self)
    }
    
    /// 连接设备
    /// - Parameter deviceInfo: 要连接的设备信息
    func connect(to deviceInfo: BLEDeviceInfo) {
        guard centralManager.state == .poweredOn else {
            delegate?.scanner(self, didFailWithError: BLEScannerError.bluetoothNotPoweredOn)
            return
        }
        
        stopScanning()
        connectedPeripheral = deviceInfo.peripheral
        deviceInfo.peripheral.delegate = self
        centralManager.connect(deviceInfo.peripheral, options: nil)
        print("🔗 正在连接设备: \(deviceInfo.name ?? "Unknown")")
        delegate?.scanner(self, didStartConnecting: deviceInfo)
    }
    
    /// 断开连接
    func disconnect() {
        guard let peripheral = connectedPeripheral else { return }
        
        centralManager.cancelPeripheralConnection(peripheral)
        connectedPeripheral = nil
        print("🔌 断开连接")
        delegate?.scannerDidDisconnect(self)
    }
    
    /// 清空已发现的设备列表
    func clearDiscoveredDevices() {
        discoveredDevices.removeAll()
        delegate?.scanner(self, didUpdateDevices: discoveredDevices)
    }
    
    /// 获取系统已连接的设备
    /// - Parameter serviceUUIDs: 服务 UUID 列表
    func retrieveConnectedPeripherals(withServices serviceUUIDs: [CBUUID]) -> [CBPeripheral] {
        return centralManager.retrieveConnectedPeripherals(withServices: serviceUUIDs)
    }
}

// MARK: - CBCentralManagerDelegate

extension BLEScanner: CBCentralManagerDelegate {
    
    func centralManagerDidUpdateState(_ central: CBCentralManager) {
        print("📱 蓝牙状态更新: \(central.state.description)")
        
        switch central.state {
        case .poweredOn:
            delegate?.scanner(self, bluetoothStateDidChange: .poweredOn)
            
        case .poweredOff:
            stopScanning()
            disconnect()
            delegate?.scanner(self, bluetoothStateDidChange: .poweredOff)
            
        case .unauthorized:
            delegate?.scanner(self, bluetoothStateDidChange: .unauthorized)
            
        case .unsupported:
            delegate?.scanner(self, bluetoothStateDidChange: .unsupported)
            
        case .resetting:
            delegate?.scanner(self, bluetoothStateDidChange: .resetting)
            
        case .unknown:
            delegate?.scanner(self, bluetoothStateDidChange: .unknown)
            
        @unknown default:
            break
        }
    }
    
    func centralManager(_ central: CBCentralManager,
                       didDiscover peripheral: CBPeripheral,
                       advertisementData: [String : Any],
                       rssi RSSI: NSNumber) {
        
        // 尝试从广播数据中解析 MAC 地址
        let macAddress = BLEMACAddressHelper.extractMACAddress(from: advertisementData)
        
        // 创建或更新设备信息
        if let existingIndex = discoveredDevices.firstIndex(where: { $0.peripheral.identifier == peripheral.identifier }) {
            // 更新已存在设备的 RSSI
            discoveredDevices[existingIndex].updateRSSI(RSSI.intValue)
            // 如果之前没有 MAC 地址，现在解析到了，则更新
            if discoveredDevices[existingIndex].macAddress == nil, let mac = macAddress {
                discoveredDevices[existingIndex].macAddress = mac
            }
        } else {
            // 添加新设备
            let deviceInfo = BLEDeviceInfo(peripheral: peripheral, rssi: RSSI.intValue, macAddress: macAddress)
            discoveredDevices.append(deviceInfo)
            
            let identifier = deviceInfo.macAddress ?? deviceInfo.shortUUID
            print("✅ 发现设备: \(deviceInfo.name ?? "Unknown"), RSSI: \(RSSI.intValue) dBm, ID: \(identifier)")
            
            // 调试：打印广播数据（可选）
            #if DEBUG
            BLEMACAddressHelper.printAdvertisementData(advertisementData)
            #endif
        }
        
        // 按 RSSI 降序排序（信号强的排在前面）
        discoveredDevices.sort()
        
        // 通知代理
        if let lastDevice = discoveredDevices.last {
            delegate?.scanner(self, didDiscover: lastDevice)
        }
        delegate?.scanner(self, didUpdateDevices: discoveredDevices)
    }
    
    func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
        print("✅ 连接成功: \(peripheral.name ?? "Unknown")")
        delegate?.scanner(self, didConnect: BLEDeviceInfo(peripheral: peripheral, rssi: 0))
    }
    
    func centralManager(_ central: CBCentralManager, didFailToConnect peripheral: CBPeripheral, error: Error?) {
        print("❌ 连接失败: \(peripheral.name ?? "Unknown"), error: \(error?.localizedDescription ?? "unknown")")
        connectedPeripheral = nil
        delegate?.scanner(self, didFailToConnect: BLEDeviceInfo(peripheral: peripheral, rssi: 0), error: error)
    }
    
    func centralManager(_ central: CBCentralManager, didDisconnectPeripheral peripheral: CBPeripheral, error: Error?) {
        print("🔌 设备已断开: \(peripheral.name ?? "Unknown")")
        if peripheral == connectedPeripheral {
            connectedPeripheral = nil
        }
        delegate?.scanner(self, didDisconnectPeripheral: BLEDeviceInfo(peripheral: peripheral, rssi: 0), error: error)
    }
}

// MARK: - CBPeripheralDelegate

extension BLEScanner: CBPeripheralDelegate {
    
    func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: Error?) {
        if let error = error {
            print("❌ 发现服务失败: \(error.localizedDescription)")
            return
        }
        
        guard let services = peripheral.services else { return }
        print("✅ 发现 \(services.count) 个服务")
        for service in services {
            print("  - Service UUID: \(service.uuid)")
        }
        delegate?.scanner(self, didDiscoverServices: services, for: peripheral)
    }
    
    func peripheral(_ peripheral: CBPeripheral, didDiscoverCharacteristicsFor service: CBService, error: Error?) {
        if let error = error {
            print("❌ 发现特征失败: \(error.localizedDescription)")
            return
        }
        
        guard let characteristics = service.characteristics else { return }
        print("✅ 服务 \(service.uuid) 发现 \(characteristics.count) 个特征")
        for characteristic in characteristics {
            print("  - Characteristic UUID: \(characteristic.uuid), Properties: \(characteristic.properties)")
        }
        delegate?.scanner(self, didDiscoverCharacteristics: characteristics, for: service, peripheral: peripheral)
    }
}

// MARK: - BLEScannerDelegate

/// 蓝牙扫描器代理协议
protocol BLEScannerDelegate: AnyObject {
    
    /// 开始扫描
    func scannerDidStartScanning(_ scanner: BLEScanner)
    
    /// 停止扫描
    func scannerDidStopScanning(_ scanner: BLEScanner)
    
    /// 发现新设备
    func scanner(_ scanner: BLEScanner, didDiscover device: BLEDeviceInfo)
    
    /// 设备列表更新
    func scanner(_ scanner: BLEScanner, didUpdateDevices devices: [BLEDeviceInfo])
    
    /// 开始连接
    func scanner(_ scanner: BLEScanner, didStartConnecting device: BLEDeviceInfo)
    
    /// 连接成功
    func scanner(_ scanner: BLEScanner, didConnect device: BLEDeviceInfo)
    
    /// 连接失败
    func scanner(_ scanner: BLEScanner, didFailToConnect device: BLEDeviceInfo, error: Error?)
    
    /// 断开连接
    func scannerDidDisconnect(_ scanner: BLEScanner)
    
    /// 设备断开
    func scanner(_ scanner: BLEScanner, didDisconnectPeripheral device: BLEDeviceInfo, error: Error?)
    
    /// 蓝牙状态变化
    func scanner(_ scanner: BLEScanner, bluetoothStateDidChange state: CBManagerState)
    
    /// 发现服务
    func scanner(_ scanner: BLEScanner, didDiscoverServices services: [CBService], for peripheral: CBPeripheral)
    
    /// 发现特征
    func scanner(_ scanner: BLEScanner, didDiscoverCharacteristics characteristics: [CBCharacteristic], for service: CBService, peripheral: CBPeripheral)
    
    /// 发生错误
    func scanner(_ scanner: BLEScanner, didFailWithError error: Error)
}

// MARK: - 可选方法扩展

extension BLEScannerDelegate {
    func scannerDidStartScanning(_ scanner: BLEScanner) {}
    func scannerDidStopScanning(_ scanner: BLEScanner) {}
    func scanner(_ scanner: BLEScanner, didDiscover device: BLEDeviceInfo) {}
    func scanner(_ scanner: BLEScanner, didUpdateDevices devices: [BLEDeviceInfo]) {}
    func scanner(_ scanner: BLEScanner, didStartConnecting device: BLEDeviceInfo) {}
    func scanner(_ scanner: BLEScanner, didConnect device: BLEDeviceInfo) {}
    func scanner(_ scanner: BLEScanner, didFailToConnect device: BLEDeviceInfo, error: Error?) {}
    func scannerDidDisconnect(_ scanner: BLEScanner) {}
    func scanner(_ scanner: BLEScanner, didDisconnectPeripheral device: BLEDeviceInfo, error: Error?) {}
    func scanner(_ scanner: BLEScanner, bluetoothStateDidChange state: CBManagerState) {}
    func scanner(_ scanner: BLEScanner, didDiscoverServices services: [CBService], for peripheral: CBPeripheral) {}
    func scanner(_ scanner: BLEScanner, didDiscoverCharacteristics characteristics: [CBCharacteristic], for service: CBService, peripheral: CBPeripheral) {}
    func scanner(_ scanner: BLEScanner, didFailWithError error: Error) {}
}

// MARK: - BLEScannerError

enum BLEScannerError: LocalizedError {
    case bluetoothNotPoweredOn
    case scanningInProgress
    case deviceNotFound
    
    var errorDescription: String? {
        switch self {
        case .bluetoothNotPoweredOn:
            return "蓝牙未开启"
        case .scanningInProgress:
            return "正在扫描中"
        case .deviceNotFound:
            return "设备未找到"
        }
    }
}

// MARK: - CBManagerState Extension

extension CBManagerState {
    var description: String {
        switch self {
        case .unknown: return "未知"
        case .resetting: return "重置中"
        case .unsupported: return "不支持"
        case .unauthorized: return "未授权"
        case .poweredOff: return "已关闭"
        case .poweredOn: return "已开启"
        @unknown default: return "未知状态"
        }
    }
}
