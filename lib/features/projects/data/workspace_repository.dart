import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

class OrganizationSummary {
  const OrganizationSummary({
    required this.id,
    required this.name,
    required this.type,
    required this.roleKey,
    this.city,
  });
  final String id;
  final String name;
  final String type;
  final String roleKey;
  final String? city;

  bool get canManageProjects =>
      const {'owner', 'admin', 'project_manager'}.contains(roleKey);

  factory OrganizationSummary.fromJson(
    Map<String, dynamic> json,
    String roleKey,
  ) => OrganizationSummary(
    id: json['id'] as String,
    name: json['name'] as String,
    type: json['organization_type'] as String? ?? 'company',
    city: json['city'] as String?,
    roleKey: roleKey,
  );
}

class ProjectSummary {
  const ProjectSummary({
    required this.id,
    required this.organizationId,
    required this.name,
    required this.status,
    this.description,
    this.budget,
    this.currencyCode = 'XAF',
  });
  final String id;
  final String organizationId;
  final String name;
  final String status;
  final String? description;
  final num? budget;
  final String currencyCode;

  factory ProjectSummary.fromJson(Map<String, dynamic> json) => ProjectSummary(
    id: json['id'] as String,
    organizationId: json['organization_id'] as String,
    name: json['name'] as String,
    status: json['status'] as String,
    description: json['description'] as String?,
    budget: json['budget'] as num?,
    currencyCode: json['currency_code'] as String? ?? 'XAF',
  );
}

class ConstructionSiteSummary {
  const ConstructionSiteSummary({
    required this.id,
    required this.name,
    required this.status,
    this.address,
    this.city,
  });
  final String id;
  final String name;
  final String status;
  final String? address;
  final String? city;

  factory ConstructionSiteSummary.fromJson(Map<String, dynamic> json) =>
      ConstructionSiteSummary(
        id: json['id'] as String,
        name: json['name'] as String,
        status: json['status'] as String,
        address: json['address'] as String?,
        city: json['city'] as String?,
      );
}

class SiteAccessSummary {
  const SiteAccessSummary({
    required this.site,
    required this.roleKey,
    required this.canViewDocuments,
    required this.canViewFinances,
    required this.canPostObservations,
  });
  final ConstructionSiteSummary site;
  final String roleKey;
  final bool canViewDocuments;
  final bool canViewFinances;
  final bool canPostObservations;
}

class SiteReportVersionSummary {
  const SiteReportVersionSummary({
    required this.id,
    required this.reportId,
    required this.versionNumber,
    required this.title,
    required this.body,
    required this.status,
    required this.publishedAt,
    this.progressPercent,
  });
  final String id;
  final String reportId;
  final int versionNumber;
  final String title;
  final String body;
  final String status;
  final DateTime? publishedAt;
  final num? progressPercent;
}

class SiteMilestoneSummary {
  const SiteMilestoneSummary({
    required this.id,
    required this.title,
    required this.status,
    required this.progressPercent,
    required this.weightPercent,
    this.dueOn,
  });
  final String id, title, status;
  final double progressPercent, weightPercent;
  final String? dueOn;
}

class SiteObservationSummary {
  const SiteObservationSummary({
    required this.id,
    required this.body,
    required this.authorId,
    required this.createdAt,
    this.responseBody,
    this.respondedAt,
  });
  final String id;
  final String body;
  final String authorId;
  final DateTime createdAt;
  final String? responseBody;
  final DateTime? respondedAt;
}

class SiteTaskSummary {
  const SiteTaskSummary({
    required this.id,
    required this.title,
    required this.status,
    required this.priority,
    this.description,
    this.startsOn,
    this.dueOn,
    this.assignedTo,
  });
  final String id, title, status, priority;
  final String? description, startsOn, dueOn, assignedTo;
  factory SiteTaskSummary.fromJson(Map<String, dynamic> row) => SiteTaskSummary(
    id: row['id'] as String,
    title: row['title'] as String,
    status: row['status'] as String,
    priority: row['priority'] as String,
    description: row['description'] as String?,
    startsOn: row['starts_on'] as String?,
    dueOn: row['due_on'] as String?,
    assignedTo: row['assigned_to'] as String?,
  );
}

class WorkspaceRepository {
  WorkspaceRepository(this._client);
  final SupabaseClient _client;

  Future<List<OrganizationSummary>> organizations() async {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) throw const AuthException('Session expirée.');
    final memberships = await _client
        .from('organization_members')
        .select('organization_id, role_key')
        .eq('user_id', userId)
        .eq('status', 'active');
    if (memberships.isEmpty) return const [];
    final roles = {
      for (final row in memberships)
        row['organization_id'] as String: row['role_key'] as String,
    };
    final rows = await _client
        .from('organizations')
        .select('id, name, organization_type, city')
        .inFilter('id', roles.keys.toList())
        .order('name');
    return rows
        .map((row) => OrganizationSummary.fromJson(row, roles[row['id']]!))
        .toList();
  }

  Future<OrganizationSummary> createOrganization({
    required String name,
    required String type,
    String? city,
  }) async {
    final user = _client.auth.currentUser;
    if (user == null) throw const AuthException('Session expirée.');
    final response = await _client.rpc(
      'create_organization',
      params: {
        'p_name': name.trim(),
        'p_organization_type': type,
        'p_city': _nullable(city),
      },
    );
    if (response is! Map) {
      throw const FormatException(
        'Le serveur n’a pas confirmé la création de l’organisation.',
      );
    }
    return OrganizationSummary.fromJson(
      Map<String, dynamic>.from(response),
      'owner',
    );
  }

  Future<List<ProjectSummary>> projects(String organizationId) async {
    final rows = await _client
        .from('projects')
        .select(
          'id, organization_id, name, status, description, budget, currency_code',
        )
        .eq('organization_id', organizationId)
        .order('created_at', ascending: false);
    return rows.map(ProjectSummary.fromJson).toList();
  }

  Future<ProjectSummary> createProject({
    required OrganizationSummary organization,
    required String name,
    String? description,
    num? budget,
  }) async {
    final user = _client.auth.currentUser;
    if (user == null) throw const AuthException('Session expirée.');
    final row = await _client
        .from('projects')
        .insert({
          'organization_id': organization.id,
          'name': name.trim(),
          'description': _nullable(description),
          'budget': budget,
          'created_by': user.id,
        })
        .select(
          'id, organization_id, name, status, description, budget, currency_code',
        )
        .single();
    return ProjectSummary.fromJson(row);
  }

  Future<List<ConstructionSiteSummary>> sites(String projectId) async {
    final rows = await _client
        .from('construction_sites')
        .select('id, name, status, address, city')
        .eq('project_id', projectId)
        .order('created_at', ascending: false);
    return rows.map(ConstructionSiteSummary.fromJson).toList();
  }

  Future<ConstructionSiteSummary> createSite({
    required ProjectSummary project,
    required String name,
    String? address,
    String? city,
  }) async {
    final user = _client.auth.currentUser;
    if (user == null) throw const AuthException('Session expirée.');
    final row = await _client
        .from('construction_sites')
        .insert({
          'organization_id': project.organizationId,
          'project_id': project.id,
          'name': name.trim(),
          'address': _nullable(address),
          'city': _nullable(city),
          'created_by': user.id,
        })
        .select('id, name, status, address, city')
        .single();
    return ConstructionSiteSummary.fromJson(row);
  }

  Future<String> createOwnerInvitation({
    required ConstructionSiteSummary site,
    required String email,
    required bool canViewFinances,
    required bool canViewDocuments,
    required bool canPostObservations,
  }) async {
    final response = await _client.functions.invoke(
      'create-site-invitation',
      body: {
        'siteId': site.id,
        'email': email.trim(),
        'role': 'owner',
        'canViewFinances': canViewFinances,
        'canViewDocuments': canViewDocuments,
        'canPostObservations': canPostObservations,
      },
    );
    final data = response.data;
    if (data is! Map || data['invitationUrl'] is! String) {
      throw const FormatException(
        'Le service n’a pas retourné de lien d’invitation.',
      );
    }
    return data['invitationUrl'] as String;
  }

  Future<List<SiteAccessSummary>> mySiteAccess() async {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) throw const AuthException('Session expirée.');
    final rows = await _client
        .from('site_members')
        .select(
          'site_id, role_key, can_view_documents, can_view_finances, can_post_observations, construction_sites!inner(id, name, status, address, city)',
        )
        .eq('user_id', userId)
        .eq('status', 'active')
        .order('joined_at', ascending: false);
    return rows.map((row) {
      final siteRow = Map<String, dynamic>.from(
        row['construction_sites'] as Map,
      );
      return SiteAccessSummary(
        site: ConstructionSiteSummary.fromJson(siteRow),
        roleKey: row['role_key'] as String,
        canViewDocuments: row['can_view_documents'] as bool,
        canViewFinances: row['can_view_finances'] as bool,
        canPostObservations: row['can_post_observations'] as bool,
      );
    }).toList();
  }

  Future<List<SiteTaskSummary>> tasks(String siteId) async {
    final rows = await _client
        .from('site_tasks')
        .select('id,title,status,priority,description,starts_on,due_on,assigned_to')
        .eq('site_id', siteId)
        .order('due_on');
    return rows.map(SiteTaskSummary.fromJson).toList();
  }

  Future<Map<String,dynamic>> siteTaskDashboard(String siteId) async {
    final result=await _client.rpc('site_task_dashboard',params:{'p_site_id':siteId});
    if(result is! Map)return const <String,dynamic>{};
    return Map<String,dynamic>.from(result);
  }

  Future<Set<String>> myAssignedTaskIds(String siteId) async {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) throw const AuthException('Session expirée.');
    final rows = await _client
        .from('site_task_assignments')
        .select('task_id')
        .eq('site_id', siteId)
        .eq('user_id', userId);
    return rows.map((row) => row['task_id'].toString()).toSet();
  }

  Future<void> createTask({
    required SiteAccessSummary access,
    required String title,
    String? description,
    String? startsOn,
    String? dueOn,
    String priority = 'normal',
  }) async {
    if (_client.auth.currentUser == null) throw const AuthException('Session expirée.');
    await _client.rpc('create_site_task', params: {
      'p_site_id': access.site.id,
      'p_title': title.trim(),
      'p_description': _nullable(description),
      'p_starts_on': startsOn,
      'p_due_on': dueOn,
      'p_priority': priority,
    });
  }


  Future<void> updateTaskDetails({
    required String taskId,
    required String title,
    String? description,
    String? startsOn,
    String? dueOn,
    required String priority,
  }) async {
    final cleanTitle = title.trim();
    if (cleanTitle.length < 3) {
      throw ArgumentError.value(title, 'title', 'Intitulé trop court.');
    }
    if (!const {'low', 'normal', 'high', 'urgent'}.contains(priority)) {
      throw ArgumentError.value(priority, 'priority');
    }
    final start = startsOn == null ? null : DateTime.tryParse(startsOn);
    final due = dueOn == null ? null : DateTime.tryParse(dueOn);
    if ((startsOn != null && start == null) || (dueOn != null && due == null)) {
      throw const FormatException('Date invalide.');
    }
    if (start != null && due != null && start.isAfter(due)) {
      throw ArgumentError('L’échéance doit être postérieure au début.');
    }
    await _client.rpc('update_site_task_details', params: {
      'p_task_id': taskId,
      'p_title': cleanTitle,
      'p_description': _nullable(description),
      'p_starts_on': startsOn,
      'p_due_on': dueOn,
      'p_priority': priority,
    });
  }


  Future<void> updateTaskPriority(String taskId, String priority) async {
    if (!const {'low', 'normal', 'high', 'urgent'}.contains(priority)) {
      throw ArgumentError.value(priority, 'priority');
    }
    await _client.rpc('update_site_task_priority', params: {
      'p_task_id': taskId,
      'p_priority': priority,
    });
  }

  Future<SiteAccessSummary?> siteAccess(String siteId) async {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) throw const AuthException('Session expirée.');
    final row = await _client
        .from('site_members')
        .select(
          'site_id, role_key, can_view_documents, can_view_finances, can_post_observations, construction_sites!inner(id, name, status, address, city)',
        )
        .eq('site_id', siteId)
        .eq('user_id', userId)
        .eq('status', 'active')
        .maybeSingle();
    if (row == null) return null;
    return SiteAccessSummary(
      site: ConstructionSiteSummary.fromJson(
        Map<String, dynamic>.from(row['construction_sites'] as Map),
      ),
      roleKey: row['role_key'] as String,
      canViewDocuments: row['can_view_documents'] as bool,
      canViewFinances: row['can_view_finances'] as bool,
      canPostObservations: row['can_post_observations'] as bool,
    );
  }

  Future<List<SiteMilestoneSummary>> milestones(String siteId) async {
    final rows = await _client
        .from('site_milestones')
        .select('id,title,status,progress_percent,weight_percent,due_on')
        .eq('site_id', siteId)
        .neq('status', 'cancelled')
        .order('due_on');
    return rows.map((row) => SiteMilestoneSummary(
      id: row['id'] as String,
      title: row['title'] as String,
      status: row['status'] as String,
      progressPercent: (row['progress_percent'] as num).toDouble(),
      weightPercent: (row['weight_percent'] as num).toDouble(),
      dueOn: row['due_on'] as String?,
    )).toList();
  }

  Future<num?> siteOverallProgress(String siteId) async {
    final row = await _client
        .from('construction_sites')
        .select('overall_progress_percent')
        .eq('id', siteId)
        .maybeSingle();
    return row?['overall_progress_percent'] as num?;
  }

  Future<void> createSiteMilestone({
    required String siteId,
    required String title,
    required double weightPercent,
    String? startsOn,
    String? dueOn,
    String? description,
  }) async {
    await _client.rpc('create_site_milestone', params: {
      'p_site_id': siteId,
      'p_title': title.trim(),
      'p_weight_percent': weightPercent,
      'p_starts_on': startsOn,
      'p_due_on': dueOn,
      'p_description': description,
    });
  }

  Future<void> updateMilestoneProgress({
    required String milestoneId,
    required double progressPercent,
    String? status,
  }) async {
    await _client.rpc('update_site_milestone', params: {
      'p_milestone_id': milestoneId,
      'p_status': status,
      'p_progress_percent': progressPercent,
      'p_weight_percent': null,
      'p_due_on': null,
    });
  }

  Future<List<SiteReportVersionSummary>> reportVersions(String siteId) async {
    final rows = await _client
        .from('site_report_versions')
        .select(
          'id, report_id, version_number, title, body, status, progress_percent, published_at, site_reports!inner(site_id)',
        )
        .eq('site_reports.site_id', siteId)
        .order('published_at', ascending: false);
    return rows
        .map(
          (row) => SiteReportVersionSummary(
            id: row['id'] as String,
            reportId: row['report_id'] as String,
            versionNumber: row['version_number'] as int,
            title: row['title'] as String,
            body: row['body'] as String,
            status: row['status'] as String,
            progressPercent: row['progress_percent'] as num?,
            publishedAt: DateTime.tryParse(
              row['published_at'] as String? ?? '',
            ),
          ),
        )
        .toList();
  }

  Future<bool> canPublishReports(String siteId) async =>
      await _client.rpc(
        'has_site_permission',
        params: {'p_site_id': siteId, 'p_permission': 'reports.publish'},
      ) ==
      true;

  Future<void> publishReport({
    required String siteId,
    required String title,
    required String body,
    double? progressPercent,
  }) async {
    await _client.rpc(
      'create_and_publish_site_report',
      params: {
        'p_site_id': siteId,
        'p_title': title.trim(),
        'p_body': body.trim(),
        'p_progress_percent': progressPercent,
      },
    );
  }

  Future<List<Map<String, dynamic>>> reportMedia(String reportVersionId) async {
    final rows = await _client.from('site_report_media')
        .select('id,storage_path,media_type,caption,created_at')
        .eq('report_version_id', reportVersionId)
        .eq('media_type', 'photo')
        .order('created_at');
    final media = <Map<String, dynamic>>[];
    for (final row in rows) {
      final path = row['storage_path'] as String;
      final url = await _client.storage.from('construction-site-reports')
          .createSignedUrl(path, 1800);
      media.add({...Map<String, dynamic>.from(row), 'signed_url': url});
    }
    return media;
  }

  Future<List<SiteObservationSummary>> observations(
    String reportVersionId,
  ) async {
    final rows = await _client
        .from('site_observations')
        .select('id, body, author_id, created_at, response_body, responded_at')
        .eq('report_version_id', reportVersionId)
        .order('created_at');
    return rows
        .map(
          (row) => SiteObservationSummary(
            id: row['id'] as String,
            body: row['body'] as String,
            authorId: row['author_id'] as String,
            createdAt: DateTime.parse(row['created_at'] as String),
            responseBody: row['response_body'] as String?,
            respondedAt: row['responded_at'] == null
                ? null
                : DateTime.parse(row['responded_at'] as String),
          ),
        )
        .toList();
  }

  Future<void> addObservation({
    required String reportVersionId,
    required String body,
  }) async {
    final user = _client.auth.currentUser;
    if (user == null) throw const AuthException('Session expirée.');
    await _client.from('site_observations').insert({
      'report_version_id': reportVersionId,
      'author_id': user.id,
      'body': body.trim(),
    });
  }

  Future<void> publishMilestoneReport({
    required String milestoneId,
    required String title,
    required String body,
    double? progressPercent,
  }) async {
    await _client.rpc('publish_milestone_report', params: {
      'p_milestone_id': milestoneId,
      'p_title': title.trim(),
      'p_body': body.trim(),
      'p_progress_percent': progressPercent,
    });
  }

  Future<void> respondToObservation({
    required String observationId,
    required String response,
  }) async {
    await _client.rpc(
      'respond_to_site_observation',
      params: {
        'p_observation_id': observationId,
        'p_response_body': response.trim(),
      },
    );
  }

  Future<bool> hasAcknowledged(String reportVersionId) async {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) return false;
    final row = await _client
        .from('site_report_acknowledgements')
        .select('id')
        .eq('report_version_id', reportVersionId)
        .eq('user_id', userId)
        .maybeSingle();
    return row != null;
  }

  Future<void> acknowledgeReport(String reportVersionId) async {
    await _client.rpc(
      'acknowledge_site_report',
      params: {'p_report_version_id': reportVersionId},
    );
  }


  Future<Map<String, dynamic>> createSiteInvitation({
    required String siteId,
    required String email,
    required String role,
    bool canViewFinances = false,
    bool canViewDocuments = true,
    bool canPostObservations = false,
    List<String> permissionKeys = const [],
  }) async {
    final response = await _client.functions.invoke(
      'create-site-invitation',
      body: {
        'siteId': siteId,
        'email': email.trim(),
        'role': role,
        'canViewFinances': canViewFinances,
        'canViewDocuments': canViewDocuments,
        'canPostObservations': canPostObservations,
        'permissionKeys': permissionKeys,
      },
    );
    if (response.data is! Map) {
      throw const FormatException('Le serveur n’a pas confirmé l’invitation.');
    }
    return Map<String, dynamic>.from(response.data as Map);
  }

  Future<List<Map<String, dynamic>>> mySiteInvitations() async {
    final rows = await _client.rpc('my_site_invitations');
    return (rows as List).map((row) => Map<String, dynamic>.from(row as Map)).toList();
  }

  Future<List<Map<String,dynamic>>> mySiteInvitationHistory() async {
    final rows=await _client.rpc('my_site_invitation_history');
    return (rows as List).map((r)=>Map<String,dynamic>.from(r as Map)).toList();
  }

  Future<List<Map<String,dynamic>>> sitePendingInvitations(String siteId) async {
    final rows=await _client.rpc('site_pending_invitations',params:{'p_site_id':siteId});
    return (rows as List).map((r)=>Map<String,dynamic>.from(r as Map)).toList();
  }

  Future<void> revokeSiteInvitation(String invitationId) async {
    await _client.rpc('revoke_site_invitation',params:{'p_invitation_id':invitationId});
  }

  Future<Map<String, dynamic>> previewSiteInvitation(String code) async {
    final response = await _client.functions.invoke(
      'preview-site-invitation',
      body: {'code': code.trim()},
    );
    if (response.data is! Map) {
      throw const FormatException('Le serveur n’a pas retourné les détails de l’invitation.');
    }
    return Map<String, dynamic>.from(response.data as Map);
  }

  Future<void> declineSiteInvitation(String invitationId) async {
    await _client.rpc('decline_site_invitation',params:{'p_invitation_id':invitationId});
  }

  Future<void> acceptSiteInvitation({String? invitationId, String? code}) async {
    if (invitationId == null && code == null) {
      throw ArgumentError('Une invitation ou un code est requis.');
    }
    await _client.functions.invoke('accept-site-invitation', body: {
      if (invitationId != null) 'invitationId': invitationId,
      if (code != null) 'code': code.trim(),
    });
  }

  Future<void> setSiteLifecycle({
    required String siteId,
    required String status,
    required String reason,
  }) async {
    await _client.rpc('set_site_lifecycle', params: {
      'p_site_id': siteId,
      'p_status': status,
      'p_reason': reason.trim(),
    });
  }


  Future<bool> canManageSiteMembers(String siteId) async {
    return await _client.rpc('can_manage_site_members',params:{'p_site_id':siteId}) as bool;
  }

  Future<List<Map<String,dynamic>>> siteMemberDirectory(String siteId) async {
    final rows=await _client.rpc('site_member_directory',params:{'p_site_id':siteId});
    return (rows as List).map((r)=>Map<String,dynamic>.from(r as Map)).toList();
  }

  Future<List<Map<String,dynamic>>> siteMemberWorkHistory(String siteId,String userId) async {
    final rows=await _client.rpc('site_member_work_history',params:{
      'p_site_id':siteId,'p_user_id':userId,
    });
    return (rows as List).map((r)=>Map<String,dynamic>.from(r as Map)).toList();
  }

  Future<List<String>> siteMemberPermissions(String siteId,String userId) async {
    final rows=await _client.from('site_member_permissions')
      .select('permission_key').eq('site_id',siteId).eq('user_id',userId);
    return rows.map((r)=>r['permission_key'] as String).toList();
  }

  Future<void> setSiteMemberPermission({
    required String siteId,required String userId,
    required String permission,required bool granted,
  }) async {
    await _client.rpc('set_site_member_permission',params:{
      'p_site_id':siteId,'p_user_id':userId,
      'p_permission_key':permission,'p_granted':granted,
    });
  }


  Future<void> setSiteMemberRole({
    required String siteId,required String userId,required String role,
  }) async {
    await _client.rpc('set_site_member_role',params:{
      'p_site_id':siteId,'p_user_id':userId,'p_role_key':role,
    });
  }

  Future<void> removeSiteMember({
    required String siteId,required String userId,required String reason,
  }) async {
    await _client.rpc('remove_site_member',params:{
      'p_site_id':siteId,'p_user_id':userId,'p_reason':reason.trim(),
    });
  }

  Future<List<Map<String, dynamic>>> siteTeams(String siteId) async {
    final rows = await _client.from('site_teams')
        .select('id,site_id,name,description,leader_user_id,created_at,site_team_members(user_id,team_role)')
        .eq('site_id', siteId).order('name');
    return rows.map((row) => Map<String, dynamic>.from(row)).toList();
  }

  Future<String> createSiteTeam({
    required String siteId,
    required String name,
    String? description,
  }) async {
    final result = await _client.rpc('create_site_team', params: {
      'p_site_id': siteId,
      'p_name': name.trim(),
      'p_description': description?.trim(),
    });
    return result as String;
  }

  Future<void> setSiteTeamMember({
    required String teamId,
    required String userId,
    required bool added,
    String role = 'member',
  }) async {
    await _client.rpc('set_site_team_member', params: {
      'p_team_id': teamId,
      'p_user_id': userId,
      'p_added': added,
      'p_team_role': role,
    });
  }

  Future<int> assignSiteTask({
    required String taskId,
    List<String> userIds = const [],
    List<String> teamIds = const [],
    List<String> roleKeys = const [],
  }) async {
    final result = await _client.rpc('assign_site_task', params: {
      'p_task_id': taskId,
      'p_user_ids': userIds,
      'p_team_ids': teamIds,
      'p_role_keys': roleKeys,
    });
    return result as int;
  }


  Future<String> uploadTaskEvidence({
    required String siteId,required String taskId,
    required String fileName,required String mimeType,required Uint8List bytes,
  }) async {
    if(bytes.isEmpty||bytes.length>25*1024*1024)throw ArgumentError('La preuve doit peser au maximum 25 Mo.');
    final userId=_client.auth.currentUser?.id;
    if(userId==null)throw const AuthException('Session expirée.');
    const allowed={'image/jpeg','image/png','image/webp','application/pdf'};
    if(!allowed.contains(mimeType))throw ArgumentError('Format de preuve non autorisé.');
    final safe=fileName.replaceAll(RegExp(r'[^A-Za-z0-9._-]'),'_');
    final path='$siteId/$taskId/$userId/${DateTime.now().microsecondsSinceEpoch}_$safe';
    await _client.storage.from('site-task-evidence').uploadBinary(path,bytes,
      fileOptions:FileOptions(contentType:mimeType,upsert:false));
    return path;
  }

  Future<void> respondToAssignedTask({
    required String assignmentId,
    required String status,
    String? note,
    String? evidencePath,
  }) async {
    await _client.rpc('respond_site_task', params: {
      'p_assignment_id': assignmentId,
      'p_response_status': status,
      'p_note': note,
      'p_evidence_path': evidencePath,
    });
  }


  Future<String> signedTaskEvidence(String path) async {
    return await _client.storage.from('site-task-evidence').createSignedUrl(path,1800);
  }

  Future<int> remindSiteTaskAssignees(String taskId) async {
    return await _client.rpc('remind_site_task_assignees',params:{'p_task_id':taskId}) as int;
  }

  Future<List<Map<String, dynamic>>> taskAssignments(String taskId) async {
    final rows = await _client.from('site_task_assignments')
        .select('id,task_id,user_id,response_status,response_note,assigned_at,acknowledged_at,started_at,refused_at,blocked_at,completed_at')
        .eq('task_id', taskId).order('assigned_at');
    return rows.map((row) => Map<String, dynamic>.from(row)).toList();
  }

  Future<String> generalConversation(String siteId) async {
    return await _client.rpc('get_or_create_site_general_conversation',
      params: {'p_site_id': siteId}) as String;
  }

  Future<String> createPrivateConversation({
    required String siteId,
    required List<String> userIds,
    String? title,
  }) async {
    return await _client.rpc('create_site_private_conversation', params: {
      'p_site_id': siteId,
      'p_user_ids': userIds,
      'p_title': title,
    }) as String;
  }

  Future<List<Map<String, dynamic>>> siteConversations(String siteId) async {
    final rows = await _client.from('site_conversations')
      .select('id,site_id,conversation_type,team_id,title,updated_at')
      .eq('site_id',siteId).order('updated_at',ascending:false);
    return rows.map((row)=>Map<String,dynamic>.from(row)).toList();
  }

  Future<List<Map<String, dynamic>>> siteMessages(String conversationId) async {
    final rows = await _client.from('site_messages')
      .select('id,conversation_id,sender_id,body,reply_to,mentioned_user_ids,created_at')
      .eq('conversation_id',conversationId).order('created_at');
    return rows.map((row)=>Map<String,dynamic>.from(row)).toList();
  }

  Future<String> sendSiteMessage({
    required String conversationId,
    required String body,
    String? replyTo,
    List<String> mentions = const [],
  }) async {
    final result=await _client.rpc('send_site_message',params:{
      'p_conversation_id':conversationId,
      'p_body':body.trim(),
      'p_reply_to':replyTo,
      'p_mentions':mentions,
    });
    return result as String;
  }

  Future<List<Map<String,dynamic>>> searchSiteMessages(String conversationId,String query) async {
    final rows=await _client.from('site_messages')
      .select('id,conversation_id,sender_id,body,reply_to,mentioned_user_ids,created_at')
      .eq('conversation_id',conversationId).ilike('body','%$query%')
      .order('created_at',ascending:false).limit(50);
    return rows.map((r)=>Map<String,dynamic>.from(r)).toList();
  }

  Future<List<Map<String,dynamic>>> siteMessageAttachments(String conversationId) async {
    final rows=await _client.from('site_message_attachments')
      .select('id,message_id,storage_path,file_name,mime_type,file_size_bytes,created_at')
      .eq('conversation_id',conversationId).order('created_at');
    final result=<Map<String,dynamic>>[];
    for(final row in rows){
      final item=Map<String,dynamic>.from(row);
      item['signed_url']=await _client.storage.from('site-chat-files')
        .createSignedUrl(row['storage_path'] as String,1800);
      result.add(item);
    }
    return result;
  }

  Future<void> uploadSiteMessageAttachment({
    required String messageId,required String conversationId,
    required String siteId,required String fileName,required String mimeType,
    required Uint8List bytes,
  }) async {
    if(bytes.isEmpty||bytes.length>25*1024*1024)throw ArgumentError('Le fichier doit peser au maximum 25 Mo.');
    final userId=_client.auth.currentUser?.id;
    if(userId==null)throw const AuthException('Session expirée.');
    final safeName=fileName.replaceAll(RegExp(r'[^A-Za-z0-9._-]'),'_');
    final path='$siteId/$conversationId/$userId/${DateTime.now().microsecondsSinceEpoch}_$safeName';
    await _client.storage.from('site-chat-files').uploadBinary(
      path,bytes,fileOptions:FileOptions(contentType:mimeType,upsert:false));
    await _client.from('site_message_attachments').insert({
      'message_id':messageId,'conversation_id':conversationId,'site_id':siteId,
      'storage_path':path,'file_name':fileName,'mime_type':mimeType,
      'file_size_bytes':bytes.length,'uploaded_by':userId,
    });
  }

  static String? _nullable(String? value) {
    final normalized = value?.trim();
    return normalized == null || normalized.isEmpty ? null : normalized;
  }
}
