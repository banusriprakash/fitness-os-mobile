import 'package:dio/dio.dart';

class ApiClient {
  final Dio _dio;

  ApiClient({String baseUrl = 'http://10.0.2.2:8000'})
      : _dio = Dio(
          BaseOptions(
            baseUrl: baseUrl,
            connectTimeout: const Duration(seconds: 6),
            receiveTimeout: const Duration(seconds: 10),
            headers: {'Content-Type': 'application/json'},
          ),
        );

  Future<Map<String, dynamic>> getBootstrap({String? targetDate}) async {
    final res = await _dio.get<Map<String, dynamic>>(
      '/api/v1/bootstrap',
      queryParameters: targetDate != null ? {'target_date': targetDate} : null,
    );
    return res.data ?? {};
  }

  Future<Map<String, dynamic>> getFoodsSync() async {
    final res = await _dio.get<Map<String, dynamic>>('/api/v1/foods/sync');
    return res.data ?? {};
  }

  Future<Map<String, dynamic>> getDailyLogs() async {
    final res = await _dio.get<Map<String, dynamic>>('/api/v1/daily-logs');
    return res.data ?? {};
  }

  Future<Map<String, dynamic>> getBodyMeasurements() async {
    final res = await _dio.get<Map<String, dynamic>>('/api/v1/body-measurements');
    return res.data ?? {};
  }

  Future<Map<String, dynamic>> getMealChecklist() async {
    final res = await _dio.get<Map<String, dynamic>>('/api/v1/nutrition/checklist');
    return res.data ?? {};
  }

  Future<Map<String, dynamic>> getStrengthBenchmarks() async {
    final res = await _dio.get<Map<String, dynamic>>('/api/v1/strength/benchmarks');
    return res.data ?? {};
  }

  Future<void> sendMutation(String method, String endpoint, Map<String, dynamic> payload) async {
    switch (method.toUpperCase()) {
      case 'POST':
        await _dio.post(endpoint, data: payload);
      case 'PUT':
        await _dio.put(endpoint, data: payload);
      case 'DELETE':
        await _dio.delete(endpoint);
      default:
        await _dio.post(endpoint, data: payload);
    }
  }
}
