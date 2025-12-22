// utils/logger_utils.dart

String _ts() => DateTime.now().toIso8601String();

void logMsg(String tag, String msg) {
  print("[${_ts()}] [$tag] $msg");
}
