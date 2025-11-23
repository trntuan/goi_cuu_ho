import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

void main() {
  runApp(const RescueApp());
}

class RescueApp extends StatelessWidget {
  const RescueApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Rescue Offline',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.red),
        useMaterial3: true,
      ),
      home: const RescueHomePage(),
    );
  }
}

class RescueHomePage extends StatefulWidget {
  const RescueHomePage({super.key});

  @override
  State<RescueHomePage> createState() => _RescueHomePageState();
}

class _RescueHomePageState extends State<RescueHomePage> {
  static const String emergencyPhone = '0900000000'; // số cứu hộ bạn muốn
  static const String sosLogKey = 'sos_logs';

  Position? _currentPosition;
  String? _status;
  bool _isSending = false;
  List<SosLog> _logs = [];

  @override
  void initState() {
    super.initState();
    _loadLogs();
    _checkLocationPermission();
  }

  Future<void> _checkLocationPermission() async {
    bool serviceEnabled;
    LocationPermission permission;

    setState(() => _status = 'Đang kiểm tra GPS...');

    serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      setState(() => _status = 'GPS đang tắt. Hãy bật vị trí trên điện thoại.');
      return;
    }

    permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        setState(() => _status = 'Bạn đã từ chối quyền GPS.');
        return;
      }
    }

    if (permission == LocationPermission.deniedForever) {
      setState(
        () => _status =
            'Bạn đã từ chối GPS vĩnh viễn. Hãy vào Cài đặt để bật lại.',
      );
      return;
    }

    setState(() => _status = 'GPS OK.');
    _getCurrentLocation();
  }

  Future<void> _getCurrentLocation() async {
    try {
      final pos = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );
      setState(() {
        _currentPosition = pos;
        _status = 'Lấy vị trí thành công.';
      });
    } catch (e) {
      setState(() {
        _status = 'Lỗi lấy vị trí: $e';
      });
    }
  }

  Future<void> _loadLogs() async {
    final prefs = await SharedPreferences.getInstance();
    final list = prefs.getStringList(sosLogKey) ?? [];
    setState(() {
      _logs = list.map((e) => SosLog.fromJson(jsonDecode(e))).toList();
    });
  }

  Future<void> _saveLog(SosLog log) async {
    final prefs = await SharedPreferences.getInstance();
    _logs.insert(0, log);
    final list = _logs.map((e) => jsonEncode(e.toJson())).toList();
    await prefs.setStringList(sosLogKey, list);
    setState(() {});
  }

  Future<void> _sendSOS() async {
    if (_isSending) return;

    setState(() {
      _isSending = true;
      _status = 'Đang chuẩn bị gửi SOS...';
    });

    // Lấy vị trí mới nhất nếu có thể
    await _getCurrentLocation();

    final now = DateTime.now();
    final pos = _currentPosition;

    final String textLocation;
    if (pos != null) {
      textLocation =
          'Vị trí: https://maps.google.com/?q=${pos.latitude},${pos.longitude}'
          '\nLat: ${pos.latitude}, Lon: ${pos.longitude}, Acc: ${pos.accuracy}m';

      // print("=== SAVE SOS LOG ===");
      print("textLocation: $textLocation");
      // print("Lat: ${log.latitude}, Lon: ${log.longitude}");
      // print("Message: ${log.message}");
    } else {
      textLocation = 'Không lấy được GPS.';
    }

    final message =
        '''
SOS! Tôi đang gặp nguy hiểm.
Thời gian: $now
$textLocation
''';

    final log = SosLog(
      time: now,
      latitude: pos?.latitude,
      longitude: pos?.longitude,
      message: message,
    );

    await _saveLog(log);

    // Gọi điện + soạn SMS
    await _launchCallAndSms(message);

    setState(() {
      _isSending = false;
      _status = 'Đã tạo SOS (log đã lưu).';
    });
  }

  Future<void> _launchCallAndSms(String message) async {
    // 1. Mở màn hình gọi
    final telUri = Uri(scheme: 'tel', path: emergencyPhone);

    if (await canLaunchUrl(telUri)) {
      await launchUrl(telUri);
    }

    // 2. Mở SMS kèm nội dung
    final smsUri = Uri(
      scheme: 'sms',
      path: emergencyPhone,
      queryParameters: {'body': message},
    );

    if (await canLaunchUrl(smsUri)) {
      await launchUrl(smsUri);
    } else {
      setState(() {
        _status =
            'Không mở được ứng dụng SMS. Hãy copy nội dung và gửi tay nếu cần.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final pos = _currentPosition;

    return Scaffold(
      appBar: AppBar(title: const Text('Cứu hộ Offline'), centerTitle: true),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            if (_status != null)
              Text(_status!, style: const TextStyle(fontSize: 14)),
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Vị trí hiện tại',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    if (pos != null) ...[
                      Text('Lat: ${pos.latitude}'),
                      Text('Lon: ${pos.longitude}'),
                      Text('Độ chính xác: ${pos.accuracy} m'),
                    ] else
                      const Text(
                        'Chưa có vị trí. Hãy bật GPS hoặc nhấn Lấy lại.',
                      ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        ElevatedButton(
                          onPressed: _getCurrentLocation,
                          child: const Text('Lấy lại vị trí'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            Expanded(
              child: Column(
                children: [
                  const Text(
                    'Lịch sử SOS (lưu offline)',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  Expanded(
                    child: _logs.isEmpty
                        ? const Center(child: Text('Chưa có SOS nào.'))
                        : ListView.builder(
                            itemCount: _logs.length,
                            itemBuilder: (context, index) {
                              final log = _logs[index];
                              return ListTile(
                                title: Text(
                                  log.time.toString(),
                                  style: const TextStyle(fontSize: 14),
                                ),
                                subtitle: Text(
                                  (log.latitude != null &&
                                          log.longitude != null)
                                      ? 'Lat: ${log.latitude}, Lon: ${log.longitude}'
                                      : 'Không có GPS',
                                ),
                              );
                            },
                          ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: SizedBox(
            width: double.infinity,
            height: 60,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red,
                foregroundColor: Colors.white,
                textStyle: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
              onPressed: _isSending ? null : _sendSOS,
              child: _isSending
                  ? const CircularProgressIndicator()
                  : const Text('GỬI SOS'),
            ),
          ),
        ),
      ),
    );
  }
}

class SosLog {
  final DateTime time;
  final double? latitude;
  final double? longitude;
  final String message;

  SosLog({
    required this.time,
    required this.latitude,
    required this.longitude,
    required this.message,
  });

  Map<String, dynamic> toJson() => {
    'time': time.toIso8601String(),
    'latitude': latitude,
    'longitude': longitude,
    'message': message,
  };

  factory SosLog.fromJson(Map<String, dynamic> json) {
    return SosLog(
      time: DateTime.parse(json['time'] as String),
      latitude: (json['latitude'] as num?)?.toDouble(),
      longitude: (json['longitude'] as num?)?.toDouble(),
      message: json['message'] as String,
    );
  }
}
