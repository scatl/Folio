import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:folio/i18n/accept_language.dart';
import 'package:folio/i18n/packs/packs.dart';
import 'package:folio/util/ui_locale.dart';

export 'package:folio/i18n/accept_language.dart' show folioAcceptLanguage;

/// Latest flat pack for call sites without [BuildContext] (e.g. model getters).
Map<String, String> folioMessages = bundledPackForSystem();

final folioI18nProvider = NotifierProvider<FolioI18n, FolioI18nState>(FolioI18n.new);

String folioTranslate(String key, [Map<String, Object?> args = const {}]) {
  var template = folioMessages[key] ?? bundledPackFor(uiLocaleFallback)[key] ?? key;
  for (final entry in args.entries) {
    template = template.replaceAll('{${entry.key}}', '${entry.value ?? ''}');
  }
  return template;
}

String folioLocalizeMessage(String? message, [Map<String, Object?> args = const {}]) {
  if (message == null || message.isEmpty) return '';
  if (!i18nKeyPattern.hasMatch(message)) return message;
  return folioTranslate(message, args);
}

class FolioI18nState {
  const FolioI18nState({
    this.locale = uiLocaleFallback,
    this.preference,
    this.messages = const {},
    this.version,
  });

  final String locale;
  final String? preference;
  final Map<String, String> messages;
  final String? version;

  FolioI18nState copyWith({
    String? locale,
    String? preference,
    bool clearPreference = false,
    Map<String, String>? messages,
    String? version,
  }) {
    return FolioI18nState(
      locale: locale ?? this.locale,
      preference: clearPreference ? preference : (preference ?? this.preference),
      messages: messages ?? this.messages,
      version: version ?? this.version,
    );
  }

  String t(String key, [Map<String, Object?> args = const {}]) {
    var template = messages[key] ?? bundledPackFor(locale)[key] ?? bundledPackFor(uiLocaleFallback)[key] ?? key;
    for (final entry in args.entries) {
      template = template.replaceAll('{${entry.key}}', '${entry.value ?? ''}');
    }
    return template;
  }

  /// Server and client errors may already be a pack key (`error.notFound`)
  /// or a finished sentence. Keys are translated; anything else is shown as-is.
  String localize(String? message, [Map<String, Object?> args = const {}]) {
    if (message == null || message.isEmpty) return '';
    if (!i18nKeyPattern.hasMatch(message)) return message;
    return t(message, args);
  }
}

final i18nKeyPattern = RegExp(r'^[a-z][A-Za-z0-9]*(\.[A-Za-z0-9]+)+$');

FolioI18nState folioI18nOf(BuildContext context) {
  return ProviderScope.containerOf(context).read(folioI18nProvider);
}

String folioT(BuildContext context, String key, [Map<String, Object?> args = const {}]) {
  return folioI18nOf(context).t(key, args);
}

String folioLocalize(BuildContext context, String? message, [Map<String, Object?> args = const {}]) {
  return folioI18nOf(context).localize(message, args);
}

class FolioI18n extends Notifier<FolioI18nState> {
  int _applyGeneration = 0;

  @override
  FolioI18nState build() {
    final locale = systemUiLocale();
    final messages = bundledPackFor(locale);
    folioMessages = messages;
    folioAcceptLanguage = locale;
    return FolioI18nState(locale: locale, messages: messages);
  }

  /// Re-resolve when the device language changes and preference is follow-system.
  void onSystemLocalesChanged() {
    final preference = state.preference;
    if (preference != null && preference.isNotEmpty) return;
    final next = systemUiLocale();
    if (next == state.locale) return;
    // ignore: discarded_futures
    applyPreference(null);
  }

  Future<void> applyPreference(String? preference) async {
    final generation = ++_applyGeneration;
    final locale = effectiveUiLocale(preference);
    final messages = bundledPackFor(locale);
    if (generation != _applyGeneration) return;
    folioMessages = messages;
    folioAcceptLanguage = locale;
    state = state.copyWith(
      preference: preference,
      clearPreference: true,
      locale: locale,
      messages: messages,
    );
  }
}
