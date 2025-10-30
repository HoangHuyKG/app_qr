// screens/home_screen.dart
import 'package:flutter/material.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'qr_scanner_screen.dart';
import '../services/api_service.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({Key? key}) : super(key: key);

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final ApiService _apiService = ApiService();
  List<Map<String, dynamic>> currentTrips = [];
  bool isLoading = false;
  String selectedFilter = 'all'; // all, hang_dang_tren_xe, dang_van_chuyen, giao_thanh_cong

  @override
  void initState() {
    super.initState();
    _loadCurrentTrips();
  }

  Future<void> _loadCurrentTrips() async {
    setState(() => isLoading = true);
    
    try {
      String? statusFilter = selectedFilter == 'all' ? null : selectedFilter;
      final trips = await _apiService.getAllTrips(status: statusFilter);
      
      // Đếm số stops cho mỗi trip (nếu cần hiển thị progress)
      for (var trip in trips) {
        // Có thể gọi API để lấy chi tiết stops, hoặc tính từ data có sẵn
        trip['total_stops'] = 0;
        trip['completed_stops'] = 0;
      }
      
      setState(() {
        currentTrips = trips;
        isLoading = false;
      });
      
      print('✅ Đã load ${trips.length} chuyến đi');
    } catch (e) {
      print('❌ Lỗi load trips: $e');
      setState(() => isLoading = false);
      _showError('Không thể tải danh sách chuyến đi: ${e.toString()}');
    }
  }

  Future<void> _openScanner() async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => const QRScannerScreen(),
      ),
    );

    if (result == true) {
      // Refresh dữ liệu sau khi quét thành công
      _loadCurrentTrips();
    }
  }

  Future<void> _showTripDetail(Map<String, dynamic> trip) async {
    // Lấy thông tin chi tiết chuyến đi (bao gồm stops)
    try {
      setState(() => isLoading = true);
      
      final result = await _apiService.getTripByQR(trip['ma_chuyen_di']);
      
      setState(() => isLoading = false);
      
      if (result['success'] == true) {
        final tripData = result['data'];
        final tripInfo = tripData['trip'];
        final stops = tripData['stops'] as List;
        
        // Hiển thị dialog giống như khi quét QR
        await _showTripInfoDialog(tripInfo, stops, tripInfo['status']);
      }
    } catch (e) {
      setState(() => isLoading = false);
      _showError('Không thể tải chi tiết chuyến đi: ${e.toString()}');
    }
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
              onPressed: () async {
                Navigator.pop(context, false);
                // Mở scanner để quét QR chuyến đi
                final result = await Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => const QRScannerScreen(),
                  ),
                );
                if (result == true) {
                  _loadCurrentTrips();
                }
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.green,
                foregroundColor: Colors.white,
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.qr_code_scanner, size: 20),
                  SizedBox(width: 4),
                  Text('Quét QR để bắt đầu'),
                ],
              ),
            )
          else if (status == 'dang_van_chuyen')
            ElevatedButton(
              onPressed: () async {
                Navigator.pop(context, false);
                // Mở scanner để quét QR điểm giao hàng
                final result = await Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => const QRScannerScreen(),
                  ),
                );
                if (result == true) {
                  _loadCurrentTrips();
                }
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.blue,
                foregroundColor: Colors.white,
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.qr_code_scanner, size: 20),
                  SizedBox(width: 4),
                  Text('Quét QR giao hàng'),
                ],
              ),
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

  void _showError(String message) {
    Fluttertoast.showToast(
      msg: message,
      toastLength: Toast.LENGTH_SHORT,
      backgroundColor: Colors.red,
      textColor: Colors.white,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Quản lý vận chuyển'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loadCurrentTrips,
          ),
        ],
      ),
      body: Column(
        children: [
          // Filter tabs
          Container(
            padding: const EdgeInsets.all(8),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _buildFilterChip('Tất cả', 'all'),
                  _buildFilterChip('Chờ vận chuyển', 'hang_dang_tren_xe'),
                  _buildFilterChip('Đang vận chuyển', 'dang_van_chuyen'),
                  _buildFilterChip('Hoàn thành', 'giao_thanh_cong'),
                ],
              ),
            ),
          ),
          // Content
          Expanded(
            child: RefreshIndicator(
              onRefresh: _loadCurrentTrips,
              child: isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : currentTrips.isEmpty
                      ? _buildEmptyState()
                      : _buildTripList(),
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openScanner,
        icon: const Icon(Icons.qr_code_scanner),
        label: const Text('Quét QR'),
      ),
    );
  }

  Widget _buildFilterChip(String label, String value) {
    final isSelected = selectedFilter == value;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: FilterChip(
        label: Text(label),
        selected: isSelected,
        onSelected: (selected) {
          setState(() {
            selectedFilter = value;
          });
          _loadCurrentTrips();
        },
        selectedColor: Colors.blue[100],
        checkmarkColor: Colors.blue,
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.local_shipping_outlined,
            size: 100,
            color: Colors.grey[300],
          ),
          const SizedBox(height: 16),
          Text(
            'Chưa có chuyến đi nào',
            style: TextStyle(
              fontSize: 18,
              color: Colors.grey[600],
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Quét mã QR để bắt đầu',
            style: TextStyle(
              fontSize: 14,
              color: Colors.grey[500],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTripList() {
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: currentTrips.length,
      itemBuilder: (context, index) {
        final trip = currentTrips[index];
        return _buildTripCard(trip);
      },
    );
  }

  Widget _buildTripCard(Map<String, dynamic> trip) {
    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      elevation: 2,
      child: InkWell(
        onTap: () => _showTripDetail(trip),
        borderRadius: BorderRadius.circular(4),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      trip['ma_chuyen_di'] ?? 'N/A',
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  _buildStatusBadge(trip['status'] ?? ''),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  const Icon(Icons.person, size: 16, color: Colors.grey),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      trip['tai_xe_ten'] ?? 'N/A',
                      style: const TextStyle(fontSize: 14),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Row(
                children: [
                  const Icon(Icons.local_shipping, size: 16, color: Colors.grey),
                  const SizedBox(width: 4),
                  Text(
                    trip['bien_so'] ?? 'N/A',
                    style: const TextStyle(fontSize: 14),
                  ),
                  const Spacer(),
                  if (trip['khoang_cach_km'] != null)
                    Text(
                      '${trip['khoang_cach_km']} km',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey[600],
                      ),
                    ),
                ],
              ),
              if (trip['ngay_bat_dau'] != null) ...[
                const SizedBox(height: 8),
                Row(
                  children: [
                    const Icon(Icons.access_time, size: 16, color: Colors.grey),
                    const SizedBox(width: 4),
                    Text(
                      'Bắt đầu: ${_formatDateTime(trip['ngay_bat_dau'])}',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey[600],
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStatusBadge(String status) {
    Color color;
    String label;

    switch (status) {
      case 'hang_dang_tren_xe':
        color = Colors.orange;
        label = 'Chờ vận chuyển';
        break;
      case 'dang_van_chuyen':
        color = Colors.blue;
        label = 'Đang vận chuyển';
        break;
      case 'giao_thanh_cong':
        color = Colors.green;
        label = 'Hoàn thành';
        break;
      case 'giao_that_bai':
        color = Colors.red;
        label = 'Thất bại';
        break;
      default:
        color = Colors.grey;
        label = status;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 12,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  String _formatDateTime(dynamic value) {
    if (value == null) return 'N/A';
    try {
      final date = DateTime.parse(value.toString());
      return '${date.day}/${date.month}/${date.year} ${date.hour}:${date.minute.toString().padLeft(2, '0')}';
    } catch (e) {
      return value.toString();
    }
  }
}