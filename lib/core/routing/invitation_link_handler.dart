import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../features/projects/presentation/site_invitation_acceptance_page.dart';

class InvitationLinkHandler extends StatefulWidget {
  const InvitationLinkHandler({super.key, required this.client, required this.child});
  final SupabaseClient client;
  final Widget child;

  @override
  State<InvitationLinkHandler> createState() => _InvitationLinkHandlerState();
}

class _InvitationLinkHandlerState extends State<InvitationLinkHandler> {
  final _appLinks = AppLinks();
  StreamSubscription<Uri>? _linkSubscription;
  StreamSubscription<AuthState>? _authSubscription;
  String? _pendingToken;
  String? _lastHandledToken;

  @override
  void initState() {
    super.initState();
    _linkSubscription = _appLinks.uriLinkStream.listen(_receiveLink);
    _authSubscription = widget.client.auth.onAuthStateChange.listen((state) {
      if (state.session != null) _openPendingInvitation();
    });
    if (kIsWeb) {
      _receiveLink(Uri.base);
    } else {
      _appLinks.getInitialLink().then((link) {
        if (link != null) _receiveLink(link);
      }).catchError((_) {});
    }
  }

  void _receiveLink(Uri uri) {
    final isInvitation = uri.host == 'site-invitation' || uri.path.endsWith('/invite');
    final token = uri.queryParameters['token'];
    if (!isInvitation || token == null || !RegExp(r'^[A-Za-z0-9_-]{32,64}$').hasMatch(token)) return;
    if (token == _lastHandledToken) return;
    _pendingToken = token;
    if (widget.client.auth.currentSession != null) {
      _openPendingInvitation();
    }
  }

  void _openPendingInvitation() {
    final token = _pendingToken;
    if (token == null || !mounted) return;
    _pendingToken = null;
    _lastHandledToken = token;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => SiteInvitationAcceptancePage(client: widget.client, token: token),
      ));
    });
  }

  @override
  void dispose() {
    _linkSubscription?.cancel();
    _authSubscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
