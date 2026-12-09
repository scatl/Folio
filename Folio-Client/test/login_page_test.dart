import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:folio/http/api_client.dart';
import 'package:folio/login/login_page.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('login starts on the server field with a flowing background', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final api = _ProbeApi();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          apiClientProvider.overrideWith((ref) {
            ref.onDispose(api.close);
            return api;
          }),
        ],
        child: MaterialApp(
          builder: (context, child) {
            return MediaQuery(
              data: MediaQuery.of(context).copyWith(disableAnimations: true),
              child: child ?? const SizedBox.shrink(),
            );
          },
          home: const LoginPage(),
        ),
      ),
    );
    await tester.pump();

    expect(tester.takeException(), isNull);
    expect(find.text('Folio'), findsOneWidget);
    expect(find.byType(TextField), findsOneWidget);
    expect(find.byIcon(Icons.arrow_forward_rounded), findsOneWidget);
    expect(find.text('Enter library'), findsNothing);
    expect(find.text('Username'), findsNothing);
    expect(find.byIcon(Icons.arrow_back_rounded), findsNothing);

    final fieldBefore = tester.getRect(find.byType(TextField));
    final arrowBefore = tester.getRect(find.bySemanticsLabel('Continue'));
    await tester.tap(find.byIcon(Icons.arrow_forward_rounded));
    await tester.pump();
    await tester.pump();
    final note = tester.getRect(find.text('Enter the server address'));
    expect(tester.getRect(find.byType(TextField)), fieldBefore);
    expect(tester.getRect(find.bySemanticsLabel('Continue')), arrowBefore);
    expect(note.top, greaterThan(fieldBefore.bottom));
    expect(note.bottom, lessThan(arrowBefore.top));
    expect(find.text('Username'), findsNothing);
    expect(find.byIcon(Icons.arrow_forward_rounded), findsOneWidget);

    await tester.enterText(find.byType(TextField), '192.168.1.8:32700');
    await tester.tap(find.byIcon(Icons.arrow_forward_rounded));
    await tester.pump();
    expect(find.text('Username'), findsNothing);
    expect(find.byIcon(Icons.arrow_forward_rounded), findsOneWidget);
    expect(find.bySemanticsLabel('Connecting'), findsOneWidget);

    api.succeed();
    await tester.pump();
    expect(find.text('Username'), findsOneWidget);
    expect(find.text('Enter library'), findsOneWidget);
    expect(find.text('192.168.1.8:32700'), findsOneWidget);
    expect(find.byIcon(Icons.arrow_forward_rounded), findsNothing);
    expect(find.byIcon(Icons.arrow_back_rounded), findsOneWidget);
    expect(find.byType(TextField), findsNWidgets(2));
    expect(find.text('Enter the server address'), findsNothing);
    expect(tester.takeException(), isNull);

    await tester.tap(find.byIcon(Icons.arrow_back_rounded));
    await tester.pump();
    expect(find.byIcon(Icons.arrow_forward_rounded), findsOneWidget);
    expect(find.byIcon(Icons.arrow_back_rounded), findsNothing);
    expect(find.text('Username'), findsNothing);
    expect(find.byType(TextField), findsOneWidget);

    await tester.tap(find.byIcon(Icons.arrow_forward_rounded));
    await tester.pump();
    await tester.pump();
    await tester.showKeyboard(find.byType(TextField).first);
    tester.view.viewInsets = const FakeViewPadding(bottom: 320);
    await tester.pump();
    expect(
      tester.widget<EditableText>(find.byType(EditableText).first).focusNode.hasFocus,
      isTrue,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('password reveal animates across the characters', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          apiClientProvider.overrideWith((ref) {
            final api = _ProbeApi(immediate: true);
            ref.onDispose(api.close);
            return api;
          }),
        ],
        child: const MaterialApp(home: LoginPage()),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1200));

    await tester.enterText(find.byType(TextField), '192.168.1.8:32700');
    await tester.tap(find.byIcon(Icons.arrow_forward_rounded));
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1000));
    expect(find.text('用户名'), findsOneWidget);

    await tester.enterText(find.byType(TextField).at(1), 'folio-pass');
    await tester.pump();
    await tester.tap(find.text('显示'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('隐藏'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('隐藏'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('显示'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

class _ProbeApi extends ApiClient {
  _ProbeApi({this.immediate = false});

  final bool immediate;
  final _gate = Completer<List<String>>();

  void succeed() {
    if (!_gate.isCompleted) _gate.complete(const []);
  }

  @override
  Future<T> getWithConfig<T>({
    required ServerConnection config,
    required String apiPath,
    Map<String, dynamic>? queryParameters,
    Options? options,
    CancelToken? cancelToken,
    T Function(dynamic data)? parser,
  }) async {
    final urls = immediate ? const <String>[] : await _gate.future;
    if (parser == null) return urls as T;
    return parser(urls);
  }
}
