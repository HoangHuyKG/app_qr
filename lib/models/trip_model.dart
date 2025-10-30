// models/trip_model.dart
class TripModel {
  final int id;
  final String maChuyen;
  final int taiXeId;
  final int phuongTienId;
  final String taiXeTen;
  final String bienSo;
  final DateTime? ngayBatDau;
  final DateTime? ngayKetThuc;
  final String status;
  final List<StopModel>? stops;

  TripModel({
    required this.id,
    required this.maChuyen,
    required this.taiXeId,
    required this.phuongTienId,
    required this.taiXeTen,
    required this.bienSo,
    this.ngayBatDau,
    this.ngayKetThuc,
    required this.status,
    this.stops,
  });

  factory TripModel.fromJson(Map<String, dynamic> json) {
    return TripModel(
      id: json['id'],
      maChuyen: json['ma_chuyen_di'],
      taiXeId: json['tai_xe_id'],
      phuongTienId: json['phuong_tien_id'],
      taiXeTen: json['tai_xe_ten'] ?? '',
      bienSo: json['bien_so'] ?? '',
      ngayBatDau: json['ngay_bat_dau'] != null 
          ? DateTime.parse(json['ngay_bat_dau']) 
          : null,
      ngayKetThuc: json['ngay_ket_thuc'] != null 
          ? DateTime.parse(json['ngay_ket_thuc']) 
          : null,
      status: json['status'],
      stops: json['stops'] != null
          ? (json['stops'] as List)
              .map((stop) => StopModel.fromJson(stop))
              .toList()
          : null,
    );
  }
}

// models/stop_model.dart
class StopModel {
  final int id;
  final int chuyenDiId;
  final int donHangId;
  final String maDonHang;
  final int thuTuGiao;
  final String diaChi;
  final String khachHangTen;
  final DateTime? thoiGianDen;
  final DateTime? thoiGianGiao;
  final String status;

  StopModel({
    required this.id,
    required this.chuyenDiId,
    required this.donHangId,
    required this.maDonHang,
    required this.thuTuGiao,
    required this.diaChi,
    required this.khachHangTen,
    this.thoiGianDen,
    this.thoiGianGiao,
    required this.status,
  });

  factory StopModel.fromJson(Map<String, dynamic> json) {
    return StopModel(
      id: json['id'],
      chuyenDiId: json['chuyen_di_id'],
      donHangId: json['don_hang_id'],
      maDonHang: json['ma_don_hang'] ?? '',
      thuTuGiao: json['thu_tu_giao'],
      diaChi: json['dia_chi'],
      khachHangTen: json['khach_hang_ten'] ?? '',
      thoiGianDen: json['thoi_gian_den'] != null
          ? DateTime.parse(json['thoi_gian_den'])
          : null,
      thoiGianGiao: json['thoi_gian_giao'] != null
          ? DateTime.parse(json['thoi_gian_giao'])
          : null,
      status: json['status'],
    );
  }
}

// models/response_model.dart
class ApiResponse {
  final bool success;
  final String message;
  final dynamic data;

  ApiResponse({
    required this.success,
    required this.message,
    this.data,
  });

  factory ApiResponse.fromJson(Map<String, dynamic> json) {
    return ApiResponse(
      success: json['success'] ?? false,
      message: json['message'] ?? '',
      data: json['data'],
    );
  }
}