import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class AuthenticationRepository {
  AuthenticationRepository(this._client);
  final SupabaseClient _client;

  Stream<AuthState> get authChanges => _client.auth.onAuthStateChange;
  User? get currentUser => _client.auth.currentUser;

  Future<void> signIn({required String email, required String password}) async {
    await _client.auth.signInWithPassword(
      email: email.trim(),
      password: password,
    );
  }

  Future<bool> signUp({
    required String email,
    required String password,
    required String fullName,
    required String category,
  }) async {
    final redirect = kIsWeb ? Uri.base.origin : 'renova://auth-callback';
    final result = await _client.auth.signUp(
      email: email.trim(),
      password: password,
      emailRedirectTo: redirect,
      data: {'full_name': fullName.trim(), 'professional_category': category},
    );
    return result.session != null;
  }

  Future<void> sendPasswordRecovery(String email) async {
    final redirect = kIsWeb ? Uri.base.origin : 'renova://auth-callback';
    await _client.auth.resetPasswordForEmail(
      email.trim(),
      redirectTo: redirect,
    );
  }

  Future<void> updatePassword(String password) async {
    await _client.auth.updateUser(UserAttributes(password: password));
  }

  Future<void> signOut() => _client.auth.signOut();

  Future<bool> completeProfile({
    required String fullName,
    required String category,
    String? phone,
    String? city,
    String? description,
  }) async {
    final user = _client.auth.currentUser;
    if (user == null) throw const AuthException('Session expirée.');
    await _client
        .from('profiles')
        .update({
          'id': user.id,
          'full_name': fullName.trim(),
          'professional_category': category,
          'phone': _nullable(phone),
          'city': _nullable(city),
          'professional_description': _nullable(description),
          'onboarding_completed_at': DateTime.now().toUtc().toIso8601String(),
        })
        .eq('id', user.id);
    return true;
  }

  Future<bool> needsOnboarding() async {
    final user = _client.auth.currentUser;
    if (user == null) return false;
    final profile = await _client
        .from('profiles')
        .select('onboarding_completed_at')
        .eq('id', user.id)
        .maybeSingle();
    return profile == null || profile['onboarding_completed_at'] == null;
  }

  static String? _nullable(String? value) {
    final normalized = value?.trim();
    return normalized == null || normalized.isEmpty ? null : normalized;
  }
}

String authenticationErrorInFrench(Object error) {
  if (error is AuthException) {
    final message = error.message.toLowerCase();
    if (message.contains('invalid login credentials')) {
      return 'Adresse e-mail ou mot de passe incorrect.';
    }
    if (message.contains('email not confirmed')) {
      return 'Confirmez votre adresse e-mail avant de vous connecter.';
    }
    if (message.contains('user already registered')) {
      return 'Un compte existe déjà avec cette adresse e-mail.';
    }
    if (message.contains('password')) {
      return 'Le mot de passe doit contenir au moins 8 caractères.';
    }
    if (message.contains('rate limit')) {
      return 'Trop de demandes. Patientez quelques minutes avant de réessayer.';
    }
    if (message.contains('network') || message.contains('socket')) {
      return 'Connexion impossible. Vérifiez votre accès Internet puis réessayez.';
    }
  }
  if (error is PostgrestException) {
    if (error.code == '42501') {
      return 'Votre compte ne dispose pas des droits nécessaires pour cette action.';
    }
    if (error.code == 'PGRST116') {
      return 'Les informations du profil ne sont pas encore disponibles.';
    }
  }
  return 'Une erreur est survenue. Réessayez dans quelques instants.';
}
