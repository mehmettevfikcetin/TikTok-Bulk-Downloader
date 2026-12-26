import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tiktok_indirici/core/services/update_service.dart';
import 'package:tiktok_indirici/features/common/app_update.dart';
import 'package:tiktok_indirici/l10n/app_localizations.dart';

class _Updates extends ChangeNotifier implements AppUpdates {
  /// What looking for a new version comes to.
  bool? found = false;
  final List<String> calls = [];

  @override
  AppRelease? release;
  @override
  UpdateStage stage = UpdateStage.none;
  @override
  UpdateProblem? problem;
  @override
  double progress = 0;

  void show(UpdateStage stage, {double progress = 0, UpdateProblem? problem}) {
    release = AppRelease(
      version: '1.3.0',
      page: Uri.parse('https://example.org/v1.3.0'),
      setup: Uri.parse('https://example.org/setup.exe'),
      size: 32084597,
    );
    this.stage = stage;
    this.progress = progress;
    this.problem = problem;
    notifyListeners();
  }

  @override
  Future<bool?> check() async {
    calls.add('check');
    if (found == true) show(UpdateStage.available);
    return found;
  }

  @override
  Future<void> update() async => calls.add('update');
  @override
  void cancel() => calls.add('cancel');
  @override
  void onResumed() {}
}

void main() {
  late _Updates updates;

  setUp(() => updates = _Updates());

  Future<void> pump(WidgetTester tester, Widget child) => tester.pumpWidget(
        MaterialApp(
          locale: const Locale('tr'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          home: Scaffold(body: ListView(children: [child])),
        ),
      );

  group('the banner', () {
    Future<void> pumpBanner(WidgetTester tester) =>
        pump(tester, UpdateBanner(updates: updates));

    testWidgets('is not there without a new version', (tester) async {
      await pumpBanner(tester);

      expect(find.byType(Text), findsNothing);
    });

    testWidgets('one tap updates', (tester) async {
      await pumpBanner(tester);
      updates.show(UpdateStage.available);
      await tester.pump();
      expect(find.text('Sürüm 1.3.0 hazır'), findsOneWidget);
      expect(find.textContaining('31 MB'), findsOneWidget);

      await tester.tap(find.text('Güncelle'));
      await tester.pump();

      expect(updates.calls, ['update']);
    });

    testWidgets('shows how far it is and can stop', (tester) async {
      await pumpBanner(tester);
      updates.show(UpdateStage.downloading, progress: 0.42);
      await tester.pump();
      expect(find.text('Sürüm 1.3.0 iniyor: %42'), findsOneWidget);

      await tester.tap(find.byTooltip('İptal'));

      expect(updates.calls, ['cancel']);
    });

    testWidgets('says what comes when it installs', (tester) async {
      await pumpBanner(tester);
      updates.show(UpdateStage.installing);
      await tester.pump();

      expect(find.textContaining('kendiliğinden açılır'), findsOneWidget);
      expect(find.byType(LinearProgressIndicator), findsOneWidget);
      expect(find.byType(OutlinedButton), findsNothing);
    });

    for (final (problem, text) in [
      (UpdateProblem.download, 'indirilemedi'),
      (UpdateProblem.space, 'yer yok'),
      (UpdateProblem.install, 'Kurulum açılamadı'),
    ]) {
      testWidgets('explains a problem: ${problem.name}', (tester) async {
        await pumpBanner(tester);
        updates.show(UpdateStage.failed, problem: problem);
        await tester.pump();
        expect(find.textContaining(text), findsOneWidget);

        if (problem == UpdateProblem.install) {
          expect(find.text('Sürüm sayfası'), findsOneWidget);
        } else {
          await tester.tap(find.text('Yeniden Dene'));
          await tester.pump();
          expect(updates.calls, ['update']);
        }
      });
    }

    for (final stage in UpdateStage.values.skip(1)) {
      testWidgets('fits a small phone with large text: ${stage.name}',
          (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(424, 520);
        tester.platformDispatcher.textScaleFactorTestValue = 2;
        addTearDown(tester.view.reset);
        addTearDown(tester.platformDispatcher.clearAllTestValues);
        await pumpBanner(tester);
        updates.show(stage, problem: UpdateProblem.install);

        await tester.pump();

        expect(tester.takeException(), isNull);
      });
    }
  });

  group('the settings', () {
    Future<void> tapVersion(WidgetTester tester) async {
      await pump(tester, AppVersionTile(version: '1.2.3', updates: updates));
      await tester.tap(find.textContaining('Sürüm 1.2.3'));
      await tester.pumpAndSettle();
    }

    testWidgets('say so when this is the newest version', (tester) async {
      await tapVersion(tester);

      expect(updates.calls, ['check']);
      expect(find.text('En yeni sürümü kullanıyorsunuz.'), findsOneWidget);
    });

    testWidgets('say so when that cannot be found out', (tester) async {
      updates.found = null;
      await tapVersion(tester);

      expect(find.textContaining('bakılamadı'), findsOneWidget);
    });

    testWidgets('update with one more tap', (tester) async {
      updates.found = true;
      await tapVersion(tester);
      expect(find.byType(SnackBar), findsNothing);

      await tester.tap(find.text('Güncelle'));
      await tester.pump();

      expect(updates.calls, ['check', 'update']);
    });
  });
}
