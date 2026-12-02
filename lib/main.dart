import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'core/config/supabase_config.dart';
import 'core/feedback/renova_feedback.dart';
import 'core/routing/invitation_link_handler.dart';
import 'core/theme/renova_theme.dart';
import 'features/calculators/calculator_toolkit_page.dart';
import 'features/authentication/authentication_gate.dart';
import 'features/authentication/authentication_page.dart';
import 'features/projects/presentation/projects_page.dart';
import 'features/owner_portal/owner_portal_page.dart';
import 'features/projects/presentation/site_tasks_page.dart';
import 'features/business/business_workspace_page.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SupabaseClient? client;
  String? initializationError;
  if (SupabaseConfig.isConfigured) {
    try {
      await Supabase.initialize(
        url: SupabaseConfig.url,
        publishableKey: SupabaseConfig.publishableKey,
      );
      client = Supabase.instance.client;
    } catch (error) {
      initializationError = error.toString();
    }
  }
  runApp(RenovaApp(client: client, initializationError: initializationError));
}

class RenovaApp extends StatelessWidget {
  const RenovaApp({super.key, this.client, this.initializationError});
  final SupabaseClient? client;
  final String? initializationError;

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'RENOVA',
    debugShowCheckedModeBanner: false,
    theme: RenovaTheme.light,
    darkTheme: RenovaTheme.dark,
    themeMode: ThemeMode.system,
    home: client == null
        ? AuthenticationPage(configurationMessage: initializationError)
        : InvitationLinkHandler(
            client: client!,
            child: AuthenticationGate(client: client!),
          ),
  );
}

class RenovaHomePage extends StatefulWidget {
  const RenovaHomePage({super.key, this.client});
  final SupabaseClient? client;

  @override
  State<RenovaHomePage> createState() => _RenovaHomePageState();
}

class _RenovaHomePageState extends State<RenovaHomePage> {
  int _selectedIndex = 0;

  @override
  Widget build(BuildContext context) {
    final isWide = MediaQuery.sizeOf(context).width >= 850;
    final currentPage = _selectedIndex == 0
        ? _DashboardContent(
            onOpenCalculators: () => setState(() => _selectedIndex = 1),
            onOpenProjects: () => setState(() => _selectedIndex = 2),
          )
        : _selectedIndex == 1
        ? const CalculatorToolkitPage()
        : _selectedIndex == 2
        ? widget.client == null
              ? const Center(
                  child: Text(
                    'Connectez votre compte pour consulter vos projets.',
                  ),
                )
              : ProjectsPage(client: widget.client!)
        : _selectedIndex == 3
        ? widget.client == null
              ? const Center(
                  child: Text(
                    'Connectez votre compte pour consulter vos chantiers partagés.',
                  ),
                )
              : OwnerPortalPage(client: widget.client!)
        : widget.client == null
        ? const Center(
            child: Text('Connectez votre compte pour consulter le planning.'),
          )
        : _selectedIndex == 4
        ? widget.client == null
              ? const Center(child: Text('Connectez votre compte pour consulter le planning.'))
              : SiteTasksPage(client: widget.client!)
        : widget.client == null
        ? const Center(child: Text('Connectez votre compte pour accéder à la gestion de votre entreprise.'))
        : BusinessWorkspacePage(client: widget.client!);

    return Scaffold(
      body: SafeArea(
        child: Row(
          children: [
            if (isWide)
              _SideNavigation(selectedIndex: _selectedIndex, onSelect: _select),
            Expanded(
              child: Column(
                children: [
                  _TopBar(isWide: isWide),
                  Expanded(child: currentPage),
                ],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: isWide
          ? null
          : NavigationBar(
              selectedIndex: _selectedIndex,
              onDestinationSelected: _select,
              destinations: const [
                NavigationDestination(
                  icon: Icon(Icons.grid_view_rounded),
                  label: 'Accueil',
                ),
                NavigationDestination(
                  icon: Icon(Icons.calculate_outlined),
                  label: 'Calculs',
                ),
                NavigationDestination(
                  icon: Icon(Icons.folder_outlined),
                  label: 'Projets',
                ),
                NavigationDestination(
                  icon: Icon(Icons.home_work_outlined),
                  label: 'Portail',
                ),
                NavigationDestination(
                  icon: Icon(Icons.event_note_outlined),
                  label: 'Planning',
                ),
                NavigationDestination(
                  icon: Icon(Icons.business_center_outlined),
                  label: 'Gestion',
                ),
              ],
            ),
    );
  }

  void _select(int index) => setState(() => _selectedIndex = index);
}

class _DashboardContent extends StatelessWidget {
  const _DashboardContent({
    required this.onOpenCalculators,
    required this.onOpenProjects,
  });
  final VoidCallback onOpenCalculators;
  final VoidCallback onOpenProjects;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return LayoutBuilder(
      builder: (context, constraints) {
        final horizontalPadding = constraints.maxWidth < 600 ? 20.0 : 40.0;
        return SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            horizontalPadding,
            28,
            horizontalPadding,
            40,
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1180),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'ESPACE DE TRAVAIL',
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: colors.primary,
                      letterSpacing: 1.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Construire mieux.\nGérer intelligemment.',
                    style: Theme.of(context).textTheme.headlineLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                      height: 1.12,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'Votre espace de gestion pour les métiers du bâtiment.',
                    style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 30),
                  _WelcomeBanner(onOpenCalculators: onOpenCalculators),
                  const SizedBox(height: 32),
                  Text(
                    'Vos outils',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 14),
                  LayoutBuilder(
                    builder: (context, box) {
                      final count = box.maxWidth > 900
                          ? 3
                          : box.maxWidth > 560
                          ? 2
                          : 1;
                      final width = (box.maxWidth - (count - 1) * 14) / count;
                      return Wrap(
                        spacing: 14,
                        runSpacing: 14,
                        children: [
                          SizedBox(
                            width: width,
                            child: _ToolCard(
                              icon: Icons.calculate_outlined,
                              title: 'Calculatrices BTP',
                              description:
                                  'Estimez les quantités et dimensions de vos ouvrages.',
                              tag: '1 outil disponible',
                              onTap: onOpenCalculators,
                            ),
                          ),
                          SizedBox(
                            width: width,
                            child: _ToolCard(
                              icon: Icons.folder_open_outlined,
                              title: 'Projets',
                              description:
                                  'Retrouvez ici le suivi de vos projets et chantiers.',
                              tag: 'À configurer',
                              onTap: onOpenProjects,
                            ),
                          ),
                          SizedBox(
                            width: width,
                            child: const _ToolCard(
                              icon: Icons.account_balance_wallet_outlined,
                              title: 'Gestion financière',
                              description:
                                  'Suivez devis, factures et dépenses de chantier.',
                              tag: 'À configurer',
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 30),
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: colors.surfaceContainerLow,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(Icons.info_outline, color: colors.primary),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            'Votre espace est prêt à être configuré. Connectez votre compte RENOVA pour retrouver vos organisations, projets et données.',
                            style: Theme.of(context).textTheme.bodyMedium
                                ?.copyWith(color: colors.onSurfaceVariant),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _WelcomeBanner extends StatelessWidget {
  const _WelcomeBanner({required this.onOpenCalculators});
  final VoidCallback onOpenCalculators;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [colors.primary, const Color(0xFF263E59)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(22),
      ),
      child: LayoutBuilder(
        builder: (context, box) {
          final content = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Text(
                  'BOÎTE À OUTILS',
                  style: TextStyle(
                    color: Color(0xFFFFD583),
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.2,
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                'Des calculs fiables,\nsur votre chantier.',
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                  height: 1.15,
                ),
              ),
              const SizedBox(height: 9),
              Text(
                'Commencez par estimer le volume de béton de votre ouvrage.',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: Colors.white.withValues(alpha: 0.78),
                ),
              ),
              const SizedBox(height: 18),
              FilledButton.icon(
                onPressed: onOpenCalculators,
                icon: const Icon(Icons.arrow_forward_rounded, size: 18),
                label: const Text('Ouvrir les calculatrices'),
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFFD9A441),
                  foregroundColor: const Color(0xFF101C2C),
                ),
              ),
            ],
          );
          if (box.maxWidth < 520) return content;
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: content),
              const SizedBox(width: 20),
              Container(
                width: 116,
                height: 116,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.08),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.foundation_rounded,
                  color: Color(0xFFFFD583),
                  size: 58,
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _ToolCard extends StatelessWidget {
  const _ToolCard({
    required this.icon,
    required this.title,
    required this.description,
    required this.tag,
    this.onTap,
  });
  final IconData icon;
  final String title;
  final String description;
  final String tag;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Card(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: colors.primaryContainer,
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(icon, color: colors.primary),
              ),
              const SizedBox(height: 16),
              Text(
                title,
                style: Theme.of(
                  context,
                ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 7),
              Text(
                description,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 15),
              Row(
                children: [
                  Container(
                    width: 7,
                    height: 7,
                    decoration: BoxDecoration(
                      color: onTap == null ? colors.outline : colors.tertiary,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 7),
                  Text(
                    tag,
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                  const Spacer(),
                  if (onTap != null)
                    Icon(
                      Icons.arrow_forward_rounded,
                      size: 18,
                      color: colors.primary,
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({required this.isWide});
  final bool isWide;

  @override
  Widget build(BuildContext context) => Container(
    height: 68,
    padding: EdgeInsets.symmetric(horizontal: isWide ? 34 : 18),
    decoration: BoxDecoration(
      border: Border(
        bottom: BorderSide(
          color: Theme.of(context).dividerColor.withValues(alpha: 0.45),
        ),
      ),
    ),
    child: Row(
      children: [
        if (!isWide) const _BrandMark(),
        if (!isWide) const Spacer(),
        Icon(
          SupabaseConfig.isConfigured
              ? Icons.verified_user_outlined
              : Icons.calculate_outlined,
          size: 18,
        ),
        const SizedBox(width: 7),
        Text(
          SupabaseConfig.isConfigured ? 'Compte connecté' : 'Calculs locaux',
          style: Theme.of(context).textTheme.labelMedium,
        ),
        const SizedBox(width: 18),
        if (SupabaseConfig.isConfigured)
          IconButton(
            tooltip: 'Se déconnecter',
            onPressed: () async {
              try {
                await Supabase.instance.client.auth.signOut();
                if (context.mounted) {
                  RenovaFeedback.show(
                    context,
                    message: 'Vous êtes déconnecté.',
                    kind: FeedbackKind.information,
                  );
                }
              } catch (_) {
                if (context.mounted) {
                  RenovaFeedback.show(
                    context,
                    message: 'La déconnexion n’a pas abouti. Réessayez.',
                    kind: FeedbackKind.error,
                  );
                }
              }
            },
            icon: CircleAvatar(
              radius: 18,
              backgroundColor: Theme.of(context).colorScheme.primaryContainer,
              child: Icon(
                Icons.person_outline,
                size: 20,
                color: Theme.of(context).colorScheme.primary,
              ),
            ),
          )
        else
          CircleAvatar(
            radius: 18,
            backgroundColor: Theme.of(context).colorScheme.primaryContainer,
            child: Icon(
              Icons.person_outline,
              size: 20,
              color: Theme.of(context).colorScheme.primary,
            ),
          ),
      ],
    ),
  );
}

class _BrandMark extends StatelessWidget {
  const _BrandMark();
  @override
  Widget build(BuildContext context) => Row(
    children: [
      Container(
        width: 30,
        height: 30,
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.primary,
          borderRadius: BorderRadius.circular(9),
        ),
        child: const Icon(
          Icons.architecture_rounded,
          color: Color(0xFFD9A441),
          size: 18,
        ),
      ),
      const SizedBox(width: 9),
      Text(
        'RENOVA',
        style: Theme.of(context).textTheme.titleMedium?.copyWith(
          fontWeight: FontWeight.w800,
          letterSpacing: 1.2,
        ),
      ),
    ],
  );
}

class _SideNavigation extends StatelessWidget {
  const _SideNavigation({required this.selectedIndex, required this.onSelect});
  final int selectedIndex;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) => Container(
    width: 244,
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surfaceContainerLow,
      border: Border(
        right: BorderSide(
          color: Theme.of(context).dividerColor.withValues(alpha: 0.4),
        ),
      ),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(24, 22, 16, 28),
          child: _BrandMark(),
        ),
        _NavItem(
          icon: Icons.grid_view_rounded,
          label: 'Vue d’ensemble',
          selected: selectedIndex == 0,
          onTap: () => onSelect(0),
        ),
        _NavItem(
          icon: Icons.calculate_outlined,
          label: 'Calculatrices BTP',
          selected: selectedIndex == 1,
          onTap: () => onSelect(1),
        ),
        _NavItem(
          icon: Icons.folder_outlined,
          label: 'Projets et chantiers',
          selected: selectedIndex == 2,
          onTap: () => onSelect(2),
        ),
        _NavItem(
          icon: Icons.home_work_outlined,
          label: 'Portail propriétaire',
          selected: selectedIndex == 3,
          onTap: () => onSelect(3),
        ),
        _NavItem(
          icon: Icons.event_note_outlined,
          label: 'Tâches et planning',
          selected: selectedIndex == 4,
          onTap: () => onSelect(4),
        ),
        _NavItem(
          icon: Icons.business_center_outlined,
          label: 'Gestion de l’entreprise',
          selected: selectedIndex == 5,
          onTap: () => onSelect(5),
        ),
        const Spacer(),
        const Padding(
          padding: EdgeInsets.all(20),
          child: Text(
            'Construire mieux. Gérer intelligemment.',
            style: TextStyle(fontSize: 12, color: Color(0xFF788696)),
          ),
        ),
      ],
    ),
  );
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
      child: ListTile(
        leading: Icon(icon, size: 21),
        title: Text(
          label,
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
        ),
        selected: selected,
        selectedColor: colors.primary,
        selectedTileColor: colors.primaryContainer.withValues(alpha: 0.65),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        onTap: onTap,
      ),
    );
  }
}
