import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/models.dart';
import '../services/supabase_service.dart';

class SessionController extends ChangeNotifier {
  SessionController(this._client, this._service) {
    _authSubscription = _client.auth.onAuthStateChange.listen((data) {
      final event = data.event;
      if (event == AuthChangeEvent.signedOut) {
        _estabelecimento = null;
        _errorMessage = null;
        _isLoading = false;
        notifyListeners();
      } else if (event == AuthChangeEvent.signedIn ||
          event == AuthChangeEvent.initialSession ||
          event == AuthChangeEvent.tokenRefreshed) {
        if (data.session != null && _estabelecimento == null && !_isLoading) {
          unawaited(loadEstabelecimento());
        }
      }
    });

    if (_client.auth.currentSession != null) {
      unawaited(loadEstabelecimento());
    }
  }

  final SupabaseClient _client;
  final SupabaseService _service;
  StreamSubscription<AuthState>? _authSubscription;

  Estabelecimento? _estabelecimento;
  bool _isLoading = false;
  String? _errorMessage;

  bool get isAuthenticated => _client.auth.currentSession != null;
  String? get userEmail => _client.auth.currentUser?.email;
  Estabelecimento? get estabelecimento => _estabelecimento;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  Future<void> signIn({required String email, required String password}) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      await _client.auth.signInWithPassword(
        email: email.trim(),
        password: password,
      );
      await loadEstabelecimento();
    } on AuthException catch (e) {
      _errorMessage = _translateAuthError(e.message);
      _isLoading = false;
      notifyListeners();
    } catch (e) {
      _errorMessage = 'Erro ao entrar: $e';
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> loadEstabelecimento() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final estab = await _service.carregarEstabelecimentoAtual();
      if (estab == null) {
        _errorMessage =
            'Usuário autenticado, mas não vinculado a nenhum estabelecimento. '
            'Execute o vínculo em estabelecimento_usuarios no Supabase.';
      }
      _estabelecimento = estab;
    } catch (e) {
      _errorMessage = 'Não foi possível carregar os dados do restaurante: $e';
      _estabelecimento = null;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> signOut() async {
    await _client.auth.signOut();
    _estabelecimento = null;
    _errorMessage = null;
    notifyListeners();
  }

  String _translateAuthError(String msg) {
    final lower = msg.toLowerCase();
    if (lower.contains('invalid login credentials')) {
      return 'E-mail ou senha inválidos.';
    }
    if (lower.contains('email not confirmed')) {
      return 'Confirme o e-mail do usuário no painel do Supabase.';
    }
    return msg;
  }

  @override
  void dispose() {
    _authSubscription?.cancel();
    super.dispose();
  }
}

