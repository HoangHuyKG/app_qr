// screens/qr_scanner_screen.dart
import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:image_picker/image_picker.dart';
import 'package:google_mlkit_barcode_scanning/google_mlkit_barcode_scanning.dart' as mlkit;
import '../services/api_service.dart';

class QRScannerScreen extends StatefulWidget {
  const QRScannerScreen({Key? key}) : super(key: key);

  @override
  State<QRScannerScreen> createState() => _QRScannerScreenState();
}

class _QRScannerScreenState extends State<QRScannerScreen> {
  final ApiService _apiService = ApiService();
  MobileScannerController cameraController = MobileScannerController();
  bool _isProcessing = false;
  
  // ✅ Thêm biến cho ML Kit
  final ImagePicker _imagePicker = ImagePicker();
  final mlkit.BarcodeScanner _barcodeScanner = mlkit.BarcodeScanner();

  @override
  void dispose() {
    cameraController.dispose();
    _barcodeScanner.close(); // ✅ Đóng scanner khi dispose
    super.dispose();
  }

  // ✅ Hàm mới: Chọn ảnh từ thư viện và quét QR
  Future<void> _pickImageAndScan() async {
    if (_isProcessing) return;

    try {
      // Chọn ảnh từ thư viện
      final XFile? image = await _imagePicker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 80,
      );

      if (image == null) {
        print('❌ Người dùng hủy chọn ảnh');
        return;
      }

      // ❌ XÓA DÒNG NÀY
      // setState(() => _isProcessing = true);

      // Hiển thị loading riêng cho việc đọc ảnh
      if (mounted) {
        showDialog(
          context: context,
          barrierDismissible: false,
          builder: (context) => const Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircularProgressIndicator(),
                SizedBox(height: 16),
                Text(
                  'Đang đọc mã QR từ ảnh...',
                  style: TextStyle(color: Colors.white),
                ),
              ],
            ),
          ),
        );
      }

      // Quét QR từ ảnh bằng ML Kit
      final mlkit.InputImage inputImage = mlkit.InputImage.fromFilePath(image.path);
      final List<mlkit.Barcode> barcodes = await _barcodeScanner.processImage(inputImage);

      // Đóng loading đọc ảnh
      if (mounted) Navigator.pop(context);

      if (barcodes.isEmpty) {
        _showError('❌ Không tìm thấy mã QR trong ảnh');
        // ❌ XÓA DÒNG NÀY
        // setState(() => _isProcessing = false);
        return;
      }

      // Lấy QR đầu tiên (nếu có nhiều)
      final String? qrCode = barcodes.first.rawValue;

      if (qrCode == null || qrCode.isEmpty) {
        _showError('❌ Không thể đọc mã QR');
        // ❌ XÓA DÒNG NÀY
        // setState(() => _isProcessing = false);
        return;
      }

      print('✅ QR Code từ ảnh: $qrCode');

      // ✅ Xử lý QR code (hàm này sẽ tự quản lý _isProcessing)
      await _processQRCode(qrCode);

    } catch (e) {
      // Đóng loading nếu còn mở
      if (mounted && Navigator.canPop(context)) {
        Navigator.pop(context);
      }
      
      print('❌ Lỗi khi quét QR từ ảnh: $e');
      _showError('Lỗi: ${e.toString()}');
      // ❌ XÓA DÒNG NÀY
      // setState(() => _isProcessing = false);
    }
  }

  Future<void> _processQRCode(String qrCode) async {
    if (_isProcessing) return;
    
    setState(() => _isProcessing = true);

    try {
      // Hiển thị loading
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => const Center(
          child: CircularProgressIndicator(),
        ),
      );

      final result = await _apiService.checkQRType(qrCode);
      
      // Đóng loading
      if (mounted) Navigator.pop(context);

      if (result['success']) {
        final type = result['type']; // 'trip' hoặc 'stop'
        
        print('🔍 QR Type: $type');
        print('🔍 Data: ${result['data']}');
        
        if (type == 'trip') {
          await _handleTripQR(result['data']);
        } else if (type == 'stop') {
          await _handleStopQR(result['data']);
        } else {
          _showError('Loại QR không xác định');
        }
      } else {
        _showError(result['message'] ?? 'Có lỗi xảy ra');
      }
    } catch (e) {
      if (mounted) Navigator.pop(context);
      _showError('Lỗi: ${e.toString()}');
    } finally {
      setState(() => _isProcessing = false);
    }
  }

  Future<void> _handleTripQR(Map<String, dynamic> tripData) async {
    print('🔍 handleTripQR - tripData: $tripData');
    
    // Xử lý quét QR chuyến đi (lần 1)
    final trip = tripData['trip'];
    final stops = tripData['stops'] as List;
    
    print('🔍 Trip info: $trip');
    print('🔍 Stops count: ${stops.length}');
    
    final tripId = trip['id'];
    final status = trip['status'];

    // Hiển thị popup thông tin chuyến đi
    final shouldStart = await _showTripInfoDialog(trip, stops, status);
    
    if (shouldStart != true) {
      print('❌ Người dùng hủy bắt đầu vận chuyển');
      return;
    }

    // Chỉ gọi API nếu trạng thái là "hang_dang_tren_xe"
    if (status == 'hang_dang_tren_xe') {
      print('🚚 Đang gọi API bắt đầu vận chuyển...');
      
      // Hiển thị loading
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => const Center(
          child: CircularProgressIndicator(),
        ),
      );
      
      try {
        final result = await _apiService.startDelivery(tripId);
        
        // Đóng loading
        if (mounted) Navigator.pop(context);
        
        if (result['success']) {
          _showSuccess('✅ Đã bắt đầu vận chuyển!');
          print('✅ API Success: ${result['message']}');
          
          // Đợi 1 giây cho user đọc message
          await Future.delayed(const Duration(seconds: 1));
          
          if (mounted) {
            Navigator.pop(context, true); // Quay về và refresh
          }
        } else {
          _showError(result['message'] ?? 'Không thể bắt đầu vận chuyển');
        }
      } catch (e) {
        // Đóng loading
        if (mounted) Navigator.pop(context);
        
        print('❌ Lỗi khi gọi API: $e');
        _showError('Lỗi: ${e.toString()}');
      }
    } else if (status == 'dang_van_chuyen') {
      _showInfo('ℹ️ Chuyến đi đang vận chuyển!');
      
      // Vẫn cho xem chi tiết
      await Future.delayed(const Duration(seconds: 1));
      if (mounted) {
        Navigator.pop(context, true);
      }
    } else if (status == 'giao_thanh_cong') {
      _showSuccess('✅ Chuyến đi đã hoàn thành!');
      
      await Future.delayed(const Duration(seconds: 1));
      if (mounted) {
        Navigator.pop(context, true);
      }
    } else {
      _showError('❌ Trạng thái chuyến đi không hợp lệ: $status');
    }
  }

  Future<void> _handleStopQR(Map<String, dynamic> stopData) async {
    print('🔍 handleStopQR - stopData: $stopData');
    
    // Xử lý quét QR điểm dừng (lần 2)
    final stopId = stopData['id'];
    final status = stopData['status'];

    if (status == 'dang_van_chuyen') {
      // Hiển thị dialog xác nhận giao hàng
      final result = await _showConfirmDialog(stopData);
      
      // result có thể là: true (giao thành công), false (hủy), null (trả hàng)
      if (result == null) {
        // ✅ Người dùng chọn "Trả hàng"
        await _handleReturnOrder(stopId, stopData);
        return;
      }
      
      if (result != true) {
        print('❌ Người dùng hủy giao hàng');
        return;
      }

      // ✅ Người dùng chọn "Giao thành công"
      print('📦 Đang gọi API hoàn thành giao hàng...');
      
      // Hiển thị loading
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => const Center(
          child: CircularProgressIndicator(),
        ),
      );
      
      try {
        final result = await _apiService.completeStop(stopId);
        
        // Đóng loading
        if (mounted) Navigator.pop(context);
        
        if (result['success']) {
          _showSuccess('✅ Đã hoàn thành giao hàng!');
          print('✅ API Success: ${result['message']}');
          
          // Kiểm tra xem tất cả stops đã hoàn thành chưa
          if (result['data']['all_stops_completed'] == true) {
            _showSuccess('🎉 Đã hoàn thành chuyến giao hàng!');
          }
          
          await Future.delayed(const Duration(seconds: 1));
          
          if (mounted) {
            Navigator.pop(context, true); // Quay về và refresh
          }
        } else {
          _showError(result['message'] ?? 'Không thể hoàn thành giao hàng');
        }
      } catch (e) {
        // Đóng loading
        if (mounted) Navigator.pop(context);
        
        print('❌ Lỗi khi gọi API: $e');
        _showError('Lỗi: ${e.toString()}');
      }
    } else if (status == 'giao_thanh_cong') {
      _showError('Đơn hàng đã được giao!');
    } else if (status == 'hang_dang_tren_xe') {
      _showError('⚠️ Chưa bắt đầu vận chuyển! Hãy quét QR chuyến đi trước.');
    } else if (status == 'giao_that_bai') {
      _showError('Đơn hàng đang được trả về');
    } else {
      _showError('❌ Trạng thái đơn hàng không hợp lệ: $status');
    }
  }

  Future<void> _handleReturnOrder(int stopId, Map<String, dynamic> stopData) async {
    // Hiển thị dialog nhập lý do trả hàng
    final lyDo = await _showReturnReasonDialog(stopData);
    
    if (lyDo == null) {
      print('❌ Người dùng hủy trả hàng');
      return;
    }
    
    print('📦 Đang gọi API trả hàng...');
    
    // Hiển thị loading
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => const Center(
        child: CircularProgressIndicator(),
      ),
    );
    
    try {
      final result = await _apiService.failStop(stopId, lyDo: lyDo);
      
      // Đóng loading
      if (mounted) Navigator.pop(context);
      
      if (result['success']) {
        _showError('📦 Đã đánh dấu trả hàng!');
        print('✅ API Success: ${result['message']}');
        
        await Future.delayed(const Duration(seconds: 1));
        
        if (mounted) {
          Navigator.pop(context, true); // Quay về và refresh
        }
      } else {
        _showError(result['message'] ?? 'Không thể trả hàng');
      }
    } catch (e) {
      // Đóng loading
      if (mounted) Navigator.pop(context);
      
      print('❌ Lỗi khi gọi API: $e');
      _showError('Lỗi: ${e.toString()}');
    }
  }

  Future<String?> _showReturnReasonDialog(Map<String, dynamic> stopData) {
    final TextEditingController reasonController = TextEditingController();
    String? selectedReason;
    
    final List<String> commonReasons = [
      'Khách hàng không có nhà',
      'Khách hàng từ chối nhận',
      'Địa chỉ không chính xác',
      'Số điện thoại không liên lạc được',
      'Khách hàng yêu cầu giao lại',
      'Hàng hóa bị hư hỏng',
      'Lý do khác',
    ];
    
    return showDialog<String>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: Row(
            children: [
              const Icon(Icons.assignment_return, color: Colors.orange),
              const SizedBox(width: 8),
              const Expanded(child: Text('Lý do trả hàng')),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Thông tin đơn hàng
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.grey[100],
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Mã đơn: ${stopData['ma_don_hang']}',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      Text(
                        'Khách hàng: ${stopData['khach_hang_ten']}',
                        style: const TextStyle(fontSize: 13),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                
                // Danh sách lý do có sẵn
                const Text(
                  'Chọn lý do:',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                
                ...commonReasons.map((reason) => RadioListTile<String>(
                  title: Text(reason, style: const TextStyle(fontSize: 13)),
                  value: reason,
                  groupValue: selectedReason,
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  onChanged: (value) {
                    setState(() {
                      selectedReason = value;
                      if (reason != 'Lý do khác') {
                        reasonController.text = reason;
                      } else {
                        reasonController.clear();
                      }
                    });
                  },
                )).toList(),
                
                // Nếu chọn "Lý do khác", hiện ô nhập
                if (selectedReason == 'Lý do khác') ...[
                  const SizedBox(height: 8),
                  TextField(
                    controller: reasonController,
                    decoration: const InputDecoration(
                      labelText: 'Nhập lý do',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    maxLines: 2,
                    autofocus: true,
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, null),
              child: const Text('Hủy'),
            ),
            ElevatedButton(
              onPressed: () {
                final reason = reasonController.text.trim();
                if (reason.isEmpty) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Vui lòng nhập lý do')),
                  );
                  return;
                }
                Navigator.pop(context, reason);
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.orange,
                foregroundColor: Colors.white,
              ),
              child: const Text('Xác nhận'),
            ),
          ],
        ),
      ),
    );
  }

  Future<bool?> _showTripInfoDialog(
    Map<String, dynamic> trip, 
    List stops,
    String status,
  ) {
    return showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Row(
          children: [
            const Icon(Icons.local_shipping, color: Colors.blue),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Chuyến đi ${trip['ma_chuyen_di']}',
                style: const TextStyle(fontSize: 18),
              ),
            ),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Thông tin tài xế và xe
              _buildInfoCard(
                title: 'Thông tin vận chuyển',
                icon: Icons.person,
                children: [
                  _buildInfoRow('Tài xế', trip['tai_xe_ten'] ?? 'N/A'),
                  _buildInfoRow('SĐT', trip['tai_xe_sdt'] ?? 'N/A'),
                  _buildInfoRow('Biển số', trip['bien_so'] ?? 'N/A'),
                  _buildInfoRow('Loại xe', trip['loai_xe'] ?? 'N/A'),
                  _buildInfoRow('Khoảng cách', '${trip['khoang_cach_km'] ?? 0} km'),
                  _buildInfoRow(
                    'Trạng thái',
                    _getStatusText(trip['status']),
                    valueColor: _getStatusColor(trip['status']),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              // Danh sách điểm giao hàng
              _buildInfoCard(
                title: 'Điểm giao hàng (${stops.length})',
                icon: Icons.location_on,
                children: [
                  ...stops.asMap().entries.map((entry) {
                    final index = entry.key;
                    final stop = entry.value;
                    return Column(
                      children: [
                        if (index > 0) const Divider(height: 16),
                        _buildStopItem(index + 1, stop),
                      ],
                    );
                  }).toList(),
                ],
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Đóng'),
          ),
          if (status == 'hang_dang_tren_xe')
            ElevatedButton(
              onPressed: () => Navigator.pop(context, true),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.green,
                foregroundColor: Colors.white,
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.play_arrow, size: 20),
                  SizedBox(width: 4),
                  Text('Bắt đầu vận chuyển'),
                ],
              ),
            )
          else if (status == 'dang_van_chuyen')
            ElevatedButton(
              onPressed: () => Navigator.pop(context, false),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.blue,
                foregroundColor: Colors.white,
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.info_outline, size: 20),
                  SizedBox(width: 4),
                  Text('Đang vận chuyển'),
                ],
              ),
            )
          else
            ElevatedButton(
              onPressed: () => Navigator.pop(context, false),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.grey,
                foregroundColor: Colors.white,
              ),
              child: const Text('Xem chi tiết'),
            ),
        ],
      ),
    );
  }

  Future<bool?> _showConfirmDialog(Map<String, dynamic> stopData) {
    return showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.green.withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(Icons.check_circle_outline, color: Colors.green, size: 24),
            ),
            const SizedBox(width: 12),
            const Expanded(
              child: Text(
                'Xác nhận giao hàng',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Thông tin đơn hàng
              _buildInfoCard(
                title: 'Thông tin đơn hàng',
                icon: Icons.shopping_bag,
                children: [
                  _buildInfoRow('Mã đơn', stopData['ma_don_hang'] ?? 'N/A'),
                  _buildInfoRow('Khách hàng', stopData['khach_hang_ten'] ?? 'N/A'),
                  _buildInfoRow('SĐT', stopData['khach_hang_sdt'] ?? 'N/A'),
                  _buildInfoRow('Địa chỉ', stopData['dia_chi_giao'] ?? 'N/A'),
                  _buildInfoRow('Trọng lượng', '${stopData['trong_luong'] ?? 0}kg'),
                  _buildInfoRow('Giá trị', _formatCurrency(stopData['gia_tri_hang'])),
                  if (stopData['ghi_chu'] != null && stopData['ghi_chu'].toString().isNotEmpty)
                    _buildInfoRow('Ghi chú', stopData['ghi_chu']),
                ],
              ),
              const SizedBox(height: 16),
              
              // Thông tin chuyến đi
              if (stopData['ma_chuyen_di'] != null) ...[
                _buildInfoCard(
                  title: 'Thông tin chuyến đi',
                  icon: Icons.local_shipping,
                  children: [
                    _buildInfoRow('Mã chuyến', stopData['ma_chuyen_di'] ?? 'N/A'),
                    _buildInfoRow('Tài xế', stopData['tai_xe_ten'] ?? 'N/A'),
                    _buildInfoRow('Biển số', stopData['bien_so'] ?? 'N/A'),
                    _buildInfoRow(
                      'Trạng thái',
                      _getStatusText(stopData['status'] ?? ''),
                      valueColor: _getStatusColor(stopData['status'] ?? ''),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
              ],
              
              // Hướng dẫn
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.blue[50],
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.blue[200]!),
                ),
                child: Row(
                  children: [
                    Icon(Icons.info_outline, color: Colors.blue[700], size: 20),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Vui lòng xác nhận trạng thái giao hàng',
                        style: TextStyle(
                          color: Colors.blue[900],
                          fontWeight: FontWeight.w500,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        actions: [
          // Hàng 1: Nút Trả hàng (full width)
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: () => Navigator.pop(context, null),
              icon: const Icon(Icons.assignment_return, size: 20),
              label: const Text(
                'Trả hàng',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
              ),
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.orange[700],
                side: BorderSide(color: Colors.orange[300]!, width: 1.5),
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          
          // Hàng 2: Nút Hủy và Giao thành công
          Row(
            children: [
              // Nút Hủy
              Expanded(
                flex: 2,
                child: TextButton(
                  onPressed: () => Navigator.pop(context, false),
                  style: TextButton.styleFrom(
                    foregroundColor: Colors.grey[700],
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  child: const Text(
                    'Hủy',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              
              // Nút Giao thành công
              Expanded(
                flex: 3,
                child: ElevatedButton.icon(
                  onPressed: () => Navigator.pop(context, true),
                  icon: const Icon(Icons.check_circle, size: 20),
                  label: const Text(
                    'Giao thành công',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.green[600],
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    elevation: 2,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildInfoCard({
    required String title,
    required IconData icon,
    required List<Widget> children,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.grey[100],
        borderRadius: BorderRadius.circular(8),
      ),
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 18, color: Colors.blue),
              const SizedBox(width: 8),
              Text(
                title,
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ...children,
        ],
      ),
    );
  }

  Widget _buildInfoRow(String label, String value, {Color? valueColor}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 90,
            child: Text(
              label,
              style: TextStyle(
                color: Colors.grey[600],
                fontSize: 13,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                fontWeight: FontWeight.w500,
                fontSize: 13,
                color: valueColor,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStopItem(int orderNumber, Map<String, dynamic> stop) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                color: Colors.blue,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Center(
                child: Text(
                  '$orderNumber',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                stop['ma_don_hang'],
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: _getStatusColor(stop['status']).withOpacity(0.1),
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(
                _getStatusText(stop['status']),
                style: TextStyle(
                  fontSize: 11,
                  color: _getStatusColor(stop['status']),
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Padding(
          padding: const EdgeInsets.only(left: 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                stop['khach_hang_ten'],
                style: const TextStyle(fontSize: 12),
              ),
              Text(
                stop['khach_hang_sdt'],
                style: TextStyle(fontSize: 12, color: Colors.grey[600]),
              ),
              Text(
                stop['dia_chi'],
                style: TextStyle(fontSize: 12, color: Colors.grey[600]),
              ),
              Row(
                children: [
                  Text(
                    'KL: ${stop['trong_luong']}kg',
                    style: TextStyle(fontSize: 11, color: Colors.grey[600]),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    'GT: ${_formatCurrency(stop['gia_tri_hang'])}',
                    style: TextStyle(fontSize: 11, color: Colors.grey[600]),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  String _getStatusText(String status) {
    switch (status) {
      case 'cho_phan_xe':
        return 'Chờ phân xe';
      case 'da_phan_xe':
        return 'Đã phân xe';
      case 'hang_dang_tren_xe':
        return 'Hàng trên xe';
      case 'dang_van_chuyen':
        return 'Đang vận chuyển';
      case 'giao_thanh_cong':
        return 'Đã giao';
      case 'giao_that_bai':
        return 'Giao thất bại';
      default:
        return status;
    }
  }

  Color _getStatusColor(String status) {
    switch (status) {
      case 'cho_phan_xe':
        return Colors.grey;
      case 'da_phan_xe':
        return Colors.purple;
      case 'hang_dang_tren_xe':
        return Colors.orange;
      case 'dang_van_chuyen':
        return Colors.blue;
      case 'giao_thanh_cong':
        return Colors.green;
      case 'giao_that_bai':
        return Colors.red;
      default:
        return Colors.grey;
    }
  }

  String _formatCurrency(dynamic value) {
    if (value == null) return '0đ';
    final amount = double.tryParse(value.toString()) ?? 0;
    return '${amount.toStringAsFixed(0).replaceAllMapped(
      RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
      (Match m) => '${m[1]},',
    )}đ';
  }

  void _showSuccess(String message) {
    Fluttertoast.showToast(
      msg: message,
      toastLength: Toast.LENGTH_SHORT,
      backgroundColor: Colors.green,
      textColor: Colors.white,
    );
  }

  void _showError(String message) {
    Fluttertoast.showToast(
      msg: message,
      toastLength: Toast.LENGTH_SHORT,
      backgroundColor: Colors.red,
      textColor: Colors.white,
    );
  }

  void _showInfo(String message) {
    Fluttertoast.showToast(
      msg: message,
      toastLength: Toast.LENGTH_SHORT,
      backgroundColor: Colors.blue,
      textColor: Colors.white,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Quét mã QR'),
        actions: [
          // ✅ Nút tải ảnh QR
          IconButton(
            icon: const Icon(Icons.photo_library),
            onPressed: _pickImageAndScan,
            tooltip: 'Tải ảnh QR',
          ),
          IconButton(
            icon: ValueListenableBuilder(
              valueListenable: cameraController.torchState,
              builder: (context, state, child) {
                switch (state) {
                  case TorchState.off:
                    return const Icon(Icons.flash_off);
                  case TorchState.on:
                    return const Icon(Icons.flash_on);
                }
              },
            ),
            onPressed: () => cameraController.toggleTorch(),
          ),
          IconButton(
            icon: ValueListenableBuilder(
              valueListenable: cameraController.cameraFacingState,
              builder: (context, state, child) {
                return const Icon(Icons.cameraswitch);
              },
            ),
            onPressed: () => cameraController.switchCamera(),
          ),
        ],
      ),
      body: Stack(
        children: [
          MobileScanner(
            controller: cameraController,
            onDetect: (capture) {
              final List<Barcode> barcodes = capture.barcodes;
              for (final barcode in barcodes) {
                if (barcode.rawValue != null && !_isProcessing) {
                  _processQRCode(barcode.rawValue!);
                  break;
                }
              }
            },
          ),
          // Overlay hướng dẫn
          Center(
            child: Container(
              width: 250,
              height: 250,
              decoration: BoxDecoration(
                border: Border.all(color: Colors.white, width: 2),
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
          // Hướng dẫn
          Positioned(
            bottom: 100,
            left: 0,
            right: 0,
            child: Container(
              padding: const EdgeInsets.all(16),
              color: Colors.black54,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'Đưa mã QR vào khung để quét',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'hoặc nhấn nút 📷 để tải ảnh QR lên',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.white70,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}