import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/feedback/renova_feedback.dart';
import '../calculators/concrete_volume_calculator.dart';
import 'authentication_repository.dart';

enum AuthenticationMode {
  login,
  registration,
  recovery,
  passwordReset,
  verifyEmail,
}

class AuthenticationPage extends StatefulWidget {
  const AuthenticationPage({
    super.key,
    this.client,
    this.configurationMessage,
    this.initialMode = AuthenticationMode.login,
  });
  final SupabaseClient? client;
  final String? configurationMessage;
  final AuthenticationMode initialMode;

  @override
  State<AuthenticationPage> createState() => _AuthenticationPageState();
}

class _AuthenticationPageState extends State<AuthenticationPage> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _fullName = TextEditingController();
  final _newPassword = TextEditingController();
  AuthenticationMode _mode = AuthenticationMode.login;
  String _category = 'engineer';
  String? _verificationEmail;
  bool _busy = false;
  bool _obscurePassword = true;
  bool _isRecovery = false;

  bool get _configured => widget.client != null;

  @override
  void initState() {
    super.initState();
    _mode = widget.initialMode;
  }

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _fullName.dispose();
    _newPassword.dispose();
    super.dispose();
  }

  AuthenticationRepository get _repository =>
      AuthenticationRepository(widget.client!);

  Future<void> _submit() async {
    if (!_configured) return;
    if (_mode == AuthenticationMode.verifyEmail) {
      await _resendVerification();
      return;
    }
    if (!_formKey.currentState!.validate()) return;
    setState(() => _busy = true);
    try {
      switch (_mode) {
        case AuthenticationMode.login:
          await _repository.signIn(
            email: _email.text,
            password: _password.text,
          );
          _feedback(
            'Bienvenue dans votre espace RENOVA.',
            FeedbackKind.success,
          );
          break;
        case AuthenticationMode.registration:
          final hasSession = await _repository.signUp(
            email: _email.text,
            password: _password.text,
            fullName: _fullName.text,
            category: _category,
          );
          if (!mounted) return;
          if (hasSession) {
            _feedback(
              'Votre compte est créé. Complétez votre profil.',
              FeedbackKind.success,
            );
          } else {
            setState(() {
              _verificationEmail = _email.text.trim();
              _mode = AuthenticationMode.verifyEmail;
            });
          }
          break;
        case AuthenticationMode.recovery:
          await _repository.sendPasswordRecovery(_email.text);
          if (!mounted) return;
          setState(() => _mode = AuthenticationMode.verifyEmail);
          _verificationEmail = _email.text.trim();
          _isRecovery = true;
          _feedback(
            'Si cette adresse correspond à un compte, un lien de récupération a été envoyé.',
            FeedbackKind.information,
          );
          break;
        case AuthenticationMode.passwordReset:
          if (_newPassword.text.length < 8) return;
          await _repository.updatePassword(_newPassword.text);
          if (!mounted) return;
          _feedback(
            'Votre mot de passe a été mis à jour.',
            FeedbackKind.success,
          );
          _switchMode(AuthenticationMode.login);
          break;
        case AuthenticationMode.verifyEmail:
          break;
      }
    } catch (error) {
      if (mounted) {
        _feedback(authenticationErrorInFrench(error), FeedbackKind.error);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _resendVerification() async {
    if (!_configured || _verificationEmail == null) return;
    setState(() => _busy = true);
    try {
      await widget.client!.auth.resend(
        type: _isRecovery ? OtpType.recovery : OtpType.signup,
        email: _verificationEmail!,
        emailRedirectTo: kIsWeb ? Uri.base.origin : 'renova://auth-callback',
      );
      if (mounted) {
        _feedback(
          'Un nouveau lien de vérification a été demandé.',
          FeedbackKind.success,
        );
      }
    } catch (error) {
      if (mounted) {
        _feedback(authenticationErrorInFrench(error), FeedbackKind.error);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _feedback(String message, FeedbackKind kind) =>
      RenovaFeedback.show(context, message: message, kind: kind);

  void _switchMode(AuthenticationMode mode) {
    setState(() => _mode = mode);
  }

  String get _title => switch (_mode) {
    AuthenticationMode.login => 'Heureux de vous revoir.',
    AuthenticationMode.registration => 'Bâtissons votre espace.',
    AuthenticationMode.recovery => 'Récupérez votre accès.',
    AuthenticationMode.passwordReset => 'Choisissez un nouveau mot de passe.',
    AuthenticationMode.verifyEmail => 'Vérifiez votre boîte e-mail.',
  };

  String get _subtitle => switch (_mode) {
    AuthenticationMode.login =>
      'Connectez-vous pour retrouver vos projets et vos outils.',
    AuthenticationMode.registration =>
      'Créez votre compte professionnel RENOVA.',
    AuthenticationMode.recovery =>
      'Nous vous enverrons un lien sécurisé pour réinitialiser votre mot de passe.',
    AuthenticationMode.passwordReset =>
      'Votre nouveau mot de passe doit contenir au moins 8 caractères.',
    AuthenticationMode.verifyEmail =>
      'Suivez le lien envoyé à ${_verificationEmail ?? _email.text}.',
  };

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final wide = constraints.maxWidth >= 980;
          return Row(
            children: [
              if (wide) const Expanded(flex: 5, child: _BrandPanel()),
              Expanded(
                flex: wide ? 4 : 1,
                child: Center(
                  child: SingleChildScrollView(
                    padding: EdgeInsets.symmetric(
                      horizontal: wide ? 48 : 24,
                      vertical: 30,
                    ),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 440),
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 260),
                        transitionBuilder: (child, animation) => FadeTransition(
                          opacity: animation,
                          child: SlideTransition(
                            position: Tween<Offset>(
                              begin: const Offset(0.02, 0),
                              end: Offset.zero,
                            ).animate(animation),
                            child: child,
                          ),
                        ),
                        child: _buildCurrentPanel(context),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    ),
  );

  Widget _buildCurrentPanel(BuildContext context) {
    if (!_configured) return _configurationPanel(context);
    if (_mode == AuthenticationMode.verifyEmail) {
      return _verificationPanel(context);
    }
    final colors = Theme.of(context).colorScheme;
    return KeyedSubtree(
      key: ValueKey(_mode),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (!kIsWeb || MediaQuery.sizeOf(context).width < 980)
              const _CompactBrand(),
            const SizedBox(height: 28),
            Text(
              _title,
              style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                fontWeight: FontWeight.w800,
                height: 1.12,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              _subtitle,
              style: Theme.of(
                context,
              ).textTheme.bodyLarge?.copyWith(color: colors.onSurfaceVariant),
            ),
            const SizedBox(height: 26),
            if (_mode == AuthenticationMode.registration) ...[
              TextFormField(
                controller: _fullName,
                textCapitalization: TextCapitalization.words,
                validator: (v) => (v == null || v.trim().length < 2)
                    ? 'Indiquez votre nom complet.'
                    : null,
                decoration: const InputDecoration(
                  labelText: 'Nom complet',
                  prefixIcon: Icon(Icons.person_outline),
                ),
              ),
              const SizedBox(height: 14),
              DropdownButtonFormField<String>(
                initialValue: _category,
                decoration: const InputDecoration(
                  labelText: 'Votre métier',
                  prefixIcon: Icon(Icons.engineering_outlined),
                ),
                items:
                    const [
                          ('engineer', 'Ingénieur BTP'),
                          ('architect', 'Architecte'),
                          ('mason', 'Maçon'),
                          ('artisan', 'Artisan'),
                          ('contractor', 'Entrepreneur'),
                          ('company', 'Entreprise de construction'),
                          ('site_manager', 'Chef de chantier'),
                          ('project_manager', 'Gestionnaire de projet'),
                          ('supplier', 'Fournisseur'),
                          ('owner', 'Propriétaire / Client'),
                          ('other', 'Autre professionnel'),
                        ]
                        .map(
                          (entry) => DropdownMenuItem(
                            value: entry.$1,
                            child: Text(entry.$2),
                          ),
                        )
                        .toList(),
                onChanged: (value) =>
                    setState(() => _category = value ?? 'other'),
              ),
              const SizedBox(height: 14),
            ],
            if (_mode != AuthenticationMode.passwordReset) ...[
              TextFormField(
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.email],
                validator: _validateEmail,
                decoration: const InputDecoration(
                  labelText: 'Adresse e-mail',
                  prefixIcon: Icon(Icons.mail_outline),
                ),
              ),
              if (_mode != AuthenticationMode.recovery) ...[
                const SizedBox(height: 14),
                TextFormField(
                  controller: _password,
                  obscureText: _obscurePassword,
                  autofillHints: _mode == AuthenticationMode.login
                      ? const [AutofillHints.password]
                      : const [AutofillHints.newPassword],
                  validator: (v) => _mode == AuthenticationMode.login
                      ? ((v == null || v.isEmpty)
                            ? 'Saisissez votre mot de passe.'
                            : null)
                      : ((v == null || v.length < 8)
                            ? '8 caractères minimum.'
                            : null),
                  decoration: InputDecoration(
                    labelText: 'Mot de passe',
                    prefixIcon: const Icon(Icons.lock_outline),
                    suffixIcon: IconButton(
                      onPressed: () =>
                          setState(() => _obscurePassword = !_obscurePassword),
                      icon: Icon(
                        _obscurePassword
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                      ),
                      tooltip: _obscurePassword
                          ? 'Afficher le mot de passe'
                          : 'Masquer le mot de passe',
                    ),
                  ),
                ),
              ],
            ] else ...[
              TextFormField(
                controller: _newPassword,
                obscureText: _obscurePassword,
                validator: (v) => (v == null || v.length < 8)
                    ? '8 caractères minimum.'
                    : null,
                decoration: const InputDecoration(
                  labelText: 'Nouveau mot de passe',
                  prefixIcon: Icon(Icons.lock_outline),
                ),
              ),
            ],
            if (_mode == AuthenticationMode.login)
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () => _switchMode(AuthenticationMode.recovery),
                  child: const Text('Mot de passe oublié ?'),
                ),
              ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: _busy ? null : _submit,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  child: _busy
                      ? const SizedBox.square(
                          dimension: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Text(switch (_mode) {
                          AuthenticationMode.login => 'Se connecter',
                          AuthenticationMode.registration => 'Créer mon compte',
                          AuthenticationMode.recovery => 'Envoyer le lien',
                          AuthenticationMode.passwordReset =>
                            'Mettre à jour le mot de passe',
                          AuthenticationMode.verifyEmail => 'Continuer',
                        }),
                ),
              ),
            ),
            const SizedBox(height: 18),
            if (_mode == AuthenticationMode.login ||
                _mode == AuthenticationMode.registration)
              Center(
                child: Wrap(
                  alignment: WrapAlignment.center,
                  children: [
                    Text(
                      _mode == AuthenticationMode.login
                          ? 'Nouveau sur RENOVA ? '
                          : 'Vous avez déjà un compte ? ',
                    ),
                    TextButton(
                      onPressed: () => _switchMode(
                        _mode == AuthenticationMode.login
                            ? AuthenticationMode.registration
                            : AuthenticationMode.login,
                      ),
                      child: Text(
                        _mode == AuthenticationMode.login
                            ? 'Créer un compte'
                            : 'Se connecter',
                      ),
                    ),
                  ],
                ),
              ),
            if (_mode == AuthenticationMode.recovery ||
                _mode == AuthenticationMode.passwordReset)
              Center(
                child: TextButton(
                  onPressed: () => _switchMode(AuthenticationMode.login),
                  child: const Text('Retour à la connexion'),
                ),
              ),
            const SizedBox(height: 10),
            Center(
              child: Text(
                'Vos données sont protégées par votre compte.',
                style: Theme.of(
                  context,
                ).textTheme.bodySmall?.copyWith(color: colors.onSurfaceVariant),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _configurationPanel(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Column(
      key: const ValueKey('configuration'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _CompactBrand(),
        const SizedBox(height: 30),
        Text(
          'Connexion à configurer',
          style: Theme.of(
            context,
          ).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 12),
        Text(
          widget.configurationMessage ??
              'Les écrans de compte sont prêts, mais la clé publique Supabase manque dans la configuration de lancement.',
          style: Theme.of(
            context,
          ).textTheme.bodyLarge?.copyWith(color: colors.onSurfaceVariant),
        ),
        const SizedBox(height: 20),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: colors.surfaceContainerLow,
            borderRadius: BorderRadius.circular(14),
          ),
          child: const SelectableText(
            'SUPABASE_PUBLISHABLE_KEY=…\nflutter run --dart-define-from-file=.env.json',
          ),
        ),
        const SizedBox(height: 20),
        OutlinedButton.icon(
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => const Scaffold(
                body: SafeArea(child: ConcreteVolumeCalculatorPage()),
              ),
            ),
          ),
          icon: const Icon(Icons.calculate_outlined),
          label: const Text('Calculer un volume de béton'),
        ),
      ],
    );
  }

  Widget _verificationPanel(BuildContext context) => Column(
    key: const ValueKey('verify'),
    children: [
      const _CompactBrand(),
      const SizedBox(height: 36),
      Icon(
        Icons.mark_email_read_outlined,
        size: 54,
        color: Theme.of(context).colorScheme.primary,
      ),
      const SizedBox(height: 20),
      Text(
        _title,
        textAlign: TextAlign.center,
        style: Theme.of(
          context,
        ).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w800),
      ),
      const SizedBox(height: 12),
      Text(
        _subtitle,
        textAlign: TextAlign.center,
        style: Theme.of(context).textTheme.bodyLarge,
      ),
      const SizedBox(height: 22),
      SizedBox(
        width: double.infinity,
        child: FilledButton.icon(
          onPressed: _busy ? null : _submit,
          icon: const Icon(Icons.mark_email_unread_outlined),
          label: Text(_busy ? 'Envoi en cours…' : 'Renvoyer le lien'),
        ),
      ),
      TextButton(
        onPressed: () => _switchMode(AuthenticationMode.login),
        child: const Text('Retour à la connexion'),
      ),
    ],
  );

  String? _validateEmail(String? value) {
    final email = value?.trim() ?? '';
    if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(email)) {
      return 'Saisissez une adresse e-mail valide.';
    }
    return null;
  }
}

class _CompactBrand extends StatelessWidget {
  const _CompactBrand();
  @override
  Widget build(BuildContext context) => Row(
    children: [
      Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.primary,
          borderRadius: BorderRadius.circular(12),
        ),
        child: const Icon(Icons.architecture_rounded, color: Color(0xFFD9A441)),
      ),
      const SizedBox(width: 11),
      Text(
        'RENOVA',
        style: Theme.of(context).textTheme.titleLarge?.copyWith(
          fontWeight: FontWeight.w900,
          letterSpacing: 1.2,
        ),
      ),
    ],
  );
}

class _BrandPanel extends StatelessWidget {
  const _BrandPanel();
  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.all(18),
    padding: const EdgeInsets.all(42),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(28),
      gradient: const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFF101C2C), Color(0xFF294564)],
      ),
    ),
    child: Stack(
      children: [
        Positioned(
          right: 4,
          bottom: 20,
          child: Icon(
            Icons.apartment_rounded,
            size: 230,
            color: Colors.white.withValues(alpha: 0.07),
          ),
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(
                  Icons.architecture_rounded,
                  color: Color(0xFFD9A441),
                  size: 34,
                ),
                SizedBox(width: 12),
                Text(
                  'RENOVA',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 24,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 2,
                  ),
                ),
              ],
            ),
            const Spacer(),
            const Text(
              'Construire mieux.\nGérer intelligemment.',
              style: TextStyle(
                color: Colors.white,
                fontSize: 42,
                height: 1.12,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 18),
            Text(
              'L’espace de travail conçu pour celles et ceux qui bâtissent.',
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.74),
                fontSize: 17,
              ),
            ),
            const SizedBox(height: 36),
            const _Benefit(
              icon: Icons.engineering_outlined,
              text: 'Des outils pensés pour le terrain',
            ),
            const SizedBox(height: 14),
            const _Benefit(
              icon: Icons.shield_outlined,
              text: 'Vos projets, sous votre contrôle',
            ),
            const Spacer(),
            Text(
              'ÉDITION CAMEROUN',
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.55),
                letterSpacing: 1.4,
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ],
    ),
  );
}

class _Benefit extends StatelessWidget {
  const _Benefit({required this.icon, required this.text});
  final IconData icon;
  final String text;
  @override
  Widget build(BuildContext context) => Row(
    children: [
      Icon(icon, color: const Color(0xFFFFD583), size: 21),
      const SizedBox(width: 12),
      Text(text, style: const TextStyle(color: Colors.white, fontSize: 15)),
    ],
  );
}
