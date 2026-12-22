// ignore: depend_on_referenced_packages
import 'package:web/web.dart' as web;

void forceWebReload() {
  final uri = Uri.base.replace(
    queryParameters: {
      ...Uri.base.queryParameters,
      'v': DateTime.now().millisecondsSinceEpoch.toString(),
    },
  );
  web.window.location.replace(uri.toString());
}
