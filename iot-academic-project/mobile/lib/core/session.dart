import 'package:flutter/foundation.dart';

class AppSession extends ChangeNotifier {
  String? _token;

  String? get token => _token;

  bool get isAuthenticated => _token != null && _token!.isNotEmpty;

  void signIn(String token) {
    _token = token;
    notifyListeners();
  }

  void signOut() {
    _token = null;
    notifyListeners();
  }
}
