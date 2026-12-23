class ApiRes<T> {
  bool error;
  String? message;
  T? data;

  /// Extra context for an error, e.g. the names of tables a failed
  /// install/uninstall left behind.
  List<String> details;

  ApiRes({
    this.error = false,
    this.message,
    this.data,
    this.details = const [],
  });
}
