// services/api_service.dart
import 'dart:convert';
import 'package:http/http.dart' as http;

class ApiService {
  // QUAN TRỌNG: Thay đổi URL này theo môi trường
  // - Android Emulator: 'http://10.0.2.2:3000/api'
  // - Thiết bị thật (cùng WiFi): 'http://192.168.x.x:3000/api'
  // - iOS Simulator: 'http://localhost:3000/api'
  static const String baseUrl = 'http://192.168.1.8:3000/api';
  
  // ==================== QR CODE SCANNING ====================
  
  /// Kiểm tra loại QR và lấy thông tin
  Future<Map<String, dynamic>> checkQRType(String qrCode) async {
    try {
      print('📱 QR Code được quét: $qrCode');
      
      // QR Trip format: TRIP_CD001
      // QR Stop format: STOP_DH002 (giữ nguyên, KHÔNG bỏ prefix)
      
      if (qrCode.startsWith('TRIP_')) {
        // QR chuyến đi - giữ nguyên full code
        print('🚚 Đang xử lý Trip: $qrCode');
        return await getTripByQR(qrCode);
      } else if (qrCode.startsWith('STOP_')) {
        // QR điểm dừng - GIỮ NGUYÊN full code (vì DB có prefix)
        print('📍 Đang xử lý Stop: $qrCode');
        return await getStopByQR(qrCode); // ✅ Truyền nguyên STOP_DH002
      } else {
        print('❌ Format QR không hợp lệ: $qrCode');
        throw Exception('Mã QR không hợp lệ. Format đúng: TRIP_XXX hoặc STOP_XXX');
      }
    } catch (e) {
      print('❌ Lỗi checkQRType: $e');
      rethrow;
    }
  }
  
  // ==================== TRIP APIs ====================
  
  /// Lấy thông tin chuyến đi qua QR code
  /// Endpoint: GET /api/trips/qr/:qrCode
  Future<Map<String, dynamic>> getTripByQR(String qrCode) async {
    final url = '$baseUrl/trips/qr/$qrCode';
    print('🌐 Calling API: $url');
    
    try {
      final response = await http.get(
        Uri.parse(url),
        headers: {'Content-Type': 'application/json'},
      ).timeout(
        const Duration(seconds: 10),
        onTimeout: () {
          throw Exception('Timeout: Không kết nối được server. Kiểm tra:\n'
              '1. Server Node.js đang chạy?\n'
              '2. URL đúng chưa? ($baseUrl)\n'
              '3. Cùng WiFi chưa? (nếu dùng thiết bị thật)');
        },
      );

      print('📥 Response status: ${response.statusCode}');
      print('📥 Response body: ${response.body}');

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        
        if (data['success'] == true) {
          print('✅ Lấy trip thành công');
          // Thêm type để dễ xử lý
          return {
            'success': true,
            'type': 'trip',
            'data': data['data'], // {trip: {...}, stops: [...]}
          };
        } else {
          print('❌ API trả về lỗi: ${data['error']}');
          throw Exception(data['error'] ?? 'Không tìm thấy chuyến đi');
        }
      } else if (response.statusCode == 404) {
        throw Exception('Không tìm thấy chuyến đi với mã: $qrCode');
      } else {
        final data = json.decode(response.body);
        throw Exception(data['error'] ?? 'Lỗi server (${response.statusCode})');
      }
    } on http.ClientException catch (e) {
      print('❌ ClientException: $e');
      throw Exception('Lỗi kết nối: Không thể kết nối tới $baseUrl\n'
          'Kiểm tra:\n'
          '- Server Node.js đang chạy?\n'
          '- URL đúng chưa?\n'
          '- Firewall/Antivirus chặn không?');
    } catch (e) {
      print('❌ Exception: $e');
      rethrow;
    }
  }

  /// Bắt đầu vận chuyển (Quét QR chuyến đi lần 1)
  /// Endpoint: POST /api/trips/:tripId/start
  Future<Map<String, dynamic>> startDelivery(int tripId) async {
    final url = '$baseUrl/trips/$tripId/start';
    print('🌐 Calling API: $url');
    
    try {
      // Lấy thời gian hiện tại theo format ISO 8601
      final now = DateTime.now().toIso8601String();
      
      final requestBody = {
        'ngay_bat_dau': now,
      };
      
      print('📤 Request body: ${json.encode(requestBody)}');
      
      final response = await http.post(
        Uri.parse(url),
        headers: {'Content-Type': 'application/json'},
        body: json.encode(requestBody),
      ).timeout(const Duration(seconds: 10));

      print('📥 Response status: ${response.statusCode}');
      print('📥 Response body: ${response.body}');

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        
        if (data['success'] == true) {
          print('✅ Bắt đầu vận chuyển thành công');
          return data;
        } else {
          print('❌ API trả về lỗi: ${data['error']}');
          throw Exception(data['error'] ?? 'Không thể bắt đầu vận chuyển');
        }
      } else if (response.statusCode == 400) {
        final data = json.decode(response.body);
        throw Exception(data['error'] ?? 'Chuyến đi không ở trạng thái sẵn sàng');
      } else if (response.statusCode == 404) {
        throw Exception('Không tìm thấy chuyến đi (ID: $tripId)');
      } else {
        final data = json.decode(response.body);
        throw Exception(data['error'] ?? 'Lỗi server (${response.statusCode})');
      }
    } catch (e) {
      print('❌ Exception: $e');
      rethrow;
    }
  }

  /// Lấy danh sách tất cả chuyến đi
  /// Endpoint: GET /api/trips?status=xxx
  Future<List<Map<String, dynamic>>> getAllTrips({String? status}) async {
    String url = '$baseUrl/trips';
    if (status != null && status.isNotEmpty) {
      url += '?status=$status';
    }
    
    print('🌐 Calling API: $url');
    
    try {
      final response = await http.get(
        Uri.parse(url),
        headers: {'Content-Type': 'application/json'},
      ).timeout(const Duration(seconds: 10));

      print('📥 Response status: ${response.statusCode}');

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        
        if (data['success'] == true) {
          print('✅ Lấy danh sách trips thành công');
          return List<Map<String, dynamic>>.from(data['data']);
        } else {
          throw Exception(data['error'] ?? 'Không thể lấy danh sách chuyến đi');
        }
      } else {
        throw Exception('Lỗi server (${response.statusCode})');
      }
    } catch (e) {
      print('❌ Exception: $e');
      rethrow;
    }
  }

  // ==================== STOP APIs ====================

  /// Lấy thông tin điểm dừng qua QR code
  /// Endpoint: GET /api/stops/qr/:qrCode
  Future<Map<String, dynamic>> getStopByQR(String qrCode) async {
    // ✅ Truyền nguyên qrCode, KHÔNG substring nữa
    final url = '$baseUrl/stops/qr/$qrCode';
    print('🌐 Calling API: $url');
    
    try {
      final response = await http.get(
        Uri.parse(url),
        headers: {'Content-Type': 'application/json'},
      ).timeout(
        const Duration(seconds: 10),
        onTimeout: () {
          throw Exception('Timeout: Không kết nối được server');
        },
      );

      print('📥 Response status: ${response.statusCode}');
      print('📥 Response body: ${response.body}');

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        
        if (data['success'] == true) {
          print('✅ Lấy stop thành công');
          // Thêm type để dễ xử lý
          return {
            'success': true,
            'type': 'stop',
            'data': data['data'],
          };
        } else {
          print('❌ API trả về lỗi: ${data['error']}');
          throw Exception(data['error'] ?? 'Không tìm thấy điểm giao hàng');
        }
      } else if (response.statusCode == 404) {
        throw Exception('Không tìm thấy điểm giao hàng: $qrCode');
      } else {
        final data = json.decode(response.body);
        throw Exception(data['error'] ?? 'Lỗi server (${response.statusCode})');
      }
    } catch (e) {
      print('❌ Exception: $e');
      rethrow;
    }
  }

  /// Hoàn thành giao hàng tại điểm dừng (Quét QR lần 2)
  /// Endpoint: POST /api/stops/:stopId/complete
  Future<Map<String, dynamic>> completeStop(
    int stopId, {
    String? ghiChu,
    String? hinhAnh,
  }) async {
    final url = '$baseUrl/stops/$stopId/complete';
    print('🌐 Calling API: $url');
    
    try {
      final response = await http.post(
        Uri.parse(url),
        headers: {'Content-Type': 'application/json'},
        body: json.encode({}), // Không cần gửi body nữa
      ).timeout(const Duration(seconds: 10));

      print('📥 Response status: ${response.statusCode}');
      print('📥 Response body: ${response.body}');

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        
        if (data['success'] == true) {
          print('✅ Hoàn thành giao hàng thành công');
          return data;
        } else {
          print('❌ API trả về lỗi: ${data['error']}');
          throw Exception(data['error'] ?? 'Không thể hoàn thành giao hàng');
        }
      } else if (response.statusCode == 400) {
        final data = json.decode(response.body);
        throw Exception(data['error'] ?? 'Điểm giao hàng đã được hoàn thành');
      } else if (response.statusCode == 404) {
        throw Exception('Không tìm thấy điểm giao hàng (ID: $stopId)');
      } else {
        final data = json.decode(response.body);
        throw Exception(data['error'] ?? 'Lỗi server (${response.statusCode})');
      }
    } catch (e) {
      print('❌ Exception: $e');
      rethrow;
    }
  }

  /// Trả hàng (giao thất bại)
  /// Endpoint: POST /api/stops/:stopId/fail
  Future<Map<String, dynamic>> failStop(
    int stopId, {
    String? lyDo,
  }) async {
    final url = '$baseUrl/stops/$stopId/fail';
    print('🌐 Calling API: $url');
    
    try {
      final requestBody = {
        'ly_do': lyDo ?? 'Không rõ lý do',
      };
      
      print('📤 Request body: ${json.encode(requestBody)}');
      
      final response = await http.post(
        Uri.parse(url),
        headers: {'Content-Type': 'application/json'},
        body: json.encode(requestBody),
      ).timeout(const Duration(seconds: 10));

      print('📥 Response status: ${response.statusCode}');
      print('📥 Response body: ${response.body}');

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        
        if (data['success'] == true) {
          print('✅ Trả hàng thành công');
          return data;
        } else {
          print('❌ API trả về lỗi: ${data['error']}');
          throw Exception(data['error'] ?? 'Không thể trả hàng');
        }
      } else if (response.statusCode == 400) {
        final data = json.decode(response.body);
        throw Exception(data['error'] ?? 'Không thể trả hàng');
      } else if (response.statusCode == 404) {
        throw Exception('Không tìm thấy điểm giao hàng (ID: $stopId)');
      } else {
        final data = json.decode(response.body);
        throw Exception(data['error'] ?? 'Lỗi server (${response.statusCode})');
      }
    } catch (e) {
      print('❌ Exception: $e');
      rethrow;
    }
  }

  // ==================== UTILITY ====================

  /// Test kết nối với API server
  Future<bool> testConnection() async {
    try {
      print('🔍 Testing connection to: $baseUrl');
      final response = await http.get(
        Uri.parse('$baseUrl/health'),
      ).timeout(const Duration(seconds: 5));
      
      print('✅ Connection OK: ${response.statusCode}');
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        print('📡 Server response: ${data['message']}');
        return data['success'] == true;
      }
      return false;
    } catch (e) {
      print('❌ Connection failed: $e');
      return false;
    }
  }
}