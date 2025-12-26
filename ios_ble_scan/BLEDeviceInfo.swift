//
//  BLEDeviceInfo.swift
//  BLEScanDemo
//
//  蓝牙设备信息封装类
//  存储 peripheral、RSSI、UUID 等信息，支持信号强度排序
//

import Foundation
import CoreBluetooth

/// 蓝牙设备信息封装
class BLEDeviceInfo: Comparable, Hashable {
    
    // MARK: - Properties
    
    /// CBPeripheral 外设对象
    let peripheral: CBPeripheral
    
    /// RSSI 信号强度（单位：dBm）
    /// 范围：-30 dBm（极强）到 -100 dBm（极弱）
    var rssi: Int
    
    /// UUID 字符串（iOS 系统使用 UUID 代替 MAC 地址）
    let uuid: String
    
    /// MAC 地址（如果设备在广播数据中发送，否则为 nil）
    /// 注意：iOS 系统不提供真实 MAC，只能从广播数据中解析
    var macAddress: String?
    
    /// 设备名称（可能为空）
    var name: String? {
        return peripheral.name
    }
    
    /// 简化的 UUID（前8位，用于UI显示）
    var shortUUID: String {
        return String(uuid.prefix(8))
    }
    
    /// 设备标识符（优先显示 MAC，否则显示 UUID）
    var deviceIdentifier: String {
        return macAddress ?? shortUUID
    }
    
    /// 是否已连接
    var isConnected: Bool {
        return peripheral.state == .connected
    }
    
    /// 是否正在连接
    var isConnecting: Bool {
        return peripheral.state == .connecting
    }
    
    /// 信号质量等级
    var signalQuality: SignalQuality {
        return SignalQuality(rssi: rssi)
    }
    
    // MARK: - Initialization
    
    init(peripheral: CBPeripheral, rssi: Int, macAddress: String? = nil) {
        self.peripheral = peripheral
        self.rssi = rssi
        self.uuid = peripheral.identifier.uuidString
        self.macAddress = macAddress
    }
    
    // MARK: - Comparable Protocol
    
    /// 按 RSSI 信号强度降序排序（信号强的设备排在前面）
    static func < (lhs: BLEDeviceInfo, rhs: BLEDeviceInfo) -> Bool {
        return lhs.rssi > rhs.rssi  // 注意：RSSI 越大（越接近0）信号越强
    }
    
    static func == (lhs: BLEDeviceInfo, rhs: BLEDeviceInfo) -> Bool {
        return lhs.peripheral.identifier == rhs.peripheral.identifier
    }
    
    // MARK: - Hashable Protocol
    
    func hash(into hasher: inout Hasher) {
        hasher.combine(peripheral.identifier)
    }
    
    // MARK: - Helper Methods
    
    /// 更新 RSSI 值
    func updateRSSI(_ newRSSI: Int) {
        self.rssi = newRSSI
    }
}

// MARK: - SignalQuality Enum

/// 信号质量等级
enum SignalQuality {
    case excellent  // 极强：-30 ~ -50 dBm, < 1m
    case good       // 良好：-50 ~ -70 dBm, 1-5m
    case fair       // 一般：-70 ~ -85 dBm, 5-10m
    case weak       // 弱：  -85 ~ -100 dBm, > 10m
    case veryWeak   // 极弱：< -100 dBm, > 15m
    
    init(rssi: Int) {
        switch rssi {
        case -50...0:
            self = .excellent
        case -70 ..< -50:
            self = .good
        case -85 ..< -70:
            self = .fair
        case -100 ..< -85:
            self = .weak
        default:
            self = .veryWeak
        }
    }
    
    /// 信号强度描述文本
    var description: String {
        switch self {
        case .excellent: return "极强"
        case .good:      return "良好"
        case .fair:      return "一般"
        case .weak:      return "弱"
        case .veryWeak:  return "极弱"
        }
    }
    
    /// 信号图标名称（SF Symbols）
    var iconName: String {
        switch self {
        case .excellent: return "wifi"
        case .good:      return "wifi"
        case .fair:      return "wifi"
        case .weak:      return "wifi"
        case .veryWeak:  return "wifi.slash"
        }
    }
    
}

#if canImport(UIKit)
import UIKit

extension SignalQuality {
    /// 信号图标权重（需要 UIKit）
    var iconWeight: UIImage.SymbolWeight {
        switch self {
        case .excellent: return .bold
        case .good:      return .semibold
        case .fair:      return .medium
        case .weak:      return .regular
        case .veryWeak:  return .regular
        }
    }
    
    /// 信号颜色（需要 UIKit）
    var color: UIColor {
        switch self {
        case .excellent: return .systemGreen
        case .good:      return .systemGreen
        case .fair:      return .systemOrange
        case .weak:      return .systemRed
        case .veryWeak:  return .systemGray
        }
    }
}
#endif
