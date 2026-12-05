import 'package:flutter/material.dart';
import 'package:flutter/services.dart' as services;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/feedback/renova_feedback.dart';
import '../data/workspace_repository.dart';

class SiteInvitationsPage extends StatefulWidget {
  const SiteInvitationsPage({super.key, required this.client});
  final SupabaseClient client;

  @override
  State<SiteInvitationsPage> createState() => _SiteInvitationsPageState();
}

class _SiteInvitationsPageState extends State<SiteInvitationsPage> {
  late final WorkspaceRepository _repository = WorkspaceRepository(widget.client);
  final _code = TextEditingController();
  late Future<List<Map<String, dynamic>>> _pending = _repository.mySiteInvitations();
  late Future<List<Map<String,dynamic>>> _history = _repository.mySiteInvitationHistory();
  bool _checking = false;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  void _reload() => setState(() { _pending = _repository.mySiteInvitations(); _history = _repository.mySiteInvitationHistory(); });

  Future<void> _checkCode() async {
    if (_checking) return;
    setState(() => _checking = true);
    try {
      final cleanCode = _code.text.trim().toUpperCase();
      if (!RegExp(r'^[A-HJ-NP-Z2-9]{10}$').hasMatch(cleanCode)) {
        throw const FormatException('Le code doit contenir exactement 10 caractères.');
      }
      final invitation = await _repository.previewSiteInvitation(cleanCode);
      if (!mounted) return;
      final decision = await _showInvitation(invitation);
      if (decision == 'accept') {
        await _repository.acceptSiteInvitation(code: cleanCode);
        _code.clear();_reload();
        if (mounted) RenovaFeedback.show(context,message:'Vous avez rejoint le chantier avec succès.',kind:FeedbackKind.success);
      } else if (decision == 'decline') {
        await _repository.declineSiteInvitation(invitation['invitationId'] as String);
        _code.clear();_reload();
        if (mounted) RenovaFeedback.show(context,message:'Invitation refusée.',kind:FeedbackKind.success);
      }
    } catch (error) {
      if (mounted) RenovaFeedback.show(context,
        message: _message(error), kind: FeedbackKind.error);
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  Future<String?> _showInvitation(Map<String, dynamic> item) => showDialog<String>(
    context: context,
    builder: (dialogContext) {
      final permissions = _effectivePermissions(item);
      return AlertDialog(
        title: const Text('Vérifier l’invitation'),
        content: SingleChildScrollView(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text(item['siteName']?.toString() ?? 'Chantier RENOVA',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            Text('Invité par : ${item['inviterName'] ?? 'Responsable du chantier'}'),
            Text('Statut du chantier : ${_siteStatus(item['siteStatus']?.toString() ?? '')}'),
            if ((item['siteCity'] ?? '').toString().isNotEmpty) Text('Ville : ${item['siteCity']}'),
            if ((item['siteAddress'] ?? '').toString().isNotEmpty) Text('Adresse : ${item['siteAddress']}'),
            const Divider(height: 24),
            Text('Rôle : ${_role(item['role']?.toString() ?? '')}'),
            Text('Finances : ${item['canViewFinances'] == true ? 'Consultation autorisée' : 'Non autorisé'}'),
            Text('Documents : ${item['canViewDocuments'] == true ? 'Consultation autorisée' : 'Non autorisé'}'),
            Text('Observations : ${item['canPostObservations'] == true ? 'Publication autorisée' : 'Non autorisé'}'),
            if (permissions.isNotEmpty) ...[
              const SizedBox(height: 10),
              const Text('Autres accès prévus', style: TextStyle(fontWeight: FontWeight.w700)),
              for (final permission in permissions) Text('• ${_permission(permission)}'),
            ],
            const SizedBox(height: 12),
            Text('Expiration : ${_date(item['expiresAt']?.toString())}',
              style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(height: 8),
            const Text('Votre accès ne sera activé qu’après acceptation. Le chantier doit être encore ouvert.'),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Plus tard')),
          TextButton(onPressed: () => Navigator.pop(dialogContext, 'decline'), child: const Text('Refuser')),
          FilledButton.icon(onPressed: () => Navigator.pop(dialogContext, 'accept'),
            icon: const Icon(Icons.check_circle_outline), label: const Text('Accepter')),
        ],
      );
    },
  );

  Future<void> _acceptInbox(Map<String, dynamic> item) async {
    final detail = <String, dynamic>{
      'siteName': item['site_name'], 'siteCity': item['site_city'],
      'siteAddress': item['site_address'], 'inviterName': item['inviter_name'],
      'role': item['role_key'], 'siteStatus':item['site_status'], 'canViewFinances': item['can_view_finances'],
      'canViewDocuments': item['can_view_documents'],
      'canPostObservations': item['can_post_observations'],
      'permissions': item['permission_keys'], 'expiresAt': item['expires_at'],
    };
    final decision = await _showInvitation(detail);
    if (decision == null) return;
    try {
      if (decision == 'accept') {
        await _repository.acceptSiteInvitation(invitationId:item['invitation_id'] as String);
        if (mounted) RenovaFeedback.show(context,message:'Vous avez rejoint le chantier avec succès.',kind:FeedbackKind.success);
      } else {
        await _repository.declineSiteInvitation(item['invitation_id'] as String);
        if (mounted) RenovaFeedback.show(context,message:'Invitation refusée.',kind:FeedbackKind.success);
      }
      _reload();
    } catch (error) {
      if (mounted) RenovaFeedback.show(context,
        message: _message(error), kind: FeedbackKind.error);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Rejoindre un chantier')),
    body: ListView(padding: const EdgeInsets.all(20), children: [
      Card(
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Icon(Icons.qr_code_2_rounded, size: 34),
            const SizedBox(height: 10),
            Text('Entrer un code d’invitation', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
            const SizedBox(height: 6),
            const Text('Utilisez l’adresse e-mail de votre compte RENOVA. Un code ne peut être utilisé qu’une seule fois et expire après 7 jours.'),
            const SizedBox(height: 14),
            TextField(
              controller: _code,
              textCapitalization: TextCapitalization.characters,
              autocorrect: false,
              maxLength: 10,
              inputFormatters: [
                services.FilteringTextInputFormatter.allow(RegExp(r'[A-HJ-NP-Z2-9a-hj-np-z]')),
                services.LengthLimitingTextInputFormatter(10),
              ],
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                labelText: 'Code d’invitation',
                hintText: 'Ex. 7KQ9M2XW5P',
                helperText: '10 caractères maximum',
                counterText: '',
                prefixIcon: Icon(Icons.key_rounded),
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(width: double.infinity, child: FilledButton.icon(
              onPressed: _checking || !RegExp(r'^[A-HJ-NP-Z2-9]{10}$').hasMatch(_code.text.trim().toUpperCase()) ? null : _checkCode,
              icon: _checking ? const SizedBox.square(dimension:18,child:CircularProgressIndicator(strokeWidth:2)) : const Icon(Icons.search),
              label: Text(_checking ? 'Vérification…' : 'Vérifier le code'))),
          ]),
        ),
      ),
      const SizedBox(height: 20),
      Row(children: [
        Expanded(child: Text('Invitations reçues', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800))),
        IconButton(onPressed: _reload, tooltip: 'Actualiser', icon: const Icon(Icons.refresh)),
      ]),
      FutureBuilder<List<Map<String,dynamic>>>(
        future: _pending,
        builder: (context,snapshot) {
          if(snapshot.hasError) return const Padding(padding:EdgeInsets.all(16),child:Text('Les invitations n’ont pas pu être chargées. Réessayez.'));
          if(!snapshot.hasData) return const Padding(padding:EdgeInsets.all(20),child:Center(child:CircularProgressIndicator()));
          final rows=snapshot.data!;
          if(rows.isEmpty) return const Card(child:Padding(padding:EdgeInsets.all(18),child:Text('Aucune invitation en attente. Les nouvelles invitations apparaîtront ici.')));
          return Column(children: [
            for(final item in rows) Card(child:ListTile(
              leading: const CircleAvatar(child:Icon(Icons.construction_rounded)),
              title: Text(item['site_name']?.toString() ?? 'Chantier'),
              subtitle: Text('Invité par ${item['inviter_name'] ?? 'Responsable'} · ${_role(item['role_key']?.toString() ?? '')}'),
              trailing: const Icon(Icons.chevron_right),
              onTap: ()=>_acceptInbox(item),
            )),
          ]);
        },
      ),
      const SizedBox(height:22),
      Text('Historique des invitations',style:Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight:FontWeight.w800)),
      const SizedBox(height:8),
      FutureBuilder<List<Map<String,dynamic>>>(
        future:_history,
        builder:(context,snapshot){
          if(snapshot.hasError)return const Text('L’historique n’a pas pu être chargé.');
          if(!snapshot.hasData)return const Padding(padding:EdgeInsets.all(12),child:Center(child:CircularProgressIndicator()));
          final rows=snapshot.data!.where((r)=>r['invitation_status']!='pending').toList();
          if(rows.isEmpty)return const Card(child:Padding(padding:EdgeInsets.all(16),child:Text('Aucune invitation passée pour le moment.')));
          return Column(children:[
            for(final item in rows)
              Card(child:ListTile(
                leading:Icon(_historyIcon(item['invitation_status']?.toString()??'')),
                title:Text(item['site_name']?.toString()??'Chantier'),
                subtitle:Text('${_role(item['role_key']?.toString()??'')} · ${_historyStatus(item['invitation_status']?.toString()??'')}'),
                trailing:Text(_date(item['created_at']?.toString())),
              )),
          ]);
        },
      ),
    ]),
  );
}

IconData _historyIcon(String status)=>switch(status){'accepted'=>Icons.check_circle_outline,'declined'=>Icons.cancel_outlined,'revoked'=>Icons.block_outlined,'expired'=>Icons.timer_off_outlined,'closed'=>Icons.lock_outline,_=>Icons.info_outline};
String _historyStatus(String status)=>switch(status){'accepted'=>'Acceptée','declined'=>'Refusée','revoked'=>'Révoquée','expired'=>'Expirée','closed'=>'Chantier fermé',_=>status};

String _siteStatus(String status)=>switch(status){'planned'=>'Planifié','active'=>'En cours','paused'=>'En pause','completed'=>'Terminé','archived'=>'Archivé',_=>'Inconnu'};

String _role(String role) => switch(role) {
  'engineer'=>'Ingénieur','architect'=>'Architecte','project_manager'=>'Chef de projet',
  'site_supervisor'=>'Chef de chantier','mason'=>'Maçon','artisan'=>'Artisan',
  'contractor'=>'Entrepreneur','technician'=>'Technicien','supplier'=>'Fournisseur',
  'owner'=>'Propriétaire','client'=>'Client','laborer'=>'Manœuvre',_=>'Membre',
};
List<String> _effectivePermissions(Map<String,dynamic> item) {
  final permissions=(item['permissions'] as List? ?? const []).whereType<String>().toSet();
  final role=(item['role']??item['role_key']??'member').toString();
  permissions.removeAll(['finance.read','documents.read','observations.create']);
  permissions.addAll(['chat.read','chat.post']);
  const taskRoles={'engineer','architect','project_manager','site_supervisor','contractor'};
  if(taskRoles.contains(role))permissions.add('tasks.manage');
  if(item['canPostObservations']==true&&taskRoles.contains(role))permissions.add('reports.publish');
  if(item['canPostObservations']==true&&{'project_manager','site_supervisor','contractor'}.contains(role))permissions.add('sites.manage');
  return permissions.toList()..sort();
}

String _permission(String value) => const {
  'chat.read':'Lire les discussions',
  'chat.post':'Écrire dans les discussions',
  'tasks.manage':'Créer et gérer les tâches',
  'teams.manage':'Gérer les équipes',
  'members.manage':'Administrer les membres',
  'members.read':'Consulter les membres',
  'sites.manage':'Gérer le chantier',
  'reports.publish':'Publier des rapports',
  'observations.create':'Publier des observations',
  'documents.read':'Consulter les documents',
  'documents.manage':'Gérer les documents',
  'finance.read':'Consulter les finances',
  'finance.create':'Créer des dépenses',
  'finance.update':'Modifier les dépenses',
  'finance.approve':'Approuver les dépenses',
}[value] ?? value.replaceAll('.', ' · ').replaceAll('_',' ');
String _date(String? value) {
  final date=DateTime.tryParse(value ?? '');
  if(date==null)return 'Non précisée';
  return '${date.day.toString().padLeft(2,'0')}/${date.month.toString().padLeft(2,'0')}/${date.year}';
}
String _message(Object error) {
  if(error is FunctionException && error.details is Map) {
    final value=(error.details as Map)['error'];
    if(value is String)return value;
  }
  if(error is PostgrestException)return error.message;
  return 'Une erreur est survenue. Vérifiez votre connexion et réessayez.';
}
).hasMatch(cleanCode)) {
        throw const FormatException('Le code doit contenir exactement 10 caractères.');
      }
      final invitation = await _repository.previewSiteInvitation(cleanCode);
      if (!mounted) return;
      final decision = await _showInvitation(invitation);
      if (decision == 'accept') {
        await _repository.acceptSiteInvitation(code: _code.text);
        _code.clear();_reload();
        if (mounted) RenovaFeedback.show(context,message:'Vous avez rejoint le chantier avec succès.',kind:FeedbackKind.success);
      } else if (decision == 'decline') {
        await _repository.declineSiteInvitation(invitation['invitationId'] as String);
        _code.clear();_reload();
        if (mounted) RenovaFeedback.show(context,message:'Invitation refusée.',kind:FeedbackKind.success);
      }
    } catch (error) {
      if (mounted) RenovaFeedback.show(context,
        message: _message(error), kind: FeedbackKind.error);
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  Future<String?> _showInvitation(Map<String, dynamic> item) => showDialog<String>(
    context: context,
    builder: (dialogContext) {
      final permissions = _effectivePermissions(item);
      return AlertDialog(
        title: const Text('Vérifier l’invitation'),
        content: SingleChildScrollView(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text(item['siteName']?.toString() ?? 'Chantier RENOVA',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            Text('Invité par : ${item['inviterName'] ?? 'Responsable du chantier'}'),
            Text('Statut du chantier : ${_siteStatus(item['siteStatus']?.toString() ?? '')}'),
            if ((item['siteCity'] ?? '').toString().isNotEmpty) Text('Ville : ${item['siteCity']}'),
            if ((item['siteAddress'] ?? '').toString().isNotEmpty) Text('Adresse : ${item['siteAddress']}'),
            const Divider(height: 24),
            Text('Rôle : ${_role(item['role']?.toString() ?? '')}'),
            Text('Finances : ${item['canViewFinances'] == true ? 'Consultation autorisée' : 'Non autorisé'}'),
            Text('Documents : ${item['canViewDocuments'] == true ? 'Consultation autorisée' : 'Non autorisé'}'),
            Text('Observations : ${item['canPostObservations'] == true ? 'Publication autorisée' : 'Non autorisé'}'),
            if (permissions.isNotEmpty) ...[
              const SizedBox(height: 10),
              const Text('Autres accès prévus', style: TextStyle(fontWeight: FontWeight.w700)),
              for (final permission in permissions) Text('• ${_permission(permission)}'),
            ],
            const SizedBox(height: 12),
            Text('Expiration : ${_date(item['expiresAt']?.toString())}',
              style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(height: 8),
            const Text('Votre accès ne sera activé qu’après acceptation. Le chantier doit être encore ouvert.'),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Plus tard')),
          TextButton(onPressed: () => Navigator.pop(dialogContext, 'decline'), child: const Text('Refuser')),
          FilledButton.icon(onPressed: () => Navigator.pop(dialogContext, 'accept'),
            icon: const Icon(Icons.check_circle_outline), label: const Text('Accepter')),
        ],
      );
    },
  );

  Future<void> _acceptInbox(Map<String, dynamic> item) async {
    final detail = <String, dynamic>{
      'siteName': item['site_name'], 'siteCity': item['site_city'],
      'siteAddress': item['site_address'], 'inviterName': item['inviter_name'],
      'role': item['role_key'], 'siteStatus':item['site_status'], 'canViewFinances': item['can_view_finances'],
      'canViewDocuments': item['can_view_documents'],
      'canPostObservations': item['can_post_observations'],
      'permissions': item['permission_keys'], 'expiresAt': item['expires_at'],
    };
    final decision = await _showInvitation(detail);
    if (decision == null) return;
    try {
      if (decision == 'accept') {
        await _repository.acceptSiteInvitation(invitationId:item['invitation_id'] as String);
        if (mounted) RenovaFeedback.show(context,message:'Vous avez rejoint le chantier avec succès.',kind:FeedbackKind.success);
      } else {
        await _repository.declineSiteInvitation(item['invitation_id'] as String);
        if (mounted) RenovaFeedback.show(context,message:'Invitation refusée.',kind:FeedbackKind.success);
      }
      _reload();
    } catch (error) {
      if (mounted) RenovaFeedback.show(context,
        message: _message(error), kind: FeedbackKind.error);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Rejoindre un chantier')),
    body: ListView(padding: const EdgeInsets.all(20), children: [
      Card(
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Icon(Icons.qr_code_2_rounded, size: 34),
            const SizedBox(height: 10),
            Text('Entrer un code d’invitation', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
            const SizedBox(height: 6),
            const Text('Utilisez l’adresse e-mail de votre compte RENOVA. Un code ne peut être utilisé qu’une seule fois et expire après 7 jours.'),
            const SizedBox(height: 14),
            TextField(controller: _code, textCapitalization: TextCapitalization.none,
              onChanged: (_) => setState(() {}), autocorrect: false, decoration: const InputDecoration(
                labelText: 'Code d’invitation', prefixIcon: Icon(Icons.key_rounded),
                border: OutlineInputBorder())),
            const SizedBox(height: 12),
            SizedBox(width: double.infinity, child: FilledButton.icon(
              onPressed: _checking || _code.text.trim().isEmpty ? null : _checkCode,
              icon: _checking ? const SizedBox.square(dimension:18,child:CircularProgressIndicator(strokeWidth:2)) : const Icon(Icons.search),
              label: Text(_checking ? 'Vérification…' : 'Vérifier le code'))),
          ]),
        ),
      ),
      const SizedBox(height: 20),
      Row(children: [
        Expanded(child: Text('Invitations reçues', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800))),
        IconButton(onPressed: _reload, tooltip: 'Actualiser', icon: const Icon(Icons.refresh)),
      ]),
      FutureBuilder<List<Map<String,dynamic>>>(
        future: _pending,
        builder: (context,snapshot) {
          if(snapshot.hasError) return const Padding(padding:EdgeInsets.all(16),child:Text('Les invitations n’ont pas pu être chargées. Réessayez.'));
          if(!snapshot.hasData) return const Padding(padding:EdgeInsets.all(20),child:Center(child:CircularProgressIndicator()));
          final rows=snapshot.data!;
          if(rows.isEmpty) return const Card(child:Padding(padding:EdgeInsets.all(18),child:Text('Aucune invitation en attente. Les nouvelles invitations apparaîtront ici.')));
          return Column(children: [
            for(final item in rows) Card(child:ListTile(
              leading: const CircleAvatar(child:Icon(Icons.construction_rounded)),
              title: Text(item['site_name']?.toString() ?? 'Chantier'),
              subtitle: Text('Invité par ${item['inviter_name'] ?? 'Responsable'} · ${_role(item['role_key']?.toString() ?? '')}'),
              trailing: const Icon(Icons.chevron_right),
              onTap: ()=>_acceptInbox(item),
            )),
          ]);
        },
      ),
      const SizedBox(height:22),
      Text('Historique des invitations',style:Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight:FontWeight.w800)),
      const SizedBox(height:8),
      FutureBuilder<List<Map<String,dynamic>>>(
        future:_history,
        builder:(context,snapshot){
          if(snapshot.hasError)return const Text('L’historique n’a pas pu être chargé.');
          if(!snapshot.hasData)return const Padding(padding:EdgeInsets.all(12),child:Center(child:CircularProgressIndicator()));
          final rows=snapshot.data!.where((r)=>r['invitation_status']!='pending').toList();
          if(rows.isEmpty)return const Card(child:Padding(padding:EdgeInsets.all(16),child:Text('Aucune invitation passée pour le moment.')));
          return Column(children:[
            for(final item in rows)
              Card(child:ListTile(
                leading:Icon(_historyIcon(item['invitation_status']?.toString()??'')),
                title:Text(item['site_name']?.toString()??'Chantier'),
                subtitle:Text('${_role(item['role_key']?.toString()??'')} · ${_historyStatus(item['invitation_status']?.toString()??'')}'),
                trailing:Text(_date(item['created_at']?.toString())),
              )),
          ]);
        },
      ),
    ]),
  );
}

IconData _historyIcon(String status)=>switch(status){'accepted'=>Icons.check_circle_outline,'declined'=>Icons.cancel_outlined,'revoked'=>Icons.block_outlined,'expired'=>Icons.timer_off_outlined,'closed'=>Icons.lock_outline,_=>Icons.info_outline};
String _historyStatus(String status)=>switch(status){'accepted'=>'Acceptée','declined'=>'Refusée','revoked'=>'Révoquée','expired'=>'Expirée','closed'=>'Chantier fermé',_=>status};

String _siteStatus(String status)=>switch(status){'planned'=>'Planifié','active'=>'En cours','paused'=>'En pause','completed'=>'Terminé','archived'=>'Archivé',_=>'Inconnu'};

String _role(String role) => switch(role) {
  'engineer'=>'Ingénieur','architect'=>'Architecte','project_manager'=>'Chef de projet',
  'site_supervisor'=>'Chef de chantier','mason'=>'Maçon','artisan'=>'Artisan',
  'contractor'=>'Entrepreneur','technician'=>'Technicien','supplier'=>'Fournisseur',
  'owner'=>'Propriétaire','client'=>'Client','laborer'=>'Manœuvre',_=>'Membre',
};
List<String> _effectivePermissions(Map<String,dynamic> item) {
  final permissions=(item['permissions'] as List? ?? const []).whereType<String>().toSet();
  final role=(item['role']??item['role_key']??'member').toString();
  permissions.removeAll(['finance.read','documents.read','observations.create']);
  permissions.addAll(['chat.read','chat.post']);
  const taskRoles={'engineer','architect','project_manager','site_supervisor','contractor'};
  if(taskRoles.contains(role))permissions.add('tasks.manage');
  if(item['canPostObservations']==true&&taskRoles.contains(role))permissions.add('reports.publish');
  if(item['canPostObservations']==true&&{'project_manager','site_supervisor','contractor'}.contains(role))permissions.add('sites.manage');
  return permissions.toList()..sort();
}

String _permission(String value) => const {
  'chat.read':'Lire les discussions',
  'chat.post':'Écrire dans les discussions',
  'tasks.manage':'Créer et gérer les tâches',
  'teams.manage':'Gérer les équipes',
  'members.manage':'Administrer les membres',
  'members.read':'Consulter les membres',
  'sites.manage':'Gérer le chantier',
  'reports.publish':'Publier des rapports',
  'observations.create':'Publier des observations',
  'documents.read':'Consulter les documents',
  'documents.manage':'Gérer les documents',
  'finance.read':'Consulter les finances',
  'finance.create':'Créer des dépenses',
  'finance.update':'Modifier les dépenses',
  'finance.approve':'Approuver les dépenses',
}[value] ?? value.replaceAll('.', ' · ').replaceAll('_',' ');
String _date(String? value) {
  final date=DateTime.tryParse(value ?? '');
  if(date==null)return 'Non précisée';
  return '${date.day.toString().padLeft(2,'0')}/${date.month.toString().padLeft(2,'0')}/${date.year}';
}
String _message(Object error) {
  if(error is FunctionException && error.details is Map) {
    final value=(error.details as Map)['error'];
    if(value is String)return value;
  }
  if(error is PostgrestException)return error.message;
  return 'Une erreur est survenue. Vérifiez votre connexion et réessayez.';
}
).hasMatch(_code.text.trim().toUpperCase()) ? null : _checkCode,
              icon: _checking ? const SizedBox.square(dimension:18,child:CircularProgressIndicator(strokeWidth:2)) : const Icon(Icons.search),
              label: Text(_checking ? 'Vérification…' : 'Vérifier le code'))),
          ]),
        ),
      ),
      const SizedBox(height: 20),
      Row(children: [
        Expanded(child: Text('Invitations reçues', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800))),
        IconButton(onPressed: _reload, tooltip: 'Actualiser', icon: const Icon(Icons.refresh)),
      ]),
      FutureBuilder<List<Map<String,dynamic>>>(
        future: _pending,
        builder: (context,snapshot) {
          if(snapshot.hasError) return const Padding(padding:EdgeInsets.all(16),child:Text('Les invitations n’ont pas pu être chargées. Réessayez.'));
          if(!snapshot.hasData) return const Padding(padding:EdgeInsets.all(20),child:Center(child:CircularProgressIndicator()));
          final rows=snapshot.data!;
          if(rows.isEmpty) return const Card(child:Padding(padding:EdgeInsets.all(18),child:Text('Aucune invitation en attente. Les nouvelles invitations apparaîtront ici.')));
          return Column(children: [
            for(final item in rows) Card(child:ListTile(
              leading: const CircleAvatar(child:Icon(Icons.construction_rounded)),
              title: Text(item['site_name']?.toString() ?? 'Chantier'),
              subtitle: Text('Invité par ${item['inviter_name'] ?? 'Responsable'} · ${_role(item['role_key']?.toString() ?? '')}'),
              trailing: const Icon(Icons.chevron_right),
              onTap: ()=>_acceptInbox(item),
            )),
          ]);
        },
      ),
      const SizedBox(height:22),
      Text('Historique des invitations',style:Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight:FontWeight.w800)),
      const SizedBox(height:8),
      FutureBuilder<List<Map<String,dynamic>>>(
        future:_history,
        builder:(context,snapshot){
          if(snapshot.hasError)return const Text('L’historique n’a pas pu être chargé.');
          if(!snapshot.hasData)return const Padding(padding:EdgeInsets.all(12),child:Center(child:CircularProgressIndicator()));
          final rows=snapshot.data!.where((r)=>r['invitation_status']!='pending').toList();
          if(rows.isEmpty)return const Card(child:Padding(padding:EdgeInsets.all(16),child:Text('Aucune invitation passée pour le moment.')));
          return Column(children:[
            for(final item in rows)
              Card(child:ListTile(
                leading:Icon(_historyIcon(item['invitation_status']?.toString()??'')),
                title:Text(item['site_name']?.toString()??'Chantier'),
                subtitle:Text('${_role(item['role_key']?.toString()??'')} · ${_historyStatus(item['invitation_status']?.toString()??'')}'),
                trailing:Text(_date(item['created_at']?.toString())),
              )),
          ]);
        },
      ),
    ]),
  );
}

IconData _historyIcon(String status)=>switch(status){'accepted'=>Icons.check_circle_outline,'declined'=>Icons.cancel_outlined,'revoked'=>Icons.block_outlined,'expired'=>Icons.timer_off_outlined,'closed'=>Icons.lock_outline,_=>Icons.info_outline};
String _historyStatus(String status)=>switch(status){'accepted'=>'Acceptée','declined'=>'Refusée','revoked'=>'Révoquée','expired'=>'Expirée','closed'=>'Chantier fermé',_=>status};

String _siteStatus(String status)=>switch(status){'planned'=>'Planifié','active'=>'En cours','paused'=>'En pause','completed'=>'Terminé','archived'=>'Archivé',_=>'Inconnu'};

String _role(String role) => switch(role) {
  'engineer'=>'Ingénieur','architect'=>'Architecte','project_manager'=>'Chef de projet',
  'site_supervisor'=>'Chef de chantier','mason'=>'Maçon','artisan'=>'Artisan',
  'contractor'=>'Entrepreneur','technician'=>'Technicien','supplier'=>'Fournisseur',
  'owner'=>'Propriétaire','client'=>'Client','laborer'=>'Manœuvre',_=>'Membre',
};
List<String> _effectivePermissions(Map<String,dynamic> item) {
  final permissions=(item['permissions'] as List? ?? const []).whereType<String>().toSet();
  final role=(item['role']??item['role_key']??'member').toString();
  permissions.removeAll(['finance.read','documents.read','observations.create']);
  permissions.addAll(['chat.read','chat.post']);
  const taskRoles={'engineer','architect','project_manager','site_supervisor','contractor'};
  if(taskRoles.contains(role))permissions.add('tasks.manage');
  if(item['canPostObservations']==true&&taskRoles.contains(role))permissions.add('reports.publish');
  if(item['canPostObservations']==true&&{'project_manager','site_supervisor','contractor'}.contains(role))permissions.add('sites.manage');
  return permissions.toList()..sort();
}

String _permission(String value) => const {
  'chat.read':'Lire les discussions',
  'chat.post':'Écrire dans les discussions',
  'tasks.manage':'Créer et gérer les tâches',
  'teams.manage':'Gérer les équipes',
  'members.manage':'Administrer les membres',
  'members.read':'Consulter les membres',
  'sites.manage':'Gérer le chantier',
  'reports.publish':'Publier des rapports',
  'observations.create':'Publier des observations',
  'documents.read':'Consulter les documents',
  'documents.manage':'Gérer les documents',
  'finance.read':'Consulter les finances',
  'finance.create':'Créer des dépenses',
  'finance.update':'Modifier les dépenses',
  'finance.approve':'Approuver les dépenses',
}[value] ?? value.replaceAll('.', ' · ').replaceAll('_',' ');
String _date(String? value) {
  final date=DateTime.tryParse(value ?? '');
  if(date==null)return 'Non précisée';
  return '${date.day.toString().padLeft(2,'0')}/${date.month.toString().padLeft(2,'0')}/${date.year}';
}
String _message(Object error) {
  if(error is FunctionException && error.details is Map) {
    final value=(error.details as Map)['error'];
    if(value is String)return value;
  }
  if(error is PostgrestException)return error.message;
  return 'Une erreur est survenue. Vérifiez votre connexion et réessayez.';
}
).hasMatch(cleanCode)) {
        throw const FormatException('Le code doit contenir exactement 10 caractères.');
      }
      final invitation = await _repository.previewSiteInvitation(cleanCode);
      if (!mounted) return;
      final decision = await _showInvitation(invitation);
      if (decision == 'accept') {
        await _repository.acceptSiteInvitation(code: _code.text);
        _code.clear();_reload();
        if (mounted) RenovaFeedback.show(context,message:'Vous avez rejoint le chantier avec succès.',kind:FeedbackKind.success);
      } else if (decision == 'decline') {
        await _repository.declineSiteInvitation(invitation['invitationId'] as String);
        _code.clear();_reload();
        if (mounted) RenovaFeedback.show(context,message:'Invitation refusée.',kind:FeedbackKind.success);
      }
    } catch (error) {
      if (mounted) RenovaFeedback.show(context,
        message: _message(error), kind: FeedbackKind.error);
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  Future<String?> _showInvitation(Map<String, dynamic> item) => showDialog<String>(
    context: context,
    builder: (dialogContext) {
      final permissions = _effectivePermissions(item);
      return AlertDialog(
        title: const Text('Vérifier l’invitation'),
        content: SingleChildScrollView(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text(item['siteName']?.toString() ?? 'Chantier RENOVA',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            Text('Invité par : ${item['inviterName'] ?? 'Responsable du chantier'}'),
            Text('Statut du chantier : ${_siteStatus(item['siteStatus']?.toString() ?? '')}'),
            if ((item['siteCity'] ?? '').toString().isNotEmpty) Text('Ville : ${item['siteCity']}'),
            if ((item['siteAddress'] ?? '').toString().isNotEmpty) Text('Adresse : ${item['siteAddress']}'),
            const Divider(height: 24),
            Text('Rôle : ${_role(item['role']?.toString() ?? '')}'),
            Text('Finances : ${item['canViewFinances'] == true ? 'Consultation autorisée' : 'Non autorisé'}'),
            Text('Documents : ${item['canViewDocuments'] == true ? 'Consultation autorisée' : 'Non autorisé'}'),
            Text('Observations : ${item['canPostObservations'] == true ? 'Publication autorisée' : 'Non autorisé'}'),
            if (permissions.isNotEmpty) ...[
              const SizedBox(height: 10),
              const Text('Autres accès prévus', style: TextStyle(fontWeight: FontWeight.w700)),
              for (final permission in permissions) Text('• ${_permission(permission)}'),
            ],
            const SizedBox(height: 12),
            Text('Expiration : ${_date(item['expiresAt']?.toString())}',
              style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(height: 8),
            const Text('Votre accès ne sera activé qu’après acceptation. Le chantier doit être encore ouvert.'),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Plus tard')),
          TextButton(onPressed: () => Navigator.pop(dialogContext, 'decline'), child: const Text('Refuser')),
          FilledButton.icon(onPressed: () => Navigator.pop(dialogContext, 'accept'),
            icon: const Icon(Icons.check_circle_outline), label: const Text('Accepter')),
        ],
      );
    },
  );

  Future<void> _acceptInbox(Map<String, dynamic> item) async {
    final detail = <String, dynamic>{
      'siteName': item['site_name'], 'siteCity': item['site_city'],
      'siteAddress': item['site_address'], 'inviterName': item['inviter_name'],
      'role': item['role_key'], 'siteStatus':item['site_status'], 'canViewFinances': item['can_view_finances'],
      'canViewDocuments': item['can_view_documents'],
      'canPostObservations': item['can_post_observations'],
      'permissions': item['permission_keys'], 'expiresAt': item['expires_at'],
    };
    final decision = await _showInvitation(detail);
    if (decision == null) return;
    try {
      if (decision == 'accept') {
        await _repository.acceptSiteInvitation(invitationId:item['invitation_id'] as String);
        if (mounted) RenovaFeedback.show(context,message:'Vous avez rejoint le chantier avec succès.',kind:FeedbackKind.success);
      } else {
        await _repository.declineSiteInvitation(item['invitation_id'] as String);
        if (mounted) RenovaFeedback.show(context,message:'Invitation refusée.',kind:FeedbackKind.success);
      }
      _reload();
    } catch (error) {
      if (mounted) RenovaFeedback.show(context,
        message: _message(error), kind: FeedbackKind.error);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Rejoindre un chantier')),
    body: ListView(padding: const EdgeInsets.all(20), children: [
      Card(
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Icon(Icons.qr_code_2_rounded, size: 34),
            const SizedBox(height: 10),
            Text('Entrer un code d’invitation', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
            const SizedBox(height: 6),
            const Text('Utilisez l’adresse e-mail de votre compte RENOVA. Un code ne peut être utilisé qu’une seule fois et expire après 7 jours.'),
            const SizedBox(height: 14),
            TextField(controller: _code, textCapitalization: TextCapitalization.none,
              onChanged: (_) => setState(() {}), autocorrect: false, decoration: const InputDecoration(
                labelText: 'Code d’invitation', prefixIcon: Icon(Icons.key_rounded),
                border: OutlineInputBorder())),
            const SizedBox(height: 12),
            SizedBox(width: double.infinity, child: FilledButton.icon(
              onPressed: _checking || _code.text.trim().isEmpty ? null : _checkCode,
              icon: _checking ? const SizedBox.square(dimension:18,child:CircularProgressIndicator(strokeWidth:2)) : const Icon(Icons.search),
              label: Text(_checking ? 'Vérification…' : 'Vérifier le code'))),
          ]),
        ),
      ),
      const SizedBox(height: 20),
      Row(children: [
        Expanded(child: Text('Invitations reçues', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800))),
        IconButton(onPressed: _reload, tooltip: 'Actualiser', icon: const Icon(Icons.refresh)),
      ]),
      FutureBuilder<List<Map<String,dynamic>>>(
        future: _pending,
        builder: (context,snapshot) {
          if(snapshot.hasError) return const Padding(padding:EdgeInsets.all(16),child:Text('Les invitations n’ont pas pu être chargées. Réessayez.'));
          if(!snapshot.hasData) return const Padding(padding:EdgeInsets.all(20),child:Center(child:CircularProgressIndicator()));
          final rows=snapshot.data!;
          if(rows.isEmpty) return const Card(child:Padding(padding:EdgeInsets.all(18),child:Text('Aucune invitation en attente. Les nouvelles invitations apparaîtront ici.')));
          return Column(children: [
            for(final item in rows) Card(child:ListTile(
              leading: const CircleAvatar(child:Icon(Icons.construction_rounded)),
              title: Text(item['site_name']?.toString() ?? 'Chantier'),
              subtitle: Text('Invité par ${item['inviter_name'] ?? 'Responsable'} · ${_role(item['role_key']?.toString() ?? '')}'),
              trailing: const Icon(Icons.chevron_right),
              onTap: ()=>_acceptInbox(item),
            )),
          ]);
        },
      ),
      const SizedBox(height:22),
      Text('Historique des invitations',style:Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight:FontWeight.w800)),
      const SizedBox(height:8),
      FutureBuilder<List<Map<String,dynamic>>>(
        future:_history,
        builder:(context,snapshot){
          if(snapshot.hasError)return const Text('L’historique n’a pas pu être chargé.');
          if(!snapshot.hasData)return const Padding(padding:EdgeInsets.all(12),child:Center(child:CircularProgressIndicator()));
          final rows=snapshot.data!.where((r)=>r['invitation_status']!='pending').toList();
          if(rows.isEmpty)return const Card(child:Padding(padding:EdgeInsets.all(16),child:Text('Aucune invitation passée pour le moment.')));
          return Column(children:[
            for(final item in rows)
              Card(child:ListTile(
                leading:Icon(_historyIcon(item['invitation_status']?.toString()??'')),
                title:Text(item['site_name']?.toString()??'Chantier'),
                subtitle:Text('${_role(item['role_key']?.toString()??'')} · ${_historyStatus(item['invitation_status']?.toString()??'')}'),
                trailing:Text(_date(item['created_at']?.toString())),
              )),
          ]);
        },
      ),
    ]),
  );
}

IconData _historyIcon(String status)=>switch(status){'accepted'=>Icons.check_circle_outline,'declined'=>Icons.cancel_outlined,'revoked'=>Icons.block_outlined,'expired'=>Icons.timer_off_outlined,'closed'=>Icons.lock_outline,_=>Icons.info_outline};
String _historyStatus(String status)=>switch(status){'accepted'=>'Acceptée','declined'=>'Refusée','revoked'=>'Révoquée','expired'=>'Expirée','closed'=>'Chantier fermé',_=>status};

String _siteStatus(String status)=>switch(status){'planned'=>'Planifié','active'=>'En cours','paused'=>'En pause','completed'=>'Terminé','archived'=>'Archivé',_=>'Inconnu'};

String _role(String role) => switch(role) {
  'engineer'=>'Ingénieur','architect'=>'Architecte','project_manager'=>'Chef de projet',
  'site_supervisor'=>'Chef de chantier','mason'=>'Maçon','artisan'=>'Artisan',
  'contractor'=>'Entrepreneur','technician'=>'Technicien','supplier'=>'Fournisseur',
  'owner'=>'Propriétaire','client'=>'Client','laborer'=>'Manœuvre',_=>'Membre',
};
List<String> _effectivePermissions(Map<String,dynamic> item) {
  final permissions=(item['permissions'] as List? ?? const []).whereType<String>().toSet();
  final role=(item['role']??item['role_key']??'member').toString();
  permissions.removeAll(['finance.read','documents.read','observations.create']);
  permissions.addAll(['chat.read','chat.post']);
  const taskRoles={'engineer','architect','project_manager','site_supervisor','contractor'};
  if(taskRoles.contains(role))permissions.add('tasks.manage');
  if(item['canPostObservations']==true&&taskRoles.contains(role))permissions.add('reports.publish');
  if(item['canPostObservations']==true&&{'project_manager','site_supervisor','contractor'}.contains(role))permissions.add('sites.manage');
  return permissions.toList()..sort();
}

String _permission(String value) => const {
  'chat.read':'Lire les discussions',
  'chat.post':'Écrire dans les discussions',
  'tasks.manage':'Créer et gérer les tâches',
  'teams.manage':'Gérer les équipes',
  'members.manage':'Administrer les membres',
  'members.read':'Consulter les membres',
  'sites.manage':'Gérer le chantier',
  'reports.publish':'Publier des rapports',
  'observations.create':'Publier des observations',
  'documents.read':'Consulter les documents',
  'documents.manage':'Gérer les documents',
  'finance.read':'Consulter les finances',
  'finance.create':'Créer des dépenses',
  'finance.update':'Modifier les dépenses',
  'finance.approve':'Approuver les dépenses',
}[value] ?? value.replaceAll('.', ' · ').replaceAll('_',' ');
String _date(String? value) {
  final date=DateTime.tryParse(value ?? '');
  if(date==null)return 'Non précisée';
  return '${date.day.toString().padLeft(2,'0')}/${date.month.toString().padLeft(2,'0')}/${date.year}';
}
String _message(Object error) {
  if(error is FunctionException && error.details is Map) {
    final value=(error.details as Map)['error'];
    if(value is String)return value;
  }
  if(error is PostgrestException)return error.message;
  return 'Une erreur est survenue. Vérifiez votre connexion et réessayez.';
}
