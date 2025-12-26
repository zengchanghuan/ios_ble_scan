//
//  BLEMACAddressHelper.swift
//  BLEScanDemo
//
//  尝试从广播数据中解析 MAC 地址的辅助工具
//  注意：这需要蓝牙设备在广播数据中主动发送 MAC 地址
//

import Foundation
import CoreBluetooth

/// BLE MAC 地址解析辅助类
class BLEMACAddressHelper {
    
    /// 从广播数据中尝试解析 MAC 地址
    /// - Parameter advertisementData: CoreBluetooth 返回的广播数据字典
    /// - Returns: MAC 地址字符串（格式：XX:XX:XX:XX:XX:XX），如果解析失败返回 nil
    static func extractMACAddress(from advertisementData: [String: Any]) -> String? {
        
        // 方法 1: 从制造商数据（Manufacturer Data）中解析
        if let manufacturerData = advertisementData[CBAdvertisementDataManufacturerDataKey] as? Data {
            return parseMACFromManufacturerData(manufacturerData)
        }
        
        // 方法 2: 从服务数据中解析（如果设备在服务数据中包含 MAC）
        if let serviceData = advertisementData[CBAdvertisementDataServiceDataKey] as? [CBUUID: Data] {
            for (_, data) in serviceData {
                if let mac = parseMACFromData(data) {
                    return mac
                }
            }
        }
        
        // 方法 3: 从本地名称或其他自定义字段解析（取决于设备实现）
        // 某些设备可能在设备名称中包含 MAC 地址的一部分
        
        return nil
    }
    
    /// 从制造商数据中解析 MAC 地址
    /// - Parameter data: 制造商数据（通常是 Company ID + 自定义数据）
    /// - Returns: MAC 地址字符串，如果解析失败返回 nil
    private static func parseMACFromManufacturerData(_ data: Data) -> String? {
        // 制造商数据格式通常是：
        // [Company ID (2 bytes)] [Custom Data...]
        // 某些设备会在自定义数据中包含 MAC 地址
        
        guard data.count >= 8 else { return nil }  // 至少需要 2 bytes Company ID + 6 bytes MAC
        
        // 跳过前 2 个字节（Company ID）
        let macData = data.subdata(in: 2..<min(8, data.count))
        return parseMACFromData(macData)
    }
    
    /// 从数据中解析 MAC 地址（6 字节）
    /// - Parameter data: 包含 MAC 地址的数据（至少 6 字节）
    /// - Returns: MAC 地址字符串（格式：XX:XX:XX:XX:XX:XX）
    private static func parseMACFromData(_ data: Data) -> String? {
        guard data.count >= 6 else { return nil }
        
        // 提取前 6 个字节作为 MAC 地址
        let macBytes = data.prefix(6)
        
        // 格式化为 XX:XX:XX:XX:XX:XX
        let macString = macBytes.map { String(format: "%02X", $0) }.joined(separator: ":")
        
        // 验证是否为有效的 MAC 地址格式（简单检查）
        if macString.count == 17 && macString.filter({ $0 == ":" }).count == 5 {
            return macString
        }
        
        return nil
    }
    
    /// 从特定制造商 ID 的数据中解析 MAC
    /// - Parameters:
    ///   - data: 制造商数据
    ///   - companyID: 制造商 ID（如 0xE5C0）
    /// - Returns: MAC 地址字符串
    static func parseMACFromSpecificManufacturer(_ data: Data, companyID: UInt16) -> String? {
        guard data.count >= 2 else { return nil }
        
        // 读取前 2 个字节作为 Company ID
        let dataCompanyID = UInt16(data[0]) | (UInt16(data[1]) << 8)
        
        guard dataCompanyID == companyID else { return nil }
        
        // 跳过 Company ID，解析后续数据
        if data.count >= 8 {
            let macData = data.subdata(in: 2..<8)
            return parseMACFromData(macData)
        }
        
        return nil
    }
    
    /// 打印完整的广播数据（用于调试）
    /// - Parameter advertisementData: 广播数据字典
    static func printAdvertisementData(_ advertisementData: [String: Any]) {
        print("📡 广播数据:")
        
        if let localName = advertisementData[CBAdvertisementDataLocalNameKey] as? String {
            print("  - 本地名称: \(localName)")
        }
        
        if let txPower = advertisementData[CBAdvertisementDataTxPowerLevelKey] as? NSNumber {
            print("  - 发射功率: \(txPower) dBm")
        }
        
        if let serviceUUIDs = advertisementData[CBAdvertisementDataServiceUUIDsKey] as? [CBUUID] {
            print("  - 服务 UUIDs: \(serviceUUIDs.map { $0.uuidString })")
        }
        
        if let manufacturerData = advertisementData[CBAdvertisementDataManufacturerDataKey] as? Data {
            print("  - 制造商数据: \(manufacturerData.map { String(format: "%02X", $0) }.joined(separator: " "))")
            
            // 尝试解析 MAC
            if let mac = parseMACFromManufacturerData(manufacturerData) {
                print("  - ✅ 解析到 MAC 地址: \(mac)")
            } else {
                print("  - ❌ 未找到 MAC 地址")
            }
        }
        
        if let serviceData = advertisementData[CBAdvertisementDataServiceDataKey] as? [CBUUID: Data] {
            print("  - 服务数据:")
            for (uuid, data) in serviceData {
                print("    - \(uuid.uuidString): \(data.map { String(format: "%02X", $0) }.joined(separator: " "))")
            }
        }
        
        if let overflowServiceUUIDs = advertisementData[CBAdvertisementDataOverflowServiceUUIDsKey] as? [CBUUID] {
            print("  - 溢出服务 UUIDs: \(overflowServiceUUIDs.map { $0.uuidString })")
        }
        
        if let isConnectable = advertisementData[CBAdvertisementDataIsConnectable] as? Bool {
            print("  - 可连接: \(isConnectable)")
        }
    }
}
