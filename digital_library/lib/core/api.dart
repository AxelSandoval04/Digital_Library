import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

typedef JsonMap = Map<String, dynamic>;

class LibraryApiException implements Exception {
  const LibraryApiException({
    required this.statusCode,
    required this.message,
    this.code,
  });

  final int statusCode;
  final String message;
  final String? code;

  @override
  String toString() => message;
}

class LibraryUser {
  const LibraryUser({
    required this.id,
    required this.fullName,
    required this.email,
    required this.role,
  });

  final int id;
  final String fullName;
  final String email;
  final String role;

  bool get isAdministrator => role == 'administrator';

  factory LibraryUser.fromJson(JsonMap json) => LibraryUser(
    id: _asInt(json['id']),
    fullName: json['fullName'] as String? ?? 'Library user',
    email: json['email'] as String? ?? '',
    role: json['role'] as String? ?? 'student',
  );
}

class LibraryBook {
  const LibraryBook({
    required this.id,
    required this.title,
    required this.author,
    required this.copies,
    this.availableCopies,
    this.isbn,
    this.description,
    this.coverUrl,
    this.externalKey,
  });

  final int id;
  final String title;
  final String author;
  final int copies;
  final int? availableCopies;
  final String? isbn;
  final String? description;
  final String? coverUrl;
  final String? externalKey;

  factory LibraryBook.fromJson(JsonMap json) => LibraryBook(
    id: _asInt(json['id']),
    title: json['title'] as String? ?? 'Untitled',
    author: json['author'] as String? ?? 'Unknown author',
    copies: _asInt(json['copies']),
    availableCopies: json['availableCopies'] == null
        ? null
        : _asInt(json['availableCopies']),
    isbn: json['isbn'] as String?,
    description: json['description'] as String?,
    coverUrl: json['coverUrl'] as String?,
    externalKey: json['externalKey'] as String?,
  );
}

class ExternalBook {
  const ExternalBook({
    required this.externalKey,
    required this.title,
    required this.author,
    this.coverUrl,
  });

  final String externalKey;
  final String title;
  final String author;
  final String? coverUrl;

  factory ExternalBook.fromJson(JsonMap json) => ExternalBook(
    externalKey: json['externalKey'] as String,
    title: json['title'] as String,
    author: json['author'] as String? ?? 'Unknown author',
    coverUrl: json['coverUrl'] as String?,
  );
}

class LibraryLoan {
  const LibraryLoan({
    required this.id,
    required this.userId,
    required this.bookId,
    required this.status,
    this.requestedAt,
    this.dueAt,
    this.returnedAt,
    this.book,
    this.user,
  });

  final int id;
  final int userId;
  final int bookId;
  final String status;
  final String? requestedAt;
  final String? dueAt;
  final String? returnedAt;
  final LibraryBook? book;
  final LibraryUser? user;

  factory LibraryLoan.fromJson(JsonMap json) => LibraryLoan(
    id: _asInt(json['id']),
    userId: _asInt(json['userId']),
    bookId: _asInt(json['bookId']),
    status: json['status'] as String? ?? 'pending',
    requestedAt: json['requestedAt'] as String?,
    dueAt: json['dueAt'] as String?,
    returnedAt: json['returnedAt'] as String?,
    book: json['book'] is Map<String, dynamic>
        ? LibraryBook.fromJson(json['book'] as JsonMap)
        : null,
    user: json['user'] is Map<String, dynamic>
        ? LibraryUser.fromJson(json['user'] as JsonMap)
        : null,
  );
}

class LibraryDashboard {
  const LibraryDashboard({
    required this.books,
    required this.users,
    required this.pendingLoans,
    required this.activeLoans,
  });

  final int books;
  final int users;
  final int pendingLoans;
  final int activeLoans;

  factory LibraryDashboard.fromJson(JsonMap json) => LibraryDashboard(
    books: _asInt(json['books']),
    users: _asInt(json['users']),
    pendingLoans: _asInt(json['pendingLoans']),
    activeLoans: _asInt(json['activeLoans']),
  );
}

class LibraryApi {
  LibraryApi({http.Client? client, String? baseUrl})
    : _client = client ?? http.Client(),
      _ownsClient = client == null,
      baseUrl = (baseUrl ?? defaultBaseUrl).replaceFirst(RegExp(r'/$'), '');

  static String get defaultBaseUrl {
    if (kIsWeb) return 'http://localhost:3333/api';
    if (defaultTargetPlatform == TargetPlatform.android) {
      return 'http://10.0.2.2:3333/api';
    }
    return 'http://localhost:3333/api';
  }

  final http.Client _client;
  final bool _ownsClient;
  final String baseUrl;
  String? _token;

  String? get token => _token;

  Future<LibraryUser> login(String email, String password) {
    return _authenticate('/auth/login', {
      'email': email,
      'password': password,
    }, 'sign-in');
  }

  Future<LibraryUser> register(String fullName, String email, String password) {
    return _authenticate('/auth/register', {
      'fullName': fullName,
      'email': email,
      'password': password,
    }, 'registration');
  }

  Future<LibraryUser> _authenticate(
    String path,
    JsonMap body,
    String action,
  ) async {
    final json = await _request('POST', path, body: body, authenticated: false);
    final token = json['token'];
    final userJson = json['user'];
    if (token is! String ||
        token.isEmpty ||
        userJson is! Map<String, dynamic>) {
      throw const LibraryApiException(
        statusCode: 502,
        code: 'INVALID_RESPONSE',
        message: 'The server returned an invalid authentication response.',
      );
    }
    _token = token;
    return LibraryUser.fromJson(userJson);
  }

  Future<void> logout() async {
    await _request('POST', '/auth/logout');
    _token = null;
  }

  Future<LibraryUser> currentUser() async {
    final json = await _request('GET', '/users/me');
    return LibraryUser.fromJson(json['user'] as JsonMap);
  }

  Future<List<LibraryBook>> books() async {
    final json = await _request('GET', '/books');
    return _list(json['data']).map(LibraryBook.fromJson).toList();
  }

  Future<LibraryBook> book(int id) async {
    final json = await _request('GET', '/books/$id');
    return LibraryBook.fromJson(json['data'] as JsonMap);
  }

  Future<LibraryBook> createBook(JsonMap values) async {
    final json = await _request('POST', '/books', body: values);
    return LibraryBook.fromJson(json['data'] as JsonMap);
  }

  Future<LibraryBook> updateBook(int id, JsonMap values) async {
    final json = await _request('PATCH', '/books/$id', body: values);
    return LibraryBook.fromJson(json['data'] as JsonMap);
  }

  Future<List<LibraryUser>> users() async {
    final json = await _request('GET', '/users');
    return _list(json['data']).map(LibraryUser.fromJson).toList();
  }

  Future<LibraryDashboard> dashboard() async {
    final json = await _request('GET', '/dashboard');
    return LibraryDashboard.fromJson(json['data'] as JsonMap);
  }

  Future<List<ExternalBook>> searchExternalBooks(String query) async {
    final uri = Uri.parse('$baseUrl/external-books/search')
        .replace(queryParameters: {'q': query});
    final json = await _requestUri('GET', uri);
    return _list(json['data']).map(ExternalBook.fromJson).toList();
  }

  Future<LibraryBook> importBook(String externalKey, {int copies = 1}) async {
    final json = await _request(
      'POST',
      '/books/import',
      body: {'externalKey': externalKey, 'copies': copies},
    );
    return LibraryBook.fromJson(json['data'] as JsonMap);
  }

  Future<LibraryLoan> requestLoan(int bookId) async {
    final json = await _request('POST', '/loans', body: {'bookId': bookId});
    return LibraryLoan.fromJson(json['data'] as JsonMap);
  }

  Future<List<LibraryLoan>> myLoans() async {
    final json = await _request('GET', '/loans/me');
    return _list(json['data']).map(LibraryLoan.fromJson).toList();
  }

  Future<List<LibraryLoan>> allLoans() async {
    final json = await _request('GET', '/loans');
    return _list(json['data']).map(LibraryLoan.fromJson).toList();
  }

  Future<LibraryLoan> approveLoan(int loanId) =>
      _loanAction('PATCH', '/loans/$loanId/approve');

  Future<LibraryLoan> rejectLoan(int loanId) =>
      _loanAction('PATCH', '/loans/$loanId/reject');

  Future<LibraryLoan> returnLoan(int loanId) =>
      _loanAction('POST', '/loans/$loanId/return');

  Future<LibraryLoan> _loanAction(String method, String path) async {
    final json = await _request(method, path);
    return LibraryLoan.fromJson(json['data'] as JsonMap);
  }

  Future<JsonMap> _request(
    String method,
    String path, {
    JsonMap? body,
    bool authenticated = true,
  }) {
    return _requestUri(
      method,
      Uri.parse('$baseUrl$path'),
      body: body,
      authenticated: authenticated,
    );
  }

  Future<JsonMap> _requestUri(
    String method,
    Uri uri, {
    JsonMap? body,
    bool authenticated = true,
  }) async {
    final headers = <String, String>{'Accept': 'application/json'};
    if (body != null) headers['Content-Type'] = 'application/json';
    if (authenticated && _token != null) {
      headers['Authorization'] = 'Bearer $_token';
    }

    try {
      final request = http.Request(method, uri)..headers.addAll(headers);
      if (body != null) request.body = jsonEncode(body);
      final response = await http.Response.fromStream(
        await _client.send(request),
      ).timeout(const Duration(seconds: 12));
      final decoded = response.body.isEmpty
          ? <String, dynamic>{}
          : jsonDecode(response.body);
      if (decoded is! Map<String, dynamic>) {
        throw const LibraryApiException(
          statusCode: 502,
          code: 'INVALID_RESPONSE',
          message: 'The server returned an invalid response.',
        );
      }

      if (response.statusCode < 200 || response.statusCode >= 300) {
        final error = decoded['error'];
        final errorMap = error is Map<String, dynamic>
            ? error
            : const <String, dynamic>{};
        final validationErrors = decoded['errors'];
        final firstValidationError =
            validationErrors is List && validationErrors.isNotEmpty
            ? validationErrors.first
            : null;
        final validationMessage = firstValidationError is Map<String, dynamic>
            ? firstValidationError['message'] as String?
            : null;
        throw LibraryApiException(
          statusCode: response.statusCode,
          code: errorMap['code'] as String?,
          message:
              errorMap['message'] as String? ??
              validationMessage ??
              decoded['message'] as String? ??
              'Request failed (${response.statusCode}).',
        );
      }
      return decoded;
    } on LibraryApiException {
      rethrow;
    } on FormatException {
      throw const LibraryApiException(
        statusCode: 502,
        code: 'INVALID_RESPONSE',
        message: 'The server returned invalid JSON.',
      );
    } on http.ClientException {
      throw const LibraryApiException(
        statusCode: 0,
        code: 'NETWORK_ERROR',
        message: 'Cannot reach the library server. Check your connection and try again.',
      );
    } on TimeoutException {
      throw const LibraryApiException(
        statusCode: 0,
        code: 'TIMEOUT',
        message: 'The server took too long to respond. Please try again.',
      );
    }
  }

  void close() {
    if (_ownsClient) _client.close();
  }
}

List<JsonMap> _list(Object? value) {
  if (value is! List || value.any((item) => item is! Map<String, dynamic>)) {
    throw const LibraryApiException(
      statusCode: 502,
      code: 'INVALID_RESPONSE',
      message: 'The server returned an invalid list.',
    );
  }
  return value.cast<JsonMap>();
}

int _asInt(Object? value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  return int.tryParse('$value') ?? 0;
}
