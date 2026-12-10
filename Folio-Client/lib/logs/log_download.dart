import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';
import 'package:folio/api/api_path.dart';
import 'package:folio/http/api_client.dart';
import 'package:folio/http/api_failure.dart';
import 'package:folio/i18n/folio_i18n.dart';
import 'package:folio/util/app_log.dart';
import 'package:material_ui/material_ui.dart';

var _saving = false;

/// 下载服务端原始日志：系统保存对话框（跨平台，无需存储权限）。
Future<void> downloadServerLogFile(BuildContext context, ApiClient client, String name) async {
  if (_saving) return;
  _saving = true;
  appLog('logs', 'server download start name=$name');
  _toast(context, folioTranslate('images.saving'));
  try {
    final bytes = await _fetchServerLog(client, name);
    appLog('logs', 'server download fetched file=${bytes.fileName} size=${bytes.data.length}');
    final saved = await FilePicker.saveFile(
      dialogTitle: folioTranslate('common.download'),
      fileName: bytes.fileName,
      bytes: bytes.data,
    );
    if (!context.mounted) return;
    if (saved == null) {
      appLog('logs', 'server download cancelled');
      return;
    }
    appLog('logs', 'server download saved $saved');
    _toast(context, folioTranslate('logs.downloadedShort'));
  } on ApiFailure catch (error) {
    appLog('logs', 'server download api fail ${appLogApiFailure(error)}', level: AppLogLevel.error);
    if (!context.mounted) return;
    _toast(context, folioLocalizeMessage(error.message.isEmpty ? 'logs.downloadFailed' : error.message));
  } catch (error, stack) {
    appLog('logs', 'server download fail $error\n$stack', level: AppLogLevel.error);
    if (!context.mounted) return;
    _toast(context, folioTranslate('logs.downloadFailed'));
  } finally {
    _saving = false;
  }
}

/// 下载本地某一天的日志。
Future<void> downloadLocalLogDay(
  BuildContext context, {
  required String date,
  required String text,
}) async {
  if (_saving) return;
  _saving = true;
  final safe = date.replaceAll(RegExp(r'[^0-9A-Za-z._-]'), '_');
  final fileName = 'folio-local-$safe.log';
  appLog('logs', 'local download start date=$date file=$fileName chars=${text.length}');
  _toast(context, folioTranslate('images.saving'));
  try {
    final saved = await FilePicker.saveFile(
      dialogTitle: folioTranslate('common.download'),
      fileName: fileName,
      bytes: Uint8List.fromList(utf8.encode(text)),
    );
    if (!context.mounted) return;
    if (saved == null) {
      appLog('logs', 'local download cancelled');
      return;
    }
    appLog('logs', 'local download saved $saved');
    _toast(context, folioTranslate('logs.downloadedShort'));
  } catch (error, stack) {
    appLog('logs', 'local download fail $error\n$stack', level: AppLogLevel.error);
    if (!context.mounted) return;
    _toast(context, folioTranslate('logs.downloadFailed'));
  } finally {
    _saving = false;
  }
}

class _FetchedLog {
  const _FetchedLog({required this.data, required this.fileName});
  final Uint8List data;
  final String fileName;
}

Future<_FetchedLog> _fetchServerLog(ApiClient client, String name) async {
  final base = client.baseUrl?.replaceAll(RegExp(r'/+$'), '');
  if (base == null || base.isEmpty) throw NoActiveServerError();
  final response = await client.dio.get<List<int>>(
    '$base${ApiPath.logs.download}',
    queryParameters: {'name': name},
    options: Options(
      responseType: ResponseType.bytes,
      validateStatus: (status) => status != null && status < 500,
    ),
  );
  final status = response.statusCode ?? 0;
  appLog('logs', 'server fetch status=$status bytes=${response.data?.length ?? 0}');
  if (status == 401) throw const ApiFailure(message: 'error.unauthorized', statusCode: 401);
  if (status < 200 || status >= 300) {
    throw ApiFailure(message: 'logs.downloadFailed', statusCode: status);
  }
  final data = response.data;
  if (data == null || data.isEmpty) throw const ApiFailure(message: 'logs.downloadFailed');
  final header = response.headers.value('content-disposition') ?? '';
  final matched = RegExp(r'filename="?([^";]+)"?', caseSensitive: false).firstMatch(header);
  final fileName = (matched?.group(1)?.trim().isNotEmpty == true) ? matched!.group(1)!.trim() : name;
  return _FetchedLog(data: Uint8List.fromList(data), fileName: fileName);
}

void _toast(BuildContext context, String message) {
  if (!context.mounted) return;
  final messenger = ScaffoldMessenger.of(context);
  messenger.hideCurrentSnackBar();
  messenger.showSnackBar(SnackBar(content: Text(message)));
}
