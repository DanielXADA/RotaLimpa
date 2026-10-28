import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:coleta_gps/services/driver_badge_document.dart';
import 'package:coleta_gps/models/saved_driver_access.dart';
import 'package:coleta_gps/core/platform/driver_badge_printer.dart';

const credential = SavedDriverAccess(
  uid: 'fixture-only',
  id: 'RL-AABBCCDDEEFF',
  password: 'TEST2345',
  email: 'rl-aabbccddeeff@motoristas.rotalimpa.internal',
  version: 2,
);
void main() {
  setUpAll(() async {
    if (!const bool.fromEnvironment('CAPTURE_DRIVER_BADGE')) return;
    final file = File('build/driver-badge-preview/badge.html');
    await file.parent.create(recursive: true);
    await file.writeAsString(
      buildDriverBadgeHtml(name: 'Motorista Demonstração', access: credential),
    );
  });
  test(
    'crachá contém campos necessários e QR vetorial sem identificadores privados',
    () {
      final html = buildDriverBadgeHtml(
        name: 'Motorista Demonstração',
        access: credential,
      );
      expect(html, contains('Motorista Demonstração'));
      expect(html, contains(credential.id));
      expect(html, contains(credential.password));
      expect(html, contains('<svg'));
      expect(html, contains('fill="black"'));
      expect(html, contains('size: A4 portrait'));
      expect(html, contains('width: 70mm'));
      expect(html, isNot(contains(credential.uid)));
      expect(html, isNot(contains(credential.email)));
      expect(html, isNot(contains('src="http')));
      expect(html, isNot(contains('href="http')));
      expect(html, isNot(contains('<script')));
    },
  );
  test(
    'nome é texto escapado, sem conteúdo executável ou solicitação externa',
    () {
      final html = buildDriverBadgeHtml(
        name: 'João <img src=x onerror=alert(1)> & Silva',
        access: credential,
      );
      expect(
        html,
        contains('João &lt;img src=x onerror=alert(1)&gt; &amp; Silva'),
      );
      expect(html, isNot(contains('<img')));
      expect(html, isNot(contains('<script')));
    },
  );
  test('renovação pendente e dados inválidos não produzem crachá', () {
    expect(
      () => buildDriverBadgeHtml(
        name: 'Motorista',
        access: const SavedDriverAccess(
          uid: 'x',
          id: 'RL-AABBCCDDEEFF',
          password: 'TEST2345',
          email: 'rl-aabbccddeeff@motoristas.rotalimpa.internal',
          version: 1,
          pending: PendingDriverAccess(
            operation: 'op',
            id: 'RL-112233445566',
            password: 'WXYZ6789',
          ),
        ),
      ),
      throwsStateError,
    );
    expect(
      () => buildDriverBadgeHtml(
        name: 'Motorista',
        access: const SavedDriverAccess(
          uid: 'x',
          id: 'INVALID',
          password: 'secret',
          email: 'x',
          version: 1,
        ),
      ),
      throwsFormatException,
    );
  });
  test('plataforma nativa não promete impressão web indisponível', () async {
    final printer = createDriverBadgePrinter();
    expect(printer.supported, isFalse);
    await expectLater(printer.printHtml('documento'), throwsUnsupportedError);
  });
}
