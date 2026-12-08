import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:google_sign_in/google_sign_in.dart';

class AuthService {
  AuthService._();

  static final AuthService instance = AuthService._();

  static const String _androidServerClientId =
      '31733584004-d8hfvpgfplk51rmt00upna4tsq6vp6sc.apps.googleusercontent.com';

  Future<void>? _initFuture;

  Future<void> _ensureInitialized() {
    if (kIsWeb) return Future.value();
    return _initFuture ??= GoogleSignIn.instance.initialize(
      serverClientId: _androidServerClientId,
    );
  }

  /// Inicia sesión con Google usando popup en web y flujo nativo en móvil.
  Future<UserCredential?> signInWithGoogle() async {
    final auth = FirebaseAuth.instance;
    if (kIsWeb) {
      final provider = GoogleAuthProvider()
        ..setCustomParameters({'prompt': 'select_account'});
      try {
        return await auth.signInWithPopup(provider);
      } on FirebaseAuthException catch (error) {
        if (error.code == 'popup-closed-by-user' ||
            error.code == 'cancelled-popup-request') {
          return null;
        }
        rethrow;
      }
    }

    await _ensureInitialized();
    try {
      final account = await GoogleSignIn.instance.authenticate();
      final idToken = account.authentication.idToken;
      if (idToken == null || idToken.isEmpty) {
        throw FirebaseAuthException(
          code: 'missing-google-id-token',
          message: 'No se recibió el token de identificación de Google.',
        );
      }
      final credential = GoogleAuthProvider.credential(idToken: idToken);
      return await auth.signInWithCredential(credential);
    } on GoogleSignInException catch (error) {
      if (error.code == GoogleSignInExceptionCode.canceled) {
        return null;
      }
      rethrow;
    }
  }

  /// Cierra sesión en Google (móvil) y en Firebase Auth.
  Future<void> signOut() async {
    if (!kIsWeb) {
      await _ensureInitialized();
      await GoogleSignIn.instance.signOut();
    }
    await FirebaseAuth.instance.signOut();
  }
}
