import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/feedback/renova_feedback.dart';
import '../projects/data/workspace_repository.dart';
import '../projects/presentation/site_tasks_page.dart';
import '../projects/presentation/site_collaboration_page.dart';
import '../projects/presentation/site_invitations_page.dart';
import '../owner_portal/site_reports_page.dart';
import '../sales/sales_workspace_page.dart';

class NotificationsPage extends StatefulWidget {
  const NotificationsPage({
    super.key,
    required this.client,
    required this.organization,
  });

  final SupabaseClient client;
  final OrganizationSummary organization;

  @override
  State<NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends State<NotificationsPage> {
  List<Map<String, dynamic>> _items = [];
  bool _loading = true;
  bool _busy = false;
  String? _error;
  String _filter = 'all';
  RealtimeChannel? _notificationChannel;

  @override
  void initState() {
    super.initState();
    _load();
    _subscribeToNotifications();
  }

  void _subscribeToNotifications() {
    final userId = widget.client.auth.currentUser?.id;
    if (userId == null) return;
    _notificationChannel = widget.client
        .channel('renova-notifications-$userId-${widget.organization.id}')
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'user_notifications',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'user_id',
            value: userId,
          ),
          callback: (_) {
            if (mounted) _load();
          },
        )
        .subscribe();
  }

  @override
  void dispose() {
    final channel = _notificationChannel;
    if (channel != null) unawaited(widget.client.removeChannel(channel).then<void>((_) {}));
    super.dispose();
  }

  Future<void> _load() async {
    final userId = widget.client.auth.currentUser?.id;
    if (userId == null) {
      setState(() {
        _loading = false;
        _error = 'Votre session a expiré. Reconnectez-vous.';
      });
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final rows = await widget.client
          .from('user_notifications')
          .select('id,category,title,body,payload,read_at,created_at')
          .eq('user_id', userId)
          .eq('organization_id', widget.organization.id)
          .order('created_at', ascending: false)
          .limit(100);
      if (!mounted) return;
      setState(() {
        _items = rows.map((row) => Map<String, dynamic>.from(row)).toList();
      });
    } catch (_) {
      if (mounted) setState(() => _error = 'Les notifications ne peuvent pas être chargées pour le moment.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _markRead(Map<String, dynamic> item) async {
    if (item['read_at'] != null || _busy) return;
    final userId = widget.client.auth.currentUser?.id;
    if (userId == null) return;
    setState(() => _busy = true);
    try {
      await widget.client
          .from('user_notifications')
          .update({'read_at': DateTime.now().toUtc().toIso8601String()})
          .eq('id', item['id'] as String)
          .eq('user_id', userId);
      await _load();
    } catch (_) {
      if (mounted) RenovaFeedback.show(context, message: 'La notification n’a pas pu être marquée comme lue.', kind: FeedbackKind.error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _openNotification(Map<String, dynamic> item) async {
    if (item['read_at'] == null) await _markRead(item);
    if (!mounted) return;
    final payload = item['payload'] is Map
        ? Map<String, dynamic>.from(item['payload'] as Map)
        : <String, dynamic>{};
    final siteId = payload['site_id']?.toString();
    final taskId = payload['task_id']?.toString();
    final quotationId = payload['quotation_id']?.toString();
    final conversationId = payload['conversation_id']?.toString();
    final category = (item['category'] ?? '').toString();

    try {
      if (category == 'site_invitation' || category == 'site_invitation_revoked') {
        await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => SiteInvitationsPage(client:widget.client)));
        return;
      }
      if (taskId != null && siteId != null) {
        await Navigator.of(context).push(MaterialPageRoute<void>(
          builder: (_) => SiteTasksPage(client: widget.client, initialSiteId: siteId, initialTaskId: taskId),
        ));
        return;
      }
      if (quotationId != null) {
        await Navigator.of(context).push(MaterialPageRoute<void>(
          builder: (_) => SalesWorkspacePage(client: widget.client),
        ));
        return;
      }
      if (siteId != null) {
        final repository = WorkspaceRepository(widget.client);
        final accessList = await repository.mySiteAccess();
        final matches = accessList.where((access) => access.site.id == siteId);
        if (!mounted) return;
        if (matches.isNotEmpty) {
          if (conversationId != null || category.startsWith('chat_') ||
              category == 'site_completed' || category == 'site_reopened' ||
              category == 'site_role_changed' || category == 'site_status_changed' || category == 'site_permissions_changed' || category == 'site_invitation_declined' || category == 'site_team_member_added' || category == 'site_team_member_removed' || category == 'site_team_role_changed') {
            await Navigator.of(context).push(MaterialPageRoute<void>(
              builder: (_) => SiteCollaborationPage(
                client:widget.client,repository:repository,site:matches.first.site,initialConversationId:conversationId,
              ),
            ));
          } else {
            await Navigator.of(context).push(MaterialPageRoute<void>(
              builder: (_) => SiteReportsPage(
                client: widget.client,
                repository: repository,
                access: matches.first,
              ),
            ));
          }
          return;
        }
      }
      if (mounted) RenovaFeedback.show(
        context,
        message: 'Cette notification a été lue. Ouvrez le module concerné pour consulter les détails.',
        kind: FeedbackKind.information,
      );
    } catch (_) {
      if (mounted) RenovaFeedback.show(
        context,
        message: 'Le contenu associé à cette notification n’est pas accessible pour le moment.',
        kind: FeedbackKind.warning,
      );
    }
  }

  Future<void> _markAllRead() async {
    final userId = widget.client.auth.currentUser?.id;
    if (userId == null || _busy || _unreadCount == 0) return;
    setState(() => _busy = true);
    try {
      await widget.client
          .from('user_notifications')
          .update({'read_at': DateTime.now().toUtc().toIso8601String()})
          .eq('user_id', userId)
          .eq('organization_id', widget.organization.id)
          .isFilter('read_at', null);
      await _load();
      if (mounted) RenovaFeedback.show(context, message: 'Toutes les notifications ont été marquées comme lues.', kind: FeedbackKind.success);
    } catch (_) {
      if (mounted) RenovaFeedback.show(context, message: 'Les notifications n’ont pas toutes pu être mises à jour.', kind: FeedbackKind.error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  int get _unreadCount => _items.where((item) => item['read_at'] == null).length;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final visible = _items.where((item) {
      if (_filter == 'unread') return item['read_at'] == null;
      if (_filter == 'read') return item['read_at'] != null;
      return true;
    }).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Notifications'),
        actions: [
          IconButton(
            tooltip: 'Actualiser',
            onPressed: _loading ? null : _load,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _error != null
                ? ListView(
                    padding: const EdgeInsets.all(24),
                    children: [
                      const Icon(Icons.cloud_off_outlined, size: 42),
                      const SizedBox(height: 12),
                      Text(_error!, textAlign: TextAlign.center),
                      const SizedBox(height: 12),
                      Center(child: OutlinedButton.icon(onPressed: _load, icon: const Icon(Icons.refresh), label: const Text('Réessayer'))),
                    ],
                  )
                : ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(18, 18, 18, 36),
                    children: [
                      Container(
                        padding: const EdgeInsets.all(18),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [colors.primary, colors.primary.withValues(alpha: .82)],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          borderRadius: BorderRadius.circular(22),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.notifications_active_rounded, color: Colors.white, size: 32),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text('Votre activité en temps réel', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 17)),
                                  const SizedBox(height: 4),
                                  Text('$_unreadCount notification(s) non lue(s)', style: const TextStyle(color: Colors.white70)),
                                ],
                              ),
                            ),
                            if (_unreadCount > 0)
                              IconButton(
                                tooltip: 'Tout marquer comme lu',
                                onPressed: _busy ? null : _markAllRead,
                                icon: const Icon(Icons.done_all_rounded, color: Colors.white),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      SegmentedButton<String>(
                        segments: const [
                          ButtonSegment(value: 'all', label: Text('Toutes')),
                          ButtonSegment(value: 'unread', label: Text('Non lues')),
                          ButtonSegment(value: 'read', label: Text('Lues')),
                        ],
                        selected: {_filter},
                        onSelectionChanged: (value) => setState(() => _filter = value.first),
                      ),
                      const SizedBox(height: 14),
                      if (visible.isEmpty)
                        Card(
                          child: Padding(
                            padding: const EdgeInsets.all(28),
                            child: Column(
                              children: [
                                Icon(Icons.mark_email_read_outlined, size: 42, color: colors.primary),
                                const SizedBox(height: 12),
                                Text(_filter == 'unread' ? 'Vous êtes à jour' : 'Aucune notification', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                                const SizedBox(height: 6),
                                Text(_filter == 'unread' ? 'Les nouvelles informations apparaîtront ici.' : 'Les événements de vos projets et chantiers apparaîtront ici.', textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: colors.onSurfaceVariant)),
                              ],
                            ),
                          ),
                        )
                      else
                        for (final item in visible) _NotificationCard(
                          item: item,
                          onTap: () => _openNotification(item),
                        ),
                    ],
                  ),
      ),
    );
  }
}

class _NotificationCard extends StatelessWidget {
  const _NotificationCard({required this.item, required this.onTap});
  final Map<String, dynamic> item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final unread = item['read_at'] == null;
    final category = (item['category'] ?? 'general').toString();
    final icon = switch (category) {
      'site_report' || 'site_report_published' => Icons.assignment_turned_in_outlined,
      'site_observation' || 'observation_response' => Icons.comment_outlined,
      'quotation' || 'quotation_response' => Icons.request_quote_outlined,
      'task' || 'task_assigned' || 'task_status' || 'task_claimed' || 'task_released' || 'task_response' || 'task_reminder' => Icons.task_alt_outlined,
      'site_invitation' || 'site_invitation_declined' => Icons.group_add_outlined,
      'chat_message' || 'chat_mention' => Icons.forum_outlined,
      'site_completed' || 'site_reopened' || 'site_role_changed' || 'site_access_revoked' || 'site_status_changed' || 'site_permissions_changed' || 'site_team_member_added' || 'site_team_member_removed' || 'site_team_role_changed' => Icons.groups_outlined,
      'payment' => Icons.payments_outlined,
      _ => Icons.notifications_none_rounded,
    };
    final date = DateTime.tryParse((item['created_at'] ?? '').toString())?.toLocal();
    final dateLabel = date == null
        ? ''
        : '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year} à ${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';

    return Card(
      margin: const EdgeInsets.only(bottom: 9),
      color: unread ? colors.primaryContainer.withValues(alpha: .28) : null,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.all(15),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(color: colors.primaryContainer, borderRadius: BorderRadius.circular(13)),
                child: Icon(icon, color: colors.primary),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(child: Text((item['title'] ?? 'Notification').toString(), style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: unread ? FontWeight.w900 : FontWeight.w700))),
                        if (unread) Container(width: 8, height: 8, decoration: BoxDecoration(color: colors.tertiary, shape: BoxShape.circle)),
                      ],
                    ),
                    const SizedBox(height: 5),
                    Text((item['body'] ?? '').toString(), style: Theme.of(context).textTheme.bodyMedium),
                    if (dateLabel.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Text(dateLabel, style: Theme.of(context).textTheme.labelSmall?.copyWith(color: colors.onSurfaceVariant)),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
