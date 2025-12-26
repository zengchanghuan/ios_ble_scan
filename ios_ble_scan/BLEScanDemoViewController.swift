//
//  BLEScanDemoViewController.swift
//  BLEScanDemo
//
//  蓝牙扫描 Demo UI
//  展示如何使用 BLEScanner 进行设备扫描和连接
//

import UIKit
import CoreBluetooth

class BLEScanDemoViewController: UIViewController {
    
    // MARK: - UI Components
    
    private let tableView: UITableView = {
        let tv = UITableView(frame: .zero, style: .plain)
        tv.translatesAutoresizingMaskIntoConstraints = false
        tv.register(BLEDeviceCell.self, forCellReuseIdentifier: "BLEDeviceCell")
        return tv
    }()
    
    private let scanButton: UIButton = {
        let btn = UIButton(type: .system)
        btn.translatesAutoresizingMaskIntoConstraints = false
        btn.setTitle("开始扫描", for: .normal)
        btn.setTitle("停止扫描", for: .selected)
        btn.backgroundColor = .systemBlue
        btn.setTitleColor(.white, for: .normal)
        btn.layer.cornerRadius = 8
        btn.titleLabel?.font = .systemFont(ofSize: 16, weight: .semibold)
        return btn
    }()
    
    private let statusLabel: UILabel = {
        let label = UILabel()
        label.translatesAutoresizingMaskIntoConstraints = false
        label.text = "准备就绪"
        label.textAlignment = .center
        label.font = .systemFont(ofSize: 14)
        label.textColor = .secondaryLabel
        return label
    }()
    
    private let clearButton: UIButton = {
        let btn = UIButton(type: .system)
        btn.translatesAutoresizingMaskIntoConstraints = false
        btn.setTitle("清空列表", for: .normal)
        btn.setTitleColor(.systemRed, for: .normal)
        btn.titleLabel?.font = .systemFont(ofSize: 14)
        return btn
    }()
    
    // MARK: - Properties
    
    private let scanner = BLEScanner.shared
    private var devices: [BLEDeviceInfo] = []
    
    // MARK: - Lifecycle
    
    override func viewDidLoad() {
        super.viewDidLoad()
        setupUI()
        setupScanner()
    }
    
    deinit {
        scanner.stopScanning()
        scanner.delegate = nil
    }
    
    // MARK: - Setup
    
    private func setupUI() {
        title = "BLE 扫描 Demo"
        view.backgroundColor = .systemBackground
        
        // 添加子视图
        view.addSubview(tableView)
        view.addSubview(scanButton)
        view.addSubview(statusLabel)
        view.addSubview(clearButton)
        
        // 设置约束
        NSLayoutConstraint.activate([
            // 状态标签
            statusLabel.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 16),
            statusLabel.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
            statusLabel.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),
            
            // 清空按钮
            clearButton.centerYAnchor.constraint(equalTo: statusLabel.centerYAnchor),
            clearButton.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),
            
            // 扫描按钮
            scanButton.topAnchor.constraint(equalTo: statusLabel.bottomAnchor, constant: 16),
            scanButton.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
            scanButton.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),
            scanButton.heightAnchor.constraint(equalToConstant: 50),
            
            // 表格视图
            tableView.topAnchor.constraint(equalTo: scanButton.bottomAnchor, constant: 16),
            tableView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tableView.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])
        
        // 设置代理
        tableView.dataSource = self
        tableView.delegate = self
        
        // 添加按钮事件
        scanButton.addTarget(self, action: #selector(scanButtonTapped), for: .touchUpInside)
        clearButton.addTarget(self, action: #selector(clearButtonTapped), for: .touchUpInside)
    }
    
    private func setupScanner() {
        scanner.delegate = self
    }
    
    // MARK: - Actions
    
    @objc private func scanButtonTapped() {
        if scanner.isScanning {
            scanner.stopScanning()
        } else {
            scanner.startScanning()
        }
    }
    
    @objc private func clearButtonTapped() {
        scanner.clearDiscoveredDevices()
    }
    
    // MARK: - Helper Methods
    
    private func updateStatus(_ text: String) {
        DispatchQueue.main.async {
            self.statusLabel.text = text
        }
    }
}

// MARK: - UITableViewDataSource

extension BLEScanDemoViewController: UITableViewDataSource {
    
    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        return devices.count
    }
    
    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "BLEDeviceCell", for: indexPath) as! BLEDeviceCell
        cell.configure(with: devices[indexPath.row])
        return cell
    }
}

// MARK: - UITableViewDelegate

extension BLEScanDemoViewController: UITableViewDelegate {
    
    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        
        let device = devices[indexPath.row]
        
        if device.isConnected {
            // 断开连接
            scanner.disconnect()
        } else {
            // 连接设备
            scanner.connect(to: device)
        }
    }
    
    func tableView(_ tableView: UITableView, heightForRowAt indexPath: IndexPath) -> CGFloat {
        return 80
    }
}

// MARK: - BLEScannerDelegate

extension BLEScanDemoViewController: BLEScannerDelegate {
    
    func scannerDidStartScanning(_ scanner: BLEScanner) {
        updateStatus("正在扫描...")
        scanButton.isSelected = true
    }
    
    func scannerDidStopScanning(_ scanner: BLEScanner) {
        updateStatus("扫描已停止")
        scanButton.isSelected = false
    }
    
    func scanner(_ scanner: BLEScanner, didUpdateDevices devices: [BLEDeviceInfo]) {
        self.devices = devices
        DispatchQueue.main.async {
            self.tableView.reloadData()
            self.updateStatus("已发现 \(devices.count) 个设备")
        }
    }
    
    func scanner(_ scanner: BLEScanner, didStartConnecting device: BLEDeviceInfo) {
        updateStatus("正在连接: \(device.name ?? "Unknown")...")
    }
    
    func scanner(_ scanner: BLEScanner, didConnect device: BLEDeviceInfo) {
        updateStatus("已连接: \(device.name ?? "Unknown")")
        DispatchQueue.main.async {
            self.tableView.reloadData()
        }
    }
    
    func scanner(_ scanner: BLEScanner, didFailToConnect device: BLEDeviceInfo, error: Error?) {
        updateStatus("连接失败: \(error?.localizedDescription ?? "unknown")")
    }
    
    func scannerDidDisconnect(_ scanner: BLEScanner) {
        updateStatus("已断开连接")
        DispatchQueue.main.async {
            self.tableView.reloadData()
        }
    }
    
    func scanner(_ scanner: BLEScanner, bluetoothStateDidChange state: CBManagerState) {
        switch state {
        case .poweredOn:
            updateStatus("蓝牙已开启")
        case .poweredOff:
            updateStatus("蓝牙已关闭")
        case .unauthorized:
            updateStatus("蓝牙未授权")
        case .unsupported:
            updateStatus("设备不支持蓝牙")
        default:
            break
        }
    }
    
    func scanner(_ scanner: BLEScanner, didFailWithError error: Error) {
        updateStatus("错误: \(error.localizedDescription)")
    }
}

// MARK: - BLEDeviceCell

class BLEDeviceCell: UITableViewCell {
    
    private let nameLabel: UILabel = {
        let label = UILabel()
        label.font = .systemFont(ofSize: 16, weight: .semibold)
        return label
    }()
    
    private let uuidLabel: UILabel = {
        let label = UILabel()
        label.font = .systemFont(ofSize: 12)
        label.textColor = .secondaryLabel
        return label
    }()
    
    private let rssiLabel: UILabel = {
        let label = UILabel()
        label.font = .systemFont(ofSize: 14)
        return label
    }()
    
    private let signalImageView: UIImageView = {
        let iv = UIImageView()
        iv.contentMode = .scaleAspectFit
        return iv
    }()
    
    private let statusLabel: UILabel = {
        let label = UILabel()
        label.font = .systemFont(ofSize: 12)
        label.textAlignment = .right
        return label
    }()
    
    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        setupUI()
    }
    
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
    
    private func setupUI() {
        contentView.addSubview(nameLabel)
        contentView.addSubview(uuidLabel)
        contentView.addSubview(rssiLabel)
        contentView.addSubview(signalImageView)
        contentView.addSubview(statusLabel)
        
        nameLabel.translatesAutoresizingMaskIntoConstraints = false
        uuidLabel.translatesAutoresizingMaskIntoConstraints = false
        rssiLabel.translatesAutoresizingMaskIntoConstraints = false
        signalImageView.translatesAutoresizingMaskIntoConstraints = false
        statusLabel.translatesAutoresizingMaskIntoConstraints = false
        
        NSLayoutConstraint.activate([
            nameLabel.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 12),
            nameLabel.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 16),
            nameLabel.trailingAnchor.constraint(lessThanOrEqualTo: statusLabel.leadingAnchor, constant: -8),
            
            uuidLabel.topAnchor.constraint(equalTo: nameLabel.bottomAnchor, constant: 4),
            uuidLabel.leadingAnchor.constraint(equalTo: nameLabel.leadingAnchor),
            
            signalImageView.leadingAnchor.constraint(equalTo: uuidLabel.trailingAnchor, constant: 12),
            signalImageView.centerYAnchor.constraint(equalTo: uuidLabel.centerYAnchor),
            signalImageView.widthAnchor.constraint(equalToConstant: 16),
            signalImageView.heightAnchor.constraint(equalToConstant: 16),
            
            rssiLabel.leadingAnchor.constraint(equalTo: signalImageView.trailingAnchor, constant: 6),
            rssiLabel.centerYAnchor.constraint(equalTo: signalImageView.centerYAnchor),
            
            statusLabel.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),
            statusLabel.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -16)
        ])
    }
    
    func configure(with device: BLEDeviceInfo) {
        nameLabel.text = device.name ?? "未知设备"
        uuidLabel.text = "UUID: \(device.shortUUID)"
        rssiLabel.text = "\(device.rssi) dBm"
        
        // 信号质量
        let quality = device.signalQuality
        let config = UIImage.SymbolConfiguration(weight: quality.iconWeight)
        signalImageView.image = UIImage(systemName: quality.iconName, withConfiguration: config)
        signalImageView.tintColor = quality.color
        rssiLabel.textColor = quality.color
        
        // 连接状态
        if device.isConnected {
            statusLabel.text = "已连接"
            statusLabel.textColor = .systemGreen
        } else if device.isConnecting {
            statusLabel.text = "连接中..."
            statusLabel.textColor = .systemOrange
        } else {
            statusLabel.text = "未连接"
            statusLabel.textColor = .secondaryLabel
        }
    }
}
