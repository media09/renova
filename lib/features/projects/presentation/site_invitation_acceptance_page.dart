import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/feedback/renova_feedback.dart';

class SiteInvitationAcceptancePage extends StatefulWidget {
  const SiteInvitationAcceptancePage({
    super.key,
    required this.client,
    required this.token,
  });
  final SupabaseClient client;
  final String token;

  @override
  State<SiteInvitationAcceptancePage> createState() =>
      _SiteInvitationAcceptancePageState();
}

class _SiteInvitationAcceptancePageState
    extends State<SiteInvitationAcceptancePage> {
  bool _accepting = false;

  Future<void> _accept() async {
    setState(() => _accepting = true);
    try {
      await widget.client.functions.invoke(
        'accept-site-invitation',
        body: {'token': widget.token},
      );
      if (!mounted) return;
      RenovaFeedback.show(
        context,
        message: 'Vous avez maintenant accès au chantier invité.',
        kind: FeedbackKind.success,
      );
      Navigator.of(context).pop(true);
    } on FunctionException catch (error) {
      if (mounted) {
        final message =
            error.details is Map && (error.details as Map)['error'] is String
            ? (error.details as Map)['error'] as String
            : 'L’invitation n’a pas pu être acceptée.';
        RenovaFeedback.show(
          context,
          message: message,
          kind: FeedbackKind.error,
        );
      }
    } catch (_) {
      if (mounted) {
        RenovaFeedback.show(
          context,
          message: 'Vérifiez votre connexion puis réessayez.',
          kind: FeedbackKind.error,
        );
      }
    } finally {
      if (mounted) setState(() => _accepting = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Invitation au chantier')),
    body: Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.apartment_rounded,
                    size: 48,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Vous êtes invité sur un chantier RENOVA',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'L’accès sera lié à l’adresse ${widget.client.auth.currentUser?.email ?? 'de votre compte'} et aux autorisations définies par l’entreprise.',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: _accepting ? null : _accept,
                      icon: _accepting
                          ? const SizedBox.square(
                              dimension: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.check),
                      label: Text(
                        _accepting ? 'Vérification…' : 'Accepter l’invitation',
                      ),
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
