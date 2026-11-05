import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class CitizenNotice {
  const CitizenNotice({
    required this.id,
    required this.stage,
    required this.at,
    required this.line,
    this.read = false,
  });
  final String id, stage, line;
  final DateTime at;
  final bool read;
  String get title => switch (stage) {
    'started' => 'A coleta começou',
    'approaching' => 'O caminhão está se aproximando',
    'imminent' => 'Prepare seu lixo',
    'passed' => 'O caminhão já passou',
    _ => 'Aviso da coleta',
  };
  String get message => switch (stage) {
    'started' => 'O caminhão iniciou o percurso que atende seu ponto.',
    'approaching' =>
      'Consulte o atendimento atual para acompanhar a aproximação.',
    'imminent' => 'Deixe seu descarte no ponto combinado.',
    'passed' => 'Conte como foi a coleta no seu ponto pelo atendimento atual.',
    _ => 'Confira a situação atual da sua coleta.',
  };
  Map<String, dynamic> toMap() => {
    'id': id,
    'stage': stage,
    'at': at.toUtc().toIso8601String(),
    'line': line,
    'read': read,
  };
}

/// Device preferences and notices observed by this app. No GPS or credentials.
/// It is not a push-delivery receipt nor a substitute for the server calendar.
class CitizenExperienceStore extends ChangeNotifier {
  CitizenExperienceStore();
  static final instance = CitizenExperienceStore();
  SharedPreferences? _prefs;
  String? _uid;
  Future<void> _ready = Future.value();
  Future<void> _writes = Future.value();
  List<CitizenNotice> _notices = [];
  final Set<String> _muted = {};
  ThemeMode mode = ThemeMode.system;
  bool highContrast = false;
  double fontScale = 1;
  String? get uid => _uid;
  List<CitizenNotice> get notices => List.unmodifiable(_notices);
  int get unread => _notices.where((n) => !n.read).length;
  bool enabled(String stage) => !_muted.contains(stage);
  Future<void> bind(String? uid) {
    _uid = uid;
    _notices = [];
    _muted.clear();
    _ready = _load(uid);
    notifyListeners();
    return _ready;
  }

  Future<void> _load(String? uid) async {
    await _writes.catchError((_) {});
    final prefs = await SharedPreferences.getInstance();
    if (_uid != uid) return;
    _prefs = prefs;
    final theme = prefs.getString('citizen.theme');
    mode = ThemeMode.values.firstWhere(
      (m) => m.name == theme,
      orElse: () => ThemeMode.system,
    );
    highContrast = prefs.getBool('citizen.contrast') ?? false;
    fontScale = (prefs.getDouble('citizen.font') ?? 1).clamp(1, 1.5);
    if (uid != null) {
      _muted.addAll(prefs.getStringList('citizen.$uid.muted') ?? []);
      try {
        final raw = jsonDecode(prefs.getString('citizen.$uid.notices') ?? '[]');
        if (raw is List) {
          _notices = raw
              .whereType<Map>()
              .map(
                (m) => CitizenNotice(
                  id: m['id'] as String,
                  stage: m['stage'] as String,
                  at: DateTime.parse(m['at'] as String),
                  line: m['line'] as String,
                  read: m['read'] == true,
                ),
              )
              .where((n) => DateTime.now().difference(n.at).inDays < 30)
              .take(100)
              .toList();
        }
      } catch (_) {
        _notices = [];
      }
    }
    notifyListeners();
  }

  Future<void> record({
    required String uid,
    required String id,
    required String stage,
    required String line,
    DateTime? at,
  }) async {
    await _ready;
    if (_uid != uid || _notices.any((n) => n.id == id)) return;
    _notices.insert(
      0,
      CitizenNotice(id: id, stage: stage, at: at ?? DateTime.now(), line: line),
    );
    if (_notices.length > 100) _notices.removeRange(100, _notices.length);
    notifyListeners();
    await _persistNotices(uid);
  }

  Future<void> markRead([String? id]) async {
    await _ready;
    final uid = _uid;
    if (uid == null) return;
    _notices = [
      for (final n in _notices)
        CitizenNotice(
          id: n.id,
          stage: n.stage,
          at: n.at,
          line: n.line,
          read: n.read || id == null || n.id == id,
        ),
    ];
    notifyListeners();
    await _persistNotices(uid);
  }

  Future<void> _persistNotices(String uid) {
    final json = jsonEncode(_notices.map((n) => n.toMap()).toList());
    _writes = _writes.catchError((_) {}).then((_) async {
      await _prefs?.setString('citizen.$uid.notices', json);
    });
    return _writes;
  }

  Future<void> setNoticeEnabled(String stage, bool enabled) async {
    await _ready;
    final uid = _uid;
    if (uid == null) return;
    if (enabled) {
      _muted.remove(stage);
    } else {
      _muted.add(stage);
    }
    notifyListeners();
    await _prefs?.setStringList('citizen.$uid.muted', _muted.toList());
  }

  Future<void> appearance({
    ThemeMode? theme,
    bool? contrast,
    double? scale,
  }) async {
    await _ready;
    mode = theme ?? mode;
    highContrast = contrast ?? highContrast;
    fontScale = (scale ?? fontScale).clamp(1, 1.5);
    notifyListeners();
    await _prefs?.setString('citizen.theme', mode.name);
    await _prefs?.setBool('citizen.contrast', highContrast);
    await _prefs?.setDouble('citizen.font', fontScale);
  }
}
