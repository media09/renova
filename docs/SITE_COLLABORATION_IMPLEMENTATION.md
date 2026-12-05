# RENOVA — Site collaboration implementation

This document records the implementation contract for the chantier collaboration features.

## Lifecycle

- Open for new invitations and membership: `planned`, `active`.
- Closed for new invitations, membership and team additions: `paused`, `completed`, `archived`.
- Only the site's `created_by` user (primary site administrator) can pause, complete, archive or reopen the site.
- A completed site can be reopened to `active`; an archived site cannot be reopened through the lifecycle RPC.
- Completion requires a reason, records the previous and new status, and notifies active site members.
- Reports, tasks, messages, attachments and audit history are retained. Task deletion is disabled through the client RLS policy.

## Invitations

- One RENOVA auth account per email address.
- Existing accounts receive a persistent in-app invitation notification.
- New accounts receive a one-time, 256-bit code through the inviter. The code is stored only as a SHA-256 hash.
- The code is bound to the invited email, site, role and permission set.
- The app's central **Rejoindre un chantier** screen previews site name/location, inviter, role, permissions, site status and expiry before acceptance.
- Codes expire after seven days, are revocable and can be accepted only once. Invitations created before account registration are marked `requires_code`; inbox acceptance by invitation ID is rejected for these rows, and the Edge Function accepts them only after hashing the submitted code. Invitation token hashes are not exposed through direct table reads.
- The site status is rechecked at preview and acceptance.
- Pending invitations for a site that closes are shown as closed in invitation history.
- Delegated site administrators can invite only basic members, clients or laborers. Elevated roles and additional permissions require the primary site administrator.

## Membership and permissions

- Site roles and permission grants are scoped to one site.
- Membership changes, permission grants/revocations, role changes and removals use audited RPCs.
- Direct client writes to `site_members`, `site_invitations`, `site_member_permissions`, `site_teams` and `site_team_members` are blocked by RLS; approved RPCs perform the mutations.
- The primary administrator cannot be removed or have their primary role edited.
- Removing a member revokes only that site's membership, clears their team memberships, blocks outstanding assigned work with an audit event, and preserves their RENOVA account and other site memberships.
- A member who rejoins receives baseline permissions again. Previously revoked custom grants are not restored unless included in the new invitation.

### Permission behavior

- Default chat read/post permissions are granted on membership creation and can be revoked by the primary administrator.
- Role-based task-management defaults are materialized as explicit site permission rows. Changing a member's role recalculates those role defaults.
- `finance.read`, `documents.read` and `observations.create` stay synchronized with their legacy membership flags for compatibility with existing RLS policies.
- Site-level finance permissions cover site expenses: create, update and approve are separate. Status changes require `finance.approve`; amount/description changes require `finance.update`. Expense changes are audited.
- Organization-wide finance roles remain a separate corporate accounting access path; site permissions do not grant access to unrelated sites.

## Teams and tasks

- Teams have members and at most one designated leader. Adding/removing a member or changing the leader creates an audit event and a notification to the affected people.
- Team membership can be changed only while the site is planned or active.
- Tasks can be assigned to individuals, one or more teams, and one or more site roles. Role/team resolution includes only active site members and deduplicates recipients so each person receives one assignment and one notification.
- Every recipient has an independent response state:
  `pending`, `acknowledged`, `refused`, `clarification_requested`, `in_progress`, `blocked`, `completed`.
- Transitions are enforced server-side. Refusal, clarification and blocked states require a reason.
- Receipt acknowledgement is separate from task completion.
- Optional task evidence is stored in the private `site-task-evidence` bucket. Access is restricted to the assignee and authorized task managers.
- Supervisors can view member work history and send reminders to non-responders.
- Removing a member removes them from teams and marks their outstanding work as blocked while preserving the assignment history.

## Collaboration

- Each site has a general discussion.
- Each team has a team channel.
- Members can create private direct or group conversations.
- Site administrators can list pending invitations and revoke them before acceptance. Document access is disabled by default; delegated administrators cannot grant document, financial or administrative permissions outside their delegated scope. Messages support replies, mentions, search, file attachments (images, PDFs and Office documents) and in-app voice-note recording (AAC-LC/M4A, maximum five minutes) with private audio upload.
- Chat read and post permissions are checked by RLS and RPCs. A read-only member cannot post or edit messages.
- Conversation membership, site membership and team membership are all checked before messages and attachments can be read.

## Notifications

- Invitation, role/permission, lifecycle, task, reminder, response, chat message and mention events create in-app notifications.
- The database notification trigger dispatches push notifications through the deployed `send-push-notification` Edge Function.
- Flutter routes opened notifications to invitation, task or the exact site conversation when the payload contains the relevant identifiers.
- Android push configuration uses the existing Firebase Android app configuration and server-side Firebase service-account secrets.

## iOS push configuration still required

The Flutter service now supports iOS messaging and local notification taps, and `UIBackgroundModes=remote-notification` is enabled. The repository currently does **not** contain `ios/Runner/GoogleService-Info.plist`. Before iOS push can initialize or be tested, register the iOS bundle identifier in Firebase, add the matching `GoogleService-Info.plist` to `ios/Runner/`, enable Push Notifications and Background Modes in the Apple target, and upload an APNs authentication key to the Firebase project. Do not commit private APNs keys.

## Database migrations

The collaboration implementation and hardening migrations are in `supabase/migrations` with versions beginning `202612040002` through `202612040063`. They cover lifecycle rules, invitations, membership permissions, teams, task accountability, private chat, evidence storage, RLS restrictions and permission enforcement.

## Verification performed

- SQL transaction tests cover site lifecycle restrictions, invitation role/expiry restrictions, task response transitions, member removal/team cleanup, site-scoped finance permissions, member directory and work history, and chat permission revocation/dependency.
- Supabase migrations were applied to project `qfbrvvoblxcsryrdiinz`.
- Android/iOS Flutter CI and APK build still need to pass on the latest branch commit before the mobile implementation can be declared build-verified.
