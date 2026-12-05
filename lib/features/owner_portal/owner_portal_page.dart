import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../projects/data/workspace_repository.dart';
import 'site_reports_page.dart';

class OwnerPortalPage extends StatefulWidget {
  const OwnerPortalPage({super.key, required this.client});
  final SupabaseClient client;
  @override
  State<OwnerPortalPage> createState() => _OwnerPortalPageState();
}

class _OwnerPortalPageState extends State<OwnerPortalPage> with WidgetsBindingObserver {
  late final WorkspaceRepository _repository = WorkspaceRepository(
    widget.client,
  );
  late Future<List<SiteAccessSummary>> _sites = _repository.mySiteAccess();
  RealtimeChannel? _membershipRealtime;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _watchMemberships();
  }

  void _watchMemberships() {
    final userId = widget.client.auth.currentUser?.id;
    if (userId == null) return;
    _membershipRealtime = widget.client
        .channel('renova-owner-memberships-$userId')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'site_members',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'user_id',
            value: userId,
          ),
          callback: (_) {
            if (mounted) _reload();
          },
        )
      ..subscribe();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _reload();
  }

  void _reload() {
    if (!mounted) return;
    setState(() => _sites = _repository.mySiteAccess());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    final channel = _membershipRealtime;
    if (channel != null) {
      unawaited(widget.client.removeChannel(channel).then<void>((_) {}));
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    padding: const EdgeInsets.fromLTRB(22, 28, 22, 40),
    child: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1050),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'ESPACE PARTAGÉ',
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                color: Theme.of(context).colorScheme.primary,
                letterSpacing: 1.4,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Portail propriétaire',
              style: Theme.of(
                context,
              ).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            Text(
              'Retrouvez uniquement les chantiers auxquels votre compte a été invité.',
              style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 22),
            FutureBuilder<List<SiteAccessSummary>>(
              future: _sites,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return _PortalState(
                    icon: Icons.cloud_off_outlined,
                    title: 'Chargement impossible',
                    message:
                        'Les chantiers n’ont pas pu être récupérés. Vérifiez votre connexion.',
                    action: 'Réessayer',
                    onAction: _reload,
                  );
                }
                if (!snapshot.hasData) return const _PortalLoading();
                // The owner-only portal must never expose a professional
                // membership as though it were an owned/shared construction site.
                final sites = snapshot.data!
                    .where((site) => const {'owner', 'client'}.contains(site.roleKey))
                    .toList();
                if (sites.isEmpty) {
                  return const _PortalState(
                    icon: Icons.apartment_outlined,
                    title: 'Aucun chantier partagé',
                    message:
                        'Lorsqu’une entreprise vous invitera, son chantier apparaîtra ici.',
                  );
                }
                return Column(
                  children: [
                    for (final access in sites) ...[
                      _SiteAccessCard(
                        access: access,
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => SiteReportsPage(
                              client: widget.client,
                              repository: _repository,
                              access: access,
                              ownerMode: true,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],
                  ],
                );
              },
            ),
          ],
        ),
      ),
    ),
  );
}

class _SiteAccessCard extends StatelessWidget {
  const _SiteAccessCard({required this.access, required this.onTap});
  final SiteAccessSummary access;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Card(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: colors.primaryContainer,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(Icons.construction_outlined, color: colors.primary),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      access.site.name,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      [access.site.city, access.site.address]
                          .whereType<String>()
                          .where((value) => value.isNotEmpty)
                          .join(' · ')
                          .ifEmpty('Lieu non renseigné'),
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      children: [
                        _PermissionTag(
                          label: access.canViewDocuments
                              ? 'Documents autorisés'
                              : 'Documents restreints',
                          allowed: access.canViewDocuments,
                        ),
                        if (access.canViewFinances)
                          const _PermissionTag(
                            label: 'Accès financier activé',
                            allowed: true,
                          ),
                        if (access.canPostObservations)
                          const _PermissionTag(
                            label: 'Observations autorisées',
                            allowed: true,
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(Icons.arrow_forward_rounded, color: colors.primary),
            ],
          ),
        ),
      ),
    );
  }
}

class _PermissionTag extends StatelessWidget {
  const _PermissionTag({required this.label, required this.allowed});
  final String label;
  final bool allowed;
  @override
  Widget build(BuildContext context) => Chip(
    visualDensity: VisualDensity.compact,
    label: Text(label, style: const TextStyle(fontSize: 10)),
    avatar: Icon(
      allowed ? Icons.check_circle_outline : Icons.lock_outline,
      size: 14,
    ),
    side: BorderSide.none,
  );
}

class _PortalLoading extends StatelessWidget {
  const _PortalLoading();
  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.all(60),
    child: Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          CircularProgressIndicator(),
          SizedBox(height: 14),
          Text('Chargement de vos chantiers…'),
        ],
      ),
    ),
  );
}

class _PortalState extends StatelessWidget {
  const _PortalState({
    required this.icon,
    required this.title,
    required this.message,
    this.action,
    this.onAction,
  });
  final IconData icon;
  final String title;
  final String message;
  final String? action;
  final VoidCallback? onAction;
  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(28),
      child: Column(
        children: [
          Icon(icon, size: 42, color: Theme.of(context).colorScheme.primary),
          const SizedBox(height: 14),
          Text(
            title,
            style: Theme.of(
              context,
            ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          Text(message, textAlign: TextAlign.center),
          if (action != null) ...[
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: onAction,
              icon: const Icon(Icons.refresh),
              label: Text(action!),
            ),
          ],
        ],
      ),
    ),
  );
}

extension on String {
  String ifEmpty(String fallback) => isEmpty ? fallback : this;
}
