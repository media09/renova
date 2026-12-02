import 'package:flutter/material.dart';

import '../../core/feedback/renova_feedback.dart';
import 'authentication_repository.dart';

class ProfileOnboardingPage extends StatefulWidget {
  const ProfileOnboardingPage({
    super.key,
    required this.repository,
    required this.onCompleted,
  });
  final AuthenticationRepository repository;
  final VoidCallback onCompleted;

  @override
  State<ProfileOnboardingPage> createState() => _ProfileOnboardingPageState();
}

class _ProfileOnboardingPageState extends State<ProfileOnboardingPage> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _city = TextEditingController();
  final _description = TextEditingController();
  String _category = 'engineer';
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final user = widget.repository.currentUser;
    _name.text = user?.userMetadata?['full_name'] as String? ?? '';
    final category = user?.userMetadata?['professional_category'];
    if (category is String && const {'engineer','architect','mason','artisan','contractor','company','site_manager','project_manager','supplier','owner','other'}.contains(category)) {
      _category = category;
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _city.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      await widget.repository.completeProfile(
        fullName: _name.text,
        category: _category,
        phone: _phone.text,
        city: _city.text,
        description: _description.text,
      );
      if (!mounted) return;
      RenovaFeedback.show(
        context,
        message: 'Votre profil est enregistré.',
        kind: FeedbackKind.success,
      );
      widget.onCompleted();
    } catch (error) {
      if (mounted) {
        RenovaFeedback.show(
          context,
          message: authenticationErrorInFrench(error),
          kind: FeedbackKind.error,
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.architecture_rounded,
                          color: colors.primary,
                          size: 30,
                        ),
                        const SizedBox(width: 10),
                        Text(
                          'RENOVA',
                          style: Theme.of(context).textTheme.titleLarge
                              ?.copyWith(
                                fontWeight: FontWeight.w900,
                                letterSpacing: 1.2,
                              ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 34),
                    Text(
                      'Faisons connaissance.',
                      style: Theme.of(context).textTheme.headlineMedium
                          ?.copyWith(fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 9),
                    Text(
                      'Quelques informations suffisent pour personnaliser votre espace. Vous pourrez compléter le reste plus tard.',
                      style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 26),
                    TextFormField(
                      controller: _name,
                      textCapitalization: TextCapitalization.words,
                      validator: (value) =>
                          value == null || value.trim().length < 2
                          ? 'Indiquez votre nom complet.'
                          : null,
                      decoration: const InputDecoration(
                        labelText: 'Nom complet *',
                        prefixIcon: Icon(Icons.person_outline),
                      ),
                    ),
                    const SizedBox(height: 14),
                    DropdownButtonFormField<String>(
                      initialValue: _category,
                      decoration: const InputDecoration(
                        labelText: 'Profil professionnel',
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
                    TextFormField(
                      controller: _phone,
                      keyboardType: TextInputType.phone,
                      decoration: const InputDecoration(
                        labelText: 'Téléphone (facultatif)',
                        prefixIcon: Icon(Icons.phone_outlined),
                      ),
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: _city,
                      textCapitalization: TextCapitalization.words,
                      decoration: const InputDecoration(
                        labelText: 'Ville (facultatif)',
                        prefixIcon: Icon(Icons.location_city_outlined),
                      ),
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: _description,
                      minLines: 2,
                      maxLines: 4,
                      decoration: const InputDecoration(
                        labelText: 'Présentation professionnelle (facultatif)',
                        alignLabelWithHint: true,
                        prefixIcon: Icon(Icons.notes_outlined),
                      ),
                    ),
                    const SizedBox(height: 22),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: _saving ? null : _save,
                        icon: _saving
                            ? const SizedBox.square(
                                dimension: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.arrow_forward_rounded),
                        label: Text(_saving ? 'Enregistrement…' : 'Continuer'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
