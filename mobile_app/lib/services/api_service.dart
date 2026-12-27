import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class ApiService {
  static final ApiService instance = ApiService._();
  ApiService._();

  // Default to live AWS EC2 backend; still configurable in Login screen
  String baseUrl = 'http://3.109.200.133:8000';
  String? token;
  Map<String, dynamic>? currentUser;

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    baseUrl = prefs.getString('server_url') ?? 'http://3.109.200.133:8000';
    token = prefs.getString('auth_token');
    final userStr = prefs.getString('auth_user');
    if (userStr != null) {
      currentUser = jsonDecode(userStr) as Map<String, dynamic>;
    }
  }

  Future<void> setBaseUrl(String url) async {
    baseUrl = url.trim().replaceAll(RegExp(r'/+$'), '');
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('server_url', baseUrl);
  }

  Future<void> logout() async {
    token = null;
    currentUser = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('auth_token');
    await prefs.remove('auth_user');
  }

  Map<String, String> get _headers => {
        'Content-Type': 'application/json',
        if (token != null) 'Authorization': 'Bearer $token',
      };

  dynamic _handleResponse(http.Response res) {
    final data = res.body.isNotEmpty ? jsonDecode(res.body) : {};
    if (res.statusCode >= 200 && res.statusCode < 300) {
      return data;
    }
    final detail = data is Map ? (data['detail'] ?? 'Request failed') : 'Request failed';
    throw Exception(detail.toString());
  }

  Future<Map<String, dynamic>> login(String email, String password) async {
    final res = await http.post(
      Uri.parse('$baseUrl/api/auth/login'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'email': email, 'password': password}),
    );
    final data = _handleResponse(res) as Map<String, dynamic>;
    token = data['access_token'] as String;
    currentUser = data['user'] as Map<String, dynamic>;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('auth_token', token!);
    await prefs.setString('auth_user', jsonEncode(currentUser));
    return currentUser!;
  }

  // ---------- ADMIN ----------
  Future<Map<String, dynamic>> getAdminDashboard() async {
    final res = await http.get(Uri.parse('$baseUrl/api/admin/dashboard'), headers: _headers);
    return _handleResponse(res) as Map<String, dynamic>;
  }

  Future<List<dynamic>> getSalesTeam() async {
    final res = await http.get(Uri.parse('$baseUrl/api/admin/sales'), headers: _headers);
    final data = _handleResponse(res) as Map<String, dynamic>;
    return (data['sales_team'] as List?) ?? [];
  }

  Future<Map<String, dynamic>> addSalesMember({
    required String name,
    required String email,
    required String phone,
    required String password,
  }) async {
    final res = await http.post(
      Uri.parse('$baseUrl/api/admin/sales'),
      headers: _headers,
      body: jsonEncode({'name': name, 'email': email, 'phone': phone, 'password': password}),
    );
    return _handleResponse(res) as Map<String, dynamic>;
  }

  Future<List<dynamic>> getAdminLeads({bool unassignedOnly = false}) async {
    final uri = Uri.parse('$baseUrl/api/admin/leads?unassigned_only=$unassignedOnly');
    final res = await http.get(uri, headers: _headers);
    final data = _handleResponse(res) as Map<String, dynamic>;
    return (data['leads'] as List?) ?? [];
  }

  Future<Map<String, dynamic>> addLeadManual({
    required String name,
    required String phone,
    String email = '',
    String company = '',
    String details = '',
    int? assignedTo,
  }) async {
    final res = await http.post(
      Uri.parse('$baseUrl/api/admin/leads'),
      headers: _headers,
      body: jsonEncode({
        'name': name,
        'phone': phone,
        'email': email,
        'company': company,
        'details': details,
        'assigned_to': assignedTo,
      }),
    );
    return _handleResponse(res) as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> uploadLeadsExcel(File file, {bool autoAssign = false}) async {
    final req = http.MultipartRequest('POST', Uri.parse('$baseUrl/api/admin/leads/upload-excel'));
    if (token != null) req.headers['Authorization'] = 'Bearer $token';
    req.fields['auto_assign'] = autoAssign.toString();
    req.files.add(await http.MultipartFile.fromPath('file', file.path));
    final streamed = await req.send();
    final res = await http.Response.fromStream(streamed);
    return _handleResponse(res) as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> assignLeadsManual(List<int> leadIds, int salesUserId) async {
    final res = await http.post(
      Uri.parse('$baseUrl/api/admin/leads/assign-manual'),
      headers: _headers,
      body: jsonEncode({'lead_ids': leadIds, 'sales_user_id': salesUserId}),
    );
    return _handleResponse(res) as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> assignLeadsAuto() async {
    final res = await http.post(Uri.parse('$baseUrl/api/admin/leads/assign-auto'), headers: _headers);
    return _handleResponse(res) as Map<String, dynamic>;
  }

  // ---------- SALES & CALLS ----------
  Future<List<dynamic>> getMyLeads() async {
    final res = await http.get(Uri.parse('$baseUrl/api/sales/leads'), headers: _headers);
    final data = _handleResponse(res) as Map<String, dynamic>;
    return (data['leads'] as List?) ?? [];
  }

  Future<List<dynamic>> getCallHistory({int? leadId}) async {
    final url = leadId != null ? '$baseUrl/api/calls?lead_id=$leadId' : '$baseUrl/api/calls';
    final res = await http.get(Uri.parse(url), headers: _headers);
    final data = _handleResponse(res) as Map<String, dynamic>;
    return (data['calls'] as List?) ?? [];
  }

  Future<Map<String, dynamic>> uploadCallLog({
    required int leadId,
    required String phoneNumber,
    required int durationSeconds,
    required String notes,
    required String remarks,
    required String leadStatusAfter,
    String? audioFilePath,
  }) async {
    final req = http.MultipartRequest('POST', Uri.parse('$baseUrl/api/calls'));
    if (token != null) req.headers['Authorization'] = 'Bearer $token';
    req.fields['lead_id'] = leadId.toString();
    req.fields['phone_number'] = phoneNumber;
    req.fields['duration_seconds'] = durationSeconds.toString();
    req.fields['notes'] = notes;
    req.fields['remarks'] = remarks;
    req.fields['lead_status_after'] = leadStatusAfter;

    if (audioFilePath != null && audioFilePath.isNotEmpty) {
      final f = File(audioFilePath);
      if (await f.exists() && await f.length() > 0) {
        req.files.add(await http.MultipartFile.fromPath('audio', f.path));
      }
    }

    final streamed = await req.send();
    final res = await http.Response.fromStream(streamed);
    return _handleResponse(res) as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> updateCallLog({
    required int callId,
    required String notes,
    required String remarks,
    required String leadStatusAfter,
  }) async {
    final res = await http.patch(
      Uri.parse('$baseUrl/api/calls/$callId'),
      headers: _headers,
      body: jsonEncode({
        'notes': notes,
        'remarks': remarks,
        'lead_status_after': leadStatusAfter,
      }),
    );
    return _handleResponse(res) as Map<String, dynamic>;
  }

  // ---------- CLOUD CALLING (TWILIO HD 2-WAY) ----------
  Future<Map<String, dynamic>> getCloudCallStatus() async {
    try {
      final res = await http.get(
        Uri.parse('$baseUrl/api/calls/cloud/status'),
        headers: _headers,
      );
      return _handleResponse(res) as Map<String, dynamic>;
    } catch (_) {
      return {'configured': false, 'provider': 'twilio'};
    }
  }

  Future<Map<String, dynamic>> startCloudCall({
    required int leadId,
    String? salesPhone,
  }) async {
    final res = await http.post(
      Uri.parse('$baseUrl/api/calls/cloud/dial'),
      headers: _headers,
      body: jsonEncode({
        'lead_id': leadId,
        if (salesPhone != null && salesPhone.trim().isNotEmpty) 'sales_phone': salesPhone.trim(),
      }),
    );
    return _handleResponse(res) as Map<String, dynamic>;
  }
}
