import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'authentication_page.dart';
import 'authentication_repository.dart';
import 'profile_onboarding_page.dart';
import '../../main.dart';

class AuthenticationGate extends StatefulWidget {
  const AuthenticationGate({super.key, required this.client});
  final SupabaseClient client;

  @override
  State<AuthenticationGate> createState() => _AuthenticationGateState();
}

class _AuthenticationGateState extends State<AuthenticationGate> {
  late final AuthenticationRepository _repository;
  StreamSubscription<AuthState>? _subscription;
  Session? _session;
  Future<bool>? _onboardingCheck;
  bool _passwordRecovery = false;

  @override
  void initState() {
    super.initState();
    _repository = AuthenticationRepository(widget.client);
    _session = widget.client.auth.currentSession;
    _subscription = _repository.authChanges.listen((state) {
      if (!mounted) return;
      setState(() {
        _session = state.session;
        if (state.event == AuthChangeEvent.passwordRecovery) {
          _passwordRecovery = true;
        } else if (state.event == AuthChangeEvent.signedOut ||
            state.event == AuthChangeEvent.signedIn ||
            state.event == AuthChangeEvent.userUpdated) {
          _passwordRecovery = false;
        }
        _onboardingCheck = null;
      });
    });
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_passwordRecovery && _session != null) {
      return AuthenticationPage(
        client: widget.client,
        initialMode: AuthenticationMode.passwordReset,
      );
    }
    if (_session == null) return AuthenticationPage(client: widget.client);

    _onboardingCheck ??= _repository.needsOnboarding();
    return FutureBuilder<bool>(
      future: _onboardingCheck,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return _ProfileLoadError(
            onRetry: () => setState(() => _onboardingCheck = null),
          );
        }
        if (!snapshot.hasData) {
          return const _LoadingScreen();
        }
        if (snapshot.data!) {
          return ProfileOnboardingPage(
            repository: _repository,
            onCompleted: () => setState(() => _onboardingCheck = null),
          );
        }
        return RenovaHomePage(client: widget.client);
      },
    );
  }
}

class _LoadingScreen extends StatelessWidget {
  const _LoadingScreen();
  @override
  Widget build(BuildContext context) => const Scaffold(
    body: Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          CircularProgressIndicator(),
          SizedBox(height: 16),
          Text('Préparation de votre espace…'),
        ],
      ),
    ),
  );
}

class _ProfileLoadError extends StatelessWidget {
  const _ProfileLoadError({required this.onRetry});
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.cloud_off_outlined,
                size: 42,
                color: Theme.of(context).colorScheme.error,
              ),
              const SizedBox(height: 16),
              Text(
                'Profil inaccessible',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 8),
              const Text(
                'La base RENOVA n’est pas encore prête ou la connexion a échoué. Vérifiez la configuration puis réessayez.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 18),
              FilledButton.icon(
                onPressed: onRetry,
                icon: const Icon(Icons.refresh),
                label: const Text('Réessayer'),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
