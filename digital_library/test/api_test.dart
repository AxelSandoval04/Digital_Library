import 'dart:convert';

import 'package:digital_library/core/api.dart';
import 'package:digital_library/main.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  group('LibraryApi', () {
    test(
      'registers a student, stores the returned token, and parses the profile',
      () async {
        http.Request? sentRequest;
        final client = MockClient((request) async {
          sentRequest = request;
          return http.Response(
            jsonEncode({
              'token': 'new-student-token',
              'user': {
                'id': 12,
                'fullName': 'New Student',
                'email': 'new.student@library.test',
                'role': 'student',
              },
            }),
            201,
          );
        });
        final api = LibraryApi(client: client);

        final user = await api.register(
          'New Student',
          'new.student@library.test',
          'SecurePass123!',
        );

        expect(sentRequest?.url.path, '/api/auth/register');
        expect(jsonDecode(sentRequest!.body)['fullName'], 'New Student');
        expect(user.role, 'student');
        expect(api.token, 'new-student-token');
        client.close();
      },
    );

    test('login stores bearer token and parses the user profile', () async {
      http.Request? sentRequest;
      final client = MockClient((request) async {
        sentRequest = request;
        return http.Response(
          jsonEncode({
            'token': 'opaque-access-token',
            'user': {
              'id': 7,
              'fullName': 'Demo Student',
              'email': 'student@library.test',
              'role': 'student',
            },
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      });
      final api = LibraryApi(
        client: client,
        baseUrl: 'http://localhost:3333/api',
      );

      final user = await api.login('student@library.test', 'DemoStudent123!');

      expect(user.fullName, 'Demo Student');
      expect(user.role, 'student');
      expect(api.token, 'opaque-access-token');
      expect(sentRequest?.url.path, '/api/auth/login');
      expect(jsonDecode(sentRequest!.body)['email'], 'student@library.test');
      client.close();
    });

    test(
      'logout invalidates the server session and clears the in-memory token',
      () async {
        final requests = <http.Request>[];
        final client = MockClient((request) async {
          requests.add(request);
          if (request.url.path.endsWith('/auth/login')) {
            return http.Response(
              jsonEncode({
                'token': 'logout-token',
                'user': {
                  'id': 8,
                  'fullName': 'Logout Student',
                  'email': 'logout@library.test',
                  'role': 'student',
                },
              }),
              200,
            );
          }
          return http.Response(
            jsonEncode({'message': 'Logged out successfully.'}),
            200,
          );
        });
        final api = LibraryApi(client: client);
        await api.login('logout@library.test', 'password');

        await api.logout();

        expect(requests.last.url.path, '/api/auth/logout');
        expect(requests.last.headers['Authorization'], 'Bearer logout-token');
        expect(api.token, isNull);
        client.close();
      },
    );

    test('sends authenticated catalog and loan requests', () async {
      final requests = <http.Request>[];
      final client = MockClient((request) async {
        requests.add(request);
        if (request.url.path.endsWith('/auth/login')) {
          return http.Response(
            jsonEncode({
              'token': 'test-token',
              'user': {
                'id': 7,
                'fullName': 'Demo Student',
                'email': 'student@library.test',
                'role': 'student',
              },
            }),
            200,
          );
        }
        final body = request.url.path.endsWith('/books')
            ? {
                'data': [
                  {
                    'id': 2,
                    'title': 'The Hobbit',
                    'author': 'J. R. R. Tolkien',
                    'copies': 3,
                  },
                ],
              }
            : {
                'data': [
                  {'id': 4, 'userId': 7, 'bookId': 2, 'status': 'pending'},
                ],
              };
        return http.Response(jsonEncode(body), 200);
      });
      final api = LibraryApi(client: client);
      await api.login('student@library.test', 'password');

      final books = await api.books();
      final loans = await api.myLoans();

      expect(books.single.title, 'The Hobbit');
      expect(loans.single.status, 'pending');
      expect(requests[1].headers['Authorization'], 'Bearer test-token');
      expect(requests[2].url.path, '/api/loans/me');
      client.close();
    });

    test(
      'supports administrator catalog, dashboard, and user requests',
      () async {
        final requests = <http.Request>[];
        final client = MockClient((request) async {
          requests.add(request);
          if (request.url.path.endsWith('/auth/login')) {
            return http.Response(
              jsonEncode({
                'token': 'admin-token',
                'user': {
                  'id': 1,
                  'fullName': 'Library Administrator',
                  'email': 'admin@library.test',
                  'role': 'administrator',
                },
              }),
              200,
            );
          }
          if (request.url.path.endsWith('/users')) {
            return http.Response(
              jsonEncode({
                'data': [
                  {
                    'id': 7,
                    'fullName': 'Student',
                    'email': 'student@library.test',
                    'role': 'student',
                  },
                ],
              }),
              200,
            );
          }
          if (request.url.path.endsWith('/dashboard')) {
            return http.Response(
              jsonEncode({
                'data': {
                  'books': 4,
                  'users': 3,
                  'pendingLoans': 1,
                  'activeLoans': 2,
                },
              }),
              200,
            );
          }
          return http.Response(
            jsonEncode({
              'data': {
                'id': 2,
                'title': 'The Hobbit',
                'author': 'J. R. R. Tolkien',
                'copies': 3,
                'availableCopies': 2,
              },
            }),
            request.method == 'POST' ? 201 : 200,
          );
        });
        final api = LibraryApi(client: client);
        await api.login('admin@library.test', 'DemoAdmin123!');

        final created = await api.createBook({
          'title': 'The Hobbit',
          'author': 'J. R. R. Tolkien',
          'copies': 3,
        });
        final updated = await api.updateBook(2, {'copies': 4});
        final users = await api.users();
        final dashboard = await api.dashboard();

        expect(created.availableCopies, 2);
        expect(updated.copies, 3);
        expect(users.single.email, 'student@library.test');
        expect(dashboard.pendingLoans, 1);
        expect(requests[1].method, 'POST');
        expect(requests[1].url.path, '/api/books');
        expect(requests[2].method, 'PATCH');
        expect(requests[2].url.path, '/api/books/2');
        expect(requests[3].url.path, '/api/users');
        expect(requests[4].url.path, '/api/dashboard');
        expect(
          requests
              .skip(1)
              .every(
                (request) =>
                    request.headers['Authorization'] == 'Bearer admin-token',
              ),
          isTrue,
        );
        client.close();
      },
    );

    test('maps server conflict to a useful API error', () async {
      final client = MockClient((request) async {
        if (request.url.path.endsWith('/auth/login')) {
          return http.Response(
            jsonEncode({
              'token': 'test-token',
              'user': {
                'id': 1,
                'fullName': 'Student',
                'email': 'student@library.test',
                'role': 'student',
              },
            }),
            200,
          );
        }
        return http.Response(
          jsonEncode({
            'error': {
              'code': 'CONFLICT',
              'message': 'No copies are currently available.',
            },
          }),
          409,
        );
      });
      final api = LibraryApi(client: client);
      await api.login('student@library.test', 'password');
      await expectLater(
        api.requestLoan(2),
        throwsA(
          isA<LibraryApiException>()
              .having((error) => error.statusCode, 'statusCode', 409)
              .having(
                (error) => error.message,
                'message',
                'No copies are currently available.',
              ),
        ),
      );
      client.close();
    });

    test('searches normalized Open Library metadata', () async {
      final client = MockClient((request) async {
        expect(request.url.path, '/api/external-books/search');
        expect(request.url.queryParameters['q'], 'the hobbit');
        return http.Response(
          jsonEncode({
            'data': [
              {
                'externalKey': '/works/OL27448W',
                'title': 'The Hobbit',
                'author': 'J. R. R. Tolkien',
                'coverUrl': 'https://covers.openlibrary.org/b/id/123-M.jpg',
              },
            ],
          }),
          200,
        );
      });
      final api = LibraryApi(client: client);
      final books = await api.searchExternalBooks('the hobbit');

      expect(books.single.title, 'The Hobbit');
      expect(books.single.author, 'J. R. R. Tolkien');
      client.close();
    });
  });

  testWidgets('shows login error returned by the API', (tester) async {
    final client = MockClient(
      (_) async => http.Response(
        jsonEncode({
          'error': {
            'code': 'INVALID_CREDENTIALS',
            'message': 'Invalid email or password.',
          },
        }),
        401,
      ),
    );
    final api = LibraryApi(client: client);
    await tester.pumpWidget(DigitalLibraryApp(api: api));
    await tester.enterText(
      find.byKey(const Key('login-email')),
      'student@library.test',
    );
    await tester.enterText(find.byKey(const Key('login-password')), 'wrong');
    await tester.tap(find.text('Sign in'));
    await tester.pumpAndSettle();

    expect(find.text('Invalid email or password.'), findsOneWidget);
    client.close();
  });

  testWidgets('creates an account from the registration form', (tester) async {
    final requests = <http.Request>[];
    final client = MockClient((request) async {
      requests.add(request);
      if (request.url.path.endsWith('/auth/register')) {
        return http.Response(
          jsonEncode({
            'token': 'registered-token',
            'user': {
              'id': 14,
              'fullName': 'New Student',
              'email': 'new.student@library.test',
              'role': 'student',
            },
          }),
          201,
        );
      }
      if (request.url.path.endsWith('/books')) {
        return http.Response(jsonEncode({'data': []}), 200);
      }
      return http.Response('{}', 200);
    });
    final api = LibraryApi(client: client);
    await tester.pumpWidget(DigitalLibraryApp(api: api));
    await tester.tap(find.byKey(const Key('auth-mode-toggle')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('register-name')),
      'New Student',
    );
    await tester.enterText(
      find.byKey(const Key('login-email')),
      'new.student@library.test',
    );
    await tester.enterText(
      find.byKey(const Key('login-password')),
      'SecurePass123!',
    );
    await tester.tap(find.byKey(const Key('auth-submit')));
    await tester.pumpAndSettle();

    expect(requests.first.url.path, '/api/auth/register');
    expect(api.token, 'registered-token');
    expect(find.text('No books in the local catalog yet.'), findsOneWidget);
    client.close();
  });
}
